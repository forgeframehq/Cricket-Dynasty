extends "res://scripts/screens/screen.gd"
const FT = preload("res://scripts/fitness.gd")
const ST = preload("res://scripts/staff.gd")
# Home: the next match, the points table, the owner, the latest messages and who is in form.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const SN = preload("res://scripts/season.gd")
const MN = preload("res://scripts/mn.gd")
const SV = preload("res://scripts/stadium_view.gd")


func build():
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	var outer = UI.vb(10)
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(UI.margin(outer, 22, 10, 22, 8))
	body.get_child(body.get_child_count() - 1).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var h = UI.hb(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(h)
	# ---- left: the hero and the four numbers
	var left = UI.vb(12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.3
	h.add_child(left)
	var f = G.next_user_fixture()
	var live = s.auction != null and s.auction.lg == c.lg
	var pre_auction = not lg.auction_done and s.auction == null
	if live or pre_auction:
		left.add_child(_auction_hero(live))
	elif f != null:
		left.add_child(_match_hero(f))
	else:
		left.add_child(_quiet_hero())
	left.add_child(_tiles())
	# ---- right: the owner and the table
	var right = UI.vb(12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(right)
	right.add_child(_club_card())
	right.add_child(_table_card())
	# ---- the news strip
	var lines = []
	for msg in s.inbox.slice(0, 4):
		lines.append(msg.title)
	if not lines.is_empty():
		var tk = MN.ticker(lines)
		UI.tap(tk, func(): UI.main.root("inbox"))
		outer.add_child(UI.margin(tk, -22, 0, -22, 0))
	else:
		outer.add_child(UI.sp(0, 4))


func _hero_panel(ground: Dictionary = {}) -> Array:
	# the hero card sits on the ground it is about (the venue on match day, otherwise your own), dimmed so the
	# text reads; the rounded card shape clips the picture
	var art = G.stadium_art(ground if not ground.is_empty() else G.uc())
	var p: PanelContainer
	var v = UI.vb(8)
	if art == null:
		p = UI.panel(Color(1, 1, 1, 0.06), 26, 32, 18)
		p.add_child(v)
	else:
		p = UI.panel(UI.CARD, 26, 0, 0)
		p.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var sv = SV.new()
		sv.tex = art
		sv.fill = true
		sv.tint = Color(UI.BG, 0.84) if UI.light else Color(0.02, 0.03, 0.06, 0.74)
		p.add_child(sv)
		p.add_child(UI.margin(v, 32, 18, 32, 18))
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return [p, v]


func _head(v: VBoxContainer, tag: String, btn: Control = null):
	var hh = UI.hb(10)
	var tg = MN.tag(tag, UI.GOLD, 18)
	tg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(tg, 0.75, tag.split("  ·  ")[0].to_upper())
	hh.add_child(tg)
	if btn != null:
		hh.add_child(btn)
	v.add_child(hh)


func _slant_btn(text: String, col: Color, cb: Callable, fg := Color.WHITE) -> PanelContainer:
	var b = UI.panel(col, 12, 24, 6)
	b.add_child(UI.lbl(text.to_upper(), 21, fg, "xbold"))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.tap(b, cb, true)
	return b


func _match_hero(f: Dictionary) -> Control:
	var s = G.s
	var c = G.uc()
	var o = s.clubs[CW.opp(f, c.id)]
	var today = f.day == s.day
	var hp = _hero_panel(s.clubs[f.h])
	var v = hp[1]
	var stage = f.stage if f.stage != "" else "League game %d" % f.round
	var ff = f
	var b: Control = null
	var day_btns: Control = null
	if today:
		# match day: play it over by over, or sim it at once on the standing game plan (bottom right of the card)
		b = null
		day_btns = UI.hb(8)
		var bb = day_btns
		var gp = UI.lbl("Edit game plan", 15, UI.accent, "semi")
		gp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UI.tap(gp, func(): UI.main.root("squad", {"tab": 2}), true)
		bb.add_child(gp)
		bb.add_child(_slant_btn("Sim match", UI.CARD2 if UI.light else Color(1, 1, 1, 0.12), func():
			UI.confirm("Sim the match?", "The whole match is played at once with your game plan and batting and bowling plans making the calls.", "Sim match", func(): UI.main.root("match", {"fx": ff, "instant": true})), UI.TEXT))
		bb.add_child(_slant_btn("Play match  ▸", UI.GOLD, func(): UI.main.root("match", {"fx": ff}), MN.DARK))
	else:
		b = _slant_btn("Pick the XI  ▸", UI.accent, func(): UI.main.root("squad", {"tab": 1}), UI.on_color(UI.accent))
	_head(v, ("Match day  ·  " if today else "Up next  ·  ") + stage, b)
	v.add_child(UI.sp())
	var row = UI.hb(18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var home = f.h == c.id
	var played = G.club_fixtures(c.id).any(func(x): return x.played)
	var pos_txt = func(cl): return ("%s in the table" % SN.ordinal(SN.position(cl.id))) if played else cl.city
	row.add_child(UI.badge(c, 88))
	var lv = UI.vb(-6)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.add_child(_name_lbl(c.nick, HORIZONTAL_ALIGNMENT_LEFT))
	lv.add_child(UI.lbl_fill(pos_txt.call(c), 16, UI.MUTED, "semi"))
	lv.add_child(_form(c, BoxContainer.ALIGNMENT_BEGIN))
	row.add_child(lv)
	var vv = UI.vb(2)
	vv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vv.add_child(MN.vs(38))
	var hl = UI.lbl("AT HOME" if home else "AWAY", 14, UI.MUTED, "xbold")
	hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vv.add_child(hl)
	row.add_child(vv)
	var rv = UI.vb(-6)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rv.add_child(_name_lbl(o.nick, HORIZONTAL_ALIGNMENT_RIGHT))
	var os = UI.lbl_fill(pos_txt.call(o), 16, UI.MUTED, "semi")
	os.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rv.add_child(os)
	rv.add_child(_form(o, BoxContainer.ALIGNMENT_END))
	row.add_child(rv)
	row.add_child(UI.badge(o, 88))
	var ob = row.get_child(row.get_child_count() - 1)
	UI.tap(ob, func(): UI.main.open("clubview", {"cid": o.id}), true)
	v.add_child(row)
	var venue_c = s.clubs[f.h]
	var vl = UI.lbl("%s  ·  %s" % [venue_c.ground, venue_c.city], 22, UI.TEXT, "xbold")
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(vl, 0.6)
	v.add_child(vl)
	v.add_child(UI.sp())
	v.add_child(_tale(c, o))
	v.add_child(UI.sp())
	var venue = s.clubs[f.h]
	var cd = G.conditions(f)
	var chips = UI.hb(6)
	var d = G.date(f.day)
	chips.add_child(MN.cond_chip("%s %d %s" % [["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.weekday], d.day, G.MONTHS[d.month - 1].substr(0, 3)]))
	chips.add_child(MN.cond_chip("Night" if cd.night else "Day"))
	chips.add_child(MN.cond_chip(W.PITCH_NAMES[venue.pitch] + (" pitch" if venue.pitch in ["flat", "balanced", "slow"] else ""), Color("86efac")))
	if cd.dew:
		chips.add_child(MN.cond_chip("Dew likely", Color("7dd3fc")))
	v.add_child(chips)
	if day_btns != null:
		day_btns.alignment = BoxContainer.ALIGNMENT_END
		v.add_child(day_btns)
	var probs = G.check_selection(c)
	if not probs.is_empty():
		var wp = UI.panel(Color(UI.AMBER, 0.14), 10, 14, 4)
		wp.add_child(UI.lbl_fill(probs[0], 16, UI.AMBER, "semi"))
		UI.tap(wp, func(): UI.main.root("squad", {"tab": 1}))
		v.add_child(wp)
	return hp[0]


func _form(cl: Dictionary, al) -> Control:
	# the last five results as little W / L tiles
	var fm = G.ul().table[cl.id].get("form", [])
	var hb = UI.hb(4)
	hb.alignment = al
	for x in fm.slice(max(0, fm.size() - 5)):
		var won = str(x) == "W"
		hb.add_child(UI.chip(str(x), Color(UI.GREEN if won else UI.RED, 0.18), UI.GREEN if won else UI.RED, 14, 28))
	return hb


func _name_lbl(t: String, al) -> Label:
	var l = UI.lbl(t.to_upper(), 40, UI.TEXT, "xbold")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.horizontal_alignment = al
	UI.fit(l, 0.5)
	return l


func _tale(c: Dictionary, o: Dictionary) -> Control:
	# tale of the tape: recent form, the danger man and squad rating for each side, mirrored like a TV graphic
	var lg = G.ul()
	var g = GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 6)
	var sides = [c, o]
	var rows = [
			["Danger man", func(cl):
				var best = null
				for pid in cl.players:
					var p = G.s.players[pid]
					if best == null or W.ovr(p) > W.ovr(best):
						best = p
				var hb = UI.hb(6)
				if best != null:
					hb.add_child(UI.flag(best.nat, 20))
					var nl = UI.lbl("%s %s" % [best.fn, best.ln], 17, UI.TEXT, "semi")
					nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					UI.fit(nl, 0.7, "%s. %s" % [best.fn.left(1), best.ln])
					hb.add_child(nl)
					hb.add_child(UI.lbl(W.role_label(best), 14, MN.role_ink(best), "xbold"))
					hb.add_child(UI.ovr(W.ovr(best), 15))
				return hb],
]
	for rw in rows:
		for i in 2:
			var cell = rw[1].call(sides[i])
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			cell.alignment = BoxContainer.ALIGNMENT_BEGIN if i == 0 else BoxContainer.ALIGNMENT_END
			if i == 1:
				var mid = UI.lbl(rw[0].to_upper(), 14, UI.MUTED, "xbold")
				mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				mid.custom_minimum_size = Vector2(120, 0)
				g.add_child(mid)
			g.add_child(cell)
	return g


func _auction_hero(live: bool) -> Control:
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	var hp = _hero_panel()
	var v = hp[1]
	var b = _slant_btn("Enter the auction room  ▸", UI.GOLD, func(): UI.main.root("auction"), MN.DARK) if live \
		else _slant_btn("Auction pool  ▸", UI.accent, func(): UI.main.root("search", {"list": "pool", "grp": "auction"}), UI.on_color(UI.accent))
	var mega = G.next_mega()
	_head(v, ("Auction is live  ·  " if live else "Up next  ·  ") + lg.name + (" mega auction" if mega and not live else " auction"), b)
	v.add_child(UI.sp())
	var row = UI.hb(30)
	row.add_child(UI.gicon("hammer", 96, UI.GOLD))
	var dv = UI.vb(-6)
	dv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var day = SN.auction_day(lg)
	dv.add_child(MN.big("ON NOW" if live else G.fmt_date(day).to_upper(), 44))
	var left = day - s.day
	dv.add_child(UI.lbl("The hammer is up" if live else (("Today" if left <= 0 else "%d day%s away" % [left, "" if left == 1 else "s"]) + "  ·  %d players in the pool" % s.pool.size()), 17, UI.MUTED, "semi"))
	row.add_child(dv)
	v.add_child(row)
	v.add_child(UI.sp())
	var facts = UI.hb(40)
	var need = max(0, G.SQUAD_MIN - c.players.size())
	facts.add_child(MN.fact("Purse", G.money(c.purse), UI.GOLD, 34))
	facts.add_child(MN.fact("Squad", "%d of %d-%d" % [c.players.size(), G.SQUAD_MIN, G.SQUAD_MAX], UI.TEXT, 34))
	facts.add_child(MN.fact("Still to buy", str(need) if need > 0 else "None", UI.AMBER if need > 0 else UI.GREEN, 34))
	v.add_child(facts)
	var grads = s.pool.filter(func(pid): return s.players[pid].get("academy", -1) == c.id)
	if not grads.is_empty() and not lg.auction_done:
		var pp = UI.panel(Color(UI.GREEN, 0.12), 10, 14, 4)
		pp.add_child(UI.lbl_fill("%d academy graduate%s going into the auction. You hold one academy match card." % [grads.size(), "" if grads.size() == 1 else "s"], 16, UI.GREEN, "semi"))
		UI.tap(pp, func(): UI.main.root("club", {"tab": 1}))
		v.add_child(pp)
	return hp[0]


func _quiet_hero() -> Control:
	var hp = _hero_panel()
	var v = hp[1]
	_head(v, "Off-season")
	v.add_child(UI.sp())
	v.add_child(MN.big("NO MATCH SCHEDULED", 40))
	v.add_child(UI.lbl("Press NEXT to move on to the next event.", 17, UI.MUTED, "semi"))
	v.add_child(UI.sp())
	return hp[0]


func _tile(label: String, value: String, col: Color, sub: String, cb := Callable()) -> PanelContainer:
	var p = UI.panel(MN.PANEL, 14, 20, 10)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v = UI.vb(-2)
	v.add_child(UI.fit(UI.lbl(label.to_upper(), 15, UI.MUTED, "xbold"), 0.8))
	# the big number shrinks rather than widen the row (big text on a small phone)
	var bl = MN.big(value, 42, col)
	bl.custom_minimum_size = Vector2(60, 0)
	v.add_child(UI.fit(bl, 0.6))
	v.add_child(UI.wrap(sub, 14, UI.MUTED))      # two lines rather than cut off
	p.add_child(v)
	if cb.is_valid():
		UI.tap(p, cb)
	return p


func _tiles() -> Control:
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	var h = UI.hb(12)
	var played = G.club_fixtures(c.id).filter(func(x): return x.played)
	if not played.is_empty():
		var t = lg.table[c.id]
		h.add_child(_tile("Position", SN.ordinal(SN.position(c.id)).to_upper(), UI.GOLD if SN.position(c.id) <= 4 else UI.TEXT, "W%d  L%d  ·  %d pts" % [t.w, t.l, t.pts], func(): UI.main.root("table", {"lg": c.lg})))
		var n = SN.nrr(t)
		h.add_child(_tile("Net run rate", ("+" if n >= 0 else "") + "%.2f" % n, UI.GREEN if n >= 0 else UI.RED, "%d played" % played.size()))
	else:
		var last = s.history.filter(func(x): return x.club == c.id)
		if not last.is_empty():
			h.add_child(_tile("Last season", SN.ordinal(int(last[-1].finish)).to_upper(), UI.TEXT, last[-1].lg, func(): UI.main.root("history")))
		else:
			h.add_child(_tile("Last season", "NEW", UI.TEXT, "First season"))
		h.add_child(_tile("Bank", G.money(c.balance), UI.TEXT, "Staff budget %s" % G.money(c.get("staff_budget", 0)), func(): UI.main.root("finances")))
	var need = max(0, G.SQUAD_MIN - c.players.size())
	h.add_child(_tile("Squad", "%d / %d" % [c.players.size(), G.SQUAD_MAX], UI.AMBER if need > 0 else UI.TEXT, ("Need %d more" % need) if need > 0 else "Squad complete", func(): UI.main.root("squad", {"tab": 0})))
	var mine = SN.squad_strength(c.id)
	var rank = 1
	for cid in lg.clubs:
		if cid != c.id and SN.squad_strength(cid) > mine:
			rank += 1
	h.add_child(_tile("Squad rating", str(int(round(mine))), UI.GOLD, "%s of %d franchises" % [SN.ordinal(rank), lg.clubs.size()], func(): UI.main.root("squad", {"tab": 1})))
	return h


func _club_card() -> Control:
	# the club at a glance: the next three fixtures, the fans, the crowds, and a slim owner-confidence bar
	var s = G.s
	var c = G.uc()
	var u = s.user
	var p = UI.panel(MN.PANEL, 18, 18, 8)
	var v = UI.vb(2)
	var th = UI.hb(8)
	var tt = MN.tag("Coming up")
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tt)
	v.add_child(th)
	var fx = G.club_fixtures(c.id).filter(func(x): return not x.played)
	if fx.is_empty():
		v.add_child(UI.lbl("No fixtures yet: the schedule comes out after the auction.", 15, UI.DIM))
	for x in fx.slice(0, 3):
		var o = s.clubs[CW.opp(x, c.id)]
		var r = UI.hb(8)
		var d = G.date(x.day)
		var dl = UI.lbl("%d %s" % [d.day, G.MONTHS[d.month - 1].substr(0, 3)], 14, UI.MUTED, "xbold")
		dl.custom_minimum_size = Vector2(56, 0)
		r.add_child(dl)
		r.add_child(UI.badge(o, 20))
		var nl = UI.lbl(o.name, 15, UI.TEXT, "semi")
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(nl, 0.7, UI.cshort(o.name))
		r.add_child(nl)
		r.add_child(UI.lbl("Home" if x.h == c.id else "Away", 14, UI.MUTED, "xbold"))
		v.add_child(r)
	# one nudge when something needs the coach: tired players in the XI, then an empty staff job
	var tired = c.get("xi", []).filter(func(pid): return FT.fresh(s.players[pid]) < FT.TIRED and s.players[pid].inj <= 0)
	var empty = ST.ROLES.filter(func(rk): return c.get("staff", {}).get(rk, -1) == -1 or c.staff.get(rk) == null)
	var nudge = ""
	var go = ""
	if not tired.is_empty():
		var names = tired.slice(0, 2).map(func(pid): return G.pname(s.players[pid]))
		nudge = "Tired in your XI: %s" % ", ".join(names) + (" +%d" % (tired.size() - 2) if tired.size() > 2 else "")
		go = "squad"
	elif not empty.is_empty():
		nudge = "No %s: hire one" % ST.ROLE_NAMES[empty[0]].to_lower()
		go = "staff"
	if nudge != "":
		var np = UI.panel(Color(UI.AMBER, 0.16), 8, 10, 3)
		var nh = UI.hb(6)
		nh.add_child(UI.icon("bed" if go == "squad" else "user-plus", 16, UI.AMBER))
		nh.add_child(UI.lbl_fill(nudge, 15, UI.AMBER, "semi"))
		np.add_child(nh)
		var gg = go
		UI.tap(np, func(): UI.main.root(gg, {"tab": 1} if gg == "squad" else {}), true)
		v.add_child(np)
	v.add_child(UI.divider())
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 2)
	var home_games = G.club_fixtures(c.id).filter(func(x): return x.played and x.h == c.id and x.has("crowd"))
	var avg = 0
	for x in home_games:
		avg += int(x.crowd)
	var att = ("%s / %s" % [G._thousands(avg / home_games.size()), G._thousands(G.capacity(c))]) if not home_games.is_empty() else "Capacity %s" % G._thousands(G.capacity(c))
	var mood = ["Angry", "Unhappy", "Content", "Happy", "Delighted"][clampi(int(c.fans / 20.0), 0, 4)]
	for kv in [["Fans", mood], ["Home crowd", att]]:
		var cv = UI.vb(-3)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_child(UI.lbl(kv[0].to_upper(), 13, UI.MUTED, "xbold"))
		var vl = UI.lbl(kv[1], 17, UI.TEXT, "xbold")
		UI.fit(vl, 0.7)
		cv.add_child(vl)
		g.add_child(cv)
	v.add_child(g)
	var oh = UI.hb(8)
	var ol = UI.lbl("OWNER CONFIDENCE", 13, UI.MUTED, "xbold")
	oh.add_child(ol)
	var bar = UI.bar(u.conf / 100.0, UI.GREEN if u.conf >= 55 else (UI.AMBER if u.conf >= 30 else UI.RED), 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	oh.add_child(bar)
	oh.add_child(UI.lbl(str(int(u.conf)), 16, UI.TEXT, "xbold"))
	v.add_child(oh)
	p.add_child(v)
	UI.tap(p, func(): UI.main.root("owner"))
	return p


func _owner_card() -> Control:
	var s = G.s
	var c = G.uc()
	var u = s.user
	var p = UI.panel(MN.PANEL, 18, 26, 14)
	var v = UI.vb(6)
	v.add_child(MN.tag("The owner  ·  " + SN.OWNER_NAMES.get(str(c.get("owner", "win")), "Owner").replace(" owner", "")))
	var row = UI.hb(22)
	var gw = UI.vb(-4)
	gw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var g = MN.gauge(u.conf, 130)
	var gl = MN.big(str(int(u.conf)), 38)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	gl.offset_top = -44
	gl.offset_bottom = 0
	gl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	g.add_child(gl)
	gw.add_child(g)
	var cl = UI.lbl("CONFIDENCE", 13, UI.MUTED, "xbold")
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gw.add_child(cl)
	row.add_child(gw)
	var gv = UI.vb(8)
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var goals = u.get("goals", [])
	if goals.is_empty():
		gv.add_child(UI.lbl_fill("Goals are set on %s" % G.short_date(SN.cal_day(G.ul(), "start") - 21), 19, UI.TEXT, "semi"))
		gv.add_child(UI.wrap(SN.OWNER_NOTES.get(str(c.get("owner", "win")), ""), 15, UI.MUTED, "semi"))
	for x in goals:
		var gs = SN.goal_status(x)
		var gi = UI.vb(-4)
		gi.add_child(UI.wrap(x.text, 18, UI.TEXT, "semi"))
		gi.add_child(UI.lbl(str(gs[1]).to_upper(), 14, [UI.RED, UI.GREEN, UI.GOLD, UI.MUTED][gs[0]], "xbold"))
		gv.add_child(gi)
	row.add_child(gv)
	v.add_child(row)
	p.add_child(v)
	UI.tap(p, func(): UI.main.root("owner"))
	return p


func _table_card() -> Control:
	var lg = G.ul()
	var c = G.uc()
	var p = UI.panel(MN.PANEL, 18, 18, 8)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.4
	var v = UI.vb(0)
	var th = UI.hb(10)
	var tt = MN.tag(lg.name, UI.MUTED)
	tt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(tt, 0.7)
	th.add_child(tt)
	for hc in [["P", 30], ["W", 30], ["L", 30], ["NRR", 64], ["Pts", 40]]:
		var hl = UI.lbl(hc[0].to_upper(), 14, UI.MUTED, "xbold")
		hl.custom_minimum_size = Vector2(hc[1], 0)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		th.add_child(hl)
	var thp = MarginContainer.new()
	thp.add_theme_constant_override("margin_right", 10)
	thp.add_child(th)
	v.add_child(thp)
	var st = SN.standings(lg)
	var spots = G.wcc_spots(lg)
	for i in st.size():
		var cl = G.s.clubs[st[i]]
		var me = cl.id == c.id
		var r = UI.panel(Color(UI.accent, 0.3) if me else Color(0, 0, 0, 0), 8, 10, 1)
		var rh = UI.hb(10)
		# football-style edge line: the top four go to the playoffs
		var edge = ColorRect.new()
		edge.custom_minimum_size = Vector2(4, 0)
		edge.color = UI.GOLD if i < spots else (UI.GREEN if i < 4 else Color(0, 0, 0, 0))
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rh.add_child(edge)
		var pl = UI.lbl(str(i + 1), 15, UI.GOLD if i < spots else (UI.GREEN if i < 4 else UI.MUTED), "xbold")
		pl.custom_minimum_size = Vector2(22, 0)
		rh.add_child(pl)
		rh.add_child(UI.badge(cl, 20))
		rh.add_child(UI.fit(UI.lbl_fill(cl.name, 15, UI.TEXT if me else UI.MUTED, "bold" if me else "semi"), 0.8, UI.cshort(cl.name)))
		var t = lg.table[cl.id]
		var n = SN.nrr(t)
		for cc in [[str(t.p), 30, UI.MUTED], [str(t.w), 30, UI.MUTED], [str(t.l), 30, UI.MUTED],
				[("+" if n >= 0 else "") + "%.2f" % n, 64, UI.MUTED], [str(t.pts), 40, UI.TEXT]]:
			var cl2 = UI.lbl(cc[0], 15, cc[2], "xbold" if cc[1] == 40 else "semi")
			cl2.custom_minimum_size = Vector2(cc[1], 0)
			cl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			rh.add_child(cl2)
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		r.add_child(rh)
		v.add_child(r)
	var lgd = MarginContainer.new()
	lgd.add_theme_constant_override("margin_top", 4)
	lgd.add_child(CW.table_legend(lg))
	v.add_child(lgd)
	p.add_child(v)
	UI.tap(p, func(): UI.main.root("table", {"lg": c.lg}))
	return p


static func todo_count() -> int:
	if G.s == null:
		return 0
	var n = G.unread()
	if G.next_user_fixture() != null and not G.check_selection(G.uc()).is_empty():
		n += 1
	return min(n, 9)
