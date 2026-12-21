extends "res://scripts/screens/screen.gd"
# The owner: this season's goals, confidence, your record and reputation.

const SN = preload("res://scripts/season.gd")
const MN = preload("res://scripts/mn.gd")
const PK = preload("res://scripts/perks.gd")


func build():
	var s = G.s
	var u = s.user
	var c = G.uc()
	body.add_child(UI.clubbar())
	var h = panes(16, 22)
	var ow = str(c.get("owner", "win"))
	# ---- the confidence gauge
	var gp = UI.panel(MN.PANEL, 18, 26, 16)
	gp.custom_minimum_size = Vector2(380 if UI.ts() < 1.2 else 340, 0)
	gp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var gv = UI.vb(8)
	gp.add_child(UI.scroll(gv))
	h.add_child(gp)
	gv.add_child(MN.tag(SN.OWNER_NAMES[ow].replace(" owner", "") + " owner", UI.GOLD, 18))
	gv.add_child(UI.wrap(SN.OWNER_NOTES[ow], 17, UI.MUTED))
	var g = MN.gauge(u.conf, 220)
	var gl = MN.big(str(int(u.conf)), 64)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	gl.offset_top = -74
	gl.offset_bottom = 0
	gl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	g.add_child(gl)
	gv.add_child(UI.center(g))
	var cl = UI.lbl("CONFIDENCE", 18, UI.MUTED, "xbold")
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gv.add_child(cl)
	gv.add_child(UI.wrap("Wins lift it a little and defeats cost a little; each goal met or missed at the end of the season counts most. At zero you are sacked, even mid-season.", 15, UI.MUTED))
	if not u.sacked:
		gv.add_child(PK.button("dinner", "", func():
			PK.dinner()
			refresh()))
	# how confidence has moved: each result and each season's goals
	var lg_ = u.get("conf_log", [])
	if lg_.size() >= 2:
		gv.add_child(MN.tag("How it has moved", UI.GOLD, 14))
		var ch = ConfChart.new()
		ch.pts = lg_
		ch.custom_minimum_size = Vector2(200, 110)
		gv.add_child(ch)
	if u.misses > 0:
		gv.add_child(UI.wrap("You missed a goal last season: the owner is watching.", 17, UI.RED, "semi"))
	# ---- this season's goals
	var mp = UI.panel(MN.PANEL, 18, 26, 16)
	mp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(12)
	mp.add_child(UI.scroll(v))
	h.add_child(mp)
	v.add_child(MN.tag("Goals for %d" % s.year, UI.GOLD, 18))
	var goals = u.get("goals", [])
	if goals.is_empty():
		v.add_child(MN.big("SET ON 1 MARCH", 40))
		v.add_child(UI.wrap("Before the league starts the owner gives you two goals: a finishing place from your squad's strength, and one that matches the owner's personality.", 17, UI.MUTED))
	for x in goals:
		var gs = SN.goal_status(x)
		var col = [UI.RED, UI.GREEN, UI.GOLD, UI.MUTED][gs[0]]
		var gpn = UI.panel(Color(col, 0.1), 14, 22, 12)
		var gh = UI.hb(14)
		var gtv = UI.vb(-4)
		gtv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gtv.add_child(UI.wrap(x.text.to_upper(), 28, UI.TEXT, "xbold"))
		gtv.add_child(UI.lbl(["Behind", "On track", "Beating it", "Too early to tell"][gs[0]].to_upper(), 16, col, "xbold"))
		gh.add_child(gtv)
		var st = MN.big(str(gs[1]).to_upper(), 30, col)
		st.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		gh.add_child(st)
		gpn.add_child(gh)
		v.add_child(gpn)
	# ---- you
	var rp = UI.panel(MN.PANEL, 18, 26, 16)
	rp.custom_minimum_size = Vector2(330 if UI.ts() < 1.2 else 300, 0)
	rp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var r = UI.vb(10)
	rp.add_child(UI.scroll(r))
	h.add_child(rp)
	r.add_child(MN.tag(u.name, UI.GOLD, 18))
	var rr = UI.hb(14)
	rr.add_child(MN.big(str(int(u.rep)), 56))
	var sv = UI.vb(0)
	sv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sv.add_child(UI.lbl("REPUTATION", 14, UI.MUTED, "xbold"))
	sv.add_child(UI.stars(u.rep, 24))
	rr.add_child(sv)
	r.add_child(rr)
	var fr = UI.hb(20)
	fr.add_child(MN.fact("Seasons", str(u.seasons)))
	fr.add_child(MN.fact("Matches won", str(u.record.w), UI.GREEN))
	fr.add_child(MN.fact("Matches lost", str(u.record.l), UI.RED))
	r.add_child(fr)
	r.add_child(MN.fact("Trophies", str(u.trophies.size()), UI.GOLD, 40))
	r.add_child(UI.wrap("Your record as a head coach, in every job. A good reputation brings offers from other franchises after each season.", 15, UI.MUTED))
	# career: every season, where and how it ended
	r.add_child(MN.tag("Career", UI.GOLD, 14))
	var hist = s.history.duplicate()
	hist.reverse()
	if hist.is_empty():
		r.add_child(UI.lbl("%d: %s, first season" % [s.year, c.name], 15, UI.TEXT, "semi"))
	for x in hist.slice(0, 8):
		r.add_child(UI.kv("%d  %s" % [int(x.year), str(x.club_name)], SN.ordinal(int(x.finish)), UI.TEXT, 15))


class ConfChart extends Control:
	# owner confidence over time: a line, green above 55, amber, red under 30; dots for each result
	var pts: Array = []

	func _draw():
		var w = size.x
		var h = size.y
		for lvl in [30.0, 55.0]:
			var y = h - h * lvl / 100.0
			draw_line(Vector2(0, y), Vector2(w, y), Color(0.5, 0.5, 0.5, 0.25), 1.0)
		var n = pts.size()
		var prev = null
		for i in n:
			var v = float(pts[i][1])
			var p = Vector2(w * i / max(1, n - 1), h - h * v / 100.0)
			var col = UI.GREEN if v >= 55 else (UI.AMBER if v >= 30 else UI.RED)
			if prev != null:
				draw_line(prev, p, col, 2.5, true)
			var why = str(pts[i][2])
			draw_circle(p, 4.0 if why == "Goals" else 2.5, UI.GOLD if why == "Goals" else col)
			prev = p
