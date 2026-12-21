extends RefCounted
# Backroom staff and scouting. Static functions working on G.s.
#
# s.staff: {id: {"id", "fn", "ln", "nat", "role", "stars" (1-5 in halves), "wage", "age", "ex" (former player's id or -1), "club"}}
# s.staff_pool: ids of staff without a franchise
# club.staff: {role: staff id or -1}; club.staff_budget: what the owner allows for wages this season
# s.user.scout_region: the region the head scout is covering ("" = none); s.user.know: {pid: 0..1}

const NM = preload("res://scripts/names.gd")
const W = preload("res://scripts/world.gd")
const STARS = preload("res://scripts/stars.gd")

const ROLES = ["bat", "bowl", "field", "physio", "scout"]
const ROLE_NAMES = {"bat": "Batting coach", "bowl": "Bowling coach", "field": "Fielding coach", "physio": "Physio", "scout": "Head scout"}
const ROLE_ICONS = {"bat": "target", "bowl": "zap", "field": "hand", "physio": "stethoscope", "scout": "search"}
const ROLE_NOTES = {"bat": "Batters improve faster.", "bowl": "Bowlers improve faster.", "field": "Fielding and keeping improve faster.",
	"physio": "Fewer injuries, quicker recoveries, fresher players after international duty.", "scout": "Learns the true ratings of players in the region you send him to."}
const REGIONS = {
	"South Asia": ["India", "Pakistan", "Sri Lanka", "Bangladesh", "Afghanistan", "Nepal"],
	"Australia and New Zealand": ["Australia", "New Zealand"],
	"Britain and Europe": ["England", "Scotland", "Ireland", "Netherlands"],
	"Africa": ["South Africa", "Zimbabwe"],
	"Caribbean and Americas": ["West Indies", "USA", "UAE"],
}


static func region_of(nat: String) -> String:
	for k in REGIONS:
		if nat in REGIONS[k]:
			return k
	return ""


static func wage(stars: float) -> int:
	return int(round(pow(stars, 1.7) * 45000.0 / 10000.0)) * 10000


static func make(r: RandomNumberGenerator, id: int, role: String, stars: float, ex = null) -> Dictionary:
	var nat = NM.pick_nat(r)
	var nm = NM.person(nat, r)
	var age = r.randi_range(34, 62)
	var exid = -1
	if ex != null:
		nat = ex.nat
		nm = [ex.fn, ex.ln]
		age = G.age(ex)
		exid = ex.id
	stars = clampf(round(stars * 2.0) / 2.0, 1.0, 5.0)
	return {"id": id, "fn": nm[0], "ln": nm[1], "nat": nat, "role": role, "stars": stars, "wage": wage(stars), "age": age, "ex": exid, "club": -1}


static func new_pool(r: RandomNumberGenerator) -> Dictionary:
	# -> {"staff": {...}, "pool": [...], "next": id}
	var out = {"staff": {}, "pool": [], "next": 1}
	for role in ROLES:
		for i in 14:
			var st = make(r, out.next, role, clampf(r.randfn(2.6, 0.9), 1.0, 4.5))
			out.staff[st.id] = st
			out.pool.append(st.id)
			out.next += 1
	# legends: the lookalike greats from stars.gd, or one made-up legend in each role
	if STARS.ENABLED:
		for line in STARS.LEGENDS:
			var L = STARS.parse_legend(line)
			var st = make(r, out.next, L.role, L.stars)
			st.fn = L.fn
			st.ln = L.ln
			st.nat = L.nat
			st.age = G.s.year - L.born if G.s != null and G.s.has("year") else 2027 - L.born
			st["legend"] = true
			out.staff[st.id] = st
			out.pool.append(st.id)
			out.next += 1
	else:
		for role in ROLES:
			var st = make(r, out.next, role, 5.0)
			out.staff[st.id] = st
			out.pool.append(st.id)
			out.next += 1
	return out


static func budget(c: Dictionary) -> int:
	# what the owner allows for staff wages: grows with the league and the franchise's reputation
	var tier = G.s.leagues[c.lg].tier
	var base = [0, 450000, 750000, 1200000][tier]
	return int(base * (0.75 + c.rep / 100.0 * 0.6) / 10000.0) * 10000


static func spend(c: Dictionary) -> int:
	var t = 0
	for role in ROLES:
		for sid in ids(c, role):
			t += G.s.staff[sid].wage
	return t


# Each job can hold two people (Sudhi, 2026-12-21): the head coach in c.staff and a second one in c.staff2.
# The second adds half of his stars on top, so two good coaches help more than one but cost two wages.
const SECOND_SHARE := 0.5


static func ids(c: Dictionary, role: String) -> Array:
	var out = []
	for d in [c.get("staff", {}), c.get("staff2", {})]:
		var sid = int(d.get(role, -1))
		if sid >= 0:
			out.append(sid)
	return out


static func stars(c: Dictionary, role: String) -> float:
	var a = int(c.get("staff", {}).get(role, -1))
	var b = int(c.get("staff2", {}).get(role, -1))
	var t = G.s.staff[a].stars if a >= 0 else 0.0
	if b >= 0:
		t += G.s.staff[b].stars * SECOND_SHARE
	return t


