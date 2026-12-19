extends RefCounted
# "Match Night" widgets: the broadcast pieces the screens are built from (slanted blocks, big italic numbers,
# role-coloured rating blocks, segment bars, gold price tags, the owner gauge, the news ticker).

const W = preload("res://scripts/world.gd")
const CW = preload("res://scripts/cw.gd")

const DARK = Color("1a1003")
const PANEL = Color(1, 1, 1, 0.05)


static func tag(text: String, col := Color(-1, 0, 0), size := 16) -> Label:
	# the small caption over a panel ("UP NEXT · LEAGUE GAME 1"): red on the light ledger, gold on dark skins
	var c = col
	if col.r < 0 or (UI.light and col == UI.GOLD):
		c = UI.RED if UI.light else UI.GOLD
	return UI.lbl(text.to_upper(), size, c, "xbold")


static func big(text, size := 40, col := UI.TEXT) -> Label:
	return UI.lbl(str(text), size, col, "xbold")


static func block(col: Color, pad_h := 22, pad_v := 14) -> PanelContainer:
	var p = UI.panel(col, 12, pad_h, pad_v)
	return p


static func card(pad_h := 24, pad_v := 16) -> PanelContainer:
	return UI.panel(PANEL, 16, pad_h, pad_v)


static func role_col(p: Dictionary) -> Color:
	return Color(CW.ROLE_COL.get(W.role_label(p), "8b9bbd"))


static func role_ink(p: Dictionary) -> Color:
	# the role colour as text: deeper on the light page
	var c = role_col(p)
	return c.darkened(0.3) if UI.light else c


static func group_avg(p: Dictionary, g: int) -> Vector2:
	# batting / bowling / fielding as one 1-20 number, as the user sees it: [low, high]
	var keys = W.R_GROUPS[g][1]
	var lo = 0.0
	var hi = 0.0
	for k in keys:
		var r = CW.r_range(p, k)
		lo += r.x
		hi += r.y
	return Vector2(lo / keys.size(), hi / keys.size())


static func ring(p: Dictionary, size := 46.0) -> Control:
	# the overall in a clean ring coloured by its band (a range when the scouts are unsure)
	var rg = Ring.new()
	var o = W.ovr(p)
	rg.text = str(o) if CW.known(p) else CW.range_text(o, p)
	rg.col = UI.ovr_color(o) if CW.known(p) else UI.MUTED
	if UI.light and rg.col.get_luminance() > 0.55:
		rg.col = rg.col.darkened(0.3)
	rg.custom_minimum_size = Vector2(size if rg.text.length() <= 2 else size * 1.7, size)
	rg.size = rg.custom_minimum_size
	rg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return rg


static func gbar(v: Vector2, w := 64.0) -> HBoxContainer:
	# a short bar and its number for one group (BAT / BOWL / FIELD)
	var h = UI.hb(6)
	h.custom_minimum_size = Vector2(w + 34, 0)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mid = (v.x + v.y) * 0.5
	var b = UI.bar(mid / 20.0, ink(band(mid)), 12)
	b.custom_minimum_size = Vector2(w, 12)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	h.add_child(b)
	var t = "%d" % int(round(mid))
	h.add_child(UI.lbl(t, 17, UI.TEXT, "xbold"))
	return h


static func rating_block(p: Dictionary, w := 116.0, h := 58.0, size := 40) -> Control:
	# the role-coloured block with the overall in big italics and the role beside it
	var rc = role_col(p)
	var b = UI.panel(rc.darkened(0.12), 12, 14, 0)
	b.custom_minimum_size = Vector2(w, h)
	var row = UI.hb(6)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var o = W.ovr(p)
	var t = str(o) if CW.known(p) else CW.range_text(o, p)
	row.add_child(big(t, size if t.length() <= 2 else int(size * 0.62), Color.WHITE))
	var rl = UI.lbl(W.role_label(p), 14, Color(1, 1, 1, 0.85), "xbold")
	rl.size_flags_vertical = Control.SIZE_SHRINK_END
	rl.custom_minimum_size = Vector2(0, h * 0.5)
	row.add_child(rl)
	b.add_child(row)
	return b


