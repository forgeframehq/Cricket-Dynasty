extends RefCounted
# T20 match engine: every ball is played. The same engine runs the user's live match (one ball or one over at a
# time, with instructions changed at each over break) and every other match in the world (sim_all).
#
# Each team: {"cid", "xi": [11 player ids in batting order], "subs": [ids], "user": bool, "bat": {...}, "bowl": {...}}
#   bat instructions:  {"intent": {pid: 0-4}, "running": 0 safe / 1 aggressive, "target": "" / "pace" / "spin"}
#   bowl instructions: {"bowler": pid or -1 (auto), "field": -1 auto / 0 attacking / 1 balanced / 2 defensive,
#                       "plan": "auto" / "stumps" / "yorkers" / "short" / "slower" / "wide"}
# Intent: 0 Defend, 1 Rotate, 2 Balanced, 3 Attack, 4 All-out. -1 (or missing) lets the engine choose.

const W = preload("res://scripts/world.gd")

const INTENTS = ["Defend", "Rotate", "Balanced", "Attack", "All-out"]
const FIELDS = ["Attacking", "Balanced", "Defensive"]
const FLD = preload("res://scripts/field.gd")
const PLANS = ["auto", "stumps", "yorkers", "short", "slower", "wide"]
const PLAN_NAMES = {"auto": "Bowler's choice", "stumps": "Attack the stumps", "yorkers": "Yorkers", "short": "Short ball", "slower": "Slower balls", "wide": "Wide line"}
const OVERS = 20
const MAX_OVERS = 4
const REVIEWS = 2

# outcome order: dot, 1, 2, 3, 4, 6, wicket
const BASE = {
	"pp": [0.40, 0.29, 0.060, 0.006, 0.160, 0.050, 0.032],
	"mid": [0.31, 0.41, 0.085, 0.006, 0.100, 0.060, 0.033],
	"death": [0.23, 0.31, 0.095, 0.004, 0.145, 0.135, 0.062],
}

var P: Dictionary              # every player in the game, by id
var r := RandomNumberGenerator.new()
var teams: Array = []          # two team dicts, 0 = home
var pitch := "balanced"        # flat / balanced / green (seam) / turning (spin) / slow
var dew := false               # night dew: the side bowling second struggles to grip the ball
var playoff := false
var inns: Array = []           # innings dicts
var cur := -1                  # innings being played
var done := false
var result := {}
var toss := {}
var events: Array = []         # every ball of the match, for commentary and the scorecard
var pending = null             # a decision the user's side has to make before play goes on (a review)
var free_hit := false
var timeout_used := [false, false]
var timeout_boost := [0, 0]
var super_over := false
var so_inns: Array = []
var sub_used := [false, false]
# rain (Sudhi, 2026-12-19): a shortened match from the start, or a stoppage in the chase with a DLS-style target
var overs := OVERS
var max_ov := MAX_OVERS
var rain := {}                 # {"kind": "pre"/"chase", "overs": n} or {"kind": "chase", "at": over, "to": overs}; "applied" once done


func setup(players: Dictionary, home: Dictionary, away: Dictionary, opts := {}):
	P = players
	teams = [home, away]
	for t in teams:
		if not t.has("bat"): t["bat"] = {"intent": {}, "running": 0, "target": ""}
		if not t.has("bowl"): t["bowl"] = {"bowler": -1, "field": -1, "plan": "auto"}
		if not t.has("subs"): t["subs"] = []
		if not t.has("user"): t["user"] = false
	pitch = opts.get("pitch", "balanced")
	dew = opts.get("dew", false)
	playoff = opts.get("playoff", false)
	r.seed = opts.get("seed", randi())
	rain = opts.get("rain", {}).duplicate()
	if rain.get("kind", "") == "pre":
		_cut_to(int(rain.overs))
		rain["applied"] = true


# ---------------------------------------------------------------- toss and innings

func do_toss(user_call := -1) -> Dictionary:
	# user_call: -1 nobody chooses (AI decides), otherwise the decision is made later by choose_toss
	var winner = r.randi() % 2
	toss = {"winner": winner, "bat": -1}
	if not teams[winner].user:
		var chase = 0.62
		if pitch == "turning" or pitch == "slow": chase = 0.4
		if pitch == "green": chase = 0.7
		if dew: chase += 0.25
		choose_toss(r.randf() >= chase)
	return toss


func choose_toss(bat_first: bool):
	var w = toss.winner
	toss.bat = w if bat_first else 1 - w
	_start_innings(toss.bat, null)


func _start_innings(bat: int, target):
	var t = teams[bat]
	var inn = {"bat": bat, "bowl": 1 - bat, "runs": 0, "wkts": 0, "balls": 0, "ext": {"w": 0, "nb": 0, "lb": 0, "b": 0},
		"card": {}, "order": [], "bowling": {}, "bowl_order": [], "overs": [], "fow": [], "target": target, "shots": [],
		"striker": -1, "non": -1, "reviews": [REVIEWS, REVIEWS], "last_bowler": -1, "bowler": -1, "over_runs": 0, "part": [0, 0],
		"field": 1, "plan": "auto", "fours": 0, "sixes": 0, "dots": 0, "pp": -1, "over_balls": []}
	inns.append(inn)
	cur = inns.size() - 1
	inn.striker = _next_batter(inn)
	inn.non = _next_batter(inn)


func _next_batter(inn: Dictionary) -> int:
	var t = teams[inn.bat]
	if inn.has("so_xi"):
		for pid in inn.so_xi:
			if not inn.card.has(pid):
				return _add_batter(inn, pid)
		return -1
	var nb = t.get("next", -1)
	# the game plan's pinch hitter: in at the first wicket inside the powerplay
	var pin = int(t.get("tac", {}).get("bat", {}).get("pinch", -1))
	if nb == -1 and pin >= 0 and pin in t.xi and not inn.card.has(pin) and inn.balls < 36 and inn.wkts >= 1:
		return _add_batter(inn, pin)
	if nb == -1 and t.get("tac", {}).get("bat", {}).get("behind", false) and inn.target != null and inn.balls >= 36:
		# behind the rate: send in the biggest hitter left
		var left_balls = overs * 6 - inn.balls
		var need = (inn.target - inn.runs) * 6.0 / max(1, left_balls)
		if need > crr() + 1.5 and need > 9.0:
			var best = -1
			for pid in t.xi:
				if not inn.card.has(pid) and W.bat_ovr(P[pid]) >= 45 and (best == -1 or P[pid].a.pw > P[best].a.pw):
					best = pid
			if best != -1:
				return _add_batter(inn, best)
	if nb != -1 and nb in t.xi and not inn.card.has(nb):
		t["next"] = -1
		return _add_batter(inn, nb)
	for pid in t.xi:
		if not inn.card.has(pid):
			return _add_batter(inn, pid)
	return -1


