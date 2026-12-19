extends RefCounted
# Fatigue and individual training (Sudhi, 2026-12-19).
# Every player has a fitness level ("fresh", 0-100). Matches drain it, fast bowlers most; days off, the physio
# and the medical centre bring it back. A tired player plays worse and gets injured more easily.
# The user's players each have a training focus (a real cricket skill) and an intensity.

const W = preload("res://scripts/world.gd")
const ST = preload("res://scripts/staff.gd")

const TIRED = 60.0       # below this a player is tired (shown amber)
const EXHAUSTED = 40.0   # below this: red, and the AI rests him

# focus: [name, attributes it builds, who it suits]
const FOCUS = {
	"defence": ["Defence", ["tec", "cmp"], "bat"],
	"attacking": ["Attacking strokes", ["tim", "pow"], "bat"],
	"timing": ["Timing", ["tim"], "bat"],
	"power": ["Power hitting", ["pow"], "bat"],
	"vpace": ["Playing pace", ["vpa"], "bat"],
	"vspin": ["Playing spin", ["vsp"], "bat"],
	"running": ["Running between wickets", ["run"], "bat"],
	"accuracy": ["Accuracy", ["acc"], "bowl"],
	"pace": ["Pace", ["spd"], "bowl"],
	"movement": ["Swing and seam", ["mov"], "bowl"],
	"variations": ["Variations", ["var"], "bowl"],
	"fielding": ["Fielding", ["cat", "thr", "agi"], "field"],
	"keeping": ["Keeping", ["kee"], "field"],
	"fitness": ["Fitness", ["fit", "sta"], "any"],
}
const SPIN_FOCUS_NAMES = {"pace": "Turn", "movement": "Drift and dip"}
const INTENSITY = ["Light", "Normal", "Hard"]
const INT_NOTE = ["Slow progress, players recover faster.", "Steady progress.", "Fastest progress, slower recovery and a higher injury risk."]


static func fresh(p: Dictionary) -> float:
	return float(p.get("fresh", 100.0))


static func colour(v: float) -> Color:
	if v < EXHAUSTED:
		return UI.RED
	if v < TIRED:
		return UI.AMBER
	return UI.GREEN


static func focus_name(p: Dictionary, k: String) -> String:
	if W.is_spin(p) and SPIN_FOCUS_NAMES.has(k):
		return SPIN_FOCUS_NAMES[k]
	return FOCUS[k][0]


static func default_focus(p: Dictionary) -> String:
	match p.role:
		"BOWL": return "accuracy"
		"WK": return "keeping"
		"AR": return "variations" if W.is_spin(p) else "accuracy"
	return "timing"


static func train(p: Dictionary) -> Dictionary:
	if not p.has("train"):
		p["train"] = {"focus": default_focus(p), "int": 1, "prog": 0.0}
	return p.train


static func after_match(p: Dictionary, m, away: bool):
	# how much a match takes out of a player: overs bowled (pace far more than spin), time at the crease, keeping
	var drop = 7.0
	for inn in m.inns:
		if inn.bowling.has(p.id):
			var ov = inn.bowling[p.id].balls / 6.0
			drop += ov * (4.0 if W.is_pace(p) else 1.8)
			if ov >= 4.0 and W.is_pace(p):
				drop += 3.0
		if inn.card.has(p.id):
			drop += min(8.0, inn.card[p.id].b * 0.12)
	if p.role == "WK":
		drop += 4.0
	if away:
		drop += 3.0       # travel
	var sta = float(p.r.get("sta", 10.0))
	drop *= 1.3 - sta / 20.0 * 0.6
	p["fresh"] = clampf(fresh(p) - drop, 5.0, 100.0)


static func injury_mult(p: Dictionary) -> float:
	return 1.0 + max(0.0, 55.0 - fresh(p)) / 22.0


static func engine_penalty(p: Dictionary) -> float:
	# rating points lost to tiredness in the match engine
	return max(0.0, 62.0 - fresh(p)) * 0.14


static func daily(s: Dictionary, user_club: int, rng: RandomNumberGenerator, msg: Callable):
	for p in s.players.values():
		if p.get("retired", false):
			continue
		var c = s.clubs[p.club] if p.club >= 0 else null
		var rec = 7.0
		if c != null:
			rec += c.fac.medical * 0.8 + ST.stars(c, "physio") * 0.9
		var fit = float(p.r.get("fit", 10.0))
		rec *= 0.75 + fit / 40.0
		if p.club == user_club and c != null:
			var t = train(p)
			rec += [3.0, 0.0, -3.0][int(t.int)]
			_train_day(p, c, t, rng, msg)
		if p.get("rest", false):
			rec += 4.0
		p["fresh"] = clampf(fresh(p) + rec, 5.0, 100.0)


static func _train_day(p: Dictionary, c: Dictionary, t: Dictionary, rng: RandomNumberGenerator, msg: Callable):
	if int(p.inj) > 0 or int(p.get("away", 0)) > 0:
		return
	var age = G.age(p)
	var o = W.ovr(p)
	var room = 1.0 if o < int(p.pot) else 0.25
	var age_k = 1.4 if age <= 21 else (1.15 if age <= 24 else (1.0 if age <= 29 else (0.6 if age <= 33 else 0.3)))
	var coach_role = {"bat": "bat", "bowl": "bowl", "field": "field", "any": "physio"}[FOCUS[t.focus][2]]
	var coach = 1.0 + ST.stars(c, coach_role) * 0.12
	var fac = 0.85 + c.fac.training * 0.1
	var gain = 0.03 * [0.6, 1.0, 1.5][int(t.int)] * room * age_k * coach * fac * (1.0 + (G.coach("youth") - 5) * 0.05 if age <= 23 else 1.0)
	t.prog = float(t.get("prog", 0.0)) + gain
	if t.prog >= 1.0:
		t.prog -= 1.0
		var keys = FOCUS[t.focus][1]
		var k = keys[rng.randi() % keys.size()]
		if p.r[k] < 20.0:
			p.r[k] = minf(20.0, round(p.r[k]) + 1.0)
			W.sync(p)
			if W.ovr(p) > p.pot:
				p.pot = W.ovr(p)
			msg.call("Training: %s improves" % G.pname(p), "%s's work on %s pays off: %s is now %d." % [G.pfull(p), focus_name(p, t.focus).to_lower(), W.R_NAMES[k].to_lower(), int(p.r[k])], "squad", p.id, false)
	# hard training: a small daily risk of a knock
	if int(t.int) == 2 and rng.randf() < 0.0012 * injury_mult(p):
		p.inj = rng.randi_range(3, 10)
		msg.call("Training injury: %s" % G.pname(p), "%s picked up a knock in a hard session and is out for about %d days." % [G.pfull(p), p.inj], "medical", p.id, true)
