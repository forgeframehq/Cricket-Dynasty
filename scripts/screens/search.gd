extends "res://scripts/screens/screen.gd"
# Player search: everyone in the game, or the auction pool, filtered by role and sorted.

const CW = preload("res://scripts/cw.gd")
const SN = preload("res://scripts/season.gd")
const W = preload("res://scripts/world.gd")
const MN = preload("res://scripts/mn.gd")
const AU = preload("res://scripts/auction.gd")

const ROLES = ["All", "BAT", "WK", "AR", "PACE", "SPIN"]
var role := 0
var sort_k := 0
var sort_up := false      # ▲ smallest first / ▼ biggest first (age: youngest first on ▼)
var query := ""
# the filter drawer (Sudhi 2026-12-19: search by rating and attributes)
var f_ovr := 0                # rating at least (0 = any)
var f_age := 0                # 0 any, 1 under 25, 2 25-31, 3 32 and over
var f_os := 0                 # 0 any, 1 home players, 2 overseas
var f_nat := ""
var f_price := 0              # most you would pay (base price), 0 = any
var f_attr: Array = []        # [[key, least], ...]
const ATTR_KEYS = ["tec", "pow", "tim", "run", "vpa", "vsp", "spd", "acc", "mov", "var", "dth", "cat", "thr", "agi", "kee", "cmp", "tem", "fit"]
const ATTR_LABEL = {"spd": "Pace / Turn", "mov": "Movement / Drift"}


func _kind(p: Dictionary) -> String:
	return p.role if p.role != "BOWL" else ("SPIN" if W.is_spin(p) else "PACE")


func _folder_tab(text: String, count: int, on: bool, cb: Callable) -> PanelContainer:
	# a folder tab: rounded on top, the open one joins the table below
	var t = UI.upright(UI.panel(UI.CARD if on else UI.CARD2, 12, 11, 6))
	var sb = t.get_theme_stylebox("panel")
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.border_color = UI.LINE
	sb.set_border_width_all(1)
	sb.border_width_bottom = 0 if on else 1
	var th = UI.hb(7)
	th.add_child(UI.lbl(text.to_upper(), 22, UI.TEXT if on else UI.MUTED, "xbold"))
	var cl = UI.lbl(str(count), 18, UI.TEXT if on else UI.MUTED, "xbold")
	if not on:
		cl.add_to_group("tab_count")
	th.add_child(cl)
	t.add_child(th)
	UI.tap(t, cb, true)
	return t


