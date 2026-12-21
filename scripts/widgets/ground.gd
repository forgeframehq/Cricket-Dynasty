extends Control
# A cricket ground seen from above, drawn in code: outfield with mowing stripes, the 30-yard circle,
# the pitch, fielders as dots and the last ball's path. Also draws a wagon wheel of shots.
#
#   mode "live":  fielders (from the field preset), the batter's end, the last shot
#   mode "wheel": every shot of one batter or innings, coloured by runs
#   mode "title": decoration only, with floodlight glow

var mode := "live"
var field := 1                 # 0 attacking, 1 balanced, 2 defensive
var spin := false              # spinner on: keeper stands up, slips go
var lefty := false             # left-handed striker: the field mirrors
var shots: Array = []          # [pid, ang, dist, runs]
var last = null                # the last ball's [ang, dist, runs, wicket]
var anim := 1.0                # 0..1 progress of the last ball's path
var c1 := Color("38bdf8")
var c2 := Color("0b1530")
var lights := true
var art: Texture2D = null      # Sudhi's painted ground (day or night); the game draws fielders and the ball on top
var tilt := true               # with art: a TV-camera view (far end narrower), not straight down
var c_bat := Color.WHITE       # batting side's colour (batter tokens)
var cur_over := -1             # live wagon wheel: the shots of this over are drawn
var fade_over := -1            # the over that just ended, fading out
var fade_a := 0.0
var names := {}                # "f": [9 fielder names], "bowl", "keep", "str", "non"
var spots_v: Array = []        # a full field of nine [angle, distance] spots (field.gd); empty = the old preset table
# mode "edit" (the field editor): drag the nine fielders; rule-breakers are drawn red
var bad: Array = []
var drag := -1
signal spots_changed
var _marks: Array = []         # [screen pos, radius, name] of every token drawn, for tap-to-name
var _tip = null                # [name, pos]
var _tip_t := 0.0

const T := 0.45                # how much narrower the far end is
const V := 0.92                # how flat the camera looks down
const TOKENS = ["plain", "ball", "glove", "bat"]
static var _tok_cache := {}    # "kind|rrggbb" -> ImageTexture

# fielder spots as [angle, distance] from the striker's view: angle 0 = straight past the bowler, + = off side for a right-hander
const SPOTS = {
	0: [[2.6, 0.30], [2.4, 0.32], [2.25, 0.34], [1.6, 0.42], [0.9, 0.45], [-0.9, 0.45], [-1.6, 0.42], [-2.6, 0.85], [0.25, 0.42]],
	1: [[2.5, 0.34], [1.7, 0.45], [0.9, 0.48], [0.3, 0.90], [-0.3, 0.90], [-0.9, 0.48], [-1.6, 0.80], [-2.5, 0.88], [2.9, 0.88]],
	2: [[2.6, 0.90], [1.75, 0.92], [1.0, 0.93], [0.35, 0.94], [-0.35, 0.94], [-1.0, 0.93], [-1.75, 0.92], [-2.6, 0.90], [1.4, 0.48]],
}


func _ready():
	mouse_filter = Control.MOUSE_FILTER_PASS if mode == "live" else (Control.MOUSE_FILTER_STOP if mode == "edit" else Control.MOUSE_FILTER_IGNORE)
	resized.connect(queue_redraw)


func set_over(o: int):
	# a new over: last over's lines fade away
	if o == cur_over:
		return
	if cur_over >= 0:
		fade_over = cur_over
		fade_a = 1.0
		var tw = create_tween()
		tw.tween_method(func(v):
			fade_a = v
			queue_redraw(), 1.0, 0.0, 1.4)
	cur_over = o
	queue_redraw()


func _gui_input(e):
	if mode == "edit":
		_edit_input(e)
		return
	if mode != "live":
		return
	var pos = null
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		pos = e.position
	elif e is InputEventScreenTouch and e.pressed:
		pos = e.position
	if pos == null:
		return
	var best = null
	var bd = 1e9
	for mk in _marks:
		var dd = mk[0].distance_to(pos)
		if dd < max(mk[1] * 1.4, 26.0) and dd < bd and str(mk[2]) != "":
			bd = dd
			best = mk
	_tip = [best[2], best[0] - Vector2(0, best[1] * 1.3)] if best != null else null
	_tip_t = 2.5
	set_process(true)
	queue_redraw()


