extends RefCounted
# Living Potential check: plays whole seasons and reports how ratings and potential moved.
#   godot --headless --path . -- --lvtest [seasons] [club=ID]

static func run(node: Node):
	var args = OS.get_cmdline_user_args()
	var seasons = 3
	var cid = 1
	for a in args:
		if a.is_valid_int():
			seasons = int(a)
		if a.begins_with("club="):
			cid = int(a.substr(5))
	G.new_game("Tester", cid)
	var s = G.s
	if "nolv" in args:
		s["nolv"] = true
	s["lvdiag"] = []
	var start = {}
	for pid in s.players:
		var p = s.players[pid]
		start[pid] = [p.ovr, p.pot, p.club]
	print("LV start: players ", s.players.size(), " club ", G.uc().name, " ", _dist())
	var lvl = G.LV.league_levels()
	var ll = []
	for k in lvl:
		ll.append([snapped(lvl[k], 0.1), s.leagues[k].name])
	ll.sort_custom(func(a, b): return a[0] > b[0])
	var played = 0
	var tiers = {}
	var nat = {}
	for lg in s.leagues:
		if lg.clubs.size() > 0:
			tiers[int(lg.tier)] = int(tiers.get(int(lg.tier), 0)) + 1
			nat[str(lg.get("country", lg.get("nat", "")))] = true
			if lg.get("fix", []).size() > 0 or not lg.get("roe", false):
				played += 1
	print("LV leagues: ", s.leagues.size(), " with clubs, by tier ", tiers, " countries ", nat.size(), " fixtures(not roe) ", played)
	print("LV league levels (top/bottom): ", ll.slice(0, 6), " ... ", ll.slice(ll.size() - 4))
	for se in seasons:
		var season = s.season
		var before = {}
		for pid in s.players:
			before[pid] = [s.players[pid].ovr, s.players[pid].pot, (s.players[pid].ovr - float(s.clubs[s.players[pid].club].rep)) if s.players[pid].club >= 0 else 0.0]
		var guard = 0
		while s.season == season and guard < 600:
			guard += 1
			var f = G.user_fixture_today()
			if f != null:
				G.auto_pick(G.uc())
				G.sim_fixture(f)
				G.play_day_fixtures()
			s.user.sacked = false
			G.advance()
		s.review = null
		_report(season, before, lvl)
	# whole run
	var gain = []
	for pid in s.players:
		if start.has(pid):
			var p = s.players[pid]
			gain.append([p.ovr - start[pid][0], p.pot - start[pid][1], pid])
	gain.sort_custom(func(a, b): return a[0] > b[0])
	print("LV whole run biggest climbers (still in game):")
	for g in gain.slice(0, 12):
		var p = s.players[g[2]]
		print("   ", _who(p), " ", start[g[2]][0], "->", p.ovr, " pot ", start[g[2]][1], "->", p.pot)
	print("LV end ", _dist(), " drift ", s.get("lvdrift", 0))
	s.erase("lvdiag")
	var all_b = var_to_bytes(s).compress(FileAccess.COMPRESSION_ZSTD).size()
	var lvs = {}
	for pid in s.players:
		if s.players[pid].has("lv"):
			lvs[pid] = s.players[pid].lv
	print("LV save: whole %d KB, living potential part %d KB, players with state %d" % [all_b / 1024, var_to_bytes(lvs).compress(FileAccess.COMPRESSION_ZSTD).size() / 1024, lvs.size()])
	node.get_tree().quit()


static func _dist() -> String:
	var s = G.s
	var ov = []
	var n90 = 0
	var n85 = 0
	for pid in s.players:
		var p = s.players[pid]
		if p.club >= 0:
			ov.append(p.ovr)
			if p.ovr >= 90: n90 += 1
			if p.ovr >= 85: n85 += 1
	ov.sort()
	ov.reverse()
	var t1 = 0.0
	for i in 1000: t1 += ov[i]
	var t = 0.0
	for v in ov: t += v
	return "top1000 %.2f all %.2f n85 %d n90 %d max %d" % [t1 / 1000.0, t / ov.size(), n85, n90, ov[0]]


static func _who(p: Dictionary) -> String:
	var c = G.s.clubs[p.club] if p.club >= 0 else null
	return "%s (%s %d, %s, %s)" % [G.pname(p), p.pos, G.age(p), c.short if c else "free", G.s.leagues[c.lg].short if c else "-"]


