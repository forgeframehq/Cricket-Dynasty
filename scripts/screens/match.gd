extends "res://scripts/screens/screen.gd"
const FLD = preload("res://scripts/field.gd")
const FE = preload("res://scripts/screens/field_edit.gd")
const DLS = preload("res://scripts/widgets/dls.gd")
const DRS = preload("res://scripts/widgets/drs.gd")
# A match: the toss, then over by over. At each over break the user sets the plan (bowler, field and plan when
# bowling; each batter's intent, running and the next batter when batting), then plays the next over ball by ball,
# or sims ahead. Play stops on its own for wickets (when batting), reviews, phase changes and the innings break.
# With args.view (or once the match is over) it shows the result and the scorecard.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const E = preload("res://scripts/engine.gd")
const GROUND = preload("res://scripts/widgets/ground.gd")
const MN = preload("res://scripts/mn.gd")

const SPEEDS = [0.9, 0.45, 0.12]
const PAR = {"flat": 192, "balanced": 174, "green": 162, "turning": 158, "slow": 152}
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
var hdr_box: HBoxContainer = null
var hdr_chips: Array = []
var l_bat: VBoxContainer
var l_over: HBoxContainer
var l_need: Label
var need_box: Control
var foot: VBoxContainer = null
var feed: VBoxContainer
var feed_big: PanelContainer = null   # the ball just bowled, big and centred while an over plays
var page := 0              # swipe pages beside the live view: 0 Live, 1 Scorecard, 2 Stats, 3 Game plan
var page_box: VBoxContainer = null
var page_bar: Control = null
var left_panel: Control = null
var right_panel: Control = null
var sc_inn := -1           # innings shown on the scorecard page (-1 = the current one)
var plan_pick := -1        # bowler picked on the game plan page, to put into overs
var bat_pick := -1         # batter picked on the game plan page, to swap in the order
var swipe_from = null
const SV = preload("res://scripts/stadium_view.gd")
const PAGES = ["Live", "Scorecard", "Stats", "Game plan"]



func _init():
	# the live match is the densest screen: its text grows up to Large, not Extra large
	text_cap = 1.12

func build():
	f = args.get("fx", {})
	if f.is_empty():
		body.add_child(UI.topbar("Match"))
		return
	k = 0 if f.h == G.s.user.club else 1
	venue_backdrop(G.stadium_art(G.s.clubs[f.h]), 0.88)   # the venue, faint behind every match page
	if f.played or args.get("view", false):
		_result_view()
		return
	if G.live != null and G.ui.get("live_fx", -1) == f.id:
		m = G.live
	if m == null and args.get("instant", false):
		_instant()
		return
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
		top.add_child(UI.badge(c, 48))
		top.add_child(UI.lbl_fill(c.nick.to_upper(), 30, UI.TEXT, "xbold"))
		v.add_child(top)
		var sel = {"xi": c.xi, "wk": c.wk} if cid == s.user.club else G.pick_xi(c)
		if cid == s.user.club:
			G.fix_selection(c)
			sel = {"xi": c.xi, "wk": c.wk}
		for i in sel.xi.size():
			var p = s.players[sel.xi[i]]
			var r = UI.hb(8)
			var nl = UI.lbl("%d" % (i + 1), 17, UI.DIM, "xbold")
			nl.custom_minimum_size = Vector2(22, 0)
			r.add_child(nl)
			r.add_child(UI.flag(p.nat, 24))
			r.add_child(UI.lbl_fill("%s %s%s" % [p.fn[0], p.ln, " (wk)" if p.id == sel.wk else ""], 19, UI.TEXT, "semi"))
			r.add_child(UI.lbl(W.role_label(p), 15, MN.role_col(p), "xbold"))
			r.add_child(UI.lbl(str(W.ovr(p)) if CW.known(p) else "", 17, UI.TEXT, "xbold"))
			v.add_child(r)
	var cv = pane(0, 10)
	h.add_child(cv[0])
	var v2 = cv[1]
	var venue = s.clubs[f.h]
	v2.add_child(MN.tag((f.stage if f.stage != "" else "League game %d" % f.round) + "  ·  pitch report", UI.GOLD, 18))
	var vart = G.stadium_art(venue)
	if vart != null:
		var sv = SV.new()
		sv.tex = vart
		sv.title = venue.ground
		sv.sub = venue.city
		sv.custom_minimum_size = Vector2(0, 200)
		v2.add_child(sv)
	else:
		v2.add_child(MN.big(venue.ground.to_upper(), 34))
	var cond = G.conditions(f)
	var chips = UI.hb(6)
	chips.add_child(MN.cond_chip("Night" if cond.night else "Afternoon"))
	chips.add_child(MN.cond_chip(W.PITCH_NAMES[cond.pitch], Color("86efac")))
	if cond.night:
		chips.add_child(MN.cond_chip("Dew later" if cond.dew else "No dew", Color("7dd3fc") if cond.dew else UI.MUTED))
	var rn = cond.get("rain", {})
	if rn.get("kind", "") == "pre":
		chips.add_child(MN.cond_chip("Rain: %d overs a side" % rn.overs, Color("8ec5ff")))
	elif rn.get("kind", "") == "chase":
		chips.add_child(MN.cond_chip("Showers about", Color("8ec5ff")))
	v2.add_child(chips)
	v2.add_child(UI.wrap(W.PITCH_NOTES[cond.pitch], 17, UI.MUTED))
	v2.add_child(MN.fact("Par score", str(PAR.get(cond.pitch, 170)), UI.GOLD, 40))
	v2.add_child(UI.wrap(_toss_advice(cond), 17, UI.TEXT))
	var probs = G.check_selection(s.clubs[s.user.club])
	for p in probs:
		v2.add_child(UI.wrap(p, 16, UI.AMBER, "semi"))
	v2.add_child(UI.btn("Toss", _do_toss, "gold", "play", 72))
	var br = UI.hb(8)
	var e1 = UI.btn("Edit the XI", func(): UI.main.open("squad", {"tab": 1}), "secondary", "", 54)
	e1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.add_child(e1)
	var e2 = UI.btn("Instant result", _instant, "ghost", "", 54)
	e2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.add_child(e2)
	v2.add_child(br)


func _toss_advice(cond: Dictionary) -> String:
	if cond.dew:
		return "With dew coming, the ball will be wet and hard to grip in the second innings: chasing looks the better option."
	match cond.pitch:
		"turning", "slow":
			return "The pitch will get slower and turn more as the match goes on: batting first and setting a total can pay."
		"green":
			return "The new ball should do a bit early on: bowling first makes sense."
		"flat":
			return "A flat pitch without much dew: most captains would still chase, knowing the target."
	return "No strong reason either way. Most captains chase."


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
	var venue = G.s.clubs[f.h]
	var vart = G.stadium_art(venue)
	if vart != null:
		var sv = SV.new()
		sv.tex = vart
		sv.title = venue.ground
		sv.sub = venue.city
		sv.custom_minimum_size = Vector2(0, 220)
		sv.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(sv)
	v.add_child(MN.big("YOU WON THE TOSS", 48, UI.GOLD))
	v.add_child(UI.wrap(_toss_advice(G.conditions(f)), 19, UI.MUTED))
	var row = UI.hb(12)
	var b1 = UI.btn("Bat first", func():
		m.choose_toss(m.toss.winner == k)
		refresh(), "gold", "", 80)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b2 = UI.btn("Bowl first", func():
		m.choose_toss(m.toss.winner != k)
		refresh(), "secondary", "", 80)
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
	var lp = UI.panel(Color(0, 0, 0, 0.3), 18, 14, 10)
	lp.custom_minimum_size = Vector2(430, 0)
	var lv = UI.vb(6)
	gr = GROUND.new()
	gr.custom_minimum_size = Vector2(400, 300)
	gr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bowl_c = G.s.clubs[m.teams[inn.bowl].cid]
	gr.c1 = UI.team_col(bowl_c)
	gr.c2 = Color(bowl_c.c2).darkened(0.6)
	gr.art = load("res://assets/ground_night.jpg" if G.conditions(f).night else "res://assets/ground_day.jpg")
	gr.c_bat = UI.team_col(G.s.clubs[m.teams[inn.bat].cid])
	gr.shots = inn.shots
	gr.cur_over = inn.overs.size()
	lv.add_child(gr)
	l_bat = UI.vb(2)
	lv.add_child(l_bat)
	lp.add_child(lv)
	h.add_child(lp)
	left_panel = lp
	# right: swipeable pages. Live = controls at a break, commentary while playing; then Scorecard, Stats, Game plan.
	# One page at a time, each made to fit; the play buttons stay pinned at the bottom of every page
	var rpp = UI.panel(Color(1, 1, 1, 0.045), 18, 22, 14)
	rpp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rpp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel = rpp
	var rov = UI.vb(8)
	page_bar = UI.hb(6)
	rov.add_child(page_bar)
	page_box = UI.vb(8)
	page_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rov.add_child(page_box)
	foot = UI.vb(6)
	rov.add_child(foot)
	rpp.add_child(rov)
	h.add_child(rpp)
	_fill_page()
	_update_live(null)


