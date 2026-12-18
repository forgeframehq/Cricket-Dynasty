extends "res://scripts/screens/screen.gd"
# Home: the next match, the points table, the owner, the latest messages and who is in form.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const SN = preload("res://scripts/season.gd")
const MN = preload("res://scripts/mn.gd")


func build():
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	var outer = UI.vb(10)
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(UI.margin(outer, 22, 10, 22, 0))
	body.get_child(body.get_child_count() - 1).size_flags_vertical = Control.SIZE_EXPAND_FILL
	var h = UI.hb(18)
	h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(h)
	# ---- left: the hero and the four numbers
	var left = UI.vb(12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.55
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
	right.add_child(_owner_card())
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


func _hero_panel() -> Array:
	var p = UI.panel(Color(1, 1, 1, 0.06), 26, 32, 18)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(8)
	p.add_child(v)
	return [p, v]


func _head(v: VBoxContainer, tag: String, btn: Control = null):
	var hh = UI.hb(10)
	hh.add_child(MN.tag(tag, UI.GOLD, 18))
	hh.add_child(UI.sp())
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
	var hp = _hero_panel()
	var v = hp[1]
	var stage = f.stage if f.stage != "" else "League game %d" % f.round
	var ff = f
	var b = _slant_btn("Go to the match  ▸", UI.GOLD, func(): UI.main.root("match", {"fx": ff}), MN.DARK) if today \
		else _slant_btn("Pick the XI  ▸", UI.accent, func(): UI.main.root("squad", {"tab": 1}), UI.on_color(UI.accent))
	_head(v, ("Match day  ·  " if today else "Up next  ·  ") + stage, b)
	v.add_child(UI.sp())
	var row = UI.hb(18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var home = f.h == c.id
	var played = G.club_fixtures(c.id).any(func(x): return x.played)
	var pos_txt = func(cl): return ("%s in the table" % SN.ordinal(SN.position(cl.id))) if played else cl.city
	row.add_child(UI.badge(c, 104))
	var lv = UI.vb(-6)
	lv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.add_child(UI.lbl_fill(c.nick.to_upper(), 40, UI.TEXT, "xbold"))
	lv.add_child(UI.lbl_fill(("Home" if home else "Away") + "  ·  " + pos_txt.call(c), 16, UI.MUTED, "semi"))
	row.add_child(lv)
	row.add_child(MN.vs(38))
	var rv = UI.vb(-6)
	rv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var on = UI.lbl_fill(o.nick.to_upper(), 40, UI.TEXT, "xbold")
	on.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rv.add_child(on)
	var os = UI.lbl_fill(pos_txt.call(o), 16, UI.MUTED, "semi")
	os.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	rv.add_child(os)
	row.add_child(rv)
	row.add_child(UI.badge(o, 104))
	var ob = row.get_child(row.get_child_count() - 1)
	UI.tap(ob, func(): UI.main.open("clubview", {"cid": o.id}), true)
	v.add_child(row)
	v.add_child(UI.sp())
	var venue = s.clubs[f.h]
	var cd = G.conditions(f)
	var chips = UI.hb(6)
	var d = G.date(f.day)
	chips.add_child(MN.cond_chip("%s %d %s" % [["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.weekday], d.day, G.MONTHS[d.month - 1].substr(0, 3)]))
	chips.add_child(MN.cond_chip("Night" if cd.night else "Day"))
	chips.add_child(MN.cond_chip(venue.ground))
	chips.add_child(MN.cond_chip(W.PITCH_NAMES[venue.pitch] + (" pitch" if venue.pitch in ["flat", "balanced", "slow"] else ""), Color("86efac")))
	if cd.dew:
		chips.add_child(MN.cond_chip("Dew likely", Color("7dd3fc")))
	v.add_child(chips)
	var probs = G.check_selection(c)
	if not probs.is_empty():
		var wp = UI.panel(Color(UI.AMBER, 0.14), 10, 14, 4)
		wp.add_child(UI.lbl_fill(probs[0], 16, UI.AMBER, "semi"))
		UI.tap(wp, func(): UI.main.root("squad", {"tab": 1}))
		v.add_child(wp)
	return hp[0]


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
	v.add_child(UI.lbl(label.to_upper(), 15, UI.MUTED, "xbold"))
	v.add_child(MN.big(value, 42, col))
	v.add_child(UI.lbl_fill(sub, 14, UI.MUTED, "semi"))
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
			h.add_child(_tile("Last season", "NEW", UI.TEXT, "Your first season here"))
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


func _owner_card() -> Control:
	var s = G.s
	var c = G.uc()
	var u = s.user
	var p = UI.panel(MN.PANEL, 18, 26, 14)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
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
		gv.add_child(UI.lbl(SN.OWNER_NOTES.get(str(c.get("owner", "win")), ""), 14, UI.MUTED, "semi"))
	for x in goals:
		var gs = SN.goal_status(x)
		var gi = UI.vb(-4)
		gi.add_child(UI.wrap(x.text, 18, UI.TEXT, "semi"))
		gi.add_child(UI.lbl(str(gs[1]).to_upper(), 14, [UI.RED, UI.GREEN, UI.GOLD][gs[0]], "xbold"))
		gv.add_child(gi)
	row.add_child(gv)
	v.add_child(row)
	p.add_child(v)
	UI.tap(p, func(): UI.main.root("owner"))
	return p


func _table_card() -> Control:
	var lg = G.ul()
	var c = G.uc()
	var p = UI.panel(MN.PANEL, 18, 22, 12)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = 1.4
	var v = UI.vb(0)
	v.add_child(MN.tag(lg.name, UI.MUTED))
	var st = SN.standings(lg)
	for i in st.size():
		var cl = G.s.clubs[st[i]]
		var me = cl.id == c.id
		var r = UI.panel(Color(UI.accent, 0.3) if me else Color(0, 0, 0, 0), 8, 10, 1)
		var rh = UI.hb(10)
		var pl = UI.lbl(str(i + 1), 17, UI.GREEN if i < 4 else UI.MUTED, "xbold")
		pl.custom_minimum_size = Vector2(22, 0)
		rh.add_child(pl)
		rh.add_child(UI.badge(cl, 24))
		rh.add_child(UI.lbl_fill(cl.name, 17, UI.TEXT if me else UI.MUTED, "bold" if me else "semi"))
		rh.add_child(UI.lbl(str(lg.table[cl.id].pts), 18, UI.TEXT, "xbold"))
		r.add_child(rh)
		v.add_child(r)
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
