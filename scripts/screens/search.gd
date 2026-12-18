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


func build():
	var s = G.s
	var pool = args.get("list", "") == "pool"
	body.add_child(UI.topbar("Auction pool" if pool else "Player search"))
	var h = UI.hb(16)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(UI.margin(h, 20, 8, 20, 10))
	body.get_child(body.get_child_count() - 1).size_flags_vertical = Control.SIZE_EXPAND_FILL
	# ---- left: big role tabs with counts, then the sort
	var ids = s.pool if pool else s.players.keys()
	var n = {"All": 0, "BAT": 0, "WK": 0, "AR": 0, "PACE": 0, "SPIN": 0}
	for pid in ids:
		var p = s.players[pid]
		if p.get("retired", false):
			continue
		n["All"] += 1
		n[_kind(p)] += 1
	var lv = UI.vb(6)
	lv.custom_minimum_size = Vector2(150, 0)
	for i in ROLES.size():
		var on = i == role
		var t = UI.panel(UI.accent if on else MN.PANEL, 12, 18, 4)
		t.custom_minimum_size = Vector2(0, 48)
		var th = UI.hb(6)
		th.add_child(UI.lbl_fill(ROLES[i].to_upper(), 26, UI.on_color(UI.accent) if on else MN.INK, "xbold"))
		th.add_child(UI.lbl(str(n[ROLES[i]]), 17, UI.on_color(UI.accent) if on else MN.FAINT, "xbold"))
		t.add_child(th)
		var idx = i
		UI.tap(t, func():
			role = idx
			refresh(), true)
		lv.add_child(t)
	lv.add_child(UI.sp(0, 6))
	lv.add_child(UI.lbl("SORT", 15, MN.SOFT, "xbold"))
	var names = ["Overall", "Value", "Age", "Potential"]
	var sb = UI.panel(Color(0, 0, 0, 0.35), 10, 14, 4)
	sb.add_child(UI.lbl(names[sort_k].to_upper() + "  ▾", 22, MN.INK, "xbold"))
	UI.tap(sb, func():
		sort_k = (sort_k + 1) % names.size()
		refresh(), true)
	lv.add_child(sb)
	h.add_child(lv)
	# ---- middle: name box and the list
	var mv = UI.vb(8)
	mv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var q = UI.input(query, "Search by name", func(t):
		query = t
		_fill())
	q.custom_minimum_size = Vector2(0, 50)
	mv.add_child(q)
	var lst = UI.vb(6)
	var sc2 = UI.scroll(lst)
	mv.add_child(sc2)
	h.add_child(mv)
	set_meta("list", lst)
	# ---- right: your auction, when looking at the pool
	if pool:
		var c = G.uc()
		var lg = G.ul()
		var rp = UI.panel(MN.PANEL, 16, 22, 14)
		rp.custom_minimum_size = Vector2(300, 0)
		rp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var rv = UI.vb(10)
		rp.add_child(UI.scroll(rv))
		rv.add_child(MN.tag("Your auction", UI.GOLD, 18))
		rv.add_child(MN.fact("Purse", G.money(c.purse), UI.GOLD, 34))
		rv.add_child(MN.fact("Squad", "%d of %d-%d" % [c.players.size(), G.SQUAD_MIN, G.SQUAD_MAX], MN.INK, 32))
		var cn = AU.counts(c)
		rv.add_child(MN.fact("Overseas", "%d of %d" % [cn.os, lg.overseas_squad], MN.INK, 32))
		rv.add_child(UI.lbl("NEEDS", 15, MN.SOFT, "xbold"))
		var need = UI.hb(4)
		var any = false
		for kk in ["BAT", "WK", "AR", "PACE", "SPIN"]:
			if cn[kk] < AU.TARGET[kk]:
				any = true
				need.add_child(UI.chip("%s +%d" % [kk, AU.TARGET[kk] - cn[kk]], Color(UI.AMBER, 0.16), UI.AMBER, 16))
		if not any:
			need.add_child(UI.lbl("Balanced squad", 17, UI.GREEN, "semi"))
		rv.add_child(need)
		if not lg.auction_done and s.auction == null:
			rv.add_child(UI.lbl(("Auction on %s" % G.fmt_date(SN.auction_day(lg))).to_upper(), 15, MN.SOFT, "xbold"))
		h.add_child(rp)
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
	v.add_child(MN.tag("%d players%s" % [ps.size(), "  //  first 80 shown" if ps.size() > 80 else ""], UI.GOLD, 16))
	for p in ps.slice(0, 80):
		var extra = [MN.price(G.money(G.value(p)), 22, 110)]
		if p.club >= 0:
			extra.insert(0, UI.badge(s.clubs[p.club], 30))
		var id = p.id
		v.add_child(CW.prow(p, func(): CW.open_player(id), extra))
