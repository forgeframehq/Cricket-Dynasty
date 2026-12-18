extends "res://scripts/screens/screen.gd"
# Contracts and retention.
# Most years (mini auction): players under contract stay; those whose deals end can be re-signed at their value,
# and anyone can be released between the season and the auction to free up purse.
# Every third year (mega auction): every squad is broken up; keep at most four at fixed slab prices.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")


func build():
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	body.add_child(UI.clubbar())
	if not c.has("retain"):
		c["retain"] = []
	c.retain = c.retain.filter(func(pid): return pid in c.players)
	var mega = G.next_mega()
	var h = panes()
	var lp = pane(0, 4)
	h.add_child(lp[0])
	var v = lp[1]
	var ps = c.players.map(func(pid): return s.players[pid])
	ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	var committed = 0
	if mega:
		v.add_child(UI.wrap("MEGA AUCTION next: on 15 November every squad is broken up. Pick up to four players to keep; the first costs the most.", 17, UI.GOLD))
		for p in ps:
			var i = c.retain.find(p.id)
			var ch: Control
			if i >= 0:
				ch = UI.chip("KEEP #%d · %s" % [i + 1, G.money(G.slab_price(lg, i))], Color(UI.GREEN, 0.16), UI.GREEN, 13, 150)
			else:
				ch = UI.chip("TO AUCTION", Color(1, 1, 1, 0.05), UI.MUTED, 13, 150)
			var id = p.id
			UI.tap(ch, func():
				c["retain_touched"] = true
				if id in c.retain:
					c.retain.erase(id)
				elif c.retain.size() < G.MEGA_SLABS.size():
					c.retain.append(id)
				else:
					UI.toast("Four is the limit", UI.AMBER)
				refresh(), true)
			v.add_child(CW.prow(p, func(): CW.open_player(id), [G.money(G.value(p, lg)), ch]))
		for i in c.retain.size():
			committed += G.slab_price(lg, i)
	else:
		var cut = 0 if int(s.get("ran_down", -1)) == s.year else 1
		var ending = ps.filter(func(p): return p.years <= cut)
		var staying = ps.filter(func(p): return p.years > cut)
		v.add_child(UI.caps("Deals ending: re-sign or let go (decided on 15 November)", 15, UI.AMBER))
		if ending.is_empty():
			v.add_child(UI.lbl("Nobody", 16, UI.DIM))
		for p in ending:
			var keep = p.id in c.retain
			var ch = UI.chip("RE-SIGN" if keep else "LET GO", Color(UI.GREEN if keep else UI.RED, 0.16), UI.GREEN if keep else UI.RED, 13, 80)
			var id = p.id
			UI.tap(ch, func():
				if id in c.retain:
					c.retain.erase(id)
				else:
					c.retain.append(id)
				refresh(), true)
			v.add_child(CW.prow(p, func(): CW.open_player(id), [G.money(G.resign_price(p, lg)), ch]))
			if keep:
				committed += G.resign_price(p, lg)
		v.add_child(UI.caps("Under contract", 15, UI.accent))
		for p in staying:
			committed += p.price
			var id = p.id
			var extra = [G.money(p.price), "%d more yr%s" % [p.years - cut, "" if p.years - cut == 1 else "s"]]
			if G.can_release():
				var rel = UI.chip("RELEASE", Color(1, 1, 1, 0.05), UI.MUTED, 13)
				UI.tap(rel, func(): UI.confirm("Release %s?" % G.pname(p), "He goes into the auction pool and his %s salary comes off your books." % G.money(p.price), "Release", func():
					var err = G.release(id)
					if err != "":
						UI.toast(err, UI.RED)
					refresh(), true), true)
				extra.append(rel)
			v.add_child(CW.prow(p, func(): CW.open_player(id), extra))
	var rp = pane(340, 6)
	h.add_child(rp[0])
	var r = rp[1]
	if not lg.auction_done:
		r.add_child(UI.caps("This year's auction: %s" % G.short_date(G.SN_auction_day()), 15, UI.GOLD))
		r.add_child(UI.kv("Purse", G.money(c.purse), UI.GREEN, 18))
		r.add_child(UI.wrap("Releasing a player now adds his salary back to this purse. Re-signing decisions below apply on 15 November.", 14, UI.DIM))
		r.add_child(UI.divider())
	r.add_child(UI.caps("Mega auction next year" if mega else "Next year", 15, UI.GOLD if mega else UI.accent))
	r.add_child(UI.kv("League purse", G.money(lg.purse), UI.TEXT, 18))
	r.add_child(UI.kv("Kept", G.money(committed), UI.TEXT, 18))
	r.add_child(UI.kv("To spend", G.money(max(lg.purse - committed, int(lg.purse * 0.1))), UI.GREEN, 18))
	if mega:
		r.add_child(UI.caps("Retention prices", 14, UI.accent))
		for i in G.MEGA_SLABS.size():
			r.add_child(UI.kv("Player %d" % (i + 1), G.money(G.slab_price(lg, i)), UI.MUTED, 16))
	r.add_child(UI.wrap("Players you let go can be bought back at the auction if nobody outbids you. A mega auction comes every third year.", 15, UI.DIM))
