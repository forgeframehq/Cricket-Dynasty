extends RefCounted
# The cricket world: generated players, franchises and leagues. Nothing here is real.
#
# A player carries ten ratings from 1 to 99:
#   batting  bp (against pace), bs (against spin), pw (power), rn (running), tm (temperament)
#   bowling  bw (skill: line, length, swing or turn), vr (variations), dt (death bowling: yorkers, slower balls)
#   fielding fd (catching and ground fielding), kp (wicket-keeping)
# plus a batting hand, a bowling style (pace or spin, or none), a role, traits, age, potential, form and confidence.

const NM = preload("res://scripts/names.gd")
const STARS = preload("res://scripts/stars.gd")
const BADGE = preload("res://scripts/widgets/badge.gd")

const ATTRS = ["bp", "bs", "pw", "rn", "tm", "bw", "vr", "dt", "fd", "kp"]
const ATTR_NAMES = {"bp": "vs Pace", "bs": "vs Spin", "pw": "Power", "rn": "Running", "tm": "Temperament", "bw": "Bowling", "vr": "Variations",
	"dt": "Death bowling", "fd": "Fielding", "kp": "Keeping"}
# What the player screen shows: twenty attributes on a 1-20 scale in four groups. The match engine works on the
# ten 0-99 composites in p.a, which are always worked out from these (sync) - change p.r, then call sync.
const R_GROUPS = [["Batting", ["tec", "pow", "tim", "run", "vpa", "vsp"]], ["Bowling", ["spd", "acc", "mov", "var", "dth"]],
	["Fielding", ["cat", "thr", "agi", "kee"]], ["Mental and physical", ["cmp", "tem", "ldr", "fit", "sta"]]]
const R_NAMES = {"tec": "Technique", "pow": "Power", "tim": "Timing", "run": "Running", "vpa": "Against pace", "vsp": "Against spin",
	"spd": "Pace", "acc": "Accuracy", "mov": "Movement", "var": "Variations", "dth": "Death bowling",
	"cat": "Catching", "thr": "Throwing", "agi": "Agility", "kee": "Keeping",
	"cmp": "Composure", "tem": "Temperament", "ldr": "Leadership", "fit": "Fitness", "sta": "Stamina"}
const R_SPIN_NAMES = {"spd": "Turn", "mov": "Drift"}

const PITCH_NAMES = {"flat": "Flat", "balanced": "Balanced", "green": "Seam-friendly", "turning": "Spin-friendly", "slow": "Slow"}
const PITCH_NOTES = {"flat": "A road: big totals, bowlers suffer.", "balanced": "A fair contest between bat and ball.",
	"green": "Grass on it: the seamers will enjoy the new ball.", "turning": "Dry and cracked: spinners grip and turn it.",
	"slow": "Two-paced: hard to time, slower balls and spin work."}

const ROLES = ["BAT", "WK", "AR", "BOWL"]
const ROLE_NAMES = {"BAT": "Batter", "WK": "Wicket-keeper", "AR": "All-rounder", "BOWL": "Bowler"}
const BAT_ROLES = ["Opener", "Anchor", "Finisher", "Tail"]
const PACE_STYLES = ["RF", "RFM", "RM", "LF", "LFM", "LM"]
const SPIN_STYLES = ["OB", "LB", "SLA", "LWS"]
const STYLE_NAMES = {"RF": "Right-arm fast", "RFM": "Right-arm fast-medium", "RM": "Right-arm medium", "LF": "Left-arm fast", "LFM": "Left-arm fast-medium",
	"LM": "Left-arm medium", "OB": "Off-spin", "LB": "Leg-spin", "SLA": "Left-arm orthodox", "LWS": "Left-arm wrist-spin", "": "Does not bowl"}
