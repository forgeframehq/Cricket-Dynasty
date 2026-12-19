extends RefCounted
# Cricket widgets shared by the screens: player rows, fixture lines, mini tables.

const W = preload("res://scripts/world.gd")
const SN = preload("res://scripts/season.gd")
const MN = preload("res://scripts/mn.gd")

const ROLE_COL = {"BAT": "60a5fa", "WK": "a78bfa", "AR": "34d399", "BOWL": "f87171"}


# Current ratings are shown exactly for everyone (Sudhi 2026-12-19: no scouting fog on ratings). What scouting
# still uncovers is POTENTIAL: a star band that narrows as your scouts watch a player (G.know).

static func known(p: Dictionary) -> bool:
	return true


static func span(p: Dictionary) -> int:
	return 0


static func pot_stars(p: Dictionary) -> Vector2:
	# potential in stars (0.5 to 5, half steps): low and high end of what your scouts can tell
	var tr = clampf(round((float(p.pot) - 45.0) / 10.0 * 2.0) / 2.0, 0.5, 5.0)
	var w = round((1.0 - G.know(p)) * 2.0 * 2.0) / 2.0
	if w < 0.5:
		return Vector2(tr, tr)
	var h = float(hash(str(p.id) + "pot") % 1000) / 1000.0
	var lo = clampf(round((tr - w * h) * 2.0) / 2.0, 0.5, 5.0)
	return Vector2(lo, minf(5.0, lo + w))


static func pot_text(p: Dictionary) -> String:
	var s = pot_stars(p)
	var f = func(x): return ("%.1f" % x).trim_suffix(".0")
	return "★" + f.call(s.x) if s.x == s.y else "★%s-%s" % [f.call(s.x), f.call(s.y)]


static func r_text(p: Dictionary, key: String) -> String:
	var v = p.r[key]
	var w = span(p)
	if w <= 0:
		return str(int(round(v)))
	var h = hash(str(p.id) + key)
	var lo = clampi(int(round(v)) - (h % (w + 1)), 1, max(1, 20 - w))
	var hi = min(20, lo + w)
	return str(lo) if hi <= lo else "%d-%d" % [lo, hi]


static func r_range(p: Dictionary, key: String) -> Vector2i:
	# the range the user sees for one attribute (lo == hi when known exactly)
	var v = int(round(p.r[key]))
	var w = span(p)
	if w <= 0:
		return Vector2i(v, v)
	var h = hash(str(p.id) + key)
	var lo = clampi(v - (h % (w + 1)), 1, max(1, 20 - w))
	return Vector2i(lo, max(lo, min(20, lo + w)))


static func range_text(v: int, p: Dictionary) -> String:
	var w = span(p) * 3
	if w <= 0:
		return str(v)
	var lo = clampi(v - (p.id % (w + 1)), 1, max(1, 99 - w))
	var hi = min(99, lo + w)
	return str(lo) if hi <= lo else "%d-%d" % [lo, hi]


static func ovr_chip(p: Dictionary, size := 18) -> Control:
	if known(p):
		return UI.ovr(W.ovr(p), size)
	return UI.chip(range_text(W.ovr(p), p), Color(1, 1, 1, 0.06), UI.MUTED, size - 2, int(size * 3.2))


static func role_chip(p: Dictionary, size := 14) -> Control:
	var rl = W.role_label(p)
	var c = Color(ROLE_COL.get(rl, "8b9bbd"))
	return UI.chip(rl, Color(c, 0.16), c, size, int(size * 3.6))


# Ledger tables: every row is built from the same fixed columns as its head, so columns line up like a scorecard
# whatever the name length: flag | name (takes the rest) | role | Batting Bowling Fielding (when wide) | extras | rating
const COL_ROLE = 64
const COL_BAR = 104
const COL_RATING = 92
const COL_FIT = 76
const FITBAR = preload("res://scripts/widgets/fitbar.gd")
const BARS_FROM = 900          # (old rule, kept for callers)
const NAME_MIN = 250           # the name column keeps at least this much; the three bars show only if they leave it


