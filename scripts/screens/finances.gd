extends "res://scripts/screens/screen.gd"
# Money: the bank balance, this season's income and spending, the auction purse.


func build():
	var c = G.uc()
	var lg = G.ul()
	body.add_child(UI.clubbar())
	var h = panes()
	var lp = pane(330, 8)
	h.add_child(lp[0])
	var v = lp[1]
	v.add_child(UI.stat_tile("Bank balance", G.money(c.balance), UI.GREEN if c.balance >= 0 else UI.RED))
	v.add_child(UI.stat_tile("Auction purse", G.money(c.purse)))
	var wages = 0
	for pid in c.players:
		wages += G.s.players[pid].price
	v.add_child(UI.kv("Salaries this season", G.money(wages), UI.TEXT, 17))
	v.add_child(UI.kv("League purse cap", G.money(lg.purse), UI.TEXT, 17))
	v.add_child(UI.wrap("The purse is what you can spend on players: the league cap minus the salaries you already owe. The bank balance pays for the stadium and facilities.", 14, UI.DIM))
	for side in [["income", "Income", UI.GREEN], ["spend", "Spending", UI.RED]]:
		var pp = pane(0, 4)
		h.add_child(pp[0])
		var r = pp[1]
		r.add_child(UI.caps(side[1] + " since the last reset", 15, side[2]))
		var d = c.fin[side[0]]
		var tot = 0
		var keys = d.keys()
		keys.sort_custom(func(a, b): return d[a] > d[b])
		for k in keys:
			tot += d[k]
			r.add_child(UI.kv(k, G.money(d[k]), UI.TEXT, 17))
		if keys.is_empty():
			r.add_child(UI.lbl("Nothing yet", 16, UI.DIM))
		r.add_child(UI.divider())
		r.add_child(UI.kv("Total", G.money(tot), side[2], 18))