func _process(dt):
	if _tip == null:
		set_process(false)
		return
	_tip_t -= dt
	if _tip_t <= 0:
		_tip = null
		queue_redraw()


func _tilted() -> bool:
	return art != null and tilt and mode == "live"


func _tk() -> Array:
	# the tilted view's scale k and the top of the picture
	var top_w = 1.0 / (1.0 + T)
	var hf = (1.0 + top_w) * V
	var k = min(size.x / 2.0, size.y / hf)
	var y0 = (size.y - hf * k) / 2.0
	return [k, y0, top_w]


func _proj(p: Vector2) -> Vector2:
	# flat (straight-down) position -> screen, through the TV-camera tilt; straight lines stay straight
	if not _tilted():
		return p
	var S = min(size.x, size.y)
	var x = (p.x - size.x / 2.0) / (S / 2.0)
	var y = (p.y - size.y / 2.0) / (S / 2.0)
	var d = 1.0 + T * (1.0 - y) / 2.0
	var tk = _tk()
	return Vector2(size.x / 2.0 + x / d * tk[0], tk[1] + (y / d + tk[2]) * V * tk[0])


func _depth(p: Vector2) -> float:
	# how big things look at a flat position (1 = nearest edge)
	if not _tilted():
		return 1.0
	var S = min(size.x, size.y)
	var y = (p.y - size.y / 2.0) / (S / 2.0)
	return 1.0 / (1.0 + T * (1.0 - y) / 2.0)


static func token(kind: String, col: Color) -> Texture2D:
	# a chrome puck with its enamel face tinted to the team colour (Sudhi's token sheet, cut by dev/cut_tokens.py)
	var key = "%s|%s" % [kind, col.to_html(false)]
	if _tok_cache.has(key):
		return _tok_cache[key]
	var im: Image = load("res://assets/tokens/token_%s.png" % kind).get_image()
	var mk: Image = load("res://assets/tokens/token_%s_mask.png" % kind).get_image()
	if im.is_compressed(): im.decompress()
	if mk.is_compressed(): mk.decompress()
	im.convert(Image.FORMAT_RGBA8)
	for y in im.get_height():
		for x in im.get_width():
			var m = mk.get_pixel(x, y).r
			if m <= 0.004:
				continue
			var px = im.get_pixel(x, y)
			var l = (px.r * 0.3 + px.g * 0.59 + px.b * 0.11) / 0.741
			var t = Color(minf(col.r * l, 1.0), minf(col.g * l, 1.0), minf(col.b * l, 1.0), px.a)
			im.set_pixel(x, y, px.lerp(t, m))
	var tex = ImageTexture.create_from_image(im)
	_tok_cache[key] = tex
	return tex