func _add_batter(inn: Dictionary, pid: int) -> int:
	inn.card[pid] = {"r": 0, "b": 0, "4": 0, "6": 0, "out": false, "how": "not out", "dots": 0}
	inn.order.append(pid)
	return pid


func batters_left(team: int) -> Array:
	# who has not batted yet in the current innings, in order
	var inn = inns[cur]
	var out = []
	for pid in teams[team].xi:
		if not inn.card.has(pid):
			out.append(pid)
	return out


# ---------------------------------------------------------------- phases and helpers

func phase(over: int) -> String:
	if over < (6 if overs >= 20 else int(ceil(overs * 0.3))):
		return "pp"
	if over >= overs - 4:
		return "death"
	return "mid"


func _cut_to(n: int):
	overs = n
	max_ov = int(ceil(n / 5.0))


# DLS-style resources: share of a T20 innings left with u overs to come and w wickets down (100 = a full innings)
const DLS_G = [1.0, 0.93, 0.85, 0.75, 0.63, 0.5, 0.37, 0.25, 0.14, 0.06, 0.0]


static func resources(u: float, w: int) -> float:
	var g = DLS_G[clampi(w, 0, 10)]
	if g <= 0.0 or u <= 0.0:
		return 0.0
	var full = 1.0 - exp(-20.0 / 30.0)
	return 100.0 * g * (1.0 - exp(-u / (30.0 * g))) / full


func _rain_break(inn: Dictionary):
	# rain in the chase: overs are lost, the target comes down by the resources the chasing side lost
	var done_ov = inn.balls / 6.0
	var to = int(rain.to)
	var lost = resources(overs - done_ov, inn.wkts) - resources(to - done_ov, inn.wkts)
	rain["lost"] = lost
	rain["applied"] = true
	rain["from"] = overs
	var first = inns[0].runs
	_cut_to(to)
	inn.target = int(floor(first * (100.0 - lost) / 100.0)) + 1
	rain["target"] = inn.target
	rain["at_balls"] = inn.balls
	rain["score"] = [inn.runs, inn.wkts]
	rain["show"] = true          # the match screen shows the DLS graphic once


func dls_par() -> int:
	# after a rain cut: the score the chasing side needs to be level at this moment
	if rain.get("kind", "") != "chase" or not rain.get("applied", false) or cur != 1:
		return -1
	var inn = inns[1]
	var left = overs - inn.balls / 6.0
	var used = 100.0 - rain.get("lost", 0.0) - resources(left, inn.wkts)
	return int(floor(inns[0].runs * used / 100.0))


func over_no() -> int:
	return inns[cur].balls / 6 if cur >= 0 else 0


func ball_in_over() -> int:
	return inns[cur].balls % 6


func rrr() -> float:
	var inn = inns[cur]
	if inn.target == null:
		return 0.0
	var need = inn.target - inn.runs
	var left = overs * 6 - inn.balls
	return 99.0 if left <= 0 else need * 6.0 / left


func crr() -> float:
	var inn = inns[cur]
	return 0.0 if inn.balls == 0 else inn.runs * 6.0 / inn.balls


func overs_text(balls: int) -> String:
	return "%d.%d" % [balls / 6, balls % 6] if balls % 6 != 0 else str(balls / 6)


func bowled_overs(inn: Dictionary, pid: int) -> int:
	return inn.bowling.get(pid, {}).get("balls", 0) / 6


func can_bowl(inn: Dictionary, pid: int) -> bool:
	return pid != inn.last_bowler and bowled_overs(inn, pid) < max_ov and pid in teams[inn.bowl].xi


func bowl_skill(p: Dictionary, ph: String) -> float:
	var a = p.a
	if p.style == "":
		return a.bw * 0.6
	var b = a.bw * 0.7 + a.vr * 0.3
	if ph == "death":
		b = a.bw * 0.4 + a.dt * 0.45 + a.vr * 0.15
	if W.is_spin(p):
		if ph == "pp": b -= 3
		elif ph == "mid": b += 2
		if ph == "mid" and "mystery" in p.traits: b += 4
	elif ph == "pp" and "swing" in p.traits:
		b += 5
	if pitch == "turning":
		b += 6 if W.is_spin(p) else -2
	elif pitch == "green" and W.is_pace(p):
		b += 4 if ph == "pp" else 2
	elif pitch == "slow":
		b += 3 if W.is_spin(p) else 0
	if dew and cur >= 1 and not super_over:
		b -= 5 if W.is_spin(p) else 2
	b += (float(p.conf) - 55.0) * 0.06 + (float(p.form) - 50.0) * 0.05
	return b


func _auto_bowler(inn: Dictionary) -> int:
	var t = teams[inn.bowl]
	var ov = inn.balls / 6
	var ph = phase(ov)
	var left = overs - ov
	# the game plan names a bowler for this over: he bowls it if he still can
	var op = t.get("tac", {}).get("overs", {})
	if op.has(str(ov)) and can_bowl(inn, int(op[str(ov)])):
		return int(op[str(ov)])
	var best = -1
	var best_s = -999.0
	var cands = []
	for pid in t.xi:
		var p = P[pid]
		if not can_bowl(inn, pid):
			continue
		if p.style == "" and p.a.bw < 40:
			continue
		cands.append(pid)
	if cands.is_empty():
		for pid in t.xi:
			if can_bowl(inn, pid):
				cands.append(pid)
	# overs the others can still bowl: keep enough cover so the full twenty get bowled by proper bowlers
	for pid in cands:
		var p = P[pid]
		var s = bowl_skill(p, ph)
		var rem = max_ov - bowled_overs(inn, pid)
		# save the best death bowlers for the end; use them up if overs are running out
		if ph != "death" and p.a.dt >= 70 and W.is_pace(p) and rem <= 2 and left > 4:
			s -= 8
		if ph == "pp" and W.is_spin(p): s -= 2
		if ph == "death" and W.is_spin(p): s -= 4
		# match-up with the striker
		var st = P[inn.striker]
		if W.is_spin(p) and "spin_hitter" in st.traits: s -= 4
		if W.is_pace(p) and "pace_hitter" in st.traits: s -= 4
		var sv = st.a.bs if W.is_spin(p) else st.a.bp
		s += (60 - sv) * 0.08
		# spread the overs: someone with many left must bowl soon
		s += rem * 1.2 * (1.0 if left <= 8 else 0.5)
		s += r.randf_range(-2.5, 2.5)
		# the coach's plan: the bowlers named for this phase come first, in the order given
		var plan = t.get("tac", {}).get("bowl", {}).get(ph, [])
		var at = plan.find(pid)
		if at >= 0:
			s += 9.0 - at * 1.5
		if s > best_s:
			best_s = s
			best = pid
	return best


