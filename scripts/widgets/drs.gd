extends Control
# The ball-tracking review, broadcast style: Sudhi's stumps-view painting behind, the ball's path drawn from the
# simulated delivery, then PITCHING / IMPACT / WICKETS boxes (red, green or amber "umpire's call") and the verdict.
# For a caught-behind review an edge-detection trace is shown instead.

const BG = preload("res://assets/drs_bg.jpg")
const IMG = Vector2(1672, 941)
const STUMP_BASE = Vector2(836, 466)
const STUMP_H = 163.0
const PITCH_HW_FAR = 277.0     # half-width of the pitch at the stumps, in picture pixels
const PITCH_HW_NEAR = 900.0    # at the bottom edge

signal finished

var ap := {}
var t := 0.0
var path := []        # [lat, depth, height] points: release -> pitch -> impact -> stumps
var verdict := []     # [[label, text, colour]]
var out := false
var edge := false
var spike := 0.0
var done_shown := false
var r := RandomNumberGenerator.new()


func setup(appeal: Dictionary, seed_v: int) -> Control:
	ap = appeal
	r.seed = seed_v
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var given = bool(ap.get("given", false))
	var truth = bool(ap.get("truth", false))
	edge = str(ap.get("kind", "lbw")) == "caught behind"
	out = truth
	if edge:
		spike = r.randf_range(0.7, 1.0) if truth else 0.0
		verdict = [["EDGE", "DETECTED" if truth else "NONE", Color("e53935") if truth else Color("43a047")]]
		path = [[0.02, 1.08, 2.2], [0.03, 0.55, 0.0], [0.05, 0.05, 0.62]]
	else:
		_lbw(given, truth)
	return self


func _lbw(given: bool, truth: bool):
	# work back from the decision to a delivery that gives it
	var red = Color("e53935")
	var green = Color("43a047")
	var amber = Color("f9a825")
	var pitch_ok = true
	var imp = "in"
	var wk = "hit"
	if truth:
		if r.randf() < 0.18 and given:
			wk = "call"     # clips the bails: umpire's call keeps it out
	else:
		var why = r.randf()
		if why < 0.3:
			pitch_ok = false
		elif why < 0.55:
			imp = "out" if r.randf() < 0.6 else ("call" if not given else "out")
		else:
			wk = "miss" if (given or r.randf() < 0.6) else "call"
	if not truth and imp == "call" and given:
		imp = "out"
	var side = 1.0 if r.randf() < 0.5 else -1.0     # +1 = leg side for a right-hander (screen right)
	var lat_p = r.randf_range(-0.05, 0.06) if pitch_ok else side * r.randf_range(0.11, 0.2)
	if not pitch_ok:
		lat_p = absf(lat_p)       # outside leg
	var lat_i = r.randf_range(-0.05, 0.05)
	if imp == "out":
		lat_i = -r.randf_range(0.1, 0.16)
	elif imp == "call":
		lat_i = -r.randf_range(0.08, 0.095)
	var h_i = r.randf_range(0.25, 0.55)
	var lat_s = lat_i + (lat_i - lat_p) * 0.12
	var h_s = h_i + r.randf_range(0.0, 0.25)
	if wk == "miss":
		if r.randf() < 0.5:
			h_s = r.randf_range(1.08, 1.3)
		else:
			lat_s = (1 if lat_s >= 0 else -1) * r.randf_range(0.1, 0.13)
	elif wk == "call":
		h_s = r.randf_range(0.93, 0.98)
	else:
		lat_s = clampf(lat_s, -0.06, 0.06)
		h_s = clampf(h_s, 0.2, 0.85)
	path = [[r.randf_range(-0.08, 0.05), 1.08, 2.4], [lat_p, r.randf_range(0.38, 0.6), 0.0], [lat_i, 0.06, h_i], [lat_s, 0.0, h_s]]
	verdict = [
		["PITCHING", "IN LINE" if pitch_ok else "OUTSIDE LEG", green if pitch_ok else red],
		["IMPACT", {"in": "IN LINE", "out": "OUTSIDE", "call": "UMPIRE'S CALL"}[imp], {"in": green, "out": red, "call": amber}[imp]],
		["WICKETS", {"hit": "HITTING", "miss": "MISSING", "call": "UMPIRE'S CALL"}[wk], {"hit": green, "miss": red, "call": amber}[wk]],
	]


