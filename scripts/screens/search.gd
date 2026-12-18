extends "res://scripts/screens/screen.gd"
# Player search: everyone in the game, or the auction pool, filtered by role and sorted.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")

const ROLES = ["All", "BAT", "WK", "AR", "PACE", "SPIN"]
var role := 0
var sort_k := 0
var query := ""


func build():
	var s = G.s
	var pool = args.get("list", "") == "pool"
	body.add_child(UI.topbar("Auction pool" if pool else "Player search"))
	var bar = UI.hb(10)
	var q = UI.input(query, "Name", func(t):
		query = t
		_fill())
	q.custom_minimum_size = Vector2(240, 54)
	bar.add_child(q)
	bar.add_child(UI.seg(ROLES, role, func(i):
		role = i
		refresh(), 15, 6))
	bar.add_child(UI.seg(["Overall", "Value", "Age", "Potential"], sort_k, func(i):
		sort_k = i
		refresh(), 15, 6))
	body.add_child(UI.margin(bar, 20, 4, 20, 6))
	var h = panes()
	var pv = pane(0, 3)
	h.add_child(pv[0])
	set_meta("list", pv[1])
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
			var k = p.role if p.role != "BOWL" else ("SPIN" if W.is_spin(p) else "PACE")
			if k != ROLES[role]:
				continue
		if ql != "" and not ("%s %s" % [p.fn, p.ln]).to_lower().contains(ql):
			continue
		ps.append(p)
	match sort_k:
		0: ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
		1: ps.sort_custom(func(a, b): return G.value(a) > G.value(b))
		2: ps.sort_custom(func(a, b): return G.age(a) < G.age(b))
		3: ps.sort_custom(func(a, b): return a.pot > b.pot)
	v.add_child(UI.caps("%d players%s" % [ps.size(), " (first 80 shown)" if ps.size() > 80 else ""], 14, UI.DIM))
	for p in ps.slice(0, 80):
		var extra = [G.money(G.value(p))]
		if p.club >= 0:
			extra.insert(0, UI.badge(s.clubs[p.club], 24))
		var id = p.id
		v.add_child(CW.prow(p, func(): CW.open_player(id), extra))