func _auto_field(inn: Dictionary) -> Variant:
	var ov = inn.balls / 6
	var ph = phase(ov)
	var tac = teams[inn.bowl].get("tac", {})
	if not tac.is_empty() and not FLD.is_auto(tac.get("field", {}).get(ph, -1)):
		return tac.field[ph]
	if inn.target != null:
		var need = rrr()
		if need > 12: return 0
		if need < 7.5 and inn.wkts < 5: return 2
	if ph == "pp":
		return 0 if inn.wkts == 0 and r.randf() < 0.4 else 1
	if ph == "death":
		return 2 if inn.wkts < 6 else 1
	return 1 if inn.wkts < 4 else 0


func _auto_plan(inn: Dictionary, bowler: Dictionary) -> String:
	var ph = phase(inn.balls / 6)
	if W.is_spin(bowler):
		return "stumps" if r.randf() < 0.6 else "wide"
	if ph == "death":
		if bowler.a.dt >= 62: return "yorkers"
		return "slower" if bowler.a.vr >= 58 else "wide"
	if ph == "pp":
		return "stumps"
	return "short" if "enforcer" in bowler.traits and r.randf() < 0.5 else ("stumps" if r.randf() < 0.6 else "slower")


func auto_intent(inn: Dictionary, pid: int) -> int:
	var p = P[pid]
	var ov = inn.balls / 6
	var ph = phase(ov)
	var c = inn.card.get(pid, {"b": 0})
	var i = 2
	if ph == "pp": i = 3
	elif ph == "death": i = 4 if inn.wkts < 6 and ov >= 18 else 3
	if ph == "mid":
		i = 2
		if ov >= 13 and inn.wkts <= 4: i = 3
	var role = W.bat_role(p)
	var tac = teams[inn.bat].get("tac", {})
	if not tac.is_empty() and int(tac.get("bat", {}).get(ph, -1)) >= 0:
		i = int(tac.bat[ph])
		if role == "Tail" and ph != "death": i = min(i, 2)
	elif role == "Finisher" and ph != "pp": i += 1
	if role == "Anchor" and ph == "mid": i -= 0
	if role == "Tail": i = 3 if ph == "death" else 2
	if int(teams[inn.bat].get("style", -1)) == 0 and tac.get("bat", {}).get(ph, -1) == -1 and role != "Tail":
		i += 1    # an aggressive-batting coach
	# the game plan's situation rules
	var rules = tac.get("bat", {}) if not tac.is_empty() else {}
	if rules.get("rebuild", false) and inn.wkts >= 3 and ov < 6:
		i = min(i, 1)
	if rules.get("launch", false) and ov >= 15 and inn.wkts <= 4:
		i = 4
	# wickets falling: rebuild
	if inn.wkts >= 3 and ov < 8: i -= 1
	if inn.wkts >= 5 and ov < 14: i -= 1
	if c.b < 4 and ph != "death": i -= 1
	if inn.target != null:
		var need = rrr()
		var left = overs * 6 - inn.balls
		if need > 13: i = 4
		elif need > 10.5: i = max(i, 3)
		elif need < 6.5 and left > 18: i = min(i, 2)
		if need < 5 and left > 24: i = 1
	return clampi(i, 0, 4)


func intent_of(inn: Dictionary, pid: int) -> int:
	var t = teams[inn.bat]
	var v = int(t.bat.intent.get(pid, -1))
	if v < 0 or not t.user:
		return auto_intent(inn, pid)
	return v


# ---------------------------------------------------------------- overs

func begin_over():
	# choose the bowler, field and plan for the coming over
	var inn = inns[cur]
	var t = teams[inn.bowl]
	var b = int(t.bowl.get("bowler", -1)) if t.user else -1
	if b < 0 or not can_bowl(inn, b):
		b = _auto_bowler(inn)
	inn.bowler = b
	if not inn.bowling.has(b):
		inn.bowling[b] = {"balls": 0, "r": 0, "w": 0, "dots": 0, "wd": 0, "nb": 0, "maid": 0, "4": 0, "6": 0}
		inn.bowl_order.append(b)
	var f = t.bowl.get("field", -1) if t.user else -1
	# the game plan's field and plan for this bowler, used when the over-break choice is left on Auto
	var per = t.get("tac", {}).get("per", {}).get(str(b), {})
	if FLD.is_auto(f) and t.user:
		f = per.get("field", -1)
	if FLD.is_auto(f):
		f = _auto_field(inn)
	# the nine spots (made legal for the phase), who stands in each, and the old three-way label
	var pp = phase(inn.balls / 6) == "pp"
	inn["field_id"] = f
	inn["spots"] = FLD.spots_of(f, t.get("tac", {}), pp)
	var wk = _keeper(inn)
	inn["spot_who"] = FLD.assign(inn.spots, t.xi.filter(func(pid): return pid != wk and pid != b), P)
	inn.field = FLD.kind_of(inn.spots)
	var pl = str(t.bowl.get("plan", "auto")) if t.user else "auto"
	if pl == "auto" and t.user:
		pl = str(per.get("plan", "auto"))
	inn.plan = pl if pl != "auto" else _auto_plan(inn, P[b])
	inn.over_runs = 0
	inn.over_balls = []
	if t.user:
		t.bowl.bowler = -1      # the bowler has to be picked again each over (he cannot bowl two in a row)


func end_over():
	var inn = inns[cur]
	var bw = inn.bowling[inn.bowler]
	if inn.over_runs == 0 and inn.over_balls.size() >= 6:
		bw.maid += 1
	inn.overs.append({"bowler": inn.bowler, "runs": inn.over_runs, "balls": inn.over_balls.duplicate(), "score": inn.runs, "wkts": inn.wkts})
	inn.last_bowler = inn.bowler
	inn.bowler = -1
	# change ends
	var s = inn.striker
	inn.striker = inn.non
	inn.non = s
	for k in 2:
		timeout_boost[k] = max(0, timeout_boost[k] - 1)


func innings_over() -> bool:
	var inn = inns[cur]
	if inn.get("so", false):
		return _so_check(inn) or inn.striker == -1
	if inn.wkts >= 10 or inn.balls >= overs * 6 or inn.striker == -1:
		return true
	if inn.target != null and inn.runs >= inn.target:
		return true
	return false


func step_ball() -> Dictionary:
	# play one delivery (wides and no-balls are deliveries too) and return its event
	if done or pending != null:
		return {}
	var inn = inns[cur]
	if inn.bowler == -1:
		begin_over()
	var ev = _deliver(inn)
	var more = _cmore(inn, ev)
	if more != "":
		ev.text += "  " + more
	events.append(ev)
	if pending != null:
		return ev
	_after_ball(inn, ev)
	return ev


func _after_ball(inn: Dictionary, ev: Dictionary):
	if ev.get("legal", true) and inn.balls % 6 == 0 and inn.balls > 0 and not innings_over():
		end_over()
		if cur == 1 and not super_over and rain.get("kind", "") == "chase" and not rain.get("applied", false) and inn.balls >= int(rain.at) * 6:
			_rain_break(inn)
	if innings_over():
		if inn.bowler != -1:
			end_over()
		_innings_done()


