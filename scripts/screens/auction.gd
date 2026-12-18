extends "res://scripts/screens/screen.gd"
# The auction room. One lot at a time: the other franchises bid on their own; you raise with BID or let it go.
# "Going once, going twice" runs down when nobody raises. You can hand your paddle to the AI for the rest.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const AU = preload("res://scripts/auction.gd")
const SN = preload("res://scripts/season.gd")

var ticking := false
var calls := 0             # 0 open, 1 going once, 2 going twice, 3 sold
var r := RandomNumberGenerator.new()
var sold_note := ""
var tick_id := 0
var match_offer := false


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
	var lg = s.leagues[a.lg]
	var c = G.uc()
	var p = s.players[pid]
	var lot_txt = ("DAY TWO · " if a.get("round2", false) else "") + "LOT %d OF %d" % [a.i + 1, a.lots.size()]
	body.add_child(UI.topbar("%s auction" % lg.short, false, UI.chip(lot_txt, Color(UI.GOLD, 0.16), UI.GOLD, 16)))
	var h = panes()
	# ---- the lot
	var lp = pane(0, 8)
	h.add_child(lp[0])
	var v = lp[1]
	var top = UI.hb(14)
	top.add_child(UI.flag(p.nat, 60))
	var tv = UI.vb(-4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.lbl_fill("%s %s" % [p.fn, p.ln], 30, UI.TEXT, "xbold"))
	var sub = "%s · %d · %s" % [p.nat, G.age(p), W.STYLE_NAMES.get(p.style, "") if p.style != "" else W.bat_role(p)]
	if W.overseas(p, lg):
		sub += " · OVERSEAS"
	tv.add_child(UI.lbl_fill(sub, 16, UI.BLUE if W.overseas(p, lg) else UI.MUTED))
	top.add_child(tv)
	top.add_child(CW.role_chip(p, 18))
	top.add_child(CW.ovr_chip(p, 30))
	v.add_child(top)
	var keys = ["bp", "bs", "pw", "tm"] if p.role in ["BAT", "WK"] else (["bw", "vr", "dt", "fd"] if p.role == "BOWL" else ["bp", "pw", "bw", "dt"])
	var kr = UI.hb(8)
	var kn = CW.known(p)
	for kk in keys:
		kr.add_child(UI.stat_tile(W.ATTR_NAMES[kk], str(p.a[kk]) if kn else CW.range_text(p.a[kk], p), UI.ovr_color(p.a[kk]) if kn else UI.MUTED))
	var ac = int(p.get("academy", -1))
	if ac >= 0 and p.st.is_empty():
		var acl = "YOUR ACADEMY GRADUATE · true ratings shown" if ac == c.id else "%s academy graduate · ratings are a guess" % s.clubs[ac].short
		v.add_child(UI.lbl(acl, 16, UI.GREEN if ac == c.id else UI.MUTED, "semi"))
	v.add_child(kr)
	var tr = []
	for t in p.traits:
		tr.append(W.TRAITS[t][0])
	var last = p.st.get(s.year - 1, null)
	var line = ""
	if last != null and last.m > 0:
		line = "Last season: %d runs, %d wickets in %d games" % [last.r, last.wk, last.m]
	if not tr.is_empty() or line != "":
		v.add_child(UI.wrap(("  ·  ".join(tr) + ("   " if not tr.is_empty() else "") + line), 16, UI.MUTED))
	# the bidding
	var bp = UI.panel(UI.CARD2, 16, 16, 12, Color(UI.GOLD, 0.4))
	var bv = UI.vb(6)
	var row = UI.hb(14)
	var pv = UI.vb(-6)
	pv.add_child(UI.caps("Current bid" if a.leader >= 0 else "Base price", 14, UI.MUTED))
	pv.add_child(UI.lbl(G.money(a.price), 44, UI.GOLD, "xbold"))
	row.add_child(pv)
	row.add_child(UI.sp())
	if a.leader >= 0:
		var lc = s.clubs[a.leader]
		row.add_child(UI.badge(lc, 54))
		var lv = UI.vb(-4)
		lv.add_child(UI.lbl(lc.short, 24, UI.accent if lc.id == c.id else UI.TEXT, "xbold"))
		lv.add_child(UI.lbl("YOU LEAD" if lc.id == c.id else "leads", 14, UI.GREEN if lc.id == c.id else UI.MUTED))
		row.add_child(lv)
	else:
		row.add_child(UI.lbl("No bids yet", 18, UI.MUTED))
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
	var call = UI.lbl(["", "Going once…", "Going twice…", "SOLD"][min(calls, 3)], 20, UI.AMBER, "semi")
	bv.add_child(call)
	if sold_note != "":
		bv.add_child(UI.lbl(sold_note, 17, UI.GREEN))
	var br = UI.hb(10)
	var why = AU.can_buy(c, p)
	var np = AU.next_price()
	if why == "" and np > c.purse - AU.reserve(c):
		why = "Not enough in the purse"
	if match_offer:
		pass
	elif a.leader == c.id:
		var wb = UI.btn("You lead", func(): pass, "secondary", "", 62)
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.add_child(wb)
	elif why == "":
		var bb = UI.btn("Bid %s" % G.money(np), _bid, "gold", "hammer", 62)
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		br.add_child(bb)
	else:
		var nb = UI.panel(Color(1, 1, 1, 0.04), 16, 14, 8)
		nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nb.add_child(UI.wrap(why, 16, UI.MUTED))
		br.add_child(nb)
	if a.leader != c.id and not match_offer:
		var pb = UI.btn("Pass", _pass, "secondary", "", 62)
		pb.custom_minimum_size.x = 150
		br.add_child(pb)
	bv.add_child(br)
	bp.add_child(bv)
	v.add_child(bp)
	# ---- your franchise
	var rp = pane(340, 5)
	h.add_child(rp[0])
	var rv = rp[1]
	var ch = UI.hb(10)
	ch.add_child(UI.badge(c, 40))
	ch.add_child(UI.lbl_fill(c.name, 20, UI.TEXT, "semi"))
	rv.add_child(ch)
	rv.add_child(UI.kv("Purse", G.money(c.purse), UI.GREEN, 19))
	var cn = AU.counts(c)
	rv.add_child(UI.kv("Squad", "%d (min %d, max %d)" % [c.players.size(), G.SQUAD_MIN, G.SQUAD_MAX], UI.TEXT if c.players.size() >= G.SQUAD_MIN else UI.AMBER, 17))
	rv.add_child(UI.kv("Overseas", "%d of %d" % [cn.os, lg.overseas_squad], UI.TEXT, 17))
	var need = UI.hb(4)
	for kk in ["BAT", "WK", "AR", "PACE", "SPIN"]:
		var ok = cn[kk] >= AU.TARGET[kk]
		need.add_child(UI.chip("%s %d/%d" % [kk, cn[kk], AU.TARGET[kk]], Color(UI.GREEN if ok else UI.AMBER, 0.14), UI.GREEN if ok else UI.AMBER, 12))
	rv.add_child(need)
	rv.add_child(UI.caps("Coming up", 14, UI.accent))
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
		qr.add_child(UI.lbl_fill("%s %s" % [q.fn[0], q.ln], 16, UI.TEXT))
		qr.add_child(UI.lbl(W.role_label(q), 13, UI.MUTED, "cond"))
		qr.add_child(UI.lbl(str(W.ovr(q)), 15, UI.ovr_color(W.ovr(q)), "cond"))
		rv.add_child(qr)
	rv.add_child(UI.caps("Sold", 14, UI.accent))
	for t in a.log.slice(0, 6):
		rv.add_child(UI.lbl_fill(t, 14, UI.DIM))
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


func _start_ticks():
	if ticking:
		return
	ticking = true
	tick_id += 1
	_ticks(tick_id)


func _ticks(id: int):
	r.seed = G.s.seed + G.s.auction.i * 17 + calls
	while ticking and id == tick_id and is_inside_tree():
		await get_tree().create_timer(0.8).timeout
		if not ticking or id != tick_id or not is_inside_tree() or G.s.auction == null:
			return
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
