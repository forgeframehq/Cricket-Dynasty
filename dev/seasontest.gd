extends RefCounted
# Headless career check: a new career, then N seasons of days with the user's matches and auction played
# automatically. Prints tables, champions, squads, money and timings.
# godot --headless --path . -- --seasontest [years=2] [club=0]

const W = preload("res://scripts/world.gd")
const AU = preload("res://scripts/auction.gd")
const SN = preload("res://scripts/season.gd")


const SNX = preload("res://scripts/season.gd")

func run(main):
	var years = 2
	var club = 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("years="): years = int(a.substr(6))
		if a.begins_with("club="): club = int(a.substr(5))
	var r = RandomNumberGenerator.new()
	r.seed = 11
	var w = W.new_world(r, 2027)
	G.new_game({"name": "Test"}, w, club, 2027)
	var s = G.s
	for lg in s.leagues:
		var ids = lg.clubs.duplicate()
		ids.sort_custom(func(a, b): return SNX.squad_strength(a) > SNX.squad_strength(b))
		print("  start %s: %s" % [lg.short, ", ".join(ids.map(func(c): return "%s %.1f (%d, %d stars)" % [s.clubs[c].short, SNX.squad_strength(c), s.clubs[c].players.size(), s.clubs[c].players.filter(func(p): return s.players[p].get("star", false)).size()]))])
	var t0 = Time.get_ticks_msec()
	var end_day = G.ymd(2026 + years, 11, 10)
	var last_year = s.year
	while s.day < end_day:
		if s.auction != null:
			AU.sim_rest(true)
			AU.finish()
			_report_auction()
		if "sack" in OS.get_cmdline_user_args() and s.day == SNX.cal_day(G.ul(), "start") + 5:
			s.user.conf = 1.0
		if s.user.sacked and not s.user.jobs.is_empty() and s.review == null:
			print("  SACKED on ", G.fmt_date(s.day, true), " jobs ", s.user.jobs)
			G.take_job(s.user.jobs[0])
			print("  new job: ", G.uc().name, " in ", G.ul().name)
		if "upgrade" in OS.get_cmdline_user_args() and G.uc().upgrade == null:
			var best = ""
			for k in G.FAC:
				if G.uc().fac[k] < 5 and (best == "" or G.upgrade_cost(G.uc(), k) < G.upgrade_cost(G.uc(), best)):
					best = k
			if best != "" and G.uc().balance > G.upgrade_cost(G.uc(), best) * 1.2:
				G.start_upgrade(best)
		var f = G.user_fixture_today()
		if f != null:
			G.play_fixture(f)
		if s.review != null:
			_report_season()
			s.review = null
			if s.user.sacked and not s.user.jobs.is_empty():
				G.take_job(s.user.jobs[0])
		G.advance_day()
	print("%d years in %d ms" % [years, Time.get_ticks_msec() - t0])
	var all = s.players.values().filter(func(p): return p.club >= 0)
	all.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	for p in all.slice(0, 12):
		print("  top: %s %d %s %s age %d (%s)" % [G.pfull(p), W.ovr(p), W.role_label(p), p.nat, G.age(p), s.leagues[s.clubs[p.club].lg].short])
	var tot = 0.0
	for p in all: tot += W.ovr(p)
	print("  mean overall of signed players %.1f (%d)" % [tot / all.size(), all.size()])
	var errs = G.errlog.snapshot() if G.errlog != null else []
	print("errors logged: %d" % errs.size())
	for e in errs.slice(0, 10):
		print("  ", e)
	main.get_tree().quit()


func _report_auction():
	var s = G.s
	var c = G.uc()
	print("-- auction done %s: user squad %d, purse left %s" % [G.fmt_date(s.day, true), c.players.size(), G.money(c.purse)])
	for lg in s.leagues:
		var sizes = []
		var purses = []
		for cid in lg.clubs:
			sizes.append(s.clubs[cid].players.size())
			purses.append(G.money(s.clubs[cid].purse))
		print("   %s done=%s squads %s purses %s" % [lg.short, lg.auction_done, sizes, purses])


func _report_season():
	var sg = G.s.players.values().filter(func(p): return p.club >= 0)
	var tot = 0.0
	var top = 0
	for p in sg:
		tot += W.ovr(p)
		if W.ovr(p) >= 85: top += 1
	print("  ratings: mean %.1f of %d signed, %d at 85+" % [tot / max(1, sg.size()), sg.size(), top])
	var act = G.s.players.values().filter(func(p): return not p.get("retired", false))
	var t2 = 0.0
	var ages = 0.0
	for p in act:
		t2 += W.ovr(p)
		ages += G.age(p)
	print("  all active: %d, mean %.1f, mean age %.1f, pool %d" % [act.size(), t2 / act.size(), ages / act.size(), G.s.pool.size()])
	var s = G.s
	print("==== season %d review ====" % s.year)
	for lg in s.leagues:
		var st = SN.standings(lg)
		var line = []
		for cid in st:
			var t = lg.table[cid]
			line.append("%s %d (%+.2f)" % [s.clubs[cid].short, t.pts, SN.nrr(t)])
		var ch = lg.champions[-1] if not lg.champions.is_empty() else null
		print("%s: %s | champion %s" % [lg.short, ", ".join(line), s.clubs[ch[1]].name if ch else "-"])
	for wp in s.get("wcc_past", []):
		print("  WCC %d: %s bt %s (host %s)" % [wp[0], s.clubs[wp[1]].name, s.clubs[wp[2]].name, wp[3]])
	if s.get("wcc") != null:
		var ws = []
		for gi in 4:
			ws.append(",".join(s.wcc.groups[gi].map(func(c): return s.clubs[c].short)))
		print("  WCC groups: ", " | ".join(ws), "  shift ", s.get("wcc_shift", {}))
	var dls = s.fixtures.filter(func(f): return f.res != null and "(DLS)" in str(f.res.text))
	var sample = dls.slice(0, 2).map(func(f): return f.res.text + " " + str(f.res.scores))
	print("  DLS results this year: %d of %d  %s" % [dls.size(), s.fixtures.filter(func(f): return f.played).size(), sample])
	var aw = s.awards
	for a in aw:
		print("  %s: top bat %s %d runs, top bowl %s %d wkts, MVP %s" % [s.leagues[a.lg].short, G.pname(s.players[a.bat]), a.runs, G.pname(s.players[a.bowl]), a.wkts, G.pname(s.players[a.mvp])])
	var fi = G.uc().fin
	print("  money in ", fi.income, "\n  money out ", fi.spend, "\n  facilities ", G.uc().fac)
	print("  user: %s finish %d, goal %s -> %s, conf %.0f, rep %.0f, sacked %s, balance %s, jobs %s" % [G.uc().name, s.review.finish, s.user.goal.get("text", ""), s.review.verdict, s.user.conf, s.user.rep, s.user.sacked, G.money(G.uc().balance), s.user.jobs])
