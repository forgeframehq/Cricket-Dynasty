extends Node
# Global career state and core game logic (autoload G): the calendar, team selection, playing matches, player
# development, money, the owner, saving and loading. The season structure is in season.gd, the auction in auction.gd.

const W = preload("res://scripts/world.gd")
const E = preload("res://scripts/engine.gd")
const SN = preload("res://scripts/season.gd")
const AU = preload("res://scripts/auction.gd")
const NM = preload("res://scripts/names.gd")

const SAVE_V = 1
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const MONTHS_FULL = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const WDAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
const CUR_RATE = {"$": 1.0, "€": 0.92, "£": 0.79}
const SQUAD_MAX = 25
const SQUAD_MIN = 18

var slot := 0
var errlog = null
var settings: Dictionary = {"sound": true}
var s = null                   # the career (a Dictionary once a game is on)
var fx_by_day: Dictionary = {}
var cur: Dictionary = {}
var rng = RandomNumberGenerator.new()
var active := false
var stop_flag := false
var live = null                # the engine of the user's match while it is being played
var ui: Dictionary = {}


func _ready():
	rng.randomize()
	load_settings()


# ---------------------------------------------------------------- settings

func load_settings():
	if FileAccess.file_exists("user://settings.dat"):
		var f = FileAccess.open("user://settings.dat", FileAccess.READ)
		var d = f.get_var()
		f.close()
		if typeof(d) == TYPE_DICTIONARY:
			settings.merge(d, true)
	if not settings.has("shuffle"):
		settings["shuffle"] = true
	UI.apply_skin()
	UI.apply_perf()
	if errlog == null:
		errlog = load("res://scripts/errlog.gd").new()
		OS.add_logger(errlog)


func save_settings():
	var f = FileAccess.open("user://settings.dat", FileAccess.WRITE)
	if f != null:
		f.store_var(settings)
		f.close()


# ---------------------------------------------------------------- dates and helpers

func ymd(y: int, m: int, d: int) -> int:
	return int(Time.get_unix_time_from_datetime_dict({"year": y, "month": m, "day": d, "hour": 12, "minute": 0, "second": 0}) / 86400)


func date(dy: int) -> Dictionary:
	return Time.get_date_dict_from_unix_time(dy * 86400 + 43200)


func fmt_date(dy: int, with_year := false) -> String:
	var d = date(dy)
	var t = "%s %d %s" % [WDAYS[d.weekday], d.day, MONTHS[d.month - 1]]
	if with_year:
		t += " %d" % d.year
	return t


func short_date(dy: int) -> String:
	var d = date(dy)
	return "%d %s" % [d.day, MONTHS[d.month - 1]]


func set_date():
	cur = date(s.day)


func uc() -> Dictionary:
	return s.clubs[s.user.club]


func ul() -> Dictionary:
	return s.leagues[uc().lg]


func P(pid: int) -> Dictionary:
	return s.players[pid]


func pname(p: Dictionary) -> String:
	return "%s. %s" % [p.fn[0], p.ln]


func pfull(p: Dictionary) -> String:
	return "%s %s" % [p.fn, p.ln]


func age(p: Dictionary) -> int:
	return s.year - p.born


func nice(v: float) -> int:
	if v <= 0:
		return 0
	var mag = pow(10.0, floor(log(v) / log(10.0)) - 1)
	return int(round(v / mag) * mag)


func money(v) -> String:
	var c = str(settings.get("cur", "$"))
	var n = float(v) * float(CUR_RATE.get(c, 1.0))
	var sg = ("-" if n < 0 else "") + c
	n = abs(n)
	if n >= 1e9:
		return "%s%.2fB" % [sg, n / 1e9]
	if n >= 1e6:
		return "%s%.2fM" % [sg, n / 1e6] if n < 1e7 else "%s%.1fM" % [sg, n / 1e6]
	if n >= 1e3:
		return "%s%dK" % [sg, int(round(n / 1e3))]
	return "%s%d" % [sg, int(n)]


func value(p: Dictionary, lg = null) -> int:
	var v = W.value(p, s.year)
	if lg != null:
		v = int(v * W.league_factor(lg) / 10000.0) * 10000
	return max(20000, v)


func ovr(p: Dictionary) -> int:
	return W.ovr(p)


func is_overseas(p: Dictionary, c: Dictionary) -> bool:
	return p.nat != s.leagues[c.lg].country


func available(p: Dictionary) -> bool:
	return int(p.inj) <= 0


func msg(title: String, body: String, kind := "info", ref = null, important := false):
	s.inbox.push_front({"id": s.msg_id, "day": s.day, "title": title, "body": body, "kind": kind, "ref": ref, "read": false})
	s.msg_id += 1
	if s.inbox.size() > 80:
		s.inbox.resize(80)
	if important:
		stop_flag = true


func news(text: String):
	s.news.push_front({"day": s.day, "text": text})
	if s.news.size() > 50:
		s.news.resize(50)


func scrap(title: String, text: String):
	s.user.scrap.push_front({"day": s.day, "title": title, "text": text})
	if s.user.scrap.size() > 60:
		s.user.scrap.resize(60)


func unread() -> int:
	var n = 0
	for m in s.inbox:
		if not m.read:
			n += 1
	return n


