extends RefCounted
# Headless auction check over many seeds: every franchise completes a squad and prices look like a real T20 auction.
# godot --headless --path . -- --auctiontest [seeds=8]

const W = preload("res://scripts/world.gd")
const AU = preload("res://scripts/auction.gd")


func run(main):
	var seeds = 8
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="): seeds = int(a.substr(6))
	var fails = 0
	var all_prices = {}
	var prange = {}      # league -> [min purse, max purse, min headroom after filling to 25 (league crores), teams, teams with a star buy]
	for sd in seeds:
		var r = RandomNumberGenerator.new()
		r.seed = 100 + sd * 7
		var w = W.new_world(r, 2027)
		G.new_game({"name": "Test"}, w, sd % 10, 2027)
		var s = G.s
		var done = {}
		var guard = 0
		while done.size() < s.leagues.size() and guard < 400:
			guard += 1
			if s.auction != null:
				var lg = s.leagues[s.auction.lg]
				var a = s.auction
				var purse0 = {}
				for cid in lg.clubs:
					purse0[cid] = s.clubs[cid].purse
				var u = lg.purse / 125.0
				if not prange.has(lg.short):
					prange[lg.short] = [1e18, 0, 1e9, 0, 0, lg]
				var pr = prange[lg.short]
				for cid in lg.clubs:
					var c0 = s.clubs[cid]
					pr[0] = min(pr[0], c0.purse)
					pr[1] = max(pr[1], c0.purse)
					pr[2] = min(pr[2], (c0.purse - max(0, G.SQUAD_MAX - c0.players.size()) * u) / u)
				if sd % 2 == 1 and lg.country == "India":
					# the live room path: AI raises one step at a time (the user passes), checked bid by bid
					var rr = RandomNumberGenerator.new()
					rr.seed = sd
					while not a.done:
						while AU.ai_step(rr):
							var ld = s.clubs[a.leader]
							if a.price > ld.purse - AU.reserve(ld):
								fails += 1
								print("  FAIL live bid %s %s with %s left" % [ld.short, G.money(a.price), G.money(ld.purse)])
						AU.close_lot()
						if not AU.next_lot():
							break
				else:
					AU.sim_rest(true)
				AU.finish()
				var share = 0.0
				for e in a.sold:
					share = max(share, float(e[2]) / float(max(1, purse0[e[1]])))
				var pv = purse0.values()
				print("  seed %d %s %d: purses %s to %s" % [sd, lg.short, s.year, G.money(pv.min()), G.money(pv.max())])
				print("  seed %d %s: biggest buy %s, most of a purse on one player %d%%" % [sd, lg.short, G.money(a.sold.map(func(e): return e[2]).max() if not a.sold.is_empty() else 0), int(share * 100)])
				var prices = a.sold.map(func(e): return e[2])
				prices.sort()
				prices.reverse()
				if not all_prices.has(lg.short):
					all_prices[lg.short] = []
				all_prices[lg.short].append_array(prices)
				for cid in lg.clubs:
					pr[3] += 1
					if a.sold.any(func(e): return e[1] == cid and e[2] >= 8.0 * u):
						pr[4] += 1
				for cid in lg.clubs:
					var c = s.clubs[cid]
					if c.players.size() < G.SQUAD_MIN or c.purse < 0:
						fails += 1
						print("  FAIL seed %d %s %s: squad %d purse %s" % [sd, lg.short, c.short, c.players.size(), G.money(c.purse)])
				done[lg.short] = true
				if sd == 0:
					print("  %s purses before %s" % [lg.short, ", ".join(lg.clubs.map(func(cid): return "%s %s" % [s.clubs[cid].short, G.money(purse0[cid])]))])
			G.advance_day()
	for k in all_prices:
		var p = all_prices[k]
		p.sort()
		p.reverse()
		if p.is_empty():
			continue
		var lg = null
		for l in G.s.leagues:
			if l.short == k:
				lg = l
		var two_cr = AU.lakh(200) if lg != null and lg.country == "India" else 0
		var under = p.filter(func(x): return x <= two_cr).size() if two_cr > 0 else 0
		print("AUCTION %s: %d sold over %d seeds, top %s, 10th %s, median %s%s" % [k, p.size(), seeds, G.money(p[0]), G.money(p[min(9, p.size() - 1)]), G.money(p[p.size() / 2]),
			("  under 2 Cr %d%%" % int(100.0 * under / p.size())) if two_cr > 0 else ""])
	for k in prange:
		var pr = prange[k]
		print("PURSES %s: %s to %s before the auction; least left for a star after a full squad %.1f league-Cr; %d of %d teams bought a player at 8+ league-Cr" % [k, G.money(pr[0]), G.money(pr[1]), pr[2], pr[4], pr[3]])
	print("AUCTION FAILS: %d" % fails)
	main.get_tree().quit()
