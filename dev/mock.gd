extends RefCounted
# Dev tool: three looks for the auction pool, drawn with real game data, saved as screenshots.
#   xvfb-run ... godot --path . --resolution 2400x1080 -- --mock

const W = preload("res://scripts/world.gd")
const CW = preload("res://scripts/cw.gd")

var main


class Board extends Control:
	var painter: Callable
	var placer: Callable
	func _ready():
		resized.connect(_relayout)
		_relayout.call_deferred()
	func _relayout():
		for c in get_children(): c.queue_free()
		if placer.is_valid(): placer.call(self)
		queue_redraw()
	func _draw():
		painter.call(self)


func snap(tag: String):
	for i in 6:
		await main.get_tree().process_frame
	await main.get_tree().create_timer(0.4).timeout
	var img = main.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/mock")
	img.save_png("/tmp/mock/%s.png" % tag)
	print("mock ", tag)


func run(m):
	main = m
	var r = RandomNumberGenerator.new()
	r.seed = 7
	var w = W.new_world(r, 2027)
	G.new_game({"name": "Sudhi"}, w, w.leagues[0].clubs[2], 2027)
	G.settings["tips_seen"] = ["home", "auction", "squad", "match", "player", "staff", "owner", "retain"]
	var ps = []
	for pid in G.s.pool:
		ps.append(G.s.players[pid])
	ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	var hz = null
	for pid in G.s.players:
		if G.s.players[pid].ln == "Hazelwud":
			hz = G.s.players[pid]
	for v in [["p_profile", _paint_p, _place_p], ["a_cards_list", _paint_a, _place_a], ["a_cards_grid", _paint_ag, _place_ag], ["b_broadcast", _paint_b, _place_b], ["c_scout", _paint_c, _place_c]]:
		main.root("search", {"list": "pool"})
		var scr = main.stack[-1]
		for c in scr.body.get_children():
			c.queue_free()
		if v[0] == "p_profile":
			scr.title = "%s %s" % [hz.fn, hz.ln]
			scr.subtitle = G.s.clubs[hz.club].name if hz.club >= 0 else "Auction pool"
			UI.main.t_title = scr.title
			UI.main.t_sub = scr.subtitle
			UI.main._update_chrome()
		var b = Board.new()
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("ps", ps)
		b.set_meta("pp", hz)
		b.painter = v[1]
		b.placer = v[2]
		scr.body.add_child(b)
		await snap(v[0])
	main.get_tree().quit()


# ---------------------------------------------------------------- helpers

func F(k: String) -> Font:
	return UI.fonts[k]


func txt(c: Control, s: String, pos: Vector2, size: int, col: Color, font := "semi", align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0):
	c.draw_string(F(font), pos, s, align, width, size, col)


func rtxt(c: Control, s: String, right: Vector2, size: int, col: Color, font := "semi"):
	var w = F(font).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	c.draw_string(F(font), right - Vector2(w, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func italic(c: Control, origin: Vector2, slant := 0.22):
	c.draw_set_transform_matrix(Transform2D(Vector2(1, 0), Vector2(-slant, 1), origin))


func plain(c: Control):
	c.draw_set_transform_matrix(Transform2D.IDENTITY)


func rrect(c: Control, r: Rect2, col: Color, rad := 10.0, border := Color(0, 0, 0, 0), bw := 0.0):
	var sb = StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(rad))
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(int(bw))
	c.draw_style_box(sb, r)


func grad_rect(c: Control, r: Rect2, a: Color, b: Color, horizontal := true):
	var pts = PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)])
	var cols = PackedColorArray([a, b, b, a]) if horizontal else PackedColorArray([a, a, b, b])
	c.draw_polygon(pts, cols)


func para(c: Control, r: Rect2, sk: float, col: Color, col2 = null):
	# a slanted panel (parallelogram)
	var pts = PackedVector2Array([r.position + Vector2(sk, 0), r.position + Vector2(r.size.x, 0), r.end - Vector2(sk, 0), r.position + Vector2(0, r.size.y)])
	if col2 == null:
		c.draw_colored_polygon(pts, col)
	else:
		c.draw_polygon(pts, PackedColorArray([col, col2, col2, col]))


func role_col(p) -> Color:
	return Color(CW.ROLE_COL.get(W.role_label(p), "8b9bbd"))


func ovr_mid(p) -> int:
	return W.ovr(p)


