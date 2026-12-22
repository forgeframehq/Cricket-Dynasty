extends "res://scripts/screens/screen.gd"
# The auction room. One lot at a time: the other franchises bid on their own; you raise with BID or let it go.
# "Going once, going twice" runs down when nobody raises. You can hand your paddle to the AI for the rest.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const AU = preload("res://scripts/auction.gd")
const SN = preload("res://scripts/season.gd")
const MN = preload("res://scripts/mn.gd")
const PK = preload("res://scripts/perks.gd")

var ticking := false
var calls := 0             # 0 open, 1 going once, 2 going twice, 3 sold
var r := RandomNumberGenerator.new()
var sold_note := ""
var tick_id := 0
var match_offer := false
var room_rows := []        # the teams-in-the-room rows; the last ones give way when the lot panel runs out of room
var room_scroll: ScrollContainer = null
var room_fit := 5          # how many rows fitted last time, so a rebuild doesn't flash the extra rows
var lot_seen := -1
var skip_bids := true      # when skipping to a shortlisted player: your scouts bid on the lots in between


func build():
	var s = G.s
	var a = s.auction
	if a == null or a.lg != G.uc().lg:
		_not_live()
		return
	if a.done:
		_end()
		return
	var pid = AU.lot_pid()
	if pid < 0:
		_end()
		return
	if args.has("jump"):
		var jp = int(args.jump)
		args.erase("jump")
		if jp != pid and AU.lot_ahead(jp):
			_jump.call_deferred(jp)
	var lg = s.leagues[a.lg]
	var c = G.uc()
	var p = s.players[pid]
	var lot_txt = ("DAY TWO · " if a.get("round2", false) else "") + "LOT %d OF %d" % [a.i + 1, a.lots.size()]
	body.add_child(UI.topbar("%s auction" % lg.short, false, UI.chip(lot_txt, Color(UI.GOLD, 0.16), UI.GOLD, 16)))
	var h = panes()
	# ---- the lot
	var lp = UI.panel(MN.PANEL, 18, 26, 16)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(10)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var outer = UI.vb(10)
	var lsc = UI.scroll(v)
	lsc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(lsc)
	lp.add_child(outer)
	room_scroll = lsc
	lsc.resized.connect(_squeeze_later)
	_squeeze_later()
	h.add_child(lp)
	var top = UI.hb(18)
	top.add_child(MN.rating_block(p, 190, 104, 70))
	var tv = UI.vb(-4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nr = UI.hb(12)
	nr.add_child(UI.flag(p.nat, 44))
	nr.add_child(UI.lbl_fill(("%s %s" % [p.fn, p.ln]).to_upper(), 42, UI.TEXT, "xbold"))
	tv.add_child(nr)
	var sub = "%s  ·  %s" % [p.nat, MN.sub_line(p)]
	if W.overseas(p, lg):
		sub += "  ·  OVERSEAS"
	tv.add_child(UI.lbl_fill(sub.to_upper(), 17, UI.BLUE if W.overseas(p, lg) else UI.MUTED, "xbold"))
	var tr = []
	if G.is_short(pid):
		tr.append("★ On your shortlist")
	for t in p.traits:
		tr.append(W.TRAITS[t][0])
	if not tr.is_empty():
		var trr = UI.hb(6)
		for t in tr:
			var tp = UI.panel(Color(UI.GOLD, 0.16), 10, 12, 2)
			tp.add_child(UI.lbl(str(t).to_upper(), 15, UI.GOLD, "xbold"))
			trr.add_child(tp)
		tv.add_child(trr)
	top.add_child(tv)
	v.add_child(top)
	var ac = int(p.get("academy", -1))
	if ac >= 0 and p.st.is_empty():
		var acl = "Your academy graduate: true ratings shown" if ac == c.id else "%s academy graduate: ratings are a guess" % s.clubs[ac].short
		v.add_child(UI.lbl(acl.to_upper(), 16, UI.GREEN if ac == c.id else UI.MUTED, "xbold"))
	var kr = UI.hb(22)
	for st in MN.stats4(p):
		var kv = UI.vb(2)
		kv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var kh = UI.hb(6)
		kh.add_child(UI.lbl_fill(st[0], 16, UI.MUTED, "xbold"))
		var rr = CW.r_range(p, st[1])
		kh.add_child(MN.big(CW.r_text(p, st[1]), 24, W.band((rr.x + rr.y) * 0.5)))
		kv.add_child(kh)
		kv.add_child(MN.segbar(p, st[1], 120, 14, 20))
		kr.add_child(kv)
	v.add_child(kr)
	var last = p.st.get(s.year - 1, null)
	if last != null and last.m > 0:
		v.add_child(UI.lbl(("Last season: %d runs, %d wickets in %d games" % [last.r, last.wk, last.m]).to_upper(), 15, UI.MUTED, "xbold"))
	# the bidding
	var bp = UI.panel(Color(0, 0, 0, 0.4), 18, 24, 12, Color(UI.GOLD, 0.5))
	var bv = UI.vb(8)
	var row = UI.hb(18)
	var pv = UI.vb(-10)
	pv.add_child(UI.lbl("CURRENT BID" if a.leader >= 0 else "BASE PRICE", 15, UI.MUTED, "xbold"))
	pv.add_child(MN.big(G.money(a.price), 66, UI.GOLD))
	row.add_child(pv)
	# the scouts' value beside the bid: bargain, fair or overpaying
	var sv = G.scout_value(p, lg)
	var vv = UI.vb(2)
	vv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vv.add_child(UI.lbl("SCOUTS' VALUE", 15, UI.MUTED, "xbold"))
	vv.add_child(UI.lbl(G.money_range(sv.x, sv.y), 24, UI.TEXT, "bold"))
	var verdict = ["BARGAIN", UI.GREEN] if a.price < sv.x else (["FAIR PRICE", UI.AMBER] if a.price <= sv.y else ["OVERPAYING", UI.RED])
	vv.add_child(UI.chip(verdict[0], Color(verdict[1], 0.18), verdict[1], 14))
	row.add_child(vv)
	var call0 = ["", "GOING ONCE…", "GOING TWICE…", "SOLD"][min(calls, 3)]
	if call0 != "":
		pv.add_child(MN.big(call0, 26, UI.AMBER if calls < 3 else UI.BALL))
	row.add_child(UI.sp())
	if a.leader >= 0:
		var lc = s.clubs[a.leader]
		var lb = UI.badge(lc, 72)
		lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(lb)
		var lv = UI.vb(-6)
		lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lv.custom_minimum_size = Vector2(200, 0)
		var ln = UI.lbl(lc.name.to_upper(), 28, UI.accent if lc.id == c.id else UI.TEXT, "xbold")
		ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lv.add_child(ln)
		lv.add_child(UI.lbl("YOU LEAD" if lc.id == c.id else "LEADS", 15, UI.GREEN if lc.id == c.id else UI.MUTED, "xbold"))
		row.add_child(lv)
	else:
		var nl = UI.lbl("NO BIDS YET", 20, UI.MUTED, "xbold")
		nl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(nl)
	bv.add_child(row)
	if match_offer:
		var mp = UI.panel(Color(UI.GREEN, 0.12), 12, 12, 10, Color(UI.GREEN, 0.5))
		var mv = UI.vb(6)
		mv.add_child(UI.wrap("Academy match card: %s want him for %s. Match the bid and he is yours? You have one card per auction." % [s.clubs[a.leader].short, G.money(a.price)], 18, UI.GREEN))
		var mr = UI.hb(8)
		var yb = UI.btn("Match %s" % G.money(a.price), func():
			AU.use_match()
			match_offer = false
			_sell(), "gold", "", 54)
		yb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mr.add_child(yb)
		var nb2 = UI.btn("Let him go", func():
			match_offer = false
			_sell(), "secondary", "", 54)
		nb2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mr.add_child(nb2)
		mv.add_child(mr)
		mp.add_child(mv)
		bv.add_child(mp)
	if sold_note != "":
		bv.add_child(UI.lbl(sold_note, 17, UI.GREEN))
	bv.add_child(_room(c))
	var br = UI.hb(10)
	var why = AU.can_buy(c, p)
	var np = AU.next_price()
	if why == "" and np > c.purse - AU.reserve(c):
		why = "Not enough in the purse"
	if match_offer:
		pass
	elif a.leader == c.id:
		var wb = UI.btn("You lead", func(): pass, "secondary", "", 66)
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.add_child(wb)
	elif why == "":
		var bb = UI.btn("Bid %s" % G.money(np), _bid, "gold", "hammer", 66)
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.add_child(bb)
	else:
		var nb = UI.panel(Color(1, 1, 1, 0.04), 16, 14, 8)
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.add_child(UI.wrap(why, 16, UI.MUTED))
		br.add_child(nb)
	if a.leader != c.id and not match_offer:
		var pb = UI.btn("Pass", _pass, "secondary", "", 66)
		pb.custom_minimum_size.x = 170
		br.add_child(pb)
	bp.add_child(bv)
	v.add_child(bp)
	outer.add_child(br)      # BID and PASS stay on screen; the rest scrolls above them
	# ---- your franchise
	var rp = pane(360, 6)
	h.add_child(rp[0])
	var rv = rp[1]
	rv.add_child(MN.tag("Your auction", UI.GOLD, 18))
	var cn = AU.counts(c)
	var fr = UI.hb(18)
	fr.add_child(MN.fact("Purse", G.money(c.purse), UI.GOLD, 34))
	fr.add_child(MN.fact("Squad", "%d" % c.players.size(), UI.TEXT if c.players.size() >= G.SQUAD_MIN else UI.AMBER, 34))
	fr.add_child(MN.fact("Overseas", "%d/%d" % [cn.os, lg.overseas_squad], UI.TEXT, 34))
	rv.add_child(fr)
	# the role chips wrap onto a second line when the text is big
	var need = HFlowContainer.new()
	need.add_theme_constant_override("h_separation", 4)
	need.add_theme_constant_override("v_separation", 4)
	for kk in ["BAT", "WK", "AR", "PACE", "SPIN"]:
		var ok = cn[kk] >= AU.TARGET[kk]
		need.add_child(UI.chip("%s %d/%d" % [kk, cn[kk], AU.TARGET[kk]], Color(UI.GREEN if ok else UI.AMBER, 0.16), UI.GREEN if ok else UI.AMBER, 14))
	rv.add_child(need)
	# the shortlist: skip straight to the next starred player (Sudhi: no sitting through 219 lots)
	rv.add_child(MN.tag("Your shortlist", UI.GOLD, 16))
	var nxt = AU.next_short()
	var stars = G.shortlist().filter(func(id): return s.players[id].club == -1 and id in a.lots.slice(a.i + 1))
	if nxt >= 0:
		var np2 = s.players[a.lots[nxt]]
		rv.add_child(UI.btn("Skip to next ★", _skip, "gold", "fast-forward", 56))
		rv.add_child(UI.wrap("%s comes up at lot %d. On the lots before him:" % [G.pname(np2), nxt + 1], 15, UI.MUTED))
		rv.add_child(UI.seg(["Scouts bid", "Sit them out"], 0 if skip_bids else 1, func(i):
			skip_bids = i == 0
			refresh(), 14, 6))
	elif G.shortlist().is_empty():
		rv.add_child(UI.wrap("Star players in the Auction Pool or on their page to shortlist them. Then skip straight to them here.", 15, UI.MUTED))
	else:
		rv.add_child(UI.wrap("No shortlisted players left in the lots.", 15, UI.MUTED))
	for id in stars.slice(0, 4):
		var q = s.players[id]
		var qr = UI.hb(6)
		qr.add_child(UI.lbl("★", 16, UI.GOLD, "xbold"))
		qr.add_child(UI.flag(q.nat, 20))
		qr.add_child(UI.fit(UI.lbl_fill("%s %s" % [q.fn[0], q.ln], 17, UI.TEXT, "semi"), 0.75))
		qr.add_child(UI.lbl("Lot %d" % (a.lots.find(id) + 1), 15, UI.MUTED, "semi"))
		rv.add_child(qr)
	rv.add_child(MN.tag("Coming up", UI.MUTED, 16))
	var shown = 0
	for j in range(a.i + 1, a.lots.size()):
		if shown >= 4:
			break
		var q = s.players[a.lots[j]]
		if q.club != -1:
			continue
		shown += 1
		var qr = UI.hb(6)
		qr.add_child(UI.flag(q.nat, 20))
		qr.add_child(UI.fit(UI.lbl_fill(("★ " if G.is_short(q.id) else "") + "%s %s" % [q.fn[0], q.ln], 18, UI.GOLD if G.is_short(q.id) else UI.TEXT, "semi"), 0.75))
		qr.add_child(UI.lbl(W.role_label(q), 15, MN.role_col(q), "xbold"))
		qr.add_child(UI.lbl(str(W.ovr(q)) if CW.known(q) else CW.range_text(W.ovr(q), q), 17, UI.TEXT, "xbold"))
		rv.add_child(qr)
	rv.add_child(MN.tag("Sold", UI.MUTED, 16))
	for t in a.log.slice(0, 3):
		rv.add_child(UI.lbl_fill(t, 15, UI.MUTED))
	rv.add_child(UI.sp(0, 4))
	rv.add_child(UI.btn("Let the AI bid for me", func(): UI.confirm("Hand over the paddle?", "Your scouts bid for the rest of the auction for you, aiming for a balanced squad.", "Hand over", func():
		ticking = false
		AU.sim_rest(true)
		refresh()), "secondary", "", 48))
	rv.add_child(UI.btn("I'm done buying", func(): UI.confirm("Stop buying?", "The rest of the lots are sold without you. If your squad is under %d you get the cheapest players left at the base price." % G.SQUAD_MIN, "Finish", func():
		ticking = false
		AU.sim_rest(false)
		refresh()), "ghost", "", 44))
	if not match_offer:
		_start_ticks()


func _not_live():
	var lg = G.ul()
	body.add_child(UI.topbar("Auction"))
	var h = panes()
	var pv = pane()
	h.add_child(pv[0])
	var v = pv[1]
	if lg.auction_done:
		v.add_child(UI.lbl("The %s auction for %d is over." % [lg.short, G.s.year], 24, UI.TEXT, "semi"))
	else:
		v.add_child(UI.lbl("%s auction: %s" % [lg.name, G.fmt_date(SN.auction_day(lg), true)], 24, UI.TEXT, "semi"))
		v.add_child(UI.wrap("Decide which players to keep before then on the Contracts screen. Everyone else goes into the auction pool.", 18, UI.MUTED))
		v.add_child(UI.btn("Contracts", func(): UI.main.root("retain"), "secondary", "", 50))
	v.add_child(UI.btn("Auction pool", func(): UI.main.root("search", {"list": "pool"}), "secondary", "", 50))


func _end():
	ticking = false
	AU.finish()
	G.autosave()
	UI.sfx("applause", -10.0)
	UI.main.root("squad", {"tab": 0})
	UI.toast("Auction over: %d players in the squad" % G.uc().players.size(), UI.GREEN)


func _room(c: Dictionary) -> Control:
	# who is in the room for this lot: each interested franchise (crest, full name, purse and overseas places left, in
	# or out) beside the last bids
	var s = G.s
	var a = s.auction
	var lg = s.leagues[a.lg]
	var hb = UI.hb(18)
	var tv = UI.vb(4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_stretch_ratio = 1.6
	var th = UI.hb(8)
	th.add_child(MN.tag("Teams interested", UI.MUTED, 15))
	var tgap = Control.new()
	tgap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(tgap)
	# Auction Insider perk (opt-in advert): how high each team will go on this lot
	var ik = "%d_%d" % [int(s.year), int(a.i)]
	var iused = PK.why_not("insider", ik) == "Already used"
	var ich = UI.chip(("▶ " if not PK.has_pass() and not iused else "") + "INSIDER", Color(UI.GOLD, 0.16), UI.GOLD, 12)
	UI.tap(ich, func():
		if PK.why_not("insider", ik) == "Already used":
			PK.insider_sheet()
		else:
			PK.watch("insider", ik, PK.insider_sheet), true)
	th.add_child(ich)
	tv.add_child(th)
	var ids = a.max.keys()
	var bids = a.get("bids", [])
	var last_bid = {}
	for b in bids:
		if not b[0] in ids:
			ids.append(b[0])
		if not last_bid.has(b[0]):
			last_bid[b[0]] = b[1]      # bids are newest first
	if a.leader >= 0 and not a.leader in ids:
		ids.append(a.leader)
	var live = AU.still_in()
	# the leader first, then teams still in by their last bid, then the ones who dropped out
	ids.sort_custom(func(x, y):
		var kx = (2 if x == a.leader else 0) + (1 if x in live else 0)
		var ky = (2 if y == a.leader else 0) + (1 if y in live else 0)
		if kx != ky:
			return kx > ky
		return last_bid.get(x, 0) > last_bid.get(y, 0))
	if ids.is_empty():
		tv.add_child(UI.lbl("Nobody has raised a paddle yet. Opens at %s" % G.money(a.base), 16, UI.MUTED))
	room_rows = []
	for cid in ids.slice(0, 5):
		var k = s.clubs[cid]
		var on = cid in live
		var row = UI.hb(8)
		row.add_child(UI.badge(k, 26))
		row.add_child(UI.fit(UI.lbl_fill(k.name, 17, (UI.accent if k.id == c.id else UI.TEXT) if on else UI.DIM, "semi"), 0.75))
		var cnt = AU.counts(k)
		var info = UI.lbl("%s  ·  OS %d" % [G.money(k.purse), max(0, lg.overseas_squad - cnt.os)], 15, UI.MUTED if on else UI.DIM)
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(info)
		# the team's last bid on this lot, so no separate bids list is needed
		var bl = UI.lbl(G.money(last_bid[cid]) if last_bid.has(cid) else "–", 17, UI.GOLD if cid == a.leader else UI.MUTED, "semi")
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bl.custom_minimum_size.x = 104
		row.add_child(bl)
		var st = UI.chip("IN" if on else "OUT", Color(UI.GREEN if on else UI.DIM, 0.16), UI.GREEN if on else UI.DIM, 12, 44)
		row.add_child(st)
		row.visible = room_rows.size() < max(1, room_fit)
		tv.add_child(row)
		room_rows.append(row)
	hb.add_child(tv)
	return hb


func _squeeze_later():
	# wrapped labels only know their height once the panel has its width: measure a couple of frames later
	await get_tree().process_frame
	await get_tree().process_frame
	if is_inside_tree():
		_squeeze_room()


func _squeeze_room():
	# Sudhi's phone (2026-12-22): the room list ran under the BID button. Rows at the bottom (teams already out first)
	# hide one at a time until the lot fits without scrolling; the leader's row always stays.
	if room_scroll == null or not is_instance_valid(room_scroll) or room_scroll.get_child_count() == 0:
		return
	var inner = room_scroll.get_child(0) as Control
	for rw in room_rows:
		if is_instance_valid(rw):
			rw.visible = true
	var avail = room_scroll.size.y
	if avail <= 0:
		return
	room_fit = room_rows.size()
	for i in range(room_rows.size() - 1, 0, -1):
		if inner.get_combined_minimum_size().y <= avail:
			break
		if is_instance_valid(room_rows[i]):
			room_rows[i].visible = false
			room_fit = i


func _jump(pid: int):
	# from the pool's "Bid for this player": settle the lots before him, then stop on his lot
	var s = G.s
	var a = s.auction
	if AU.lot_pid() == pid or not AU.lot_ahead(pid):
		return
	var j = a.lots.find(pid, a.i)
	var n = (j - a.i) if j >= 0 else (a.lots.size() - a.i)
	var p = s.players[pid]
	ticking = false
	UI.sheet("Bid for %s" % G.pname(p), func(v):
		v.add_child(UI.wrap(("%s comes up at lot %d, %d lots from now." % [G.pfull(p), j + 1, n]) if j >= 0 else ("%s went unsold and comes back on day two." % G.pfull(p)), 18, UI.TEXT))
		v.add_child(UI.wrap("On the lots before him:", 16, UI.MUTED))
		var b1 = UI.btn("My scouts bid for me", func():
			UI.close_sheet()
			skip_bids = true
			_skip(pid), "gold", "", 56)
		v.add_child(b1)
		var b2 = UI.btn("Sit them out", func():
			UI.close_sheet()
			skip_bids = false
			_skip(pid), "secondary", "", 56)
		v.add_child(b2)
		v.add_child(UI.btn("Stay on this lot", func():
			UI.close_sheet()
			_start_ticks(), "ghost", "", 48)))


func _skip(target := -1):
	ticking = false
	match_offer = false
	var before = G.uc().players.size()
	var res = AU.skip_to_short(skip_bids, target)
	calls = 0
	sold_note = ""
	var s = G.s
	var mine = res.filter(func(e): return e[1] == G.uc().id)
	var sold = res.filter(func(e): return e[1] >= 0)
	UI.sheet("Skipped %d lots" % res.size(), func(v):
		v.add_child(UI.wrap("%d sold, %d unsold. %s" % [sold.size(), res.size() - sold.size(),
			("Your scouts bought %d." % mine.size()) if skip_bids else "You sat those out."], 18, UI.MUTED))
		for e in res.slice(0, 40):
			var p = s.players[e[0]]
			var row = UI.hb(10)
			row.add_child(UI.flag(p.nat, 24))
			row.add_child(UI.fit(UI.lbl_fill(G.pname(p), 18, UI.TEXT, "semi"), 0.75))
			if e[1] >= 0:
				var k = s.clubs[e[1]]
				row.add_child(UI.badge(k, 24))
				row.add_child(UI.lbl("%s  %s" % [k.short, G.money(e[2])], 17, UI.accent if k.id == G.uc().id else UI.MUTED, "semi"))
			else:
				row.add_child(UI.lbl("Unsold", 17, UI.DIM))
			v.add_child(row)
		if res.size() > 40:
			v.add_child(UI.lbl("…and %d more" % (res.size() - 40), 16, UI.MUTED))
		v.add_child(UI.btn("Back to the auction", UI.close_sheet, "primary", "", 56)))
	refresh()


func _bid():
	var err = AU.user_bid()
	if err != "":
		UI.toast(err, UI.RED)
		return
	UI.sfx("click", -8.0)
	calls = 0
	refresh()


func _pass():
	ticking = false
	var a = G.s.auction
	# the others settle it between them
	while AU.ai_step(r):
		pass
	if AU.can_match():
		match_offer = true
		refresh()
		return
	_sell()


func _sell():
	var a = G.s.auction
	var pid = AU.lot_pid()
	var p = G.s.players[pid]
	AU.close_lot()
	if a.leader >= 0:
		sold_note = "%s sold to %s for %s" % [G.pname(p), G.s.clubs[a.leader].short, G.money(a.price)]
		if a.leader == G.uc().id:
			UI.sfx("cash", -8.0)
			UI.toast("%s is yours for %s" % [G.pname(p), G.money(a.price)], UI.GREEN)
	else:
		sold_note = "%s unsold" % G.pname(p)
	calls = 0
	AU.next_lot()
	refresh()
	UI.main.show_papers()


func _start_ticks():
	if ticking:
		return
	ticking = true
	tick_id += 1
	_ticks(tick_id)


func _ticks(id: int):
	r.seed = G.s.seed + G.s.auction.i * 17 + calls
	while ticking and id == tick_id and is_inside_tree():
		# a new lot waits a moment before anyone bids, and the hammer counts down slower than the bidding, so
		# there is time to bid (Sudhi 2026-12-22: "the lot skips, we miss out")
		var wait = 0.8 if calls == 0 else 1.5
		if lot_seen != G.s.auction.i:
			lot_seen = G.s.auction.i
			wait = 2.2
		await get_tree().create_timer(wait).timeout
		if not ticking or id != tick_id or not is_inside_tree() or G.s.auction == null:
			return
		# the bidding waits while a perk advert or a sheet (e.g. the Auction Insider) is open
		if UI.has_meta("ad_open") or (UI.main != null and UI.main.sheet_node != null and is_instance_valid(UI.main.sheet_node)):
			continue
		if AU.ai_step(r):
			calls = 0
		else:
			calls += 1
			if calls >= 3:
				ticking = false
				if AU.can_match():
					match_offer = true
					refresh()
					return
				_sell()
				return
		ticking = false
		refresh()
		return


func _exit_tree():
	ticking = false
