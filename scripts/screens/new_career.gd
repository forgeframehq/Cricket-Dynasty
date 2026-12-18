extends "res://scripts/screens/screen.gd"
# New career: your name and nation, then a league, then a franchise. The world is made up fresh each time
# (every team, player and ground is fictional); "New names" rolls a different one.

const W = preload("res://scripts/world.gd")
const NM = preload("res://scripts/names.gd")

var step := 0
var world = null
var seed_v := 0
var mname := ""
var mnat := "India"
var lg_i := 0
var club_i := -1
var year := 2027


func build():
	chrome = false
	if world == null:
		_roll()
	body.add_child(UI.topbar(["New career", "Pick a league", "Pick your franchise"][step]))
	var h = panes()
	match step:
		0: _you(h)
		1: _leagues(h)
		2: _clubs(h)


func _roll():
	var r = RandomNumberGenerator.new()
	seed_v = randi()
	r.seed = seed_v
	world = W.new_world(r, year)
	club_i = -1


func _you(h: HBoxContainer):
	var pv = pane(520)
	h.add_child(pv[0])
	var v = pv[1]
	v.add_child(UI.caps("Head coach", 18, UI.accent))
	v.add_child(UI.input(mname, "Your name", func(t): mname = t))
	v.add_child(UI.sp(0, 6))
	v.add_child(UI.caps("Your nation", 18, UI.accent))
	var g = GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for n in NM.NATS.keys():
		var on = n == mnat
		var b = UI.panel(Color(UI.accent, 0.22) if on else Color(1, 1, 1, 0.04), 10, 10, 6, Color(UI.accent, 0.7) if on else UI.LINE)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bh = UI.hb(8)
		bh.add_child(UI.flag(n, 26))
		bh.add_child(UI.lbl_fill(n, 17, UI.TEXT if on else UI.MUTED, "semi"))
		b.add_child(bh)
		var nn = n
		UI.tap(b, func():
			mnat = nn
			refresh(), true)
		g.add_child(b)
	v.add_child(g)
	var rv = pane()
	h.add_child(rv[0])
	var r = rv[1]
	r.add_child(UI.caps("How it works", 18, UI.GOLD))
	for line in ["Every team, player and ground in Cricket Dynasty is made up.",
			"Four T20 leagues around the world, eight franchises each. Fourteen league games, then the top four go to the playoffs.",
			"Each year starts with an auction. You keep the players under contract and bid for the rest.",
			"In your matches you set the plan at every over break: who bowls, the field, how each batter plays.",
			"The owner sets a goal each season. Miss it twice and you are out of a job. Do well and bigger franchises call."]:
		r.add_child(UI.wrap("•  " + line, 19, UI.MUTED))
	r.add_child(UI.sp(0, 8))
	r.add_child(UI.btn("Next", func():
		if mname.strip_edges() == "":
			UI.toast("Type your name first", UI.AMBER)
			return
		step = 1
		refresh(), "primary", "chevron-right"))


func _leagues(h: HBoxContainer):
	for li in world.leagues.size():
		var L = world.leagues[li]
		var p = UI.panel(UI.CARD, 18, 16, 14, Color(UI.accent, 0.6) if li == lg_i else UI.LINE)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v = UI.vb(8)
		var top = UI.hb(10)
		top.add_child(UI.flag(L.country, 40))
		top.add_child(UI.caps(L.country, 17, UI.MUTED))
		v.add_child(top)
		v.add_child(UI.wrap(L.name, 26, UI.TEXT, "xbold"))
		v.add_child(UI.chip(L.short, Color(UI.accent, 0.16), UI.accent, 16))
		v.add_child(UI.sp(0, 4))
		v.add_child(UI.kv("Level", ["", "Rising", "Established", "Elite"][L.tier], UI.GOLD if L.tier == 3 else UI.TEXT, 18))
		v.add_child(UI.kv("Purse", G_money(L.purse), UI.TEXT, 18))
		v.add_child(UI.kv("Overseas", "%d in the XI" % L.overseas_xi, UI.TEXT, 18))
		v.add_child(UI.wrap(["", "Small budgets and young talent. The easiest owners to please.", "Good crowds and strong squads.", "The biggest stage: the richest purse and the best players."][L.tier], 16, UI.DIM))
		var sp = Control.new()
		sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(sp)
		var idx = li
		v.add_child(UI.btn("Choose", func():
			lg_i = idx
			club_i = -1
			step = 2
			refresh(), "primary" if li == lg_i else "secondary", "", 56))
		p.add_child(v)
		h.add_child(p)


