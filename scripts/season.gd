extends RefCounted
# The season: fixtures, the points table with net run rate, the playoffs, and what happens when a season ends
# (awards, owner verdicts, development, contracts). Static functions working on G.s.
#
# Calendar (Sudhi, 2026-12-18: real-world dates). A season year Y runs from 15 November of Y-1 to 14 November of Y,
# and each league keeps its real months (CAL below; the third number moves the date into the year before):
#   Nov 1   contracts ending / mega-auction retentions announced; due on Nov 15, when the new season year begins
#   Grand T20 League (India): auction mid-December, league late March to May, final at the end of May
#   Southern Cross Smash (Australia): draft late November, league from mid-December, final in late January
#   Northern Lights (England): draft in March, league from late July, final at the end of August
#   Island Carnival (West Indies): draft in May, league from mid-August, final in late September
#   21 days before its league starts: money for the season comes in, the owner sets the goals (user's league)
#   a few days after its final: the league's review (awards, prize money; the user's owner verdict and job offers)
#   Oct 1  academy intake.  Oct 20  development and contracts run down for everyone.
# A new career starts on 9 December 2026, a week before the real Indian auction, with the real retained cores.

const W = preload("res://scripts/world.gd")

const STAGES = ["Qualifier 1", "Eliminator", "Qualifier 2", "Final"]
const CAL = {
	"GTL": {"auction": [12, 16, -1], "start": [3, 28, 0], "gap": 3, "po": [[5, 21, 0], [5, 22, 0], [5, 25, 0], [5, 31, 0]], "review": [6, 4, 0]},
	"SCS": {"auction": [11, 24, -1], "start": [12, 14, -1], "gap": 2, "po": [[1, 13, 0], [1, 14, 0], [1, 17, 0], [1, 22, 0]], "review": [1, 27, 0]},
	"NLT": {"auction": [3, 12, 0], "start": [7, 30, 0], "gap": 2, "po": [[8, 27, 0], [8, 28, 0], [8, 30, 0], [8, 31, 0]], "review": [9, 4, 0]},
	"ICT": {"auction": [5, 20, 0], "start": [8, 16, 0], "gap": 2, "po": [[9, 14, 0], [9, 15, 0], [9, 18, 0], [9, 21, 0]], "review": [9, 25, 0]},
	"ITL": {"auction": [1, 12, 0], "start": [3, 26, 0], "gap": 3, "po": [[5, 6, 0], [5, 7, 0], [5, 9, 0], [5, 11, 0]], "review": [5, 15, 0]},
	"DLT": {"auction": [11, 20, -1], "start": [12, 2, -1], "gap": 3, "po": [[12, 31, -1], [1, 1, 0], [1, 3, 0], [1, 5, 0]], "review": [1, 9, 0]},
	"RCT": {"auction": [11, 22, -1], "start": [12, 26, -1], "gap": 2, "po": [[1, 17, 0], [1, 18, 0], [1, 21, 0], [1, 25, 0]], "review": [1, 29, 0]},
	"PTL": {"auction": [11, 30, -1], "start": [12, 27, -1], "gap": 2, "po": [[1, 17, 0], [1, 18, 0], [1, 20, 0], [1, 23, 0]], "review": [1, 27, 0]},
	"LBT": {"auction": [3, 1, 0], "start": [6, 12, 0], "gap": 3, "po": [[7, 11, 0], [7, 12, 0], [7, 14, 0], [7, 17, 0]], "review": [7, 21, 0]},
	"SER": {"auction": [5, 10, 0], "start": [7, 10, 0], "gap": 2, "po": [[7, 31, 0], [8, 1, 0], [8, 3, 0], [8, 6, 0]], "review": [8, 10, 0]},
	"SAS": {"auction": [11, 28, -1], "start": [12, 13, -1], "gap": 4, "po": [[1, 24, 0], [1, 25, 0], [1, 28, 0], [1, 31, 0]], "review": [2, 4, 0]},
}
const NEW_YEAR = [11, 15]          # the season year Y begins on this date of Y-1
const START_DAY = [12, 9]          # a new career begins on this date of Y-1: a week before the Indian auction


static func cal(lg: Dictionary) -> Dictionary:
	return CAL.get(lg.short, CAL["GTL"])


static func cal_day(lg: Dictionary, key: String, year := -1, i := 0) -> int:
	# a date of league lg's season year (this season unless year is given)
	var y = G.s.year if year < 0 else year
	var md = cal(lg)[key]
	if key == "po":
		md = md[i]
	return G.ymd(y + md[2], md[0], md[1])


static func auction_day(lg: Dictionary) -> int:
	return cal_day(lg, "auction")


static func make_fixtures(year: int):
	var s = G.s
	s.fixtures = []
	for lg in s.leagues:
		var start = cal_day(lg, "start", year)
		var teams = lg.clubs.duplicate()
		teams.shuffle()
		var n = teams.size()
		var rounds = []
		# circle method: n-1 rounds, then the same again with home and away swapped
		var arr = teams.duplicate()
		if n % 2 == 1:
			arr.append(-1)          # a bye: odd-sized leagues (five sides) rest one side each round
			n += 1
		for rd in n - 1:
			var pairs = []
			for i in n / 2:
				var a = arr[i]
				var b = arr[n - 1 - i]
				if a < 0 or b < 0:
					continue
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
			var day = start + ri * int(cal(lg).gap)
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
	var day = cal_day(lg, "po", -1, di)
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