func build():
	var s = G.s
	var pool = args.get("list", "") == "pool"
	body.add_child(UI.topbar("Auction pool" if pool else "Player search"))
	var ids = s.pool if pool else s.players.keys()
	var n = {"All": 0, "BAT": 0, "WK": 0, "AR": 0, "PACE": 0, "SPIN": 0}
	for pid in ids:
		var p = s.players[pid]
		if p.get("retired", false):
			continue
		n["All"] += 1
		n[_kind(p)] += 1
	var h = UI.hb(20)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(UI.margin(h, 20, 10, 20, 12))
	body.get_child(body.get_child_count() - 1).size_flags_vertical = Control.SIZE_EXPAND_FILL
	# ---- left: folder tabs, sort and name, then the ledger
	var mv = UI.vb(0)
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(mv)
	var tabs = UI.hb(6)
	for i in ROLES.size():
		var idx = i
		tabs.add_child(_folder_tab(ROLES[i], n[ROLES[i]], i == role, func():
			role = idx
			refresh()))
	var nsl = G.shortlist().filter(func(id): return id in ids).size()
	tabs.add_child(_folder_tab("★", nsl, role == ROLES.size(), func():
		role = ROLES.size()
		refresh()))
	tabs.add_child(UI.sp(8, 0))
	var names = ["overall", "value", "age", "potential"]
	var sb = UI.lbl("%s ▾" % names[sort_k], 18, UI.MUTED, "semi")
	sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.tap(sb, func():
		sort_k = (sort_k + 1) % names.size()
		refresh(), true)
	tabs.add_child(sb)
	# the order: tap to flip between highest first and lowest first (Sudhi 2026-12-19)
	var od = UI.panel(Color(1, 1, 1, 0.06), 10, 10, 4)
	od.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	od.add_child(UI.lbl("▲" if sort_up else "▼", 20, UI.TEXT, "xbold"))
	UI.tap(od, func():
		sort_up = not sort_up
		refresh(), true)
	tabs.add_child(od)
	var q = UI.input(query, "Search", func(t):
		query = t
		_fill())
	q.custom_minimum_size = Vector2(90, 46)
	q.add_theme_font_size_override("font_size", 20)
	q.get_theme_stylebox("normal").content_margin_left = 12
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tabs.add_child(q)
	var nf = _filter_count()
	var fb = UI.panel(Color(UI.accent, 0.22) if nf > 0 else Color(1, 1, 1, 0.06), 12, 12, 6)
	fb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fh = UI.hb(6)
	fh.add_child(UI.icon("sliders-horizontal", 24, UI.TEXT))
	if nf > 0:
		fh.add_child(UI.lbl(str(nf), 18, UI.TEXT, "xbold"))
	fb.add_child(fh)
	UI.tap(fb, _filters, true)
	tabs.add_child(fb)
	mv.add_child(tabs)
	_squeeze_tabs.call_deferred(tabs, mv, sb)
	var table = UI.upright(UI.panel(UI.CARD, 4, 0, 4, UI.LINE))
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tv = UI.vb(0)
	tv.add_child(CW.ledger_head([["", 34], ["Scouts' value", 130], ["Base price", 104]] if pool else [["", 34], ["", 30], ["Value", 104]]))
	var lst = UI.vb(0)
	tv.add_child(UI.scroll(lst))
	table.add_child(tv)
	mv.add_child(table)
	set_meta("list", lst)
	# ---- right: your auction sums, when looking at the pool
	if pool:
		var c = G.uc()
		var lg = G.ul()
		var rv = UI.vb(8)
		rv.custom_minimum_size = Vector2(270, 0)
		rv.add_child(MN.tag("Your auction", UI.RED, 20))
		var cn = AU.counts(c)
		var kept = 0
		for pid in c.players:
			kept += s.players[pid].price
		for it in [["Purse", G.money(c.purse)], ["Kept (%d players)" % c.players.size(), G.money(kept)],
				["Squad slots left", "%d to %d" % [max(0, G.SQUAD_MIN - c.players.size()), max(0, G.SQUAD_MAX - c.players.size())]],
				["Overseas", "%d of %d" % [cn.os, lg.overseas_squad]]]:
			rv.add_child(UI.kv(it[0], it[1], UI.TEXT, 18))
			rv.add_child(UI.divider())
		rv.add_child(UI.sp(0, 10))
		rv.add_child(MN.tag("We need", UI.RED, 20))
		var labels = {"BAT": "batters", "WK": "a keeper", "AR": "all-rounders", "PACE": "pace bowlers", "SPIN": "a spinner"}
		for kk in ["BAT", "WK", "AR", "PACE", "SPIN"]:
			var ok = cn[kk] >= AU.TARGET[kk]
			var row = UI.hb(10)
			row.add_child(UI.icon("square-check" if ok else "square", 24, UI.GREEN if ok else UI.MUTED))
			row.add_child(UI.lbl_fill("%s  (%d of %d)" % [labels[kk], cn[kk], AU.TARGET[kk]], 18, UI.MUTED if ok else UI.TEXT, "semi"))
			rv.add_child(row)
		if not lg.auction_done and s.auction == null:
			rv.add_child(UI.sp(0, 10))
			rv.add_child(UI.lbl("Auction on %s" % G.fmt_date(SN.auction_day(lg)), 18, UI.MUTED, "semi"))
		h.add_child(rv)
	_fill()


func _squeeze_tabs(tabs: Control, mv: Control, sb: Control):
	# on narrower screens (or big text) the tab counts make way, then sort/search/filters drop to a second row,
	# so the page never runs off the screen. Measured against the screen, not mv (mv grows with its content).
	if not is_instance_valid(tabs):
		return
	var h = mv.get_parent()
	var too_wide = func():
		var right_edge = get_viewport_rect().size.x * 0.97 - 40
		return h.global_position.x + h.get_combined_minimum_size().x > right_edge
	if too_wide.call():
		for l in tabs.find_children("*", "Label", true, false):
			if l.is_in_group("tab_count"):
				l.visible = false
		await get_tree().process_frame
		await get_tree().process_frame
		if not is_instance_valid(tabs):
			return
	if too_wide.call():
		var row2 = UI.hb(8)
		var start = sb.get_index() - 1      # the spacer before the sort label
		var move = []
		for i in range(start, tabs.get_child_count()):
			move.append(tabs.get_child(i))
		for ch in move:
			tabs.remove_child(ch)
			row2.add_child(ch)
		mv.add_child(row2)
		mv.move_child(row2, tabs.get_index() + 1)
		mv.add_theme_constant_override("separation", 6)


