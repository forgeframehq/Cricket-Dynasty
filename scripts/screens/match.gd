extends "res://scripts/screens/screen.gd"
# A match: the toss, then over by over. At each over break the user sets the plan (bowler, field and plan when
# bowling; each batter's intent, running and the next batter when batting), then plays the next over ball by ball,
# or sims ahead. Play stops on its own for wickets (when batting), reviews, phase changes and the innings break.
# With args.view (or once the match is over) it shows the result and the scorecard.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const E = preload("res://scripts/engine.gd")
const GROUND = preload("res://scripts/widgets/ground.gd")

const SPEEDS = [0.9, 0.45, 0.12]
const PHASE_NAME = {"pp": "Powerplay", "mid": "Middle overs", "death": "Death overs"}

var f: Dictionary
var m = null
var k := 0                 # the user's side in the engine: 0 home, 1 away
var running := false
var mode := "over"         # over / to / inns
var to_over := 0
var tab := 0               # scorecard innings shown
var stop_note := ""        # why play stopped, shown above the controls
# live nodes updated ball by ball
var gr: Control = null
var l_score: Label
var l_sub: Label
var l_bat: VBoxContainer
var l_over: HBoxContainer
var feed: VBoxContainer


func build():
	f = args.get("fx", {})
	if f.is_empty():
		body.add_child(UI.topbar("Match"))
		return
	k = 0 if f.h == G.s.user.club else 1
	if f.played or args.get("view", false):
		_result_view()
		return
	if G.live != null and G.ui.get("live_fx", -1) == f.id:
		m = G.live
	if m == null:
		_pre()
	elif m.done:
		_finish()
	elif m.toss.get("bat", -1) == -1:
		_toss_choice()
	else:
		_live()


# ---------------------------------------------------------------- before the toss

func _pre():
	var s = G.s
	var home = s.clubs[f.h]
	var away = s.clubs[f.a]
	body.add_child(UI.topbar("%s v %s" % [home.short, away.short]))
	var h = panes()
	for cid in [f.h, f.a]:
		var c = s.clubs[cid]
		var pv = pane(330, 3)
		h.add_child(pv[0])
		var v = pv[1]
		var top = UI.hb(10)
		top.add_child(UI.badge(c, 40))
		top.add_child(UI.lbl_fill(c.name, 21, UI.TEXT, "semi"))
		v.add_child(top)
		var sel = {"xi": c.xi, "wk": c.wk} if cid == s.user.club else G.pick_xi(c)
		if cid == s.user.club:
			G.fix_selection(c)
			sel = {"xi": c.xi, "wk": c.wk}
		for i in sel.xi.size():
			var p = s.players[sel.xi[i]]
			var r = UI.hb(6)
			r.add_child(UI.lbl("%d" % (i + 1), 15, UI.DIM, "cond"))
			r.add_child(UI.flag(p.nat, 20))
			r.add_child(UI.lbl_fill("%s %s%s" % [p.fn[0], p.ln, " (wk)" if p.id == sel.wk else ""], 17, UI.TEXT))
			r.add_child(CW.role_chip(p, 12))
			v.add_child(r)
	var cv = pane(0, 10)
	h.add_child(cv[0])
	var v2 = cv[1]
	var venue = s.clubs[f.h]
	v2.add_child(UI.caps(f.stage if f.stage != "" else "League game %d" % f.round, 16, UI.accent))
	v2.add_child(UI.lbl_fill(venue.ground, 22, UI.TEXT, "semi"))
	v2.add_child(UI.kv("Pitch", venue.pitch.capitalize(), UI.TEXT, 18))
	v2.add_child(UI.wrap({"flat": "Flat: good for batting, big totals.", "balanced": "Balanced: a fair contest.", "green": "Green: help for the seamers early on.", "turning": "Turning: the spinners will enjoy it."}.get(venue.pitch, ""), 15, UI.DIM))
	var probs = G.check_selection(s.clubs[s.user.club])
	for p in probs:
		v2.add_child(UI.wrap(p, 15, UI.AMBER))
	v2.add_child(UI.btn("Edit the XI", func(): UI.main.open("squad", {"tab": 1}), "secondary", "", 50))
	v2.add_child(UI.btn("Toss", _do_toss, "primary", "play", 56))
	v2.add_child(UI.btn("Instant result", _instant, "ghost", "", 46))


func _new_engine():
	m = G.new_match(f, k)
	G.live = m
	G.ui["live_fx"] = f.id


