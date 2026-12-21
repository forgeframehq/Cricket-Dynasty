extends "res://scripts/screens/screen.gd"
# The mid-season trade window: pick players from another franchise of your league, offer players and money,
# and see straight away whether they would say yes.

const CW = preload("res://scripts/cw.gd")
const TR = preload("res://scripts/trades.gd")
const PK = preload("res://scripts/perks.gd")

var other := -1
var want := []
var give := []
var cash := 0


func build():
	var s = G.s
	var lg = G.ul()
	var me = G.uc()
	if other < 0 or s.clubs[other].lg != me.lg or other == me.id:
		for cid in lg.clubs:
			if cid != me.id:
				other = cid
				break
	var oc = s.clubs[other]
	var pick = UI.chip(oc.name + "  ▾", Color(1, 1, 1, 0.06), UI.TEXT, 16)
	UI.tap(pick, _pick_club, true)
	body.add_child(UI.topbar("Trade window  ·  " + TR.status_line(), true, pick))
	var h = panes()
	var lp = pane(0, 0)
	h.add_child(lp[0])
	var v = lp[1]
	v.add_child(UI.wrap("Tap a player to ask for them. Their two best players cost extra.", 15, UI.DIM))
	var keep = TR.untouchable(oc)
	var ids = oc.players.duplicate()
	ids.sort_custom(func(a, b): return G.ovr(s.players[a]) > G.ovr(s.players[b]))
	for pid in ids:
		var p = s.players[pid]
		var id = pid
		var tag = UI.lbl("Key player" if pid in keep else G.money(p.price), 15, UI.GOLD if pid in keep else UI.MUTED, "cond")
		v.add_child(CW.ledger_row(p, func():
			if id in want:
				want.erase(id)
			else:
				want.append(id)
			refresh(), [[tag, 110]], pid in want))
	# the deal, always in view
	var dp = UI.panel(Color(1, 1, 1, 0.045), 18, 18, 12)
	dp.custom_minimum_size = Vector2(380, 0)
	dp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var d = UI.vb(6)
	dp.add_child(d)
	h.add_child(dp)
	d.add_child(UI.caps("You get", 14, UI.accent))
	if want.is_empty():
		d.add_child(UI.lbl("Nobody yet", 16, UI.DIM))
	for pid in want:
		d.add_child(_chip_row(pid, want))
	d.add_child(UI.sp(0, 2))
	var gh = UI.hb(8)
	var gl = UI.caps("You give", 14, UI.accent)
	gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gh.add_child(gl)
	var add = UI.chip("+ Add player", Color(1, 1, 1, 0.08), UI.TEXT, 15)
	UI.tap(add, _pick_own, true)
	gh.add_child(add)
	d.add_child(gh)
	if give.is_empty():
		d.add_child(UI.lbl("Nobody yet", 16, UI.DIM))
	for pid in give:
		d.add_child(_chip_row(pid, give))
	d.add_child(UI.sp(0, 2))
	var step = maxi(10000, int(lg.purse / 40.0 / 10000.0) * 10000)
	var mr = UI.hb(8)
	var ml = UI.caps("Money", 14, UI.accent)
	ml.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mr.add_child(ml)
	var minus = UI.chip("−", Color(1, 1, 1, 0.08), UI.TEXT, 20, 44)
	UI.tap(minus, func():
		cash -= step
		refresh(), true)
	mr.add_child(minus)
	var mt = UI.lbl(("You pay " if cash > 0 else ("They pay " if cash < 0 else "None ")) + (G.money(absi(cash)) if cash != 0 else ""), 16, UI.TEXT, "semi")
	mt.custom_minimum_size = Vector2(150, 0)
	mt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mr.add_child(mt)
	var plus = UI.chip("+", Color(1, 1, 1, 0.08), UI.TEXT, 20, 44)
	UI.tap(plus, func():
		cash += step
		refresh(), true)
	mr.add_child(plus)
	d.add_child(mr)
	d.add_child(UI.lbl("Purse %s  ·  squad %d / %d" % [G.money(me.purse), me.players.size(), G.SQUAD_MAX], 14, UI.MUTED))
	var sp = UI.sp()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.add_child(sp)
	var ev = TR.evaluate(oc, give, want, cash)
	d.add_child(UI.wrap(ev[1], 16, UI.GREEN if ev[0] else UI.AMBER))
	var go = UI.btn("Make the trade", func():
		var e2 = TR.evaluate(oc, give, want, cash)
		if not e2[0]:
			UI.toast(e2[1], UI.AMBER)
			return
		TR.make(oc, give, want, cash)
		want = []
		give = []
		cash = 0
		UI.toast("Trade done", UI.GREEN)
		refresh(), "gold" if ev[0] else "secondary", "arrow-left-right", 54)
	d.add_child(go)
	# Second Opinion perk (opt-in advert): when only the price is in the way, ask again at fair value
	if not ev[0] and TR.evaluate(oc, give, want, cash, true)[0]:
		var dk = "%d_%d_%s_%s_%d" % [int(G.s.day), int(oc.id), str(give), str(want), cash]
		d.add_child(PK.button("second", dk, func():
			var e3 = TR.evaluate(oc, give, want, cash, true)
			if not e3[0]:
				UI.toast(e3[1], UI.AMBER)
				return
			TR.make(oc, give, want, cash)
			want = []
			give = []
			cash = 0
			UI.toast("%s said yes on a second look" % oc.name, UI.GREEN)
			refresh(), "%s would take this at fair value" % oc.name))


func _chip_row(pid: int, arr: Array) -> Control:
	var p = G.s.players[pid]
	var r = UI.hb(8)
	r.add_child(UI.flag(p.nat, 22))
	var nl = UI.lbl_fill(G.pname(p), 16, UI.TEXT, "semi")
	UI.fit(nl, 0.6)
	r.add_child(nl)
	r.add_child(UI.lbl("%d" % G.ovr(p), 16, UI.GOLD, "xbold"))
	var x = UI.icon("x", 22, UI.MUTED)
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var xb = UI.panel(Color(1, 1, 1, 0.06), 8, 6, 2)
	xb.add_child(x)
	UI.tap(xb, func():
		arr.erase(pid)
		refresh(), true)
	r.add_child(xb)
	return r


func _pick_club():
	var s = G.s
	var me = G.uc()
	UI.sheet("Trade with", func(v):
		var g = GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 8)
		g.add_theme_constant_override("v_separation", 8)
		for cid in G.ul().clubs:
			if cid == me.id:
				continue
			var c = s.clubs[cid]
			var row = UI.panel(Color(1, 1, 1, 0.05), 10, 12, 8, UI.LINE)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var rh = UI.hb(10)
			rh.add_child(UI.badge(c, 30))
			rh.add_child(UI.lbl_fill(c.name, 18, UI.TEXT, "semi"))
			row.add_child(rh)
			var id = cid
			UI.tap(row, func():
				UI.close_sheet()
				if id != other:
					want = []
				other = id
				refresh())
			g.add_child(row)
		v.add_child(g))


func _pick_own():
	var s = G.s
	var me = G.uc()
	UI.sheet("Offer a player", func(v):
		var ids = me.players.duplicate()
		ids.sort_custom(func(a, b): return G.ovr(s.players[a]) > G.ovr(s.players[b]))
		for pid in ids:
			if pid in give:
				continue
			var id = pid
			v.add_child(CW.ledger_row(s.players[pid], func():
				UI.close_sheet()
				give.append(id)
				refresh(), [[UI.lbl(G.money(s.players[pid].price), 15, UI.MUTED, "cond"), 110]])))