var snd := 0          # review sounds played so far: 1 whoosh, 2 tracking, 3 decision


func _process(d: float):
	t += d
	# ElevenLabs review sounds: whoosh in, tracking hum, then the decision sting
	if snd == 0:
		snd = 1
		UI.sfx("m_review_start", -8.0)
	elif snd == 1 and t > 0.6:
		snd = 2
		UI.sfx("m_ball_tracking", -12.0)
	elif snd == 2 and t > 2.3 + verdict.size() * 0.6 + 0.4:
		snd = 3
		UI.sfx("m_review_out" if out else "m_review_not_out", -6.0)
	queue_redraw()
	if t > 7.5 and not done_shown:
		_close()


func _gui_input(e):
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		if t > 4.2:
			_close()
		else:
			t = 4.2


func _close():
	if done_shown:
		return
	done_shown = true
	finished.emit()
	queue_free()


# picture -> screen: the painting covers the whole control
func _cover() -> Array:
	var s = maxf(size.x / IMG.x, size.y / IMG.y)
	var off = (size - IMG * s) * 0.5
	return [s, off]


func _pt(lat: float, depth: float, h: float) -> Vector2:
	# depth 0 = the stumps, 1 = the bottom of the picture; lat in pitch half-widths; h in stump heights
	var y = STUMP_BASE.y + depth * (IMG.y - STUMP_BASE.y)
	var hw = lerpf(PITCH_HW_FAR, PITCH_HW_NEAR, depth)
	var sc = hw / PITCH_HW_FAR
	return Vector2(STUMP_BASE.x + lat * hw, y - h * STUMP_H * sc)


func _draw():
	var cv = _cover()
	var s: float = cv[0]
	var off: Vector2 = cv[1]
	draw_texture_rect(BG, Rect2(off, IMG * s), false)
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.12))
	var P = func(v: Vector2) -> Vector2: return off + v * s
	var font = UI.fonts["xbold"]
	var body = UI.fonts["semi"]
	# title strip
	draw_rect(Rect2(0, 0, size.x, 64), Color(0.02, 0.04, 0.1, 0.85))
	draw_string(font, Vector2(40, 46), UI.t("DECISION REVIEW") + "  ·  " + UI.t("ULTRAEDGE" if edge else "BALL TRACKING"), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color.WHITE)
	if edge:
		_draw_edge(font)
	else:
		_draw_track(P, s)
	# the boxes
	var bw = 330.0
	var x0 = size.x - bw - 40
	for i in verdict.size():
		var appear = 2.3 + i * 0.6
		if t < appear:
			break
		var a = clampf((t - appear) / 0.25, 0, 1)
		var y0 = 100 + i * 108
		draw_rect(Rect2(x0, y0, bw, 40), Color(0.02, 0.04, 0.1, 0.9 * a))
		draw_string(font, Vector2(x0 + 16, y0 + 30), UI.t(verdict[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 1, 1, a))
		draw_rect(Rect2(x0, y0 + 40, bw, 54), Color(verdict[i][2], a))
		draw_string(font, Vector2(x0 + 16, y0 + 80), UI.t(verdict[i][1]), HORIZONTAL_ALIGNMENT_LEFT, bw - 24, 32, Color(1, 1, 1, a))
	# the decision
	var dt = 2.3 + verdict.size() * 0.6 + 0.4
	if t > dt:
		var a = clampf((t - dt) / 0.3, 0, 1)
		var col = Color("e53935") if out else Color("43a047")
		var w = 520.0
		var rc = Rect2((size.x - w) * 0.5, size.y - 170, w, 110)
		draw_rect(rc, Color(col, 0.95 * a))
		var txt = UI.t("OUT") if out else UI.t("NOT OUT")
		var ts = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 84)
		draw_string(font, Vector2(rc.position.x + (w - ts.x) * 0.5, rc.position.y + 86), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 84, Color(1, 1, 1, a))
		var sub = UI.t("Decision overturned") if ap.get("overturned", false) else UI.t("Original decision stands")
		var ss = body.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		draw_string(body, Vector2((size.x - ss.x) * 0.5, size.y - 26), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(1, 1, 1, a))


