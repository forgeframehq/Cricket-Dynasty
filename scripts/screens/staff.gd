extends "res://scripts/screens/screen.gd"
# Backroom staff and scouting. Your five staff jobs, the market of coaches looking for work (star ratings,
# former players marked), the staff budget the owner allows, and where the head scout is looking.

const ST = preload("res://scripts/staff.gd")

var tab := 0
var role_f := 0


func build():
	tab = int(args.get("tab", tab))
	var right = UI.seg(["Your staff", "Staff market", "Scouting"], tab, func(i):
		args["tab"] = i
		refresh(), 17, 7)
	right.custom_minimum_size = Vector2(440, 0)
	body.add_child(UI.clubbar(right))
	match tab:
		0: _mine()
		1: _market()
		2: _scouting()


func _stars(v: float) -> Control:
	return UI.half_stars(v, 18)


func _budget_box(v: VBoxContainer):
	var c = G.uc()
	v.add_child(UI.caps("Staff budget", 15, UI.accent))
	v.add_child(UI.kv("Set by the owner", G.money(c.staff_budget), UI.TEXT, 18))
	v.add_child(UI.kv("Wages", G.money(ST.spend(c)), UI.TEXT, 18))
	v.add_child(UI.kv("Room", G.money(c.staff_budget - ST.spend(c)), UI.GREEN, 18))
	v.add_child(UI.wrap("Separate from the auction purse. It grows with your franchise's reputation and is reset three weeks before each season.", 14, UI.DIM))


func _mine():
	var s = G.s
	var c = G.uc()
	var h = panes()
	var lp = pane(0, 6)
	h.add_child(lp[0])
	var v = lp[1]
	v.add_child(UI.lbl_fill("Two people per job: the second adds half of their stars on top of the first.", 15, UI.DIM))
	for role in ST.ROLES:
		var p = UI.panel(UI.CARD2, 14, 12, 8, UI.LINE)
		var pv = UI.vb(4)
		var hd = UI.hb(8)
		var cap = UI.caps(ST.ROLE_NAMES[role], 14, UI.accent)
		cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hd.add_child(cap)
		hd.add_child(UI.lbl(ST.ROLE_NOTES[role], 14, UI.MUTED))
		pv.add_child(hd)
		for slot in 2:
			var d = c.get("staff2", {}) if slot == 1 else c.staff
			var sid = int(d.get(role, -1))
			var row = UI.hb(12)
			var tv = UI.vb(-3)
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var r2 = role
			var sl = slot
			if sid >= 0:
				var st = s.staff[sid]
				tv.add_child(UI.lbl_fill("%s %s%s" % [st.fn, st.ln, "  · former player" if st.ex >= 0 else ""], 20 if slot == 0 else 18, UI.TEXT, "semi"))
				tv.add_child(UI.lbl_fill("%s · %s a season" % ["Head" if slot == 0 else "Second (half effect)", G.money(st.wage)], 14, UI.MUTED))
				row.add_child(tv)
				row.add_child(_stars(st.stars))
				var fire = UI.chip("LET GO", Color(1, 1, 1, 0.05), UI.MUTED, 13)
				UI.tap(fire, func(): UI.confirm("Let %s go?" % st.ln, "The job will be empty until you hire someone." if sl == 0 else "You keep your head %s." % ST.ROLE_NAMES[r2].to_lower(), "Let go", func():
					ST.fire(c, r2, sl)
					refresh(), true), true)
				row.add_child(fire)
			else:
				tv.add_child(UI.lbl("Vacant" if slot == 0 else "Second %s: optional" % ST.ROLE_NAMES[role].to_lower(), 18, UI.AMBER if slot == 0 else UI.DIM, "semi"))
				row.add_child(tv)
				var ri = ST.ROLES.find(role)
				var hb = UI.chip("FIND SOMEONE" if slot == 0 else "ADD A SECOND", UI.accent if slot == 0 else Color(1, 1, 1, 0.08), UI.on_color(UI.accent) if slot == 0 else UI.TEXT, 13)
				UI.tap(hb, func():
					args["tab"] = 1
					role_f = ri + 1
					refresh(), true)
				row.add_child(hb)
			pv.add_child(row)
		p.add_child(pv)
		v.add_child(p)
	var rp = pane(340, 6)
	h.add_child(rp[0])
	_budget_box(rp[1])