# ---------------------------------------------------------------- new career

func new_game(profile: Dictionary, world: Dictionary, club_id: int, year: int):
	s = {"v": SAVE_V, "year": year, "day": ymd(year, 1, 10), "leagues": world.leagues, "clubs": world.clubs, "players": world.players,
		"pool": world.pool, "next_pid": world.next_pid, "fixtures": [], "inbox": [], "news": [], "msg_id": 1, "history": [], "auction": null,
		"review": null, "seed": rng.randi(), "awards": []}
	s.user = {"name": profile.get("name", "Manager"), "nat": profile.get("nat", "India"), "face": profile.get("face", {}), "club": club_id,
		"conf": 60.0, "rep": 40.0 + world.leagues[world.clubs[club_id].lg].tier * 8.0, "trophies": [], "scrap": [], "sacked": false,
		"misses": 0, "goal": {}, "jobs": [], "seasons": 0, "record": {"p": 0, "w": 0, "l": 0}, "salary": 0, "clubs": [club_id]}
	for c in s.clubs:
		c["balance"] = _start_balance(c)
		c["fin"] = {"income": {}, "spend": {}}
		c["upgrade"] = null
	set_date()
	SN.make_fixtures(year)
	for lg in s.leagues:
		lg["auction_done"] = false
	active = true
	var c = uc()
	auto_select(c)
	msg("Welcome to %s" % c.name, "The owner of %s has handed you the job. You have %d players under contract and %s to spend at the %s auction on %s.\n\nBuild a squad of %d to %d players. Then fourteen games decide who makes the top four and the playoffs." % [c.name, c.players.size(), money(c.purse), ul().name, fmt_date(SN.auction_day(ul())), SQUAD_MIN, SQUAD_MAX], "owner", null, true)
	return s


func _start_balance(c: Dictionary) -> int:
	return int([0, 3000000, 6000000, 12000000][s.leagues[c.lg].tier])


func build_index():
	fx_by_day = {}
	for f in s.fixtures:
		if not fx_by_day.has(f.day):
			fx_by_day[f.day] = []
		fx_by_day[f.day].append(f)


func user_fixture_today():
	for f in fx_by_day.get(s.day, []):
		if not f.played and (f.h == s.user.club or f.a == s.user.club):
			return f
	return null


func next_user_fixture():
	var best = null
	for f in s.fixtures:
		if not f.played and (f.h == s.user.club or f.a == s.user.club) and f.day >= s.day:
			if best == null or f.day < best.day:
				best = f
	return best


func club_fixtures(cid: int) -> Array:
	var out = []
	for f in s.fixtures:
		if f.h == cid or f.a == cid:
			out.append(f)
	out.sort_custom(func(a, b): return a.day < b.day)
	return out


# ---------------------------------------------------------------- team selection

func pick_xi(c: Dictionary, lg = null) -> Dictionary:
	# the best eleven the rules allow: at most N overseas, a keeper, at least five proper bowling options;
	# batting order openers, anchors, keeper, finishers, all-rounders, bowlers. -> {"xi", "subs", "wk"}
	if lg == null:
		lg = s.leagues[c.lg]
	var ps = []
	for pid in c.players:
		var p = s.players[pid]
		if available(p):
			ps.append(p)
	ps.sort_custom(func(a, b): return _sel_score(a) > _sel_score(b))
	var xi = []
	var os = 0
	var wk = -1
	var bowlers = 0
	var cap = int(lg.overseas_xi)
	# a keeper first
	for p in ps:
		if p.role == "WK" and (not is_overseas(p, c) or os < cap):
			xi.append(p)
			wk = p.id
			if is_overseas(p, c): os += 1
			break
	if wk == -1:
		var best = null
		for p in ps:
			if best == null or p.a.kp > best.a.kp:
				best = p
		if best != null:
			xi.append(best)
			wk = best.id
			if is_overseas(best, c): os += 1
	# five front-line bowlers
	var bw = ps.filter(func(p): return p.role in ["BOWL", "AR"] and p.style != "")
	bw.sort_custom(func(a, b): return W.bowl_ovr(a) + (6 if a.role == "AR" else 0) > W.bowl_ovr(b) + (6 if b.role == "AR" else 0))
	var spin = 0
	for p in bw:
		if bowlers >= 5:
			break
		if p in xi:
			continue
		var ov = is_overseas(p, c)
		if ov and os >= cap:
			continue
		# at least one spinner if there is a decent one
		if bowlers == 4 and spin == 0 and not W.is_spin(p):
			var sp = bw.filter(func(q): return W.is_spin(q) and not q in xi and (not is_overseas(q, c) or os < cap))
			if not sp.is_empty() and W.bowl_ovr(sp[0]) >= W.bowl_ovr(p) - 10:
				p = sp[0]
				ov = is_overseas(p, c)
		xi.append(p)
		bowlers += 1
		if W.is_spin(p): spin += 1
		if ov: os += 1
	# the best of the rest
	for p in ps:
		if xi.size() >= 11:
			break
		if p in xi:
			continue
		if p.role == "WK" and wk != -1 and W.bat_ovr(p) < 60:
			continue
		var ov2 = is_overseas(p, c)
		if ov2 and os >= cap:
			continue
		xi.append(p)
		if ov2: os += 1
	var order = batting_order(xi)
	var rest = ps.filter(func(p): return not p in xi)
	rest.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	var subs = []
	for p in rest:
		if subs.size() >= 5:
			break
		# a Super Sub cannot take the eleven past the overseas limit: only locals when the overseas places are full
		if is_overseas(p, c) and os >= cap:
			continue
		subs.append(p.id)
	return {"xi": order, "subs": subs, "wk": wk}


