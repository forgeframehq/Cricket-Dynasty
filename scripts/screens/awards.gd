extends "res://scripts/screens/screen.gd"
# The awards night at the end of the user's league season (Sudhi 2026-12-19): the season's winners revealed one
# card at a time, then the Team of the Season. Continue goes on to the owner's season review.

const MN = preload("res://scripts/mn.gd")
const W = preload("res://scripts/world.gd")


func build():
	var s = G.s
	var rv = s.review
	if rv == null or rv.get("awards", []).is_empty():
		body.add_child(UI.topbar("Awards night"))
		return
	var aw = rv.awards[0]
	var lg = s.leagues[aw.lg]
	var cont = UI.btn("Continue", _close, "primary", "chevron-right", 50)
	body.add_child(UI.topbar("Awards night · %s %d" % [lg.short, rv.year], false, cont))
	var h = panes()
	var lp = pane(0, 8)
	h.add_child(lp[0])
	var v = lp[1]
	var g = GridContainer.new()
	g.columns = 3 if get_viewport_rect().size.x >= 1250 else 2
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	var cards = []
	for it in [["Golden Bat", "bat", "%d runs" % int(aw.runs)], ["Golden Ball", "bowl", "%d wickets" % int(aw.wkts)],
			["Most Valuable Player", "mvp", ""], ["Emerging Player", "emerging", "23 or younger"],
			["Safest Hands", "catcher", "%d catches" % int(aw.get("catches", 0))]]:
		var pid = int(aw.get(it[1], -1))
		if pid < 0 or not s.players.has(pid):
			continue
		var p = s.players[pid]
		var c = s.clubs[p.club] if p.club >= 0 else null
		var mine = p.club == s.user.club
		cards.append(_card(it[0], "%s %s" % [p.fn, p.ln], c.name if c != null else "", it[2], mine, func(): UI.main.open("player", {"pid": pid})))
	var coy = int(aw.get("coach", -1))
	if coy >= 0:
		var cc = s.clubs[coy]
		var you = coy == s.user.club
		var who = s.user.get("name", "You") if you else "Head coach, " + cc.name
		var gain = int(aw.get("coach_gain", 0))
		var note = "finished %s, %s" % [SN_ord(cc.id), ("%d place%s above the pre-season pick" % [gain, "" if gain == 1 else "s"]) if gain > 0 else "as expected"]
		cards.append(_card("Coach of the Year", who if not you else "You!", cc.name, note, you, Callable()))
	for i in cards.size():
		g.add_child(cards[i])
		# revealed one after another, like the envelopes on the night (nothing waits on it: Continue works at once)
		cards[i].modulate.a = 0.0
		var tw = cards[i].create_tween()
		tw.tween_interval(0.25 + i * 0.35)
		tw.tween_property(cards[i], "modulate:a", 1.0, 0.4)
	# right: the Team of the Season
	var rp = pane(360, 4)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(MN.tag("Team of the Season", UI.GOLD, 18))
	for pid in aw.get("team", []):
		if not s.players.has(pid):
			continue
		var p = s.players[pid]
		var row = UI.hb(8)
		row.add_child(UI.flag(p.nat, 26))
		var nl = UI.lbl("%s %s" % [p.fn, p.ln], 18, UI.GOLD if p.club == s.user.club else UI.TEXT, "semi")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(UI.fit(nl, 0.7, "%s. %s" % [p.fn.left(1), p.ln]))
		row.add_child(UI.lbl(W.role_label(p), 15, MN.role_ink(p), "xbold"))
		row.add_child(UI.lbl(s.clubs[p.club].short if p.club >= 0 else "", 15, UI.MUTED, "xbold"))
		var id = pid
		UI.tap(row, func(): UI.main.open("player", {"pid": id}))
		r.add_child(row)


func SN_ord(cid: int) -> String:
	var SN = load("res://scripts/season.gd")
	return SN.ordinal(SN.finish(cid))


func _card(title: String, name: String, team: String, note: String, mine: bool, cb: Callable) -> Control:
	var p = UI.panel(Color(UI.GOLD, 0.14) if mine else UI.CARD2, 14, 16, 12, Color(UI.GOLD, 0.8) if mine else UI.LINE)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(0, 230)
	var v = UI.vb(2)
	var th = UI.hb(8)
	th.add_child(UI.icon("trophy", 24, UI.GOLD))
	var tl = UI.caps(title, 18, UI.GOLD)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(UI.fit(tl, 0.7))
	v.add_child(th)
	var gap = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(gap)
	var nl = UI.lbl(name, 32, UI.TEXT, "xbold")
	v.add_child(UI.fit(nl, 0.6))
	if team != "":
		v.add_child(UI.lbl_fill(team, 16, UI.MUTED))
	if note != "":
		v.add_child(UI.wrap(note, 17, UI.accent, "semi"))
	p.add_child(v)
	if cb.is_valid():
		UI.tap(p, cb)
	return p


func _close():
	var s = G.s
	if s.review != null:
		s.review["aw_seen"] = true
	UI.main.root("review")