func step_over() -> Array:
	# play to the end of the current over (or until something needs the user)
	var out = []
	if done:
		return out
	var start_inn = cur
	var inn = inns[cur]
	if inn.bowler == -1:
		begin_over()
	while not done and pending == null and cur == start_inn and inns[cur].bowler != -1:
		out.append(step_ball())
	return out


func sim_all():
	# whole match, nobody deciding anything (every side plays automatically)
	for t in teams:
		t.user = false
	if toss.is_empty():
		do_toss()
	var guard = 0
	while not done and guard < 2000:
		if pending != null:
			resolve_review(_ai_review(pending))
		else:
			step_ball()
		guard += 1


func _innings_done():
	var inn = inns[cur]
	inn.striker = -1 if inn.wkts >= 10 else inn.striker
	if super_over:
		_so_innings_done()
		return
	if cur == 0:
		_start_innings(inn.bowl, inn.runs + 1)
	else:
		_finish()


# ---------------------------------------------------------------- one delivery

func _tired(p: Dictionary) -> float:
	# rating points lost to tiredness (fitness.gd keeps "fresh", 0-100)
	return max(0.0, 62.0 - float(p.get("fresh", 100.0))) * 0.14


func _probs(inn: Dictionary, bat: Dictionary, bwl: Dictionary, intent: int) -> Array:
	var ov = inn.balls / 6
	var ph = phase(ov)
	var pr = BASE[ph].duplicate()
	var spin = W.is_spin(bwl)
	var a = bat.a
	var S = (a.bs if spin else a.bp) * 0.78 + a.tm * 0.22
	var c = inn.card[bat.id]
	S -= max(0, 8 - c.b) * 0.6                       # a new batter is not yet in
	S += (float(bat.conf) - 55.0) * 0.07 + (float(bat.form) - 50.0) * 0.05
	if playoff and "big_match" in bat.traits: S += 3
	var B = bowl_skill(bwl, ph)
	if bwl.style == "": B = bwl.a.bw * 0.6
	# the coaches' edges (tactics, difficulty), motivation in the last five overs, and the coach's style
	var tbat = teams[inn.bat]
	var tbwl = teams[inn.bowl]
	S += float(tbat.get("edge", 0.0)) + (float(tbat.get("clutch", 0.0)) if ov >= 15 else 0.0)
	B += float(tbwl.get("edge", 0.0)) + (float(tbwl.get("clutch", 0.0)) if ov >= 15 else 0.0)
	if (int(tbwl.get("style", -1)) == 1 and spin) or (int(tbwl.get("style", -1)) == 2 and not spin and bwl.style != ""):
		B += 1.0
	var fatigue = 0.0
	S -= _tired(bat)
	B -= _tired(bwl)
	var d = (S - B) / 24.0      # backtest 2026-12-19: /20 made favourites win too often
	var x = float(intent) - 2.0
	var tb = teams[inn.bat]
	var tgt = str(tb.bat.get("target", "")) if tb.user else ""
	if (tgt == "spin" and spin) or (tgt == "pace" and not spin):
		x += 0.7
	elif tgt != "" and x > 0:
		x -= 0.4
	if free_hit:
		x = 2.4
	var pw = a.pw / 70.0
	# dot, 1, 2, 3, 4, 6, wicket
	pr[0] *= exp(-0.18 * d - 0.24 * x)
	pr[1] *= exp(0.05 * d - 0.06 * abs(x) + (a.rn - 55) * 0.004) * (1.12 if intent == 1 else 1.0)
	pr[2] *= exp(0.08 * d) * (0.6 + a.rn / 140.0)
	pr[4] *= exp(0.22 * d + 0.15 * x) * (0.75 + pw * 0.25)
	pr[5] *= exp(0.27 * d + 0.30 * x) * (0.35 + pw * 0.65)
	pr[6] *= exp(-0.26 * d + 0.15 * x)
	if intent == 0:
		pr[6] *= 0.75
		pr[0] *= 1.25
	# traits
	if spin and "spin_hitter" in bat.traits: pr[4] *= 1.15; pr[5] *= 1.2
	if not spin and "pace_hitter" in bat.traits: pr[4] *= 1.15; pr[5] *= 1.15
	if ph == "death" and "death_hitter" in bat.traits: pr[5] *= 1.25
	if ph == "pp" and "pp_hitter" in bat.traits: pr[4] *= 1.18
	# field
	if inn.has("spots"):
		FLD.effect(inn.spots, pr, str(inn.plan), spin, ph == "pp")
	# plan
	match inn.plan:
		"yorkers":
			var q = (bwl.a.dt - 58) / 18.0
			pr[6] *= exp(0.15 * q); pr[4] *= exp(-0.14 * q); pr[5] *= exp(-0.28 * q)
		"short":
			if not spin:
				var weak = (60 - a.bp) / 30.0
				pr[6] *= (1.08 + max(0.0, weak) * 0.15) * (1.1 if "enforcer" in bwl.traits else 1.0)
				pr[5] *= 1.15
				pr[0] *= 1.08
		"slower":
			var q2 = (bwl.a.vr - 58) / 18.0
			pr[4] *= exp(-0.1 * q2); pr[5] *= exp(-0.12 * q2); pr[6] *= exp(0.06 * q2)
		"wide":
			pr[4] *= 0.88; pr[5] *= 0.85; pr[1] *= 1.05; pr[6] *= 0.94
		"stumps":
			pr[6] *= 1.06; pr[1] *= 1.03; pr[5] *= 1.04
	if pitch == "flat":
		pr[4] *= 1.1; pr[5] *= 1.14; pr[6] *= 0.92
	elif pitch == "turning" and spin:
		pr[6] *= 1.08
	elif pitch == "slow":
		pr[4] *= 0.9; pr[5] *= 0.86; pr[1] *= 1.05
		if inn.plan == "slower": pr[6] *= 1.06
	if dew and cur == 1:
		pr[4] *= 1.05; pr[5] *= 1.04
	# a chase under pressure
	if inn.target != null:
		var need = rrr()
		var press = clamp((need - 8.5) / 4.0, 0.0, 2.0)
		var calm = 0.5 if "ice" in bat.traits or "finisher" in bat.traits else 1.0
		pr[6] *= 1.0 + 0.12 * press * (1.0 - a.tm / 160.0) * calm
	# a strategic timeout settles the side that called it for the next over
	if timeout_boost[inn.bat] > 0: pr[6] *= 0.88; pr[0] *= 0.94
	if timeout_boost[inn.bowl] > 0: pr[6] *= 1.1; pr[4] *= 0.94
	if free_hit:
		pr[6] *= 0.08      # only a run out
	return pr


func _pick(pr: Array) -> int:
	var tot = 0.0
	for v in pr:
		tot += v
	var x = r.randf() * tot
	for i in pr.size():
		x -= pr[i]
		if x <= 0:
			return i
	return 0


