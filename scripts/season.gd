extends RefCounted
# The season: fixtures, the points table with net run rate, the playoffs, and what happens when a season ends
# (awards, owner verdicts, development, contracts). Static functions working on G.s.
#
# Calendar of a year (every league runs on it):
#   Jan 5   new season year begins; retention decisions are due by the auction
#   Feb 3-12 auctions: the big league first, the small league last
#   Mar 1   the owner sets this season's goal
#   Mar 20 - May 18  fourteen league games each (a round every four days)
#   May 21-28  playoffs: Qualifier 1, Eliminator, Qualifier 2, Final
#   Jun 2   season review: awards, owner verdict, development, contracts run down, job offers
#   Oct 1   academy intake

const W = preload("res://scripts/world.gd")

const LEAGUE_START = [3, 20]
const ROUND_GAP = 4
const PLAYOFF_DAYS = [[5, 21], [5, 22], [5, 25], [5, 28]]
const STAGES = ["Qualifier 1", "Eliminator", "Qualifier 2", "Final"]
const AUCTION_DAYS = {3: [2, 3], 2: [2, 6], 1: [2, 12]}     # tier -> [month, day]; the second tier-2 league goes on the 9th


static func auction_day(lg: Dictionary) -> int:
	var md = AUCTION_DAYS[lg.tier]
	var d = md[1]
	if lg.tier == 2 and lg.id % 2 == 0:
		d = 9
	return G.ymd(G.s.year, md[0], d)


static func make_fixtures(year: int):
	var s = G.s
	s.fixtures = []
	var start = G.ymd(year, LEAGUE_START[0], LEAGUE_START[1])
	for lg in s.leagues:
		var teams = lg.clubs.duplicate()
		teams.shuffle()
		var n = teams.size()
		var rounds = []
		# circle method: n-1 rounds, then the same again with home and away swapped
		var arr = teams.duplicate()
		for rd in n - 1:
			var pairs = []
			for i in n / 2:
				var a = arr[i]
				var b = arr[n - 1 - i]
				pairs.append([a, b] if (rd + i) % 2 == 0 else [b, a])
			rounds.append(pairs)
			var last = arr.pop_back()
			arr.insert(1, last)
		var second = []
		for rd in rounds:
			var pr = []
			for pp in rd:
				pr.append([pp[1], pp[0]])
			second.append(pr)
		rounds.append_array(second)
		for ri in rounds.size():
			var day = start + ri * ROUND_GAP + (lg.id % 2)
			for pp in rounds[ri]:
				s.fixtures.append({"id": s.fixtures.size(), "lg": lg.id, "day": day, "h": pp[0], "a": pp[1], "played": false, "stage": "", "res": null, "round": ri + 1})
		lg["table"] = {}
		for cid in lg.clubs:
			lg.table[cid] = new_row()
		lg["playoffs"] = {}
	G.build_index()


static func new_row() -> Dictionary:
	return {"p": 0, "w": 0, "l": 0, "nr": 0, "pts": 0, "rf": 0, "bf": 0, "ra": 0, "bb": 0, "form": []}


static func nrr(t: Dictionary) -> float:
	if t.bf == 0 or t.bb == 0:
		return 0.0
	return t.rf * 6.0 / t.bf - t.ra * 6.0 / t.bb


static func standings(lg: Dictionary) -> Array:
	var ids = lg.clubs.duplicate()
	ids.sort_custom(func(a, b):
		var ta = lg.table[a]
		var tb = lg.table[b]
		if ta.pts != tb.pts:
			return ta.pts > tb.pts
		var na = nrr(ta)
		var nb = nrr(tb)
		if absf(na - nb) > 0.0001:
			return na > nb
		return ta.w > tb.w)
	return ids


static func position(cid: int) -> int:
	var lg = G.s.leagues[G.s.clubs[cid].lg]
	return standings(lg).find(cid) + 1


