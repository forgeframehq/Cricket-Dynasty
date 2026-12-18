extends RefCounted
# The cricket world: generated players, franchises and leagues. Nothing here is real.
#
# A player carries ten ratings from 1 to 99:
#   batting  bp (against pace), bs (against spin), pw (power), rn (running), tm (temperament)
#   bowling  bw (skill: line, length, swing or turn), vr (variations), dt (death bowling: yorkers, slower balls)
#   fielding fd (catching and ground fielding), kp (wicket-keeping)
# plus a batting hand, a bowling style (pace or spin, or none), a role, traits, age, potential, form and confidence.

const NM = preload("res://scripts/names.gd")

const ATTRS = ["bp", "bs", "pw", "rn", "tm", "bw", "vr", "dt", "fd", "kp"]
const ATTR_NAMES = {"bp": "vs Pace", "bs": "vs Spin", "pw": "Power", "rn": "Running", "tm": "Temperament", "bw": "Bowling", "vr": "Variations",
	"dt": "Death bowling", "fd": "Fielding", "kp": "Keeping"}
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
	# short label used in tables: OPN, ANC, FIN, WK, AR-P, AR-S, PACE, SPIN
	match p.role:
		"WK":
			return "WK"
		"BAT":
			return {"Opener": "OPN", "Anchor": "ANC", "Finisher": "FIN", "Tail": "BAT"}[bat_role(p)]
		"AR":
			return "AR-S" if is_spin(p) else "AR-P"
		_:
			return "SPIN" if is_spin(p) else "PACE"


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
	p.pot = clampi(o + int(head), o, 97)
	return p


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
		for ci in 8:
			var nick = ""
			for tries in 50:
				nick = NM.NICKS[r.randi() % NM.NICKS.size()]
				if not used_nicks.has(nick):
					break
			used_nicks[nick] = true
			var city = cities[ci]
			var cid = w.clubs.size()
			var c1 = NM.COLOURS[r.randi() % NM.COLOURS.size()]
			var c2 = NM.COLOURS[r.randi() % NM.COLOURS.size()]
			while c2 == c1:
				c2 = NM.COLOURS[r.randi() % NM.COLOURS.size()]
			var rep = TIER_Q[L.tier] + r.randf_range(-5, 5)
			var c = {"id": cid, "name": "%s %s" % [city, nick], "city": city, "nick": nick, "short": _short(city, nick), "lg": li,
				"c1": c1, "c2": c2, "rep": rep, "players": [], "purse": 0, "fans": 50.0,
				"ground": "%s %s" % [city, NM.GROUNDS[r.randi() % NM.GROUNDS.size()]], "fac": {"stadium": 1 + int(r.randi() % 2), "training": 1, "academy": 1, "medical": 1, "analytics": 1, "commercial": 1},
				"budget": int(L.purse * 0.35), "pitch": ["flat", "balanced", "balanced", "green", "turning"][r.randi() % 5]}
			if L.tier == 3:
				c.fac.stadium += 1
			lg.clubs.append(cid)
			w.clubs.append(c)
			_fill_squad(w, c, lg, r, year)
		w.leagues.append(lg)
	# unsigned players for the auctions: enough to fill every squad, with some left over
	for i in 420:
		var role = SQUAD_PLAN[r.randi() % SQUAD_PLAN.size()]
		var nat = NM.pick_nat(r)
		var q = r.randfn(59, 9)
		var p = make_player(r, w.next_pid, role[0], nat, q, year, role[1])
		w.players[p.id] = p
		w.next_pid += 1
		w.pool.append(p.id)
	return w


static func _short(city: String, nick: String) -> String:
	var parts = city.split(" ")
	var a = parts[0].substr(0, 2) if parts.size() == 1 else parts[0][0] + parts[-1][0]
	return (a + nick[0]).to_upper()


static func _fill_squad(w: Dictionary, c: Dictionary, lg: Dictionary, r: RandomNumberGenerator, year: int):
	var q0 = c.rep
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
			q += 5
			overseas += 1
		elif overseas < want_os and r.randf() < 0.18:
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