func _deliver(inn: Dictionary) -> Dictionary:
	var bat_id = inn.striker
	var bwl_id = inn.bowler
	var bat = P[bat_id]
	var bwl = P[bwl_id]
	var spin = W.is_spin(bwl)
	var ov = inn.balls / 6
	var ev = {"inn": cur, "over": ov, "ball": inn.balls % 6 + 1, "bat": bat_id, "non": inn.non, "bwl": bwl_id, "runs": 0, "bat_runs": 0,
		"extra": "", "legal": true, "wkt": null, "text": "", "ang": 0.0, "dist": 0.0, "free_hit": free_hit}
	var bc = inn.bowling[bwl_id]
	var card = inn.card[bat_id]
	# wides and no-balls
	var pwd = 0.025 * (1.25 - bwl.a.bw / 200.0)
	if inn.plan == "wide": pwd *= 1.7
	if inn.plan == "yorkers" and bwl.a.dt < 60: pwd *= 1.3
	if inn.plan == "short": pwd *= 1.2
	if spin: pwd *= 0.55
	var pnb = 0.0045 if not spin else 0.0015
	if r.randf() < pwd:
		var wr = 1
		if r.randf() < 0.03:
			wr = 5
		inn.runs += wr
		inn.ext.w += wr
		bc.r += wr
		bc.wd += 1
		inn.over_runs += wr
		inn.part[0] += wr
		ev.runs = wr
		ev.extra = "wd"
		ev.legal = false
		inn.over_balls.append("wd" if wr == 1 else "%dwd" % wr)
		ev.text = _ctext(ev, inn)
		return ev
	var no_ball = r.randf() < pnb
	var intent = intent_of(inn, bat_id)
	var pr = _probs(inn, bat, bwl, intent)
	if no_ball:
		pr[6] *= 0.08
	var o = _pick(pr)
	var was_free = free_hit
	free_hit = false
	if no_ball:
		inn.runs += 1
		inn.ext.nb += 1
		bc.r += 1
		bc.nb += 1
		inn.over_runs += 1
		ev.extra = "nb"
		ev.legal = false
		free_hit = true
	else:
		inn.balls += 1
		bc.balls += 1
		card.b += 1
	var runs = [0, 1, 2, 3, 4, 6, 0][o]
	if o == 6:
		var how = _how_out(inn, bat, bwl, spin)
		# umpire's decision, and maybe a review
		if how.how in ["lbw", "caught behind"]:
			# given out on the field; now and then the umpire is wrong. The batting side may review.
			var wrong = r.randf() < (0.14 if how.how == "lbw" else 0.08)
			ev["appeal"] = {"kind": how.how, "given": true, "truth": not wrong, "side": inn.bat}
			ev.wkt = how
			if inn.reviews[inn.bat] > 0:
				if teams[inn.bat].user:
					pending = {"ev": ev, "side": inn.bat}
					return ev
				resolve_review(_ai_review({"ev": ev, "side": inn.bat}), ev)
				return ev
			_apply_wicket(inn, ev, how)
		elif how.how == "dropped":
			ev["dropped"] = how.fielder
			runs = 1 if r.randf() < 0.45 else 0
			_runs(inn, ev, bat_id, runs, bc, card)
		else:
			ev.wkt = how
			_apply_wicket(inn, ev, how)
	else:
		# leg byes off a dot
		if o == 0 and r.randf() < 0.07:
			var lb = 1 if r.randf() < 0.85 else (4 if r.randf() < 0.5 else 2)
			inn.runs += lb
			inn.ext.lb += lb
			inn.over_runs += lb
			inn.part[0] += lb
			ev.runs = lb
			ev.extra = "lb"
			card.dots += 1
			bc.dots += 1
			inn.over_balls.append("%dlb" % lb)
			ev.text = _ctext(ev, inn)
			if lb % 2 == 1:
				_swap(inn)
			return ev
		# an lbw shout turned down that the bowling side might review
		if o == 0 and not was_free and r.randf() < 0.035:
			var truth = r.randf() < 0.22
			ev["appeal"] = {"kind": "lbw", "given": false, "truth": truth, "side": inn.bowl}
			if inn.reviews[inn.bowl] > 0:
				if teams[inn.bowl].user:
					_runs(inn, ev, bat_id, 0, bc, card)
					pending = {"ev": ev, "side": inn.bowl}
					return ev
				if _ai_review({"ev": ev, "side": inn.bowl}):
					inn.reviews[inn.bowl] = inn.reviews[inn.bowl] - (0 if truth else 1)
					ev.appeal["reviewed"] = true
					if truth:
						ev.appeal["overturned"] = true
						var how2 = {"how": "lbw", "fielder": -1, "out": bat_id}
						ev.wkt = how2
						_apply_wicket(inn, ev, how2)
						return ev
		# run out attempts on aggressive running
		var running = int(teams[inn.bat].bat.get("running", 0)) if teams[inn.bat].user else (1 if inn.target != null and rrr() > 10 else 0)
		if o in [1, 2] and r.randf() < (0.006 if running == 0 else 0.016) * (1.4 - bat.a.rn / 100.0):
			var out_pid = bat_id if r.randf() < 0.5 or inn.non < 0 or not inn.card.has(inn.non) else inn.non
			var f = _fielder(inn, false)
			var how3 = {"how": "run out", "fielder": f, "out": out_pid}
			runs = o - 1 if o > 1 else 0
			if runs > 0:
				_runs(inn, ev, bat_id, runs, bc, card)
			ev.wkt = how3
			_apply_wicket(inn, ev, how3)
			return ev
		if running == 1 and o == 1 and r.randf() < 0.07:
			runs = 2
		_runs(inn, ev, bat_id, runs, bc, card)
	return ev


func _runs(inn: Dictionary, ev: Dictionary, bat_id: int, runs: int, bc: Dictionary, card: Dictionary):
	inn.runs += runs
	bc.r += runs
	card.r += runs
	inn.over_runs += runs
	inn.part[0] += runs
	ev.runs += runs
	ev.bat_runs = runs
	if runs == 0:
		card.dots += 1
		if ev.legal:
			bc.dots += 1
			inn.dots += 1
	if runs == 4:
		card["4"] += 1
		bc["4"] += 1
		inn.fours += 1
	if runs == 6:
		card["6"] += 1
		bc["6"] += 1
		inn.sixes += 1
	# where it went: an angle round the ground (0 = straight back past the bowler, clockwise from the batter's view)
	if runs > 0 or r.randf() < 0.5:
		var hand = 1.0 if P[bat_id].hand == "R" else -1.0
		var ang = r.randf_range(-PI, PI)
		if runs >= 4:
			ang = FLD.gap_angle(inn.spots, hand, r) if inn.has("spots") else r.randfn(0.6 * hand, 1.1)
		var dist = 1.0 if runs >= 4 else (r.randf_range(0.55, 0.95) if runs >= 2 else r.randf_range(0.25, 0.65))
		if runs == 0: dist = r.randf_range(0.08, 0.35)
		ev.ang = ang
		ev.dist = dist
		inn.shots.append([bat_id, ang, dist, runs, inn.overs.size()])
	var tag = str(runs) if runs > 0 else "."
	if ev.extra == "nb": tag = "nb" + (str(runs) if runs > 0 else "")
	inn.over_balls.append(tag)
	ev.text = _ctext(ev, inn)
	if runs % 2 == 1:
		_swap(inn)


