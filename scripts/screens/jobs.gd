extends "res://scripts/screens/screen.gd"
# Jobs: franchises that would hire you. After a sacking it is the only way back.

const SN = preload("res://scripts/season.gd")


func build():
	var s = G.s
	var u = s.user
	body.add_child(UI.topbar("Jobs", not u.sacked))
	var h = panes()
	var lp = pane(0, 6)
	h.add_child(lp[0])
	var v = lp[1]
	if u.sacked:
		v.add_child(UI.wrap("You are out of work. Pick one of the franchises below to start again.", 19, UI.AMBER))
		if u.jobs.is_empty():
			# nobody asked: the weakest franchises in the smallest league will always talk
			var opts = []
			for c in s.clubs:
				if s.leagues[c.lg].tier == 1 and c.id != u.club:
					opts.append(c.id)
			opts.sort_custom(func(a, b): return s.clubs[a].rep < s.clubs[b].rep)
			u.jobs = opts.slice(0, 3)
	if u.jobs.is_empty():
		v.add_child(UI.lbl("No offers right now. Offers come after each season.", 18, UI.MUTED))
	for cid in u.jobs:
		var c = s.clubs[cid]
		var lg = s.leagues[c.lg]
		var p = UI.panel(UI.CARD2, 14, 14, 10, UI.LINE)
		var row = UI.hb(12)
		row.add_child(UI.badge(c, 50))
		var tv = UI.vb(-3)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl_fill(c.name, 22, UI.TEXT, "semi"))
		tv.add_child(UI.lbl_fill("%s · %s last season" % [lg.name, SN.ordinal(SN.position(cid))], 15, UI.MUTED))
		row.add_child(tv)
		var id = cid
		row.add_child(UI.btn("Take job", func(): UI.confirm("Join %s?" % c.name, "You leave %s and become head coach of %s." % [G.uc().name, c.name] if not u.sacked else "You become head coach of %s." % c.name, "Join", func():
			G.take_job(id)
			G.autosave()
			UI.main.root("home")), "primary", "", 48))
		p.add_child(row)
		v.add_child(p)