func _do_toss():
	_new_engine()
	m.do_toss(k)
	UI.sfx("click", -8.0)
	if m.toss.winner == k:
		UI.toast("You won the toss", UI.GREEN)
	else:
		UI.toast("%s won the toss and chose to %s" % [G.s.clubs[[f.h, f.a][m.toss.winner]].short, "bat" if m.toss.bat == m.toss.winner else "bowl"], UI.TEXT)
	refresh()


func _instant():
	_new_engine()
	m.sim_all()
	_finish()


func _toss_choice():
	body.add_child(UI.topbar("The toss"))
	var h = panes()
	var pv = pane()
	h.add_child(pv[0])
	var v = pv[1]
	v.add_child(UI.lbl("You won the toss.", 30, UI.TEXT, "xbold"))
	var venue = G.s.clubs[f.h]
	v.add_child(UI.wrap("%s pitch. Most sides choose to chase here%s." % [venue.pitch.capitalize(), "" if venue.pitch != "turning" else ", but on a turning pitch batting first can pay"], 19, UI.MUTED))
	var row = UI.hb(12)
	var b1 = UI.btn("Bat first", func():
		m.choose_toss(m.toss.winner == k)
		refresh(), "primary", "", 64)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b2 = UI.btn("Bowl first", func():
		m.choose_toss(m.toss.winner != k)
		refresh(), "secondary", "", 64)
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b1)
	row.add_child(b2)
	v.add_child(row)


# ---------------------------------------------------------------- live

func _uteam() -> Dictionary:
	return m.teams[k]


func _batting() -> bool:
	return m.inns[m.cur].bat == k


func _live():
	var inn = m.inns[m.cur]
	_header()
	var h = panes(12, 16)
	# left: the ground and who is in
	var lp = UI.panel(UI.CARD, 18, 12, 10, UI.LINE)
	lp.custom_minimum_size = Vector2(430, 0)
	var lv = UI.vb(6)
	gr = GROUND.new()
	gr.custom_minimum_size = Vector2(400, 300)
	gr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bowl_c = G.s.clubs[m.teams[inn.bowl].cid]
	gr.c1 = Color(bowl_c.c1)
	gr.c2 = Color(bowl_c.c2).darkened(0.6)
	lv.add_child(gr)
	l_bat = UI.vb(2)
	lv.add_child(l_bat)
	lp.add_child(lv)
	h.add_child(lp)
	# right: controls at a break, commentary while playing
	var rp = pane(0, 8)
	h.add_child(rp[0])
	var r = rp[1]
	if running:
		_feed_panel(r)
	elif m.pending != null:
		_review_panel(r)
	elif m.cur == 1 and inn.balls == 0 and inn.bowler == -1 and not m.super_over and not G.ui.get("break_seen", false):
		_break_panel(r)
	else:
		_controls(r)
	_update_live(null)


func _header():
	var bar = UI.panel(UI.CARD2, 0, 20, 8, UI.LINE)
	var h = UI.hb(14)
	var inn = m.inns[m.cur]
	var bt = G.s.clubs[m.teams[inn.bat].cid]
	h.add_child(UI.badge(bt, 44))
	var sv = UI.vb(-6)
	l_score = UI.lbl("", 34, UI.TEXT, "xbold")
	sv.add_child(l_score)
	l_sub = UI.lbl("", 16, UI.MUTED)
	sv.add_child(l_sub)
	h.add_child(sv)
	var spc = Control.new()
	spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spc)
	l_over = UI.hb(4)
	l_over.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l_over)
	if m.cur >= 1:
		var first = m.inns[0]
		var fc = G.s.clubs[m.teams[first.bat].cid]
		h.add_child(UI.chip("%s %s" % [fc.short, m.score_text(0).split(" ")[0]], Color(1, 1, 1, 0.06), UI.MUTED, 16))
	bar.add_child(h)
	body.add_child(UI.margin(bar, 16, 4, 16, 0))


