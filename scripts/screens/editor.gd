extends "res://scripts/screens/screen.gd"
# The in-game editor (an Extra): rename franchises and players, and change player ratings.

const W = preload("res://scripts/world.gd")

var tab := 0
var lg_i := -1
var query := ""
var pid := -1


func build():
	chrome = false
	if lg_i < 0:
		lg_i = G.uc().lg
	body.add_child(UI.topbar("Editor"))
	var h = panes()
	var lp = UI.panel(UI.CARD if UI.light else Color(1, 1, 1, 0.045), 16, 14, 12, UI.LINE)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(8)
	lp.add_child(v)
	v.add_child(UI.seg(["Franchises", "Players"], tab, func(i):
		tab = i
		pid = -1
		refresh(), 18, 7))
	var names = []
	for L in G.s.leagues:
		names.append(L.short)
	v.add_child(UI.seg(names, lg_i, func(i):
		lg_i = i
		pid = -1
		refresh(), 16, 6))
	var sc2 = ScrollContainer.new()
	sc2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc2.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var list = UI.vb(4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc2.add_child(list)
	if tab == 0:
		for cid in G.s.leagues[lg_i].clubs:
			list.add_child(_club_row(G.s.clubs[cid]))
	else:
		var se = UI.input(query, "Search a player", func(t):
			query = t
			_fill_players(list))
		se.custom_minimum_size = Vector2(0, 52)
		v.add_child(se)
		_fill_players(list)
	v.add_child(sc2)
	h.add_child(lp)
	var rp = UI.panel(UI.CARD if UI.light else Color(1, 1, 1, 0.045), 16, 18, 14, UI.LINE)
	rp.custom_minimum_size = Vector2(520, 0)
	rp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var r = UI.vb(8)
	rp.add_child(r)
	if tab == 1 and pid >= 0:
		_player_editor(r, G.s.players[pid])
	else:
		r.add_child(UI.caps("Editor", 16, UI.accent))
		r.add_child(UI.wrap("Tap a franchise to rename it, or a player to change his name and ratings. Changes are saved with this career.", 18, UI.MUTED))
	h.add_child(rp)


func _club_row(c: Dictionary) -> Control:
	var row = UI.panel(Color(1, 1, 1, 0.03), 8, 10, 6, UI.LINE)
	var rh = UI.hb(10)
	rh.add_child(UI.badge(c, 36))
	var place = UI.input(str(c.get("place", c.city)), "Place", func(t): pass)
	place.custom_minimum_size = Vector2(0, 46)
	place.add_theme_font_size_override("font_size", 19)
	place.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nick = UI.input(str(c.nick), "Nickname", func(t): pass)
	nick.custom_minimum_size = Vector2(0, 46)
	nick.add_theme_font_size_override("font_size", 19)
	nick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var save = func(_t = ""):
		var pl = place.text.strip_edges()
		var nk = nick.text.strip_edges()
		if pl == "" or nk == "":
			return
		c["place"] = pl
		c.nick = nk
		c.name = "%s %s" % [pl, nk]
		G.save_game()
	place.text_submitted.connect(save)
	nick.text_submitted.connect(save)
	place.focus_exited.connect(save)
	nick.focus_exited.connect(save)
	rh.add_child(place)
	rh.add_child(nick)
	row.add_child(rh)
	return row


func _fill_players(list: VBoxContainer):
	for ch in list.get_children():
		ch.queue_free()
	var q = query.strip_edges().to_lower()
	var ps = []
	if q.length() >= 2:
		ps = G.s.players.values().filter(func(p): return not p.get("retired", false) and q in ("%s %s" % [p.fn, p.ln]).to_lower())
	else:
		for cid in G.s.leagues[lg_i].clubs:
			for id in G.s.clubs[cid].players:
				ps.append(G.s.players[id])
	ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	for p in ps.slice(0, 80):
		var row = UI.panel(Color(UI.accent, 0.2) if p.id == pid else Color(0, 0, 0, 0), 6, 10, 5)
		var rh = UI.hb(8)
		rh.add_child(UI.flag(p.nat, 24))
		rh.add_child(UI.lbl_fill("%s %s" % [p.fn, p.ln], 18, UI.TEXT, "semi"))
		rh.add_child(UI.lbl(W.role_label(p), 14, UI.MUTED, "xbold"))
		rh.add_child(UI.ovr(W.ovr(p), 16))
		row.add_child(rh)
		var id = p.id
		UI.tap(row, func():
			pid = id
			refresh())
		list.add_child(row)


func _player_editor(r: VBoxContainer, p: Dictionary):
	var nr = UI.hb(8)
	var f = UI.input(p.fn, "First name", func(t):
		if t.strip_edges() != "":
			p.fn = t.strip_edges())
	f.custom_minimum_size = Vector2(0, 48)
	f.add_theme_font_size_override("font_size", 20)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l = UI.input(p.ln, "Surname", func(t):
		if t.strip_edges() != "":
			p.ln = t.strip_edges())
	l.custom_minimum_size = Vector2(0, 48)
	l.add_theme_font_size_override("font_size", 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nr.add_child(f)
	nr.add_child(l)
	r.add_child(nr)
	var ovl = UI.lbl("Overall %d" % W.ovr(p), 18, UI.GOLD, "xbold")
	var hr = UI.hb(8)
	ovl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(ovl)
	hr.add_child(UI.btn("Save", func():
		G.build_index()
		G.save_game()
		UI.toast("Saved", UI.GREEN)
		refresh(), "primary", "check", 44))
	r.add_child(hr)
	var g = GridContainer.new()
	g.columns = 2
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 2)
	for grp in W.R_GROUPS:
		for k in grp[1]:
			var row = UI.hb(4)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(UI.lbl_fill(W.R_NAMES[k], 15, UI.MUTED))
			var val = UI.lbl(str(int(round(p.r[k]))), 17, UI.TEXT, "xbold")
			val.custom_minimum_size = Vector2(26, 0)
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var kk = k
			var bump = func(d):
				p.r[kk] = clampf(round(p.r[kk]) + d, 1.0, 20.0)
				W.sync(p)
				if W.ovr(p) > p.pot:
					p.pot = W.ovr(p)
				val.text = str(int(p.r[kk]))
				ovl.text = UI.t("Overall %d" % W.ovr(p))
			var m = UI.chip("−", Color(1, 1, 1, 0.07), UI.TEXT, 18, 30)
			UI.tap(m, func(): bump.call(-1), true)
			var pl = UI.chip("+", Color(1, 1, 1, 0.07), UI.TEXT, 18, 30)
			UI.tap(pl, func(): bump.call(1), true)
			row.add_child(m)
			row.add_child(val)
			row.add_child(pl)
			g.add_child(row)
	r.add_child(g)
