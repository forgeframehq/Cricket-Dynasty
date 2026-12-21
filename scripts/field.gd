extends RefCounted
# Field placings (Sudhi, 2026-12-21): nine fielders the captain can drag, ready-made fields, and the user's own saved
# fields. The keeper and the bowler are not part of a field.
#
# A spot is [angle, distance] from the striker, as the ground widget draws it: angle 0 = straight past the bowler,
# + = off side for a right-hander, |angle| > PI/2 = behind square. Distance 1.0 = the rope, the 30-yard circle is 0.5.
# Fields are written for a right-hander and mirror for a left-hander.
#
# T20 rules checked here: at most 2 fielders outside the circle in the powerplay and 5 after it; at most 5 on the
# leg side; at most 2 behind square on the leg side.
#
# A field choice is stored as -1 (Auto), an old preset number 0/1/2 (Attacking/Balanced/Defensive), a preset id
# ("ring", "death"...) or a custom field id ("c3"). Custom fields live in the club's game plan: c.tac.fields.

const OUT_R := 0.53          # (kept for the throw/catch spot types) roughly the ring from the striker
const CIRCLE := 0.5          # the 30-yard circle round the middle of the ground, in rope units
const STRIKER_Y := 0.12      # the striker stands this far below the middle of the ground
const CLOSE_R := 0.33        # catching positions
const MIN_D := 0.13
const MAX_D := 0.95
const LIMIT_OUT_PP := 2
const LIMIT_OUT := 5
const LIMIT_LEG := 5
const LIMIT_LEG_BACK := 2
const MAX_CUSTOM := 12

const PRESETS = [
	{"id": "attack", "name": "Attacking", "pp": true, "note": "Two slips and a gully, the ring saves one",
		"spots": [[2.6, 0.30], [2.42, 0.31], [2.15, 0.33], [1.6, 0.44], [0.9, 0.46], [-0.9, 0.46], [-1.5, 0.44], [-2.6, 0.88], [2.85, 0.88]]},
	{"id": "ring", "name": "Ring field", "pp": true, "note": "Saves the single, two out on the fine boundaries",
		"spots": [[2.5, 0.32], [1.6, 0.45], [1.0, 0.46], [0.35, 0.42], [-0.35, 0.42], [-1.0, 0.46], [-1.45, 0.45], [-2.7, 0.9], [2.7, 0.9]]},
	{"id": "balanced", "name": "Balanced", "pp": false, "note": "A slip, the ring and five sweepers",
		"spots": [[2.5, 0.32], [1.7, 0.45], [0.9, 0.48], [0.3, 0.9], [-0.3, 0.9], [-0.9, 0.48], [-1.62, 0.88], [-2.6, 0.88], [2.8, 0.88]]},
	{"id": "defensive", "name": "Defensive", "pp": false, "note": "Five on the rope in front, no catchers",
		"spots": [[1.5, 0.45], [0.8, 0.46], [-0.3, 0.44], [-0.8, 0.46], [0.35, 0.93], [-0.35, 0.93], [-1.0, 0.93], [1.1, 0.93], [-1.75, 0.92]]},
	{"id": "death", "name": "Death overs", "pp": false, "note": "For yorkers: long-off, long-on, both squares deep",
		"spots": [[2.4, 0.36], [0.9, 0.46], [-0.8, 0.46], [-2.5, 0.34], [0.3, 0.94], [-0.3, 0.94], [-1.0, 0.93], [-1.7, 0.92], [1.7, 0.9]]},
	{"id": "squeeze", "name": "Spin squeeze", "pp": false, "note": "Singles cut off, sweepers in front of square",
		"spots": [[1.6, 0.42], [0.9, 0.44], [0.3, 0.38], [-0.3, 0.38], [0.3, 0.92], [-0.3, 0.92], [-1.0, 0.92], [1.0, 0.92], [-1.7, 0.9]]},
	{"id": "legtrap", "name": "Leg-side trap", "pp": false, "note": "For the short ball: short leg, two back on the hook",
		"spots": [[-1.2, 0.2], [-0.8, 0.45], [1.6, 0.44], [0.9, 0.46], [-2.7, 0.9], [-1.7, 0.92], [-1.0, 0.93], [0.3, 0.93], [0.35, 0.44]]},
]
const OLD = {0: "attack", 1: "balanced", 2: "defensive"}


static func preset(id: String) -> Dictionary:
	for p in PRESETS:
		if p.id == id:
			return p
	return PRESETS[2]


static func lib(tac: Dictionary) -> Array:
	if not tac.has("fields"):
		tac["fields"] = []
	return tac.fields


static func custom(tac: Dictionary, id: String) -> Dictionary:
	for f in tac.get("fields", []):
		if str(f.id) == id:
			return f
	return {}


static func new_id(tac: Dictionary) -> String:
	var n = 1
	for f in tac.get("fields", []):
		n = max(n, int(str(f.id).substr(1)) + 1)
	return "c%d" % n