func _update_live(ev):
	if m == null or l_score == null or not is_instance_valid(l_score):
		return
	var inn = m.inns[m.cur]
	var bt = G.s.clubs[m.teams[inn.bat].cid]
	l_score.text = "%s  %d/%d" % [bt.short, inn.runs, inn.wkts]
	var sub = "%s ov · RR %.2f" % [m.overs_text(inn.balls), m.crr()]
	if inn.get("so", false):
		sub = "SUPER OVER · %s" % m.overs_text(inn.balls)
	if inn.target != null:
		var need = inn.target - inn.runs
		var left = (6 if inn.get("so", false) else E.OVERS * 6) - inn.balls
		sub += " · need %d from %d" % [max(0, need), left]
		if not inn.get("so", false):
			sub += " · RRR %.2f" % m.rrr()
	elif not inn.get("so", false):
		sub += " · %s" % PHASE_NAME[m.phase(m.over_no())]
	l_sub.text = sub
	for c in l_over.get_children():
		c.queue_free()
	for b in inn.over_balls:
		var col = UI.MUTED
		var txt = str(b)
		if txt == "W": col = UI.RED
		elif txt == "4": col = UI.AMBER
		elif txt == "6": col = UI.GOLD
		elif txt == ".": col = UI.DIM
		elif txt.ends_with("wd") or txt.ends_with("nb") or txt.ends_with("lb"): col = UI.BLUE
		var ch = UI.chip(txt, Color(col, 0.18), col, 16, 34)
		l_over.add_child(ch)
	# batters and bowler
	for c in l_bat.get_children():
		c.queue_free()
	for pid in [inn.striker, inn.non]:
		if pid < 0 or not inn.card.has(pid):
			continue
		var cd = inn.card[pid]
		var p = G.s.players[pid]
		var r = UI.hb(6)
		r.add_child(UI.lbl("●" if pid == inn.striker else " ", 14, UI.accent))
		r.add_child(UI.lbl_fill("%s %s" % [p.fn[0], p.ln], 18, UI.TEXT if pid == inn.striker else UI.MUTED, "semi"))
		r.add_child(UI.lbl("%d (%d)" % [cd.r, cd.b], 18, UI.TEXT, "cond"))
		l_bat.add_child(r)
	var bid = inn.bowler if inn.bowler != -1 else inn.last_bowler
	if bid != -1 and inn.bowling.has(bid):
		var b = inn.bowling[bid]
		var bp = G.s.players[bid]
		var br = UI.hb(6)
		br.add_child(UI.lbl("◆", 14, UI.DIM))
		br.add_child(UI.lbl_fill("%s %s" % [bp.fn[0], bp.ln], 17, UI.MUTED))
		br.add_child(UI.lbl("%s-%d-%d-%d" % [m.overs_text(b.balls), b.maid, b.r, b.w], 17, UI.MUTED, "cond"))
		l_bat.add_child(br)
	if gr != null and is_instance_valid(gr):
		var striker_p = G.s.players.get(inn.striker, null)
		var bw = G.s.players.get(bid, null) if bid != -1 else null
		gr.set_view(inn.field, bw != null and W.is_spin(bw), striker_p != null and striker_p.hand == "L")
		if ev != null and not ev.is_empty():
			gr.play_ball(ev.get("ang", 0.0), ev.get("dist", 0.0) if ev.get("legal", true) or ev.get("runs", 0) > 1 else 0.0, ev.get("bat_runs", ev.get("runs", 0)), ev.get("wkt") != null)
	if feed != null and is_instance_valid(feed) and ev != null and not ev.is_empty():
		feed.add_child(_ev_line(ev))
		feed.move_child(feed.get_child(feed.get_child_count() - 1), 0)
		while feed.get_child_count() > 14:
			feed.get_child(feed.get_child_count() - 1).free()


func _ev_line(ev: Dictionary) -> Control:
	var h = UI.hb(8)
	var tag = "%d.%d" % [ev.get("over", 0), ev.get("ball", 0)]
	h.add_child(UI.lbl(tag, 16, UI.DIM, "cond"))
	var col = UI.TEXT
	if ev.get("wkt") != null: col = UI.RED
	elif ev.get("bat_runs", 0) >= 6: col = UI.GOLD
	elif ev.get("bat_runs", 0) == 4: col = UI.AMBER
	elif ev.has("sub"): col = UI.accent
	var l = UI.wrap(str(ev.get("text", "")), 17, col)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


func _feed_panel(r: VBoxContainer):
	var top = UI.hb(8)
	top.add_child(UI.caps("Ball by ball", 16, UI.accent))
	top.add_child(UI.sp())
	top.add_child(UI.seg(["Slow", "Normal", "Fast"], int(G.settings.get("mspeed", 1)), func(i):
		G.settings["mspeed"] = i
		G.save_settings(), 15, 4))
	var pz = UI.chip("PAUSE", UI.accent, UI.on_color(UI.accent), 16)
	UI.tap(pz, func():
		running = false
		stop_note = "Paused"
		refresh(), true)
	top.add_child(pz)
	r.add_child(top)
	feed = UI.vb(4)
	r.add_child(feed)
	var recent = m.events.slice(max(0, m.events.size() - 8))
	recent.reverse()
	for ev in recent:
		feed.add_child(_ev_line(ev))


