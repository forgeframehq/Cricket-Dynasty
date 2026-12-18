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
	v.add_child(UI.caps("This season's goal", 15, UI.accent))
	v.add_child(UI.lbl(u.goal.get("text", "Set on 1 March"), 32, UI.TEXT, "xbold"))
	if not u.goal.is_empty():
		v.add_child(UI.wrap("The owner rates the squad the %s strongest in the %s." % [SN.ordinal(u.goal.rank), G.ul().name], 17, UI.MUTED))
		var pos = SN.position(c.id)
		v.add_child(UI.kv("Now", "%s in the table" % SN.ordinal(pos), UI.GREEN if pos <= u.goal.need else UI.AMBER, 18))
	v.add_child(UI.caps("Confidence", 15, UI.accent))
	var b = UI.bar(u.conf / 100.0, UI.cond_color(u.conf), 14)
	v.add_child(b)
	v.add_child(UI.wrap("%d%%. Wins lift it, defeats cost a little; the season's verdict counts most. Miss the goal two seasons running, or let confidence fall too low, and you are sacked." % int(u.conf), 16, UI.MUTED))
	if u.misses > 0:
		v.add_child(UI.wrap("You missed last season's goal: this one matters.", 17, UI.RED))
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
