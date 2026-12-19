extends "res://scripts/screens/screen.gd"
# Money: the bank balance, this season's income and spending, the auction purse.

const MN = preload("res://scripts/mn.gd")


func build():
	var c = G.uc()
	var lg = G.ul()
	body.add_child(UI.clubbar())
	var h = panes(16, 22)
	var lp = UI.panel(MN.PANEL, 18, 26, 16)
	lp.custom_minimum_size = Vector2(360 if UI.ts() < 1.2 else 320, 0)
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
	v.add_child(UI.wrap("The purse is what you can spend on players at the auction. The bank pays for the stadium, facilities and staff.", 15, UI.MUTED))
	# income and spending: what has come in so far, and what the season should still bring (muted)
	var fc = G.fin_forecast(c)
	for side in [["income", "Income", UI.GREEN], ["spend", "Spending", UI.RED]]:
		var pp = UI.panel(MN.PANEL, 18, 26, 16)
		pp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pp.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var r = UI.vb(6)
		pp.add_child(UI.scroll(r))
		h.add_child(pp)
		r.add_child(MN.tag(side[1] + " this season", side[2], 18))
		var d = c.fin[side[0]]
		var e = fc[side[0]]
		var keys = d.keys()
		for k in e:
			if not k in keys:
				keys.append(k)
		var tot = 0
		var exp_tot = 0
		var top = 1
		for k in keys:
			tot += int(d.get(k, 0))
			var ex = max(int(d.get(k, 0)), int(e.get(k, 0)))
			exp_tot += ex
			top = max(top, ex)
		keys.sort_custom(func(a, b): return max(d.get(a, 0), e.get(a, 0)) > max(d.get(b, 0), e.get(b, 0)))
		if tot > 0:
			r.add_child(MN.big(G.money(tot), 52, side[2]))
			r.add_child(UI.lbl("So far · about %s expected over the season" % G.money(exp_tot), 15, UI.MUTED))
		else:
			r.add_child(MN.big(G.money(exp_tot), 52, Color(side[2], 0.6)))
			r.add_child(UI.lbl("Expected this season · nothing paid yet", 15, UI.MUTED))
		r.add_child(UI.sp(0, 4))
		for k in keys:
			var got = int(d.get(k, 0))
			var ex = max(got, int(e.get(k, 0)))
			var row = UI.hb(8)
			row.add_child(UI.lbl_fill(k, 19, UI.TEXT, "semi"))
			if got > 0:
				row.add_child(UI.lbl(G.money(got), 20, UI.TEXT, "xbold"))
			if ex > got:
				row.add_child(UI.lbl(("of " if got > 0 else "about ") + G.money(ex), 17, UI.MUTED, "semi"))
			r.add_child(row)
			# the bar: solid for money in, faint for money still to come
			var bb = Control.new()
			bb.custom_minimum_size = Vector2(0, 10)
			bb.draw.connect(func():
				var w = bb.size.x
				bb.draw_rect(Rect2(0, 0, w, 10), Color(1, 1, 1, 0.06))
				bb.draw_rect(Rect2(0, 0, w * ex / float(top), 10), Color(side[2], 0.28))
				bb.draw_rect(Rect2(0, 0, w * got / float(top), 10), side[2]))
			r.add_child(bb)
		if keys.is_empty():
			r.add_child(UI.lbl("Nothing yet", 18, UI.MUTED, "semi"))
		# the free space under each list: next season's forecast under income, the budget under spending
		r.add_child(UI.sp(0, 10))
		if side[0] == "income":
			_forecast(r, c, lg)
		else:
			_budget(r, c, lg)


