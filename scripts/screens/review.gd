extends "res://scripts/screens/screen.gd"
# The season review: where you finished, the owner's verdict, the league awards. Continue to close it.

const SN = preload("res://scripts/season.gd")
const CW = preload("res://scripts/cw.gd")


func build():
	var s = G.s
	var rv = s.review
	if rv == null:
		body.add_child(UI.topbar("Season review"))
		return
	var cont = UI.btn("Continue", _close, "primary", "chevron-right", 50)
	body.add_child(UI.topbar("Season %d review" % rv.year, false, cont))
	var h = panes()
	var lp = pane(0, 8)
	h.add_child(lp[0])
	var v = lp[1]
	var fin = rv.finish
	var place = {1: "Champions!", 2: "Runners-up", 3: "Third", 4: "Fourth"}.get(fin, "%s in the table" % SN.ordinal(fin))
	v.add_child(UI.lbl(place, 40, UI.GOLD if fin == 1 else UI.TEXT, "xbold"))
	for x in s.user.get("goals", []):
		var gs = SN.goal_status(x)
		v.add_child(UI.kv(x.text, ["Missed", "Met", "Beaten", "Met"][gs[0]] + " · " + gs[1], [UI.RED, UI.GREEN, UI.GOLD, UI.GREEN][gs[0]], 17))
	var vc = {"beaten": [UI.GREEN, "Goal beaten. The owner is delighted."], "met": [UI.GREEN, "Goal met. The owner is happy."], "missed": [UI.RED, "Goal missed. The owner is not happy."]}.get(rv.verdict, [UI.TEXT, ""])
	v.add_child(UI.lbl(vc[1], 22, vc[0], "semi"))
	if rv.sacked:
		v.add_child(UI.wrap("You have been sacked. Look for a new job.", 20, UI.RED))
	v.add_child(UI.kv("Owner confidence", "%d%%" % int(s.user.conf), UI.TEXT, 18))
	if not s.user.jobs.is_empty():
		v.add_child(UI.wrap("%d franchise%s would like to talk to you." % [s.user.jobs.size(), "" if s.user.jobs.size() == 1 else "s"], 17, UI.accent))
	var rp = pane(420, 6)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(UI.caps("Awards", 15, UI.accent))
	for aw in rv.awards:
		var lg = s.leagues[aw.lg]
		r.add_child(UI.lbl(lg.name, 18, UI.TEXT, "semi"))
		for it in [["Most runs", aw.bat, "%d runs" % aw.runs], ["Most wickets", aw.bowl, "%d wkts" % aw.wkts], ["MVP", aw.mvp, ""]]:
			if it[1] < 0:
				continue
			var p = s.players[it[1]]
			var row = UI.hb(8)
			row.add_child(UI.lbl(it[0], 15, UI.MUTED))
			row.add_child(UI.sp())
			row.add_child(UI.lbl("%s %s" % [G.pname(p), ("(" + it[2] + ")") if it[2] != "" else ""], 15, UI.TEXT))
			var id = p.id
			UI.tap(row, func(): CW.open_player(id))
			r.add_child(row)


func _close():
	var s = G.s
	s.review = null
	G.autosave()
	if s.user.sacked:
		UI.main.root("jobs", {"sacked": true})
	else:
		UI.main.root("home")