func _clubs(h: HBoxContainer):
	var L = world.leagues[lg_i]
	var lv = pane(560, 6)
	h.add_child(lv[0])
	var v = lv[1]
	var head = UI.hb(8)
	head.add_child(UI.caps(L.name, 18, UI.accent))
	head.add_child(UI.sp())
	var back = UI.chip("OTHER LEAGUES", Color(1, 1, 1, 0.06), UI.TEXT, 15)
	UI.tap(back, func():
		step = 1
		refresh(), true)
	head.add_child(back)
	var roll = UI.chip("NEW NAMES", Color(1, 1, 1, 0.06), UI.TEXT, 15)
	UI.tap(roll, func():
		_roll()
		refresh(), true)
	head.add_child(roll)
	v.add_child(head)
	var ids = L.clubs.duplicate()
	ids.sort_custom(func(a, b): return _strength(world.clubs[a]) > _strength(world.clubs[b]))
	for cid in ids:
		var c = world.clubs[cid]
		var on = cid == club_i
		var r = UI.panel(Color(UI.accent, 0.18) if on else Color(1, 1, 1, 0.03), 12, 12, 8, Color(UI.accent, 0.6) if on else UI.LINE)
		var rh = UI.hb(12)
		rh.add_child(UI.badge(c, 44))
		var tv = UI.vb(-4)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl_fill(c.name, 22, UI.TEXT, "semi"))
		tv.add_child(UI.lbl_fill("%s · %s pitch" % [c.ground, W.PITCH_NAMES[c.pitch].to_lower()], 15, UI.MUTED))
		rh.add_child(tv)
		rh.add_child(UI.ovr(int(_strength(c)), 20))
		r.add_child(rh)
		var idx = cid
		UI.tap(r, func():
			club_i = idx
			refresh())
		v.add_child(r)
	var dv = pane()
	h.add_child(dv[0])
	var d = dv[1]
	if club_i < 0:
		d.add_child(UI.caps("Pick a franchise", 18, UI.MUTED))
		d.add_child(UI.wrap("The number is the strength of the players already under contract. Weaker squads have more to spend at the auction, and the owner expects less.", 19, UI.DIM))
		return
	var c = world.clubs[club_i]
	var top = UI.hb(14)
	top.add_child(UI.badge(c, 76))
	var tv2 = UI.vb(-2)
	tv2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv2.add_child(UI.wrap(c.name, 30, UI.TEXT, "xbold"))
	tv2.add_child(UI.lbl_fill(c.ground, 17, UI.MUTED))
	top.add_child(tv2)
	d.add_child(top)
	var core = c.players.map(func(pid): return world.players[pid])
	core.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	var spent = 0
	for p in core:
		spent += p.price
	d.add_child(UI.kv("Players kept", "%d" % core.size(), UI.TEXT, 19))
	d.add_child(UI.kv("Auction purse", G_money(max(L.purse - spent, int(L.purse * 0.1))), UI.GREEN, 19))
	d.add_child(UI.kv("Stadium", "level %d" % c.fac.stadium, UI.TEXT, 19))
	d.add_child(UI.caps("Best players", 16, UI.accent))
	for p in core.slice(0, 5):
		var rr = UI.hb(8)
		rr.add_child(UI.flag(p.nat, 24))
		rr.add_child(UI.lbl_fill("%s %s" % [p.fn, p.ln], 18, UI.TEXT))
		rr.add_child(UI.lbl(W.role_label(p), 15, UI.MUTED, "cond"))
		rr.add_child(UI.ovr(W.ovr(p), 16))
		d.add_child(rr)
	d.add_child(UI.caps("Team name", 16, UI.accent))
	var nm = UI.input(c.nick, "Nickname", func(t):
		var tt = t.strip_edges()
		if tt != "":
			c.nick = tt
			c.name = "%s %s" % [c.get("place", c.city), tt]
			c.short = W._short(c.get("place", c.city), tt))
	nm.custom_minimum_size = Vector2(0, 60)
	d.add_child(nm)
	if c.has("classic"):
		d.add_child(UI.wrap("Classic franchise: %s. A tough rebuild: a weak squad, a full purse." % c.classic, 16, UI.GOLD))
	var cl = NM.CLASSICS.get(L.short, [])
	var used = {}
	for cc in world.clubs:
		used[cc.get("key", "")] = true
	cl = cl.filter(func(F): return not used.has(F.key))
	if not cl.is_empty():
		d.add_child(UI.caps("Or bring back a classic franchise in its place", 16, UI.accent))
		var fl = HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 8)
		fl.add_theme_constant_override("v_separation", 8)
		for F in cl:
			var chip = UI.chip("%s %s" % [F.place, F.nick], Color(F.c1), Color.WHITE, 16)
			chip.tooltip_text = F.was
			var FF = F
			var cid = club_i
			UI.tap(chip, func():
				var r = RandomNumberGenerator.new()
				r.seed = seed_v + FF.key.hash()
				W.revive(world, cid, FF, r, year)
				refresh(), true)
			fl.add_child(chip)
		d.add_child(fl)
	d.add_child(UI.btn("Take the job", _start, "gold", "check"))


func _strength(c: Dictionary) -> float:
	var ps = c.players.map(func(pid): return W.ovr(world.players[pid]))
	ps.sort()
	ps.reverse()
	var n = min(11, ps.size())
	var t = 0.0
	for i in n:
		t += ps[i]
	return t / max(1, n)


func G_money(v: int) -> String:
	return G.money(v)


func _start():
	G.slot = args.get("slot", 0)
	G.new_game({"name": mname.strip_edges(), "nat": mnat}, world, club_i, year)
	G.build_index()
	G.save_game()
	UI.main.root("home")