func _swap(inn: Dictionary):
	var s = inn.striker
	inn.striker = inn.non
	inn.non = s


func _how_out(inn: Dictionary, bat: Dictionary, bwl: Dictionary, spin: bool) -> Dictionary:
	var x = r.randf()
	var how = "caught"
	if spin:
		if x < 0.48: how = "caught"
		elif x < 0.65: how = "bowled"
		elif x < 0.83: how = "lbw"
		elif x < 0.95: how = "stumped"
		else: how = "caught"
	else:
		if x < 0.63: how = "caught"
		elif x < 0.81: how = "bowled"
		elif x < 0.95: how = "lbw"
		elif x < 0.99: how = "caught"
		else: how = "hit wicket"
	var f = -1
	var at := ""
	if how == "caught":
		var behind = (not spin and r.randf() < 0.24) or (spin and r.randf() < 0.08)
		if behind:
			how = "caught behind"
			f = _keeper(inn)
		elif r.randf() < 0.05:
			f = bwl.id
			how = "caught and bowled"
		else:
			f = _fielder(inn, true)
			at = str(inn.get("catch_at", ""))
		# a catch can go down
		var fp = P[f]
		var drop = 0.085 * (1.45 - fp.a.fd / 100.0)
		if "gun_fielder" in fp.traits: drop *= 0.55
		if r.randf() < drop:
			return {"how": "dropped", "fielder": f, "out": -1}
	elif how == "stumped":
		f = _keeper(inn)
		if r.randf() < 0.18 * (1.3 - P[f].a.kp / 100.0):
			return {"how": "dropped", "fielder": f, "out": -1}
	return {"how": how, "fielder": f, "out": bat.id, "at": at}


func _keeper(inn: Dictionary) -> int:
	var t = teams[inn.bowl]
	if t.has("wk") and t.wk in t.xi:
		return t.wk
	var best = t.xi[0]
	for pid in t.xi:
		if P[pid].a.kp > P[best].a.kp:
			best = pid
	t["wk"] = best
	return best


func _fielder(inn: Dictionary, catch: bool) -> int:
	# with a field set: the man at the spot the ball went to
	if catch and inn.has("spots") and inn.has("spot_who"):
		var bw = P.get(inn.bowler, null)
		var i = FLD.catch_spot(inn.spots, bw != null and W.is_spin(bw), r)
		var who = int(inn.spot_who[i])
		if who >= 0:
			inn["catch_at"] = FLD.spot_name(float(inn.spots[i][0]), float(inn.spots[i][1]))
			return who
	var t = teams[inn.bowl]
	var tot = 0.0
	var wk = _keeper(inn)
	var ws = []
	for pid in t.xi:
		if pid == wk or pid == inn.bowler:
			ws.append(0.0)
			continue
		var w = 0.6 + P[pid].a.fd / 60.0
		ws.append(w)
		tot += w
	var x = r.randf() * tot
	for i in t.xi.size():
		x -= ws[i]
		if x <= 0 and ws[i] > 0:
			return t.xi[i]
	return t.xi[0]


func _apply_wicket(inn: Dictionary, ev: Dictionary, how: Dictionary):
	var out_pid = how.out
	var c = inn.card[out_pid]
	c.out = true
	c.how = how.how
	c["bowler"] = inn.bowler
	c["fielder"] = how.fielder
	inn.wkts += 1
	if how.how != "run out":
		inn.bowling[inn.bowler].w += 1
	inn.fow.append([inn.wkts, inn.runs, out_pid, inn.balls])
	inn.part = [0, 0]
	if ev.bat_runs == 0 and ev.extra == "":
		if ev.legal and not inn.over_balls.size() > 6:
			pass
	inn.over_balls.append("W")
	ev.text = _ctext(ev, inn)
	var nb = _next_batter(inn) if inn.wkts < 10 else -1
	if out_pid == inn.striker:
		inn.striker = nb
	else:
		inn.non = nb
	if nb == -1:
		inn.striker = -1 if out_pid == inn.striker or inn.striker == out_pid else inn.striker


# ---------------------------------------------------------------- reviews

func _ai_review(pd: Dictionary) -> bool:
	# sides review more often when the decision really was wrong
	var ap = pd.ev.get("appeal", {})
	var wrong = ap.get("truth", false) != ap.get("given", false)
	return r.randf() < (0.72 if wrong else 0.16)


func resolve_review(do_review: bool, ev_in = null):
	# answer a pending review (or an AI one, passed in ev_in)
	var ev = ev_in if ev_in != null else pending.ev
	var side = ev.appeal.side
	var inn = inns[ev.inn]
	pending = null
	var ap = ev.appeal
	var bat_id = ev.bat
	if ap.given:
		# the batter is out on the field
		if do_review:
			ap["reviewed"] = true
			if ap.truth == false:
				ap["overturned"] = true
				ev.wkt = null
				inn.card[bat_id].dots += 1
				inn.bowling[ev.bwl].dots += 1
				inn.over_balls.append(".")
				ev.text = _ctext(ev, inn)
			else:
				inn.reviews[side] -= 1
				_apply_wicket(inn, ev, ev.wkt)
		else:
			_apply_wicket(inn, ev, ev.wkt)
		if not ap.get("overturned", false) and do_review and ap.truth == false:
			pass
		if do_review and ap.get("overturned", false):
			pass
	else:
		if do_review:
			ap["reviewed"] = true
			if ap.truth:
				ap["overturned"] = true
				var how = {"how": "lbw", "fielder": -1, "out": bat_id}
				ev.wkt = how
				# undo the dot already counted
				inn.over_balls.pop_back()
				_apply_wicket(inn, ev, how)
			else:
				inn.reviews[side] -= 1
	if ev_in == null:
		_after_ball(inn, ev)


# ---------------------------------------------------------------- super sub and timeouts

func swap_sub(team: int, out_pid: int, in_pid: int) -> String:
	if sub_used[team]:
		return "The Super Sub has already been used"
	var t = teams[team]
	if not in_pid in t.subs or not out_pid in t.xi:
		return "Not possible"
	var inn = inns[cur] if cur >= 0 else null
	if inn != null and (out_pid == inn.striker or out_pid == inn.non or out_pid == inn.bowler):
		return "He is out in the middle"
	var i = t.xi.find(out_pid)
	t.xi[i] = in_pid
	t.subs.erase(in_pid)
	t["subbed"] = [out_pid, in_pid]
	if t.get("wk", -1) == out_pid:
		t.erase("wk")
	sub_used[team] = true
	if inn != null:
		events.append({"inn": cur, "over": over_no(), "ball": 0, "sub": [out_pid, in_pid], "team": team,
			"text": "Super Sub: %s comes in for %s." % [_nm(in_pid), _nm(out_pid)]})
	return ""