const TRAITS = {
	"spin_hitter": ["Spin hitter", "Attacks spin: more boundaries against spinners"],
	"pace_hitter": ["Pace hitter", "Uses the pace: more boundaries against quicks"],
	"death_hitter": ["Death hitter", "Clears the rope in the last four overs"],
	"pp_hitter": ["Powerplay hitter", "Goes hard while the field is up"],
	"ice": ["Ice cool", "Steady in a tight chase"],
	"big_match": ["Big-match player", "Lifts in the playoffs"],
	"yorker": ["Yorker specialist", "Hits the blockhole at the death"],
	"mystery": ["Mystery spinner", "Hard to read: more wickets in the middle overs"],
	"swing": ["Swing bowler", "Moves the new ball: wickets in the powerplay"],
	"gun_fielder": ["Gun fielder", "Takes the hard catches and saves runs"],
	"enforcer": ["Enforcer", "Bowls the short ball well"],
	"finisher": ["Finisher", "Stays to the end in a chase"],
}
const BAT_TRAITS = ["spin_hitter", "pace_hitter", "death_hitter", "pp_hitter", "ice", "big_match", "finisher", "gun_fielder"]
const BOWL_TRAITS = ["yorker", "swing", "enforcer", "big_match", "gun_fielder"]
const SPIN_TRAITS = ["mystery", "big_match", "gun_fielder"]

# league tier -> centre of the squad's quality
const TIER_Q = {1: 58.0, 2: 65.0, 3: 71.0}


static func clampi99(v: float) -> int:
	return clampi(int(round(v)), 1, 99)


static func bat_ovr(p: Dictionary) -> int:
	var a = p.a
	return clampi99((a.bp + a.bs) * 0.5 * 0.55 + a.pw * 0.22 + a.tm * 0.15 + a.rn * 0.08)


static func bowl_ovr(p: Dictionary) -> int:
	if p.style == "":
		return clampi99(p.a.bw * 0.5)
	var a = p.a
	return clampi99(a.bw * 0.6 + a.vr * 0.2 + a.dt * 0.2)


static func ovr(p: Dictionary) -> int:
	match p.role:
		"BAT":
			return bat_ovr(p)
		"WK":
			return clampi99(bat_ovr(p) * 0.8 + p.a.kp * 0.2)
		"BOWL":
			return bowl_ovr(p)
		_:
			var b = bat_ovr(p)
			var w = bowl_ovr(p)
			return clampi99(max(b, w) * 0.62 + min(b, w) * 0.38 + 3)


static func _s(x: float) -> int:
	return clampi99(x * 5.0 - 2.0)


static func sync(p: Dictionary):
	var r = p.r
	p.a = {"bp": _s(0.25 * r.tec + 0.2 * r.tim + 0.55 * r.vpa), "bs": _s(0.25 * r.tec + 0.2 * r.tim + 0.55 * r.vsp),
		"pw": _s(0.75 * r.pow + 0.25 * r.tim), "rn": _s(0.7 * r.run + 0.3 * r.agi), "tm": _s(0.5 * r.tem + 0.5 * r.cmp),
		"bw": _s(0.3 * r.spd + 0.45 * r.acc + 0.25 * r.mov), "vr": _s(0.75 * r["var"] + 0.25 * r.mov), "dt": _s(0.65 * r.dth + 0.35 * r.acc),
		"fd": _s(0.45 * r.cat + 0.3 * r.thr + 0.25 * r.agi), "kp": _s(r.kee)}


static func derive_r(p: Dictionary, rg: RandomNumberGenerator):
	# the 1-20 attributes from freshly generated composites, with some spread so no two players read the same
	var a = p.a
	var f = func(v: float) -> float: return clampf(v / 5.0 + 0.4 + rg.randfn(0, 1.1), 1.0, 20.0)
	var age = 2027 - p.born
	p["r"] = {"tec": f.call((a.bp + a.bs) * 0.5), "pow": f.call(a.pw), "tim": f.call((a.bp + a.bs + a.pw) / 3.0), "run": f.call(a.rn),
		"vpa": f.call(a.bp), "vsp": f.call(a.bs), "spd": f.call(a.bw), "acc": f.call(a.bw), "mov": f.call(a.bw - 3), "var": f.call(a.vr),
		"dth": f.call(a.dt), "cat": f.call(a.fd), "thr": f.call(a.fd), "agi": f.call((a.fd + a.rn) * 0.5), "kee": f.call(a.kp),
		"cmp": f.call(a.tm), "tem": f.call(a.tm), "ldr": clampf(rg.randfn(8 + min(8, max(0, age - 22)) * 0.6, 3), 1, 20),
		"fit": clampf(rg.randfn(14 - max(0, age - 30) * 0.5, 2.5), 1, 20), "sta": clampf(rg.randfn(13 + (1.5 if p.role == "BOWL" else 0.0), 2.5), 1, 20)}
	sync(p)


static func band(v: float) -> Color:
	# FM-style colour bands for 1-20 attributes
	if v >= 15.5: return Color("2ee59d")
	if v >= 12.5: return Color("b6e354")
	if v >= 9.5: return Color("f6ad3c")
	if v >= 6.5: return Color("f08a5d")
	return Color("ff5c72")