func tier_cols(o: int) -> Array:
	# gold, silver, bronze like a collectible card
	if o >= 85: return [Color("f7d774"), Color("b8862b"), Color("1a1206")]
	if o >= 75: return [Color("e6ecf5"), Color("8d9bb0"), Color("0d121b")]
	return [Color("e8a97a"), Color("8a5132"), Color("170b05")]


func stats4(p) -> Array:
	var r = p.r
	var bowl = p.role == "BOWL"
	var spin = W.is_spin(p)
	if bowl:
		return [["TURN" if spin else "PACE", r.spd], ["ACC", r.acc], ["VAR", r["var"]], ["DTH", r.dth]]
	if p.role == "AR":
		return [["POW", r["pow"]], ["TIM", r.tim], ["ACC", r.acc], ["VAR", r["var"]]]
	return [["POW", r["pow"]], ["TIM", r.tim], ["V PACE", r.vpa], ["V SPIN", r.vsp]]


func band(v: float) -> Color:
	if v >= 15: return UI.GREEN
	if v >= 11: return Color("a3e635")
	if v >= 7: return UI.AMBER
	return UI.RED


func sub_line(p) -> String:
	var st = W.STYLE_NAMES.get(p.style, "") if p.role in ["BOWL", "AR"] else ("%s-hand bat" % ("Left" if p.hand == "L" else "Right"))
	return "%d  ·  %s" % [G.age(p), st]


func base_price(p) -> String:
	return G.money(G.value(p))


func counts(ps: Array) -> Array:
	var n = {"ALL": ps.size(), "BAT": 0, "WK": 0, "AR": 0, "PACE": 0, "SPIN": 0}
	for p in ps:
		var k = p.role if p.role != "BOWL" else ("SPIN" if W.is_spin(p) else "PACE")
		n[k] += 1
	return [["ALL", n.ALL], ["BAT", n.BAT], ["WK", n.WK], ["AR", n.AR], ["PACE", n.PACE], ["SPIN", n.SPIN]]


# ---------------------------------------------------------------- shared top: big tabs, sort, view toggle

