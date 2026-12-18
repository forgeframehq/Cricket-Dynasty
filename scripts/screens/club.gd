extends "res://scripts/screens/screen.gd"
# The franchise's home: the stadium and facilities (one building job at a time, paid from the bank), and the academy.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const GROUND = preload("res://scripts/widgets/ground.gd")

var tab := 0


func build():
	tab = int(args.get("tab", tab))
	var right = UI.seg(["Facilities", "Academy"], tab, func(i):
		args["tab"] = i
		refresh(), 18, 7)
	right.custom_minimum_size = Vector2(300, 0)
	body.add_child(UI.clubbar(right))
	if tab == 1:
		_academy()
	else:
		_facilities()


func _facilities():
	var c = G.uc()
	var h = panes()
	var lp = pane(360, 6)
	h.add_child(lp[0])
	var v = lp[1]
	var gr = GROUND.new()
	gr.mode = "title"
	gr.c1 = Color(c.c1)
	gr.c2 = Color(c.c2).darkened(0.55)
	gr.custom_minimum_size = Vector2(320, 220)
	v.add_child(gr)
	v.add_child(UI.lbl_fill(c.ground, 22, UI.TEXT, "semi"))
	v.add_child(UI.kv("Seats", G._thousands(G.capacity(c)), UI.TEXT, 17))
	v.add_child(UI.kv("Pitch", c.pitch.capitalize(), UI.TEXT, 17))
	v.add_child(UI.kv("Fans", "%d / 100" % int(c.fans), UI.TEXT, 17))
	v.add_child(UI.kv("Bank", G.money(c.balance), UI.GREEN, 17))
	if c.upgrade != null:
		v.add_child(UI.wrap("Building: %s, done %s" % [G.FAC_NAME[c.upgrade.key], G.fmt_date(c.upgrade.done)], 16, UI.AMBER))
	var rp = pane(0, 6)
	h.add_child(rp[0])
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	for key in G.FAC:
		var l = int(c.fac[key])
		var p = UI.panel(UI.CARD2, 14, 12, 10, UI.LINE)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pv = UI.vb(4)
		var top = UI.hb(8)
		top.add_child(UI.gicon(G.FAC_ICON[key], 28, UI.accent))
		top.add_child(UI.lbl_fill(G.FAC_NAME[key], 19, UI.TEXT, "semi"))
		var dots = UI.hb(3)
		for i in 5:
			var d = UI.panel(UI.accent if i < l else Color(1, 1, 1, 0.1), 4, 0, 0)
			d.custom_minimum_size = Vector2(10, 10)
			d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			dots.add_child(d)
		top.add_child(dots)
		pv.add_child(top)
		pv.add_child(UI.wrap(G.fac_effect(key, l), 14, UI.MUTED))
		if c.upgrade != null and c.upgrade.key == key:
			pv.add_child(UI.lbl("Building… %d days left" % max(0, c.upgrade.done - G.s.day), 15, UI.AMBER))
		elif l < 5:
			var kk = key
			pv.add_child(UI.btn("Upgrade %s · %d days" % [G.money(G.upgrade_cost(c, key)), G.upgrade_days(c, key)], func(): UI.confirm("Upgrade the %s?" % G.FAC_NAME[kk].to_lower(), "It costs %s from the bank and takes %d days. %s" % [G.money(G.upgrade_cost(c, kk)), G.upgrade_days(c, kk), G.fac_effect(kk, l + 1)], "Build it", func():
				var err = G.start_upgrade(kk)
				if err != "":
					UI.toast(err, UI.RED)
				else:
					UI.sfx("build", -8.0)
					UI.toast("Work has started", UI.GREEN)
				refresh()), "secondary", "", 42))
		else:
			pv.add_child(UI.lbl("Top level", 15, UI.GOLD))
		p.add_child(pv)
		g.add_child(p)
	rp[1].add_child(g)
	rp[1].add_child(UI.wrap("Facilities cost upkeep every season, more at higher levels.", 14, UI.DIM))


func _academy():
	var s = G.s
	var c = G.uc()
	var h = panes()
	var lp = pane(0, 5)
	h.add_child(lp[0])
	var v = lp[1]
	var pros = c.get("prospects", [])
	v.add_child(UI.caps("Prospects", 15, UI.accent))
	if pros.is_empty():
		v.add_child(UI.wrap("The academy finds new local talent every October.", 17, UI.MUTED))
	for pid in pros.duplicate():
		var p = s.players[pid]
		var id = pid
		var sign = UI.chip("SIGN $20K", Color(UI.GREEN, 0.16), UI.GREEN, 13)
		UI.tap(sign, func():
			var err = G.sign_prospect(id)
			if err != "":
				UI.toast(err, UI.RED)
			else:
				UI.toast("%s signed for three seasons" % G.pname(p), UI.GREEN)
			refresh(), true)
		var rel = UI.chip("LET GO", Color(1, 1, 1, 0.06), UI.MUTED, 13)
		UI.tap(rel, func():
			c.prospects.erase(id)
			s.pool.append(id)
			refresh(), true)
		v.add_child(CW.prow(p, func(): CW.open_player(id), ["pot %d" % p.pot, sign, rel]))
	var rp = pane(340, 6)
	h.add_child(rp[0])
	rp[1].add_child(UI.caps("Academy", 15, UI.accent))
	rp[1].add_child(UI.kv("Level", str(c.fac.academy), UI.TEXT, 18))
	rp[1].add_child(UI.wrap("A higher level finds more prospects with more potential. Unsigned prospects join the auction pool.", 15, UI.MUTED))
	var young = c.players.map(func(pid): return s.players[pid]).filter(func(p): return G.age(p) <= 21)
	if not young.is_empty():
		rp[1].add_child(UI.caps("Young players in the squad", 14, UI.accent))
		for p in young:
			rp[1].add_child(CW.prow(p, func(): CW.open_player(p.id), ["pot %d" % p.pot]))
