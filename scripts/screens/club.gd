extends "res://scripts/screens/screen.gd"
# The franchise's home: the stadium and facilities (one building job at a time, paid from the bank), and the academy.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const GROUND = preload("res://scripts/widgets/ground.gd")
const SP = preload("res://scripts/sponsors.gd")

var tab := 0


func build():
	tab = int(args.get("tab", tab))
	var right = UI.seg(["Facilities", "Academy", "Sponsors", "Tickets"], tab, func(i):
		args["tab"] = i
		refresh(), 17, 7)
	right.custom_minimum_size = Vector2(560 if UI.main == null or UI.main.get_viewport_rect().size.x >= 1250 else 400, 0)
	body.add_child(UI.clubbar(right))
	match tab:
		1: _academy()
		2: _sponsors()
		3: _tickets()
		_: _facilities()


const SV = preload("res://scripts/stadium_view.gd")
const FAC_ART = ["commercial", "medical", "analytics"]


func _art(tex: Texture2D, h: float) -> TextureRect:
	var t = TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size = Vector2(0, h)
	t.clip_contents = true
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _facilities():
	var c = G.uc()
	var h = panes()
	var lp = pane(clampf(get_viewport_rect().size.x * 0.28, 300, 400), 6)   # leaves room for the facility cards on every shape
	h.add_child(lp[0])
	var v = lp[1]
	var art = G.stadium_art(c)
	if art != null:
		var sv = SV.new()
		sv.tex = art
		sv.custom_minimum_size = Vector2(0, 230)
		sv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var lv = int(c.fac.stadium)
		if c.upgrade != null and c.upgrade.key == "stadium":
			sv.next_tex = G.stadium_art(c, lv + 1)
			sv.building = "UNDER CONSTRUCTION · LEVEL %d · %d DAYS" % [lv + 1, max(0, c.upgrade.done - G.s.day)]
		var seen = int(c.get("seen_stadium", lv))
		if seen < lv:
			# the work finished since the last visit: show the ground growing
			sv.play_upgrade(G.stadium_art(c, seen))
		c["seen_stadium"] = lv
		v.add_child(sv)
	else:
		var gr = GROUND.new()
		gr.mode = "title"
		gr.c1 = Color(c.c1)
		gr.c2 = Color(c.c2).darkened(0.55)
		gr.custom_minimum_size = Vector2(320, 200)
		v.add_child(gr)
	v.add_child(UI.lbl_fill(c.ground, 22, UI.TEXT, "semi"))
	v.add_child(UI.kv("Stadium", "Level %d of 5" % c.fac.stadium, UI.TEXT, 17))
	v.add_child(UI.kv("Seats", G._thousands(G.capacity(c)), UI.TEXT, 17))
	v.add_child(UI.kv("Pitch", W.PITCH_NAMES[c.pitch], UI.TEXT, 17))
	v.add_child(UI.kv("Bank", G.money(c.balance), UI.GREEN, 17))
	if c.upgrade != null:
		v.add_child(UI.wrap("Building: %s, done %s" % [G.FAC_NAME[c.upgrade.key], G.fmt_date(c.upgrade.done)], 16, UI.AMBER))
	var rp = pane(0, 6)
	h.add_child(rp[0])
	var g = GridContainer.new()
	g.columns = 2 if get_viewport_rect().size.x >= 1250 else 1
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	for key in G.FAC:
		var l = int(c.fac[key])
		var p = UI.panel(UI.CARD2, 14, 12, 10, UI.LINE)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ph = UI.hb(10)
		if key in FAC_ART:
			var t = TextureRect.new()
			t.texture = load("res://assets/fac/%s_%d.png" % [key, l])
			t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			t.custom_minimum_size = Vector2(72, 72)
			t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			ph.add_child(t)
		elif key == "stadium" and G.stadium_art(c) != null:
			var t2 = _art(G.stadium_art(c), 72)
			t2.custom_minimum_size = Vector2(72, 72)
			t2.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			ph.add_child(t2)
		var pv = UI.vb(3)
		pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var top = UI.hb(8)
		if not key in FAC_ART and key != "stadium":
			top.add_child(UI.gicon(G.FAC_ICON[key], 26, UI.accent))
		top.add_child(UI.lbl_fill(G.FAC_NAME[key], 19, UI.TEXT, "semi"))
		top.add_child(UI.lbl("Lv %d/5" % l, 15, UI.accent, "xbold"))
		pv.add_child(top)
		pv.add_child(UI.wrap("Now: " + G.fac_effect(key, l), 14, UI.MUTED))
		if l < 5:
			var nxt = G.fac_effect(key, l + 1)
			if key == "stadium":
				var gain = G.gate_estimate(c, G.CAPACITY[l]) - G.gate_estimate(c, G.CAPACITY[l - 1])
				nxt = "%s seats, +%s a home game." % [G._thousands(G.CAPACITY[l]), G.money(gain)]
			pv.add_child(UI.wrap("Level %d: %s" % [l + 1, nxt], 14, UI.TEXT))
			pv.add_child(UI.wrap("Upkeep %s a season, then %s" % [G.money(G.upkeep(l)), G.money(G.upkeep(l + 1))], 13, UI.DIM))
		if c.upgrade != null and c.upgrade.key == key:
			pv.add_child(UI.lbl("Building… %d days left" % max(0, c.upgrade.done - G.s.day), 15, UI.AMBER))
		elif l < 5:
			var kk = key
			pv.add_child(UI.btn("%s · %d days" % [G.money(G.upgrade_cost(c, key)), G.upgrade_days(c, key)], func(): UI.confirm("Upgrade the %s?" % G.FAC_NAME[kk].to_lower(), "It costs %s from the bank and takes %d days. Level %d: %s" % [G.money(G.upgrade_cost(c, kk)), G.upgrade_days(c, kk), l + 1, G.fac_effect(kk, l + 1)], "Build it", func():
				var err = G.start_upgrade(kk)
				if err != "":
					UI.toast(err, UI.RED)
				else:
					UI.sfx("build", -8.0)
					UI.toast("Work has started", UI.GREEN)
				refresh()), "secondary", "hammer", 42))
		else:
			pv.add_child(UI.lbl("Top level", 15, UI.GOLD))
		ph.add_child(pv)
		p.add_child(ph)
		g.add_child(p)
	rp[1].add_child(g)