static func replace_slot(c: Dictionary, role: String) -> int:
	# where a new hire goes: an empty job first (head, then second), else in place of the weaker of the two
	var a = int(c.get("staff", {}).get(role, -1))
	var b = int(c.get("staff2", {}).get(role, -1))
	if a < 0: return 0
	if b < 0: return 1
	return 1 if G.s.staff[b].stars <= G.s.staff[a].stars else 0


static func _slot_dict(c: Dictionary, slot: int) -> Dictionary:
	if slot == 1:
		if not c.has("staff2"):
			c["staff2"] = {}
		return c.staff2
	return c.staff


static func hire(c: Dictionary, sid: int, slot := -1) -> String:
	var s = G.s
	var st = s.staff[sid]
	if st.club != -1:
		return "Already working for a franchise"
	if slot < 0:
		slot = replace_slot(c, st.role)
	var d = _slot_dict(c, slot)
	var old = int(d.get(st.role, -1))
	var room = c.staff_budget - spend(c) + (s.staff[old].wage if old >= 0 else 0)
	if st.wage > room:
		return "Over the staff budget: %s left" % G.money(max(0, room))
	if old >= 0:
		s.staff[old].club = -1          # replaced: back on the market (no stepping up, the new hire takes the job)
		s.staff_pool.append(old)
	d[st.role] = sid
	st.club = c.id
	s.staff_pool.erase(sid)
	return ""


static func fire(c: Dictionary, role: String, slot := 0):
	var s = G.s
	var d = _slot_dict(c, slot)
	var sid = int(d.get(role, -1))
	if sid < 0:
		return
	s.staff[sid].club = -1
	s.staff_pool.append(sid)
	d[role] = -1
	if slot == 0:
		# the second coach steps up to head the job
		var b = int(c.get("staff2", {}).get(role, -1))
		if b >= 0:
			c.staff[role] = b
			c.staff2[role] = -1


static func fill(c: Dictionary, max_stars := 5.0):
	# fill empty jobs with the best staff the budget allows
	var s = G.s
	var roles = ROLES.duplicate()
	roles.shuffle()
	for role in roles:
		if int(c.staff.get(role, -1)) >= 0:
			continue          # AI franchises (and empty user jobs) only fill the head job
		var empty = roles.filter(func(x): return int(c.staff.get(x, -1)) < 0).size()
		var share = (c.staff_budget - spend(c)) / max(1, empty)
		var best = -1
		for sid in s.staff_pool:
			var st = s.staff[sid]
			if st.role == role and st.wage <= share and st.stars <= max_stars and (best == -1 or st.stars > s.staff[best].stars):
				best = sid
		if best >= 0:
			hire(c, best, 0)


static func season_start(lg: Dictionary):
	# the owners set staff budgets; franchises run by the AI fill their empty jobs with the best they can afford
	var s = G.s
	for cid in lg.clubs:
		var c = s.clubs[cid]
		if not c.has("staff"):
			c["staff"] = {}
		c["staff_budget"] = budget(c) + int(c.get("staff_extra", 0))
		if c.id == s.user.club and not s.user.sacked:
			continue
		fill(c)
	# wages come out of the bank
	for cid in lg.clubs:
		var c = s.clubs[cid]
		var w = spend(c)
		c.balance -= w
		G._fin(c, "spend", "Staff wages", w)


static func retire_to_staff(p: Dictionary, r: RandomNumberGenerator):
	# good players sometimes come back as coaches
	var s = G.s
	var o = W.ovr(p)
	if o < 66 or r.randf() > 0.35:
		return
	var role = "bat" if p.role in ["BAT", "WK"] else ("bowl" if p.role == "BOWL" else ["bat", "bowl"][r.randi() % 2])
	if "gun_fielder" in p.traits and r.randf() < 0.5:
		role = "field"
	var st = make(r, s.staff_next, role, (o - 58) / 7.0 + r.randf_range(-0.5, 0.5), p)
	s.staff[st.id] = st
	s.staff_pool.append(st.id)
	s.staff_next += 1


# ---------------------------------------------------------------- scouting

static func scout_week():
	var s = G.s
	var u = s.user
	var c = G.uc()
	var reg = str(u.get("scout_region", ""))
	var st = stars(c, "scout")
	if reg == "" or st <= 0.0:
		return
	var nats = REGIONS.get(reg, [])
	var step = (0.03 + st * 0.02) * (1.0 + (G.coach("scout") - 5) * 0.08 + (0.2 if G.style() == 5 else 0.0) + (G.uc().fac.analytics - 1) * 0.06)
	var cap = 0.7 + st * 0.06
	for p in s.players.values():
		if p.get("retired", false) or not p.nat in nats:
			continue
		var k = float(u.know.get(p.id, 0.0))
		if k < cap:
			u.know[p.id] = minf(cap, maxf(k, G.know(p)) + step)


static func seen_in_match(pids: Array):
	# playing against a side tells you a little about everyone in it
	var u = G.s.user
	for pid in pids:
		var p = G.s.players[pid]
		u.know[pid] = minf(0.85, maxf(float(u.know.get(pid, 0.0)), G.know(p)) + 0.12)
