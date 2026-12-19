extends RefCounted
# World Club Championship (Sudhi, 2026-12-19): sixteen franchises from every league meet each October.
#   Places: champion and runner-up from India, Australia, England and South Africa, the champion of each other
#   league, and one more for the league hosting that year (the host rotates). A league's results there move its
#   places up or down over the years (G.wcc_spots + s.wcc_shift): earned on the field, never a label.
#   Format: four groups of four (one round each), the group winners to the semi-finals, then the final.
#   Prize money goes to the bank, not the auction purse. Fixtures carry "wcc": true and stay out of league tables.

const SN = preload("res://scripts/season.gd")

const NAME = "World Club Championship"
const DRAW = [10, 3]
const GROUP_DAYS = [[10, 5], [10, 7], [10, 9]]
const SEMI_DAY = [10, 12]
const FINAL_DAY = [10, 15]
const GROUPS = ["A", "B", "C", "D"]
# dollars into the bank (shown in the player's currency)
const PRIZE = {"entry": 300000, "group_win": 150000, "match_win": 60000, "semi": 600000, "runner": 1000000, "champion": 2500000}


static func host(year: int) -> Dictionary:
	var lgs = G.s.leagues
	return lgs[(year * 7) % lgs.size()]


static func current():
	# this year's championship once drawn, else null
	var w = G.s.get("wcc")
	if w != null and int(w.year) == G.s.year:
		return w
	return null


static func qualifiers() -> Array:
	# -> [[cid, how], ...] sixteen sides from the season just played
	var s = G.s
	var out = []
	var taken = {}
	var hl = host(s.year)
	var order = {}
	for lg in s.leagues:
		var ids = lg.clubs.duplicate()
		ids.sort_custom(func(a, b): return SN.finish(a) < SN.finish(b))
		order[lg.id] = ids
		var n = G.wcc_spots(lg)
		for i in mini(n, ids.size()):
			var how = ["Champions", "Runners-up", "Third"][i] + " · " + lg.short
			out.append([ids[i], how])
			taken[ids[i]] = true
	# the host league's next side
	for cid in order[hl.id]:
		if not taken.has(cid):
			out.append([cid, "Host place · " + hl.short])
			taken[cid] = true
			break
	# keep it at sixteen: fill from the strongest leftover sides, or trim the weakest extra places
	if out.size() < 16:
		var rest = []
		for lg in s.leagues:
			for cid in order[lg.id].slice(0, 3):
				if not taken.has(cid):
					rest.append(cid)
		rest.sort_custom(func(a, b): return SN.squad_strength(a) > SN.squad_strength(b))
		for cid in rest:
			if out.size() >= 16:
				break
			out.append([cid, "Next best · " + s.leagues[s.clubs[cid].lg].short])
	while out.size() > 16:
		out.pop_back()
	return out


static func draw():
	# draw the groups: seeded by squad strength, kept apart from same-league sides where possible
	var s = G.s
	var q = qualifiers()
	q.sort_custom(func(a, b): return SN.squad_strength(a[0]) > SN.squad_strength(b[0]))
	var groups = [[], [], [], []]
	for pot in 4:
		var potq = q.slice(pot * 4, pot * 4 + 4)
		potq.shuffle()
		for e in potq:
			var best = -1
			for gi in 4:
				if groups[gi].size() > pot:
					continue
				var clash = false
				for o in groups[gi]:
					if s.clubs[o].lg == s.clubs[e[0]].lg:
						clash = true
				if best < 0 or not clash:
					best = gi
					if not clash:
						break
			groups[best].append(e[0])
	var how = {}
	for e in q:
		how[e[0]] = e[1]
	var tbl = {}
	for e in q:
		tbl[e[0]] = SN.new_row()
	var w = {"year": s.year, "host": host(s.year).short, "groups": groups, "how": how, "table": tbl, "ko": {}, "done": false}
	s["wcc"] = w
	# group fixtures: one round each, at the higher seed's ground
	var y = s.year
	var pairs = [[[0, 3], [1, 2]], [[0, 2], [3, 1]], [[0, 1], [2, 3]]]
	for gi in 4:
		var g = groups[gi]
		for rd in 3:
			for pp in pairs[rd]:
				if pp[0] < g.size() and pp[1] < g.size():
					_add(g[pp[0]], g[pp[1]], "Group " + GROUPS[gi], G.ymd(y, GROUP_DAYS[rd][0], GROUP_DAYS[rd][1]), rd + 1)
	for cid in how:
		s.clubs[cid].balance += PRIZE.entry
		G._fin(s.clubs[cid], "income", "Championship prize money", PRIZE.entry)
	var u = s.user.club
	var names = []
	for gi in 4:
		var nm = []
		for cid in groups[gi]:
			nm.append(s.clubs[cid].name)
		names.append("Group %s: %s" % [GROUPS[gi], ", ".join(nm)])
	if how.has(u) and not s.user.sacked:
		G.msg("We are in the " + NAME, "%s qualified (%s). Hosted this year by the %s.\n\n%s\n\nGroup winners go to the semi-finals." % [s.clubs[u].name, how[u], host(y).name, "\n".join(names)], "trophy", null, true)
	else:
		G.msg("The %s draw" % NAME, "Sixteen franchises from every league, hosted this year by the %s.\n\n%s" % [host(y).name, "\n".join(names)], "league")
	G.build_index()