func _input(e):
	# a sideways swipe on the right-hand panel turns the page (taps cancel themselves once the finger moves)
	if right_panel == null or not is_instance_valid(right_panel) or not right_panel.is_visible_in_tree():
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			swipe_from = e.position if right_panel.get_global_rect().has_point(e.position) or (left_panel != null and is_instance_valid(left_panel) and left_panel.get_global_rect().has_point(e.position)) else null
		elif swipe_from != null:
			var d = e.position - swipe_from
			swipe_from = null
			if absf(d.x) > 110 and absf(d.x) > absf(d.y) * 1.6:
				_set_page(clampi(page + (1 if d.x < 0 else -1), 0, PAGES.size() - 1))


func _set_page(n: int):
	if n == page:
		return
	page = n
	UI.sfx("click", -16.0)
	_fill_page()


func _state() -> String:
	var inn = m.inns[m.cur]
	if running:
		return "running"
	if m.pending != null:
		return "review"
	if m.cur == 1 and inn.balls == 0 and inn.bowler == -1 and not m.super_over and not G.ui.get("break_seen", false):
		return "break"
	return "controls"


func _fill_page():
	if page_box == null or not is_instance_valid(page_box):
		return
	for c in page_box.get_children():
		c.queue_free()
	for c in foot.get_children():
		c.queue_free()
	feed = null
	feed_big = null
	# the page strip: names with the open one underlined, and dots
	for c in page_bar.get_children():
		c.queue_free()
	for i in PAGES.size():
		var on = i == page
		var t = UI.panel(Color(UI.accent, 0.16) if on else Color(0, 0, 0, 0), 8, 14, 4)
		t.add_child(UI.lbl(PAGES[i].to_upper(), 16, UI.accent if on else UI.MUTED, "xbold"))
		var idx = i
		UI.tap(t, func(): _set_page(idx), true)
		page_bar.add_child(t)
	var gap = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_bar.add_child(gap)
	var dots = UI.hb(6)
	dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in PAGES.size():
		var d = ColorRect.new()
		d.custom_minimum_size = Vector2(18 if i == page else 8, 8)
		d.color = UI.accent if i == page else Color(UI.MUTED, 0.45)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dots.add_child(d)
	page_bar.add_child(dots)
	var sw = UI.lbl("swipe", 13, UI.DIM, "semi")
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	page_bar.add_child(sw)
	if left_panel != null and is_instance_valid(left_panel):
		left_panel.visible = page == 0
	var st = _state()
	if page == 0:
		var r = UI.vb(8)
		var sc = UI.scroll(r)
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page_box.add_child(sc)
		match st:
			"running": _feed_panel(r)
			"review":
				# the answer buttons stay pinned under the scroll so they are never off the bottom
				page_box.add_child(_review_panel(r))
			"break": _break_panel(r)
			_: _controls(r)
		return
	var v = UI.vb(8)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sc2 = UI.scroll(v)        # a page never pushes the buttons below it off the screen
	sc2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_box.add_child(sc2)
	match page:
		1: _scorecard_page(v)
		2: _stats_page(v)
		3: _plan_page(v)
	if st == "controls":
		_play_buttons(foot, m.inns[m.cur])
	elif st == "running":
		var row = UI.hb(8)
		row.add_child(UI.lbl("Playing...", 16, UI.MUTED, "semi"))
		var g2 = Control.new()
		g2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(g2)
		var pz = UI.chip("PAUSE", UI.accent, UI.on_color(UI.accent), 16)
		UI.tap(pz, func():
			running = false
			stop_note = "Paused"
			refresh(), true)
		row.add_child(pz)
		foot.add_child(row)


func _ln(pid: int) -> String:
	return str(G.s.players[pid].ln) if pid >= 0 else ""


func _nm(pid: int) -> String:
	var p = G.s.players[pid]
	return "%s %s" % [p.fn[0], p.ln]


func _cells(g: GridContainer, vals: Array, widths: Array, cols := {}, size := 16, font := "semi"):
	# one row of a compact grid: first cell stretches, the rest are fixed and right-aligned
	for i in vals.size():
		var x = vals[i]
		var c: Control
		if x is Control:
			c = x
		else:
			var l = UI.lbl(str(x), size, cols.get(i, UI.TEXT if i == 0 else UI.MUTED), font)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			if i == 0:
				UI.fit(l, 0.75)
			c = l
		if i == 0:
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			c.custom_minimum_size = Vector2(widths[i], 0)
		g.add_child(c)