func _controls(r: VBoxContainer):
	var inn = m.inns[m.cur]
	var t = _uteam()
	var ov = m.over_no()
	if stop_note != "":
		r.add_child(UI.wrap(stop_note, 17, UI.AMBER))
	var head = UI.hb(8)
	head.add_child(UI.caps(("Super Over" if inn.get("so", false) else "Over %d · %s" % [ov + 1, PHASE_NAME[m.phase(ov)]]), 17, UI.accent))
	head.add_child(UI.sp())
	if not m.timeout_used[k] and not inn.get("so", false):
		var to = UI.chip("TIMEOUT", Color(1, 1, 1, 0.06), UI.TEXT, 15)
		UI.tap(to, func():
			if m.call_timeout(k):
				UI.toast("Strategic timeout: your side gets a lift for the next over", UI.GREEN)
				refresh(), true)
		head.add_child(to)
	if not m.sub_used[k] and not t.subs.is_empty() and not inn.get("so", false):
		var ss = UI.chip("SUPER SUB", Color(1, 1, 1, 0.06), UI.TEXT, 15)
		UI.tap(ss, _super_sub_sheet, true)
		head.add_child(ss)
	r.add_child(head)
	if inn.get("so", false):
		r.add_child(UI.wrap("The match is tied. Six balls each: three batters, one bowler. Most runs wins.", 17, UI.MUTED))
	elif _batting():
		_bat_controls(r, inn, t)
	else:
		_bowl_controls(r, inn, t)
	r.add_child(UI.divider())
	_play_buttons(r, inn)


func _bat_controls(r: VBoxContainer, inn: Dictionary, t: Dictionary):
	if inn.target != null:
		var need = inn.target - inn.runs
		var left = E.OVERS * 6 - inn.balls
		var rr = need * 6.0 / max(1, left)
		var tip = "Steady: keep wickets in hand." if rr < 8.5 else ("Push on: the rate is climbing." if rr < 11.0 else "Time to attack: the rate is getting away.")
		var wk_left = 10 - inn.wkts
		if wk_left <= 3 and rr < 11.0: tip = "Wickets are short: rotate the strike and let the set batter finish."
		r.add_child(UI.wrap("Chase: %d from %d balls (%.2f an over). %s" % [need, left, rr, tip], 17, UI.TEXT))
	else:
		var proj = inn.runs + int(m.crr() * (E.OVERS * 6 - inn.balls) / 6.0 * (1.12 if m.over_no() < 16 else 1.0))
		r.add_child(UI.wrap("Projected total about %d at this rate." % proj, 17, UI.MUTED))
	for pid in [inn.striker, inn.non]:
		if pid < 0:
			continue
		var p = G.s.players[pid]
		var cur_i = m.intent_of(inn, pid)
		var box = UI.vb(2)
		var nh = UI.hb(6)
		nh.add_child(UI.lbl_fill("%s %s  %d (%d)" % [p.fn[0], p.ln, inn.card[pid].r, inn.card[pid].b], 18, UI.TEXT, "semi"))
		var warn = _matchup(p)
		if warn != "":
			nh.add_child(UI.lbl(warn, 14, UI.AMBER))
		box.add_child(nh)
		var id = pid
		box.add_child(UI.seg(E.INTENTS, cur_i, func(i):
			t.bat.intent[id] = i
			refresh(), 15, 5))
		r.add_child(box)
	var row = UI.hb(10)
	var rv = UI.vb(2)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_child(UI.caps("Running", 13, UI.MUTED))
	rv.add_child(UI.seg(["Safe", "Aggressive"], int(t.bat.running), func(i):
		t.bat.running = i
		refresh(), 15, 5))
	row.add_child(rv)
	var tv = UI.vb(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.caps("Go after", 13, UI.MUTED))
	tv.add_child(UI.seg(["Any", "Pace", "Spin"], ["", "pace", "spin"].find(t.bat.target), func(i):
		t.bat.target = ["", "pace", "spin"][i]
		refresh(), 15, 5))
	row.add_child(tv)
	r.add_child(row)
	var left_b = m.batters_left(k)
	if not left_b.is_empty():
		var nxt = int(t.get("next", -1))
		if not nxt in left_b:
			nxt = left_b[0]
		var nh2 = UI.hb(6)
		nh2.add_child(UI.caps("Next in", 13, UI.MUTED))
		var np = G.s.players[nxt]
		var nb = UI.chip("%s %s · %s ▾" % [np.fn[0], np.ln, W.bat_role(np)], Color(1, 1, 1, 0.06), UI.TEXT, 15)
		UI.tap(nb, func(): _next_sheet(left_b), true)
		nh2.add_child(nb)
		r.add_child(nh2)


func _matchup(p: Dictionary) -> String:
	if p.a.bs <= p.a.bp - 10:
		return "weaker v spin"
	if p.a.bp <= p.a.bs - 10:
		return "weaker v pace"
	return ""


