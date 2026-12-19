extends "res://scripts/screens/screen.gd"
# New career: your name and nation, then a league, then a franchise. The world is made up fresh each time
# (every team, player and ground is fictional); "New names" rolls a different one.

const W = preload("res://scripts/world.gd")
const NM = preload("res://scripts/names.gd")
const MN = preload("res://scripts/mn.gd")

var step := 0
var world = null
var seed_v := 0
var mname := ""
var mnat := "India"
var lg_i := 0
var club_i := -1
var year := 2027
var swaps := {}   # classic franchise key -> id of the club it replaces (the "Customise league" step)


func build():
	chrome = false
	if world == null:
		_roll()
	body.add_child(UI.topbar(["New career", "Pick a league", "Customise league", "Pick your franchise"][step]))
	var h = panes()
	match step:
		0: _you(h)
		1: _leagues(h)
		2: _custom(h)
		3: _clubs(h)


func _roll():
	var r = RandomNumberGenerator.new()
	seed_v = randi()
	r.seed = seed_v
	world = W.new_world(r, year)
	club_i = -1
	swaps = {}


func _rebuild():
	# the same world again from its seed, then every chosen classic swap applied in turn (so a swap can be undone)
	var r = RandomNumberGenerator.new()
	r.seed = seed_v
	world = W.new_world(r, year)
	for k in swaps:
		var F = _classic(k)
		if F.is_empty():
			continue
		var r2 = RandomNumberGenerator.new()
		r2.seed = seed_v + k.hash()
		W.revive(world, swaps[k], F, r2, year)


func _classic(k: String) -> Dictionary:
	for lg in NM.CLASSICS:
		for F in NM.CLASSICS[lg]:
			if F.key == k:
				return F
	return {}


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


# Every league is its own competition, treated with the same respect (Sudhi, 2026-12-19): plain facts, no tiers
const LG_INFO = {
	"GTL": ["Late March to the end of May", "Ten franchises across India, from Mumbai and Chennai to Lucknow and Ahmedabad."],
	"SCS": ["Mid-December to late January", "Summer nights in Australia's cities through Christmas and New Year."],
	"NLT": ["Late July to the end of August", "Eight sides across England and Wales in the height of summer."],
	"ICT": ["Mid-August to late September", "Island to island across the Caribbean, from Trinidad to Jamaica."],
}


func _box(w := 0.0, sep := 8) -> Array:
	# a card that does not scroll: pages here are made to fit the screen
	var p = UI.panel(UI.CARD if UI.light else Color(1, 1, 1, 0.045), 14, 16, 12, UI.LINE)
	var v = UI.vb(sep)
	p.add_child(v)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if w > 0:
		p.custom_minimum_size = Vector2(w, 0)
	else:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return [p, v]


func _leagues(h: HBoxContainer):
	for li in world.leagues.size():
		var L = world.leagues[li]
		var info = LG_INFO.get(L.short, ["", ""])
		var bx = _box(0, 6)
		var p = bx[0]
		var v = bx[1]
		if li == lg_i:
			p.get_theme_stylebox("panel").border_color = Color(UI.accent, 0.7)
			p.get_theme_stylebox("panel").set_border_width_all(2)
		var top = UI.hb(10)
		top.add_child(UI.flag(L.country, 36))
		top.add_child(UI.caps(L.country, 16, UI.MUTED))
		v.add_child(top)
		v.add_child(UI.fit(UI.lbl(L.name, 26, UI.TEXT, "xbold"), 0.7))
		v.add_child(UI.wrap(info[1], 16, UI.MUTED))
		v.add_child(UI.kv("Teams", str(L.clubs.size()), UI.TEXT, 17))
		v.add_child(UI.kv("Season", info[0], UI.TEXT, 17))
		v.add_child(UI.kv("Purse", G_money(L.purse), UI.TEXT, 17))
		v.add_child(UI.kv("Overseas", "%d in the XI, %d in the squad" % [L.overseas_xi, L.overseas_squad], UI.TEXT, 17))
		if not L.champions.is_empty():
			var ch = L.champions[-1]
			var cr = UI.hb(8)
			cr.add_child(UI.lbl("Champions %d" % ch[0], 16, UI.MUTED))
			cr.add_child(UI.sp())
			cr.add_child(UI.badge(world.clubs[ch[1]], 28))
			cr.add_child(UI.fit(UI.lbl(world.clubs[ch[1]].name, 17, UI.GOLD, "semi"), 0.7))
			v.add_child(cr)
		# every crest of the league
		var grid = GridContainer.new()
		grid.columns = 5
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		for cid in L.clubs:
			grid.add_child(UI.badge(world.clubs[cid], 40))
		var gc = CenterContainer.new()
		gc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		gc.add_child(grid)
		v.add_child(gc)
		var idx = li
		v.add_child(UI.btn("Choose", func():
			if idx != lg_i and not swaps.is_empty():
				swaps = {}
				_rebuild()
			lg_i = idx
			club_i = -1
			step = 2
			refresh(), "primary" if li == lg_i else "secondary", "", 52))
		h.add_child(p)


