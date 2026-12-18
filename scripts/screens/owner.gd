extends "res://scripts/screens/screen.gd"
# The owner: this season's goal, confidence, your record and reputation.

const SN = preload("res://scripts/season.gd")


func build():
	var s = G.s
	var u = s.user
	var c = G.uc()
	body.add_child(UI.clubbar())
	var h = panes()
	var lp = pane(0, 8)
	h.add_child(lp[0])
	var v = lp[1]
	var ow = str(c.get("owner", "win"))
	v.add_child(UI.caps(SN.OWNER_NAMES[ow], 15, UI.GOLD))
	v.add_child(UI.wrap(SN.OWNER_NOTES[ow], 16, UI.MUTED))
	v.add_child(UI.caps("Goals for %d" % s.year, 15, UI.accent))
	var goals = u.get("goals", [])
	if goals.is_empty():
		v.add_child(UI.lbl("The owner sets the goals on 1 March.", 20, UI.MUTED))
	for x in goals:
		var gs = SN.goal_status(x)
		var row = UI.hb(10)
		row.add_child(UI.lbl_fill(x.text, 22, UI.TEXT, "semi"))
		row.add_child(UI.chip(gs[1], Color([UI.RED, UI.GREEN, UI.GOLD][gs[0]], 0.16), [UI.RED, UI.GREEN, UI.GOLD][gs[0]], 15))
		v.add_child(row)
	v.add_child(UI.caps("Confidence", 15, UI.accent))
	var b = UI.bar(u.conf / 100.0, UI.cond_color(u.conf), 14)
	v.add_child(b)
	v.add_child(UI.wrap("%d%%. Wins lift it a little and defeats cost a little; each goal met or missed at the end of the season counts most. If it reaches zero you are sacked, even in the middle of a season." % int(u.conf), 16, UI.MUTED))
	if u.misses > 0:
		v.add_child(UI.wrap("You missed a goal last season: the owner is watching.", 17, UI.RED))
	var rp = pane(360, 6)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(UI.caps(u.name, 15, UI.accent))
	r.add_child(UI.kv("Reputation", "%d" % int(u.rep), UI.TEXT, 18))
	r.add_child(UI.stars(u.rep))
	r.add_child(UI.kv("Seasons", str(u.seasons), UI.TEXT, 18))
	r.add_child(UI.kv("Matches", "%d (won %d, lost %d)" % [u.record.p, u.record.w, u.record.l], UI.TEXT, 18))
	r.add_child(UI.kv("Trophies", str(u.trophies.size()), UI.GOLD, 18))
	r.add_child(UI.wrap("A good reputation brings offers from bigger franchises after each season.", 15, UI.DIM))