static func bars_fit(row_w: float, ex: int) -> bool:
	# padding 28 + flag 30 + role + rating + gaps, the extras, the name's least width, and the three bars with gaps
	return row_w >= 28 + 30 + COL_ROLE + COL_RATING + 14 * 4 + ex + NAME_MIN + (COL_BAR * 3 + 14 * 3)


static func ledger_head(extra: Array = []) -> Control:
	# column heads. extra: [label, width] for each extra cell, in the order the rows give them
	var r = UI.upright(UI.panel(Color(0, 0, 0, 0), 0, 14, 2))
	var h = UI.hb(14)
	var f = Control.new()
	f.custom_minimum_size = Vector2(30, 0)
	h.add_child(f)
	h.add_child(_head_lbl("Player", 0))
	h.add_child(_head_lbl("Role", COL_ROLE))
	var bars = UI.hb(14)
	for g in ["Batting", "Bowling", "Fielding"]:
		bars.add_child(_head_lbl(g, COL_BAR))
	bars.visible = false
	h.add_child(bars)
	var ex = 0
	for e in extra:
		ex += int(e[1]) + 14
	r.resized.connect(func(): bars.visible = bars_fit(r.size.x, ex))
	for e in extra:
		var hl = _head_lbl(e[0], e[1])
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if e.size() < 3 else e[2]
		h.add_child(hl)
	var rl = _head_lbl("Rating", COL_RATING)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(rl)
	r.add_child(h)
	return r


static func _head_lbl(t: String, w: int) -> Label:
	var l = UI.lbl(t.to_upper(), 15, UI.RED if UI.light else UI.GOLD, "xbold")
	if w > 0:
		l.custom_minimum_size = Vector2(w, 0)
		UI.fit(l, 0.7)
	else:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func cell(content, w: int, align := HORIZONTAL_ALIGNMENT_RIGHT) -> Control:
	# one fixed-width table cell: text (fitted to the width) or a control placed at its right / centre / left
	var box = Control.new()
	box.custom_minimum_size = Vector2(w, 0)
	box.size_flags_vertical = Control.SIZE_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n: Control
	if content is Control:
		n = content
	else:
		n = UI.fit(UI.lbl(str(content), 18, UI.MUTED, "semi"), 0.7)
		n.horizontal_alignment = align
		n.custom_minimum_size = Vector2(w, 0)
	var cc = HBoxContainer.new()
	cc.alignment = [BoxContainer.ALIGNMENT_BEGIN, BoxContainer.ALIGNMENT_CENTER, BoxContainer.ALIGNMENT_END][align]
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not content is Control:
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cc.add_child(n)
	box.add_child(cc)
	return box