static func is_spin(p: Dictionary) -> bool:
	return p.style in SPIN_STYLES


static func is_pace(p: Dictionary) -> bool:
	return p.style in PACE_STYLES


static func bat_role(p: Dictionary) -> String:
	var a = p.a
	var b = bat_ovr(p)
	if b < 46:
		return "Tail"
	if a.pw >= a.tm + 8 and a.pw >= 60:
		return "Finisher"
	if a.bp >= a.bs and a.tm >= 55 and a.pw >= 50:
		return "Opener"
	return "Anchor"


static func role_label(p: Dictionary) -> String:
	# the role tag in tables, as in EA Cricket and TV graphics (Sudhi, 2026-12-19): BAT, BOWL, AR, WK
	return {"BAT": "BAT", "WK": "WK", "AR": "AR", "BOWL": "BOWL"}.get(p.role, p.role)


static func role_long(p: Dictionary) -> String:
	# the role in words, for the line under a name: Opener, Finisher, Spin all-rounder, Pace bowler...
	match p.role:
		"WK":
			return "Wicket-keeper"
		"BAT":
			return {"Opener": "Opener", "Anchor": "Top-order batter", "Finisher": "Finisher", "Tail": "Batter"}[bat_role(p)]
		"AR":
			return "Spin all-rounder" if is_spin(p) else "Pace all-rounder"
		_:
			return "Spin bowler" if is_spin(p) else "Pace bowler"


static func role_sort(p: Dictionary) -> int:
	# squad order: openers, top order, finishers, keepers, all-rounders, pace, spin
	return ["Opener", "Top-order batter", "Finisher", "Batter", "Wicket-keeper", "Pace all-rounder", "Spin all-rounder", "Pace bowler", "Spin bowler"].find(role_long(p))


static func make_player(r: RandomNumberGenerator, id: int, role: String, nat: String, q: float, year: int, kind := "") -> Dictionary:
	# q is the rough overall wanted (40-95); kind picks pace or spin for bowlers and all-rounders
	var nm = NM.person(nat, r)
	var age = r.randi_range(19, 34)
	if r.randf() < 0.15:
		age = r.randi_range(17, 21)
	var p = {"id": id, "fn": nm[0], "ln": nm[1], "nat": nat, "born": year - age, "role": role, "hand": "L" if r.randf() < 0.27 else "R",
		"style": "", "a": {}, "pot": 0, "traits": [], "form": 50.0, "conf": 55.0, "inj": 0, "club": -1, "price": 0, "years": 0, "st": {}, "career": {},
		"morale": 60.0, "fit": 100.0, "hist": []}
	var a = {}
	var g = func(m: float, sd := 7.0) -> int: return clampi99(r.randfn(m, sd))
	var lo = 22.0
	match role:
		"BAT":
			a = {"bp": g.call(q + 2), "bs": g.call(q - 1), "pw": g.call(q - 2, 10), "rn": g.call(q - 6, 10), "tm": g.call(q - 2, 10),
				"bw": g.call(lo + 6, 10), "vr": g.call(lo, 8), "dt": g.call(lo, 8), "fd": g.call(q - 8, 10), "kp": g.call(15, 6)}
		"WK":
			a = {"bp": g.call(q), "bs": g.call(q - 1), "pw": g.call(q - 4, 10), "rn": g.call(q - 6, 10), "tm": g.call(q - 4, 10),
				"bw": g.call(lo - 4, 6), "vr": g.call(lo - 4, 6), "dt": g.call(lo - 4, 6), "fd": g.call(q - 6, 8), "kp": g.call(q + 4, 6)}
		"AR":
			a = {"bp": g.call(q - 7), "bs": g.call(q - 7), "pw": g.call(q - 4, 10), "rn": g.call(q - 6, 10), "tm": g.call(q - 9, 10),
				"bw": g.call(q - 5), "vr": g.call(q - 9, 9), "dt": g.call(q - 10, 10), "fd": g.call(q - 6, 10), "kp": g.call(15, 6)}
		_:
			a = {"bp": g.call(lo + 12, 9), "bs": g.call(lo + 10, 9), "pw": g.call(lo + 14, 12), "rn": g.call(lo + 12, 10), "tm": g.call(lo + 14, 10),
				"bw": g.call(q + 3), "vr": g.call(q - 3, 9), "dt": g.call(q - 4, 10), "fd": g.call(q - 10, 10), "kp": g.call(12, 5)}
	p.a = a
	if role == "AR" or role == "BOWL":
		var spin = kind == "spin" or (kind == "" and r.randf() < 0.4)
		if spin:
			p.style = SPIN_STYLES[r.randi() % 4] if r.randf() < 0.85 else "LWS"
			if p.style == "LWS" and r.randf() < 0.6:
				p.style = "LB"
			p.a.dt = clampi99(p.a.dt - 6)
		else:
			p.style = PACE_STYLES[r.randi() % 6]
	elif r.randf() < 0.3:
		# part-timers: batters who can turn an arm over
		p.style = ["OB", "RM", "LB", "SLA"][r.randi() % 4]
		p.a.bw = clampi99(p.a.bw + 14)
	# traits
	var pool = BAT_TRAITS if role in ["BAT", "WK"] else (SPIN_TRAITS if is_spin(p) else BOWL_TRAITS)
	if role == "AR":
		pool = BAT_TRAITS + (SPIN_TRAITS if is_spin(p) else BOWL_TRAITS)
	var nt = 0
	var o = ovr(p)
	if o >= 66: nt = 1
	if o >= 78 and r.randf() < 0.5: nt = 2
	for i in nt:
		var t = pool[r.randi() % pool.size()]
		if not t in p.traits:
			p.traits.append(t)
	if "yorker" in p.traits: p.a.dt = clampi99(p.a.dt + 8)
	if "mystery" in p.traits: p.a.vr = clampi99(p.a.vr + 8)
	if "gun_fielder" in p.traits: p.a.fd = clampi99(p.a.fd + 10)
	# potential: young players have room to grow
	var head = 0.0
	if age <= 21: head = r.randf_range(6, 20)
	elif age <= 24: head = r.randf_range(3, 12)
	elif age <= 27: head = r.randf_range(0, 6)
	derive_r(p, r)
	o = ovr(p)
	p.pot = clampi(o + int(head), o, 97)
	return p