func _sel_score(p: Dictionary) -> float:
	var o = float(W.ovr(p))
	o += (float(p.form) - 50.0) * 0.06
	return o


func batting_order(xi: Array) -> Array:
	var slot_of = func(p) -> float:
		var br = W.bat_role(p)
		var b = float(W.bat_ovr(p))
		match br:
			"Opener": return 10.0 - b * 0.05
			"Anchor": return 20.0 - b * 0.05
			"Finisher": return 40.0 - b * 0.05
			_: return 60.0 - b * 0.05
	var arr = xi.duplicate()
	if p_is_ids(arr):
		arr = arr.map(func(i): return s.players[i])
	arr.sort_custom(func(a, b): return slot_of.call(a) < slot_of.call(b))
	# two openers: if fewer than two "Opener", the best anchors open
	var out = arr.map(func(p): return p.id)
	return out


func p_is_ids(a: Array) -> bool:
	return a.size() > 0 and typeof(a[0]) == TYPE_INT


func auto_select(c: Dictionary):
	var sel = pick_xi(c)
	c["xi"] = sel.xi
	c["subs"] = sel.subs
	c["wk"] = sel.wk


func check_selection(c: Dictionary) -> Array:
	# problems with the user's chosen eleven -> list of strings (empty = fine)
	var out = []
	var lg = s.leagues[c.lg]
	var xi = c.get("xi", [])
	if xi.size() != 11:
		out.append("Pick eleven players (%d chosen)" % xi.size())
	var os = 0
	var bowl = 0
	for pid in xi:
		var p = s.players[pid]
		if not pid in c.players:
			out.append("%s is no longer in the squad" % pname(p))
			continue
		if not available(p):
			out.append("%s is injured" % pname(p))
		if is_overseas(p, c): os += 1
		if p.style != "" and p.role in ["BOWL", "AR"]: bowl += 1
	if os > lg.overseas_xi:
		out.append("Too many overseas players: %d (the limit is %d)" % [os, lg.overseas_xi])
	if bowl < 5 and xi.size() == 11:
		out.append("Only %d front-line bowlers: you need overs from part-timers" % bowl)
	if not c.get("wk", -1) in xi:
		out.append("Choose a wicket-keeper")
	return out


func fix_selection(c: Dictionary):
	# before a match: replace injured or departed players, keep the user's order otherwise
	var xi = c.get("xi", [])
	var bad = false
	for pid in xi:
		if not pid in c.players or not available(s.players[pid]):
			bad = true
	if xi.size() != 11 or bad:
		auto_select(c)
		return
	var subs = c.get("subs", []).filter(func(i): return i in c.players and available(s.players[i]) and not i in xi)
	c.subs = subs
	if subs.size() < 3:
		c.subs = pick_xi(c).subs.filter(func(i): return not i in xi)
	if not c.get("wk", -1) in xi:
		var best = xi[0]
		for pid in xi:
			if s.players[pid].a.kp > s.players[best].a.kp:
				best = pid
		c.wk = best


func team_for_match(cid: int, user: bool) -> Dictionary:
	var c = s.clubs[cid]
	if user:
		fix_selection(c)
		return {"cid": cid, "name": c.name, "short": c.short, "xi": c.xi.duplicate(), "subs": c.subs.duplicate(), "wk": c.wk, "user": true}
	var sel = pick_xi(c)
	return {"cid": cid, "name": c.name, "short": c.short, "xi": sel.xi, "subs": sel.subs, "wk": sel.wk, "user": false}


# ---------------------------------------------------------------- matches

func new_match(f: Dictionary, user_side := -1) -> RefCounted:
	var m = E.new()
	var h = team_for_match(f.h, user_side == 0)
	var a = team_for_match(f.a, user_side == 1)
	var c = s.clubs[f.h]
	m.setup(s.players, h, a, {"seed": s.seed + f.id * 7919 + s.year, "pitch": c.pitch, "playoff": f.stage != ""})
	return m


func play_fixture(f: Dictionary):
	var m = new_match(f)
	m.sim_all()
	apply_match(f, m)


func apply_match(f: Dictionary, m):
	f.played = true
	var win_k = m.result.winner
	var win_cid = f.h if win_k == 0 else f.a
	var res = {"text": m.result.text, "win": win_k, "win_cid": win_cid, "scores": [], "pom": m.result.pom, "so": m.result.get("so", false)}
	# scores by team: [home, away]
	for k in 2:
		var inn = m.inns[0] if m.inns[0].bat == k else m.inns[1]
		res.scores.append([inn.runs, inn.wkts, inn.balls])
	res["first"] = m.inns[0].bat
	# a compact scorecard for every match
	res["card"] = _card(m)
	f.res = res
	SN.record(f, m)
	_player_stats(f, m)
	_after_match_people(f, m)
	_gate(f)
	if f.stage != "":
		SN.after_playoff(f)
	var u = s.user.club
	if f.h == u or f.a == u:
		_user_result(f, m)
	var lg = s.leagues[f.lg]
	if f.stage == "" and SN.league_done(lg) and lg.get("playoffs", {}).is_empty():
		SN.schedule_playoffs(lg)