static func league_over(lg: Dictionary) -> bool:
	return not lg.champions.is_empty() and lg.champions[-1][0] == G.s.year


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


const OWNER_NAMES = {"win": "Win-now owner", "money": "Money-minded owner", "youth": "Youth-focused owner"}
const OWNER_NOTES = {"win": "Wants trophies now and judges you on results.", "money": "Watches the books: don't lose money.", "youth": "Wants young players in the team."}


static func set_goal():
	# the owner's goals for the season: a finishing position from the squad's strength (one step higher for a
	# win-now owner), and a second goal from the owner's personality
	var s = G.s
	var c = G.uc()
	var lg = s.leagues[c.lg]
	var ranks = lg.clubs.duplicate()
	ranks.sort_custom(func(a, b): return squad_strength(a) > squad_strength(b))
	var rk = ranks.find(c.id) + 1
	var gi = 4
	if rk <= 1: gi = 0
	elif rk <= 2: gi = 1
	elif rk <= 4: gi = 2
	elif rk <= 6: gi = 3
	var ow = str(c.get("owner", "win"))
	if ow == "win":
		gi = max(0, gi - 1) if rk <= 5 else gi
	var g = GOALS[gi].duplicate()
	if g[0] == "top7":
		g[2] = lg.clubs.size() - 1        # off the bottom in a league of any size
	# goals scale with the squad (Sudhi, 2026-12-19): the strongest sides are asked to reach the World Club
	# Championship, the weakest only to beat last season
	if g[0] == "final":
		var spots = G.wcc_spots(lg)
		g = ["wcc", "Qualify for the World Club Championship", spots]
	if gi == 4:
		var last = -1
		for hst in s.history:
			if int(hst.get("club", -1)) == c.id and int(hst.year) == s.year - 1:
				last = int(hst.finish)
		if last > 1:
			g = ["beat", "Beat last season's finish (%s)" % ordinal(last), last - 1]
	s.user.goal = {"key": g[0], "text": g[1], "need": g[2], "rank": rk, "year": s.year}
	var goals = [{"kind": "finish", "text": g[1], "need": g[2]}]
	match ow:
		"money":
			goals.append({"kind": "profit", "text": "Make a profit this season (building work not counted)", "start": int(c.get("bal_jan", c.balance))})
		"youth":
			goals.append({"kind": "youth", "text": "Play youngsters (23 or under): 25 appearances", "need": 25})
		_:
			var wn = clampi(10 - rk / 2, 6, 10)
			goals.append({"kind": "wins", "text": "Win at least %d league games" % wn, "need": wn})
	s.user["goals"] = goals
	var lines = []
	for x in goals:
		lines.append("•  " + x.text)
	G.msg("The owner's goals for %d" % s.year, "Your owner (%s) rates the squad the %s strongest in the %s and wants:\n\n%s\n\nMeet them and confidence grows. If confidence ever runs out, you are out of a job." % [OWNER_NAMES[ow].to_lower(), ordinal(rk), lg.name, "\n".join(lines)], "owner", null, true)


static func goal_status(x: Dictionary) -> Array:
	# -> [state, progress text]; state 2 beaten, 1 met / on track, 0 missed / behind
	var s = G.s
	var c = G.uc()
	var lg = s.leagues[c.lg]
	# a game or two in, nobody is behind yet: state 3 = too early to tell
	var early = lg.table[c.id].p < 4
	match str(x.kind):
		"finish":
			if early:
				return [3, "%s now" % ordinal(finish(c.id))] if lg.table[c.id].p > 0 else [3, "Season not started"]
			var fin = finish(c.id)
			var st = 0
			if fin <= x.need:
				st = 2 if fin <= max(1, x.need - 2) else 1
			return [st, "%s now" % ordinal(fin)]
		"wins":
			var w = lg.table[c.id].w
			if early:
				return [3, "%d won" % w]
			return [2 if w >= x.need + 2 else (1 if w >= x.need else 0), "%d won" % w]
		"profit":
			# running profit for the year: building work is an investment, so it does not count against you
			var d = 0
			for k in c.fin.income: d += int(c.fin.income[k])
			for k in c.fin.spend:
				if k != "Building work": d -= int(c.fin.spend[k])
			return [2 if d > 2000000 else (1 if d >= 0 else 0), "%s %s" % [G.money(abs(d)), "up" if d >= 0 else "down"]]
		"youth":
			var n = 0
			for pid in c.players:
				var p = s.players[pid]
				if G.age(p) <= 23 and p.st.has(s.year):
					n += p.st[s.year].m
			if early:
				return [3, "%d so far" % n]
			return [2 if n >= x.need + 15 else (1 if n >= x.need else 0), "%d so far" % n]
	return [1, ""]


static func goal_met(cid: int) -> int:
	# the season verdict over all goals -> 2 all met with one beaten, 1 all met, 0 one or more missed
	var goals = G.s.user.get("goals", [])
	if goals.is_empty():
		return 1
	var worst = 2
	var any2 = false
	for x in goals:
		var st = goal_status(x)[0]
		if st == 3: st = 1
		worst = min(worst, st)
		if st == 2: any2 = true
	if worst == 0:
		return 0
	return 2 if any2 else 1