func _ai_super_sub(team_batted_first: int):
	# between innings: the side that batted swaps a batter for a bowler; the side that bowled swaps a bowler for a batter
	for k in 2:
		var t = teams[k]
		if t.user or sub_used[k] or t.subs.is_empty():
			continue
		var batted = k == inns[0].bat
		var best_in = -1
		var best_v = -1.0
		for pid in t.subs:
			var v = W.bowl_ovr(P[pid]) if batted else W.bat_ovr(P[pid])
			if v > best_v:
				best_v = v
				best_in = pid
		var worst_out = -1
		var worst_v = 999.0
		for pid in t.xi:
			var p = P[pid]
			if pid == t.get("wk", -1) or pid == _keeper_of(k):
				continue
			var v = W.bat_ovr(p) if batted else W.bowl_ovr(p)
			# a batter who has had his innings / a bowler who has bowled out
			if batted and W.bat_ovr(p) < 45:
				continue
			if not batted and inns[0].bowling.get(pid, {}).get("balls", 0) == 0 and W.bowl_ovr(p) > 50:
				continue
			if v < worst_v:
				worst_v = v
				worst_out = pid
		if best_in != -1 and worst_out != -1 and best_v > worst_v + 8:
			var i = t.xi.find(worst_out)
			t.xi[i] = best_in
			t.subs.erase(best_in)
			t["subbed"] = [worst_out, best_in]
			sub_used[k] = true


func _keeper_of(team: int) -> int:
	var t = teams[team]
	var best = t.xi[0]
	for pid in t.xi:
		if P[pid].a.kp > P[best].a.kp:
			best = pid
	return best


func call_timeout(team: int) -> bool:
	if timeout_used[team]:
		return false
	timeout_used[team] = true
	timeout_boost[team] = 1
	return true


# ---------------------------------------------------------------- the end

func _finish():
	var a = inns[0]
	var b = inns[1]
	if b.runs >= b.target:
		var left = 10 - b.wkts
		var balls_left = overs * 6 - b.balls
		result = {"winner": b.bat, "text": "%s won by %d wicket%s (%d ball%s left)%s" % [_tn(b.bat), left, "" if left == 1 else "s", balls_left, "" if balls_left == 1 else "s", " (DLS)" if rain.has("target") else ""],
			"margin_w": left, "margin_r": 0, "balls_left": balls_left}
	elif b.runs < b.target - 1:
		var m = b.target - 1 - b.runs
		var dls = " (DLS)" if rain.has("target") else ""
		result = {"winner": a.bat, "text": "%s won by %d run%s%s" % [_tn(a.bat), m, "" if m == 1 else "s", dls], "margin_w": 0, "margin_r": m, "balls_left": 0}
	else:
		_super_over()
		return
	_close()


func _close():
	done = true
	result["pom"] = player_of_match()
	result["scores"] = [score_text(0), score_text(1)]


func _super_over():
	# a tie: six balls each, three batters, the best death bowler
	super_over = true
	so_inns = []
	_so_start(inns[1].bat)


func _so_start(bat: int):
	var t = teams[bat]
	var order = t.xi.duplicate()
	order.sort_custom(func(x, y): return W.bat_ovr(P[x]) > W.bat_ovr(P[y]))
	var bt = {"cid": t.cid, "xi": order.slice(0, 3), "user": false}
	var inn = {"bat": bat, "bowl": 1 - bat, "runs": 0, "wkts": 0, "balls": 0, "ext": {"w": 0, "nb": 0, "lb": 0, "b": 0}, "card": {}, "order": [],
		"bowling": {}, "bowl_order": [], "overs": [], "fow": [], "target": (so_inns[0].runs + 1) if so_inns.size() == 1 else null, "shots": [],
		"striker": -1, "non": -1, "reviews": [0, 0], "last_bowler": -1, "bowler": -1, "over_runs": 0, "part": [0, 0], "field": 1, "plan": "yorkers",
		"fours": 0, "sixes": 0, "dots": 0, "so": true, "over_balls": []}
	inn["so_xi"] = bt.xi
	so_inns.append(inn)
	inns.append(inn)
	cur = inns.size() - 1
	inn.striker = _add_batter(inn, bt.xi[0])
	inn.non = _add_batter(inn, bt.xi[1])
	# best death bowler of the other side
	var bt2 = teams[1 - bat]
	var best = bt2.xi[0]
	for pid in bt2.xi:
		if bowl_skill(P[pid], "death") > bowl_skill(P[best], "death"):
			best = pid
	inn.bowler = best
	inn.bowling[best] = {"balls": 0, "r": 0, "w": 0, "dots": 0, "wd": 0, "nb": 0, "maid": 0, "4": 0, "6": 0}
	inn.bowl_order.append(best)


func _so_innings_done():
	var inn = inns[cur]
	if so_inns.size() == 1:
		_so_start(inn.bowl)
		return
	var a = so_inns[0]
	var b = so_inns[1]
	if b.runs > a.runs:
		result = {"winner": b.bat, "text": "%s won the Super Over" % _tn(b.bat), "margin_w": 0, "margin_r": 0, "balls_left": 0, "so": true}
	elif a.runs > b.runs:
		result = {"winner": a.bat, "text": "%s won the Super Over" % _tn(a.bat), "margin_w": 0, "margin_r": 0, "balls_left": 0, "so": true}
	else:
		# still level: most sixes in the match wins it
		var s0 = inns[0].sixes + (inns[2].sixes if inns[0].bat == inns[2].bat else inns[3].sixes)
		var s1 = inns[1].sixes + (inns[3].sixes if inns[1].bat == inns[3].bat else inns[2].sixes)
		var w = inns[0].bat if s0 >= s1 else inns[1].bat
		result = {"winner": w, "text": "%s won on sixes after a tied Super Over" % _tn(w), "margin_w": 0, "margin_r": 0, "balls_left": 0, "so": true}
	_close()


# _deliver in the super over: the innings ends at two wickets or six balls
func _so_check(inn: Dictionary) -> bool:
	return inn.get("so", false) and (inn.wkts >= 2 or inn.balls >= 6 or (inn.target != null and inn.runs >= inn.target))


func player_of_match() -> int:
	var best = -1
	var best_v = -999.0
	var win = result.get("winner", -1)
	var sc = {}
	for i in min(2, inns.size()):
		var inn = inns[i]
		for pid in inn.card:
			var c = inn.card[pid]
			var sr = c.r * 100.0 / max(1, c.b)
			sc[pid] = sc.get(pid, 0.0) + c.r + c["6"] * 1.5 + (sr - 130.0) * 0.08 * min(1.0, c.b / 15.0)
		for pid in inn.bowling:
			var bw = inn.bowling[pid]
			var econ = bw.r * 6.0 / max(1, bw.balls)
			sc[pid] = sc.get(pid, 0.0) + bw.w * 22.0 + (8.5 - econ) * 3.0 * min(1.0, bw.balls / 18.0) + bw.dots * 0.6
		for pid in inn.card:
			var c2 = inn.card[pid]
			if c2.out and c2.get("fielder", -1) >= 0:
				sc[c2.fielder] = sc.get(c2.fielder, 0.0) + 6.0
	for pid in sc:
		var v = sc[pid]
		if pid in teams[win].xi if win >= 0 else false:
			v += 12.0
		if v > best_v:
			best_v = v
			best = pid
	return best


