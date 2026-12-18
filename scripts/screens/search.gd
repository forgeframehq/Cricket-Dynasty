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
var query := ""


func _kind(p: Dictionary) -> String:
	return p.role if p.role != "BOWL" else ("SPIN" if W.is_spin(p) else "PACE")


func _folder_tab(text: String, count: int, on: bool, cb: Callable) -> PanelContainer:
	# a folder tab: rounded on top, the open one joins the table below
	var t = UI.upright(UI.panel(UI.CARD if on else UI.CARD2, 12, 20, 6))
	var sb = t.get_theme_stylebox("panel")
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.border_color = UI.LINE
	sb.set_border_width_all(1)
	sb.border_width_bottom = 0 if on else 1
	var th = UI.hb(10)
	th.add_child(UI.lbl(text.to_upper(), 26, UI.TEXT if on else UI.MUTED, "xbold"))
	th.add_child(UI.lbl(str(count), 22, UI.TEXT if on else UI.MUTED, "xbold"))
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
	tabs.add_child(UI.sp(8, 0))
	var names = ["overall", "value", "age", "potential"]
	var sb = UI.lbl("sort: %s ▾" % names[sort_k], 20, UI.MUTED, "semi")
	sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.tap(sb, func():
		sort_k = (sort_k + 1) % names.size()
		refresh(), true)
	tabs.add_child(sb)
	var q = UI.input(query, "Search by name", func(t):
		query = t
		_fill())
	q.custom_minimum_size = Vector2(0, 46)
	q.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tabs.add_child(q)
	mv.add_child(tabs)
	var table = UI.upright(UI.panel(UI.CARD, 4, 0, 4, UI.LINE))
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tv = UI.vb(0)
	tv.add_child(CW.ledger_head([["", 30], ["Value" if not pool else "Base price", 110]]) if UI.light else UI.sp(0, 2))
	var lst = UI.vb(0 if UI.light else 6)
	tv.add_child(UI.scroll(lst))
	table.add_child(tv)
	mv.add_child(table)
	set_meta("list", lst)
	# ---- right: your auction sums, when looking at the pool
	if pool:
		var c = G.uc()
		var lg = G.ul()
		var rv = UI.vb(8)
		rv.custom_minimum_size = Vector2(320, 0)
		rv.add_child(MN.tag("Your auction sums", UI.RED, 22))
		var cn = AU.counts(c)
		var kept = 0
		for pid in c.players:
			kept += s.players[pid].price
		for it in [["Purse", G.money(c.purse)], ["Kept (%d players)" % c.players.size(), G.money(kept)],
				["Squad slots left", "%d to %d" % [max(0, G.SQUAD_MIN - c.players.size()), max(0, G.SQUAD_MAX - c.players.size())]],
				["Overseas", "%d of %d" % [cn.os, lg.overseas_squad]]]:
			rv.add_child(UI.kv(it[0], it[1], UI.TEXT, 22))
			rv.add_child(UI.divider())
		rv.add_child(UI.sp(0, 10))
		rv.add_child(MN.tag("We need", UI.RED, 22))
		var labels = {"BAT": "batters", "WK": "a keeper", "AR": "all-rounders", "PACE": "pace bowlers", "SPIN": "a spinner"}
		for kk in ["BAT", "WK", "AR", "PACE", "SPIN"]:
			var ok = cn[kk] >= AU.TARGET[kk]
			var row = UI.hb(10)
			row.add_child(UI.icon("square-check" if ok else "square", 26, UI.GREEN if ok else UI.MUTED))
			row.add_child(UI.lbl("%s  (%d of %d)" % [labels[kk], cn[kk], AU.TARGET[kk]], 21, UI.MUTED if ok else UI.TEXT, "semi"))
			rv.add_child(row)
		if not lg.auction_done and s.auction == null:
			rv.add_child(UI.sp(0, 10))
			rv.add_child(UI.lbl("Auction on %s" % G.fmt_date(SN.auction_day(lg)), 18, UI.MUTED, "semi"))
		h.add_child(rv)
	_fill()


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
		if role > 0:
			if _kind(p) != ROLES[role]:
				continue
		if ql != "" and not ("%s %s" % [p.fn, p.ln]).to_lower().contains(ql):
			continue
		ps.append(p)
	match sort_k:
		0: ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
		1: ps.sort_custom(func(a, b): return G.value(a) > G.value(b))
		2: ps.sort_custom(func(a, b): return G.age(a) < G.age(b))
		3: ps.sort_custom(func(a, b): return a.pot > b.pot)
	for p in ps.slice(0, 80):
		var extra = [MN.price(G.money(G.value(p)), 22, 110)]
		extra.insert(0, UI.badge(s.clubs[p.club], 30) if p.club >= 0 else UI.sp(30, 30))
		var id = p.id
		v.add_child(CW.prow(p, func(): CW.open_player(id), extra))
	if ps.size() > 80:
		v.add_child(UI.margin(UI.lbl("%d players: the first 80 shown. Narrow it with a role or a name." % ps.size(), 16, UI.MUTED), 14, 8, 14, 8))