static func can_keep(p: Dictionary) -> bool:
	# only a wicket-keeper keeps (Sudhi 2026-12-22: a spin bowler can't be made the keeper)
	return p.role == "WK"


static func unique_names(w: Dictionary, r: RandomNumberGenerator):
	# no two players share a full name: lookalike stars keep theirs, made-up players are named again
	var seen = {}
	var ids = w.players.keys()
	ids.sort_custom(func(x, y): return (1 if w.players[x].get("star", false) else 0) > (1 if w.players[y].get("star", false) else 0))
	for id in ids:
		var p = w.players[id]
		if not p.has("fn"):
			continue
		var full = "%s %s" % [p.fn, p.ln]
		if seen.has(full) and not p.get("star", false):
			for t in 40:
				var nm = NM.person(p.nat, r)
				var f2 = "%s %s" % [nm[0], nm[1]]
				if not seen.has(f2):
					p.fn = nm[0]
					p.ln = nm[1]
					full = f2
					break
		seen[full] = true


static func value(p: Dictionary, year: int) -> int:
	# auction worth in dollars: rises steeply with quality, falls with age past 31
	var o = float(ovr(p))
	var age = year - p.born
	var v = pow(max(0.0, o - 40.0) / 50.0, 3.0) * 2400000.0 + 20000.0
	if age <= 23:
		v *= 1.0 + (p.pot - o) * 0.025
	if age >= 32:
		v *= max(0.35, 1.0 - (age - 31) * 0.12)
	v *= 0.85 + float(p.form) / 333.0
	return int(round(v / 10000.0)) * 10000


const SQUAD_PLAN = [["BAT", ""], ["BAT", ""], ["BAT", ""], ["BAT", ""], ["BAT", ""], ["BAT", ""], ["WK", ""], ["WK", ""],
	["AR", "pace"], ["AR", "pace"], ["AR", "spin"], ["AR", "spin"], ["BOWL", "pace"], ["BOWL", "pace"], ["BOWL", "pace"], ["BOWL", "pace"],
	["BOWL", "pace"], ["BOWL", "spin"], ["BOWL", "spin"], ["BOWL", "spin"]]


# the players each franchise keeps going into the first auction (the rest of the twenty-five places are bought)
const CORE = [0, 1, 2, 3, 6, 8, 10, 12, 13, 14, 17, 18, 5, 11, 16]