func score_text(i: int) -> String:
	if i >= inns.size():
		return ""
	var inn = inns[i]
	return "%d/%d (%s)" % [inn.runs, inn.wkts, overs_text(inn.balls)]


func _tn(i: int) -> String:
	return str(teams[i].get("name", "Team %d" % (i + 1)))


func _nm(pid: int) -> String:
	if pid < 0 or not P.has(pid):
		return "?"
	var p = P[pid]
	return "%s %s" % [p.fn[0], p.ln]


# ---------------------------------------------------------------- commentary

const C_DOT = ["Defended back to %B.", "Beaten outside off.", "Played and missed.", "Straight to the fielder at cover.", "Dug out. Dot ball.", "Tight line, no run.", "Pushed to mid-off, no run."]
const C_ONE = ["Worked to deep midwicket for one.", "Dabbed to third man, a single.", "Pushed into the gap for one.", "Clipped off the pads for a single.", "Driven to long-off, one."]
const C_TWO = ["Placed into the gap, they come back for two.", "Good running, two.", "Swept fine, they hurry back for the second."]
const C_DOT_X = ["Good length, no run.", "Squared up, but he survives.", "Inside edge onto the pad.", "Left alone outside off."]
const C_FOUR = ["FOUR! Cracked through the covers.", "FOUR! Pulled hard, one bounce over the rope.", "FOUR! Glanced fine, no chance for the fielder.", "FOUR! Driven straight past %B.", "FOUR! Cut away square."]
const C_SIX = ["SIX! Launched over long-on!", "SIX! Into the second tier!", "SIX! Picked up over midwicket.", "SIX! Clean strike straight down the ground.", "SIX! Ramped over the keeper's head!"]


func _ctext(ev: Dictionary, inn: Dictionary) -> String:
	var b = _nm(ev.bat)
	var bw = _nm(ev.bwl)
	var t = "%s → %s: " % [bw, b]   # names only, so it reads in every language
	if ev.extra == "wd":
		return t + UI.t(("wide." if ev.runs == 1 else "wide, and it runs away for five!"))
	if ev.extra == "lb":
		return t + UI.t("leg bye%s." % ("" if ev.runs == 1 else "s, %d" % ev.runs))
	if ev.wkt != null:
		var w = ev.wkt
		var f = _nm(w.fielder) if w.fielder >= 0 else ""
		match w.how:
			"caught":
				if str(w.get("at", "")) != "":
					return t + UI.t("OUT! Caught by %s at %s." % [f, w.at])
				return t + UI.t("OUT! Caught by %s." % f)
			"caught behind": return t + UI.t("OUT! Edged and taken by %s behind the stumps." % f)
			"caught and bowled": return t + UI.t("OUT! Caught and bowled!")
			"bowled": return t + UI.t("OUT! Bowled him! The stumps are rattled.")
			"lbw": return t + UI.t("OUT! Trapped in front, lbw.")
			"stumped": return t + UI.t("OUT! Down the track, missed, stumped by %s." % f)
			"run out": return t + UI.t("OUT! Run out! %s hits the stumps, %s has to go." % [f, _nm(w.out)])
			"hit wicket": return t + UI.t("OUT! Hit wicket, he trod on his own stumps.")
	if ev.has("dropped"):
		return t + UI.t("DROPPED! %s puts it down." % _nm(ev.dropped))
	var pre = "No ball! " if ev.extra == "nb" else ""
	var L = C_DOT + C_DOT_X
	match ev.bat_runs:
		1: L = C_ONE
		2: L = C_TWO
		3: L = ["Three! Hard running in the deep."]
		4: L = C_FOUR
		6: L = C_SIX
	return t + UI.t(pre) + UI.t(L[r.randi() % L.size()]).replace("%B", bw)


func _cmore(inn: Dictionary, ev: Dictionary) -> String:
	# a second line for the moments that matter: milestones, stands, hat-tricks, big wickets, the chase going down to the wire
	if ev.is_empty() or inn.get("so", false):
		return ""
	var out = []
	if not inn.has("hat"):
		inn["hat"] = {}
	var bw = ev.bwl
	if ev.wkt != null:
		var w = ev.wkt
		if w.how != "run out":
			inn.hat[bw] = int(inn.hat.get(bw, 0)) + 1
			if inn.hat[bw] == 2:
				out.append(UI.t("%s is on a hat-trick!") % _nm(bw))
			elif inn.hat[bw] == 3:
				out.append(UI.t("HAT-TRICK! Three in three for %s!") % _nm(bw))
				ev["moment"] = "hattrick"
		if inn.card.has(w.out) and int(inn.card[w.out].r) >= 40:
			out.append(UI.t("Huge wicket. %s goes for %d.") % [_nm(w.out), int(inn.card[w.out].r)])
	elif ev.get("legal", true):
		inn.hat[bw] = 0
	if ev.wkt == null and inn.card.has(ev.bat) and int(ev.bat_runs) > 0:
		var c = int(inn.card[ev.bat].r)
		var prev = c - int(ev.bat_runs)
		for m in [50, 100, 150]:
			if prev < m and c >= m:
				ev["moment"] = "milestone"
				if m == 50:
					out.append(UI.t("FIFTY for %s! Bat raised to the crowd.") % _nm(ev.bat))
				else:
					out.append(UI.t("%d for %s! The whole ground is on its feet!") % [m, _nm(ev.bat)])
	if ev.wkt == null:
		var pt = int(inn.part[0])
		var pp = pt - int(ev.runs)
		for m in [50, 100]:
			if pp < m and pt >= m:
				out.append(UI.t("The partnership passes %d.") % m)
	if inn.target != null and not innings_over():
		var need = int(inn.target) - int(inn.runs)
		var left = overs * 6 - int(inn.balls)
		if need > 0 and left > 0:
			if left == 1:
				out.append(UI.t("%d needed off the final ball!") % need)
			elif left == 6 and ev.get("legal", true):
				out.append(UI.t("%d needed off the last over.") % need)
				if need <= 24:
					ev["moment"] = "last_over"
			elif left < 6 and need <= left * 6:
				out.append(UI.t("%d off %d now.") % [need, left])
			elif left % 6 == 0 and left <= 48 and ev.get("legal", true):
				var rr = need * 6.0 / left
				if rr >= 10.0:
					out.append(UI.t("Required rate up to %.1f.") % rr)
	return " ".join(out)
