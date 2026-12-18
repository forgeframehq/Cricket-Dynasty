extends "res://scripts/screens/screen.gd"
# Home: the next match, the points table, the owner, the latest messages and who is in form.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const SN = preload("res://scripts/season.gd")


func build():
	body.add_child(UI.clubbar())
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	var h = panes()
	# ---- left: what is next
	var lp = pane(400)
	h.add_child(lp[0])
	var v = lp[1]
	if s.auction != null and s.auction.lg == c.lg:
		v.add_child(_auction_card(true))
	var f = G.next_user_fixture()
	var pre_auction = not lg.auction_done and s.auction == null
	if pre_auction:
		v.add_child(_auction_card(false))
	if f != null:
		v.add_child(_next_match(f))
	elif not pre_auction:
		v.add_child(UI.caps("No match scheduled", 18, UI.MUTED))
	var probs = G.check_selection(c)
	if not probs.is_empty() and f != null:
		var wp = UI.panel(Color(UI.AMBER, 0.12), 12, 12, 8, Color(UI.AMBER, 0.4))
		var wv = UI.vb(2)
		for p in probs.slice(0, 2):
			wv.add_child(UI.wrap(p, 16, UI.AMBER))
		wp.add_child(wv)
		UI.tap(wp, func(): UI.main.root("squad", {"tab": 1}))
		v.add_child(wp)
	var grads = s.pool.filter(func(pid): return s.players[pid].get("academy", -1) == c.id)
	if not grads.is_empty() and not lg.auction_done:
		var pp = UI.panel(Color(UI.GREEN, 0.1), 12, 12, 8, Color(UI.GREEN, 0.35))
		pp.add_child(UI.wrap("%d academy graduate%s going into the auction. You have one academy match card." % [grads.size(), "" if grads.size() == 1 else "s"], 17, UI.GREEN))
		UI.tap(pp, func(): UI.main.root("club", {"tab": 1}))
		v.add_child(pp)
	# recent results
	var played = G.club_fixtures(c.id).filter(func(x): return x.played)
	if not played.is_empty():
		v.add_child(UI.section("Recent"))
		for x in played.slice(max(0, played.size() - 3)):
			v.add_child(CW.fx_row(x, c.id))
	# ---- middle: the table
	var mp = pane(420, 4)
	h.add_child(mp[0])
	var m = mp[1]
	var mh = UI.section(lg.name)
	m.add_child(mh)
	CW.table_rows(m, lg, true)
	m.add_child(UI.sp(0, 4))
	m.add_child(UI.wrap("Top four reach the playoffs. Ties on points split by net run rate.", 14, UI.DIM))
	# ---- right: owner, inbox, form
	var rp = pane(0, 8)
	h.add_child(rp[0])
	var r = rp[1]
	var u = s.user
	var ob = UI.panel(Color(1, 1, 1, 0.03), 12, 12, 10, UI.LINE)
	var ov = UI.vb(4)
	ov.add_child(UI.caps("The owner", 16, UI.accent))
	var goals = u.get("goals", [])
	if goals.is_empty():
		ov.add_child(UI.lbl_fill("Goals set on 1 March", 19, UI.MUTED, "semi"))
	for x in goals:
		var gs = SN.goal_status(x)
		var gr = UI.hb(6)
		gr.add_child(UI.lbl_fill(x.text, 17, UI.TEXT, "semi"))
		gr.add_child(UI.lbl(gs[1], 14, [UI.RED, UI.GREEN, UI.GOLD][gs[0]], "cond"))
		ov.add_child(gr)
	var cr = UI.hb(8)
	cr.add_child(UI.lbl("Confidence", 15, UI.MUTED))
	var bar = UI.bar(u.conf / 100.0, UI.cond_color(u.conf))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cr.add_child(bar)
	cr.add_child(UI.lbl("%d%%" % int(u.conf), 15, UI.TEXT, "cond"))
	ov.add_child(cr)
	ob.add_child(ov)
	UI.tap(ob, func(): UI.main.root("owner"))
	r.add_child(ob)
	r.add_child(UI.section("Inbox", "%d unread" % G.unread() if G.unread() > 0 else ""))
	for msg in s.inbox.slice(0, 4):
		var mr = UI.panel(Color(1, 1, 1, 0.03), 10, 10, 6, UI.LINE)
		var mh2 = UI.hb(8)
		if not msg.read:
			var dot = UI.panel(UI.accent, 4, 0, 0)
			dot.custom_minimum_size = Vector2(8, 8)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			mh2.add_child(dot)
		mh2.add_child(UI.lbl_fill(msg.title, 17, UI.TEXT if not msg.read else UI.MUTED, "semi" if not msg.read else "body"))
		mh2.add_child(UI.lbl(G.short_date(msg.day), 14, UI.DIM, "cond"))
		mr.add_child(mh2)
		var mid = msg.id
		UI.tap(mr, func(): UI.main.root("inbox", {"open": mid}))
		r.add_child(mr)
	# in form
	var ps = c.players.map(func(pid): return s.players[pid])
	ps.sort_custom(func(a, b): return a.form > b.form)
	r.add_child(UI.section("In form"))
	for p in ps.slice(0, 3):
		var st = p.st.get(s.year, null)
		var line = ""
		if st != null and st.m > 0:
			line = "%d runs, %d wkts" % [st.r, st.wk]
		r.add_child(CW.prow(p, func(): CW.open_player(p.id), [line] if line != "" else []))