func _card(m) -> Array:
	var out = []
	for i in min(2, m.inns.size()):
		var inn = m.inns[i]
		var bat = []
		for pid in inn.order:
			var c = inn.card[pid]
			bat.append([pid, c.r, c.b, c["4"], c["6"], c.how, c.get("bowler", -1), c.get("fielder", -1)])
		var bowl = []
		for pid in inn.bowl_order:
			var b = inn.bowling[pid]
			bowl.append([pid, b.balls, b.maid, b.r, b.w, b.wd, b.nb, b.dots])
		var yet = []
		for pid in m.teams[inn.bat].xi:
			if not inn.card.has(pid):
				yet.append(pid)
		out.append({"bat": inn.bat, "runs": inn.runs, "wkts": inn.wkts, "balls": inn.balls, "ext": inn.ext, "b": bat, "w": bowl, "yet": yet,
			"fow": inn.fow, "shots": inn.shots, "overs": inn.overs.map(func(o): return o.runs)})
	return out


func _new_stats() -> Dictionary:
	return {"m": 0, "inn": 0, "r": 0, "b": 0, "no": 0, "hs": 0, "50": 0, "100": 0, "4": 0, "6": 0, "wk": 0, "bb": 0, "rc": 0, "best": [0, 0], "ct": 0, "st": 0, "pom": 0, "ducks": 0}


func _st(p: Dictionary) -> Dictionary:
	if not p.st.has(s.year):
		p.st[s.year] = _new_stats()
	return p.st[s.year]


func _player_stats(f: Dictionary, m):
	for k in 2:
		for pid in m.teams[k].xi:
			_st(s.players[pid]).m += 1
	for i in min(2, m.inns.size()):
		var inn = m.inns[i]
		for pid in inn.card:
			var c = inn.card[pid]
			var st = _st(s.players[pid])
			st.inn += 1
			st.r += c.r
			st.b += c.b
			st["4"] += c["4"]
			st["6"] += c["6"]
			if not c.out: st.no += 1
			if c.r > st.hs: st.hs = c.r
			if c.r >= 100: st["100"] += 1
			elif c.r >= 50: st["50"] += 1
			if c.out and c.r == 0: st.ducks += 1
			if c.out and c.get("fielder", -1) >= 0 and s.players.has(c.fielder):
				var fs = _st(s.players[c.fielder])
				if c.how == "stumped": fs.st += 1
				elif c.how != "run out": fs.ct += 1
		for pid in inn.bowling:
			var b = inn.bowling[pid]
			var st2 = _st(s.players[pid])
			st2.wk += b.w
			st2.bb += b.balls
			st2.rc += b.r
			if b.w > st2.best[0] or (b.w == st2.best[0] and b.r < st2.best[1]):
				st2.best = [b.w, b.r]
	if m.result.pom >= 0:
		_st(s.players[m.result.pom]).pom += 1


func _after_match_people(f: Dictionary, m):
	# confidence follows what each player did; small chance of an injury
	for k in 2:
		for pid in m.teams[k].xi:
			var p = s.players[pid]
			var d = 0.0
			for i in min(2, m.inns.size()):
				var inn = m.inns[i]
				if inn.card.has(pid):
					var c = inn.card[pid]
					d += (c.r - 22) * 0.35 + (c.r * 100.0 / max(1, c.b) - 130.0) * 0.03 * min(1.0, c.b / 12.0)
					if c.out and c.r <= 5: d -= 3.0
				if inn.bowling.has(pid):
					var b = inn.bowling[pid]
					d += b.w * 5.0 + (8.5 - b.r * 6.0 / max(1, b.balls)) * 1.2 * min(1.0, b.balls / 12.0)
			if m.result.winner == k: d += 2.0
			p.conf = clampf(p.conf + clampf(d, -10.0, 14.0) * 0.6, 10.0, 100.0)
			p.form = clampf(p.form * 0.8 + (50.0 + clampf(d, -25.0, 25.0) * 1.6) * 0.2, 5.0, 95.0)
			var med = s.clubs[s.players[pid].club].fac.medical if p.club >= 0 else 1
			if rng.randf() < 0.012 * (1.15 - med * 0.06):
				var days = rng.randi_range(3, 26)
				p.inj = days
				if p.club == s.user.club:
					msg("Injury: %s" % pname(p), "%s picked up an injury against %s and will be out for about %d days." % [pfull(p), s.clubs[f.a if p.club == f.h else f.h].name, days], "medical", pid, true)