static func ledger_row(p: Dictionary, cb := Callable(), right: Array = [], hi := false) -> PanelContainer:
	# a player as one ledger line. right: cells after the role / bars, each [content, width] or just content (100 wide)
	var r = UI.upright(UI.panel((Color("fff1bf") if UI.light else Color(UI.accent, 0.22)) if hi else UI.CARD, 4, 14, 6))
	r.get_theme_stylebox("panel").border_color = UI.LINE
	r.get_theme_stylebox("panel").set_border_width_all(0)
	r.get_theme_stylebox("panel").border_width_bottom = 1
	r.custom_minimum_size = Vector2(0, 58)
	var h = UI.hb(14)
	h.add_child(UI.flag(p.nat, 30))
	var nv = UI.vb(-5)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nv.add_child(UI.lbl_fill("%s %s" % [p.fn, p.ln], 22, UI.TEXT, "semi"))
	var sub = MN.sub_line(p)
	var sc = UI.MUTED
	if p.inj > 0:
		sub = "Injured, %d days" % p.inj
		sc = UI.RED
	elif int(p.get("away", 0)) > 0:
		sub = "International duty until %s" % G.short_date(p.away)
		sc = UI.BLUE
	elif int(p.get("tired", 0)) > 0:
		sub = "Tired  ·  " + sub
		sc = UI.AMBER
	nv.add_child(UI.fit(UI.lbl_fill(sub, 15, sc), 0.7))
	h.add_child(nv)
	var rl = UI.lbl(W.role_label(p), 19, MN.role_ink(p), "xbold")
	h.add_child(cell(rl, COL_ROLE, HORIZONTAL_ALIGNMENT_LEFT))
	var bars = UI.hb(14)
	for g in 3:
		bars.add_child(cell(MN.gbar(MN.group_avg(p, g), 64), COL_BAR, HORIZONTAL_ALIGNMENT_LEFT))
	bars.visible = false
	h.add_child(bars)
	var ex = 0
	for c in right:
		ex += (int(c[1]) if c is Array else 100) + 14
	r.resized.connect(func(): bars.visible = bars_fit(r.size.x, ex))
	for c in right:
		if c is Array:
			h.add_child(cell(c[0], c[1], HORIZONTAL_ALIGNMENT_RIGHT if c.size() < 3 else c[2]))
		else:
			h.add_child(cell(c, 100))
	var rg = MN.ring(p, 46)
	h.add_child(cell(rg, COL_RATING, HORIZONTAL_ALIGNMENT_CENTER))
	r.add_child(h)
	if cb.is_valid():
		UI.tap(r, cb)
	return r


static func prow(p: Dictionary, cb := Callable(), right: Array = [], hi := false) -> PanelContainer:
	# one table style on every skin: fixed columns with full headings (Sudhi: no cryptic short forms)
	return ledger_row(p, cb, right, hi)
	# a player in one broadcast line: role-coloured rating block, flag, name, the four key attributes as
	# segment bars (when the row is wide enough), then any extra cells
	var r = UI.panel(Color(UI.accent, 0.22) if hi else Color(1, 1, 1, 0.055), 10, 0, 0)
	r.custom_minimum_size = Vector2(0, 56)
	var h = UI.hb(14)
	h.add_child(MN.rating_block(p, 104, 56, 36))
	h.add_child(UI.flag(p.nat, 30))
	var nv = UI.vb(-6)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nv.add_child(UI.lbl_fill(("%s %s" % [p.fn, p.ln]).to_upper(), 23, UI.TEXT, "xbold"))
	var sub = MN.sub_line(p)
	var sc = UI.MUTED
	if p.inj > 0:
		sub = "Injured, %d days" % p.inj
		sc = UI.RED
	elif int(p.get("away", 0)) > 0:
		sub = "International duty until %s" % G.short_date(p.away)
		sc = UI.BLUE
	elif int(p.get("tired", 0)) > 0:
		sub = "Tired  ·  " + sub
		sc = UI.AMBER
	nv.add_child(UI.lbl_fill(sub.to_upper(), 14, sc, "xbold"))
	h.add_child(nv)
	var stats = MN.stat_cols(p, 78)
	stats.visible = false
	h.add_child(stats)
	r.resized.connect(func(): stats.visible = r.size.x > 860)
	for c in right:
		if c is Control:
			c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(c)
		else:
			h.add_child(UI.lbl(str(c), 18, UI.MUTED, "xbold"))
	h.add_child(UI.sp(8, 0))
	r.add_child(h)
	if cb.is_valid():
		UI.tap(r, cb)
	return r


static func open_player(pid: int):
	UI.main.open("player", {"pid": pid})


static func opp(f: Dictionary, cid: int) -> int:
	return f.a if f.h == cid else f.h


static func won(f: Dictionary, cid: int) -> bool:
	return f.res != null and f.res.win_cid == cid