func _next_sheet(left_b: Array):
	UI.sheet("Who bats next?", func(v):
		for pid in left_b:
			var p = G.s.players[pid]
			var id = pid
			v.add_child(CW.prow(p, func():
				_uteam()["next"] = id
				UI.close_sheet()
				refresh(), ["%s · bat %d" % [W.bat_role(p), W.bat_ovr(p)]])))


func _bowl_controls(r: VBoxContainer, inn: Dictionary, t: Dictionary):
	if inn.target != null:
		r.add_child(UI.wrap("Defending: they need %d from %d balls." % [inn.target - inn.runs, E.OVERS * 6 - inn.balls], 17, UI.TEXT))
	var chosen = int(t.bowl.get("bowler", -1))
	var sugg = m._auto_bowler(inn)
	if chosen < 0 or not m.can_bowl(inn, chosen):
		chosen = -1
	r.add_child(UI.caps("Bowler", 13, UI.MUTED))
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	var opts = t.xi.filter(func(pid): return G.s.players[pid].style != "" or inn.bowling.has(pid))
	opts.sort_custom(func(a, b): return m.bowl_skill(G.s.players[a], m.phase(m.over_no())) > m.bowl_skill(G.s.players[b], m.phase(m.over_no())))
	for pid in opts:
		var p = G.s.players[pid]
		var ok = m.can_bowl(inn, pid)
		var on = pid == chosen or (chosen == -1 and pid == sugg)
		var b = inn.bowling.get(pid, {"balls": 0, "r": 0, "w": 0, "maid": 0})
		var cell = UI.panel(Color(UI.accent, 0.2) if on else Color(1, 1, 1, 0.03 if ok else 0.0), 10, 8, 4, Color(UI.accent, 0.6) if on else UI.LINE)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv = UI.vb(-4)
		var top = UI.hb(4)
		top.add_child(UI.lbl_fill("%s %s" % [p.fn[0], p.ln], 16, UI.TEXT if ok else UI.DIM, "semi"))
		top.add_child(UI.lbl(p.style, 13, UI.MUTED, "cond"))
		cv.add_child(top)
		var fig = "%d-%d-%d" % [b.balls / 6, b.r, b.w] if b.balls > 0 else "yet to bowl"
		var why = ""
		if not ok:
			why = " · bowled last over" if pid == inn.last_bowler else " · overs done"
		elif pid == sugg and chosen == -1:
			why = " · suggested"
		cv.add_child(UI.lbl_fill(fig + why, 13, UI.MUTED if ok else UI.DIM))
		cell.add_child(cv)
		if ok:
			var id = pid
			UI.tap(cell, func():
				t.bowl.bowler = id
				refresh(), true)
		g.add_child(cell)
	r.add_child(g)
	r.add_child(UI.caps("Field", 13, UI.MUTED))
	r.add_child(UI.seg(["Auto"] + E.FIELDS, int(t.bowl.field) + 1, func(i):
		t.bowl.field = i - 1
		refresh(), 15, 5))
	r.add_child(UI.caps("Plan", 13, UI.MUTED))
	r.add_child(UI.seg(["Auto", "Stumps", "Yorkers", "Short", "Slower", "Wide"], E.PLANS.find(str(t.bowl.plan)), func(i):
		t.bowl.plan = E.PLANS[i]
		refresh(), 14, 5))


func _play_buttons(r: VBoxContainer, inn: Dictionary):
	var row = UI.hb(8)
	var b1 = UI.btn("Next over", func(): _go("over"), "primary", "play", 54)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b1)
	if not inn.get("so", false):
		var ov = m.over_no()
		var targets = []
		for x in [6, 10, 16, 20]:
			if x > ov + 1:
				targets.append(x)
		if not targets.is_empty():
			var tx = targets[0]
			var b2 = UI.btn("To over %d" % tx if tx < 20 else "Sim innings", func():
				if tx >= 20:
					_go("inns")
				else:
					to_over = tx
					_go("to"), "secondary", "fast-forward", 54)
			b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(b2)
	r.add_child(row)
	var row2 = UI.hb(8)
	row2.add_child(UI.caps("Speed", 13, UI.MUTED))
	row2.add_child(UI.seg(["Slow", "Normal", "Fast"], int(G.settings.get("mspeed", 1)), func(i):
		G.settings["mspeed"] = i
		G.save_settings()
		refresh(), 14, 4))
	var sp = Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(sp)
	var sm = UI.chip("SIM MATCH", Color(1, 1, 1, 0.06), UI.MUTED, 14)
	UI.tap(sm, func(): UI.confirm("Sim the rest of the match?", "The rest of the match is played straight away, with your side on automatic.", "Sim to the end", func(): _go("all")), true)
	row2.add_child(sm)
	r.add_child(row2)