func _scorecard_page(v: VBoxContainer):
	var ii = m.cur if sc_inn < 0 or sc_inn >= m.inns.size() else sc_inn
	var inn = m.inns[ii]
	var top = UI.hb(10)
	if m.inns.size() > 1:
		var tabs = []
		for i in m.inns.size():
			tabs.append(G.s.clubs[m.teams[m.inns[i].bat].cid].short + ("  (SO)" if m.inns[i].get("so", false) else ""))
		top.add_child(UI.seg(tabs, ii, func(i):
			sc_inn = i
			_fill_page(), 15, 4))
	var bc = G.s.clubs[m.teams[inn.bat].cid]
	var tl = UI.lbl("%s  %d-%d  (%s ov)" % [bc.name.to_upper(), inn.runs, inn.wkts, m.overs_text(inn.balls)], 18, UI.TEXT, "xbold")
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(tl, 0.7)
	top.add_child(tl)
	v.add_child(top)
	var h = UI.hb(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	# batting card
	var bg = GridContainer.new()
	bg.columns = 7
	bg.add_theme_constant_override("h_separation", 10)
	bg.add_theme_constant_override("v_separation", 2)
	bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bg.size_flags_stretch_ratio = 1.5
	var bw = [0, 150, 40, 40, 34, 34, 56]
	_cells(bg, ["Batter", "", "R", "B", "4s", "6s", "SR"], bw, {0: UI.accent}, 14, "xbold")
	for pid in inn.order:
		var cd = inn.card[pid]
		var how = "not out"
		var how_s = ""
		if cd.out:
			var hb = [pid, cd.r, cd.b, cd["4"], cd["6"], cd.how, int(cd.get("bowler", -1)), int(cd.get("fielder", -1))]
			how = _how(hb)
			how_s = _how(hb, true)
		var live_b = pid == inn.striker or pid == inn.non
		# long dismissals use surnames only and may take two lines rather than be cut
		var hl = UI.lbl(how_s if how_s != "" and how.length() > 18 else how, 14, UI.GOLD if live_b and not cd.out else UI.DIM)
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var sr = "%.1f" % (cd.r * 100.0 / cd.b) if cd.b > 0 else "-"
		_cells(bg, [_nm(pid) + (" *" if live_b and not cd.out else ""), hl, cd.r, cd.b, cd["4"], cd["6"], sr], bw, {0: UI.TEXT, 2: UI.GOLD if cd.r >= 50 else UI.TEXT}, 16)
	var yet = []
	for pid in m.teams[inn.bat].xi:
		if not inn.card.has(pid):
			yet.append(_nm(pid))
	var lc = UI.vb(4)
	lc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lc.size_flags_stretch_ratio = 1.5
	lc.add_child(bg)
	if not yet.is_empty():
		lc.add_child(UI.wrap("Yet to bat: " + ", ".join(yet), 14, UI.MUTED))
	h.add_child(lc)
	# bowling, extras, fall of wickets
	var rc = UI.vb(4)
	rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wg = GridContainer.new()
	wg.columns = 6
	wg.add_theme_constant_override("h_separation", 10)
	wg.add_theme_constant_override("v_separation", 2)
	var ww = [0, 40, 30, 36, 30, 56]
	_cells(wg, ["Bowler", "O", "M", "R", "W", "Econ"], ww, {0: UI.accent}, 14, "xbold")
	for pid in inn.bowl_order:
		var b = inn.bowling[pid]
		var ec = "%.2f" % (b.r * 6.0 / b.balls) if b.balls > 0 else "-"
		_cells(wg, [_nm(pid) + (" *" if pid == inn.bowler else ""), m.overs_text(b.balls), b.maid, b.r, b.w, ec], ww, {0: UI.TEXT, 4: UI.GOLD if b.w >= 3 else UI.TEXT}, 16)
	rc.add_child(wg)
	var ex = inn.ext
	rc.add_child(UI.kv("Extras", "%d  (w %d, nb %d, lb %d, b %d)" % [ex.w + ex.nb + ex.lb + ex.get("b", 0), ex.w, ex.nb, ex.lb, ex.get("b", 0)], UI.TEXT, 15))
	if not inn.fow.is_empty():
		var parts = []
		for fw in inn.fow:
			parts.append("%d-%d (%s, %s)" % [fw[0], fw[1], _nm(fw[2]), m.overs_text(fw[3])])
		rc.add_child(MN.tag("Fall of wickets", UI.GOLD, 14))
		rc.add_child(UI.wrap(",  ".join(parts), 14, UI.MUTED))
	h.add_child(rc)


class Chart extends Control:
	# runs per over as bars (the Manhattan) with wickets as dots, and each innings' running total as a line (the worm)
	var inns: Array = []
	var cols: Array = []
	var mode := "manhattan"

	func _draw():
		var w = size.x
		var hh = size.y
		var line = Color(0.5, 0.5, 0.5, 0.25)
		draw_line(Vector2(0, hh - 1), Vector2(w, hh - 1), line, 1.0)
		if mode == "manhattan":
			var top = 12.0
			for inn in inns:
				for o in inn.overs:
					top = max(top, float(o.runs))
			var n = inns.size()
			var slot = w / 20.0
			for ii in n:
				var inn = inns[ii]
				var prev_w = 0
				for oi in inn.overs.size():
					var o = inn.overs[oi]
					var bh = (hh - 14) * float(o.runs) / top
					var bwid = slot * 0.8 / n
					var x = oi * slot + slot * 0.1 + ii * bwid
					draw_rect(Rect2(x, hh - bh, bwid - 1, bh), cols[ii])
					var wk = int(o.wkts) - prev_w
					prev_w = int(o.wkts)
					for j in wk:
						draw_circle(Vector2(x + bwid * 0.5, hh - bh - 6 - j * 9), 3.5, Color("dc2626"))
			for i in [6, 16]:
				draw_line(Vector2(i * slot, 0), Vector2(i * slot, hh), line, 1.0)
		else:
			var top = 120.0
			for inn in inns:
				top = max(top, float(inn.runs) + 10)
			for ii in inns.size():
				var inn = inns[ii]
				var pts = PackedVector2Array([Vector2(0, hh)])
				for oi in inn.overs.size():
					pts.append(Vector2((oi + 1) * w / 20.0, hh - (hh - 6) * float(inn.overs[oi].score) / top))
				if pts.size() > 1:
					draw_polyline(pts, cols[ii], 3.0, true)


func _ground_names(inn: Dictionary, bid: int) -> Dictionary:
	# who stands where, for tap-a-token names on the ground
	var t = m.teams[inn.bowl]
	var nm = func(pid): return ("%s %s" % [G.s.players[pid].fn.left(1), G.s.players[pid].ln]).strip_edges() if G.s.players.has(pid) else ""
	var keep = t.get("wk", -1)
	var f = []
	for pid in t.xi:
		if pid != bid and pid != keep:
			f.append(nm.call(pid))
	return {"f": f, "bowl": nm.call(bid) if bid != -1 else "", "keep": nm.call(keep) if keep != -1 else "",
		"str": nm.call(inn.striker) if inn.striker != -1 else "", "non": nm.call(inn.get("non", -1)) if inn.get("non", -1) != -1 else ""}


func _stats_page(v: VBoxContainer):
	var inn = m.inns[m.cur]
	var h = UI.hb(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	# left: the charts
	var lc = UI.vb(4)
	lc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lc.size_flags_stretch_ratio = 1.3
	var real = m.inns.filter(func(x): return not x.get("so", false))
	var cols = []
	for x in real:
		cols.append(UI.team_col(G.s.clubs[m.teams[x.bat].cid]))
	for md in ["manhattan", "worm"]:
		var hh = UI.hb(8)
		hh.add_child(MN.tag("Runs per over" if md == "manhattan" else "The worm (running total)", UI.GOLD, 14))
		var g = Control.new()
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hh.add_child(g)
		for i in real.size():
			var key = UI.hb(4)
			var sw = ColorRect.new()
			sw.color = cols[i]
			sw.custom_minimum_size = Vector2(12, 12)
			sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			key.add_child(sw)
			key.add_child(UI.lbl(G.s.clubs[m.teams[real[i].bat].cid].short, 13, UI.MUTED, "xbold"))
			hh.add_child(key)
		lc.add_child(hh)
		var ch = Chart.new()
		ch.inns = real
		ch.cols = cols
		ch.mode = md
		ch.size_flags_vertical = Control.SIZE_EXPAND_FILL
		ch.custom_minimum_size = Vector2(200, 60)
		lc.add_child(ch)
	h.add_child(lc)
	# middle: this innings' wagon wheel
	var wc = UI.vb(4)
	wc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wc.size_flags_stretch_ratio = 0.8
	wc.add_child(MN.tag("Wagon wheel", UI.GOLD, 14))
	var wh = GROUND.new()
	wh.mode = "wheel"
	wh.lights = false
	wh.shots = inn.shots
	wh.custom_minimum_size = Vector2(170, 140)
	wh.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wc.add_child(wh)
	var lg = UI.lbl("White 1-3 · blue 4 · gold 6", 13, UI.DIM)
	UI.fit(lg, 0.6)
	wc.add_child(lg)
	h.add_child(wc)
	# right: partnerships, match-up, rates
	var rc = UI.vb(4)
	rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rc.add_child(MN.tag("Partnerships", UI.GOLD, 14))
	var prev = 0
	var prev_b = 0
	var parts = []
	for fw in inn.fow:
		parts.append(["%d%s wicket" % [fw[0], ["st", "nd", "rd"][fw[0] - 1] if fw[0] <= 3 else "th"], fw[1] - prev, fw[3] - prev_b])
		prev = fw[1]
		prev_b = fw[3]
	if inn.striker >= 0 and inn.non >= 0 and not m.innings_over():
		parts.append(["Now: %s & %s" % [_nm(inn.striker), _nm(inn.non)], inn.runs - prev, inn.balls - prev_b, "%s & %s" % [_ln(inn.striker), _ln(inn.non)]])
	var top = 1
	for x in parts:
		top = max(top, x[1])
	for x in parts.slice(max(0, parts.size() - 5)):
		var row = UI.hb(8)
		var nl = UI.lbl(x[0], 15, UI.TEXT if x[0].begins_with("Now") else UI.MUTED, "semi")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nl.size_flags_stretch_ratio = 2.2
		UI.fit(nl, 0.6, x[3] if x.size() > 3 else "")
		row.add_child(nl)
		var bar = UI.bar(float(x[1]) / top, UI.GOLD if x[0].begins_with("Now") else UI.accent, 10)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar)
		row.add_child(UI.lbl("%d (%d)" % [x[1], x[2]], 15, UI.TEXT, "xbold"))
		rc.add_child(row)
	if parts.is_empty():
		rc.add_child(UI.lbl("No partnership yet", 15, UI.DIM))
	# the match-up at the crease
	if inn.striker >= 0:
		var sp = G.s.players[inn.striker]
		var bid = inn.bowler if inn.bowler != -1 else inn.last_bowler
		rc.add_child(UI.sp(0, 4))
		rc.add_child(MN.tag("Match-up", UI.GOLD, 14))
		var line = "%s  ·  against pace %d, against spin %d" % [_nm(inn.striker), int(sp.r.get("vpa", 10)), int(sp.r.get("vsp", 10))]
		rc.add_child(UI.lbl_fill(line, 15, UI.TEXT, "semi"))
		if bid != -1:
			var bp = G.s.players[bid]
			var b = inn.bowling.get(bid, {"balls": 0, "r": 0, "w": 0})
			rc.add_child(UI.lbl_fill("%s  ·  %s  ·  %d-%d off %s" % [_nm(bid), str(bp.style) if bp.style != "" else "part-time", b.r, b.w, m.overs_text(b.balls)], 15, UI.MUTED))
		var w = _matchup(sp)
		if w != "":
			rc.add_child(UI.lbl_fill(w, 14, UI.AMBER, "semi"))
	# rates
	rc.add_child(UI.sp(0, 4))
	rc.add_child(MN.tag("Run rate", UI.GOLD, 14))
	var left = m.overs * 6 - inn.balls
	rc.add_child(UI.kv("Current run rate", "%.2f" % m.crr(), UI.TEXT, 16))
	if inn.target != null:
		rc.add_child(UI.kv("Required run rate", "%.2f" % m.rrr(), UI.GOLD, 16))
		rc.add_child(UI.kv("Need", "%d off %d balls" % [max(0, inn.target - inn.runs), left], UI.TEXT, 16))
	else:
		for add in [0.0, 2.0]:
			var rr = m.crr() + add
			rc.add_child(UI.kv("Projected at %.1f an over" % rr, str(inn.runs + int(rr * left / 6.0)), UI.TEXT, 16))
	h.add_child(rc)


func _field_chip(tac: Dictionary, pp: bool, cur, cb: Callable, h := 40) -> Control:
	# the field in use; tap for the ready-made fields, your own, or a new one (the editor)
	var p = UI.panel(Color(1, 1, 1, 0.07), 10, 12, 4, UI.LINE)
	p.custom_minimum_size = Vector2(0, h)
	var row = UI.hb(8)
	row.add_child(UI.icon("move", 18, UI.accent))
	var l = UI.lbl_fill(FLD.name_of(cur, tac), 17 if h < 50 else 19, UI.TEXT, "semi")
	row.add_child(l)
	row.add_child(UI.icon("chevron-down", 18, UI.MUTED))
	p.add_child(row)
	UI.tap(p, func(): FE.pick(tac, pp, cur, cb, tac), true)
	return p


func _plan_page(v: VBoxContainer):
	var t = _uteam()
	if not t.has("tac"):
		t["tac"] = {}
	var tac = t.tac
	for key in ["bat", "overs", "per"]:
		if not tac.has(key):
			tac[key] = {}
	var inn = m.inns[m.cur]
	if _batting():
		_plan_batting(v, t, tac, inn)
	else:
		_plan_bowling(v, t, tac, inn)


func _plan_batting(v: VBoxContainer, t: Dictionary, tac: Dictionary, inn: Dictionary):
	var h = UI.hb(20)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(h)
	var lc = UI.vb(3)
	lc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lc.add_child(MN.tag("Batting order still to come", UI.GOLD, 14))
	lc.add_child(UI.lbl("Tap one batter, then another, to swap them.", 14, UI.DIM))
	lc.size_flags_stretch_ratio = 0.9
	var left_b = m.batters_left(k)
	for i in left_b.size():
		var pid = left_b[i]
		var p = G.s.players[pid]
		var on = pid == bat_pick
		var r = UI.panel(Color(UI.accent, 0.18) if on else Color(0, 0, 0, 0.03), 6, 10, 2, UI.accent if on else UI.LINE)
		var rh = UI.hb(8)
		var nl = UI.lbl(str(inn.order.size() + i + 1), 15, UI.DIM, "xbold")
		nl.custom_minimum_size = Vector2(22, 0)
		rh.add_child(nl)
		rh.add_child(UI.flag(p.nat, 20))
		var nm = UI.lbl("%s %s" % [p.fn, p.ln], 16, UI.TEXT, "semi")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(nm, 0.7)
		rh.add_child(nm)
		rh.add_child(UI.lbl(W.bat_role(p), 13, UI.MUTED, "semi"))
		rh.add_child(UI.lbl("bat %d" % W.bat_ovr(p), 14, UI.TEXT, "xbold"))
		r.add_child(rh)
		var id = pid
		UI.tap(r, func():
			if bat_pick < 0:
				bat_pick = id
			elif bat_pick == id:
				bat_pick = -1
			else:
				var a = t.xi.find(bat_pick)
				var b = t.xi.find(id)
				if a >= 0 and b >= 0:
					t.xi[a] = id
					t.xi[b] = bat_pick
				if int(t.get("next", -1)) in [id, bat_pick]:
					t["next"] = -1
				bat_pick = -1
			_fill_page())
		lc.add_child(r)
	if left_b.is_empty():
		lc.add_child(UI.lbl("Everyone has batted.", 15, UI.DIM))
	h.add_child(lc)
	var rc = UI.vb(6)
	rc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rc.add_child(MN.tag("Approach by phase (your over-break calls come first)", UI.GOLD, 14))
	for ph in [["pp", "Overs 1-6"], ["mid", "Overs 7-15"], ["death", "Overs 16-20"]]:
		var prow = UI.hb(8)
		var pl = UI.lbl(ph[1], 15, UI.TEXT, "semi")
		pl.custom_minimum_size = Vector2(96, 0)
		prow.add_child(pl)
		var key = ph[0]
		var sg = UI.seg(["Auto"] + E.INTENTS, int(tac.bat.get(key, -1)) + 1, func(i):
			tac.bat[key] = i - 1
			_fill_page(), 14, 3)
		sg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		prow.add_child(sg)
		rc.add_child(prow)
	var tg = UI.hb(8)
	var tgl = UI.lbl("Target bowlers", 15, UI.TEXT, "semi")
	tgl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tg.add_child(tgl)
	tg.add_child(UI.seg(["Any", "Pace", "Spin"], max(0, ["", "pace", "spin"].find(str(t.bat.get("target", "")))), func(i):
		t.bat.target = ["", "pace", "spin"][i]
		_fill_page(), 14, 3))
	rc.add_child(tg)
	for rule in [["rebuild", "3 down in the powerplay: rebuild"], ["launch", "6+ wickets in hand at over 15: all-out"]]:
		var rh = UI.hb(8)
		var rl = UI.lbl(rule[1], 15, UI.TEXT, "semi")
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(rl, 0.7)
		rh.add_child(rl)
		var rk = rule[0]
		rh.add_child(UI.seg(["Off", "On"], 1 if tac.bat.get(rk, false) else 0, func(i):
			tac.bat[rk] = i == 1
			_fill_page(), 14, 3))
		rc.add_child(rh)
	var ph_h = UI.hb(8)
	var phl = UI.lbl("Pinch hitter (goes in at the first wicket in the powerplay)", 15, UI.TEXT, "semi")
	phl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(phl, 0.6)
	ph_h.add_child(phl)
	var pin = int(tac.bat.get("pinch", -1))
	var pin_txt = "None" if pin < 0 or not G.s.players.has(pin) else _nm(pin)
	var pc = UI.chip(pin_txt + "  ▾", Color(1, 1, 1, 0.08), UI.TEXT, 15)
	UI.tap(pc, func():
		UI.sheet("Pinch hitter", func(sv):
			sv.add_child(UI.btn("None", func():
				tac.bat["pinch"] = -1
				UI.close_sheet()
				_fill_page(), "secondary", "", 50))
			for pid in m.batters_left(k):
				var pp = G.s.players[pid]
				var id = pid
				sv.add_child(CW.prow(pp, func():
					tac.bat["pinch"] = id
					UI.close_sheet()
					_fill_page(), ["power %d" % int(pp.r.get("pow", 10))]))), true)
	ph_h.add_child(pc)
	rc.add_child(ph_h)
	var bh = UI.hb(8)
	var bl = UI.lbl("Behind the rate, send in the big hitter", 15, UI.TEXT, "semi")
	bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(bl, 0.7)
	bh.add_child(bl)
	bh.add_child(UI.seg(["Off", "On"], 1 if tac.bat.get("behind", false) else 0, func(i):
		tac.bat["behind"] = i == 1
		_fill_page(), 14, 3))
	rc.add_child(bh)
	h.add_child(rc)


func _plan_bowling(v: VBoxContainer, t: Dictionary, tac: Dictionary, inn: Dictionary):
	var ov_now = m.over_no()
	var opts = t.xi.filter(func(pid): return G.s.players[pid].style != "" or inn.bowling.has(pid))
	opts.sort_custom(func(a, b): return W.bowl_ovr(G.s.players[a]) > W.bowl_ovr(G.s.players[b]))
	# the eight likeliest bowlers (anyone who has bowled stays on)
	var keep8 = opts.slice(0, 8)
	for pid in opts:
		if inn.bowling.has(pid) and not pid in keep8:
			keep8.append(pid)
	opts = keep8
	# overs planned for each bowler (from now on)
	var planned = {}
	for ok in tac.overs.keys():
		if int(ok) >= ov_now + (1 if inn.bowler != -1 else 0):
			var pid = int(tac.overs[ok])
			planned[pid] = planned.get(pid, 0) + 1
	var top = UI.hb(8)
	var tl = UI.lbl("Tap a bowler, then the overs you want him to bowl. Tap an over with nobody picked to clear it.", 14, UI.DIM)
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(tl, 0.7)
	top.add_child(tl)
	var clr = UI.chip("CLEAR PLAN", Color(1, 1, 1, 0.06), UI.TEXT, 13)
	UI.tap(clr, func():
		tac.overs = {}
		_fill_page(), true)
	top.add_child(clr)
	v.add_child(top)
	# bowlers: overs used and planned, field and plan for each
	var g = GridContainer.new()
	# two bowlers to a row: name, overs bowled, his plan (a drop-down)
	g.columns = 6
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 3)
	for hd in ["Bowler", "Overs", "Plan", "Bowler", "Overs", "Plan"]:
		g.add_child(MN.tag(hd, UI.GOLD, 13))
	for pid in opts:
		var p = G.s.players[pid]
		var on = pid == plan_pick
		var used = m.bowled_overs(inn, pid)
		var pl = planned.get(pid, 0)
		var nb = UI.panel(Color(UI.accent, 0.2) if on else Color(0, 0, 0, 0.03), 6, 10, 2, UI.accent if on else UI.LINE)
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nh = UI.hb(6)
		var nm = UI.lbl("%s %s" % [p.fn, p.ln], 16, UI.TEXT, "semi")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(nm, 0.7)
		nh.add_child(nm)
		nh.add_child(UI.lbl(str(p.style), 13, UI.MUTED, "xbold"))
		nb.add_child(nh)
		var id = pid
		UI.tap(nb, func():
			plan_pick = -1 if plan_pick == id else id
			_fill_page(), true)
		g.add_child(nb)
		var over_txt = "%d/%d" % [used, E.MAX_OVERS] + (("+%d" % pl) if pl > 0 else "")
		g.add_child(UI.lbl(over_txt, 16, UI.RED if used + pl > E.MAX_OVERS else UI.TEXT, "xbold"))
		var per = tac.per.get(str(pid), {})
		var plans = ["auto", "stumps", "yorkers", "short", "slower", "wide"]
		var ob = UI.dropdown(["Bowler's choice", "Attack the stumps", "Yorkers", "Short ball", "Slower balls", "Wide line"],
				max(0, plans.find(str(per.get("plan", "auto")))), func(i):
			var pp = tac.per.get(str(id), {})
			pp["plan"] = plans[i]
			tac.per[str(id)] = pp, 15, "%s %s: plan" % [p.fn, p.ln], 36)
		ob.custom_minimum_size.x = 170
		g.add_child(ob)
	v.add_child(g)
	# the field for each phase (used when the over-break field is left on Auto)
	if not tac.has("field"):
		tac["field"] = {}
	var fr = UI.hb(10)
	for ph in [["pp", "Field: powerplay"], ["mid", "Middle overs"], ["death", "Death overs"]]:
		var fv = UI.vb(2)
		fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fv.add_child(MN.tag(ph[1], UI.GOLD, 13))
		var key = ph[0]
		fv.add_child(_field_chip(tac, key == "pp", tac.field.get(key, -1), func(val):
			tac.field[key] = val
			_fill_page()))
		fr.add_child(fv)
	v.add_child(fr)
	# the twenty overs: who bowled each one, and who is planned for the rest
	v.add_child(MN.tag("Over by over", UI.GOLD, 14))
	var og = GridContainer.new()
	og.columns = 10
	og.add_theme_constant_override("h_separation", 4)
	og.add_theme_constant_override("v_separation", 4)
	for o in E.OVERS:
		var done = o < inn.overs.size()
		var now = o == inn.overs.size() and inn.bowler != -1
		var who = -1
		if done:
			who = int(inn.overs[o].bowler)
		elif now:
			who = inn.bowler
		else:
			who = int(tac.overs.get(str(o), -1))
		var clash = false
		if not done and not now and who >= 0:
			var prev = int(tac.overs.get(str(o - 1), -1)) if o - 1 >= inn.overs.size() else (int(inn.overs[o - 1].bowler) if o - 1 >= 0 and o - 1 < inn.overs.size() else -1)
			if o - 1 == inn.overs.size() and inn.bowler != -1:
				prev = inn.bowler
			clash = prev == who
		var col = Color(0, 0, 0, 0.1) if done or now else (Color(UI.RED, 0.2) if clash else (Color(UI.accent, 0.16) if who >= 0 else Color(1, 1, 1, 0.04)))
		var c = UI.panel(col, 6, 4, 2, UI.LINE)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cv = UI.vb(-3)
		var ol = UI.lbl(str(o + 1), 12, UI.DIM, "xbold")
		ol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(ol)
		var wl = UI.lbl(G.s.players[who].ln if who >= 0 else ("auto" if not done else "-"), 14, UI.MUTED if done else (UI.TEXT if who >= 0 else UI.DIM), "semi")
		wl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.fit(wl, 0.6)
		cv.add_child(wl)
		c.add_child(cv)
		if not done and not now:
			var oo = o
			UI.tap(c, func():
				if plan_pick >= 0:
					tac.overs[str(oo)] = plan_pick
				else:
					tac.overs.erase(str(oo))
				_fill_page(), true)
		og.add_child(c)
	v.add_child(og)