static func new_world(r: RandomNumberGenerator, year: int) -> Dictionary:
	# -> {"leagues": [...], "clubs": [...], "players": {id: p}, "pool": [ids of unsigned players]}
	var w = {"leagues": [], "clubs": [], "players": {}, "pool": [], "next_pid": 1}
	var used_nicks = {}
	for li in NM.LEAGUES.size():
		var L = NM.LEAGUES[li]
		var lg = {"id": li, "name": L.name, "short": L.short, "country": L.country, "tier": L.tier, "purse": L.purse,
			"overseas_xi": L.overseas_xi, "overseas_squad": L.overseas_squad, "clubs": [], "champions": []}
		var cities = L.cities.duplicate()
		for k in cities.size():
			var j = r.randi() % cities.size()
			var t = cities[k]
			cities[k] = cities[j]
			cities[j] = t
		var fr = NM.FRANCHISES.get(L.short, [])
		var n_clubs = fr.size() if fr.size() >= 4 else 8
		for ci in n_clubs:
			var F = fr[ci] if ci < fr.size() else {}
			var nick = F.get("nick", "")
			if nick == "":
				for tries in 50:
					nick = NM.NICKS[r.randi() % NM.NICKS.size()]
					if not used_nicks.has(nick):
						break
			used_nicks[nick] = true
			var city = F.get("city", cities[ci])
			var place = F.get("place", city)
			var cid = w.clubs.size()
			var c1 = F.get("c1", NM.COLOURS[r.randi() % NM.COLOURS.size()])
			var c2 = F.get("c2", NM.COLOURS[r.randi() % NM.COLOURS.size()])
			while c2 == c1:
				c2 = NM.COLOURS[r.randi() % NM.COLOURS.size()]
			# rep = prestige (income, fans, owner hopes, job offers); str = how good the starting squad is
			var rep = TIER_Q[L.tier] + r.randf_range(-5, 5)
			var sq = rep
			if F.has("pre"):
				rep = TIER_Q[L.tier] + (F.pre - 80.0) * 0.4 + r.randf_range(-1, 1)
				sq = TIER_Q[L.tier] + (F.str - 82.0) * 0.45
			var c = {"id": cid, "name": "%s %s" % [place, nick], "city": city, "nick": nick, "short": F.get("key", _short(place, nick)), "lg": li,
				"c1": c1, "c2": c2, "rep": rep, "str": sq, "players": [], "purse": 0, "fans": clampf(F.get("pre", 62) * 0.75, 20.0, 80.0),
				"founded": F.get("founded", year - 10), "key": F.get("key", ""), "place": place,
				"ground": NM.STADIUMS.get(F.get("key", ""), "%s %s" % [city, NM.GROUNDS[r.randi() % NM.GROUNDS.size()]]), "fac": {"stadium": 1 + int(r.randi() % 2), "training": 1, "academy": 1, "medical": 1, "analytics": 1, "commercial": 1},
				"budget": int(L.purse * 0.35), "pitch": ["flat", "balanced", "balanced", "green", "turning", "slow"][r.randi() % 6]}
			if L.tier == 3:
				c.fac.stadium += 1
			if F.get("pre", 0) >= 90:
				c.fac.stadium += 1
				c.fac.commercial += 1
			lg.clubs.append(cid)
			w.clubs.append(c)
			_fill_squad(w, c, lg, r, year)
		_past_finals(w, lg, L.short, year)
		w.leagues.append(lg)
	# unsigned players for the auctions: enough to fill every squad, with some left over
	for i in maxi(420, w.clubs.size() * 12):
		var role = SQUAD_PLAN[r.randi() % SQUAD_PLAN.size()]
		var nat = NM.pick_nat(r)
		var q = r.randfn(59, 9)
		var p = make_player(r, w.next_pid, role[0], nat, q, year, role[1])
		w.players[p.id] = p
		w.next_pid += 1
		w.pool.append(p.id)
	if STARS.ENABLED:
		apply_stars(w, r, year)
		place_stars(w, r, year)
	tune_strength(w, r)
	unique_names(w, r)
	BADGE.assign(w.clubs)
	assign_codes(w)
	return w