func _next_match(f: Dictionary) -> Control:
	var s = G.s
	var c = G.uc()
	var o = s.clubs[CW.opp(f, c.id)]
	var today = f.day == s.day
	var p = UI.panel(Color(UI.accent, 0.12) if today else UI.CARD2, 16, 16, 14, Color(UI.accent, 0.5) if today else UI.LINE)
	var v = UI.vb(8)
	v.add_child(UI.caps(("MATCH DAY · " if today else "Next match · ") + (f.stage if f.stage != "" else "League game %d" % f.round), 15, UI.accent))
	var h = UI.hb(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(UI.badge(c, 60))
	var vs = UI.lbl("v", 26, UI.MUTED, "disp")
	h.add_child(vs)
	h.add_child(UI.badge(o, 60))
	v.add_child(h)
	var nm = UI.lbl(o.name, 24, UI.TEXT, "xbold")
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	var info = UI.lbl("%s · %s · %s in the table" % [G.fmt_date(f.day), "Home" if f.h == c.id else "Away", SN.ordinal(SN.position(o.id))], 15, UI.MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(info)
	var venue = s.clubs[f.h]
	var vl = UI.lbl("%s · %s pitch" % [venue.ground, W.PITCH_NAMES[venue.pitch].to_lower()], 15, UI.DIM)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(vl)
	if today:
		var ff = f
		v.add_child(UI.btn("Go to the match", func(): UI.main.root("match", {"fx": ff}), "primary", "play", 56))
	else:
		v.add_child(UI.btn("Pick the XI", func(): UI.main.root("squad", {"tab": 1}), "secondary", "", 50))
	p.add_child(v)
	return p


func _auction_card(live: bool) -> Control:
	var c = G.uc()
	var lg = G.ul()
	var p = UI.panel(Color(UI.GOLD, 0.12), 16, 16, 12, Color(UI.GOLD, 0.45))
	var v = UI.vb(4)
	v.add_child(UI.caps("Auction is live" if live else "%s auction" % lg.short, 15, UI.GOLD))
	v.add_child(UI.lbl_fill("On now" if live else G.fmt_date(SN.auction_day(lg)), 22, UI.TEXT, "semi"))
	v.add_child(UI.kv("Purse", G.money(c.purse), UI.GREEN, 17))
	v.add_child(UI.kv("Squad", "%d (need %d to %d)" % [c.players.size(), G.SQUAD_MIN, G.SQUAD_MAX], UI.TEXT, 17))
	if live:
		v.add_child(UI.btn("Enter the auction room", func(): UI.main.root("auction"), "gold", "hammer", 52))
	p.add_child(v)
	UI.tap(p, func(): UI.main.root("auction" if live else "retain"))
	return p


static func todo_count() -> int:
	if G.s == null:
		return 0
	var n = G.unread()
	if G.next_user_fixture() != null and not G.check_selection(G.uc()).is_empty():
		n += 1
	return min(n, 9)