func _header():
	# the broadcast score bug: batting side, the score in big italics, overs, what is needed, this over
	var h = UI.hb(10)
	var inn = m.inns[m.cur]
	var bt = G.s.clubs[m.teams[inn.bat].cid]
	var tc = UI.team_col(bt)
	var tb = UI.panel(tc, 12, 18, 2)
	var tbh = UI.hb(8)
	tbh.add_child(UI.badge(bt, 40))
	var tl = MN.big(bt.short, 34, UI.on_color(tc))
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tbh.add_child(tl)
	tb.add_child(tbh)
	tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(tb)
	var sb = UI.panel(Color(0, 0, 0, 0.55), 12, 22, 0)
	sb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var sh = UI.hb(16)
	l_score = MN.big("", 50)
	sh.add_child(l_score)
	l_sub = UI.lbl("", 18, UI.MUTED, "xbold")
	l_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sh.add_child(l_sub)
	sb.add_child(sh)
	h.add_child(sb)
	need_box = UI.panel(UI.BALL, 12, 22, 4)
	need_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l_need = MN.big("", 28, Color.WHITE)
	need_box.add_child(l_need)
	h.add_child(need_box)
	var spc = Control.new()
	spc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spc)
	l_over = UI.hb(4)
	l_over.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l_over)
	var cond = G.conditions(f)
	hdr_chips = []
	var c_night = MN.cond_chip("Night" if cond.night else "Day")
	h.add_child(c_night)
	var c_pitch = MN.cond_chip(W.PITCH_NAMES[cond.pitch], Color("86efac"))
	h.add_child(c_pitch)
	hdr_chips = [c_night, c_pitch]
	if cond.dew and m.cur >= 1:
		var c_dew = MN.cond_chip("Dew on", Color("7dd3fc"))
		h.add_child(c_dew)
		hdr_chips.append(c_dew)
	# no Target chip in the chase: the red NEED box already says it, and the bar has to fit the narrowest screens
	hdr_box = h
	var hm = UI.margin(h, 16, 8, 16, 2)
	body.add_child(hm)
	hm.resized.connect(_squeeze_header)


