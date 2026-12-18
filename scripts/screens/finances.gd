extends "res://scripts/screens/screen.gd"
# Money: the bank balance, this season's income and spending, the auction purse.

const MN = preload("res://scripts/mn.gd")


func build():
	var c = G.uc()
	var lg = G.ul()
	body.add_child(UI.clubbar())
	var h = panes(16, 22)
	var lp = UI.panel(MN.PANEL, 18, 26, 16)
	lp.custom_minimum_size = Vector2(360, 0)
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(12)
	lp.add_child(UI.scroll(v))
	h.add_child(lp)
	v.add_child(MN.tag("The money", UI.GOLD, 18))
	v.add_child(MN.fact("Bank balance", G.money(c.balance), UI.GREEN if c.balance >= 0 else UI.RED, 52))
	v.add_child(MN.fact("Auction purse", G.money(c.purse), UI.GOLD, 44))
	var wages = 0
	for pid in c.players:
		wages += G.s.players[pid].price
	var fr = UI.hb(24)
	fr.add_child(MN.fact("Salaries", G.money(wages), UI.TEXT, 30))
	fr.add_child(MN.fact("Purse cap", G.money(lg.purse), UI.TEXT, 30))
	v.add_child(fr)
	v.add_child(UI.wrap("The purse is what you can spend on players: the league cap minus the salaries you already owe. The bank balance pays for the stadium and facilities.", 15, UI.MUTED))
	for side in [["income", "Income", UI.GREEN], ["spend", "Spending", UI.RED]]:
		var pp = UI.panel(MN.PANEL, 18, 26, 16)
		pp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var r = UI.vb(6)
		pp.add_child(UI.scroll(r))
		h.add_child(pp)
		r.add_child(MN.tag(side[1] + " this season", side[2], 18))
		var d = c.fin[side[0]]
		var tot = 0
		var keys = d.keys()
		keys.sort_custom(func(a, b): return d[a] > d[b])
		for k in keys:
			tot += d[k]
		r.add_child(MN.big(G.money(tot), 52, side[2]))
		for k in keys:
			var row = UI.hb(8)
			row.add_child(UI.lbl_fill(k, 19, UI.TEXT, "semi"))
			row.add_child(UI.lbl(G.money(d[k]), 20, UI.TEXT, "xbold"))
			r.add_child(row)
			r.add_child(UI.bar(float(d[k]) / max(1, tot), side[2], 8))
		if keys.is_empty():
			r.add_child(UI.lbl("Nothing yet", 18, UI.MUTED, "semi"))