func _draw_track(P: Callable, s: float):
	# the ball travels release -> pitch -> pad over ~2 s, then the projection to the stumps in a lighter colour
	var pts = []
	var segs = [[0, 1, 0.0, 0.9], [1, 2, 0.9, 1.6], [2, 3, 1.6, 2.2]]
	for sg in segs:
		var a = path[sg[0]]
		var b = path[sg[1]]
		var k = clampf((t - sg[2]) / (sg[3] - sg[2]), 0.0, 1.0)
		if t < sg[2]:
			break
		for j in 13:
			var u = k * j / 12.0
			var lat = lerpf(a[0], b[0], u)
			var dep = lerpf(a[1], b[1], u)
			var h = lerpf(a[2], b[2], u)
			if sg[0] == 0:
				h = lerpf(a[2], b[2], u) + sin(u * PI) * 0.25
			pts.append([P.call(_pt(lat, dep, h)), sg[0] == 2, lerpf(1.0, 0.25, 1.0 - dep)])
	for i in range(1, pts.size()):
		var col = Color(0.55, 0.75, 1.0, 0.75) if pts[i][1] else Color("e53935")
		var w = 22.0 * s * pts[i][2] + 6
		draw_line(pts[i - 1][0], pts[i][0], col, w, true)
	if pts.size() > 0:
		draw_circle(pts[-1][0], (11.0 * s * pts[-1][2] + 4), Color("ffeb3b"))
	# the pitching mark and the impact mark
	if t > 0.9:
		var pp = P.call(_pt(path[1][0], path[1][1], 0.0))
		draw_set_transform(pp, 0, Vector2(1, 0.35))
		draw_circle(Vector2.ZERO, 26 * s * 2, Color(1, 1, 1, 0.7))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if t > 1.6 and path.size() > 3:
		draw_circle(P.call(_pt(path[2][0], path[2][1], path[2][2])), 18 * s * 2, Color(0.2, 0.5, 1.0, 0.6))
	# the wicket zone: the stumps, lit up when the projection reaches them
	if t > 2.2 and path.size() > 3:
		var hit = verdict.size() > 2 and verdict[2][1] != "MISSING"
		var z0 = P.call(_pt(-0.087, 0.0, 1.0))
		var z1 = P.call(_pt(0.087, 0.0, 0.0))
		draw_rect(Rect2(z0, z1 - z0), Color(Color("e53935") if hit else Color("43a047"), 0.28))
		draw_rect(Rect2(z0, z1 - z0), Color(1, 1, 1, 0.8), false, 2.0)


func _draw_edge(font: Font):
	# an edge-detection trace across the bottom: a spike as the ball passes the bat if there was a nick
	var rc = Rect2(80, size.y - 330, size.x - 520, 160)
	draw_rect(rc, Color(0.02, 0.04, 0.1, 0.85))
	var k = clampf(t / 2.0, 0.0, 1.0)
	var prev = Vector2(rc.position.x, rc.position.y + rc.size.y * 0.5)
	var n = int(160 * k)
	for i in n:
		var x = rc.position.x + rc.size.x * i / 160.0
		var u = i / 160.0
		var amp = r.randf_range(-4, 4)
		var dd = absf(u - 0.55)
		if dd < 0.04:
			amp += (1.0 - dd / 0.04) * spike * 70.0 * (1 if i % 2 == 0 else -1)
		var p = Vector2(x, rc.position.y + rc.size.y * 0.5 + amp)
		draw_line(prev, p, Color("4fc3f7"), 2.0, true)
		prev = p
	var bx = rc.position.x + rc.size.x * 0.55
	draw_line(Vector2(bx, rc.position.y), Vector2(bx, rc.end.y), Color(1, 1, 1, 0.35), 2.0)
	draw_string(font, Vector2(bx + 8, rc.position.y + 28), UI.t("BALL PASSES BAT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.7))