func _market():
	var s = G.s
	var c = G.uc()
	var h = panes()
	var lp = pane(0, 4)
	h.add_child(lp[0])
	var v = lp[1]
	v.add_child(UI.seg(["All"] + ST.ROLES.map(func(r): return ST.ROLE_NAMES[r].split(" ")[0]), role_f, func(i):
		role_f = i
		refresh(), 14, 5))
	var ids = s.staff_pool.filter(func(sid): return role_f == 0 or s.staff[sid].role == ST.ROLES[role_f - 1])
	ids.sort_custom(func(a, b): return s.staff[a].stars > s.staff[b].stars)
	var room = c.staff_budget - ST.spend(c)
	for sid in ids.slice(0, 40):
		var st = s.staff[sid]
		var row = UI.panel(Color(1, 1, 1, 0.03), 10, 10, 6, UI.LINE)
		var h2 = UI.hb(10)
		h2.add_child(UI.flag(st.nat, 26))
		var tv = UI.vb(-4)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl_fill("%s %s" % [st.fn, st.ln], 19, UI.TEXT, "semi"))
		tv.add_child(UI.lbl_fill("%s · %d%s" % [ST.ROLE_NAMES[st.role], st.age, " · former player" if st.ex >= 0 else ""], 14, UI.GOLD if st.ex >= 0 else UI.MUTED))
		h2.add_child(tv)
		h2.add_child(_stars(st.stars))
		h2.add_child(UI.lbl(G.money(st.wage), 16, UI.TEXT, "cond"))
		var slot = ST.replace_slot(c, st.role)
		var cur = int((c.get("staff2", {}) if slot == 1 else c.staff).get(st.role, -1))
		var free = room + (s.staff[cur].wage if cur >= 0 else 0)
		var id = sid
		var word = "HIRE" if cur < 0 else "REPLACE"
		var hire = UI.chip(word if st.wage <= free else "TOO DEAR", UI.accent if st.wage <= free else Color(1, 1, 1, 0.05), UI.on_color(UI.accent) if st.wage <= free else UI.DIM, 13)
		UI.tap(hire, func():
			var err = ST.hire(c, id)
			UI.toast(err if err != "" else "%s hired" % st.ln, UI.RED if err != "" else UI.GREEN)
			refresh(), true)
		h2.add_child(hire)
		row.add_child(h2)
		v.add_child(row)
	var rp = pane(340, 6)
	h.add_child(rp[0])
	_budget_box(rp[1])
	rp[1].add_child(UI.wrap("Each job holds two people. With both places filled, hiring replaces the weaker of the two. Good players who retire sometimes come back as coaches.", 14, UI.DIM))


func _scouting():
	var s = G.s
	var u = s.user
	var c = G.uc()
	var h = panes()
	var lp = pane(0, 6)
	h.add_child(lp[0])
	var v = lp[1]
	var st = ST.stars(c, "scout")
	if st <= 0:
		v.add_child(UI.wrap("You have no head scout. Hire one in the staff market to start learning players' true ratings.", 18, UI.AMBER))
	else:
		v.add_child(UI.wrap("Your head scout (%s) learns more about every player from the region he covers each week. A better scout learns faster and gets closer to the truth." % ("%.1f stars" % st), 16, UI.MUTED))
	for reg in ST.REGIONS:
		var on = str(u.get("scout_region", "")) == reg
		var p = UI.panel(Color(UI.accent, 0.18) if on else Color(1, 1, 1, 0.03), 12, 12, 8, Color(UI.accent, 0.6) if on else UI.LINE)
		var row = UI.hb(10)
		for n in ST.REGIONS[reg].slice(0, 4):
			row.add_child(UI.flag(n, 24))
		var tv = UI.vb(-3)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl_fill(reg, 19, UI.TEXT, "semi"))
		var tot = 0.0
		var n2 = 0
		for pl in s.players.values():
			if pl.nat in ST.REGIONS[reg] and not pl.get("retired", false):
				tot += G.know(pl)
				n2 += 1
		tv.add_child(UI.lbl_fill("%d players · %d%% known" % [n2, int(tot * 100.0 / max(1, n2))], 14, UI.MUTED))
		row.add_child(tv)
		if on:
			row.add_child(UI.chip("SCOUTING", UI.accent, UI.on_color(UI.accent), 13))
		p.add_child(row)
		var rg = reg
		UI.tap(p, func():
			u.scout_region = rg
			refresh())
		v.add_child(p)
	var rp = pane(340, 6)
	h.add_child(rp[0])
	rp[1].add_child(UI.caps("How it works", 15, UI.accent))
	for line in ["Your own players and academy graduates: exact ratings.", "Players in your league: a fair idea from watching them.", "Everyone else: a rough range until scouted.", "Playing against a side teaches you a little about each of them."]:
		rp[1].add_child(UI.wrap("•  " + line, 15, UI.MUTED))