func _clubs(h: HBoxContainer):
	var L = world.leagues[lg_i]
	var lv = _box(540, 4)
	h.add_child(lv[0])
	var v = lv[1]
	var head = UI.hb(8)
	head.add_child(UI.caps(L.name, 17, UI.accent))
	head.add_child(UI.sp())
	var back = UI.chip("OTHER LEAGUES", Color(1, 1, 1, 0.06), UI.TEXT, 15)
	UI.tap(back, func():
		step = 1
		refresh(), true)
	head.add_child(back)
	var cus = UI.chip("CUSTOMISE", Color(1, 1, 1, 0.06), UI.TEXT, 15)
	UI.tap(cus, func():
		step = 2
		refresh(), true)
	head.add_child(cus)
	var roll = UI.chip("NEW NAMES", Color(1, 1, 1, 0.06), UI.TEXT, 15)
	UI.tap(roll, func():
		_roll()
		refresh(), true)
	head.add_child(roll)
	v.add_child(head)
	var ids = L.clubs.duplicate()
	ids.sort_custom(func(a, b): return _strength(world.clubs[a]) > _strength(world.clubs[b]))
	# rows share the card's height, so the whole league fits without scrolling
	var rh = 30.0
	for cid in ids:
		var c = world.clubs[cid]
		var on = cid == club_i
		var r = UI.panel(Color(UI.accent, 0.18) if on else Color(0, 0, 0, 0), 8, 10, 0, Color(UI.accent, 0.6) if on else UI.LINE)
		r.custom_minimum_size = Vector2(0, rh)
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var rh2 = UI.hb(10)
		rh2.add_child(UI.badge(c, 34 if ids.size() > 8 else 40))
		var nm = UI.lbl(c.name, 20, UI.TEXT, "semi")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(nm, 0.75)
		rh2.add_child(nm)
		var t = c.get("titles", []).size()
		if t > 0:
			rh2.add_child(UI.lbl("%d title%s" % [t, "" if t == 1 else "s"], 14, UI.GOLD, "semi"))
		rh2.add_child(UI.ovr(int(_strength(c)), 18))
		r.add_child(rh2)
		var idx = cid
		UI.tap(r, func():
			club_i = idx
			refresh())
		v.add_child(r)
	var dv = _box(0, 8)
	h.add_child(dv[0])
	var d = dv[1]
	if club_i < 0:
		d.add_child(UI.caps("Pick a franchise", 18, UI.MUTED))
		d.add_child(UI.wrap("The number is the strength of the players already under contract. Weaker squads have more to spend at the auction, and the owner expects less.", 19, UI.DIM))
		return
	var c = world.clubs[club_i]
	var top = UI.hb(14)
	top.add_child(UI.badge(c, 72))
	var tv2 = UI.vb(-2)
	tv2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv2.add_child(UI.fit(UI.lbl(c.name, 30, UI.TEXT, "xbold"), 0.6))
	tv2.add_child(UI.lbl_fill("%s  ·  founded %d" % [c.ground, int(c.get("founded", year))], 16, UI.MUTED))
	if c.has("classic"):
		tv2.add_child(UI.lbl_fill("Classic franchise: %s" % c.classic, 14, UI.GOLD))
	top.add_child(tv2)
	d.add_child(top)
	var core = c.players.map(func(pid): return world.players[pid])
	# the first season: only the players the franchise really retained stay, with the real purse left
	var ret = W.STARS.RETAINED_2027.get(str(c.get("key", "")), []) if W.STARS.ENABLED and year == 2027 else []
	if not ret.is_empty():
		core = core.filter(func(p): return "%s %s" % [p.fn, p.ln] in ret)
	core.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	var spent = 0
	for p in core:
		spent += p.price
	var purse_left = max(L.purse - spent, int(L.purse * 0.1))
	if not ret.is_empty():
		purse_left = int(L.purse * W.STARS.PURSE_LEFT_2027[c.key] / 125.0)
	# facts in one row of tiles
	var facts = UI.hb(8)
	for f in [["Retained" if not ret.is_empty() else "Players", "%d" % core.size(), UI.TEXT], ["Auction purse", G_money(purse_left), UI.GREEN],
			["Titles", str(c.get("titles", []).size()), UI.GOLD], ["Stadium", "level %d" % c.fac.stadium, UI.TEXT]]:
		var tile = UI.panel(Color(0, 0, 0, 0.04), 8, 10, 6)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tvv = UI.vb(-4)
		tvv.add_child(UI.caps(f[0], 13, UI.MUTED))
		tvv.add_child(UI.fit(UI.lbl(f[1], 22, f[2], "xbold"), 0.7))
		tile.add_child(tvv)
		facts.add_child(tile)
	d.add_child(facts)
	d.add_child(UI.caps("Key players", 15, UI.accent))
	var kg = GridContainer.new()
	kg.columns = 2
	kg.add_theme_constant_override("h_separation", 18)
	kg.add_theme_constant_override("v_separation", 4)
	for p in core.slice(0, 6):
		var rr = UI.hb(8)
		rr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rr.add_child(UI.flag(p.nat, 22))
		var pn = UI.lbl("%s %s" % [p.fn, p.ln], 17, UI.TEXT)
		pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(pn, 0.75)
		rr.add_child(pn)
		rr.add_child(UI.lbl(W.role_label(p), 14, MN.role_ink(p), "xbold"))
		rr.add_child(UI.ovr(W.ovr(p), 15))
		kg.add_child(rr)
	d.add_child(kg)
	var sp = Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.add_child(sp)
	var row2 = UI.hb(10)
	var nm2 = UI.input(c.nick, "Nickname", func(t):
		var tt = t.strip_edges()
		if tt != "":
			c.nick = tt
			c.name = "%s %s" % [c.get("place", c.city), tt]
			c.short = W._short(c.get("place", c.city), tt))
	nm2.custom_minimum_size = Vector2(0, 54)
	nm2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(nm2)
	d.add_child(row2)
	d.add_child(UI.btn("Take the job", _start, "gold", "check"))