func _update_live(ev):
	if m == null or l_score == null or not is_instance_valid(l_score):
		return
	var inn = m.inns[m.cur]
	var bt = G.s.clubs[m.teams[inn.bat].cid]
	l_score.text = "%d-%d" % [inn.runs, inn.wkts]
	var sub = "%s OV  ·  RR %.2f" % [m.overs_text(inn.balls), m.crr()]
	if inn.get("so", false):
		sub = "SUPER OVER  ·  %s" % m.overs_text(inn.balls)
	need_box.visible = inn.target != null
	if inn.target != null:
		var need = inn.target - inn.runs
		var left = (6 if inn.get("so", false) else m.overs * 6) - inn.balls
		l_need.text = "NEED %d OFF %d" % [max(0, need), left]
		if not inn.get("so", false):
			sub += "  ·  RRR %.2f" % m.rrr()
			if m.dls_par() >= 0:
				sub += "  ·  DLS PAR %d" % m.dls_par()
	elif not inn.get("so", false):
		sub += "  ·  %s" % PHASE_NAME[m.phase(m.over_no())].to_upper()
	l_sub.text = sub
	_squeeze_header.call_deferred()
	for c in l_over.get_children():
		c.queue_free()
	if not inn.over_balls.is_empty():
		l_over.add_child(UI.lbl("This over", 15, UI.MUTED, "xbold"))
	for b in inn.over_balls:
		var col = UI.MUTED
		var txt = str(b)
		if txt == "W": col = UI.RED
		elif txt == "4": col = UI.AMBER
		elif txt == "6": col = UI.GOLD
		elif txt == ".":
			col = UI.DIM
			txt = "0"
		elif txt.ends_with("wd") or txt.ends_with("nb") or txt.ends_with("lb"): col = UI.BLUE
		var ch = UI.chip(txt, Color(col, 0.22), col, 20, 40)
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
		r.add_child(UI.lbl("●" if pid == inn.striker else " ", 16, UI.GOLD))
		r.add_child(UI.lbl_fill("%s %s" % [p.fn[0], p.ln], 21, UI.TEXT if pid == inn.striker else UI.MUTED, "semi"))
		r.add_child(UI.lbl("%d (%d)" % [cd.r, cd.b], 22, UI.TEXT, "xbold"))
		l_bat.add_child(r)
	var bid = inn.bowler if inn.bowler != -1 else inn.last_bowler
	if bid != -1 and inn.bowling.has(bid):
		var b = inn.bowling[bid]
		var bp = G.s.players[bid]
		var br = UI.hb(6)
		br.add_child(UI.lbl("◆", 14, UI.DIM))
		br.add_child(UI.lbl_fill("%s %s" % [bp.fn[0], bp.ln], 18, UI.MUTED))
		br.add_child(UI.lbl("%s-%d-%d-%d" % [m.overs_text(b.balls), b.maid, b.r, b.w], 19, UI.GOLD, "xbold"))
		l_bat.add_child(br)
	if gr != null and is_instance_valid(gr):
		var striker_p = G.s.players.get(inn.striker, null)
		var bw = G.s.players.get(bid, null) if bid != -1 else null
		gr.set_view(inn.spots if inn.has("spots") else inn.field, bw != null and W.is_spin(bw), striker_p != null and striker_p.hand == "L")
		gr.shots = inn.shots
		gr.set_over(inn.overs.size())
		gr.names = _ground_names(inn, bid)
		if ev != null and not ev.is_empty():
			gr.play_ball(ev.get("ang", 0.0), ev.get("dist", 0.0) if ev.get("legal", true) or ev.get("runs", 0) > 1 else 0.0, ev.get("bat_runs", ev.get("runs", 0)), ev.get("wkt") != null)
	if page in [1, 2] and running and ev != null and not ev.is_empty() and (inn.bowler == -1 or ev.get("wkt") != null):
		_fill_page()
	if feed_big != null and is_instance_valid(feed_big) and ev != null and not ev.is_empty():
		var br = int(ev.get("bat_runs", ev.get("runs", 0)))
		var head = "OUT!" if ev.get("wkt") != null else ("SIX!" if br >= 6 else ("FOUR!" if br == 4 else ("%d RUN%s" % [br, "" if br == 1 else "S"] if br > 0 else ("EXTRA" if str(ev.get("extra", "")) != "" else "DOT BALL"))))
		var hc = UI.RED if ev.get("wkt") != null else (UI.GOLD if br >= 6 else (UI.AMBER if br == 4 else UI.TEXT))
		var hl = feed_big.find_child("Head", true, false)
		var tl = feed_big.find_child("Text", true, false)
		hl.text = "%d.%d  ·  %s" % [ev.get("over", 0), ev.get("ball", 0), head]
		hl.add_theme_color_override("font_color", hc)
		tl.text = str(ev.get("text", ""))
		feed_big.visible = true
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
	# the latest ball, big in the middle of the panel
	feed_big = UI.panel(Color(1, 1, 1, 0.06), 14, 20, 14)
	var fbv = UI.vb(2)
	var fh = UI.lbl("", 44, UI.TEXT, "xbold")
	fh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fh.name = "Head"
	fbv.add_child(fh)
	var ft = UI.wrap("", 19, UI.MUTED, "semi")
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ft.name = "Text"
	fbv.add_child(ft)
	feed_big.add_child(fbv)
	feed_big.visible = false
	r.add_child(feed_big)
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
		r.add_child(UI.wrap(stop_note, 18, UI.AMBER, "semi"))
	var head = UI.hb(12)
	head.add_child(MN.big(("SUPER OVER" if inn.get("so", false) else "OVER %d  ·  YOUR CALL" % [ov + 1]), 40))
	var phl = UI.lbl("" if inn.get("so", false) else PHASE_NAME[m.phase(ov)].to_upper(), 17, UI.GOLD, "xbold")
	phl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(phl)
	head.add_child(UI.sp())
	var rv_left = inn.reviews[k] if inn.has("reviews") else 0
	var rl = UI.lbl("REVIEWS %d" % rv_left, 15, UI.MUTED, "xbold")
	rl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(rl)
	if not m.timeout_used[k] and not inn.get("so", false):
		var to = UI.chip("TIMEOUT", Color(1, 1, 1, 0.08), UI.TEXT, 17)
		UI.tap(to, func():
			if m.call_timeout(k):
				UI.toast("Strategic timeout: your side gets a lift for the next over", UI.GREEN)
				refresh(), true)
		head.add_child(to)
	r.add_child(head)
	if inn.get("so", false):
		r.add_child(UI.wrap("The match is tied. Six balls each: three batters, one bowler. Most runs wins.", 17, UI.MUTED))
	elif _batting():
		_bat_controls(r, inn, t)
	else:
		_bowl_controls(r, inn, t)
	_play_buttons(foot if foot != null and is_instance_valid(foot) else r, inn)


