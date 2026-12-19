extends "res://scripts/screens/screen.gd"
# Records (the all-time top three of each) and the hall of fame.

const RC = preload("res://scripts/records.gd")
const WC = preload("res://scripts/wcc.gd")

var tab := 0


func build():
	tab = int(args.get("tab", tab))
	var right = UI.seg(["Records", "Hall of fame", "Franchises"], tab, func(i):
		args["tab"] = i
		refresh(), 17, 7)
	right.custom_minimum_size = Vector2(480, 0)
	body.add_child(UI.topbar("Records", true, right))
	match tab:
		1: _hof()
		2: _clubs()
		_: _records()


func _card() -> Array:
	var p = UI.panel(Color(1, 1, 1, 0.045), 14, 14, 8)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(2)
	p.add_child(v)
	return [p, v]


func _records():
	var s = G.s
	var lists = RC.tables()
	var h = panes()
	var g = GridContainer.new()
	g.columns = 3
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	h.add_child(g)
	for k in lists:
		var cv = _card()
		cv[1].add_child(UI.caps(k, 14, UI.accent))
		if lists[k].is_empty():
			cv[1].add_child(UI.lbl("No one yet", 15, UI.DIM))
		for i in mini(3, lists[k].size()):
			var e = lists[k][i]
			var p = s.players[e[0]]
			var r = UI.hb(6)
			r.size_flags_vertical = Control.SIZE_EXPAND_FILL
			r.add_child(UI.flag(p.nat, 22))
			var nl = UI.lbl_fill(G.pname(p), 16, UI.GOLD if i == 0 else UI.TEXT, "semi")
			UI.fit(nl, 0.6)
			r.add_child(nl)
			r.add_child(UI.lbl(e[1], 16, UI.TEXT, "xbold"))
			var pid = e[0]
			UI.tap(r, func(): UI.main.open("player", {"pid": pid}))
			cv[1].add_child(r)
		g.add_child(cv[0])


func _hof():
	var s = G.s
	var h = panes()
	var lp = pane(0, 4)
	h.add_child(lp[0])
	var v = lp[1]
	var hof = s.get("hof", [])
	var newer = hof.filter(func(e): return int(e.year) > 0)
	var old = hof.filter(func(e): return int(e.year) == 0)
	v.add_child(UI.caps("Inducted in this career", 15, UI.accent))
	if newer.is_empty():
		v.add_child(UI.wrap("No one yet. A player goes in on retirement with %d franchise runs or %d wickets." % [RC.HOF_RUNS, RC.HOF_WKTS], 16, UI.DIM))
	for e in newer:
		v.add_child(_hof_row(e))
	v.add_child(UI.sp(0, 6))
	v.add_child(UI.caps("Greats of the game", 15, UI.accent))
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	for e in old:
		var r = UI.hb(8)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(UI.flag(e.nat, 24))
		r.add_child(UI.lbl_fill(e.name, 17, UI.TEXT, "semi"))
		g.add_child(r)
	v.add_child(g)


func _hof_row(e: Dictionary) -> Control:
	var r = UI.hb(8)
	r.add_child(UI.lbl(str(e.year), 16, UI.MUTED, "cond"))
	r.add_child(UI.flag(e.nat, 24))
	r.add_child(UI.lbl_fill(e.name, 17, UI.GOLD, "semi"))
	r.add_child(UI.lbl(e.why, 15, UI.MUTED))
	return r


func _clubs():
	# franchise records: most league titles and world titles
	var s = G.s
	var h = panes()
	var lp = pane(0, 3)
	h.add_child(lp[0])
	var v = lp[1]
	v.add_child(UI.trow(["", "Franchise", "League titles", "World titles"], [34, 0, -130, -130], {"head": true}))
	var ids = []
	for c in s.clubs:
		if c.get("titles", []).size() + c.get("wcc_titles", []).size() > 0:
			ids.append(c.id)
	ids.sort_custom(func(a, b):
		var ca = s.clubs[a]
		var cb = s.clubs[b]
		var ta = ca.get("titles", []).size() + ca.get("wcc_titles", []).size() * 2
		var tb = cb.get("titles", []).size() + cb.get("wcc_titles", []).size() * 2
		return ta > tb)
	for i in ids.size():
		var c = s.clubs[ids[i]]
		var nm = UI.hb(8)
		nm.add_child(UI.badge(c, 24))
		nm.add_child(UI.lbl_fill(c.name, 17, UI.TEXT, "semi"))
		var id = c.id
		v.add_child(UI.trow([str(i + 1), nm, str(c.get("titles", []).size()), str(c.get("wcc_titles", []).size())], [34, 0, -130, -130],
			{"hi": c.id == s.user.club, "tap": func(): UI.main.open("clubview", {"cid": id})}))