func _custom(h: HBoxContainer):
	# optional: bring back classic franchises of this league, each one taking the place of a current team
	var L = world.leagues[lg_i]
	var cl = NM.CLASSICS.get(L.short, [])
	var taken = {}
	for k in swaps:
		taken[swaps[k]] = k
	var n = cl.size()
	var cols = 3 if n > 4 else max(2, n)
	var grid = GridContainer.new()
	grid.columns = cols
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var outer = UI.vb(10)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var intro = UI.hb(10)
	intro.add_child(UI.flag(L.country, 30))
	var il = UI.lbl("%s  ·  Optional: bring back a classic franchise in place of a current team. Skip for the league as it is today." % L.name, 17, UI.MUTED)
	il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(il, 0.65)
	intro.add_child(il)
	outer.add_child(intro)
	outer.add_child(grid)
	for F in cl:
		var on = swaps.has(F.key)
		var bx = _box(0, 6)
		var p = bx[0]
		var v = bx[1]
		if on:
			p.get_theme_stylebox("panel").border_color = Color(UI.GOLD, 0.9)
			p.get_theme_stylebox("panel").set_border_width_all(2)
		var top = UI.hb(12)
		var preview = {"name": "%s %s" % [F.place, F.nick], "short": F.key, "c1": F.c1, "c2": F.c2}
		if on:
			preview = world.clubs[swaps[F.key]]
		top.add_child(UI.badge(preview, 56))
		var tv = UI.vb(-2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.fit(UI.lbl("%s %s" % [F.place, F.nick], 22, UI.TEXT, "xbold"), 0.6))
		tv.add_child(UI.lbl_fill("%s  ·  founded %d" % [F.city, F.founded], 15, UI.MUTED))
		top.add_child(tv)
		v.add_child(top)
		v.add_child(UI.wrap("Inspired by the " + F.was, 15, UI.DIM))
		var gap = Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(gap)
		var row = UI.hb(8)
		row.add_child(UI.lbl("Replaces", 15, UI.MUTED, "semi"))
		var ob = OptionButton.new()
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.custom_minimum_size = Vector2(0, 46)
		ob.add_theme_font_override("font", UI.fonts["semi"])
		ob.add_theme_font_size_override("font_size", 16)
		ob.get_popup().add_theme_font_size_override("font_size", 22)
		ob.add_item("Nobody (not in the league)")
		var ids = []
		for cid in L.clubs:
			if taken.has(cid) and taken[cid] != F.key:
				continue
			if swaps.get(F.key, -1) == cid:
				ob.add_item("%s (in its place)" % F.place)
			else:
				ob.add_item(world.clubs[cid].name)
			ids.append(cid)
			if swaps.get(F.key, -1) == cid:
				ob.select(ids.size())
		var fk = F.key
		ob.item_selected.connect(func(i):
			if i <= 0:
				swaps.erase(fk)
			else:
				swaps[fk] = ids[i - 1]
			club_i = -1
			_rebuild()
			refresh())
		row.add_child(ob)
		v.add_child(row)
		grid.add_child(p)
	if cl.is_empty():
		outer.add_child(UI.wrap("This league has no classic franchises.", 18, UI.MUTED))
	var foot = UI.hb(10)
	foot.add_child(UI.btn("Back", func():
		step = 1
		refresh(), "secondary", "chevron-left", 52))
	var gap2 = Control.new()
	gap2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap2)
	if not swaps.is_empty():
		foot.add_child(UI.btn("Standard league", func():
			swaps = {}
			club_i = -1
			_rebuild()
			refresh(), "secondary", "", 52))
	foot.add_child(UI.btn("Next: pick your franchise" if not swaps.is_empty() else "Skip", func():
		step = 3
		refresh(), "primary", "chevron-right", 52))
	outer.add_child(foot)
	h.add_child(outer)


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


func can_leave() -> bool:
	# back goes one step at a time: franchise -> customise -> league -> you
	if step > 0:
		step -= 1
		refresh()
		return false
	return true