func _gate(f: Dictionary):
	# home gate money for the home side
	var c = s.clubs[f.h]
	var lg = s.leagues[c.lg]
	var cap = capacity(c)
	var fill = clampf(0.55 + c.fans / 200.0 + (0.15 if f.stage != "" else 0.0), 0.3, 1.0)
	var price = [0, 14, 30, 26][lg.tier]
	if lg.tier == 2 and lg.country == "England": price = 34
	var gate = int(cap * fill * price)
	c.balance += gate
	_fin(c, "income", "Gate receipts", gate)
	f["crowd"] = int(cap * fill)


func _fin(c: Dictionary, side: String, k: String, v: int):
	var d = c.fin[side]
	d[k] = d.get(k, 0) + v


func _user_result(f: Dictionary, m):
	var u = s.user
	var home = f.h == u.club
	var k = 0 if home else 1
	var won = m.result.winner == k
	u.record.p += 1
	if won: u.record.w += 1
	else: u.record.l += 1
	u.conf = clampf(u.conf + (2.5 if won else -2.5) + (3.0 if f.stage != "" and won else 0.0), 0.0, 100.0)
	var c = uc()
	c.fans = clampf(c.fans + (1.5 if won else -1.2), 5.0, 100.0)


# ---------------------------------------------------------------- the day

func advance_day():
	# play today's matches (the user's own has been played on the match screen), then move to tomorrow
	var today = fx_by_day.get(s.day, []).duplicate()
	for f in today:
		if not f.played:
			play_fixture(f)
	s.day += 1
	set_date()
	_daily()


func _daily():
	for p in s.players.values():
		if p.inj > 0:
			p.inj -= 1
			if p.inj == 0 and p.club == s.user.club:
				msg("%s is fit again" % pname(p), "%s has recovered and is available for selection." % pfull(p), "medical", p.id)
	var d = cur
	# upgrades finishing
	for c in s.clubs:
		var up = c.get("upgrade")
		if up != null and s.day >= up.done:
			c.fac[up.key] += 1
			c.upgrade = null
			if c.id == s.user.club:
				msg("%s upgraded" % FAC_NAME[up.key], "Work is finished: the %s is now level %d. %s" % [FAC_NAME[up.key].to_lower(), c.fac[up.key], fac_effect(up.key, c.fac[up.key])], "club", null, true)
	# auctions
	for lg in s.leagues:
		if not lg.auction_done and s.day >= SN.auction_day(lg):
			if lg.id == uc().lg and s.auction == null and not s.user.sacked:
				AU.start(lg)          # the user's own auction waits for the auction screen
				stop_flag = true
			elif lg.id != uc().lg or s.user.sacked:
				AU.start(lg)
				AU.sim_rest()
				AU.finish()
	if d.month == 3 and d.day == 1:
		_season_start()
	if d.month == 6 and d.day == 2 and s.review == null and SN.season_over():
		_season_end()
	if d.month == 10 and d.day == 1:
		_academy()
	if d.month == 1 and d.day == 5:
		_new_year()
	if d.month == 4 and d.day == 20:
		_develop(0.35)


func next_event_day() -> int:
	# the next day something happens for the user: a match, an auction, a calendar date
	var cands = []
	var f = next_user_fixture()
	if f != null:
		cands.append(f.day)
	var lg = ul()
	if not lg.auction_done:
		cands.append(SN.auction_day(lg))
	var y = s.year
	for md in [[3, 1], [6, 2], [10, 1], [1, 5]]:
		for yy in [y, y + 1]:
			var dd = ymd(yy, md[0], md[1])
			if dd > s.day:
				cands.append(dd)
	var best = 999999
	for dd in cands:
		if dd >= s.day and dd < best:
			best = dd
	return best


func _season_start():
	for c in s.clubs:
		var lg = s.leagues[c.lg]
		var tv = [0, 2500000, 6000000, 15000000][lg.tier]
		var sp = int((400000 + c.rep * 30000) * (0.8 + c.fac.commercial * 0.15) * [0, 0.4, 0.8, 1.6][lg.tier])
		c.balance += tv + sp
		_fin(c, "income", "Broadcast share", tv)
		_fin(c, "income", "Sponsors", sp)
		var wages = 0
		for pid in c.players:
			wages += s.players[pid].price
		c.balance -= wages
		_fin(c, "spend", "Player salaries", wages)
		var upkeep = 0
		for k in c.fac:
			upkeep += c.fac[k] * c.fac[k] * 40000
		c.balance -= upkeep
		_fin(c, "spend", "Facilities upkeep", upkeep)
	if not s.user.sacked:
		SN.set_goal()