static func price(text: String, size := 26, minw := 120.0) -> Control:
	if UI.light:
		var l = big(text, size, UI.GREEN)
		l.custom_minimum_size = Vector2(minw, 0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		return l
	var p = UI.panel(UI.GOLD, 10, 16, 4)
	p.custom_minimum_size = Vector2(minw, 0)
	var l = big(text, size, DARK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func band(v: float) -> Color:
	if v >= 15: return UI.GREEN
	if v >= 11: return Color("a3e635")
	if v >= 7: return UI.AMBER
	return UI.RED


static func stats4(p: Dictionary) -> Array:
	# the four attributes that say most about this kind of player: [label, key]
	if p.role == "BOWL":
		return [["TURN" if W.is_spin(p) else "PACE", "spd"], ["ACC", "acc"], ["VAR", "var"], ["DTH", "dth"]]
	if p.role == "AR":
		return [["POW", "pow"], ["TIM", "tim"], ["ACC", "acc"], ["VAR", "var"]]
	return [["POW", "pow"], ["TIM", "tim"], ["V PACE", "vpa"], ["V SPIN", "vsp"]]


static func sub_line(p: Dictionary) -> String:
	# the role chip already says BOWL / AR: bowlers show their bowling, batters their place and hand (TV style)
	if p.role in ["BOWL", "AR"]:
		return "%d  ·  %s" % [G.age(p), W.STYLE_NAMES.get(p.style, "Does not bowl")]
	return "%d  ·  %s  ·  %s" % [G.age(p), W.role_long(p), "LHB" if p.hand == "L" else "RHB"]


static func segbar(p: Dictionary, key: String, w := 96.0, h := 14.0, n := 10) -> Control:
	var b = SegBar.new()
	b.n = n
	var r = CW.r_range(p, key)
	b.lo = r.x
	b.hi = r.y
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b


static func stat_cols(p: Dictionary, w := 96.0) -> HBoxContainer:
	var h = UI.hb(14)
	for st in stats4(p):
		var v = UI.vb(2)
		v.custom_minimum_size = Vector2(w, 0)
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(UI.lbl(st[0], 14, UI.DIM, "xbold"))
		v.add_child(segbar(p, st[1], w))
		h.add_child(v)
	return h


static func gauge(v: float, size := 120.0, col := Color(-1, 0, 0)) -> Control:
	var g = Gauge.new()
	g.v = clamp(v / 100.0, 0.0, 1.0)
	g.col = UI.cond_color(v) if col.r < 0 else col
	g.custom_minimum_size = Vector2(size, size * 0.62)
	return g


static func ticker(lines: Array) -> Control:
	# the news strip: a red NEWS block and the latest headlines
	# one headline at a time, each shown whole, turning over every few seconds like a TV ticker
	var t = UI.hb(14)
	t.custom_minimum_size = Vector2(0, 40)
	var nb = UI.panel(UI.BALL, 10, 18, 0)
	nb.add_child(UI.lbl("NEWS", 17, Color.WHITE, "xbold"))
	t.add_child(nb)
	var l = UI.lbl_fill(str(lines[0]) if not lines.is_empty() else "", 17, UI.TEXT, "semi")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.add_child(l)
	if lines.size() > 1:
		var cnt = UI.lbl("1 / %d" % lines.size(), 14, UI.MUTED, "xbold")
		cnt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		t.add_child(cnt)
		t.add_child(UI.sp(4, 0))
		var tm = Timer.new()
		tm.wait_time = 4.0
		tm.autostart = true
		var i = [0]
		tm.timeout.connect(func():
			i[0] = (i[0] + 1) % lines.size()
			l.text = str(lines[i[0]])
			l.remove_theme_font_size_override("font_size")
			l.resized.emit()
			cnt.text = "%d / %d" % [i[0] + 1, lines.size()])
		t.add_child(tm)
	var bg = UI.upright(UI.panel(Color(0, 0, 0, 0.5), 0, 0, 0))
	bg.add_child(t)
	return bg


static func vs(size := 40) -> Control:
	var p = UI.panel(UI.BALL, 12, 18, 2)
	p.add_child(big("VS", size, Color.WHITE))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


static func fact(label: String, value: String, col := UI.TEXT, size := 32) -> VBoxContainer:
	var v = UI.vb(-4)
	v.add_child(UI.lbl(label.to_upper(), 14, UI.MUTED, "xbold"))
	v.add_child(big(value, size, col))
	return v


static func ink(col: Color) -> Color:
	# a colour picked for a dark page, made readable on the light one
	if UI.light and col.get_luminance() > 0.55:
		return col.darkened(0.5)
	return col


static func cond_chip(text: String, col := Color(-1, 0, 0)) -> PanelContainer:
	col = UI.TEXT if col.r < 0 else ink(col)
	var p = UI.panel(Color(0, 0, 0, 0.45), 10, 14, 3)
	p.add_child(UI.lbl(text.to_upper(), 16, col, "xbold"))
	return p


class Ring extends Control:
	var text := ""
	var col := Color.WHITE

	func _draw():
		var c = size / 2
		var r = min(size.x, size.y) / 2 - 2
		if size.x > size.y * 1.2:
			var sb = StyleBoxFlat.new()
			sb.bg_color = Color(0, 0, 0, 0)
			sb.border_color = col
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(int(size.y / 2))
			sb.anti_aliasing = true
			draw_style_box(sb, Rect2(Vector2(1, 1), size - Vector2(2, 2)))
		else:
			draw_arc(c, r, 0, TAU, 48, col, 3, true)
		var f = UI.fonts["xbold"]
		var fs = int(size.y * 0.5)
		var tw = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(c.x - tw / 2, c.y + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.TEXT)


class SegBar extends Control:
	# ten slanted segments, filled to the rating (1-20); a scouting range shows its uncertain part faded
	var lo := 10
	var hi := 10
	var n := 10

	func _draw():
		var gw = size.x / n
		var step = 20.0 / n
		for i in n:
			var x = i * gw
			var a = (i + 1) * step
			var col = Color(UI.TEXT, 0.1) if UI.light else Color(1, 1, 1, 0.07)
			if a <= lo + step * 0.5:
				col = MN_band(lo)
			elif a <= hi + step * 0.5:
				col = Color(MN_band(hi), 0.35)
			var sk = size.y * 0.35 if UI.slant else 0.0
			draw_colored_polygon(PackedVector2Array([Vector2(x + sk, 0), Vector2(x + gw - 2, 0), Vector2(x + gw - 2 - sk, size.y), Vector2(x, size.y)]), col)

	func MN_band(v: float) -> Color:
		if v >= 15: return UI.GREEN
		if v >= 11: return Color("a3e635")
		if v >= 7: return UI.AMBER
		return UI.RED


class Gauge extends Control:
	var v := 0.5
	var col := Color.WHITE

	func _draw():
		var r = min(size.x * 0.5, size.y) - 8
		var c = Vector2(size.x / 2, size.y - 2)
		draw_arc(c, r, PI, TAU, 48, Color(UI.TEXT, 0.1) if UI.light else Color(1, 1, 1, 0.08), 12, true)
		if v > 0:
			draw_arc(c, r, PI, PI + PI * v, 48, col, 12, true)