func top_tabs(c: Control, ps: Array, y: float, style := "round", grid := false) -> float:
	var x = 18.0
	var h = 52.0
	var tabs = counts(ps)
	for i in tabs.size():
		var t = tabs[i]
		var wdt = 118.0
		var on = i == 0
		var r = Rect2(x, y, wdt, h)
		if style == "slant":
			para(c, r, 14, Color(UI.accent, 0.95) if on else Color(1, 1, 1, 0.06))
			italic(c, Vector2(x + 22, y + 34))
			txt(c, t[0], Vector2.ZERO, 24, Color("06101f") if on else UI.TEXT, "xbold")
			txt(c, str(t[1]), Vector2(F("xbold").get_string_size(t[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 8, 0), 18, Color("06101f", 0.7) if on else UI.MUTED, "disp")
			plain(c)
		else:
			rrect(c, r, Color(UI.accent, 0.95) if on else Color(1, 1, 1, 0.05), 14, Color(1, 1, 1, 0.08), 0 if on else 1)
			txt(c, t[0], Vector2(x + 18, y + 34), 23, Color("06101f") if on else UI.TEXT, "xbold")
			rtxt(c, str(t[1]), Vector2(x + wdt - 14, y + 33), 17, Color("06101f", 0.65) if on else UI.DIM, "disp")
		x += wdt + 8
	# sort pill
	var sx = c.size.x - 18 - 108 - 12 - 210
	var sr = Rect2(sx, y, 210, h)
	if style == "slant":
		para(c, sr, 14, Color(1, 1, 1, 0.06))
	else:
		rrect(c, sr, Color(1, 1, 1, 0.05), 14, Color(1, 1, 1, 0.08), 1)
	txt(c, "SORT", Vector2(sx + 20, y + 33), 15, UI.DIM, "disp")
	txt(c, "Overall  ▾", Vector2(sx + 70, y + 34), 22, UI.TEXT, "xbold")
	# list / grid toggle
	var tx = c.size.x - 18 - 108
	for k in 2:
		var tr = Rect2(tx + k * 56, y, 52, h)
		var on2 = (k == 1) == grid
		rrect(c, tr, Color(UI.accent, 0.95) if on2 else Color(1, 1, 1, 0.05), 12)
		var ic = Color("06101f") if on2 else UI.MUTED
		if k == 0:
			for j in 3:
				c.draw_rect(Rect2(tr.position.x + 14, tr.position.y + 15 + j * 9, 24, 4), ic)
		else:
			for j in 4:
				c.draw_rect(Rect2(tr.position.x + 14 + (j % 2) * 13, tr.position.y + 14 + (j / 2) * 13, 10, 10), ic)
	return y + h + 14


# ---------------------------------------------------------------- A: collectible cards, list

const A_ROW = 76.0


func _paint_a(c: Control):
	var ps = c.get_meta("ps")
	var y = top_tabs(c, ps, 4)
	txt(c, "452 IN THE POOL  ·  AUCTION 3 FEB  ·  YOUR PURSE $7.82M", Vector2(20, y + 4), 15, UI.DIM, "disp")
	y += 14
	for i in 6:
		var p = ps[i]
		var r = Rect2(18, y, c.size.x - 36, A_ROW - 8)
		rrect(c, r, Color(1, 1, 1, 0.035), 14, Color(1, 1, 1, 0.07), 1)
		var tc = tier_cols(ovr_mid(p))
		# rating badge
		var br = Rect2(r.position.x + 8, r.position.y + 6, 62, r.size.y - 12)
		var bs = StyleBoxFlat.new()
		bs.set_corner_radius_all(10)
		bs.bg_color = tc[1]
		c.draw_style_box(bs, br)
		grad_rect(c, Rect2(br.position + Vector2(3, 3), br.size - Vector2(6, 6)), tc[0], tc[1], false)
		txt(c, str(ovr_mid(p)), Vector2(br.position.x, br.position.y + 38), 36, tc[2], "xbold", HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		txt(c, W.role_label(p), Vector2(br.position.x, br.position.y + 54), 13, tc[2], "disp", HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
		# name
		var nx = br.end.x + 56
		txt(c, "%s %s" % [p.fn, p.ln], Vector2(nx, r.position.y + 31), 23, UI.TEXT, "bold")
		txt(c, sub_line(p), Vector2(nx, r.position.y + 54), 15, UI.MUTED, "body")
		# stat bars
		var sx = r.position.x + 470
		var st = stats4(p)
		for k in 4:
			var bx = sx + k * 130
			txt(c, st[k][0], Vector2(bx, r.position.y + 26), 13, UI.DIM, "disp")
			rtxt(c, str(int(round(st[k][1]))), Vector2(bx + 110, r.position.y + 28), 19, band(st[k][1]), "xbold")
			rrect(c, Rect2(bx, r.position.y + 38, 110, 8), Color(1, 1, 1, 0.08), 4)
			rrect(c, Rect2(bx, r.position.y + 38, 110 * st[k][1] / 20.0, 8), band(st[k][1]), 4)
		# price + potential
		var px = r.end.x - 250
		txt(c, "BASE PRICE", Vector2(px, r.position.y + 26), 13, UI.DIM, "disp")
		txt(c, base_price(p), Vector2(px, r.position.y + 54), 26, UI.GOLD, "xbold")
		var pr = Rect2(r.end.x - 120, r.position.y + 16, 62, 36)
		rrect(c, pr, Color(UI.GREEN, 0.14), 10)
		txt(c, "POT %d" % p.pot, Vector2(pr.position.x, pr.position.y + 25), 16, UI.GREEN, "xbold", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)
		# shortlist star
		var sc = Vector2(r.end.x - 28, r.position.y + r.size.y / 2)
		_star(c, sc, 12, UI.GOLD if i % 3 == 0 else Color(1, 1, 1, 0.18))
		y += A_ROW


func _place_a(c: Control):
	var ps = c.get_meta("ps")
	var y = 4 + 52 + 14 + 14
	for i in 6:
		var f = UI.flag(ps[i].nat, 38)
		f.position = Vector2(18 + 8 + 62 + 12, y + 20)
		c.add_child(f)
		y += A_ROW


func _star(c: Control, ctr: Vector2, rad: float, col: Color):
	var pts = PackedVector2Array()
	for k in 10:
		var a = -PI / 2 + k * PI / 5
		var rr = rad if k % 2 == 0 else rad * 0.45
		pts.append(ctr + Vector2(cos(a), sin(a)) * rr)
	c.draw_colored_polygon(pts, col)


# ---------------------------------------------------------------- A2: collectible cards, grid

const G_COLS = 6


func _card_geom(c: Control, i: int) -> Rect2:
	var top = 4 + 52 + 16
	var gw = (c.size.x - 36 - (G_COLS - 1) * 12) / G_COLS
	var gh = c.size.y - top - 12
	gh = gw * 1.62
	return Rect2(18 + (i % G_COLS) * (gw + 12), top + (i / G_COLS) * (gh + 12), gw, gh)


func _paint_ag(c: Control):
	var ps = c.get_meta("ps")
	top_tabs(c, ps, 4, "round", true)
	for i in G_COLS * 2:
		var p = ps[i]
		var r = _card_geom(c, i)
		if r.position.y > c.size.y:
			break
		var tc = tier_cols(ovr_mid(p))
		# card with a shield-like cut at the top corners
		var sb = StyleBoxFlat.new()
		sb.set_corner_radius_all(18)
		sb.bg_color = tc[1]
		c.draw_style_box(sb, r)
		grad_rect(c, Rect2(r.position + Vector2(4, 4), r.size - Vector2(8, 8)), tc[0], tc[1].darkened(0.15), false)
		# light streak
		c.draw_colored_polygon(PackedVector2Array([r.position + Vector2(r.size.x * 0.55, 4), r.position + Vector2(r.size.x * 0.8, 4), r.position + Vector2(r.size.x * 0.35, r.size.y * 0.55), r.position + Vector2(r.size.x * 0.1, r.size.y * 0.55)]), Color(1, 1, 1, 0.12))
		txt(c, str(ovr_mid(p)), r.position + Vector2(16, 58), 54, tc[2], "xbold")
		txt(c, W.role_label(p), r.position + Vector2(18, 84), 18, tc[2], "xbold")
		# monogram plate where a portrait would go
		var mc = r.position + Vector2(r.size.x * 0.62, 78)
		c.draw_circle(mc, 44, Color(tc[2], 0.18))
		txt(c, (p.fn[0] + p.ln[0]).to_upper(), mc + Vector2(-44, 15), 42, Color(tc[2], 0.75), "xbold", HORIZONTAL_ALIGNMENT_CENTER, 88)
		# name band
		var ny = r.position.y + 150
		c.draw_rect(Rect2(r.position.x + 4, ny, r.size.x - 8, 40), Color(tc[2], 0.16))
		txt(c, p.ln.to_upper(), Vector2(r.position.x, ny + 30), 24, tc[2], "xbold", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		# stats 2x2
		var st = stats4(p)
		for k in 4:
			var sx = r.position.x + 18 + (k % 2) * (r.size.x / 2 - 8)
			var sy = ny + 72 + (k / 2) * 34
			txt(c, str(int(round(st[k][1]))), Vector2(sx, sy), 26, tc[2], "xbold")
			txt(c, st[k][0], Vector2(sx + 34, sy - 2), 15, Color(tc[2], 0.75), "disp")
		# price
		var pyy = r.end.y - 22
		txt(c, base_price(p), Vector2(r.position.x, pyy), 22, tc[2], "xbold", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)


func _place_ag(c: Control):
	var ps = c.get_meta("ps")
	for i in G_COLS * 2:
		var r = _card_geom(c, i)
		var f = UI.flag(ps[i].nat, 34)
		f.position = r.position + Vector2(18, 96)
		c.add_child(f)


# ---------------------------------------------------------------- B: TV broadcast, angled panels

const B_ROW = 72.0


func _paint_b(c: Control):
	var ps = c.get_meta("ps")
	# floodlight streaks behind everything
	for k in 5:
		var x0 = c.size.x * (0.15 + k * 0.2)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x0, 0), Vector2(x0 + 60, 0), Vector2(x0 - 220, c.size.y), Vector2(x0 - 300, c.size.y)]), Color(UI.accent, 0.03))
	var y = top_tabs(c, ps, 4, "slant")
	italic(c, Vector2(22, y + 10))
	txt(c, "AUCTION POOL  //  452 PLAYERS  //  PURSE $7.82M", Vector2.ZERO, 16, UI.accent, "xbold")
	plain(c)
	y += 22
	var team = [Color("1f6feb"), Color("f2c94c")]
	for i in 6:
		var p = ps[i]
		var r = Rect2(18, y, c.size.x - 36, B_ROW - 10)
		var rc = role_col(p)
		para(c, r, 20, Color("0f1a33"), Color("0b1326"))
		# colour stripe (franchise colours in a real squad, role colour in the pool)
		para(c, Rect2(r.position.x, r.position.y, 132, r.size.y), 20, rc.darkened(0.15), rc.darkened(0.55))
		italic(c, Vector2(r.position.x + 26, r.position.y + 46))
		txt(c, str(ovr_mid(p)), Vector2.ZERO, 46, Color.WHITE, "xbold")
		txt(c, W.role_label(p), Vector2(64, -4), 16, Color(1, 1, 1, 0.85), "xbold")
		plain(c)
		var nx = r.position.x + 196
		italic(c, Vector2(nx, r.position.y + 33))
		txt(c, ("%s %s" % [p.fn, p.ln]).to_upper(), Vector2.ZERO, 28, UI.TEXT, "xbold")
		plain(c)
		txt(c, sub_line(p).to_upper(), Vector2(nx, r.position.y + 54), 14, UI.MUTED, "disp")
		# segment bars
		var st = stats4(p)
		var sx = r.position.x + 600
		for k in 4:
			var bx = sx + k * 118
			txt(c, st[k][0], Vector2(bx, r.position.y + 22), 13, UI.DIM, "xbold")
			var segs = int(round(st[k][1] / 2.0))
			for sgi in 10:
				var on = sgi < segs
				para(c, Rect2(bx + sgi * 10, r.position.y + 30, 9, 18), 3, band(st[k][1]) if on else Color(1, 1, 1, 0.07))
		# price tag
		var pr = Rect2(r.end.x - 210, r.position.y + 8, 170, r.size.y - 16)
		para(c, pr, 12, Color(UI.GOLD, 0.95), Color(UI.GOLD, 0.75))
		italic(c, pr.position + Vector2(18, 33))
		txt(c, base_price(p), Vector2.ZERO, 30, Color("1a1206"), "xbold")
		plain(c)
		txt(c, "BASE", pr.position + Vector2(pr.size.x - 50, 28), 13, Color("1a1206", 0.6), "xbold")
		y += B_ROW


func _place_b(c: Control):
	var ps = c.get_meta("ps")
	var y = 4 + 52 + 14 + 22
	for i in 6:
		var f = UI.flag(ps[i].nat, 30)
		f.position = Vector2(18 + 150, y + 22)
		c.add_child(f)
		y += B_ROW


# ---------------------------------------------------------------- C: scouting board (list + spotlight)

func _paint_c(c: Control):
	var ps = c.get_meta("ps")
	var y = top_tabs(c, ps, 4)
	var lw = c.size.x * 0.5
	var rh = 56.0
	for i in 8:
		var p = ps[i]
		var r = Rect2(18, y, lw - 30, rh - 6)
		var sel = i == 1
		rrect(c, r, Color(UI.accent, 0.16) if sel else Color(1, 1, 1, 0.035), 12, Color(UI.accent, 0.6) if sel else Color(1, 1, 1, 0.06), 1)
		c.draw_rect(Rect2(r.position.x, r.position.y + 8, 4, r.size.y - 16), role_col(p))
		var tc = tier_cols(ovr_mid(p))
		rrect(c, Rect2(r.position.x + 12, r.position.y + 7, 46, r.size.y - 14), tc[1], 8)
		txt(c, str(ovr_mid(p)), Vector2(r.position.x + 12, r.position.y + 36), 26, tc[0].lightened(0.4) if ovr_mid(p) < 85 else Color.WHITE, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 46)
		txt(c, "%s %s" % [p.fn, p.ln], Vector2(r.position.x + 110, r.position.y + 24), 19, UI.TEXT, "bold")
		txt(c, "%s  ·  %d  ·  %s" % [W.role_label(p), G.age(p), p.nat], Vector2(r.position.x + 110, r.position.y + 43), 14, UI.MUTED, "body")
		rtxt(c, base_price(p), Vector2(r.end.x - 14, r.position.y + 34), 21, UI.GOLD, "xbold")
		y += rh
	# spotlight
	var p = ps[1]
	var sr = Rect2(lw, 4 + 52 + 14, c.size.x - lw - 18, c.size.y - (4 + 52 + 14) - 10)
	rrect(c, sr, Color("0f1a33"), 18, Color(1, 1, 1, 0.08), 1)
	grad_rect(c, Rect2(sr.position + Vector2(1, 1), Vector2(sr.size.x - 2, 120)), Color(role_col(p), 0.35), Color(role_col(p), 0.0), false)
	txt(c, ("%s %s" % [p.fn, p.ln]).to_upper(), sr.position + Vector2(78, 46), 36, UI.TEXT, "xbold")
	txt(c, "%s  ·  %s  ·  age %d" % [W.ROLE_NAMES.get(p.role, ""), W.STYLE_NAMES.get(p.style, "Does not bowl"), G.age(p)], sr.position + Vector2(78, 72), 16, UI.MUTED, "body")
	# rating ring
	var rc = sr.position + Vector2(sr.size.x - 80, 62)
	c.draw_arc(rc, 44, 0, TAU, 64, Color(1, 1, 1, 0.08), 8, true)
	c.draw_arc(rc, 44, -PI / 2, -PI / 2 + TAU * ovr_mid(p) / 99.0, 64, UI.GOLD, 8, true)
	txt(c, str(ovr_mid(p)), rc + Vector2(-44, 14), 38, UI.TEXT, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 88)
	# radar
	var ctr = sr.position + Vector2(170, 270)
	var axes = [["BATTING", (p.r.tec + p.r.tim) / 2.0], ["POWER", p.r["pow"]], ["BOWLING", (p.r.spd + p.r.acc) / 2.0], ["DEATH", p.r.dth], ["FIELDING", (p.r.cat + p.r.agi) / 2.0], ["MENTAL", (p.r.cmp + p.r.tem) / 2.0]]
	var R = 104.0
	for ring in [0.25, 0.5, 0.75, 1.0]:
		var pts = PackedVector2Array()
		for k in 7:
			var a = -PI / 2 + k * TAU / 6
			pts.append(ctr + Vector2(cos(a), sin(a)) * R * ring)
		c.draw_polyline(pts, Color(1, 1, 1, 0.08), 1.5, true)
	var poly = PackedVector2Array()
	for k in 6:
		var a = -PI / 2 + k * TAU / 6
		poly.append(ctr + Vector2(cos(a), sin(a)) * R * axes[k][1] / 20.0)
		var lp = ctr + Vector2(cos(a), sin(a)) * (R + 22)
		txt(c, axes[k][0], lp + Vector2(-40, 5), 13, UI.MUTED, "disp", HORIZONTAL_ALIGNMENT_CENTER, 80)
	c.draw_colored_polygon(poly, Color(UI.accent, 0.3))
	poly.append(poly[0])
	c.draw_polyline(poly, UI.accent, 2.5, true)
	# facts
	var fx = sr.position.x + 340
	var fy = sr.position.y + 150
	var facts = [["BASE PRICE", base_price(p), UI.GOLD], ["POTENTIAL", str(p.pot), UI.GREEN], ["SCOUTED", "%d%%" % int(G.know(p) * 100), UI.TEXT], ["LAST SEASON", "418 runs · SR 151", UI.TEXT]]
	for k in facts.size():
		var tile = Rect2(fx + (k % 2) * 160, fy + (k / 2) * 84, 150, 74)
		rrect(c, tile, Color(1, 1, 1, 0.04), 12)
		txt(c, facts[k][0], tile.position + Vector2(14, 24), 13, UI.DIM, "disp")
		txt(c, facts[k][1], tile.position + Vector2(14, 56), 24 if k < 3 else 16, facts[k][2], "xbold")
	# buttons
	var by = sr.end.y - 66
	rrect(c, Rect2(sr.position.x + 20, by, (sr.size.x - 52) / 2, 50), UI.accent, 14)
	txt(c, "★  SHORTLIST", Vector2(sr.position.x + 20, by + 33), 22, Color("06101f"), "xbold", HORIZONTAL_ALIGNMENT_CENTER, (sr.size.x - 52) / 2)
	rrect(c, Rect2(sr.position.x + 32 + (sr.size.x - 52) / 2, by, (sr.size.x - 52) / 2, 50), Color(1, 1, 1, 0.06), 14, Color(1, 1, 1, 0.1), 1)
	txt(c, "COMPARE", Vector2(sr.position.x + 32 + (sr.size.x - 52) / 2, by + 33), 22, UI.TEXT, "xbold", HORIZONTAL_ALIGNMENT_CENTER, (sr.size.x - 52) / 2)


func _place_c(c: Control):
	var ps = c.get_meta("ps")
	var y = 4 + 52 + 14
	for i in 8:
		var f = UI.flag(ps[i].nat, 32)
		f.position = Vector2(18 + 68, y + 14)
		c.add_child(f)
		y += 56
	var f2 = UI.flag(ps[1].nat, 46)
	f2.position = Vector2(c.size.x * 0.5 + 20, 4 + 52 + 14 + 18)
	c.add_child(f2)


# ---------------------------------------------------------------- P: player profile that fills the screen

func _pp(c: Control):
	return c.get_meta("pp")


func _paint_p(c: Control):
	var p = _pp(c)
	var top = 4.0
	# page tabs
	var tabs = ["ATTRIBUTES", "PROFILE", "CAREER STATS", "CONTRACT"]
	for i in tabs.size():
		var r = Rect2(18 + i * 170, top, 160, 46)
		rrect(c, r, Color(UI.accent, 0.95) if i == 0 else Color(1, 1, 1, 0.05), 12)
		txt(c, tabs[i], Vector2(r.position.x, r.position.y + 31), 20, Color("06101f") if i == 0 else UI.MUTED, "xbold", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var y0 = top + 60
	var hgt = c.size.y - y0 - 10
	var lw = 380.0
	var gap = 14.0
	var cw = (c.size.x - 36 - lw - gap * 2) / 2
	# ---- left card
	var L = Rect2(18, y0, lw, hgt)
	rrect(c, L, Color("0f1a33"), 18, Color(1, 1, 1, 0.08), 1)
	var rcol = role_col(p)
	grad_rect(c, Rect2(L.position + Vector2(1, 1), Vector2(L.size.x - 2, 110)), Color(rcol, 0.4), Color(rcol, 0.0), false)
	txt(c, ("%s %s" % [p.fn, p.ln]).to_upper(), L.position + Vector2(84, 42), 30, UI.TEXT, "xbold")
	txt(c, "%s  ·  age %d" % [p.nat, G.age(p)], L.position + Vector2(84, 66), 15, UI.MUTED, "body")
	var chip = Rect2(L.position.x + 84, L.position.y + 78, 64, 26)
	rrect(c, chip, Color(rcol, 0.2), 8)
	txt(c, W.role_label(p), Vector2(chip.position.x, chip.position.y + 19), 15, rcol, "xbold", HORIZONTAL_ALIGNMENT_CENTER, chip.size.x)
	txt(c, W.STYLE_NAMES.get(p.style, ""), Vector2(chip.end.x + 10, chip.position.y + 18), 14, UI.TEXT, "cond")
	# rating ring
	var rc = L.position + Vector2(L.size.x - 58, 60)
	c.draw_arc(rc, 44, 0, TAU, 64, Color(1, 1, 1, 0.08), 7, true)
	c.draw_arc(rc, 44, -PI / 2, -PI / 2 + TAU * 0.9, 64, UI.GOLD, 7, true)
	txt(c, CW.range_text(W.ovr(p), p), rc + Vector2(-44, 8), 22, UI.TEXT, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 88)
	txt(c, "SCOUTED", rc + Vector2(-44, 24), 10, UI.DIM, "disp", HORIZONTAL_ALIGNMENT_CENTER, 88)
	# radar
	var ctr = L.position + Vector2(L.size.x / 2, 128 + (hgt - 128 - 150) / 2)
	var axes = [["BATTING", (p.r.tec + p.r.tim) / 2.0], ["POWER", p.r["pow"]], ["BOWLING", (p.r.spd + p.r.acc) / 2.0], ["DEATH", p.r.dth], ["FIELDING", (p.r.cat + p.r.agi) / 2.0], ["MENTAL", (p.r.cmp + p.r.tem) / 2.0]]
	var R = min(92.0, (hgt - 128 - 150) / 2 - 20)
	for ring in [0.25, 0.5, 0.75, 1.0]:
		var pts = PackedVector2Array()
		for k in 7:
			var a = -PI / 2 + k * TAU / 6
			pts.append(ctr + Vector2(cos(a), sin(a)) * R * ring)
		c.draw_polyline(pts, Color(1, 1, 1, 0.08), 1.5, true)
	var poly = PackedVector2Array()
	for k in 6:
		var a = -PI / 2 + k * TAU / 6
		poly.append(ctr + Vector2(cos(a), sin(a)) * R * axes[k][1] / 20.0)
		txt(c, axes[k][0], ctr + Vector2(cos(a), sin(a)) * (R + 20) + Vector2(-40, 5), 12, UI.MUTED, "disp", HORIZONTAL_ALIGNMENT_CENTER, 80)
	c.draw_colored_polygon(poly, Color(rcol, 0.3))
	poly.append(poly[0])
	c.draw_polyline(poly, rcol, 2.5, true)
	# traits
	var ty = L.end.y - 146
	var tx = L.position.x + 18
	for t in ["Swing bowler", "Big-match player", "Accurate"]:
		var tw = F("cond").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 22
		rrect(c, Rect2(tx, ty, tw, 26), Color(UI.GOLD, 0.14), 8)
		txt(c, t, Vector2(tx + 11, ty + 19), 15, UI.GOLD, "cond")
		tx += tw + 8
	# form + condition
	var fy = ty + 46
	txt(c, "FORM", Vector2(L.position.x + 18, fy + 6), 13, UI.DIM, "disp")
	var fcols = [UI.GREEN, UI.GREEN, UI.AMBER, UI.GREEN, UI.RED]
	for k in 5:
		c.draw_circle(Vector2(L.position.x + 92 + k * 22, fy + 1), 7, fcols[k])
	txt(c, "3/24 · 2/31 · 1/40 · 4/19 · 0/45", Vector2(L.position.x + 210, fy + 6), 13, UI.MUTED, "body")
	for k in 2:
		var by = fy + 26 + k * 28
		txt(c, ["CONFIDENCE", "FITNESS"][k], Vector2(L.position.x + 18, by + 6), 13, UI.DIM, "disp")
		rrect(c, Rect2(L.position.x + 120, by - 4, L.size.x - 150, 10), Color(1, 1, 1, 0.08), 5)
		rrect(c, Rect2(L.position.x + 120, by - 4, (L.size.x - 150) * [0.72, 0.94][k], 10), [UI.accent, UI.GREEN][k], 5)
	# ---- attribute columns
	var groups = W.R_GROUPS
	_attr_col(c, p, Rect2(L.end.x + gap, y0, cw, hgt), [groups[0], groups[2]])
	_attr_col(c, p, Rect2(L.end.x + gap * 2 + cw, y0, cw, hgt), [groups[1], groups[3]])


func _attr_col(c: Control, p, r: Rect2, gs: Array):
	rrect(c, r, Color("0f1a33"), 18, Color(1, 1, 1, 0.08), 1)
	var n = 0
	for g in gs:
		n += g[1].size()
	var head = 34.0
	var rowh = (r.size.y - 20 - head * gs.size()) / n
	var y = r.position.y + 10
	var spin = W.is_spin(p)
	for g in gs:
		txt(c, g[0].to_upper(), Vector2(r.position.x + 20, y + 24), 16, UI.accent, "xbold")
		var avg = 0.0
		for k in g[1]:
			avg += p.r[k]
		avg /= g[1].size()
		rtxt(c, "AVG %d" % int(round(avg)), Vector2(r.end.x - 20, y + 24), 15, band(avg), "xbold")
		y += head
		for k in g[1]:
			var v = p.r[k]
			var nm = W.R_SPIN_NAMES.get(k, W.R_NAMES[k]) if spin else W.R_NAMES[k]
			var cy = y + rowh / 2
			txt(c, nm, Vector2(r.position.x + 20, cy + 7), 19, UI.TEXT, "body")
			var bx = r.position.x + 190
			var bw = r.size.x - 190 - 84
			rrect(c, Rect2(bx, cy - 5, bw, 10), Color(1, 1, 1, 0.07), 5)
			var t = CW.r_text(p, k)
			var lo = float(t.split("-")[0])
			var hi = float(t.split("-")[-1])
			var col = band((lo + hi) / 2)
			rrect(c, Rect2(bx, cy - 5, bw * lo / 20.0, 10), col, 5)
			if hi > lo:
				rrect(c, Rect2(bx + bw * lo / 20.0 - 4, cy - 5, bw * (hi - lo) / 20.0 + 4, 10), Color(col, 0.4), 5)
			rtxt(c, t, Vector2(r.end.x - 20, cy + 8), 22, col, "xbold")
			y += rowh


func _place_p(c: Control):
	var f = UI.flag(_pp(c).nat, 52)
	f.position = Vector2(18 + 18, 4 + 60 + 22)
	c.add_child(f)