static func revive(w: Dictionary, cid: int, F: Dictionary, r: RandomNumberGenerator, year: int):
	# swap franchise cid for a classic side (names.gd CLASSICS): a new identity, a weak squad of its own, a full
	# purse, and the old side's stars back in the auction pool for everyone to bid on
	var c = w.clubs[cid]
	var lg = w.leagues[c.lg]
	for pid in c.players.duplicate():
		var p = w.players[pid]
		p.club = -1
		p.years = 0
		w.pool.append(pid)
	c.players = []
	c.name = "%s %s" % [F.place, F.nick]
	c.place = F.place
	c.city = F.city
	c.nick = F.nick
	c.short = F.key
	c.key = F.key
	c.c1 = F.c1
	c.c2 = F.c2
	c.founded = F.founded
	c["classic"] = F.was
	c.ground = NM.STADIUMS.get(F.key, "%s %s" % [F.city, NM.GROUNDS[r.randi() % NM.GROUNDS.size()]])
	c.rep = TIER_Q[lg.tier] + (F.pre - 80.0) * 0.4
	c.str = TIER_Q[lg.tier] + (F.str - 82.0) * 0.45
	c.fans = clampf(F.pre * 0.75, 20.0, 80.0)
	_fill_squad(w, c, lg, r, year)
	_past_finals(w, lg, lg.short, year)
	BADGE.assign(w.clubs)
	assign_codes(w)


static func top11(w: Dictionary, c: Dictionary) -> float:
	var o = c.players.map(func(pid): return float(ovr(w.players[pid])))
	o.sort()
	o.reverse()
	var t = 0.0
	for i in mini(11, o.size()):
		t += o[i]
	return t / max(1, mini(11, o.size()))


static func tune_strength(w: Dictionary, r: RandomNumberGenerator):
	# squads end up in the order of the franchises' starting strength (names.gd str): each squad is lifted or
	# lowered a little towards its target, so the champions start strongest and the rebuilding sides weaker
	for lg in w.leagues:
		var cs = lg.clubs.map(func(cid): return w.clubs[cid]).filter(func(c): return c.has("str") and c.get("key", "") != "")
		if cs.size() < 4:
			continue
		var fr = {}
		for F in NM.FRANCHISES.get(lg.short, []):
			fr[F.key] = F
		var mean_now = 0.0
		var mean_str = 0.0
		for c in cs:
			mean_now += top11(w, c)
			mean_str += fr[c.key].str
		mean_now /= cs.size()
		mean_str /= cs.size()
		for c in cs:
			var target = mean_now + (fr[c.key].str - mean_str) * 0.55
			var d = clampf(target - top11(w, c), -8.0, 8.0)
			if absf(d) < 0.3:
				continue
			for pid in c.players:
				var p = w.players[pid]
				for k in ATTRS:
					p.a[k] = clampi99(p.a[k] + d)
				p.pot = clampi(p.pot + int(d), ovr(p), 97)
				derive_r(p, r)


static func _past_finals(w: Dictionary, lg: Dictionary, short: String, year: int):
	# the roll of honour before the first season (names.gd PAST_FINALS), with title counts on the clubs
	var by_key = {}
	for cid in lg.clubs:
		by_key[w.clubs[cid].key] = cid
	var pick = func(keys: String) -> int:
		for k in keys.split("|"):
			if by_key.has(k):
				return by_key[k]
		return -1
	lg.champions = []
	for cid in lg.clubs:
		w.clubs[cid].erase("titles")
	for f in NM.PAST_FINALS.get(short, []):
		var wcid = pick.call(f[1])
		if f[0] >= year or wcid < 0:
			continue
		lg.champions.append([f[0], wcid, pick.call(f[2])])
		w.clubs[wcid]["titles"] = w.clubs[wcid].get("titles", []) + [f[0]]