func _sponsors():
	# four deals; open slots show three offers each. Money goes to the bank, not the auction purse.
	var c = G.uc()
	var lg = G.ul()
	SP.refresh_offers(c, lg)
	var h = panes()
	var lp = pane(0, 6)
	h.add_child(lp[0])
	var v = lp[1]
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	for slot in SP.SLOTS:
		var p = UI.panel(UI.CARD2, 14, 12, 10, UI.LINE)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var pv = UI.vb(4)
		pv.add_child(UI.caps(SP.SLOT_NAMES[slot], 15, UI.accent))
		if c.sponsors.has(slot):
			var d = c.sponsors[slot]
			var row = UI.hb(12)
			row.add_child(_logo(d.brand, 110, 60))
			var dv = UI.vb(0)
			dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			dv.add_child(UI.lbl_fill(d.brand, 22, UI.TEXT, "semi"))
			dv.add_child(UI.lbl_fill(SP.sector(d.brand), 14, UI.MUTED))
			dv.add_child(UI.lbl_fill("%s a year · %d season%s left" % [G.money(d.per_year), d.left, "" if int(d.left) == 1 else "s"], 16, UI.GREEN, "semi"))
			if int(d.get("title", 0)) > 0:
				dv.add_child(UI.lbl_fill("Bonus: %s playoffs, %s title" % [G.money(d.playoffs), G.money(d.title)], 14, UI.GOLD))
			row.add_child(dv)
			pv.add_child(row)
		else:
			for i in c.sp_offers.get(slot, []).size():
				var o = c.sp_offers[slot][i]
				var orow = UI.panel(Color(1, 1, 1, 0.04), 8, 8, 4, UI.LINE)
				var oh = UI.hb(8)
				oh.add_child(_logo(o.brand, 70, 38))
				var ov = UI.vb(-3)
				ov.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				ov.add_child(UI.lbl_fill("%s · %s" % [o.brand, o.type], 16, UI.TEXT, "semi"))
				var bt = "%s a year for %d season%s" % [G.money(o.per_year), o.years, "" if o.years == 1 else "s"]
				if int(o.title) > 0:
					bt += " + up to %s" % G.money(int(o.playoffs) + int(o.title))
				ov.add_child(UI.lbl_fill(bt, 14, UI.MUTED))
				oh.add_child(ov)
				var ii = i
				var ss = slot
				oh.add_child(UI.btn("Sign", func():
					SP.sign_deal(c, ss, ii)
					UI.toast("Signed", UI.GREEN)
					refresh(), "primary", "", 40))
				orow.add_child(oh)
				pv.add_child(orow)
		p.add_child(pv)
		g.add_child(p)
	v.add_child(g)
	var rp = pane(340, 6)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(UI.caps("Purse and bank", 15, UI.accent))
	r.add_child(UI.kv("Bank", G.money(c.balance), UI.GREEN, 17))
	r.add_child(UI.kv("Purse", G.money(c.purse), UI.TEXT, 17))
	r.add_child(UI.wrap("The PURSE is the league's spending cap for player salaries at the auction: the same for every franchise. The BANK is the franchise's own money: sponsors, gate receipts, prize money and broadcast share go in; staff wages, upkeep and building work come out. Sponsor money goes to the bank.", 15, UI.MUTED))
	var tot = 0
	for k in c.sponsors:
		tot += int(c.sponsors[k].per_year)
	r.add_child(UI.kv("Sponsors a year", G.money(tot), UI.GOLD, 17))
	r.add_child(UI.wrap("Guaranteed deals pay the same whatever happens. Balanced and Win bonus deals pay less up front and more for reaching the playoffs or winning the title. Unsigned slots are filled by the board with the guaranteed offer when the season starts.", 14, UI.DIM))