static func _report(season: int, before: Dictionary, lvl: Dictionary):
	var _b = before
	var s = G.s
	var form_up = 0
	var form_dn = 0
	var bt = 0
	var lb = 0
	var wasted = 0
	var pot_up = 0
	var pot_dn = 0
	var by_tier = {}
	var risers = []
	var lowleague = []
	for pid in s.players:
		var p = s.players[pid]
		if not p.has("lv"):
			continue
		for e in p.lv.log:
			var ses = int(e[0])
			if ses != season:
				continue
			var txt = str(e[4])
			if txt.begins_with("Form"): form_up += 1
			elif txt.begins_with("Poor form"): form_dn += 1
			elif txt == "Breakthrough season" and int(e[3]) > 0: bt += 1
			elif txt == "Late bloomer" and int(e[3]) > 0: lb += 1
			elif txt.begins_with("Wasted"): wasted += 1
			if txt.begins_with("Ceiling up"): pot_up += 1
			if txt.begins_with("Ceiling down"): pot_dn += 1
		if before.has(pid) and p.club >= 0:
			var d = p.ovr - before[pid][0]
			var tier = int(s.leagues[s.clubs[p.club].lg].tier)
			if not by_tier.has(tier):
				by_tier[tier] = [0, 0, 0]
			by_tier[tier][0] += d
			by_tier[tier][1] += 1
			if d >= 3: by_tier[tier][2] += 1
			risers.append([d, p.pot - before[pid][1], pid])
	risers.sort_custom(func(a, b): return a[0] > b[0])
	print("--- LV season ", season, " | form +1: ", form_up, " form -1: ", form_dn, " breakthroughs ", bt, " late bloomers ", lb, " wasted ", wasted, " ceiling +1 ", pot_up, " -1 ", pot_dn)
	var bt_line = ""
	for t in by_tier:
		bt_line += "tier %d avg %+.2f (3+: %d of %d) | " % [t, float(by_tier[t][0]) / by_tier[t][1], by_tier[t][2], by_tier[t][1]]
	print("    ", bt_line)
	var reg = 0
	var r_up = 0
	var r_dn = 0
	var u_n = 0
	var u_up = 0
	for pid in s.players:
		var p = s.players[pid]
		if p.club >= 0 and p.has("lv") and _aps(p, season) >= 20:
			reg += 1
			var net = 0
			for e in p.lv.log:
				if int(e[0]) == season:
					net += int(e[2])
			if net >= 1: r_up += 1
			if net <= -1: r_dn += 1
			if before.has(pid) and before[pid][2] <= -3:
				u_n += 1
				if net >= 1: u_up += 1
	var prime = {}
	var old30 = {}
	for pid in s.players:
		var p = s.players[pid]
		if p.club >= 0 and p.has("lv") and _aps(p, season) >= 20:
			var f = int(p.lv.sg) if int(p.lv.s) == season else 0
			var ag = G.age(p) - 1
			if ag >= 24 and ag <= 27:
				prime[f] = int(prime.get(f, 0)) + 1
			elif ag >= 28 and ag <= 30:
				old30[f] = int(old30.get(f, 0)) + 1
	print("    form gains this season, ages 24-27 {gain: players}: ", prime, "  ages 28-30: ", old30)
	print("    regulars (20+ apps): %d | net up from form/events: %d (%.0f%%) | net down: %d (%.0f%%)" % [reg, r_up, 100.0 * r_up / max(1, reg), r_dn, 100.0 * r_dn / max(1, reg)], " | below squad level: ", u_n, " up ", "%.0f%%" % (100.0 * u_up / max(1, u_n)))
	print("    ", _dist())
	_diag()
	print("    top risers:")
	for r in risers.slice(0, 8):
		var p = s.players[r[2]]
		print("      %+d ovr %+d pot  %s now %d/%d  %s" % [r[0], r[1], _who(p), p.ovr, p.pot, G.LV.history(p).slice(0, 3).map(func(e): return G.LV.log_text(e))])
	# a lower-league standout: best riser outside tier 1
	var n = 0
	for r in risers:
		var p = s.players[r[2]]
		if p.club >= 0 and int(s.leagues[s.clubs[p.club].lg].tier) >= 3 and n < 3:
			n += 1
			print("      low tier: %+d  %s now %d (league level %.1f) %s" % [r[0], _who(p), p.ovr, float(lvl.get(s.clubs[p.club].lg, 0)), _aps(p, season)])
	# the user's squad: who rose, who fell, and the fringe players
	var c = G.uc()
	var rows = []
	for pid in c.players:
		var p = s.players[pid]
		if before.has(pid):
			rows.append([p.ovr - before[pid][0], p])
	rows.sort_custom(func(a, b): return a[1].ovr < b[1].ovr)
	var line = "    %s squad (lowest rated first): " % c.short
	for r in rows.slice(0, 10):
		var p = r[1]
		line += "%s %d(%+d, %dap) " % [G.pname(p), p.ovr, r[0], _aps(p, season)]
	print(line)


static func _aps(p: Dictionary, season: int) -> int:
	for h in p.get("hist", []):
		if int(h[0]) == season or int(h[0]) == season + 1:
			return int(h[2])
	return 0


static func _diag():
	var d = G.s.lvdiag
	if d.size() == 0:
		return
	var groups = {"all": [], "under (3+ below club)": [], "over club": [], "age<=21": [], "age 25-29": [], "low league (<62)": [], "top league (>=74)": []}
	for e in d:
		groups["all"].append(e)
		if e[3] <= -3: groups["under (3+ below club)"].append(e)
		if e[3] >= 3: groups["over club"].append(e)
		if e[2] <= 21: groups["age<=21"].append(e)
		if e[2] >= 25 and e[2] <= 29: groups["age 25-29"].append(e)
		if e[4] < 62: groups["low league (<62)"].append(e)
		if e[4] >= 74: groups["top league (>=74)"].append(e)
	for k in groups:
		var arr = groups[k]
		if arr.size() == 0:
			continue
		var sp = 0.0
		var sg = 0.0
		var pos = 0
		var big = 0
		var sq = 0.0
		for e in arr:
			sp += e[0]
			sq += e[0] * e[0]
			sg += e[1]
			if e[1] > 0: pos += 1
			if e[1] >= 0.4: big += 1
		var n = float(arr.size())
		print("    diag %s: n %d perf mean %+.3f sd %.3f | g mean %+.3f | g>0 %.0f%% g>=0.4 %.1f%%" % [k, arr.size(), sp / n, sqrt(maxf(0.0, sq / n - (sp / n) * (sp / n))), sg / n, 100.0 * pos / n, 100.0 * big / n])
	G.s.lvdiag = []