func _season_end():
	var u = s.user
	var c = uc()
	var lg = ul()
	# awards in each league
	var awards = []
	for L in s.leagues:
		awards.append(_awards(L))
	s.awards = awards
	# owner verdict
	var met = SN.goal_met(c.id)
	var fin = SN.finish(c.id)
	var verdict = ""
	if met == 0:
		u.misses += 1
		u.conf = clampf(u.conf - 22, 0, 100)
		verdict = "missed"
	else:
		u.misses = 0
		u.conf = clampf(u.conf + (28 if met == 2 else 16), 0, 100)
		verdict = "beaten" if met == 2 else "met"
	u.rep = clampf(u.rep + (6 if fin == 1 else (3 if fin <= 4 else (-2 if fin >= 7 else 0))) + (4 if met == 2 else 0), 10, 100)
	u.seasons += 1
	var sacked = u.misses >= 2 or u.conf < 12
	s.history.append({"year": s.year, "club": c.id, "club_name": c.name, "lg": lg.name, "pos": SN.position(c.id), "finish": fin, "goal": u.goal.get("text", ""),
		"verdict": verdict, "w": lg.table[c.id].w, "l": lg.table[c.id].l})
	# prize money
	for L in s.leagues:
		for cid in L.clubs:
			var f2 = SN.finish(cid)
			var prize = int([0, 1, 1.6, 3.2][L.tier] * [0, 2000000, 1200000, 700000, 600000, 300000, 250000, 200000, 150000][f2])
			s.clubs[cid].balance += prize
			_fin(s.clubs[cid], "income", "Prize money", prize)
	_develop(1.0)
	_contracts_run_down()
	_offers()
	s.review = {"year": s.year, "finish": fin, "verdict": verdict, "sacked": sacked, "awards": awards}
	if sacked:
		u.sacked = true
		msg("You have been sacked", "The owner of %s has ended your contract. %s\n\nLook for a new job: the Jobs screen lists the franchises that want you." % [c.name, "Two missed goals in a row was one too many." if u.misses >= 2 else "Confidence had run out."], "owner", null, true)


func _awards(lg: Dictionary) -> Dictionary:
	var best_bat = -1
	var best_r = -1
	var best_bowl = -1
	var best_w = -1
	var mvp = -1
	var mvp_v = -1.0
	for cid in lg.clubs:
		for pid in s.clubs[cid].players:
			var st = s.players[pid].st.get(s.year)
			if st == null:
				continue
			if st.r > best_r:
				best_r = st.r
				best_bat = pid
			if st.wk > best_w or (st.wk == best_w and best_bowl >= 0 and st.rc < s.players[best_bowl].st[s.year].rc):
				best_w = st.wk
				best_bowl = pid
			var v = st.r + st.wk * 22.0 + st.ct * 6.0 + st.pom * 15.0
			if v > mvp_v:
				mvp_v = v
				mvp = pid
	return {"lg": lg.id, "bat": best_bat, "runs": best_r, "bowl": best_bowl, "wkts": best_w, "mvp": mvp}


func _develop(k: float):
	# growth towards potential (faster with better training), decline after 31, both nudged by the season's form
	for p in s.players.values():
		var a = age(p)
		var o = W.ovr(p)
		var tr = 1
		if p.club >= 0:
			tr = s.clubs[p.club].fac.training
		var g = 0.0
		if a <= 23:
			g = (p.pot - o) * (0.22 + tr * 0.035)
		elif a <= 27:
			g = (p.pot - o) * (0.12 + tr * 0.02)
		elif a >= 32:
			g = -(a - 31) * 0.9
		g += (p.form - 50.0) * 0.04
		g = g * k + rng.randfn(0, 0.8 * k)
		if absf(g) < 0.3:
			continue
		_grow(p, g)
		if W.ovr(p) > p.pot:
			p.pot = W.ovr(p)


func _grow(p: Dictionary, g: float):
	# spread a change in overall over the ratings that make up the player's role
	var keys = []
	match p.role:
		"BAT": keys = ["bp", "bs", "pw", "tm", "rn"]
		"WK": keys = ["bp", "bs", "pw", "tm", "kp"]
		"BOWL": keys = ["bw", "vr", "dt", "fd"]
		_: keys = ["bp", "bs", "pw", "bw", "vr", "dt"]
	for kk in keys:
		p.a[kk] = W.clampi99(p.a[kk] + g * rng.randf_range(0.7, 1.3))


func _contracts_run_down():
	for c in s.clubs:
		for pid in c.players:
			var p = s.players[pid]
			p.years -= 1
			p["age_seen"] = age(p)


func _new_year():
	# the new season year: retirements, contracts that ended go to the auction, purses reset
	s.year += 1
	s.review = null
	for lg in s.leagues:
		lg.auction_done = false
	var u = s.user
	var gone = []
	for p in s.players.values():
		var a = age(p)
		if a >= 36 or (a >= 33 and W.ovr(p) < 55 and rng.randf() < 0.5):
			gone.append(p.id)
	for pid in gone:
		var p = s.players[pid]
		if p.club >= 0:
			s.clubs[p.club].players.erase(pid)
			if p.club == u.club:
				msg("%s retires" % pfull(p), "%s has retired at %d." % [pfull(p), age(p)], "squad", pid)
		s.pool.erase(pid)
		p.club = -1
		p["retired"] = true
	for c in s.clubs:
		var lg = s.leagues[c.lg]
		var keep = []
		for pid in c.players:
			var p = s.players[pid]
			if p.years > 0:
				keep.append(pid)
				continue
			# contract over: the user decided on the retention screen; the AI keeps its better players
			var retain = false
			if c.id == u.club:
				retain = pid in c.get("retain", [])
			else:
				retain = W.ovr(p) >= 62 + lg.tier * 2 and age(p) <= 31 and rng.randf() < 0.65
			if retain:
				p.years = rng.randi_range(1, 3)
				p.price = int(value(p, lg) * 1.05 / 10000.0) * 10000
				keep.append(pid)
			else:
				p.club = -1
				s.pool.append(pid)
				if c.id == u.club:
					news("%s leaves %s and goes into the auction" % [pfull(p), c.name])
		c.players = keep
		c.erase("retain")
		var spent = 0
		for pid in c.players:
			spent += s.players[pid].price
		c.purse = max(lg.purse - spent, int(lg.purse * 0.1))
	# new talent every year
	for i in 90:
		var role = W.SQUAD_PLAN[rng.randi() % W.SQUAD_PLAN.size()]
		var p = W.make_player(rng, s.next_pid, role[0], NM.pick_nat(rng), rng.randfn(54, 8), s.year, role[1])
		p.born = s.year - rng.randi_range(18, 23)
		s.players[p.id] = p
		s.next_pid += 1
		s.pool.append(p.id)
	SN.make_fixtures(s.year)
	if u.sacked and s.user.get("club", -1) >= 0:
		pass
	msg("Season %d" % s.year, "A new season. The %s auction is on %s. You have %s to spend and %d players under contract." % [ul().name, fmt_date(SN.auction_day(ul())), money(uc().purse), uc().players.size()], "owner")