static func place_stars(w: Dictionary, r: RandomNumberGenerator, year: int):
	# lookalike stars start at the franchise that mirrors their real side (stars.gd TEAMS): they swap places with a
	# made-up player of the same role (an overseas one if the star is overseas there), so squad shapes hold
	var by_name = {}
	for pid in w.players:
		var p = w.players[pid]
		if p.get("star", false):
			by_name["%s %s" % [p.fn, p.ln]] = pid
	var by_key = {}
	for c in w.clubs:
		if c.get("key", "") != "":
			by_key[c.key] = c
	var placed = {}
	for key in STARS.TEAMS:
		if not by_key.has(key):
			continue
		var c = by_key[key]
		var lg = w.leagues[c.lg]
		# the best players first, so a full squad never leaves out a big name
		var names = STARS.TEAMS[key].filter(func(n): return by_name.has(n))
		names.sort_custom(func(a, b): return ovr(w.players[by_name[a]]) > ovr(w.players[by_name[b]]))
		for nm in names:
			if placed.has(nm):
				continue
			var sid = by_name[nm]
			placed[nm] = true
			var st = w.players[sid]
			if st.club == c.id:
				continue
			var os = overseas(st, lg)
			var best = -1
			var score = -1.0
			for pid in c.players:
				var p = w.players[pid]
				if p.get("star", false):
					continue
				var sc = 0.0
				if p.role == st.role: sc += 4
				if is_spin(p) == is_spin(st): sc += 1
				if overseas(p, lg) == os: sc += 3
				if sc > score:
					score = sc
					best = pid
			if os and _count_os(w, c, lg) >= lg.overseas_squad and (best < 0 or not overseas(w.players[best], lg)):
				continue
			var from = st.club
			if best < 0:
				if c.players.size() >= 18:
					continue
				# room in the squad: the star just joins
				_detach(w, sid)
				st.club = c.id
				c.players.append(sid)
			else:
				var other = w.players[best]
				_detach(w, sid)
				c.players.erase(best)
				c.players.append(sid)
				st.club = c.id
				other.club = from
				if from >= 0:
					w.clubs[from].players.append(best)
				else:
					w.pool.append(best)
			st.years = r.randi_range(1, 3)
			st["since"] = year - r.randi_range(0, 3)
			st.price = max(20000, int(value(st, year) * league_factor(lg) * r.randf_range(0.8, 1.1) / 10000.0) * 10000)
			if from >= 0:
				var fp = w.players[best] if best >= 0 else null
				if fp != null:
					fp.price = max(20000, int(value(fp, year) * league_factor(w.leagues[w.clubs[from].lg]) * r.randf_range(0.7, 1.1) / 10000.0) * 10000)
	for c in w.clubs:
		var lg = w.leagues[c.lg]
		var spent = 0
		for pid in c.players:
			spent += w.players[pid].price
		c.purse = max(lg.purse - spent, int(lg.purse * 0.08))


static func _count_os(w: Dictionary, c: Dictionary, lg: Dictionary) -> int:
	var n = 0
	for pid in c.players:
		if overseas(w.players[pid], lg):
			n += 1
	return n


static func _detach(w: Dictionary, pid: int):
	var p = w.players[pid]
	if p.club >= 0:
		w.clubs[p.club].players.erase(pid)
	else:
		w.pool.erase(pid)


static func _kind_of(role: String, style: String) -> String:
	if not role in ["AR", "BOWL"]:
		return ""
	return "spin" if style in SPIN_STYLES else "pace"


