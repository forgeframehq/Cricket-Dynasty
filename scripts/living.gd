extends RefCounted
# Living Potential: ratings and potential move every month with what a player actually does.
#   - Form: a month's average rating against players in the same line of the same league. Playing above them banks
#     progress; a full point banked is a permanent +1 (a poor run banks the other way).
#   - League level counts: growth is scaled by the league's strength and stalls once a player is well above it
#     (soft cap), so a 62 scoring for fun in League Two climbs to about 70, then needs a move up.
#   - Underdogs: a good game counts for more the further a player is below his own club's level.
#   - Potential is a moving ceiling: good form, a mentor and minutes raise it; no football, long injuries and
#     poor form lower it. Breakthrough seasons, late bloomers and wasted talents are rare events.
#   - Every club in the world follows the same rules. A yearly check keeps the world's top end from inflating.
# State per player in p.lv: {s season, a apps seen, r rating sum seen, b rating bank, pb potential bank, z months
# without football, t last month's trend, w why (text), sg season OVR change, sp season potential change, log}

const K = 1.8             # bank per point of rating above the league line average
const CAP_FREE = 4.0      # points above league level before growth from form starts to fade
const CAP_SPAN = 9.0      # ...and is gone this many points later
const KEEP_LOG = 5
const GOOD = ["Model professional", "Determined", "Ambitious", "Leader"]
const POOR = ["Laid back", "Temperamental", "Mercenary"]
const MONTHS = ["", "Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]


static func st(p: Dictionary) -> Dictionary:
	if not p.has("lv"):
		p["lv"] = {"s": G.s.season, "a": 0, "r": 0.0, "b": 0.0, "pb": 0.0, "z": 0, "t": 0.0, "w": "", "sg": 0, "sp": 0, "log": []}
	return p.lv


static func league_levels() -> Dictionary:
	# league id -> average club level (club rep is the mean of each squad's best 16)
	var out = {}
	for lg in G.s.leagues:
		if lg.clubs.size() == 0:
			continue
		var t = 0.0
		for cid in lg.clubs:
			t += float(G.s.clubs[cid].rep)
		out[lg.id] = t / lg.clubs.size()
	return out


static func _age_up(a: int) -> float:
	if a <= 21: return 1.35
	if a <= 27: return 1.5    # prime years: a great season is worth about +5
	if a <= 30: return 0.95
	if a <= 33: return 0.3
	return 0.12


static func _age_down(a: int) -> float:
	if a <= 21: return 0.35
	if a <= 25: return 0.55
	if a <= 30: return 0.75
	return 1.0


static func _league_f(level: float) -> float:
	# 1.0 for a strong top flight (about 73), down to 0.7 for the weakest leagues
	return clampf(0.7 + (level - 58.0) * 0.02, 0.7, 1.1)


static func _cap_f(ovr: int, level: float) -> float:
	var over = ovr - level
	var f = 1.0
	if over > CAP_FREE:
		f = maxf(0.0, 1.0 - (over - CAP_FREE) / CAP_SPAN)
	if ovr >= 80:
		f *= maxf(0.12, 1.0 - (ovr - 79) * 0.1)
	return f


static func _log(p: Dictionary, d_ovr: int, d_pot: int, text: String):
	var l = st(p)
	l.log.push_front([G.s.season, G.cur.month, d_ovr, d_pot, text])
	if l.log.size() > KEEP_LOG:
		l.log.pop_back()
	if l.s == G.s.season:
		l.sg += d_ovr
		l.sp += d_pot


static func move_pot(p: Dictionary, d: int, text: String):
	var before = int(p.pot)
	p.pot = clampi(int(p.pot) + d, int(p.ovr), 97)
	if int(p.pot) != before:
		_log(p, 0, int(p.pot) - before, text)


static func monthly() -> Dictionary:
	# called from G.develop_all() on the first of each month in the season. Returns the user's notable lines.
	var s = G.s
	if not s.has("lvbase"):
		world_check()
	var lvl = league_levels()
	var ucid = s.user.club
	# pass 1: this month's numbers per player and the line averages per league
	var month = {}
	var acc = {}
	for pid in s.players:
		var p = s.players[pid]
		if p.club < 0:
			continue
		if not p.has("lv") and int(p.ss.get("la", 0)) == 0:
			continue   # state is only kept for players with something to track (keeps the save small)
		var l = st(p)
		if l.s != s.season:
			l.s = s.season
			l.a = 0
			l.r = 0.0
			l.sg = 0
			l.sp = 0
		var sa = int(p.ss.get("la", 0))
		var sr = float(p.ss.get("lr", 0.0))
		var ap = sa - int(l.a)
		var rs = sr - float(l.r)
		if ap < 0:
			ap = sa
			rs = sr
		l.a = sa
		l.r = sr
		var lg = s.clubs[p.club].lg
		if ap > 0:
			month[pid] = [ap, rs / ap]
			var k = lg * 4 + G.LINE.get(p.pos, 2)
			if not acc.has(k):
				acc[k] = [0.0, 0, 0.0]
			acc[k][0] += rs
			acc[k][1] += ap
			acc[k][2] += float(p.ovr) * ap
	var active = {}
	for k in acc:
		active[k / 4] = true
	var notes = {"up": [], "down": [], "pot": []}
	var rng = G.rng
	for pid in s.players:
		var p = s.players[pid]
		if p.club < 0:
			continue
		var c = s.clubs[p.club]
		var lg = c.lg
		var a = G.age(p)
		if not p.has("lv"):
			# never played this season: only young players missing out and long injuries need tracking
			if not ((a >= 19 and a <= 23 and active.has(lg) and p.inj <= 0 and p.pot - p.ovr >= 3) or (p.inj >= 90 and a <= 30)):
				continue
		var l = st(p)
		var mine = p.club == ucid
		var level = float(lvl.get(lg, c.rep))
		var g = 0.0
		l.t = 0.0
		if month.has(pid) and month[pid][0] >= 2:
			var ap = int(month[pid][0])
			var avg = float(month[pid][1])
			var k = lg * 4 + G.LINE.get(p.pos, 2)
			var base = acc[k][0] / max(1, acc[k][1])
			var mo = acc[k][2] / max(1, acc[k][1])
			# against what a player of his rating usually earns in his line in this league (the match engine gives
			# 0.025 a rating point), so a 65 matching an 80 is playing well above himself
			var perf = avg - base - (p.ovr - mo) * 0.025
			var n = minf(ap, 4.0) / 4.0
			if perf > 0:
				var per = G.PS.personality(p)
				var pf = 1.12 if per in GOOD else (0.88 if per in POOR else 1.0)
				var ud = clampf(1.0 + (float(c.rep) - p.ovr) * 0.05, 0.75, 1.6)
				var cm = sqrt(G.OPS.growth_mult(p)) if mine else 1.0
				g = perf * K * n * _age_up(a) * _league_f(level) * _cap_f(p.ovr, level) * ud * pf * cm
			else:
				g = perf * K * 0.6 * n * _age_down(a)
			# at most one permanent step a month either way
			l.b = clampf(float(l.b) * 0.9 + g, -1.6, 1.6)
			if G.s.has("lvdiag"):
				G.s.lvdiag.append([perf, g, a, p.ovr - float(c.rep), level, ap])
			l.t = g
			l.w = "%.1f avg in %d game%s" % [avg, ap, "" if ap == 1 else "s"]
			l.z = 0
			# the ceiling follows form while he is young enough to grow
			if a <= 21:
				l.pb = float(l.pb) + g * (1.0 if g > 0 else 0.35)
			elif a <= 24:
				l.pb = float(l.pb) + g * (0.7 if g > 0 else 0.3)
			elif a <= 28 and g > 0:
				l.pb = float(l.pb) + g * 0.3
			# breakthrough season / late bloomer
			if perf >= 0.7 and ap >= 3 and a <= 23 and p.ovr <= level + 3 and int(l.get("bt", 0)) != s.season and rng.randf() < 0.07:
				l["bt"] = s.season
				var d = rng.randi_range(3, 6)
				move_pot(p, d, "Breakthrough season")
				G.change_ovr(p, 1)
				_log(p, 1, 0, "Breakthrough season")
				if mine:
					notes.pot.append("%s is having a breakthrough season: +1 now, potential up to %d" % [G.pname(p), p.pot])
				elif p.ovr >= 68:
					G.news("Breakthrough season for %s (%d) at %s: now rated %d" % [G.pfull(p), a, c.name, p.ovr])
			elif perf >= 0.6 and ap >= 3 and a >= 24 and a <= 28 and p.ovr <= mini(80, int(level) + 2) and not l.has("lb") and rng.randf() < 0.03:
				l["lb"] = s.season
				move_pot(p, rng.randi_range(3, 5), "Late bloomer")
				G.change_ovr(p, 1)
				_log(p, 1, 0, "Late bloomer")
				if mine:
					notes.pot.append("%s is a late bloomer: +1 now, potential up to %d" % [G.pname(p), p.pot])
		elif active.has(lg) and p.inj <= 0 and int(p.get("loan", -1)) < 0:
			# fit, his league is playing and he is not getting a game
			l.z = int(l.z) + 1
			l.w = "no football" if l.z == 1 else ("no football for %d months" % l.z if l.z <= 9 else "no football all season")
			if a >= 19 and a <= 23 and l.z >= 4 and p.pot - p.ovr >= 3:
				l.pb = float(l.pb) - 0.1
				l.t = -0.15
			if a >= 20 and a <= 22 and l.z == 6 and p.pot >= 70 and p.pot - p.ovr >= 6 and rng.randf() < 0.25:
				var d = rng.randi_range(2, 3)
				move_pot(p, -d, "Wasted talent: months without football")
				if mine:
					notes.pot.append("%s has gone six months without football and his potential has dropped to %d" % [G.pname(p), p.pot])
		# a mentor at the user's club
		if mine and a <= 23 and G.OPS.mentor_mult(p) > 1.0:
			l.pb = float(l.pb) + 0.12
		# a long injury takes something away
		if p.inj >= 90 and not l.has("ij") and a <= 30:
			l["ij"] = true
			var d = 1 + (1 if p.inj >= 160 else 0)
			l.pb = float(l.pb) - d
			l.w = "long injury"
		elif p.inj <= 0 and l.has("ij"):
			l.erase("ij")
		# cash the banks
		if float(l.b) >= 1.0:
			l.b = float(l.b) - 1.0
			G.change_ovr(p, 1)
			_log(p, 1, 0, "Form: " + l.w)
			if mine:
				notes.up.append("%s +1 to %d (%s)" % [G.pname(p), p.ovr, l.w])
		if float(l.b) <= -1.0:
			l.b = float(l.b) + 1.0
			if p.ovr > 35:
				G.change_ovr(p, -1)
				_log(p, -1, 0, "Poor form: " + l.w)
				if mine:
					notes.down.append("%s -1 to %d (%s)" % [G.pname(p), p.ovr, l.w])
		while float(l.pb) >= 1.0:
			l.pb = float(l.pb) - 1.0
			move_pot(p, 1, "Ceiling up: " + l.w)
		while float(l.pb) <= -1.0:
			l.pb = float(l.pb) + 1.0
			if p.pot > p.ovr:
				move_pot(p, -1, "Ceiling down: " + l.w)
				if mine and l.w != "" and a <= 23:
					notes.pot.append("%s's potential slips to %d (%s)" % [G.pname(p), p.pot, l.w])
	return notes


static func world_check():
	# once a season: keep the top of the world where it started, so form growth does not inflate everyone.
	var s = G.s
	var ov = []
	for pid in s.players:
		var p = s.players[pid]
		if p.club >= 0:
			ov.append(int(p.ovr))
	ov.sort()
	ov.reverse()
	var n = min(1000, ov.size())
	var t = 0.0
	for i in n:
		t += ov[i]
	var top = t / max(1, n)
	if not s.has("lvbase"):
		s["lvbase"] = top
		return
	var drift = top - float(s.lvbase)
	s["lvdrift"] = snappedf(drift, 0.01)
	if drift <= 0.8:
		return
	# take back about the excess, mostly from the older players at the top: they fade while the new generation comes through
	var cut = ov[mini(ov.size() - 1, 1500)]
	var cands = []
	var wsum = 0.0
	for pid in s.players:
		var p = s.players[pid]
		if p.club >= 0 and p.ovr >= cut and G.age(p) >= 22 and season_gain(p) <= 0:
			var a = G.age(p)
			var w = 3.0 if a >= 30 else (2.0 if a >= 27 else (1.0 if a >= 24 else 0.4))
			cands.append([w, p])
			wsum += w
	var need = int(round((drift - 0.8) * 1200.0))
	var done = {}
	var guard = 0
	while need > 0 and guard < need * 6 and cands.size() > 0:
		guard += 1
		var r = G.rng.randf() * wsum
		for e in cands:
			r -= e[0]
			if r <= 0.0:
				var p = e[1]
				if not done.has(p.id):
					done[p.id] = true
					G.change_ovr(p, -1)
					_log(p, -1, 0, "Age and wear" if G.age(p) >= 29 else "Settled at his level")
					need -= 1
				break


# ---------------------------------------------------------------- reading it back (screens)

static func trend(p: Dictionary) -> float:
	return float(p.lv.t) if p.has("lv") else 0.0


static func arrow(p: Dictionary) -> String:
	var t = trend(p)
	if t >= 0.25: return "▲"
	if t >= 0.08: return "↗"
	if t <= -0.25: return "▼"
	if t <= -0.08: return "↘"
	return "▬"


static func arrow_color(p: Dictionary) -> Color:
	var t = trend(p)
	if t >= 0.08: return Color("4fd18b")
	if t <= -0.08: return Color("ef5f5f")
	return Color("9aa3b5")


static func status(p: Dictionary) -> String:
	if not p.has("lv"):
		return "Steady"
	var t = float(p.lv.t)
	if t >= 0.35: return "Flying"
	if t >= 0.12: return "Rising"
	if t <= -0.3: return "Falling"
	if int(p.lv.z) >= 2: return "Stalling"
	if t <= -0.1: return "Dipping"
	return "Steady"


static func progress(p: Dictionary) -> float:
	# 0..1 towards the next +1 (negative towards the next -1)
	return clampf(float(p.lv.b), -1.0, 1.0) if p.has("lv") else 0.0


static func history(p: Dictionary) -> Array:
	return p.lv.log if p.has("lv") else []


static func log_text(e: Array) -> String:
	var parts = []
	if int(e[2]) != 0:
		parts.append("%+d OVR" % int(e[2]))
	if int(e[3]) != 0:
		parts.append("%+d POT" % int(e[3]))
	return "%s %d  %s  %s" % [MONTHS[int(e[1])], int(e[0]) + (1 if int(e[1]) <= 6 else 0), " ".join(parts), e[4]]


static func season_gain(p: Dictionary) -> int:
	if not p.has("lv") or int(p.lv.s) != G.s.season:
		return 0
	return int(p.lv.sg)


static func risers(limit: int = 60, lg: int = -1) -> Array:
	# biggest OVR climbers this season, best form first
	var out = []
	for pid in G.s.players:
		var p = G.s.players[pid]
		if p.club < 0 or not p.has("lv") or int(p.lv.s) != G.s.season:
			continue
		if lg >= 0 and G.s.clubs[p.club].lg != lg:
			continue
		var sg = int(p.lv.sg)
		if sg >= 1 or float(p.lv.t) >= 0.3:
			out.append(p)
	out.sort_custom(func(a, b): return int(a.lv.sg) * 10.0 + float(a.lv.t) > int(b.lv.sg) * 10.0 + float(b.lv.t))
	return out.slice(0, limit)