func _academy():
	# the academy finds local youngsters; the user picks whether to sign them
	for c in s.clubs:
		var lg = s.leagues[c.lg]
		var n = 1 + (1 if c.fac.academy >= 3 else 0)
		for i in n:
			var role = W.SQUAD_PLAN[rng.randi() % W.SQUAD_PLAN.size()]
			var p = W.make_player(rng, s.next_pid, role[0], lg.country, 44 + c.fac.academy * 3 + rng.randfn(0, 5), s.year, role[1])
			p.born = s.year - rng.randi_range(17, 19)
			p.pot = clampi(W.ovr(p) + rng.randi_range(8, 16 + c.fac.academy * 3), 0, 92)
			s.players[p.id] = p
			s.next_pid += 1
			if c.id == s.user.club:
				p.club = -1
				c["prospects"] = c.get("prospects", []) + [p.id]
				msg("Academy prospect: %s" % pfull(p), "Your academy has found %s, %d, a %s from %s. Potential up to %d. Sign him from the Academy screen before the auction or he joins the auction pool." % [pfull(p), age(p), W.ROLE_NAMES[p.role].to_lower(), lg.country, p.pot], "squad", p.id, true)
			elif c.players.size() < SQUAD_MAX and rng.randf() < 0.6:
				p.club = c.id
				p.price = 20000
				p.years = 3
				c.players.append(p.id)
			else:
				s.pool.append(p.id)


func sign_prospect(pid: int) -> String:
	var c = uc()
	if c.players.size() >= SQUAD_MAX:
		return "The squad is full (%d)" % SQUAD_MAX
	var p = s.players[pid]
	p.club = c.id
	p.price = 20000
	p.years = 3
	c.players.append(pid)
	c.prospects.erase(pid)
	c.purse = max(0, c.purse - 20000)
	return ""


func _offers():
	# franchises that would hire the user, from the user's reputation
	var u = s.user
	u.jobs = []
	if u.sacked:
		pass
	for c in s.clubs:
		if c.id == u.club:
			continue
		var need = c.rep - 5.0
		if u.rep >= need and rng.randf() < 0.25:
			u.jobs.append(c.id)
	u.jobs = u.jobs.slice(0, 4)
	if not u.jobs.is_empty():
		msg("Franchises want you", "%d franchise%s would like to talk to you about their job. See Jobs." % [u.jobs.size(), "" if u.jobs.size() == 1 else "s"], "owner")


func take_job(cid: int):
	var u = s.user
	u.club = cid
	u.sacked = false
	u.conf = 55.0
	u.misses = 0
	u.jobs = []
	u.clubs.append(cid)
	auto_select(uc())
	msg("New job: %s" % uc().name, "You are the new head coach of %s in the %s." % [uc().name, ul().name], "owner", null, true)


# ---------------------------------------------------------------- facilities

const FAC = ["stadium", "training", "academy", "medical", "analytics", "commercial"]
const FAC_NAME = {"stadium": "Stadium", "training": "Training centre", "academy": "Academy", "medical": "Medical centre", "analytics": "Analytics room", "commercial": "Commercial office"}
const FAC_ICON = {"stadium": "building", "training": "dumbbell", "academy": "graduation-cap", "medical": "stethoscope", "analytics": "chart-bar", "commercial": "trending-up"}
const CAPACITY = [12000, 20000, 32000, 45000, 60000]


func capacity(c: Dictionary) -> int:
	return CAPACITY[clampi(c.fac.stadium, 1, 5) - 1]


func upgrade_cost(c: Dictionary, key: String) -> int:
	var l = c.fac[key]
	var base = 6000000 if key == "stadium" else 1500000
	return int(base * l * (0.6 + l * 0.4))


func upgrade_days(c: Dictionary, key: String) -> int:
	return (150 if key == "stadium" else 60) + c.fac[key] * 20


