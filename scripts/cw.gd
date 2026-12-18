extends RefCounted
# Cricket widgets shared by the screens: player rows, fixture lines, mini tables.

const W = preload("res://scripts/world.gd")
const SN = preload("res://scripts/season.gd")
const MN = preload("res://scripts/mn.gd")

const ROLE_COL = {"OPN": "38bdf8", "ANC": "60a5fa", "FIN": "f472b6", "WK": "a78bfa", "AR-P": "34d399", "AR-S": "2dd4bf", "PACE": "f87171", "SPIN": "fbbf24"}


static func known(p: Dictionary) -> bool:
	return G.know(p) >= 0.999


static func span(p: Dictionary) -> int:
	# how wide a range the user sees, in 1-20 attribute points (0 = exact)
	return int(round((1.0 - G.know(p)) * 8.0))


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


static func prow(p: Dictionary, cb := Callable(), right: Array = [], hi := false) -> PanelContainer:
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
	nv.add_child(UI.lbl_fill(("%s %s" % [p.fn, p.ln]).to_upper(), 23, MN.INK, "xbold"))
	var sub = MN.sub_line(p)
	var sc = MN.SOFT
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
			h.add_child(UI.lbl(str(c), 18, MN.SOFT, "xbold"))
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
	for i in st.size():
		var cid = st[i]
		var t = lg.table[cid]
		var c = G.s.clubs[cid]
		var nm = UI.hb(8)
		nm.add_child(UI.badge(c, 24))
		nm.add_child(UI.lbl_fill(c.short if compact else c.name, 18, UI.TEXT, "semi"))
		var n = SN.nrr(t)
		var ns = ("+" if n >= 0 else "") + "%.2f" % n
		var cells = [str(i + 1), nm, str(t.p), str(t.w), str(t.l), ns, str(t.pts)] if not compact else [str(i + 1), nm, str(t.p), str(t.w), ns, str(t.pts)]
		var id = cid
		v.add_child(UI.trow(cells, w, {"hi": cid == G.s.user.club, "alt": i < 4, "cols": {0: UI.GREEN if i < 4 else UI.MUTED}, "tap": func(): UI.main.open("clubview", {"cid": id})}))


static func mini_bar(frac: float, col: Color, w := 120.0) -> Control:
	var b = UI.bar(frac, col, 8)
	b.custom_minimum_size = Vector2(w, 8)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b
