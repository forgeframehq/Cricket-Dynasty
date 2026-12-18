extends "res://scripts/screens/screen.gd"
# Your career: every season, and the trophy cabinet.


func build():
	var s = G.s
	var u = s.user
	body.add_child(UI.topbar("Trophy cabinet"))
	var h = panes()
	var lp = pane(380, 6)
	h.add_child(lp[0])
	var v = lp[1]
	v.add_child(UI.caps("Trophies", 15, UI.GOLD))
	if u.trophies.is_empty():
		v.add_child(UI.lbl("None yet. Go and win one.", 18, UI.MUTED))
	for t in u.trophies:
		var row = UI.hb(10)
		row.add_child(UI.trophy(t.title, 56))
		var tv = UI.vb(-3)
		tv.add_child(UI.lbl("%s %d" % [t.title, t.year], 20, UI.TEXT, "semi"))
		tv.add_child(UI.lbl(t.club, 15, UI.MUTED))
		row.add_child(tv)
		v.add_child(row)
	var rp = pane(0, 3)
	h.add_child(rp[0])
	var w = [-60, 0, 0, -70, -60, -90]
	rp[1].add_child(UI.trow(["Year", "Franchise", "Goal", "Finish", "W-L", "Verdict"], w, {"head": true}))
	for e in s.history:
		var fin = {1: "Champions", 2: "Final"}.get(e.finish, str(e.finish))
		rp[1].add_child(UI.trow([str(e.year), e.club_name, e.goal, fin, "%d-%d" % [e.w, e.l], e.verdict.capitalize()], w, {"cols": {5: UI.RED if e.verdict == "missed" else UI.GREEN}}))
	if s.history.is_empty():
		rp[1].add_child(UI.lbl("Your first season is under way.", 17, UI.DIM))
