extends RefCounted
# Backtest: whole careers simmed headless over many seasons and seeds, to see if the game is fun rather than
# "the highest rating always wins". The user takes the weakest Indian franchise and plays like a sensible human
# (auction by the scouts' advice, facilities when the bank allows), everything else is the AI.
# godot --headless --path . -- --backtest [years=20] [seeds=3]

const W = preload("res://scripts/world.gd")
const AU = preload("res://scripts/auction.gd")
const SN = preload("res://scripts/season.gd")

var gaps := {}          # rating-gap bucket -> [games, favourite wins]
var fav_won := 0
var fav_n := 0
var bottom_po := 0
var bottom_n := 0
var champs := {}        # league short -> {cid: titles}
var scores := []        # first-innings totals
var user_path := []     # per seed: [[year, strength, rank of n, finish]]
var spread := {}        # year index -> [sum of (best - worst) strength, n]
var money := {}         # year index -> [sum of richest/poorest bank ratio, n]
var leaders := []       # [year, league, top bat runs, top bowl wkts]
var banks := {}         # year -> [[poorest, richest] Indian bank at season start]
var purses := {}        # league -> [min purse, max purse, least headroom for a star in league-Cr]
var seed0 := 0


func run(main):
	var years = 20
	var seeds = 3
	for a in OS.get_cmdline_user_args():
		if a.begins_with("years="): years = int(a.substr(6))
		if a.begins_with("seeds="): seeds = int(a.substr(6))
		if a.begins_with("seed0="): seed0 = int(a.substr(6))
	var t0 = Time.get_ticks_msec()
	for sd in seeds:
		_career(sd, years)
		print("seed %d done at %d s" % [sd, (Time.get_ticks_msec() - t0) / 1000])
	_report(years, seeds)
	main.get_tree().quit()


func _career(sd: int, years: int):
	var r = RandomNumberGenerator.new()
	r.seed = 500 + (sd + seed0) * 13
	var w = W.new_world(r, 2027)
	# the weakest franchise of the Indian league
	G.new_game({"name": "Test"}, w, 0, 2027)
	var s = G.s
	var lg0 = s.leagues[0]
	var weakest = lg0.clubs[0]
	for cid in lg0.clubs:
		if SN.squad_strength(cid) < SN.squad_strength(weakest):
			weakest = cid
	G.new_game({"name": "Test"}, w, weakest, 2027)
	s = G.s
	# purses at career start, before any auction (Sudhi: every team, top sides too, must have real money)
	for lg in s.leagues:
		if lg.get("auction_done", false):
			continue
		var u = lg.purse / 125.0
		var lo = 1e18
		var hi = 0.0
		for cid in lg.clubs:
			lo = min(lo, s.clubs[cid].purse)
			hi = max(hi, s.clubs[cid].purse)
		print("  START %s purses %s to %s (league cap %s)" % [lg.short, G.money(int(lo)), G.money(int(hi)), G.money(lg.purse)])
	var path = []
	var snap = {}        # "lg|year" -> clubs sorted strongest first
	var end_day = G.ymd(2026 + years, 11, 10)
	while s.day < end_day:
		if s.auction != null:
			AU.sim_rest(true)
			AU.finish()
		var c = G.uc()
		if c.upgrade == null:
			var best = ""
			for k in G.FAC:
				if c.fac[k] < 5 and (best == "" or G.upgrade_cost(c, k) < G.upgrade_cost(c, best)):
					best = k
			if s.day % 30 == 0 and not G.board(c).asked:
				G.ask_board(c)          # a human asks the owner for more once a season
			if best != "" and c.balance + int(G.board(c).invest_left) - G.upgrade_cost(c, best) > G.reserve(c) * 0.4:
				G.start_upgrade(best)
		for lg in s.leagues:
			if s.day == SN.auction_day(lg) and not lg.get("auction_done", false):
				var u = lg.purse / 125.0
				if not purses.has(lg.short): purses[lg.short] = [1e18, 0.0, 1e9]
				for cid in lg.clubs:
					var cc = s.clubs[cid]
					purses[lg.short][0] = min(purses[lg.short][0], cc.purse)
					purses[lg.short][1] = max(purses[lg.short][1], cc.purse)
					purses[lg.short][2] = min(purses[lg.short][2], (cc.purse - max(0, G.SQUAD_MAX - cc.players.size()) * u) / u)
			var key = "%d|%d" % [lg.id, s.year]
			if not snap.has(key) and s.day == SN.cal_day(lg, "start"):
				var ids = lg.clubs.duplicate()
				var st = {}
				for cid in ids:
					st[cid] = SN.squad_strength(cid)
				ids.sort_custom(func(a, b): return st[a] > st[b])
				snap[key] = ids
				var yi = s.year - 2027
				if not spread.has(yi): spread[yi] = [0.0, 0]
				spread[yi][0] += st[ids[0]] - st[ids[-1]]
				spread[yi][1] += 1
				if lg.id == 0:
					var rich = 0.0
					var poor = 1e18
					for cid in ids:
						rich = max(rich, float(s.clubs[cid].balance))
						poor = min(poor, float(s.clubs[cid].balance))
					if not money.has(yi): money[yi] = [0.0, 0]
					money[yi][0] += rich / max(1.0, poor)
					money[yi][1] += 1
					if not banks.has(yi): banks[yi] = []
					banks[yi].append([poor, rich])
		var f = G.user_fixture_today()
		if f != null:
			G.play_fixture(f)
		if s.review != null:
			var cid = s.user.club
			var lg = G.ul()
			var key = "%d|%d" % [lg.id, s.year]
			var rank = snap.get(key, []).find(cid) + 1
			for a in s.get("awards", []):
				leaders.append([s.year, s.leagues[a.lg].short, a.runs, a.wkts])
			path.append([s.year, snappedf(SN.squad_strength(cid), 0.1), rank, s.review.finish, G.money(G.uc().balance), G.uc().fac.stadium])
			s.review = null
			if s.user.sacked and not s.user.jobs.is_empty():
				G.take_job(s.user.jobs[0])
		var today = s.day
		G.advance_day()
		# every match played today: who was the favourite, did they win
		for fx in s.fixtures:
			if fx.day == today and fx.played and fx.res != null:
				var lgx = s.leagues[fx.lg]
				var sh = SN.squad_strength(fx.h)
				var sa = SN.squad_strength(fx.a)
				var gap = absf(sh - sa)
				var b = mini(int(gap / 2.0) * 2, 12)
				if not gaps.has(b): gaps[b] = [0, 0]
				gaps[b][0] += 1
				var fav = fx.h if sh >= sa else fx.a
				if int(fx.res.get("win_cid", -1)) == fav:
					gaps[b][1] += 1
				var first = int(fx.res.get("first", 0))
				scores.append(fx.res.scores[first][0])
		# champions and playoff places, once a league's season is reviewed
		for lg in s.leagues:
			var key = "%d|%d" % [lg.id, s.year]
			if snap.has(key) and lg.get("reviewed", -1) == s.year and not snap.has(key + "done"):
				snap[key + "done"] = true
				var ids = snap[key]
				if lg.champions.is_empty():
					continue
				var ch = lg.champions[-1][1]
				if not champs.has(lg.short): champs[lg.short] = {}
				champs[lg.short][ch] = champs[lg.short].get(ch, 0) + 1
				fav_n += 1
				if ch == ids[0]: fav_won += 1
				var st = SN.standings(lg)
				bottom_n += 1
				if ids[-1] in st.slice(0, 4): bottom_po += 1
	user_path.append(path)