func _break_panel(r: VBoxContainer):
	var first = m.inns[0]
	var bc = G.s.clubs[m.teams[first.bat].cid]
	r.add_child(UI.caps("Innings break", 17, UI.accent))
	r.add_child(UI.lbl("%s made %s" % [bc.short, m.score_text(0)], 28, UI.TEXT, "xbold"))
	r.add_child(UI.wrap("Target %d. %s" % [first.runs + 1, "Your bowlers have to defend it." if first.bat == k else "Your batters need %d an over." % [int(ceil((first.runs + 1) / 20.0))]], 18, UI.MUTED))
	# top scorers and bowlers of the innings
	var bats = first.order.duplicate()
	bats.sort_custom(func(a, b): return first.card[a].r > first.card[b].r)
	for pid in bats.slice(0, 3):
		var c = first.card[pid]
		r.add_child(UI.kv("%s %s" % [G.s.players[pid].fn[0], G.s.players[pid].ln], "%d (%d)" % [c.r, c.b], UI.TEXT, 17))
	var bws = first.bowl_order.duplicate()
	bws.sort_custom(func(a, b): return first.bowling[a].w * 100 - first.bowling[a].r > first.bowling[b].w * 100 - first.bowling[b].r)
	for pid in bws.slice(0, 2):
		var b = first.bowling[pid]
		r.add_child(UI.kv("%s %s" % [G.s.players[pid].fn[0], G.s.players[pid].ln], "%d/%d (%s)" % [b.w, b.r, m.overs_text(b.balls)], UI.MUTED, 17))
	var other = 1 - k
	if m.teams[other].has("subbed"):
		var sb = m.teams[other].subbed
		r.add_child(UI.wrap("%s used their Super Sub: %s in for %s." % [G.s.clubs[m.teams[other].cid].short, G.pname(G.s.players[sb[1]]), G.pname(G.s.players[sb[0]])], 16, UI.accent))
	if not m.sub_used[k] and not _uteam().subs.is_empty():
		r.add_child(UI.btn("Super Sub", _super_sub_sheet, "secondary", "", 48))
	r.add_child(UI.btn("Start the second innings", func():
		G.ui["break_seen"] = true
		refresh(), "primary", "play", 54))


func _super_sub_sheet():
	var t = _uteam()
	var inn = m.inns[m.cur]
	UI.sheet("Super Sub", func(v):
		v.add_child(UI.wrap("Swap one player in your XI for one of your subs, once a match. Players out in the middle cannot be swapped.", 17, UI.MUTED))
		v.add_child(UI.caps("Bring on", 14, UI.accent))
		var pick = {"in": -1}
		var holder = UI.vb(4)
		for pid in t.subs:
			var p = G.s.players[pid]
			var id = pid
			holder.add_child(CW.prow(p, func():
				pick["in"] = id
				UI.close_sheet()
				_sub_out_sheet(id)))
		v.add_child(holder))


func _sub_out_sheet(in_pid: int):
	var t = _uteam()
	var inn = m.inns[m.cur]
	UI.sheet("Who goes off?", func(v):
		for pid in t.xi:
			if pid == inn.striker or pid == inn.non or pid == inn.bowler:
				continue
			if inn.card.has(pid) and inn.card[pid].out == false and _batting():
				continue
			var p = G.s.players[pid]
			var id = pid
			var extra = []
			if inn.bowling.has(pid):
				extra.append("%d ov bowled" % (inn.bowling[pid].balls / 6))
			if inn.card.has(pid):
				extra.append("%d runs" % inn.card[pid].r)
			v.add_child(CW.prow(p, func():
				var err = m.swap_sub(k, id, in_pid)
				UI.close_sheet()
				if err != "":
					UI.toast(err, UI.RED)
				else:
					UI.toast("%s on for %s" % [G.pname(G.s.players[in_pid]), G.pname(p)], UI.GREEN)
				refresh(), extra)))


