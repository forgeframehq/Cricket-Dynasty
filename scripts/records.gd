extends RefCounted
# All-time records and the hall of fame (Sudhi, 2026-12-19).
# Records are worked out from every player's season stats (p.st[year]), retired players included.
# Hall of fame: retired greats of the game are there from the start (stars.gd LEGENDS rated 4.5 and up);
# players who retire during a career go in when their franchise numbers are big enough.

const STARS = preload("res://scripts/stars.gd")

const HOF_RUNS = 2500
const HOF_WKTS = 110


static func career(p: Dictionary) -> Dictionary:
	var t = {"m": 0, "r": 0, "b": 0, "wk": 0, "bb": 0, "rc": 0, "6": 0, "100": 0, "50": 0, "pom": 0, "hs": 0, "best": [0, 0], "ct": 0}
	for y in p.get("st", {}):
		var st = p.st[y]
		for k in ["m", "r", "b", "wk", "bb", "rc", "6", "100", "50", "pom", "ct"]:
			t[k] += st.get(k, 0)
		t.hs = maxi(t.hs, int(st.get("hs", 0)))
		var b = st.get("best", [0, 0])
		if b[0] > t.best[0] or (b[0] == t.best[0] and b[0] > 0 and b[1] < t.best[1]):
			t.best = b
	return t


static func tables() -> Dictionary:
	# -> {title: [[pid, value text, sort value], ...]} the top five of each record
	var s = G.s
	var lists = {"Most runs": [], "Most wickets": [], "Most sixes": [], "Most hundreds": [], "Player of the match": [], "Highest score": [],
		"Best bowling": [], "Most runs in a season": [], "Most wickets in a season": []}
	for p in s.players.values():
		if p.get("st", {}).is_empty():
			continue
		var c = career(p)
		if c.r > 0: lists["Most runs"].append([p.id, str(c.r), c.r])
		if c.wk > 0: lists["Most wickets"].append([p.id, str(c.wk), c.wk])
		if c["6"] > 0: lists["Most sixes"].append([p.id, str(c["6"]), c["6"]])
		if c["100"] > 0: lists["Most hundreds"].append([p.id, str(c["100"]), c["100"]])
		if c.pom > 0: lists["Player of the match"].append([p.id, str(c.pom), c.pom])
		if c.hs > 0: lists["Highest score"].append([p.id, str(c.hs), c.hs])
		if c.best[0] > 0: lists["Best bowling"].append([p.id, "%d/%d" % c.best, c.best[0] * 1000 - c.best[1]])
		for y in p.st:
			var st = p.st[y]
			if st.get("r", 0) > 0: lists["Most runs in a season"].append([p.id, "%d (%d)" % [st.r, y], st.r])
			if st.get("wk", 0) > 0: lists["Most wickets in a season"].append([p.id, "%d (%d)" % [st.wk, y], st.wk])
	for k in lists:
		lists[k].sort_custom(func(a, b): return a[2] > b[2])
		lists[k] = lists[k].slice(0, 5)
	return lists


static func seed_hof(s: Dictionary):
	# greats who finished before the game begins (lookalike names, as everywhere)
	var hof = []
	for line in STARS.LEGENDS:
		var f = line.split("|")
		if f.size() >= 6 and float(f[5]) >= 4.5:
			hof.append({"name": "%s %s" % [f[0], f[1]], "nat": f[2], "year": 0, "why": "Great of the game", "pid": -1})
	s["hof"] = hof


static func induct(p: Dictionary):
	# a player retiring now: into the hall of fame if their numbers are big enough
	var s = G.s
	var c = career(p)
	var why = ""
	if c.r >= HOF_RUNS and c.wk >= HOF_WKTS / 2:
		why = "%d runs and %d wickets" % [c.r, c.wk]
	elif c.r >= HOF_RUNS:
		why = "%d runs" % c.r
	elif c.wk >= HOF_WKTS:
		why = "%d wickets" % c.wk
	var mvps = p.get("honours", []).filter(func(x): return "MVP" in str(x) or "Most Valuable" in str(x)).size()
	if why == "" and mvps >= 2:
		why = "%d MVP awards" % mvps
	if why == "":
		return
	var hof = s.get("hof", [])
	hof.append({"name": G.pfull(p), "nat": p.nat, "year": s.year, "why": why, "pid": p.id})
	s["hof"] = hof
	G.news("%s goes into the hall of fame" % G.pfull(p))