func _star(pid: int) -> Control:
	# tap the star to put him on (or take him off) your shortlist
	var on = G.is_short(pid)
	var st = UI.icon("star-f" if on else "star", 26, UI.GOLD if on else UI.DIM)
	st.custom_minimum_size = Vector2(34, 40)
	UI.tap(st, func():
		var now = G.toggle_short(pid)
		UI.toast("Added to your shortlist" if now else "Taken off your shortlist", UI.GOLD if now else UI.MUTED)
		refresh(), true)
	return st


func _seen_ovr(p: Dictionary) -> float:
	# the rating as your scouts see it (middle of the range)
	var t = CW.range_text(W.ovr(p), p).split("-")
	return (float(t[0]) + float(t[-1])) * 0.5


func _seen(p: Dictionary, k: String) -> float:
	var rr = CW.r_range(p, k)
	return (rr.x + rr.y) * 0.5


func _passes(p: Dictionary, pool: bool) -> bool:
	if f_ovr > 0 and _seen_ovr(p) < f_ovr:
		return false
	var age = G.age(p)
	if (f_age == 1 and age >= 25) or (f_age == 2 and (age < 25 or age > 31)) or (f_age == 3 and age < 32):
		return false
	if f_os > 0:
		var os = W.overseas(p, G.ul())
		if (f_os == 1 and os) or (f_os == 2 and not os):
			return false
	if f_nat != "" and p.nat != f_nat:
		return false
	if f_price > 0 and (AU.base_price(p, G.ul()) if pool else G.value(p)) > f_price:
		return false
	for fa in f_attr:
		if _seen(p, fa[0]) < fa[1]:
			return false
	return true


func _filter_count() -> int:
	return int(f_ovr > 0) + int(f_age > 0) + int(f_os > 0) + int(f_nat != "") + int(f_price > 0) + f_attr.size()


func _attr_name(k: String) -> String:
	return ATTR_LABEL.get(k, W.R_NAMES[k])


func _filters():
	UI.main.open_drawer("Find players", func(v): _filter_body(v))


func _redraw_filters():
	refresh()
	_filters()


func _filter_body(v: VBoxContainer):
	var s = G.s
	var pool = args.get("list", "") == "pool"
	v.add_child(UI.caps("Rating at least: %s" % ("any" if f_ovr == 0 else str(f_ovr)), 15, UI.accent))
	v.add_child(UI.slider(0, 90, f_ovr, 1, func(x):
		f_ovr = int(x)
		_redraw_filters(), true))
	v.add_child(UI.caps("Age", 15, UI.accent))
	v.add_child(UI.seg(["Any", "Under 25", "25-31", "32+"], f_age, func(i):
		f_age = i
		_redraw_filters(), 16, 7))
	v.add_child(UI.caps("Overseas", 15, UI.accent))
	v.add_child(UI.seg(["Any", "Home", "Overseas"], f_os, func(i):
		f_os = i
		_redraw_filters(), 16, 7))
	v.add_child(UI.caps("Nationality", 15, UI.accent))
	var nc = UI.chip((f_nat if f_nat != "" else "Any nation") + "  ▾", Color(1, 1, 1, 0.07), UI.TEXT, 18)
	UI.tap(nc, func():
		var nats = {}
		for pid in (s.pool if pool else s.players.keys()):
			if not s.players[pid].get("retired", false):
				nats[s.players[pid].nat] = true
		var list = nats.keys()
		list.sort()
		UI.sheet("Nationality", func(sv):
			var grid = GridContainer.new()
			grid.columns = 3
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			for nat in [""] + list:
				var n2 = nat
				var ch = UI.panel(Color(UI.accent, 0.25) if nat == f_nat else Color(1, 1, 1, 0.06), 10, 12, 8)
				ch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var hh = UI.hb(8)
				if nat != "":
					hh.add_child(UI.flag(nat, 24))
				hh.add_child(UI.fit(UI.lbl_fill(nat if nat != "" else "Any nation", 17, UI.TEXT, "semi"), 0.7))
				ch.add_child(hh)
				UI.tap(ch, func():
					f_nat = n2
					UI.close_sheet()
					_redraw_filters())
				grid.add_child(ch)
			sv.add_child(grid)), true)
	v.add_child(nc)
	var top_price = 0
	for pid in s.pool:
		top_price = max(top_price, AU.base_price(s.players[pid], G.ul()) if pool else G.value(s.players[pid]))
	if top_price > 0:
		v.add_child(UI.caps(("Base price up to: %s" if pool else "Value up to: %s") % ("any" if f_price == 0 else G.money(f_price)), 15, UI.accent))
		v.add_child(UI.slider(0, top_price, f_price, max(1, top_price / 40), func(x):
			f_price = int(x)
			_redraw_filters(), true))
	v.add_child(UI.caps("Attributes", 15, UI.accent))
	for i in f_attr.size():
		var idx = i
		var row = UI.hb(8)
		var an = UI.lbl_fill(_attr_name(f_attr[i][0]), 18, UI.TEXT, "semi")
		row.add_child(an)
		row.add_child(UI.seg(["12+", "14+", "16+", "18+"], [12, 14, 16, 18].find(f_attr[i][1]), func(j):
			f_attr[idx][1] = [12, 14, 16, 18][j]
			_redraw_filters(), 15, 6))
		var x = UI.icon("x", 22, UI.MUTED)
		x.custom_minimum_size = Vector2(32, 40)
		UI.tap(x, func():
			f_attr.remove_at(idx)
			_redraw_filters(), true)
		row.add_child(x)
		v.add_child(row)
	if f_attr.size() < 4:
		var add = UI.chip("+  Add an attribute", Color(1, 1, 1, 0.07), UI.TEXT, 17)
		UI.tap(add, func():
			UI.sheet("Attribute", func(sv):
				var grid = GridContainer.new()
				grid.columns = 3
				grid.add_theme_constant_override("h_separation", 8)
				grid.add_theme_constant_override("v_separation", 8)
				for k in ATTR_KEYS:
					var k2 = k
					var ch = UI.panel(Color(1, 1, 1, 0.06), 10, 12, 8)
					ch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					ch.add_child(UI.fit(UI.lbl_fill(_attr_name(k), 17, UI.TEXT, "semi"), 0.7))
					UI.tap(ch, func():
						f_attr.append([k2, 15])
						UI.close_sheet()
						_redraw_filters())
					grid.add_child(ch)
				sv.add_child(grid)), true)
		v.add_child(add)
	v.add_child(UI.sp(0, 8))
	var n = get_meta("count", 0)
	v.add_child(UI.btn("Show %d players" % n, UI.close_sheet, "primary", "check", 56))
	if _filter_count() > 0:
		v.add_child(UI.btn("Clear filters", func():
			f_ovr = 0
			f_age = 0
			f_os = 0
			f_nat = ""
			f_price = 0
			f_attr = []
			_redraw_filters(), "ghost", "", 50))