func _review_panel(r: VBoxContainer):
	var pd = m.pending
	var ev = pd.ev
	var ap = ev.appeal
	var inn = m.inns[ev.inn]
	var p = G.s.players[ev.bat]
	r.add_child(UI.caps("Review?", 17, UI.GOLD))
	if ap.given:
		r.add_child(UI.lbl("OUT, %s" % ap.kind, 30, UI.RED, "xbold"))
		r.add_child(UI.wrap("%s is given out. Send it upstairs?" % G.pname(p), 18, UI.MUTED))
	else:
		r.add_child(UI.lbl("NOT OUT", 30, UI.GREEN, "xbold"))
		r.add_child(UI.wrap("Big lbw shout against %s, turned down. Review it?" % G.pname(p), 18, UI.MUTED))
	r.add_child(UI.kv("Reviews left", str(inn.reviews[pd.side]), UI.TEXT, 18))
	var hint = "The bowler is sure." if ap.truth else "Looked like it might be missing."
	if ap.given:
		hint = "The batter shakes his head." if not ap.truth else "The batter isn't sure."
	r.add_child(UI.wrap(hint, 16, UI.DIM))
	var row = UI.hb(8)
	var y = UI.btn("Review", func(): _answer_review(true), "gold", "", 56)
	y.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var n = UI.btn("Don't review", func(): _answer_review(false), "secondary", "", 56)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(y)
	row.add_child(n)
	r.add_child(row)


func _answer_review(yes: bool):
	var ev = m.pending.ev
	m.resolve_review(yes)
	var ap = ev.appeal
	if yes:
		UI.toast("Overturned!" if ap.get("overturned", false) else "Decision stands. Review lost.", UI.GREEN if ap.get("overturned", false) else UI.RED)
	stop_note = ""
	if m.done:
		_finish()
		return
	refresh()


# ---------------------------------------------------------------- playing

func _go(md: String):
	mode = md
	stop_note = ""
	if md == "all":
		for t in m.teams:
			t.user = false
		while not m.done:
			if m.pending != null:
				m.resolve_review(m._ai_review(m.pending))
			else:
				m.step_ball()
		_finish()
		return
	running = true
	refresh()
	_run()


func _run():
	var start_cur = m.cur
	var played = 0
	var start_wk = m.inns[m.cur].wkts
	while running and is_inside_tree():
		if m.done:
			running = false
			_finish()
			return
		if m.pending != null:
			if m.pending.side == k:
				running = false
				UI.sfx("message", -8.0)
				refresh()
				return
			m.resolve_review(m._ai_review(m.pending))
			continue
		var inn = m.inns[m.cur]
		if m.cur != start_cur:
			running = false
			if m.cur == 1 and not m.super_over:
				G.ui["break_seen"] = false
			stop_note = "Super Over!" if m.super_over else ""
			refresh()
			return
		if inn.bowler == -1 and played > 0 and not inn.get("so", false):
			var ov = m.over_no()
			var stop = mode == "over" or (mode == "to" and ov >= to_over) or ov == 6 or ov == 16
			if mode == "inns" and not (ov == 6 or ov == 16):
				stop = false
			if mode == "inns":
				stop = false
			if stop:
				running = false
				if ov == 6 and mode != "over": stop_note = "End of the powerplay."
				elif ov == 16 and mode != "over": stop_note = "Into the death overs."
				refresh()
				return
		var ev = m.step_ball()
		played += 1
		if ev.is_empty():
			continue
		_update_live(ev)
		var fast = mode != "over"
		if ev.get("wkt") != null:
			UI.sfx("groan" if _batting() else "cheer", -12.0)
		elif ev.get("bat_runs", 0) >= 6:
			UI.sfx("cheer", -14.0)
		var wait = SPEEDS[int(G.settings.get("mspeed", 1))]
		if fast:
			wait = 0.04 if mode == "to" else 0.0
		if wait > 0.0:
			await get_tree().create_timer(wait * (2.2 if ev.get("wkt") != null and not fast else 1.0)).timeout
		else:
			await get_tree().process_frame
		if ev.get("wkt") != null and _batting() and mode != "inns" and not m.done and m.cur == start_cur and not m.innings_over():
			running = false
			stop_note = "Wicket: %s" % str(ev.text)
			refresh()
			return


# ---------------------------------------------------------------- the end

func _finish():
	running = false
	if not f.played:
		G.apply_match(f, m)
		G.live = null
		G.ui.erase("live_fx")
		G.ui.erase("break_seen")
		G.autosave()
		var won = f.res.win_cid == G.s.user.club
		UI.sfx("applause" if won else "groan", -8.0)
	args["view"] = true
	args["just"] = true
	refresh()