func _bat_controls(r: VBoxContainer, inn: Dictionary, t: Dictionary):
	if inn.target != null:
		var need = inn.target - inn.runs
		var left = m.overs * 6 - inn.balls
		var rr = need * 6.0 / max(1, left)
		var tip = "Steady: keep wickets in hand." if rr < 8.5 else ("Push on: the rate is climbing." if rr < 11.0 else "Time to attack: the rate is getting away.")
		var wk_left = 10 - inn.wkts
		if wk_left <= 3 and rr < 11.0: tip = "Wickets are short: rotate the strike and let the set batter finish."
		r.add_child(UI.wrap("Chase: %d from %d balls (%.2f an over). %s" % [need, left, rr, tip], 18, UI.TEXT, "semi"))
	else:
		var proj = inn.runs + int(m.crr() * (m.overs * 6 - inn.balls) / 6.0 * (1.12 if m.over_no() < 16 else 1.0))
		r.add_child(UI.lbl(("Projected total about %d at this rate" % proj).to_upper(), 16, UI.MUTED, "xbold"))
	for pid in [inn.striker, inn.non]:
		if pid < 0:
			continue
		var p = G.s.players[pid]
		var cur_i = m.intent_of(inn, pid)
		var box = UI.vb(2)
		var nh = UI.hb(6)
		nh.add_child(UI.lbl_fill(("%s. %s   %d (%d)" % [p.fn[0], p.ln, inn.card[pid].r, inn.card[pid].b]).to_upper(), 22, UI.TEXT, "xbold"))
		var warn = _matchup(p)
		if warn != "":
			nh.add_child(UI.lbl(warn, 14, UI.AMBER))
		box.add_child(nh)
		var id = pid
		box.add_child(UI.seg(E.INTENTS, cur_i, func(i):
			t.bat.intent[id] = i
			refresh(), 19, 8))
		r.add_child(box)
	var row = UI.hb(10)
	var rv = UI.vb(2)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.add_child(MN.tag("Running", UI.GOLD, 16))
	rv.add_child(UI.seg(["Safe", "Aggressive"], int(t.bat.running), func(i):
		t.bat.running = i
		refresh(), 18, 7))
	row.add_child(rv)
	r.add_child(row)
	var left_b = m.batters_left(k)
	if not left_b.is_empty():
		var nxt = int(t.get("next", -1))
		if not nxt in left_b:
			nxt = left_b[0]
		var nh2 = UI.hb(6)
		var nl = MN.tag("Next batter", UI.GOLD, 16)
		nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nh2.add_child(nl)
		var np = G.s.players[nxt]
		var nb = UI.chip("%s %s  ·  %s  ▾" % [np.fn[0], np.ln, W.bat_role(np)], Color(1, 1, 1, 0.08), UI.TEXT, 19)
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
		r.add_child(UI.wrap("Defending: they need %d from %d balls." % [inn.target - inn.runs, m.overs * 6 - inn.balls], 17, UI.TEXT))
	var chosen = int(t.bowl.get("bowler", -1))
	var sugg = m._auto_bowler(inn)
	if chosen < 0 or not m.can_bowl(inn, chosen):
		chosen = -1
	r.add_child(MN.tag("Bowler", UI.GOLD, 16))
	var g = GridContainer.new()
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	var opts = t.xi.filter(func(pid): return G.s.players[pid].style != "" or inn.bowling.has(pid))
	opts.sort_custom(func(a, b): return m.bowl_skill(G.s.players[a], m.phase(m.over_no())) > m.bowl_skill(G.s.players[b], m.phase(m.over_no())))
	g.columns = 4 if opts.size() <= 8 else 5
	var striker_p = G.s.players.get(inn.striker, null)
	var cond = G.conditions(f)
	for pid in opts:
		var p = G.s.players[pid]
		var ok = m.can_bowl(inn, pid)
		var on = pid == chosen or (chosen == -1 and pid == sugg)
		var b = inn.bowling.get(pid, {"balls": 0, "r": 0, "w": 0, "maid": 0})
		var cell = UI.panel(UI.accent if on else Color(1, 1, 1, 0.06 if ok else 0.02), 12, 16, 6)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fg = UI.on_color(UI.accent) if on else (UI.TEXT if ok else UI.DIM)
		var cv = UI.vb(-4)
		cv.add_child(UI.lbl_fill(("%s. %s" % [p.fn[0], p.ln]).to_upper(), 20, fg, "xbold"))
		cv.add_child(UI.lbl(p.style, 14, Color(fg, 0.75), "xbold"))
		cv.add_child(MN.big("%d-%d-%d-%d" % [b.balls / 6, b.maid, b.r, b.w] if b.balls > 0 else "0-0-0-0", 28, fg))
		var foot = UI.hb(4)
		var left = m.max_ov - m.bowled_overs(inn, pid)
		foot.add_child(UI.wrap(("LEFT: %d" % left) if ok else ("BOWLED LAST" if pid == inn.last_bowler else "OVERS DONE"), 14, Color(fg, 0.8), "xbold"))
		var note = ""
		var good = true
		if cond.dew and m.cur == 1 and W.is_spin(p):
			note = "SPIN · DEW ✗"
			good = false
		elif striker_p != null and str(p.style) == "OB" and striker_p.hand == "L":
			note = "vs LHB ✓"
		elif striker_p != null and str(p.style) in ["SLA", "LWS"] and striker_p.hand == "R":
			note = "vs RHB ✓"
		elif pid == sugg and chosen == -1:
			note = "SUGGESTED"
		if note != "":
			foot.add_child(UI.lbl(note, 14, (UI.GREEN if good else UI.RED) if not on else fg, "xbold"))
		cv.add_child(foot)
		cell.add_child(cv)
		if ok:
			var id = pid
			UI.tap(cell, func():
				t.bowl.bowler = id
				refresh(), true)
		g.add_child(cell)
	r.add_child(g)
	var fp = UI.hb(16)
	var fv = UI.vb(4)
	fv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fv.add_child(MN.tag("Field", UI.GOLD, 16))
	if not t.has("tac"):
		t["tac"] = {}
	fv.add_child(_field_chip(t.tac, m.phase(inn.balls / 6) == "pp", t.bowl.field, func(val):
		t.bowl.field = val
		refresh(), 54))
	fp.add_child(fv)
	var pv = UI.vb(4)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.size_flags_stretch_ratio = 1.3
	pv.add_child(MN.tag("Plan", UI.GOLD, 16))
	pv.add_child(UI.seg(["Auto", "Stumps", "Yorkers", "Short", "Slower", "Wide"], E.PLANS.find(str(t.bowl.plan)), func(i):
		t.bowl.plan = E.PLANS[i]
		refresh(), 17, 8))
	fp.add_child(pv)
	r.add_child(fp)