func _fill():
	var v = get_meta("list", null)
	if v == null or not is_instance_valid(v):
		return
	for c in v.get_children():
		c.queue_free()
	var s = G.s
	var pool = args.get("list", "") == "pool"
	var ids = s.pool if pool else s.players.keys()
	var ps = []
	var ql = query.strip_edges().to_lower()
	for pid in ids:
		var p = s.players[pid]
		if p.get("retired", false):
			continue
		if role == ROLES.size():
			if not G.is_short(pid):
				continue
		elif role > 0:
			if _kind(p) != ROLES[role]:
				continue
		if not _passes(p, pool):
			continue
		if ql != "" and not ("%s %s" % [p.fn, p.ln]).to_lower().contains(ql):
			continue
		ps.append(p)
	set_meta("count", ps.size())
	match sort_k:
		0: ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
		1: ps.sort_custom(func(a, b): return G.value(a) > G.value(b))
		2: ps.sort_custom(func(a, b): return G.age(a) < G.age(b))
		3: ps.sort_custom(func(a, b): return CW.pot_stars(a).y > CW.pot_stars(b).y)
	if sort_up:
		ps.reverse()
	var lg = G.ul()
	for p in ps.slice(0, 80):
		var id = p.id
		var extra = [[_star(id), 34, HORIZONTAL_ALIGNMENT_CENTER]]
		if pool:
			var sv = G.scout_value(p, lg)
			extra.append([G.money_range(sv.x, sv.y), 130])
			extra.append([MN.price(G.money(AU.base_price(p, lg)), 20, 100), 104])
		else:
			extra.append([UI.badge(s.clubs[p.club], 30) if p.club >= 0 else UI.sp(30, 30), 30, HORIZONTAL_ALIGNMENT_CENTER])
			extra.append([MN.price(G.money(G.value(p)), 20, 100), 104])
		v.add_child(CW.prow(p, func(): CW.open_player(id), extra))
	if ps.size() > 80:
		v.add_child(UI.margin(UI.lbl("%d players: the first 80 shown. Narrow it with a role or a name." % ps.size(), 16, UI.MUTED), 14, 8, 14, 8))