static func ordinal(n: int) -> String:
	var suf = "th"
	if n % 100 < 11 or n % 100 > 13:
		suf = {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
	return "%d%s" % [n, suf]


static func record(f: Dictionary, m) -> void:
	# put a played match into the table (league games only)
	if f.stage != "":
		return
	var lg = G.s.leagues[f.lg]
	var i0 = m.inns[0]
	var i1 = m.inns[1]
	for k in 2:
		var inn_bat = i0 if i0.bat == k else i1
		var inn_bowl = i1 if i0.bat == k else i0
		var cid = f.h if k == 0 else f.a
		var t = lg.table[cid]
		t.p += 1
		t.rf += inn_bat.runs
		t.bf += 120 if inn_bat.wkts >= 10 else inn_bat.balls
		t.ra += inn_bowl.runs
		t.bb += 120 if inn_bowl.wkts >= 10 else inn_bowl.balls
		var won = m.result.winner == k
		if won:
			t.w += 1
			t.pts += 2
		else:
			t.l += 1
		t.form.append("W" if won else "L")
		if t.form.size() > 5:
			t.form.pop_front()


static func league_done(lg: Dictionary) -> bool:
	for f in G.s.fixtures:
		if f.lg == lg.id and f.stage == "" and not f.played:
			return false
	return true


static func schedule_playoffs(lg: Dictionary):
	# top four: 1 v 2 in Qualifier 1 (winner to the final), 3 v 4 in the Eliminator,
	# loser of Q1 v winner of the Eliminator in Qualifier 2
	var s = G.s
	var st = standings(lg)
	lg.playoffs = {"top4": st.slice(0, 4)}
	_add_po(lg, "Qualifier 1", st[0], st[1], 0)
	_add_po(lg, "Eliminator", st[2], st[3], 1)
	G.msg("%s playoffs" % lg.name, "The league stage is over. Qualifier 1: %s v %s. Eliminator: %s v %s." % [s.clubs[st[0]].name, s.clubs[st[1]].name, s.clubs[st[2]].name, s.clubs[st[3]].name], "league")


static func _add_po(lg: Dictionary, stage: String, h: int, a: int, di: int):
	var s = G.s
	var dd = PLAYOFF_DAYS[di]
	var day = G.ymd(s.year, dd[0], dd[1]) + (lg.id % 2)
	var f = {"id": s.fixtures.size(), "lg": lg.id, "day": day, "h": h, "a": a, "played": false, "stage": stage, "res": null, "round": 0}
	s.fixtures.append(f)
	G.build_index()


static func after_playoff(f: Dictionary):
	var s = G.s
	var lg = s.leagues[f.lg]
	var po = lg.playoffs
	var w = f.res.win_cid
	var l = f.h if w == f.a else f.a
	po[f.stage] = w
	po[f.stage + "_l"] = l
	if po.has("Qualifier 1") and po.has("Eliminator") and not po.has("q2_set"):
		po["q2_set"] = true
		_add_po(lg, "Qualifier 2", po["Qualifier 1_l"], po["Eliminator"], 2)
	if po.has("Qualifier 2") and not po.has("final_set"):
		po["final_set"] = true
		_add_po(lg, "Final", po["Qualifier 1"], po["Qualifier 2"], 3)
	if f.stage == "Final":
		lg.champions.append([s.year, w, l])
		s.clubs[w]["titles"] = s.clubs[w].get("titles", []) + [s.year]
		G.news("%s are %s champions" % [s.clubs[w].name, lg.name])
		if w == s.user.club:
			s.user.trophies.append({"year": s.year, "title": lg.name, "club": s.clubs[w].name})
			G.msg("CHAMPIONS!", "%s have won the %s! %s" % [s.clubs[w].name, lg.name, f.res.text], "trophy", null, true)
			G.scrap("Champions", "%s won the %s %d" % [s.clubs[w].name, lg.name, s.year])
		elif l == s.user.club:
			G.msg("Beaten in the final", "%s lost the %s final. %s" % [s.clubs[l].name, lg.name, f.res.text], "league", null, true)


static func season_over() -> bool:
	for lg in G.s.leagues:
		if lg.champions.is_empty() or lg.champions[-1][0] != G.s.year:
			return false
	return true


static func finish(cid: int) -> int:
	# final placing: 1 champion, 2 runner-up, 3 lost Qualifier 2, 4 lost the Eliminator, then table position
	var s = G.s
	var lg = s.leagues[s.clubs[cid].lg]
	var po = lg.get("playoffs", {})
	if po.has("Final"):
		if po["Final"] == cid: return 1
		if po.get("Final_l", -1) == cid: return 2
		if po.get("Qualifier 2_l", -1) == cid: return 3
		if po.get("Eliminator_l", -1) == cid: return 4
	return position(cid)


# ---------------------------------------------------------------- owner goals

const GOALS = [["title", "Win the title", 1], ["final", "Reach the final", 2], ["playoffs", "Reach the playoffs", 4], ["top6", "Finish in the top six", 6], ["top7", "Stay off the bottom", 7]]


static func squad_strength(cid: int) -> float:
	var s = G.s
	var c = s.clubs[cid]
	var lg = s.leagues[c.lg]
	var xi = G.pick_xi(c, lg)
	var t = 0.0
	for pid in xi.xi:
		t += W.ovr(s.players[pid])
	return t / max(1, xi.xi.size())


static func set_goal():
	var s = G.s
	var c = G.uc()
	var lg = s.leagues[c.lg]
	var ranks = lg.clubs.duplicate()
	ranks.sort_custom(func(a, b): return squad_strength(a) > squad_strength(b))
	var rk = ranks.find(c.id) + 1
	var g = GOALS[4]
	if rk <= 1: g = GOALS[0]
	elif rk <= 2: g = GOALS[1]
	elif rk <= 4: g = GOALS[2]
	elif rk <= 6: g = GOALS[3]
	s.user.goal = {"key": g[0], "text": g[1], "need": g[2], "rank": rk, "year": s.year}
	G.msg("The owner's goal: %s" % g[1].to_lower(), "The owner has looked at the squad (the %s strongest in the %s) and expects you to %s this season.\n\nMeet the goal and the owner's confidence grows. Miss it two seasons running and you will be out of a job." % [ordinal(rk), lg.name, g[1].to_lower()], "owner", null, true)


static func goal_met(cid: int) -> int:
	# -> 1 met (2 well beaten), 0 missed
	var s = G.s
	var g = s.user.get("goal", {})
	if g.is_empty():
		return 1
	var fin = finish(cid)
	if fin <= g.need:
		return 2 if fin <= max(1, g.need - 2) else 1
	return 0