static func name_of(v, tac: Dictionary) -> String:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		if int(v) < 0:
			return "Auto"
		return preset(OLD.get(int(v), "balanced")).name
	var s = str(v)
	if s.begins_with("c"):
		var f = custom(tac, s)
		return str(f.get("name", "My field")) if not f.is_empty() else "Auto"
	return preset(s).name


static func is_auto(v) -> bool:
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		return int(v) < 0
	return str(v) == "" or str(v) == "auto"


static func spots_of(v, tac: Dictionary, pp: bool) -> Array:
	# the spots for a field choice, made legal for the phase (a 5-out field in the powerplay brings 3 men up)
	var sp = []
	if typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
		var id = OLD.get(int(v), "balanced")
		if pp and id != "attack":
			id = "ring"
		sp = preset(id).spots
	else:
		var s = str(v)
		var f = custom(tac, s) if s.begins_with("c") else {}
		sp = f.spots if not f.is_empty() else preset(s).spots
	return fix(sp, pp)


# ---------------------------------------------------------------- rules

static func gpos(a: float, d: float) -> Vector2:
	# where a spot is on the ground, from its middle (rope = 1)
	return Vector2(sin(a) * d, -cos(a) * d + STRIKER_Y)


static func is_out(a: float, d: float) -> bool:
	return gpos(a, d).length() > CIRCLE


static func count(sp: Array) -> Dictionary:
	var out = 0
	var close = 0
	var leg = 0
	var leg_back = 0
	var leg_out = 0
	for s in sp:
		var a = float(s[0])
		var d = float(s[1])
		var o = is_out(a, d)
		if o: out += 1
		if d <= CLOSE_R: close += 1
		if a < 0.0:
			leg += 1
			if a < -PI / 2: leg_back += 1
			if o: leg_out += 1
	return {"out": out, "close": close, "leg": leg, "leg_back": leg_back, "leg_out": leg_out, "in": sp.size() - out}


static func problems(sp: Array, pp: bool) -> Array:
	# what breaks the rules, in plain words (empty = legal)
	var n = count(sp)
	var out = []
	var lim = LIMIT_OUT_PP if pp else LIMIT_OUT
	if n.out > lim:
		out.append("%d fielders outside the circle: %d allowed %s" % [n.out, lim, "in the powerplay" if pp else "after the powerplay"])
	if n.leg > LIMIT_LEG:
		out.append("%d on the leg side: 5 allowed" % n.leg)
	if n.leg_back > LIMIT_LEG_BACK:
		out.append("%d behind square on the leg side: 2 allowed" % n.leg_back)
	return out


static func bad_spots(sp: Array, pp: bool) -> Array:
	# which fielders to show in red: the ones that make a rule break (the last ones placed out of bounds)
	var bad = []
	for i in sp.size():
		bad.append(false)
	var n = count(sp)
	var lim = LIMIT_OUT_PP if pp else LIMIT_OUT
	if n.out > lim:
		for i in sp.size():
			if is_out(float(sp[i][0]), float(sp[i][1])): bad[i] = true
	if n.leg_back > LIMIT_LEG_BACK:
		for i in sp.size():
			if float(sp[i][0]) < -PI / 2: bad[i] = true
	if n.leg > LIMIT_LEG:
		for i in sp.size():
			if float(sp[i][0]) < 0.0: bad[i] = true
	return bad


static func fix(sp: Array, pp: bool) -> Array:
	# a legal copy: extra men outside the circle come in to the ring, extra leg-side men cross to the off side
	var out = []
	for s in sp:
		out.append([float(s[0]), clampf(float(s[1]), MIN_D, MAX_D)])
	var lim = LIMIT_OUT_PP if pp else LIMIT_OUT
	var guard = 0
	while count(out).out > lim and guard < 12:
		guard += 1
		# bring in the deep fielder nearest another deep fielder (the least missed)
		var best = -1
		var bd = INF
		for i in out.size():
			if not is_out(out[i][0], out[i][1]): continue
			var nd = INF
			for j in out.size():
				if j != i and is_out(out[j][0], out[j][1]):
					nd = min(nd, abs(wrapf(out[i][0] - out[j][0], -PI, PI)))
			if nd < bd:
				bd = nd
				best = i
		while is_out(out[best][0], out[best][1]) and out[best][1] > MIN_D:
			out[best][1] = max(MIN_D, out[best][1] - 0.04)
	guard = 0
	while count(out).leg_back > LIMIT_LEG_BACK and guard < 12:
		guard += 1
		for i in out.size():
			if out[i][0] < -PI / 2:
				out[i][0] = -1.45          # square leg, in front of square
				break
	guard = 0
	while count(out).leg > LIMIT_LEG and guard < 12:
		guard += 1
		for i in out.size():
			if out[i][0] < 0.0:
				out[i][0] = -out[i][0]
				break
	return out