static func score_of(f: Dictionary, cid: int) -> String:
	if f.res == null:
		return ""
	var k = 0 if f.h == cid else 1
	var sc = f.res.scores[k]
	return "%d/%d" % [sc[0], sc[1]]


static func fx_row(f: Dictionary, cid: int, cb := Callable()) -> PanelContainer:
	var s = G.s
	var o = s.clubs[opp(f, cid)]
	var r = UI.panel(Color(1, 1, 1, 0.03), 10, 10, 6, UI.LINE)
	var h = UI.hb(10)
	var dl = UI.lbl(G.short_date(f.day), 16, UI.MUTED, "cond")
	dl.custom_minimum_size = Vector2(70, 0)
	h.add_child(dl)
	h.add_child(UI.badge(o, 30))
	var tv = UI.vb(-5)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.lbl_fill(("%s · " % f.stage if f.stage != "" else "") + o.name, 19, UI.TEXT, "semi"))
	tv.add_child(UI.lbl_fill("Home" if f.h == cid else "Away at %s" % o.ground, 14, UI.MUTED))
	h.add_child(tv)
	if f.res != null:
		h.add_child(UI.lbl("%s v %s" % [score_of(f, cid), score_of(f, o.id)], 17, UI.TEXT, "cond"))
		var w = won(f, cid)
		h.add_child(UI.chip("W" if w else "L", Color(UI.GREEN if w else UI.RED, 0.18), UI.GREEN if w else UI.RED, 16, 34))
	r.add_child(h)
	if cb.is_valid():
		UI.tap(r, cb)
	elif f.res != null:
		var ff = f
		UI.tap(r, func(): UI.main.open("match", {"fx": ff, "view": true}))
	return r


static func table_rows(v: VBoxContainer, lg: Dictionary, compact := false):
	var w = [30, 0, -40, -40, -40, -66, -50] if not compact else [26, 0, -34, -34, -60, -44]
	var head = ["#", "Team", "P", "W", "L", "NRR", "Pts"] if not compact else ["#", "Team", "P", "W", "NRR", "Pts"]
	v.add_child(UI.trow(head, w, {"head": true}))
	var st = SN.standings(lg)
	var spots = G.wcc_spots(lg)
	for i in st.size():
		var cid = st[i]
		var t = lg.table[cid]
		var c = G.s.clubs[cid]
		var nm = UI.hb(8)
		nm.add_child(UI.badge(c, 24))
		nm.add_child(UI.fit(UI.lbl_fill(c.short if compact else c.name, 18, UI.TEXT, "semi"), 0.8, "" if compact else UI.cshort(c.name)))
		var n = SN.nrr(t)
		var ns = ("+" if n >= 0 else "") + "%.2f" % n
		var cells = [str(i + 1), nm, str(t.p), str(t.w), str(t.l), ns, str(t.pts)] if not compact else [str(i + 1), nm, str(t.p), str(t.w), ns, str(t.pts)]
		var id = cid
		v.add_child(UI.trow(cells, w, {"hi": cid == G.s.user.club, "alt": i < 4, "cols": {0: UI.GOLD if i < spots else (UI.GREEN if i < 4 else UI.MUTED)}, "tap": func(): UI.main.open("clubview", {"cid": id})}))


static func table_legend(lg: Dictionary) -> Control:
	# what the coloured lines mean (Sudhi, 2026-12-19)
	var h = UI.hb(14)
	for e in [[UI.GOLD, "World Club Championship (%d)" % G.wcc_spots(lg)], [UI.GREEN, "Playoffs (top 4)"]]:
		var sw = ColorRect.new()
		sw.color = e[0]
		sw.custom_minimum_size = Vector2(14, 6)
		sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(sw)
		h.add_child(UI.lbl(e[1], 14, UI.MUTED))
	return h


static func mini_bar(frac: float, col: Color, w := 120.0) -> Control:
	var b = UI.bar(frac, col, 8)
	b.custom_minimum_size = Vector2(w, 8)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b