func _logo(nm: String, w: float, hh: float) -> Control:
	var bg = UI.panel(Color(0.06, 0.08, 0.14), 8, 6, 4)
	bg.custom_minimum_size = Vector2(w, hh)
	var t = TextureRect.new()
	t.texture = SP.logo(nm)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.add_child(t)
	bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return bg


func _tickets():
	var c = G.uc()
	var h = panes()
	var lp = pane(0, 8)
	h.add_child(lp[0])
	var v = lp[1]
	var tk = int(c.get("ticket", 2))
	v.add_child(UI.caps("Ticket prices", 16, UI.accent))
	v.add_child(UI.seg(G.TICKET_NAMES, tk, func(i):
		c["ticket"] = i
		refresh(), 17, 8))
	var cap = G.capacity(c)
	var fill = clampf(0.55 + c.fans / 200.0 + G.TICKET_FILL[tk], 0.25, 1.0)
	v.add_child(UI.kv("Expected crowd", "%s of %s" % [G._thousands(int(cap * fill)), G._thousands(cap)], UI.TEXT, 18))
	v.add_child(UI.kv("Gate money a home game", G.money(G.gate_estimate(c, cap)), UI.GREEN, 18))
	v.add_child(UI.kv("Fans", ["Angry", "Unhappy", "Content", "Happy", "Delighted"][clampi(int(c.fans / 20.0), 0, 4)], UI.TEXT, 18))
	var fx = ["Fans warm to you after every home game.", "Fans warm to you a little.", "Fans stay as they are.", "Fans grumble a little after every home game.", "Fans turn against you over a season."][tk]
	v.add_child(UI.wrap(fx, 16, UI.AMBER if tk >= 3 else (UI.GREEN if tk <= 1 else UI.MUTED)))
	var rp = pane(340, 6)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(UI.caps("How it works", 15, UI.accent))
	r.add_child(UI.wrap("Cheaper seats fill the ground and win the fans over, which lifts the crowd for the rest of the season. Dearer seats bring more money from each fan but empty seats and unhappy fans. Playoff games always draw a bigger crowd.", 15, UI.MUTED))
	var games = G.club_fixtures(c.id).filter(func(x): return x.played and x.h == c.id and x.has("crowd"))
	if not games.is_empty():
		var t = 0
		for x in games:
			t += int(x.crowd)
		r.add_child(UI.kv("Average crowd this season", G._thousands(t / games.size()), UI.TEXT, 16))


func _academy():
	var s = G.s
	var c = G.uc()
	var h = panes()
	var lp = pane(0, 5)
	h.add_child(lp[0])
	var v = lp[1]
	var grads = s.pool.filter(func(pid): return s.players[pid].get("academy", -1) == c.id)
	v.add_child(UI.caps("Graduates in the auction pool", 15, UI.accent))
	if grads.is_empty():
		v.add_child(UI.wrap("The academy turns out new local talent every October. Graduates go into the auction at the lowest base price.", 17, UI.MUTED))
	for pid in grads:
		var p = s.players[pid]
		var id = pid
		v.add_child(CW.prow(p, func(): CW.open_player(id), ["pot %d" % p.pot]))
	var rp = pane(340, 6)
	h.add_child(rp[0])
	rp[1].add_child(UI.caps("Academy", 15, UI.accent))
	rp[1].add_child(UI.kv("Level", str(c.fac.academy), UI.TEXT, 18))
	rp[1].add_child(UI.wrap("A higher level finds more graduates with more potential. You see their true ratings; other franchises only see a range. Once per auction you can use the academy match card: match the winning bid on one of your own graduates and keep him.", 15, UI.MUTED))
	var young = c.players.map(func(pid): return s.players[pid]).filter(func(p): return G.age(p) <= 21)
	if not young.is_empty():
		rp[1].add_child(UI.caps("Young players in the squad", 14, UI.accent))
		for p in young:
			rp[1].add_child(CW.prow(p, func(): CW.open_player(p.id), ["pot %d" % p.pot]))