static func _add(h: int, a: int, stage: String, day: int, rd: int):
	var s = G.s
	s.fixtures.append({"id": s.fixtures.size(), "lg": s.clubs[h].lg, "day": day, "h": h, "a": a, "played": false, "stage": stage,
		"res": null, "round": rd, "wcc": true})


static func group_of(cid: int) -> int:
	var w = G.s.get("wcc")
	if w == null:
		return -1
	for gi in 4:
		if cid in w.groups[gi]:
			return gi
	return -1


static func standings(gi: int) -> Array:
	var w = G.s.wcc
	var ids = w.groups[gi].duplicate()
	ids.sort_custom(func(a, b):
		var ta = w.table[a]
		var tb = w.table[b]
		if ta.pts != tb.pts:
			return ta.pts > tb.pts
		return SN.nrr(ta) > SN.nrr(tb))
	return ids


static func after(f: Dictionary, m):
	# a championship match has been played
	var s = G.s
	var w = s.wcc
	var win = f.res.win_cid
	var lose = f.h if win == f.a else f.a
	s.clubs[win].balance += PRIZE.match_win
	G._fin(s.clubs[win], "income", "Championship prize money", PRIZE.match_win)
	var pts = s.get("wcc_pts", {})
	var wl = s.leagues[s.clubs[win].lg].short
	pts[wl] = pts.get(wl, 0.0) + 1.0
	s["wcc_pts"] = pts
	if f.stage.begins_with("Group"):
		var i0 = m.inns[0]
		var i1 = m.inns[1]
		for k in 2:
			var bat = i0 if i0.bat == k else i1
			var bowl = i1 if i0.bat == k else i0
			var t = w.table[f.h if k == 0 else f.a]
			t.p += 1
			t.rf += bat.runs
			t.bf += 120 if bat.wkts >= 10 else bat.balls
			t.ra += bowl.runs
			t.bb += 120 if bowl.wkts >= 10 else bowl.balls
			if m.result.winner == k:
				t.w += 1
				t.pts += 2
			else:
				t.l += 1
		_maybe_semis()
		return
	w.ko[f.stage] = win
	w.ko[f.stage + "_l"] = lose
	if f.stage.begins_with("Semi") and w.ko.has("Semi-final 1") and w.ko.has("Semi-final 2") and not w.ko.has("final_set"):
		w.ko["final_set"] = true
		_add(w.ko["Semi-final 1"], w.ko["Semi-final 2"], "Final", G.ymd(s.year, FINAL_DAY[0], FINAL_DAY[1]), 0)
		G.build_index()
		G.news("%s final: %s v %s" % [NAME, s.clubs[w.ko["Semi-final 1"]].name, s.clubs[w.ko["Semi-final 2"]].name])
	if f.stage == "Final":
		_finish(win, lose, f)