func _budget(v: VBoxContainer, c: Dictionary, lg: Dictionary):
	# the budget split (Sudhi 2026-12-19, like FIFA's wage and transfer budgets): slide money between the bank and
	# the auction purse, and raise the staff budget; the owner sets how far each can go
	v.add_child(UI.sp(0, 6))
	v.add_child(MN.tag("The owner's budget", UI.GOLD, 18))
	var bd = G.board(c)
	if int(bd.get("last", 0)) > 0:
		v.add_child(UI.wrap("Last season's profit %s: %s reinvested in your budgets, %s to the owners." % [G.money(int(bd.last)), G.money(int(bd.get("reinvest", 0))), G.money(int(bd.payout))], 16, UI.GOLD, "semi"))
	v.add_child(UI.kv("Club reserve", G.money(int(bd.reserve)), UI.TEXT, 16))
	v.add_child(UI.kv("Owners' building money", G.money(int(bd.invest_left)), UI.GREEN, 16))
	v.add_child(UI.wrap("Like a real franchise: each pre-season part of the profit goes back into your budgets (more for an ambitious owner) and the owners take the rest above the club's reserve. They also put their own money into building work. More revenue means bigger budgets.", 14, UI.DIM))
	if not bd.asked:
		v.add_child(UI.btn("Ask the owner for more", func():
			var r = G.ask_board(c)
			UI.toast(r.text, UI.GREEN if r.ok else UI.AMBER)
			G.msg("Budget request: " + ("yes" if r.ok else "no"), r.text, "owner", null, false)
			refresh(), "secondary", "hand-coins", 48))
	else:
		v.add_child(UI.lbl("You have asked this season", 15, UI.DIM))
	if G.s.auction != null:
		v.add_child(UI.wrap("The auction is on: the budget is locked until it ends.", 15, UI.AMBER))
		return
	var unit = max(10000, int(lg.purse / 125.0 / 10000.0) * 10000)
	var moved = int(c.get("purse_moved", 0))
	# whole steps from zero, so the knob starts exactly on "no change"
	var hi = moved + int(max(0, min(G.purse_room(c), moved + c.balance) - moved) / unit) * unit
	var lo = moved - int(c.purse / unit) * unit
	var want = [moved, int(c.get("staff_extra", 0))]
	var eff = UI.lbl("", 16, UI.TEXT, "semi")
	var apply_b: Control
	var show = func():
		var d = want[0] - moved
		var ds = want[1] - int(c.get("staff_extra", 0))
		var parts = []
		if d != 0:
			parts.append("%s%s purse → %s%s bank" % ["+" if d > 0 else "−", G.money(abs(d)), "−" if d > 0 else "+", G.money(abs(d))])
		if ds != 0:
			parts.append("staff budget %s%s a season" % ["+" if ds > 0 else "−", G.money(abs(ds))])
		eff.text = UI.t("No change") if parts.is_empty() else "  ·  ".join(parts)
		eff.add_theme_color_override("font_color", UI.MUTED if parts.is_empty() else UI.GOLD)
		if apply_b != null:
			apply_b.modulate.a = 0.4 if parts.is_empty() else 1.0
	var rows = [["Auction purse from the bank", lo, hi, 0, "Owner allows up to %s more this season" % G.money(G.purse_room(c))],
		["Extra staff budget", 0, G.staff_room(c), 1, "Staff wages come out of the bank"]]
	for row in rows:
		var rr = UI.hb(8)
		rr.add_child(UI.lbl_fill(row[0], 17, UI.TEXT, "semi"))
		var val = UI.lbl("", 17, UI.GOLD, "xbold")
		rr.add_child(val)
		v.add_child(rr)
		var sl = HSlider.new()
		sl.min_value = row[1]
		sl.max_value = max(row[1] + 1, row[2])
		sl.step = unit
		sl.value = want[row[3]]
		sl.custom_minimum_size = Vector2(0, 36)
		sl.editable = row[2] > row[1]
		var idx = row[3]
		var upd = func(x):
			want[idx] = int(x)
			val.text = ("+" if x > 0 else "") + G.money(int(x)) if x != 0 else G.money(0)
			show.call()
		sl.value_changed.connect(upd)
		upd.call(sl.value)
		v.add_child(sl)
		v.add_child(UI.wrap(row[4], 15, UI.DIM))
	v.add_child(eff)
	apply_b = UI.btn("Apply", func():
		G.move_purse(c, want[0] - moved)
		G.set_staff_extra(c, want[1])
		UI.toast("Budget updated", UI.GREEN)
		refresh(), "primary", "check", 48)
	v.add_child(apply_b)
	show.call()


func _forecast(v: VBoxContainer, c: Dictionary, lg: Dictionary):
	# next season at today's prices, and how long the next big build will take to save for
	v.add_child(UI.sp(0, 6))
	v.add_child(MN.tag("Next season forecast", UI.GOLD, 18))
	var fc = G.fin_forecast(c, true)
	var inc = 0
	var out = 0
	for k in fc.income: inc += int(fc.income[k])
	for k in fc.spend: out += int(fc.spend[k])
	v.add_child(UI.kv("Expected income", G.money(inc), UI.GREEN, 17))
	v.add_child(UI.kv("Expected costs", G.money(out), UI.RED, 17))
	var net = inc - out
	v.add_child(UI.kv("Profit a season", ("+" if net >= 0 else "") + G.money(net), UI.GREEN if net >= 0 else UI.RED, 18))
	v.add_child(UI.wrap("Gate (%d home games), sponsors, TV share and mid-table prize money, less salaries, staff and upkeep" % (lg.clubs.size() - 1), 15, UI.DIM))
	# saving for: the stadium first, else the cheapest facility still to build
	var key = ""
	if c.fac.stadium < 5:
		key = "stadium"
	else:
		for k in G.FAC:
			if c.fac[k] < 5 and (key == "" or G.upgrade_cost(c, k) < G.upgrade_cost(c, key)):
				key = k
	if key != "":
		var cost = G.upgrade_cost(c, key)
		var line = ""
		var bd = G.board(c)
		var have = int(c.balance) + int(bd.invest_left)
		# a season adds the owners' building money plus what profit the club keeps
		var rate = int(bd.invest) + max(0, net) * G.OWNER_REINVEST.get(str(c.get("owner", "win")), 0.5) if c.balance >= G.reserve(c) else int(bd.invest) + max(0, net)
		if have >= cost:
			line = "you can afford it now (bank plus the owners' money)"
		elif rate <= 0:
			line = "not at this rate"
		else:
			var yrs = ceili(float(cost - have) / rate)
			line = "about %d season%s at this rate" % [yrs, "" if yrs == 1 else "s"]
		v.add_child(UI.kv("Saving for", "%s level %d · %s" % [G.FAC_NAME[key], c.fac[key] + 1, G.money(cost)], UI.TEXT, 16))
		v.add_child(UI.lbl_fill(line, 15, UI.GOLD, "semi"))