func _report(years: int, seeds: int):
	print("==== BACKTEST %d seasons x %d careers ====" % [years, seeds])
	print("pre-season favourite won the league: %d of %d (%.0f%%)" % [fav_won, fav_n, 100.0 * fav_won / max(1, fav_n)])
	print("lowest-rated side made the top four: %d of %d (%.0f%%)" % [bottom_po, bottom_n, 100.0 * bottom_po / max(1, bottom_n)])
	var ks = gaps.keys()
	ks.sort()
	for k in ks:
		print("  rating gap %d-%d: favourite won %.0f%% of %d games" % [k, k + 2 if k < 12 else 99, 100.0 * gaps[k][1] / gaps[k][0], gaps[k][0]])
	for lg in champs:
		var t = champs[lg].values()
		t.sort()
		t.reverse()
		print("  %s: %d different champions, most titles %d" % [lg, champs[lg].size(), t[0]])
	var tot = 0.0
	for x in scores: tot += x
	scores.sort()
	print("first-innings score: mean %.0f, middle %d, 10%% under %d, 10%% over %d" % [tot / max(1, scores.size()), scores[scores.size() / 2], scores[scores.size() / 10], scores[scores.size() * 9 / 10]])
	var yk = spread.keys()
	yk.sort()
	var line = []
	for y in yk:
		if y % 4 == 0: line.append("y%d %.1f" % [y + 1, spread[y][0] / spread[y][1]])
	print("strength gap best-worst per league: ", ", ".join(line))
	var ml = []
	for y in money.keys():
		if y % 4 == 0: ml.append("y%d x%.1f" % [y + 1, money[y][0] / money[y][1]])
	print("India richest/poorest bank: ", ", ".join(ml))
	var yk2 = banks.keys()
	yk2.sort()
	for y in yk2:
		var lo = 0.0
		var hi = 0.0
		for e in banks[y]:
			lo += e[0]
			hi += e[1]
		print("  India banks at season start y%d: poorest %s, richest %s" % [y + 1, G.money(int(lo / banks[y].size())), G.money(int(hi / banks[y].size()))])
	for i in user_path.size():
		print("career %d (weakest Indian side):" % i)
		for p in user_path[i]:
			print("   %d  strength %.1f  rank %d at start  finished %d  bank %s  stadium %d" % p)
	for k in purses:
		print("  purses %s before its auctions: %s to %s, least left for a star after filling to 25: %.1f league-Cr" % [k, G.money(purses[k][0]), G.money(purses[k][1]), purses[k][2]])
	for l in leaders:
		print("  %d %s: top runs %d, top wickets %d" % l)