static func _maybe_semis():
	var s = G.s
	var w = s.wcc
	if w.ko.has("semis_set"):
		return
	for f in s.fixtures:
		if f.get("wcc", false) and f.stage.begins_with("Group") and not f.played:
			return
	w.ko["semis_set"] = true
	var top = []
	for gi in 4:
		var st = standings(gi)
		top.append(st[0])
		s.clubs[st[0]].balance += PRIZE.group_win
		G._fin(s.clubs[st[0]], "income", "Championship prize money", PRIZE.group_win)
	var day = G.ymd(s.year, SEMI_DAY[0], SEMI_DAY[1])
	_add(top[0], top[3], "Semi-final 1", day, 0)
	_add(top[1], top[2], "Semi-final 2", day, 0)
	G.build_index()
	var u = s.user.club
	if u in top:
		G.msg("Into the semi-finals", "%s won their group and play in the %s semi-finals on %s." % [s.clubs[u].name, NAME, G.short_date(day)], "trophy", null, true)
	elif w.how.has(u):
		G.msg("Out of the " + NAME, "%s did not win their group. Group winners: %s." % [s.clubs[u].name, ", ".join(top.map(func(c): return s.clubs[c].name))], "league", null, true)


static func _finish(win: int, lose: int, f: Dictionary):
	var s = G.s
	var w = s.wcc
	w.done = true
	w["champion"] = win
	w["runner"] = lose
	for sf in ["Semi-final 1_l", "Semi-final 2_l"]:
		var c = s.clubs[w.ko[sf]]
		c.balance += PRIZE.semi
		G._fin(c, "income", "Championship prize money", PRIZE.semi)
	s.clubs[lose].balance += PRIZE.runner
	G._fin(s.clubs[lose], "income", "Championship prize money", PRIZE.runner)
	s.clubs[win].balance += PRIZE.champion
	G._fin(s.clubs[win], "income", "Championship prize money", PRIZE.champion)
	s.clubs[win]["wcc_titles"] = s.clubs[win].get("wcc_titles", []) + [s.year]
	s.clubs[win].rep = minf(100.0, s.clubs[win].rep + 2.0)
	var past = s.get("wcc_past", [])
	past.append([s.year, win, lose, w.host])
	s["wcc_past"] = past
	G.news("%s are world club champions" % s.clubs[win].name)
	var u = s.user.club
	if win == u:
		s.user.trophies.append({"year": s.year, "title": NAME, "club": s.clubs[win].name})
		s.user.conf = minf(100.0, s.user.conf + 10.0)
		s.user.rep = minf(100.0, s.user.rep + 6.0)
		G.conf_log("World champions")
		G.msg("WORLD CHAMPIONS!", "%s have won the %s! %s" % [s.clubs[win].name, NAME, f.res.text], "trophy", null, true)
		G.scrap("World champions", "%s won the %s %d" % [s.clubs[win].name, NAME, s.year])
	elif lose == u:
		G.msg("Beaten in the final", "%s lost the %s final. %s" % [s.clubs[u].name, NAME, f.res.text], "league", null, true)
	_coefficient()


static func _coefficient():
	# places follow results: wins per side over the last three championships (s.wcc_pts keeps a rolling sum).
	# The best one-place league takes a second place from the weakest two-place league when it has done better.
	var s = G.s
	var hist = s.get("wcc_hist", [])
	hist.append(s.get("wcc_pts", {}).duplicate())
	while hist.size() > 3:
		hist.pop_front()
	s["wcc_hist"] = hist
	s["wcc_pts"] = {}
	if hist.size() < 3:
		return
	var avg = {}
	for lg in s.leagues:
		var tot = 0.0
		for h in hist:
			tot += h.get(lg.short, 0.0)
		avg[lg.short] = tot / (hist.size() * G.wcc_spots(lg))
	var best_one = ""
	var worst_two = ""
	for lg in s.leagues:
		var n = G.wcc_spots(lg)
		if n == 1 and (best_one == "" or avg[lg.short] > avg[best_one]):
			best_one = lg.short
		if n >= 2 and (worst_two == "" or avg[lg.short] < avg[worst_two]):
			worst_two = lg.short
	if best_one != "" and worst_two != "" and avg[best_one] > avg[worst_two] + 0.5:
		var sh = s.get("wcc_shift", {})
		sh[best_one] = sh.get(best_one, 0) + 1
		sh[worst_two] = sh.get(worst_two, 0) - 1
		s["wcc_shift"] = sh
		G.news("Championship places: %s earn a second place, %s drop to one" % [best_one, worst_two])