func _play_buttons(r: VBoxContainer, inn: Dictionary):
	var row = UI.hb(8)
	var b1 = UI.btn("Bat the over" if _batting() else "Bowl the over", func(): _go("over"), "gold", "play", 60)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(b1)
	if not inn.get("so", false):
		var ov = m.over_no()
		var targets = []
		for x in [6, 10, 15, 20]:
			if x > ov + 1:
				targets.append(x)
		if not targets.is_empty():
			# tap: sim to the next stop. Press and hold (the ▾ says so): pick the over to sim to
			var tx = targets[0]
			var held = [false]
			var b2 = UI.btn(("Sim to over %d  ▾" % tx) if tx < 20 else "Sim innings  ▾", func():
				if held[0]:
					held[0] = false
					return
				_sim_to(tx), "secondary", "fast-forward", 60)
			b2.gui_input.connect(_sim_hold.bind(b2, held))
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


func _sim_hold(e, b2: Control, held: Array):
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		held[0] = false
		await get_tree().create_timer(0.45).timeout
		if is_instance_valid(b2) and b2.get_meta("tp", null) != null:
			held[0] = true
			b2.modulate = Color.WHITE
			_sim_picker()


func _sim_to(tx: int):
	if tx >= 20:
		_go("inns")
	else:
		to_over = tx
		_go("to")


func _sim_picker():
	var ov = m.over_no()
	UI.sheet("Sim to which over?", func(v):
		var row = UI.hb(10)
		for x in [5, 6, 10, 15, 20]:
			if x <= ov:
				continue
			var xx = x
			var lab = "End of innings" if x == 20 else ("Over %d" % x + ("  (end of powerplay)" if x == 6 else ""))
			var b = UI.btn(lab, func():
				UI.close_sheet()
				_sim_to(xx), "secondary", "", 64)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(b)
		v.add_child(row))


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
	r.add_child(UI.btn("Start the second innings", func():
		G.ui["break_seen"] = true
		refresh(), "primary", "play", 54))


func _review_panel(r: VBoxContainer) -> Control:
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
	return row


func _show_drs(ev: Dictionary):
	# the broadcast ball-tracking for a review; play waits until it is closed
	var w = DRS.new()
	w.setup(ev.appeal, int(ev.get("inn", 0)) * 1000 + int(m.inns[m.cur].balls) + int(ev.get("bat", 0)) * 7)
	UI.main.add_child(w)
	await w.finished


func _show_dls():
	var inn = m.inns[1]
	var w = DLS.new()
	w.setup(G.s.clubs[m.teams[inn.bat].cid].name, m.overs, int(m.rain.target), m.rain.score, int(m.rain.at_balls), m.inns[0].runs)
	UI.main.add_child(w)
	await w.finished