func _result_view():
	var s = G.s
	var res = f.res
	var home = s.clubs[f.h]
	var away = s.clubs[f.a]
	var right = null
	if args.get("just", false):
		right = UI.btn("Done", func(): UI.main.root("home"), "secondary", "check", 50)
	body.add_child(UI.topbar("%s v %s" % [home.short, away.short], true, right))
	var h = panes(12, 16)
	var lp = pane(400, 8)
	h.add_child(lp[0])
	var v = lp[1]
	var won_c = s.clubs[res.win_cid]
	v.add_child(UI.wrap(res.text, 22, UI.GOLD if res.win_cid == s.user.club else UI.TEXT, "xbold"))
	for i in res.card.size():
		var cd = res.card[i]
		var c = s.clubs[[f.h, f.a][cd.bat]]
		var row = UI.hb(8)
		row.add_child(UI.badge(c, 30))
		row.add_child(UI.lbl_fill(c.short, 20, UI.TEXT, "semi"))
		row.add_child(UI.lbl("%d/%d (%s)" % [cd.runs, cd.wkts, _ov(cd.balls)], 20, UI.TEXT, "cond"))
		v.add_child(row)
	if res.pom >= 0:
		var pp = s.players[res.pom]
		v.add_child(UI.caps("Player of the match", 14, UI.accent))
		v.add_child(CW.prow(pp, func(): CW.open_player(pp.id)))
	if f.has("crowd"):
		v.add_child(UI.lbl("Crowd %s at %s" % [G._thousands(f.crowd), home.ground], 15, UI.DIM))
	var wheel = GROUND.new()
	wheel.mode = "wheel"
	wheel.lights = false
	wheel.custom_minimum_size = Vector2(300, 220)
	if tab < res.card.size():
		wheel.shots = res.card[tab].shots
	v.add_child(wheel)
	v.add_child(UI.lbl("Wagon wheel: white 1-3, amber fours, red sixes", 13, UI.DIM))
	# scorecard
	var rp = pane(0, 3)
	h.add_child(rp[0])
	var r = rp[1]
	var tabs = []
	for i in res.card.size():
		tabs.append(s.clubs[[f.h, f.a][res.card[i].bat]].short)
	r.add_child(UI.seg(tabs, tab, func(i):
		tab = i
		refresh(), 16, 6))
	if tab >= res.card.size():
		return
	var cd2 = res.card[tab]
	var bw = [0, -50, -44, -34, -34, -64]
	r.add_child(UI.trow(["Batter", "R", "B", "4s", "6s", "SR"], bw, {"head": true}))
	for b in cd2.b:
		var p = s.players[b[0]]
		var nv = UI.vb(-5)
		nv.add_child(UI.lbl_fill("%s %s" % [p.fn[0], p.ln], 17, UI.TEXT, "semi"))
		nv.add_child(UI.lbl_fill(_how(b), 13, UI.MUTED))
		var sr = "%.1f" % (b[1] * 100.0 / b[2]) if b[2] > 0 else "-"
		r.add_child(UI.trow([nv, str(b[1]), str(b[2]), str(b[3]), str(b[4]), sr], bw, {"cols": {1: UI.GOLD if b[1] >= 50 else UI.TEXT}}))
	var ex = cd2.ext
	r.add_child(UI.kv("Extras", "%d (w %d, nb %d, lb %d)" % [ex.w + ex.nb + ex.lb + ex.get("b", 0), ex.w, ex.nb, ex.lb], UI.MUTED, 15))
	if not cd2.yet.is_empty():
		r.add_child(UI.wrap("Did not bat: " + ", ".join(cd2.yet.map(func(pid): return G.pname(s.players[pid]))), 14, UI.DIM))
	r.add_child(UI.sp(0, 4))
	var ww = [0, -44, -30, -40, -34, -58]
	r.add_child(UI.trow(["Bowler", "O", "M", "R", "W", "Econ"], ww, {"head": true}))
	for b in cd2.w:
		var p = s.players[b[0]]
		var ec = "%.2f" % (b[3] * 6.0 / b[1]) if b[1] > 0 else "-"
		r.add_child(UI.trow(["%s %s" % [p.fn[0], p.ln], _ov(b[1]), str(b[2]), str(b[3]), str(b[4]), ec], ww, {"cols": {4: UI.GOLD if b[4] >= 3 else UI.TEXT}}))


func _ov(balls: int) -> String:
	return "%d.%d" % [balls / 6, balls % 6] if balls % 6 != 0 else str(balls / 6)


func _how(b: Array) -> String:
	var how = str(b[5])
	var bwl = G.pname(G.s.players[b[6]]) if b[6] >= 0 and G.s.players.has(b[6]) else ""
	var fld = G.pname(G.s.players[b[7]]) if b[7] >= 0 and G.s.players.has(b[7]) else ""
	match how:
		"not out": return "not out"
		"bowled": return "b " + bwl
		"lbw": return "lbw b " + bwl
		"caught", "caught behind": return "c %s b %s" % [fld, bwl]
		"caught and bowled": return "c & b " + bwl
		"stumped": return "st %s b %s" % [fld, bwl]
		"run out": return "run out (%s)" % fld if fld != "" else "run out"
		"hit wicket": return "hit wicket b " + bwl
	return how