static func apply_stars(w: Dictionary, r: RandomNumberGenerator, year: int):
	# the lookalike players (stars.gd) take the place of made-up players of the same nation, role and kind
	# of bowling, closest in quality, so squads, overseas counts and the auction pool keep their shape
	var stars = []
	for line in STARS.PLAYERS:
		var st0 = STARS.parse(line)
		if "%s %s" % [st0.fn, st0.ln] in STARS.RETIRED:
			continue
		stars.append(st0)
	stars.sort_custom(func(a, b): return a.q > b.q)
	var used = {}
	var lgs = {}
	for c in w.clubs:
		lgs[c.id] = w.leagues[c.lg]
	for st in stars:
		var kind = _kind_of(st.role, st.style)
		var best = -1
		var gap = 999.0
		for pid in w.players:
			if used.has(pid):
				continue
			var p = w.players[pid]
			if p.role != st.role or p.nat != st.nat:
				continue
			if st.nat == "Pakistan" and p.club >= 0 and lgs[p.club].country == "India":
				continue
			if kind != "" and (is_spin(p) != (kind == "spin")):
				continue
			var d = abs(float(ovr(p)) - st.q)
			if d < gap:
				gap = d
				best = pid
		if best < 0:
			# nobody of that nation and role: a new player in the auction pool
			best = w.next_pid
			w.next_pid += 1
			w.players[best] = {"club": -1}
			w.pool.append(best)
		used[best] = true
		var old = w.players[best]
		# a few tries at the wanted quality, keep the closest
		var np = null
		for t in 5:
			var cand = make_player(r, best, st.role, st.nat, st.q + (st.q - 60.0) * 0.08, year, kind)
			if np == null or abs(ovr(cand) - st.q) < abs(ovr(np) - st.q):
				np = cand
		np.fn = st.fn
		np.ln = st.ln
		np.born = st.born
		np.hand = st.hand
		if st.style != "" and np.style != st.style:
			if st.role in ["BAT", "WK"]:
				np.a.bw = clampi99(np.a.bw + 14)     # a part-timer
			np.style = st.style
		elif st.style == "":
			np.style = ""
		np.traits = st.traits.duplicate()
		if "yorker" in np.traits: np.a.dt = clampi99(np.a.dt + 8)
		if "mystery" in np.traits: np.a.vr = clampi99(np.a.vr + 8)
		if "gun_fielder" in np.traits: np.a.fd = clampi99(np.a.fd + 10)
		derive_r(np, r)
		var o = ovr(np)
		var age = year - np.born
		var head = 0.0
		if age <= 21: head = r.randf_range(8, 20)
		elif age <= 24: head = r.randf_range(3, 12)
		elif age <= 27: head = r.randf_range(0, 5)
		np.pot = clampi(o + int(head), o, 97)
		np["star"] = true
		# keep the slot: franchise, contract and price
		np.club = old.get("club", -1)
		if np.club >= 0:
			np.years = old.get("years", 1)
			np["since"] = old.get("since", year)
			np.price = max(20000, int(value(np, year) * league_factor(lgs[np.club]) * r.randf_range(0.8, 1.1) / 10000.0) * 10000)
		w.players[best] = np
	# purses follow the new salaries
	for c in w.clubs:
		var lg = w.leagues[c.lg]
		var spent = 0
		for pid in c.players:
			spent += w.players[pid].price
		c.purse = max(lg.purse - spent, int(lg.purse * 0.08))


static func assign_codes(w: Dictionary):
	# broadcast codes, unique inside each league
	for lg in w.leagues:
		var taken = {}
		for cid in lg.clubs:
			var c = w.clubs[cid]
			c.short = NM.code(c.get("place", c.city), c.nick, taken)
			taken[c.short] = true


static func _short(city: String, nick: String) -> String:
	var parts = city.split(" ")
	var a = parts[0].substr(0, 2) if parts.size() == 1 else parts[0][0] + parts[-1][0]
	return (a + nick[0]).to_upper()


static func _fill_squad(w: Dictionary, c: Dictionary, lg: Dictionary, r: RandomNumberGenerator, year: int):
	var q0 = c.get("str", c.rep)
	var overseas = 0
	var want_os = lg.overseas_squad - 1 + r.randi() % 2
	var home = lg.country
	for i in SQUAD_PLAN.size():
		if not i in CORE:
			continue
		var sp = SQUAD_PLAN[i]
		var nat = home
		var q = r.randfn(q0 - 3, 7)
		# the best few slots are stars; overseas players are mostly in the strong slots
		if i in [0, 1, 8, 12, 17] and overseas < want_os and r.randf() < 0.8:
			nat = NM.pick_nat(r, home)
			while home == "India" and nat == "Pakistan":
				nat = NM.pick_nat(r, home)
			q += 5
			overseas += 1
		elif overseas < want_os and r.randf() < 0.18:
			nat = NM.pick_nat(r, home)
			while home == "India" and nat == "Pakistan":
				nat = NM.pick_nat(r, home)
			q += 2
			overseas += 1
		elif nat == "West Indies" and r.randf() < 0.1:
			nat = "USA"
		if i in [5, 7, 11, 16, 19]:
			q -= 6
		var p = make_player(r, w.next_pid, sp[0], nat, q, year, sp[1])
		p.club = c.id
		p.years = r.randi_range(1, 3)
		p["since"] = year - r.randi_range(0, 3)
		p.price = max(20000, int(value(p, year) * league_factor(lg) * r.randf_range(0.7, 1.2) / 10000.0) * 10000)
		w.players[p.id] = p
		w.next_pid += 1
		c.players.append(p.id)
	# the purse left is what the league allows minus what the squad costs
	var spent = 0
	for pid in c.players:
		spent += w.players[pid].price
	c.purse = max(lg.purse - spent, int(lg.purse * 0.08))


static func league_factor(lg: Dictionary) -> float:
	# prices in a smaller league are a fraction of the big league's
	return pow(float(lg.purse) / 14000000.0, 0.85)


static func overseas(p: Dictionary, lg: Dictionary) -> bool:
	return p.nat != lg.country