func _answer_review(yes: bool):
	var ev = m.pending.ev
	m.resolve_review(yes)
	var ap = ev.appeal
	if yes:
		await _show_drs(ev)
		if not is_inside_tree():
			return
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
			var pev = m.pending.ev
			m.resolve_review(m._ai_review(m.pending))
			if pev.get("appeal", {}).get("reviewed", false) and mode != "inns":
				await _show_drs(pev)
				if not is_inside_tree():
					return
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
			var stop = mode == "over" or (mode == "to" and ov >= to_over)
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
		if m.rain.get("show", false):
			m.rain["show"] = false
			running = false
			stop_note = "Rain: DLS target %d from %d overs." % [m.rain.target, m.overs]
			await _show_dls()
			if is_inside_tree():
				refresh()
			return
		if ev.get("appeal", {}).get("reviewed", false) and mode != "inns":
			await _show_drs(ev)
			if not is_inside_tree() or not running:
				return
		var fast = mode != "over"
		_ball_sounds(ev, fast)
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


func _ball_sounds(ev: Dictionary, fast: bool):
	# the crowd reacts from the user's side: their wickets and boundaries are cheered, the other side's groaned
	# (ElevenLabs sound effects, 2026-12-21). While simming ahead only the big moments make a sound.
	var w = ev.get("wkt")
	var mine = _batting()
	if w != null:
		if not fast:
			UI.sfx("m_bowled" if w.how == "bowled" else "m_appeal", -10.0)
		UI.sfx("m_groan_wicket" if mine else "m_cheer_wicket", -9.0)
	elif ev.get("bat_runs", 0) >= 6:
		if not fast:
			UI.sfx("m_bat_hit", -8.0)
		UI.sfx("m_cheer_six", -9.0 if mine else -17.0)
	elif ev.get("bat_runs", 0) == 4:
		if not fast:
			UI.sfx("m_bat_hit", -8.0)
			UI.sfx("m_cheer_four", -10.0 if mine else -18.0)
	elif not fast and ev.get("bat_runs", 0) == 0 and ev.get("extra", "") == "" and ("Beaten" in str(ev.text) or "missed" in str(ev.text) or "Inside edge" in str(ev.text)):
		UI.sfx("m_near_miss", -12.0)
	match str(ev.get("moment", "")):
		"milestone", "hattrick":
			UI.sfx("m_milestone", -8.0)
		"last_over":
			UI.sfx("m_last_over", -8.0)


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
		UI.sfx("m_win" if won else "m_loss", -6.0)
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
	var mine = res.win_cid == s.user.club
	v.add_child(MN.tag(("You won" if mine else ("Result" if not (f.h == s.user.club or f.a == s.user.club) else "You lost")), UI.GREEN if mine else (UI.BALL if (f.h == s.user.club or f.a == s.user.club) else UI.GOLD), 18))
	v.add_child(UI.wrap(res.text.to_upper(), 26, UI.GOLD if mine else UI.TEXT, "xbold"))
	for i in res.card.size():
		var cd = res.card[i]
		var c = s.clubs[[f.h, f.a][cd.bat]]
		var row = UI.panel(Color(UI.team_col(c), 0.25) if c.id == res.win_cid else Color(0, 0, 0, 0.3), 12, 14, 4)
		var rh = UI.hb(10)
		rh.add_child(UI.badge(c, 36))
		rh.add_child(UI.lbl_fill(c.short, 26, UI.TEXT, "xbold"))
		rh.add_child(MN.big("%d-%d" % [cd.runs, cd.wkts], 34))
		var ol = UI.lbl("(%s)" % _ov(cd.balls), 17, UI.MUTED, "xbold")
		ol.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rh.add_child(ol)
		row.add_child(rh)
		v.add_child(row)
	if res.pom >= 0:
		var pp = s.players[res.pom]
		v.add_child(MN.tag("Player of the match", UI.GOLD, 16))
		# a compact line: the full ledger row is too wide for this card
		var pr = UI.panel(Color(0, 0, 0, 0.3), 12, 14, 6)
		var ph = UI.hb(10)
		ph.add_child(UI.flag(pp.nat, 30))
		var pv = UI.vb(-4)
		pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pv.add_child(UI.wrap("%s %s" % [pp.fn, pp.ln], 20, UI.TEXT, "semi"))
		pv.add_child(UI.wrap(W.role_long(pp), 14, UI.MUTED))
		ph.add_child(pv)
		ph.add_child(CW.ovr_chip(pp, 18))
		pr.add_child(ph)
		UI.tap(pr, func(): CW.open_player(pp.id))
		v.add_child(pr)
	if f.has("crowd"):
		v.add_child(UI.lbl("Crowd %s at %s" % [G._thousands(f.crowd), home.ground], 15, UI.DIM))
	var wheel = GROUND.new()
	wheel.mode = "wheel"
	wheel.lights = false
	wheel.custom_minimum_size = Vector2(300, 220)
	if tab < res.card.size():
		wheel.shots = res.card[tab].shots
	v.add_child(wheel)
	v.add_child(UI.lbl("Wagon wheel: white 1-3, blue fours, gold sixes", 13, UI.DIM))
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
	var bw = [0, -56, -48, -38, -38, -70]
	r.add_child(UI.trow(["Batter", "R", "B", "4s", "6s", "SR"], bw, {"head": true, "size": 21}))
	for b in cd2.b:
		var p = s.players[b[0]]
		var nv = UI.vb(-5)
		nv.add_child(UI.lbl_fill("%s %s" % [p.fn[0], p.ln], 20, UI.TEXT, "semi"))
		nv.add_child(UI.lbl_fill(_how(b), 14, UI.MUTED))
		var sr = "%.1f" % (b[1] * 100.0 / b[2]) if b[2] > 0 else "-"
		r.add_child(UI.trow([nv, str(b[1]), str(b[2]), str(b[3]), str(b[4]), sr], bw, {"size": 21, "cols": {1: UI.GOLD if b[1] >= 50 else UI.TEXT}}))
	var ex = cd2.ext
	r.add_child(UI.kv("Extras", "%d (w %d, nb %d, lb %d)" % [ex.w + ex.nb + ex.lb + ex.get("b", 0), ex.w, ex.nb, ex.lb], UI.MUTED, 15))
	if not cd2.yet.is_empty():
		r.add_child(UI.wrap("Did not bat: " + ", ".join(cd2.yet.map(func(pid): return G.pname(s.players[pid]))), 14, UI.DIM))
	r.add_child(UI.sp(0, 4))
	var ww = [0, -50, -36, -46, -40, -64]
	r.add_child(UI.trow(["Bowler", "O", "M", "R", "W", "Econ"], ww, {"head": true, "size": 21}))
	for b in cd2.w:
		var p = s.players[b[0]]
		var ec = "%.2f" % (b[3] * 6.0 / b[1]) if b[1] > 0 else "-"
		r.add_child(UI.trow(["%s %s" % [p.fn[0], p.ln], _ov(b[1]), str(b[2]), str(b[3]), str(b[4]), ec], ww, {"size": 21, "cols": {4: UI.GOLD if b[4] >= 3 else UI.TEXT}}))


func _ov(balls: int) -> String:
	return "%d.%d" % [balls / 6, balls % 6] if balls % 6 != 0 else str(balls / 6)


func _how(b: Array, short := false) -> String:
	# short: surnames only, for a narrow scorecard column
	var how = str(b[5])
	var nm = func(id): return ("" if id < 0 or not G.s.players.has(id) else (G.s.players[id].ln if short else G.pname(G.s.players[id])))
	var bwl = nm.call(b[6])
	var fld = nm.call(b[7])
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


func _squeeze_header():
	# the condition chips (day/night, pitch, dew) give way, one at a time, when the score bar runs out of room
	# (long pitch names, DLS par, Extra large text on narrow screens)
	if hdr_box == null or not is_instance_valid(hdr_box):
		return
	for c in hdr_chips:
		if is_instance_valid(c):
			c.visible = true
	var room = hdr_box.get_parent().get_parent().size.x - 96.0     # margins plus a notch-sized safety band
	if room <= 0:
		return
	for c in hdr_chips:
		if hdr_box.get_combined_minimum_size().x <= room:
			break
		if is_instance_valid(c):
			c.visible = false