# ---------------------------------------------------------------- names and match effect

static func spot_name(a: float, d: float) -> String:
	var off = a >= 0.0
	var x = abs(a)
	if d <= CLOSE_R:
		if off:
			if x > 2.35: return "slip"
			if x > 1.9: return "gully"
			if x > 1.2: return "silly point"
			return "silly mid-off"
		if x > 2.2: return "leg slip"
		if x > 1.0: return "short leg"
		return "silly mid-on"
	var deep = is_out(a, d)
	if off:
		if x < 0.5: return "long-off" if deep else "mid-off"
		if x < 1.25: return "deep cover" if deep else "cover"
		if x < 1.9: return "deep point" if deep else "point"
		if x < 2.45: return "deep backward point" if deep else "backward point"
		return "third man" if deep else "short third man"
	if x < 0.5: return "long-on" if deep else "mid-on"
	if x < 1.25: return "deep midwicket" if deep else "midwicket"
	if x < 1.85: return "deep square leg" if deep else "square leg"
	if x < 2.5: return "deep backward square" if deep else "backward square leg"
	return "deep fine leg" if deep else "short fine leg"


static func kind_of(sp: Array) -> int:
	# the old three-way label, for anything that still wants it: 0 attacking, 1 balanced, 2 defensive
	var n = count(sp)
	if n.close >= 3 or (n.close >= 2 and n.out <= 2): return 0
	if n.out >= 5 and n.close == 0: return 2
	return 1


static func effect(sp: Array, pr: Array, plan: String, spin: bool, pp := false):
	# how the field moves the ball outcomes (pr: 0 dot, 1 one, 2 two, 3 three, 4 four, 5 six, 6 wicket), measured
	# against a usual field for the phase (2 out and a slip in the powerplay, 4-5 out after it), so the match engine's
	# scoring stays tuned. More men on the rope: fewer fours and sixes, more ones and twos, fewer wickets. More
	# catchers: more wickets, but the gaps they leave leak boundaries.
	var n = count(sp)
	var o = float(n.out) - (2.0 if pp else 4.5)
	var cl = float(n.close) - 1.0
	pr[4] *= (1.0 - o * 0.06) * (1.0 + max(0.0, cl) * 0.03)
	pr[5] *= 1.0 - o * 0.025
	pr[1] *= 1.0 + o * 0.04
	pr[2] *= 1.0 + max(0.0, o) * 0.07
	pr[6] *= 1.0 + cl * 0.035 * (0.6 if spin else 1.0) - max(0.0, o) * 0.04
	# a leg-side trap for the short ball: two back for the hook takes catches and stops sixes
	if plan == "short" and n.leg_out >= 2:
		pr[6] *= 1.06
		pr[5] *= 0.9
	# a yorker plan with long-off and long-on back
	if plan == "yorkers" and n.out >= 4:
		pr[4] *= 0.96


static func assign(sp: Array, fielders: Array, P: Dictionary) -> Array:
	# who stands where: the best catchers in the close spots, the best throwers on the rope, the rest in the ring
	var order = []
	for i in sp.size():
		var d = float(sp[i][1])
		order.append([i, 0 if d <= CLOSE_R else (1 if is_out(float(sp[i][0]), d) else 2)])
	order.sort_custom(func(a, b): return a[1] < b[1])
	var fs = fielders.duplicate()
	fs.sort_custom(func(a, b): return P[a].a.fd > P[b].a.fd)
	var who = []
	for i in sp.size():
		who.append(-1)
	for k in min(order.size(), fs.size()):
		who[order[k][0]] = fs[k]
	return who


static func catch_spot(sp: Array, spin: bool, r: RandomNumberGenerator) -> int:
	# where the catch goes: edges carry to the close men off pace, skiers to the deep, the rest to the ring
	var ws = []
	var tot = 0.0
	for s in sp:
		var d = float(s[1])
		var w = 1.0
		if d <= CLOSE_R: w = 1.3 if spin else 2.4
		elif is_out(float(s[0]), d): w = 1.5
		ws.append(w)
		tot += w
	var x = r.randf() * tot
	for i in ws.size():
		x -= ws[i]
		if x <= 0.0:
			return i
	return ws.size() - 1


static func gap_angle(sp: Array, hand: float, r: RandomNumberGenerator) -> float:
	# a boundary finds a gap: of a few tries, the angle farthest from the men on the rope
	var best = r.randfn(0.6 * hand, 1.1)
	var bd = -1.0
	for t in 4:
		var a = wrapf(r.randfn(0.6 * hand, 1.1), -PI, PI)
		var nd = PI
		for s in sp:
			if is_out(float(s[0]), float(s[1])):
				nd = min(nd, abs(wrapf(a - float(s[0]) * hand, -PI, PI)))
		if nd > bd:
			bd = nd
			best = a
	return best