func play_ball(ang: float, dist: float, runs: int, wkt: bool):
	last = [ang, dist, runs, wkt]
	anim = 0.0
	var tw = create_tween()
	tw.tween_method(func(v):
		anim = v
		queue_redraw(), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func set_view(f, sp: bool, lh: bool):
	if f is Array:
		spots_v = f
		field = 1
	else:
		spots_v = []
		field = int(f)
	spin = sp
	lefty = lh
	queue_redraw()


func _geom() -> Array:
	# centre, radius x, radius y of the boundary
	var w = size.x
	var h = size.y
	if art != null:
		# measured on the painting: rope 0.470 of its width across, 0.452 up and down
		var S = min(w, h)
		return [Vector2(w / 2.0, h / 2.0), S * 0.470, S * 0.452]
	var ry = h * 0.47
	var rx = min(w * 0.47, ry * 1.08)
	return [Vector2(w / 2.0, h / 2.0), rx, ry]


func _pt(ang: float, dist: float, mirror := true) -> Vector2:
	# the striker stands near the bottom of the pitch; angle 0 points up the screen
	var g = _geom()
	var a = -ang if lefty and mirror else ang
	var o = g[0] + Vector2(0, g[2] * (0.17 if art != null else 0.12))
	var d = Vector2(sin(a) * g[1], -cos(a) * g[2]) * dist
	var p = o + d
	# keep inside the rope
	var rel = (p - g[0]) / Vector2(g[1], g[2])
	if rel.length() > 0.97:
		p = g[0] + rel.normalized() * 0.97 * Vector2(g[1], g[2])
	return p


func _ellipse(c: Vector2, rx: float, ry: float, n := 64) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in n + 1:
		var t = TAU * i / n
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	return pts


func _draw():
	var g = _geom()
	var c = g[0]
	var rx = g[1]
	var ry = g[2]
	var pw = rx * 0.07
	var ph = ry * 0.36
	_marks.clear()
	if art != null:
		var S = min(size.x, size.y)
		var r0 = Rect2(c - Vector2(S, S) / 2.0, Vector2(S, S))
		if _tilted():
			_draw_tilted(r0)
		else:
			draw_texture_rect(art, r0, false)
		ph = S * 0.187
		c = c + Vector2(0, -S * 0.009)
	else:
		_draw_plain(c, rx, ry, pw, ph)
	if mode == "title":
		return
	_draw_play(g[0], c, rx, ry, pw, ph)
	if _tip != null:
		var f = get_theme_default_font()
		var fs = 17
		var tw = f.get_string_size(str(_tip[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var r = Rect2(_tip[1] - Vector2(tw / 2.0 + 10, 30), Vector2(tw + 20, 28))
		r.position.x = clampf(r.position.x, 2, size.x - r.size.x - 2)
		r.position.y = max(r.position.y, 2)
		draw_rect(r, Color(0.02, 0.03, 0.06, 0.88))
		draw_string(f, r.position + Vector2(10, 20), str(_tip[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _draw_tilted(r0: Rect2):
	# the painting laid on the ground plane: a 14x14 grid of textured cells, each corner put through the camera
	var n = 14
	for j in n:
		for i in n:
			var pts = PackedVector2Array()
			var uvs = PackedVector2Array()
			for q in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var uv = q / n
				uvs.append(uv)
				pts.append(_proj(r0.position + uv * r0.size))
			draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, art)


func _draw_plain(c: Vector2, rx: float, ry: float, pw: float, ph: float):
	if lights and mode != "wheel":
		# floodlight glow from four pylons
		for k in 4:
			var a = PI / 4 + k * PI / 2
			var lp = c + Vector2(cos(a) * rx * 1.12, sin(a) * ry * 1.12)
			for i in 6:
				draw_circle(lp, 14.0 + i * 10.0, Color(1, 0.97, 0.85, 0.05))
			draw_circle(lp, 5.0, Color(1, 0.98, 0.9, 0.9))
	# stands ring
	draw_colored_polygon(_ellipse(c, rx * 1.06, ry * 1.06), Color(c2, 0.95))
	draw_polyline(_ellipse(c, rx * 1.06, ry * 1.06), Color(c1, 0.55), 2.0, true)
	# outfield with stripes
	var grass = Color("1f6a3a")
	draw_colored_polygon(_ellipse(c, rx, ry), grass)
	var n = 9
	for i in n:
		if i % 2 == 0:
			continue
		var y0 = c.y - ry + ry * 2.0 * i / n
		var y1 = c.y - ry + ry * 2.0 * (i + 1) / n
		var poly = PackedVector2Array()
		# a band clipped to the ellipse
		var steps = 10
		var left = PackedVector2Array()
		var right = PackedVector2Array()
		for j in steps + 1:
			var y = lerp(y0, y1, float(j) / steps)
			var t = clampf((y - c.y) / ry, -1.0, 1.0)
			var hw = rx * sqrt(max(0.0, 1.0 - t * t))
			left.append(Vector2(c.x - hw, y))
			right.append(Vector2(c.x + hw, y))
		right.reverse()
		poly.append_array(left)
		poly.append_array(right)
		if poly.size() >= 3:
			draw_colored_polygon(poly, Color(1, 1, 1, 0.045))
	# boundary rope
	draw_polyline(_ellipse(c, rx, ry), Color(1, 1, 1, 0.85), 2.0, true)
	# 30-yard circle
	_dashed_ellipse(c, rx * 0.5, ry * 0.5, Color(1, 1, 1, 0.4))
	# pitch
	draw_rect(Rect2(c.x - pw / 2, c.y - ph / 2, pw, ph), Color("c9b27c"))
	draw_line(Vector2(c.x - pw / 2, c.y - ph / 2 + ph * 0.08), Vector2(c.x + pw / 2, c.y - ph / 2 + ph * 0.08), Color.WHITE, 1.5)
	draw_line(Vector2(c.x - pw / 2, c.y + ph / 2 - ph * 0.08), Vector2(c.x + pw / 2, c.y + ph / 2 - ph * 0.08), Color.WHITE, 1.5)



static func shot_col(runs: int) -> Color:
	# TV wagon-wheel colours: white for 1-3, blue for a four, gold for a six, faint for a dot
	if runs >= 6: return Color("fbbf24")
	if runs == 4: return Color("3b82f6")
	if runs > 0: return Color(1, 1, 1, 0.85)
	return Color(1, 1, 1, 0.28)


func _shot(o: Vector2, s: Array, a := 1.0):
	var col = shot_col(int(s[3]))
	col.a *= a
	var e = _pt(s[1], s[2], false)
	var w = 1.2 if s[3] <= 0 else (2.6 if s[3] >= 4 else 1.8)
	draw_line(_proj(o), _proj(e), col, w, true)
	draw_circle(_proj(e), w * 1.3, col)


func _token(kind: String, col: Color, p: Vector2, size_px: float, nm := ""):
	var sc = _depth(p)
	var q = _proj(p)
	var wpx = size_px * sc
	var tex = token(kind, col)
	var hpx = wpx * tex.get_height() / float(tex.get_width())
	# soft shadow on the grass, thrown slightly away from the floodlights' middle
	for k in 3:
		var rr = wpx * (0.62 - k * 0.08)
		var pts = PackedVector2Array()
		for t in 20:
			var a = TAU * t / 20
			pts.append(q + Vector2(wpx * 0.08, wpx * 0.05) + Vector2(cos(a) * rr, sin(a) * rr * 0.42))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.16))
	draw_texture_rect(tex, Rect2(q - Vector2(wpx / 2.0, hpx * 0.82), Vector2(wpx, hpx)), false)
	_marks.append([q - Vector2(0, hpx * 0.4), wpx / 2.0, nm])


func _draw_play(c0: Vector2, c: Vector2, rx: float, ry: float, pw: float, ph: float):
	var o_bat = Vector2(c.x + 5, c.y + ph / 2 - 4)
	if mode == "wheel":
		for s in shots:
			if s[3] <= 0:
				continue
			_shot(_pt(0, 0), s)
		return
	# this over's shots, and the last over's fading away
	for s in shots:
		if s.size() > 4 and (s[4] == cur_over or (s[4] == fade_over and fade_a > 0.0)):
			_shot(o_bat, s, 1.0 if s[4] == cur_over else fade_a)
	var big = art != null
	var S = min(size.x, size.y)
	var tsz = clampf(S * 0.068, 24.0, 40.0) if big else 0.0
	var fn = names.get("f", [])
	# the tokens, far ones first so near ones sit in front
	var list = []
	var spots = spots_v if not spots_v.is_empty() else SPOTS.get(field, SPOTS[1])
	if mode == "edit":
		_draw_edit(c, ph, spots)
		return
	for i in spots.size():
		var sp = spots[i]
		var d = sp[1]
		if spin and i < 2 and field == 0 and spots_v.is_empty():
			d = 0.22
		list.append(["plain", c1, _pt(sp[0], d), fn[i] if i < fn.size() else ""])
	list.append(["ball", c1, Vector2(c.x, c.y - ph / 2 - 26), names.get("bowl", "")])
	list.append(["glove", c1, Vector2(c.x, c.y + ph / 2 + (18 if spin else 36)), names.get("keep", "")])
	list.append(["bat", c_bat, o_bat, names.get("str", "")])
	list.append(["bat", c_bat, Vector2(c.x - 5, c.y - ph / 2 + 4), names.get("non", "")])
	if big:
		list.sort_custom(func(a, b): return a[2].y < b[2].y)
		for t in list:
			_token(t[0], t[1], t[2], tsz * (0.86 if t[0] == "bat" else 1.0), t[3])
	else:
		for t in list:
			var r = 5.0 if t[0] == "bat" else (6.0 if t[0] != "plain" else 7.0)
			var col = Color.WHITE if t[0] == "bat" else Color(t[1])
			draw_circle(t[2], r, col)
			draw_arc(t[2], r, 0, TAU, 16, Color(0, 0, 0, 0.4), 1.5)
			_marks.append([t[2], r, t[3]])
	# the last ball
	if last != null and last[1] > 0.0:
		var e = _pt(last[0], last[1], false)
		var p = _proj(o_bat.lerp(e, anim))
		var col = Color("ff5c72") if last[3] else shot_col(int(last[2]))
		col.a = 1.0
		draw_line(_proj(o_bat), p, Color(col, 0.8), 2.4, true)
		draw_circle(p, 5.0 * _depth(o_bat.lerp(e, anim)) + 1.0, Color(0, 0, 0, 0.5))
		draw_circle(p, 4.5 * _depth(o_bat.lerp(e, anim)) + 0.5, Color.WHITE if not last[3] else col)


# ---------------------------------------------------------------- the field editor

func _edit_pos(i: int) -> Vector2:
	return _pt(float(spots_v[i][0]), float(spots_v[i][1]), false)


func _draw_edit(c: Vector2, ph: float, spots: Array):
	var FLD = load("res://scripts/field.gd")
	var f = get_theme_default_font()
	var S = min(size.x, size.y)
	var r = clampf(S * 0.028, 11.0, 20.0)
	var fs = int(clampf(S * 0.03, 13.0, 18.0))
	# the fixed men: bowler, keeper, batters
	for q in [[Vector2(c.x, c.y - ph / 2 - 20), UI.GOLD], [Vector2(c.x, c.y + ph / 2 + 30), UI.GOLD]]:
		draw_circle(q[0], r * 0.8, Color(q[1], 0.9))
	draw_circle(Vector2(c.x + 5, c.y + ph / 2 - 4), r * 0.55, Color.WHITE)
	for i in spots.size():
		var p = _edit_pos(i)
		var is_bad = i < bad.size() and bad[i]
		var col = UI.RED if is_bad else (UI.accent if i == drag else Color("e8eefc"))
		draw_circle(p + Vector2(2, 3), r, Color(0, 0, 0, 0.35))
		draw_circle(p, r, col)
		draw_arc(p, r, 0, TAU, 24, Color(0, 0, 0, 0.5), 2.0, true)
		var nm = FLD.spot_name(float(spots[i][0]), float(spots[i][1]))
		var tw = f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tp = p + Vector2(-tw / 2.0, r + fs + 2)
		tp.x = clampf(tp.x, 2, size.x - tw - 2)
		draw_string(f, tp + Vector2(1, 1), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.8))
		draw_string(f, tp, nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("ffd2d8") if is_bad else Color.WHITE)


func _edit_input(e):
	if spots_v.is_empty():
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var best = -1
			var bd = 1e9
			for i in spots_v.size():
				var dd = _edit_pos(i).distance_to(e.position)
				if dd < bd:
					bd = dd
					best = i
			var S = min(size.x, size.y)
			drag = best if bd < max(34.0, S * 0.07) else -1
			accept_event()
		elif drag >= 0:
			drag = -1
			spots_changed.emit()
			accept_event()
		queue_redraw()
	elif e is InputEventMouseMotion and drag >= 0:
		var g = _geom()
		var o = g[0] + Vector2(0, g[2] * (0.17 if art != null else 0.12))
		var rel = (e.position - o) / Vector2(g[1], g[2])
		var d = clampf(rel.length(), 0.13, 0.95)
		var a = atan2(rel.x, -rel.y)
		# keep inside the rope (the striker is off-centre)
		var FLD = load("res://scripts/field.gd")
		while FLD.gpos(a, d).length() > 0.95 and d > 0.13:
			d -= 0.01
		spots_v[drag] = [snappedf(a, 0.01), snappedf(d, 0.01)]
		accept_event()
		queue_redraw()


func _dashed_ellipse(c: Vector2, rx: float, ry: float, col: Color):
	var n = 48
	for i in n:
		if i % 2 == 0:
			var t0 = TAU * i / n
			var t1 = TAU * (i + 1) / n
			draw_line(c + Vector2(cos(t0) * rx, sin(t0) * ry), c + Vector2(cos(t1) * rx, sin(t1) * ry), col, 1.5, true)
