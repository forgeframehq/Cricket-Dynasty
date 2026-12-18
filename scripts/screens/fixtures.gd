extends "res://scripts/screens/screen.gd"
# Fixtures and results: your franchise's season, or a whole league by date.

const CW = preload("res://scripts/cw.gd")

var all := false


func build():
	var s = G.s
	var c = G.uc()
	all = bool(args.get("all", all))
	var sw = UI.seg(["%s" % c.short, "Whole league"], 1 if all else 0, func(i):
		args["all"] = i == 1
		refresh(), 16, 6)
	body.add_child(UI.topbar("Fixtures %d" % s.year, true, sw))
	var h = panes()
	var lp = pane(0, 4)
	h.add_child(lp[0])
	var v = lp[1]
	if not all:
		var ws = s.get("intl", [])
		if not ws.is_empty():
			v.add_child(UI.caps("International windows", 14, UI.BLUE))
			for w in ws:
				var mine = []
				for pid in c.players:
					if s.players[pid].nat in w.nats and (pid in w.squads or (w.squads.is_empty() and not G.intl_for(pid).filter(func(x): return x.name == w.name).is_empty())):
						mine.append(G.pname(s.players[pid]))
				v.add_child(UI.wrap("%s to %s · %s%s" % [G.short_date(w.start), G.short_date(w.end), w.name, (" · away: " + ", ".join(mine)) if not mine.is_empty() else ""], 15, UI.BLUE if not mine.is_empty() else UI.DIM))
			v.add_child(UI.sp(0, 4))
		var fx = G.club_fixtures(c.id)
		if fx.is_empty():
			v.add_child(UI.lbl("The fixtures come out on 15 November.", 18, UI.MUTED))
		for f in fx:
			var ff = f
			var cb = Callable()
			if not f.played and f.day == s.day:
				cb = func(): UI.main.root("match", {"fx": ff})
			v.add_child(CW.fx_row(f, c.id, cb))
		return
	var lg = G.ul()
	var days = {}
	for f in s.fixtures:
		if f.lg == lg.id:
			if not days.has(f.day):
				days[f.day] = []
			days[f.day].append(f)
	var keys = days.keys()
	keys.sort()
	for d in keys:
		v.add_child(UI.caps(G.fmt_date(d), 14, UI.accent))
		for f in days[d]:
			var row = UI.hb(8)
			var hc = s.clubs[f.h]
			var ac = s.clubs[f.a]
			row.add_child(UI.badge(hc, 24))
			var hl = UI.lbl_fill(hc.name, 17, UI.GOLD if f.res != null and f.res.win_cid == hc.id else UI.TEXT)
			row.add_child(hl)
			var mid = UI.lbl("%s  v  %s" % [CW.score_of(f, f.h), CW.score_of(f, f.a)] if f.res != null else "v", 16, UI.MUTED, "cond")
			mid.custom_minimum_size = Vector2(150, 0)
			mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(mid)
			var al = UI.lbl_fill(ac.name, 17, UI.GOLD if f.res != null and f.res.win_cid == ac.id else UI.TEXT)
			al.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(al)
			row.add_child(UI.badge(ac, 24))
			var p = UI.panel(Color(UI.accent, 0.14) if c.id in [f.h, f.a] else Color(1, 1, 1, 0.02), 8, 8, 4)
			p.add_child(row)
			if f.res != null:
				var ff = f
				UI.tap(p, func(): UI.main.open("match", {"fx": ff, "view": true}))
			v.add_child(p)