func start_upgrade(key: String) -> String:
	var c = uc()
	if c.upgrade != null:
		return "Work is already going on (%s)" % FAC_NAME[c.upgrade.key]
	if c.fac[key] >= 5:
		return "Already at the top level"
	var cost = upgrade_cost(c, key)
	if c.balance < cost:
		return "Not enough money: it costs %s" % money(cost)
	c.balance -= cost
	_fin(c, "spend", "Building work", cost)
	c.upgrade = {"key": key, "done": s.day + upgrade_days(c, key)}
	return ""


func fac_effect(key: String, l: int) -> String:
	match key:
		"stadium": return "Capacity %s." % _thousands(CAPACITY[l - 1])
		"training": return "Players develop faster."
		"academy": return "Better young players from the academy each October."
		"medical": return "Fewer injuries."
		"analytics": return "Match-up warnings at the over break."
		_: return "More sponsor money each season."


func _thousands(n: int) -> String:
	var t = str(n)
	var out = ""
	while t.length() > 3:
		out = "," + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return t + out


# ---------------------------------------------------------------- saving

func save_path(i = null) -> String:
	if i == null:
		i = slot
	return "user://cd_career%d.sav" % i


func meta_path(i = null) -> String:
	if i == null:
		i = slot
	return "user://cd_career%d.meta" % i


func has_save(i = null) -> bool:
	return FileAccess.file_exists(save_path(i))


func delete_save(i: int):
	for p in [save_path(i), meta_path(i)]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for b in backups(i):
		for ext in [".sav", ".meta"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(b.base + ext))


func autosave():
	if s == null:
		return
	if settings.get("autosave", true):
		save_game()
	elif s.day - int(s.user.get("last_save", s.day)) >= 14:
		save_game()


func save_game():
	s.user["last_save"] = s.day
	var tmp = save_path() + ".tmp"
	var raw = var_to_bytes(s)
	var f = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_buffer("CDZ1".to_ascii_buffer())
	f.store_64(raw.size())
	f.store_buffer(raw.compress(FileAccess.COMPRESSION_ZSTD))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(save_path()))
	var m = FileAccess.open(meta_path(), FileAccess.WRITE)
	if m != null:
		m.store_var(_meta())
		m.close()
	if s.day - int(s.user.get("bk_day", -99)) >= 7:
		backup()


func _meta() -> Dictionary:
	var c = uc()
	return {"club": c.name, "manager": s.user.name, "date": fmt_date(s.day, true), "season": str(s.year), "cid": c.id, "c1": c.c1, "c2": c.c2, "short": c.short, "name": c.name}


const BK_DIR = "user://backups"
const BK_KEEP = 6


func backup() -> bool:
	if s == null or not FileAccess.file_exists(save_path()):
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(BK_DIR))
	var base = "%s/c%d_%06d" % [BK_DIR, slot, s.day]
	s.user["bk_day"] = s.day
	if DirAccess.copy_absolute(ProjectSettings.globalize_path(save_path()), ProjectSettings.globalize_path(base + ".sav")) != OK:
		return false
	var m = FileAccess.open(base + ".meta", FileAccess.WRITE)
	if m != null:
		var md = _meta()
		md["made"] = Time.get_datetime_string_from_system(false, true)
		m.store_var(md)
		m.close()
	var old = backups(slot)
	for i in range(BK_KEEP, old.size()):
		for ext in [".sav", ".meta"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(old[i].base + ext))
	return true


func backups(i: int) -> Array:
	var out = []
	var d = DirAccess.open(BK_DIR)
	if d == null:
		return out
	for fn in d.get_files():
		if fn.begins_with("c%d_" % i) and fn.ends_with(".sav"):
			var base = BK_DIR + "/" + fn.get_basename()
			var md = {}
			if FileAccess.file_exists(base + ".meta"):
				var m = FileAccess.open(base + ".meta", FileAccess.READ)
				var v = m.get_var()
				m.close()
				if typeof(v) == TYPE_DICTIONARY:
					md = v
			out.append({"base": base, "day": int(fn.get_basename().split("_")[1]), "meta": md})
	out.sort_custom(func(a, b): return a.day > b.day)
	return out


func restore(base: String, i: int) -> bool:
	if not FileAccess.file_exists(base + ".sav"):
		return false
	for ext in [[".sav", save_path(i)], [".meta", meta_path(i)]]:
		if FileAccess.file_exists(base + ext[0]):
			DirAccess.copy_absolute(ProjectSettings.globalize_path(base + ext[0]), ProjectSettings.globalize_path(ext[1]))
	return true


func load_game(i = null) -> bool:
	if i != null:
		slot = i
	if not has_save():
		return false
	var d = read_save(save_path())
	if typeof(d) != TYPE_DICTIONARY or not d.has("players"):
		return false
	s = d
	set_date()
	build_index()
	active = true
	return true


static func read_save(path: String):
	var f = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	if f.get_buffer(4).get_string_from_ascii() == "CDZ1":
		var n = f.get_64()
		var z = f.get_buffer(f.get_length() - 12)
		f.close()
		return bytes_to_var(z.decompress(n, FileAccess.COMPRESSION_ZSTD))
	f.close()
	return null


func save_meta(i = null):
	if not FileAccess.file_exists(meta_path(i)):
		return null
	var f = FileAccess.open(meta_path(i), FileAccess.READ)
	var d = f.get_var()
	f.close()
	return d if typeof(d) == TYPE_DICTIONARY else null
