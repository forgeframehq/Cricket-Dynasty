extends Node
# Global career state and core game logic (autoload G): the calendar, team selection, playing matches, player
# development, money, the owner, saving and loading. The season structure is in season.gd, the auction in auction.gd.

const W = preload("res://scripts/world.gd")
const E = preload("res://scripts/engine.gd")
const SN = preload("res://scripts/season.gd")
const AU = preload("res://scripts/auction.gd")
const NM = preload("res://scripts/names.gd")
const ST = preload("res://scripts/staff.gd")
const FT = preload("res://scripts/fitness.gd")
const WC = preload("res://scripts/wcc.gd")
const SP = preload("res://scripts/sponsors.gd")
const TR = preload("res://scripts/trades.gd")
const RC = preload("res://scripts/records.gd")

const SAVE_V = 3          # saves from older test builds (lower numbers) are not loaded
var load_err := ""
const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
const MONTHS_FULL = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
const WDAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]
const OWNER_TYPES = ["win", "money", "youth"]
const SQUAD_MAX = 25
const SQUAD_MIN = 18

# ---------------------------------------------------------------- the head coach's profile (Sudhi, 2026-12-19, FM-style)
const BADGES = ["None", "Level 1", "Level 2", "Level 3", "Elite"]
const BADGE_NOTE = ["No coaching badge yet: smaller clubs only, fewer skill points.", "Level 1: the first certificate.",
	"Level 2: a qualified coach.", "Level 3: a high-performance coach. Every franchise will listen.", "Elite: the top certificate. Most reputation, most skill points."]
const BADGE_REP = [-6.0, -2.0, 2.0, 5.0, 9.0]
const PASTS = ["None", "Club", "Domestic", "International"]
const PAST_NOTE = ["Never played seriously.", "Club cricket at weekends.", "A first-class career at home.", "Played for your country. Players respect you from day one."]
const PAST_REP = [-3.0, 0.0, 2.0, 5.0]
const STYLES = ["Aggressive batting", "Spin web", "Pace attack", "Youth first", "Balanced", "Data driven"]
const STYLE_NOTE = ["Your sides go hard from ball one: batters start one notch more attacking.",
	"You love spin: spinners in your side bowl a touch better.", "Fast bowlers are your thing: your pacers bowl a touch better.",
	"You trust young players: under-24s grow faster under you.", "No fixed idea: a little of everything.",
	"Numbers first: you learn other players' true ratings faster."]
const COACH_SKILLS = {
	"tactics": ["Tactics", "A small edge for your side in every match"],
	"man": ["Man management", "Players lose less confidence after a bad game"],
	"youth": ["Youth development", "Under-24s and academy players grow faster"],
	"scout": ["Scouting", "Rating ranges narrow faster"],
	"motiv": ["Motivation", "Your side lifts in the last five overs"],
}
const DIFFS = ["Easy", "Normal", "Hard"]
const DIFF_NOTE = ["A patient owner and a small edge on the field. For enjoying the story.",
	"The game as it is meant to be played.", "An impatient owner, sharper rivals. For seasoned managers."]


# ---------------------------------------------------------------- Extras (one-time buys; no ads, the full career is free)
const TICKET_NAMES = ["Very cheap", "Cheap", "Normal", "Dear", "Premium"]
const TICKET_MULT = [0.55, 0.78, 1.0, 1.3, 1.65]
const TICKET_FILL = [0.18, 0.09, 0.0, -0.1, -0.22]
const TICKET_FANS = [0.6, 0.3, 0.0, -0.3, -0.7]
const WHEELER = 0.10          # Wheeler Dealer: a tenth more purse at every auction
const BOOSTS = {"boost_s": 0.05, "boost_l": 0.15}    # one-off purse boosts, share of the league purse


func owned(item: String) -> bool:
	return item in settings.get("owned", [])


func coach(k: String) -> int:
	# the user's coaching skill, 1..10 (5 for careers that never set one)
	if s == null:
		return 5
	return int(s.user.get("skills", {}).get(k, 5))


# World Club Championship places per league (Sudhi, 2026-12-19): two for India, Australia, England and South Africa,
# one for the others; a league's results there move it up or down (s.wcc_coef, earned, never shown as a tier)
const WCC_TWO = ["India", "Australia", "England", "South Africa"]


func wcc_spots(lg: Dictionary) -> int:
	var base = 2 if lg.get("country", "") in WCC_TWO else 1
	if s != null:
		base += int(s.get("wcc_shift", {}).get(lg.get("short", ""), 0))
	return clampi(base, 1, 3)


func style() -> int:
	return int(s.user.get("style", 4)) if s != null else 4


func diff() -> int:
	return int(s.user.get("diff", 1)) if s != null else 1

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


# Money is kept in one internal unit (US dollars) and shown in the player's currency at fixed rates
# (Sudhi, 2026-12-19: Indian rupees by default, in IPL broadcast style with lakh and crore).
# code: [symbol, rate per dollar, name, lakh/crore style]
const CURRENCIES = {
	"INR": ["₹", 89.3, "Indian rupee", true], "PKR": ["Rs ", 282.0, "Pakistani rupee", true], "BDT": ["৳", 122.0, "Bangladeshi taka", true],
	"LKR": ["LKR ", 300.0, "Sri Lankan rupee", true], "USD": ["$", 1.0, "US dollar", false], "GBP": ["£", 0.76, "Pound sterling", false],
	"AUD": ["A$", 1.52, "Australian dollar", false], "NZD": ["NZ$", 1.72, "New Zealand dollar", false], "ZAR": ["R ", 17.5, "South African rand", false],
	"AED": ["AED ", 3.67, "UAE dirham", false], "EUR": ["€", 0.88, "Euro", false],
}
const OLD_CUR = {"$": "USD", "€": "EUR", "£": "GBP"}


func cur_code() -> String:
	var c = str(settings.get("cur", "INR"))
	c = OLD_CUR.get(c, c)
	return c if CURRENCIES.has(c) else "INR"


func cur_rate() -> float:
	return float(CURRENCIES[cur_code()][1])


func money(v) -> String:
	# the number and its unit never split across two lines (a no-break space)
	var C = CURRENCIES[cur_code()]
	var n = float(v) * float(C[1])
	var sg = ("-" if n < 0 else "") + C[0]
	n = abs(n)
	if C[3]:
		# lakh (1,00,000) and crore (1,00,00,000), as on Indian cricket broadcasts: ₹2.4 Cr, ₹75 L
		if n >= 1e9:
			return "%s%d\u00a0Cr" % [sg, int(round(n / 1e7))]
		if n >= 1e7:
			var cr = n / 1e7
			return "%s%s\u00a0Cr" % [sg, ("%.2f" % cr).trim_suffix("0").trim_suffix("0").trim_suffix(".") if cr < 10 else ("%.1f" % cr).trim_suffix("0").trim_suffix(".")]
		if n >= 1e5:
			return "%s%d\u00a0L" % [sg, int(round(n / 1e5))]
		if n >= 1e3:
			return "%s%dK" % [sg, int(round(n / 1e3))]
		return "%s%d" % [sg, int(n)]
	if n >= 1e9:
		return "%s%.2fB" % [sg, n / 1e9]
	if n >= 1e6:
		return "%s%.2fM" % [sg, n / 1e6] if n < 1e7 else "%s%.1fM" % [sg, n / 1e6]
	if n >= 1e3:
		return "%s%dK" % [sg, int(round(n / 1e3))]
	return "%s%d" % [sg, int(n)]


func money_range(lo: int, hi: int) -> String:
	# "₹6.2-8.1 Cr": the unit once when both ends share it
	var a = money(lo)
	var b = money(hi)
	if a == b:
		return a
	var sym = CURRENCIES[cur_code()][0]
	var ua = a.trim_prefix(sym)
	var ub = b.trim_prefix(sym)
	for u in ["\u00a0Cr", "\u00a0L", "M", "K", "B"]:
		if ua.ends_with(u) and ub.ends_with(u):
			return "%s%s-%s" % [sym, ua.trim_suffix(u), ub]
	return "%s-%s" % [a, ub]


func scout_value(p: Dictionary, lg = null) -> Vector2i:
	# what your scouts think he is worth: a range that narrows as you get to know him (scouting, head scout)
	if lg == null:
		lg = s.leagues[uc().lg]
	# one estimate now (Sudhi 2026-12-19); how far off it can be still depends on how well your scouts know him
	var v = float(AU.worth(p, lg))
	var u = 0.05 + (1.0 - know(p)) * 0.2
	var h = float(hash(str(p.id) + "val") % 1000) / 1000.0
	var e = v * (1.0 + (h - 0.5) * u)
	var step = 50000.0 if v >= 1000000 else 10000.0
	var est = int(max(step, round(e / step) * step))
	return Vector2i(est, est)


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
	return int(p.inj) <= 0 and int(p.get("away", 0)) <= 0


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


# Big moves make the papers. All mastheads are made up: they only hint at a country's press, never a real title.
const PAPERS = {"India": "The Indian Courier", "Pakistan": "Karachi Evening Express", "Australia": "Sydney Daily Post",
	"England": "London Evening Herald", "West Indies": "Caribbean Chronicle", "South Africa": "Cape Sports Courier",
	"Bangladesh": "Dhaka Daily Ledger", "USA": "New York Sports Ledger", "Sri Lanka": "Colombo Sports Herald",
	"New Zealand": "Auckland Sunday Gazette", "UAE": "Desert Evening Herald"}


func paper(lgi: int, head: String, body: String, pid := -1, club := -1):
	# a front page: always in the news feed; it pops up only for the user's own league
	news(head)
	var lg = s.leagues[lgi]
	if lgi != uc().lg:
		return
	if not s.has("papers"):
		s["papers"] = []
	s.papers.append({"day": s.day, "lg": lgi, "paper": PAPERS.get(str(lg.get("country", "")), "The Sports Courier"),
		"head": head, "body": body, "pid": pid, "club": club})
	if s.papers.size() > 8:
		s.papers.pop_front()


func paper_sale(p: Dictionary, c: Dictionary, price: int, lgi: int):
	# an auction buy that makes the front page: a league record, a marquee price, or the user's own big buy
	var lg = s.leagues[lgi]
	var cr = float(lg.purse) / 125.0
	var rec = int(lg.get("rec_buy", 0))
	var record = price > rec and price >= cr * 8.0
	if price > rec:
		lg["rec_buy"] = price
		lg["rec_who"] = pfull(p)
	var mine = c.id == s.user.club and price >= cr * 6.0
	if not (record or price >= cr * 11.0 or mine):
		return
	var what = W.ROLE_NAMES[p.role].to_lower()
	var head = ""
	if record:
		head = "RECORD! %s pay %s for %s" % [c.name, money(price), pfull(p)]
	elif mine:
		head = "%s land %s in %s splash" % [c.name, pfull(p), money(price)]
	else:
		head = "%s win the race for %s at %s" % [c.name, pfull(p), money(price)]
	var body = "%s, the %d-year-old %s from %s, sparked a bidding war at the %s auction before %s won him for %s." % [pfull(p), age(p), what, p.nat, lg.short, c.name, money(price)]
	if record:
		body += " No one has ever cost more in the league's history."
		if rec > 0:
			body += " The old mark was %s." % money(rec)
	body += " " + ["Fans in %s are already queuing for tickets." % c.get("city", c.name), "Rivals say the price is madness; %s say it wins titles." % c.short, "He will be expected to deliver from the first ball."][rng.randi() % 3]
	paper(lgi, head, body, p.id, c.id)


func paper_trade(a: Dictionary, b: Dictionary, want: Array, give: Array):
	# a trade makes the papers when a star moves or the user's franchise is in it
	var best = null
	for pid in want + give:
		var p = s.players[pid]
		if best == null or W.ovr(p) > W.ovr(best):
			best = p
	if best == null:
		return
	if W.ovr(best) < 74 and a.id != s.user.club and b.id != s.user.club:
		return
	var to = a if want.has(best.id) else b
	var from = b if to == a else a
	var head = "TRADE: %s moves to %s" % [pfull(best), to.name]
	var body = "%s have pulled off a mid-season trade, bringing in %s (%s, overall %d) from %s." % [to.name, pfull(best), W.ROLE_NAMES[best.role].to_lower(), W.ovr(best), from.name]
	if want.size() + give.size() > 1:
		body += " %d players changed hands in all." % (want.size() + give.size())
	body += " The move shakes up the race for the playoffs."
	paper(a.lg, head, body, best.id, to.id)


func scrap(title: String, text: String):
	s.user.scrap.push_front({"day": s.day, "title": title, "text": text})
	if s.user.scrap.size() > 60:
		s.user.scrap.resize(60)


func know(p: Dictionary) -> float:
	# how well the user knows a player's true ratings: 1 = exactly
	if s == null:
		return 1.0
	var u = s.user
	if p.club == u.club and not u.sacked:
		return 1.0
	var ac = int(p.get("academy", -1))
	if ac == u.club:
		return 1.0
	var base = 0.35
	if ac >= 0 and p.st.is_empty():
		base = 0.08
	elif p.club >= 0 and s.clubs[p.club].lg == s.clubs[u.club].lg:
		base = 0.55
	elif not p.st.is_empty():
		base = 0.45
	if p.get("star", false):
		base = max(base, 0.7)       # a famous name: everyone has seen him play
	return clampf(maxf(base, float(u.get("know", {}).get(p.id, 0.0))), 0.0, 1.0)


# ---- the shortlist (Sudhi 2026-12-19): players starred in the pool, search or player screen; the live auction flags
# them and can skip straight to the next one
func shortlist() -> Array:
	if not s.user.has("shortlist"):
		s.user["shortlist"] = []
	return s.user.shortlist


func is_short(pid: int) -> bool:
	return pid in shortlist()


func toggle_short(pid: int) -> bool:
	var sl = shortlist()
	if pid in sl:
		sl.erase(pid)
		return false
	sl.append(pid)
	return true


func unread() -> int:
	var n = 0
	for m in s.inbox:
		if not m.read:
			n += 1
	return n


# ---------------------------------------------------------------- new career

func new_game(profile: Dictionary, world: Dictionary, club_id: int, year: int):
	s = {"v": SAVE_V, "year": year, "start_year": year, "day": ymd(year - 1, SN.NEW_YEAR[0], SN.NEW_YEAR[1] + 1), "leagues": world.leagues, "clubs": world.clubs, "players": world.players,
		"pool": world.pool, "next_pid": world.next_pid, "fixtures": [], "inbox": [], "news": [], "msg_id": 1, "history": [], "auction": null,
		"review": null, "seed": rng.randi(), "awards": []}
	s.user = {"name": profile.get("name", "Manager"), "nat": profile.get("nat", "India"), "face": profile.get("face", {}), "club": club_id,
		"conf": 60.0, "rep": 40.0 + world.leagues[world.clubs[club_id].lg].tier * 8.0, "trophies": [], "scrap": [], "sacked": false,
		"misses": 0, "goal": {}, "jobs": [], "seasons": 0, "record": {"p": 0, "w": 0, "l": 0}, "salary": 0, "clubs": [club_id]}
	for k in ["fn", "ln", "dob", "badge", "past", "style", "skills", "diff"]:
		if profile.has(k):
			s.user[k] = profile[k]
	s.user.rep = clampf(s.user.rep + BADGE_REP[int(profile.get("badge", 2))] + PAST_REP[int(profile.get("past", 2))], 10.0, 100.0)
	s.user.conf = [70.0, 60.0, 50.0][int(profile.get("diff", 1))]
	var sp = ST.new_pool(rng)
	s["staff"] = sp.staff
	s["staff_pool"] = sp.pool
	s["staff_next"] = sp.next
	s.user["know"] = {}
	s.user["scout_region"] = ""
	s.user["match_card"] = true
	for c in s.clubs:
		c["staff"] = {}
		c["staff_budget"] = ST.budget(c)
		c["owner"] = OWNER_TYPES[rng.randi() % OWNER_TYPES.size()]
		c["balance"] = _start_balance(c)
		c["fin"] = {"income": {}, "spend": {}}
		c["upgrade"] = null
	set_date()
	# every franchise starts with a modest backroom team; the user's scout starts on the home region
	for c in s.clubs:
		ST.fill(c, 2.5 if c.id == club_id else 3.5)
	s.user.scout_region = ST.region_of(s.leagues[s.clubs[club_id].lg].country)
	SP.refresh_offers(s.clubs[club_id], s.leagues[s.clubs[club_id].lg])
	RC.seed_hof(s)
	SN.make_fixtures(year)
	make_intl(year)
	for lg in s.leagues:
		lg["auction_done"] = false
	active = true
	var c = uc()
	auto_select(c)
	# the season year began on 15 November: live through the weeks before the start date in a moment, so the
	# auctions that have already happened (the Indian one on 16 December) are done and the Australian league
	# is under way, as in the real world
	s["catchup"] = true
	var first = ymd(year - 1, SN.START_DAY[0], SN.START_DAY[1])
	while s.day < first:
		advance_day()
	s.erase("catchup")
	_real_retentions(year)
	_even_purses()
	for c2 in s.clubs:
		if not s.leagues[c2.lg].get("auction_done", false):
			fair_purse(c2, s.leagues[c2.lg])
	s.inbox = []
	s.news = []
	auto_select(c)
	var lg0 = ul()
	var games = (lg0.clubs.size() - 1) * 2
	_sponsor_mail(c, lg0)
	msg("Club perks", "Your medical team, scouts and commercial staff can do a few favours: a World Class Doctor to speed up an injury, a spa day for a tired player, an extra sponsor call, a full report on a player's potential, and more.\n\nEach one is optional and paid for by a short advert you choose to watch. Find them all under Club > Club Perks.", "owner", "perks")
	if lg0.auction_done:
		msg("Welcome to %s" % c.name, "The owner of %s has handed you the job. The %s auction was on %s, so the squad is already built: %d players, %s left in the purse.\n\nThe season starts on %s: %d league games, then the top four go into the playoffs." % [c.name, lg0.name, fmt_date(SN.auction_day(lg0)), c.players.size(), money(c.purse), fmt_date(SN.cal_day(lg0, "start")), games], "owner", null, true)
	else:
		_auction_week_mail(lg0)
		msg("Welcome to %s" % c.name, "The owner of %s has handed you the job. You have %d players under contract and %s to spend at the %s auction on %s, %d days from now. Scout the pool and plan your buys before then.\n\nBuild a squad of %d to %d players. Then %d league games decide who makes the top four and the playoffs." % [c.name, c.players.size(), money(c.purse), lg0.name, fmt_date(SN.auction_day(lg0)), SN.auction_day(lg0) - s.day, SQUAD_MIN, SQUAD_MAX, games], "owner", null, true)
	return s


func _sponsor_mail(c: Dictionary, lg: Dictionary):
	# the owner points a new coach at the sponsor offers waiting on the desk (Sudhi: players won't know it's there)
	SP.refresh_offers(c, lg)
	var open = SP.open_slots(c)
	if open.is_empty():
		return
	var best = 0
	for slot in open:
		var offs = c.get("sp_offers", {}).get(slot, [])
		if not offs.is_empty():
			best += int(offs[0].get("per_year", 0))
	msg("Pick our sponsors", "We have %d sponsor slots open (shirt front, helmet, boundary boards and more) and companies are waiting for an answer. The safe offers alone are worth about %s a season, and that money goes into the bank, not the auction purse.\n\nEach slot has three offers: guaranteed money, a mix, or bigger win bonuses. Choose before the season starts, or I'll take the guaranteed ones for you." % [open.size(), money(best)], "owner", "sponsors", true)


func _auction_week_mail(lg: Dictionary):
	var c = uc()
	msg("One week to the auction", "The %s auction is on %s, one week from today. You have %s to spend and %d places to fill (squads are %d to %d players, up to %d from overseas).\n\nUse the week to scout the Auction Pool and shortlist the players you want. On auction day, open a player's page and tap \"Bid for this player\" to go straight to his lot." % [lg.name, fmt_date(SN.auction_day(lg)), money(c.purse), max(0, SQUAD_MAX - c.players.size()), SQUAD_MIN, SQUAD_MAX, lg.overseas_squad], "owner", "pool", true)


func _even_purses():
	# Sudhi 2026-12-22: going into a career's first auction no team is far richer than another. Every league whose
	# auction is still to come gets purses between 28% and 36% of its cap (Rs 35-45 Cr in India), in the same order
	# as their real money left, so the richest real side is still a little richer.
	for lg in s.leagues:
		if lg.get("auction_done", false):
			continue
		var cl = lg.clubs.map(func(cid): return s.clubs[cid])
		cl.sort_custom(func(x, y): return x.purse < y.purse)
		var n = cl.size()
		for i in n:
			var f = 0.28 + (0.08 * float(i) / float(max(1, n - 1)))
			cl[i].purse = int(lg.purse * f / 10000.0) * 10000


func _real_retentions(year: int):
	# the first season of a career: Indian franchises hold only the players they really retained, with the real
	# purse left, so the user (and everyone else) builds the rest at the auction a week later
	var ST = W.STARS
	if year != 2027 or not ST.ENABLED:
		return
	for c in s.clubs:
		var key = str(c.get("key", ""))
		if not ST.RETAINED_2027.has(key):
			continue
		var lg = s.leagues[c.lg]
		if lg.get("auction_done", false):
			continue
		var keep = {}
		for n in ST.RETAINED_2027[key]:
			keep[n] = true
		for pid in c.players.duplicate():
			var p = s.players[pid]
			if not keep.has("%s %s" % [p.fn, p.ln]):
				c.players.erase(pid)
				p.club = -1
				p.years = 0
				if not pid in s.pool:
					s.pool.append(pid)
		c.purse = int(lg.purse * ST.PURSE_LEFT_2027[key] / 125.0 / 10000.0) * 10000
		fair_purse(c, lg)
		c.xi = []
		c.subs = []
		auto_select(c)


const PURSE_MARQUEE = 12.0    # league "crores" (a 125th of the league cap) every franchise keeps for a star


func fair_purse(c: Dictionary, lg: Dictionary):
	# every franchise, top or bottom, must be able to fill its squad AND land a star: at least about a crore for
	# every open place up to a full 25, plus a marquee sum. The owner tops up whatever the cap leaves short.
	var unit = lg.purse / 125.0
	var open = max(0, SQUAD_MAX - c.players.size())
	var least = int((open + PURSE_MARQUEE) * unit / 10000.0) * 10000
	if c.purse < least:
		c.purse = least


func conf_log(why: String):
	# owner confidence over time, for the graph on the owner screen: [day, value, why]
	var u = s.user
	if not u.has("conf_log"):
		u["conf_log"] = []
	u.conf_log.append([s.day, snappedf(u.conf, 0.1), why])
	if u.conf_log.size() > 80:
		u.conf_log.pop_front()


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
	# Which overseas players play is tried both ways: every set of up to N from the best six, the strongest XI wins
	# (so an 85 batter is never left out just because bowling all-rounders were picked first).
	if lg == null:
		lg = s.leagues[c.lg]
	var ps = []
	for pid in c.players:
		var p = s.players[pid]
		if available(p):
			ps.append(p)
	ps.sort_custom(func(a, b): return _sel_score(a) > _sel_score(b))
	var cap = int(lg.overseas_xi)
	var locals = ps.filter(func(p): return not is_overseas(p, c))
	var foreign = ps.filter(func(p): return is_overseas(p, c)).slice(0, 6)
	var sets = [[]]
	for f in foreign:
		var more = []
		for st in sets:
			if st.size() < cap:
				more.append(st + [f])
		sets.append_array(more)
	var best = null
	var best_score = -INF
	for st in sets:
		var pool = locals + st
		pool.sort_custom(func(a, b): return _sel_score(a) > _sel_score(b))
		var res = _pick_from(c, pool, cap)
		var sc = 0.0
		for p in res.xi:
			sc += _sel_score(p)
		if res.xi.size() < 11:
			sc -= 200.0
		sc -= max(0, 5 - res.bowlers) * 25.0
		if sc > best_score:
			best_score = sc
			best = res
	var xi = best.xi
	var wk = best.wk
	var os = xi.filter(func(p): return is_overseas(p, c)).size()
	var order = batting_order(xi)
	var rest = ps.filter(func(p): return not p in xi)
	rest.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	var subs = []
	for p in rest:
		if subs.size() >= 5:
			break
		# reserves: locals first when the overseas places in the XI are full
		if is_overseas(p, c) and os >= cap:
			continue
		subs.append(p.id)
	return {"xi": order, "subs": subs, "wk": wk}


func _pick_from(c: Dictionary, ps: Array, cap: int) -> Dictionary:
	var xi = []
	var os = 0
	var wk = -1
	var bowlers = 0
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
	return {"xi": xi, "wk": wk, "bowlers": bowlers}


func _sel_score(p: Dictionary) -> float:
	var o = float(W.ovr(p))
	o += (float(p.form) - 50.0) * 0.06
	if int(p.get("tired", 0)) > 0:
		o -= 3.0
	o -= max(0.0, 50.0 - FT.fresh(p)) * 0.35     # the AI rests exhausted players
	if p.get("rest", false):
		o -= 30.0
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
		var t = {"cid": cid, "name": c.name, "short": c.short, "xi": c.xi.duplicate(), "subs": c.subs.duplicate(), "wk": c.wk, "user": true}
		if c.has("tac"):
			t["tac"] = c.tac.duplicate(true)
		# the coach's tactics skill and the difficulty give a small edge; motivation lifts the side late on
		t["edge"] = (coach("tactics") - 5) * 0.3 + [1.2, 0.0, -1.0][diff()] + (c.fac.analytics - 1) * 0.15
		t["clutch"] = (coach("motiv") - 5) * 0.4
		t["style"] = style()
		return t
	var sel = pick_xi(c)
	return {"cid": cid, "name": c.name, "short": c.short, "xi": sel.xi, "subs": sel.subs, "wk": sel.wk, "user": false}


# ---------------------------------------------------------------- matches

func new_match(f: Dictionary, user_side := -1) -> RefCounted:
	var m = E.new()
	var h = team_for_match(f.h, user_side == 0)
	var a = team_for_match(f.a, user_side == 1)
	var c = s.clubs[f.h]
	m.setup(s.players, h, a, {"seed": s.seed + f.id * 7919 + s.year, "pitch": c.pitch, "playoff": f.stage != "", "dew": conditions(f).dew, "rain": conditions(f).rain})
	return m


func conditions(f: Dictionary) -> Dictionary:
	# the pitch and the evening for one fixture, fixed in advance so the pitch report tells the truth
	var c = s.clubs[f.h]
	var r = RandomNumberGenerator.new()
	r.seed = s.seed + f.id * 131 + s.year * 7
	var night = r.randf() < 0.75 or f.stage != ""
	var lg = s.leagues[c.lg]
	var dew_p = {"India": 0.55, "West Indies": 0.35, "Australia": 0.3, "England": 0.2}.get(lg.country, 0.3)
	var dew = night and r.randf() < dew_p
	# rain (Sudhi, 2026-12-19): sometimes overs are lost before the start, or in the chase with a DLS target
	var rain = {}
	var rain_p = {"England": 0.12, "Sri Lanka": 0.12, "New Zealand": 0.1, "West Indies": 0.09, "Bangladesh": 0.08, "India": 0.05}.get(lg.country, 0.06)
	if r.randf() < rain_p:
		if r.randf() < 0.4:
			rain = {"kind": "pre", "overs": r.randi_range(12, 17)}
		else:
			var at = r.randi_range(6, 14)
			rain = {"kind": "chase", "at": at, "to": r.randi_range(at + 2, mini(19, at + 8))}
	return {"pitch": c.pitch, "night": night, "dew": dew, "rain": rain}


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
	_last_five(m)
	_after_match_people(f, m)
	_gate(f)
	if f.get("wcc", false):
		WC.after(f, m)
	elif f.stage != "":
		SN.after_playoff(f)
	var u = s.user.club
	if f.h == u or f.a == u:
		_user_result(f, m)
		ST.seen_in_match(m.teams[1 if f.h == u else 0].xi)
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


func _last_five(m):
	# each player's last five games as a short line ("54 (31)", "3/24") and a grade: 2 good, 1 fair, 0 poor
	for k in 2:
		for pid in m.teams[k].xi:
			var p = s.players[pid]
			var bat = null
			var bowl = null
			for i in min(2, m.inns.size()):
				var inn = m.inns[i]
				if inn.card.has(pid):
					bat = inn.card[pid]
				if inn.bowling.has(pid) and inn.bowling[pid].balls > 0:
					bowl = inn.bowling[pid]
			var e = null
			if bowl != null and (p.role == "BOWL" or bat == null or bowl.w >= 2 or bat.r < 20):
				var econ = bowl.r * 6.0 / max(1, bowl.balls)
				e = {"t": "%d/%d" % [bowl.w, bowl.r], "g": 2 if bowl.w >= 3 or (bowl.w >= 2 and econ < 8.5) else (1 if bowl.w >= 1 or econ < 8.5 else 0)}
			elif bat != null:
				var out = bool(bat.out)
				e = {"t": "%d%s (%d)" % [bat.r, "" if out else "*", bat.b], "g": 2 if bat.r >= 40 or (bat.r >= 20 and bat.r * 100.0 / max(1, bat.b) >= 150) else (1 if bat.r >= 15 else 0)}
			if e == null:
				continue
			var l = p.get("last", [])
			l.append(e)
			p["last"] = l.slice(max(0, l.size() - 5))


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
			if d < 0 and p.club == s.user.club:
				d *= 1.0 - (coach("man") - 5) * 0.07
			p.conf = clampf(p.conf + clampf(d, -10.0, 14.0) * 0.6, 10.0, 100.0)
			p.form = clampf(p.form * 0.8 + (50.0 + clampf(d, -25.0, 25.0) * 1.6) * 0.2, 5.0, 95.0)
			var med = s.clubs[s.players[pid].club].fac.medical if p.club >= 0 else 1
			var physio = ST.stars(s.clubs[p.club], "physio") if p.club >= 0 else 0.0
			FT.after_match(p, m, p.club != f.h)
			var tired = (1.25 if p.get("tired", 0) > 0 else 1.0) * FT.injury_mult(p)
			if rng.randf() < 0.012 * (1.15 - med * 0.06) * (1.1 - physio * 0.07) * tired:
				var days = int(rng.randi_range(3, 26) * (1.0 - physio * 0.06))
				p.inj = days
				if p.club == s.user.club:
					msg("Injury: %s" % pname(p), "%s picked up an injury against %s and will be out for about %d days." % [pfull(p), s.clubs[f.a if p.club == f.h else f.h].name, days], "medical", pid, true)


func _gate(f: Dictionary):
	# home gate money for the home side
	var c = s.clubs[f.h]
	var lg = s.leagues[c.lg]
	var cap = capacity(c)
	var tk = int(c.get("ticket", 2))
	var fd = c.get("fan_day", false)       # the Fan Day perk: a fuller ground and happier fans, once
	var fill = clampf(0.55 + c.fans / 200.0 + (0.15 if f.stage != "" else 0.0) + TICKET_FILL[tk] + (0.25 if fd else 0.0), 0.25, 1.0)
	if fd:
		c.erase("fan_day")
		c.fans = clampf(c.fans + 3.0, 5.0, 100.0)
	var price = [0, 14, 30, 26][lg.tier]
	if lg.tier == 2 and lg.country == "England": price = 34
	price *= TICKET_MULT[tk]
	# cheap seats win the fans over; dear ones wear them down
	c.fans = clampf(c.fans + TICKET_FANS[tk], 5.0, 100.0)
	var gate = int(cap * fill * price)
	c.balance += gate
	_fin(c, "income", "Gate receipts", gate)
	f["crowd"] = int(cap * fill)


func fin_forecast(c: Dictionary, full := false) -> Dictionary:
	# the season's expected money, line by line, for the Finances screen before (and while) it comes in;
	# full: a whole season from scratch (next season's forecast), with mid-table prize money
	var lg = s.leagues[c.lg]
	var inc = {}
	var out = {}
	var started = (c.fin.income.has("Sponsors") or c.fin.spend.has("Player salaries")) and not full
	var homes = 0
	var any = false
	for f in s.fixtures:
		if f.lg == lg.id and f.stage == "":
			any = true
			if f.h == c.id and not f.played:
				homes += 1
	if not any or full:
		homes = lg.clubs.size() - 1
	if homes > 0:
		inc["Gate receipts"] = (0 if full else c.fin.income.get("Gate receipts", 0)) + homes * gate_estimate(c, capacity(c))
	if full:
		inc["Prize money (mid-table)"] = int([0, 1, 1.6, 3.2][lg.tier] * 600000)
	if not started:
		inc["Broadcast share"] = [0, 2000000, 4500000, 10000000][lg.tier]
		var sp = 0
		for slot in c.get("sponsors", {}):
			sp += int(c.sponsors[slot].per_year)
		inc["Sponsors"] = sp if sp > 0 else int(SP.season_value(c, lg))
		var wages = 0
		for pid in c.players:
			wages += s.players[pid].price
		out["Player salaries"] = wages
		var upkeep = 0
		for k in c.fac:
			upkeep += c.fac[k] * c.fac[k] * 40000
		out["Facilities upkeep"] = upkeep
		if c.has("staff"):
			out["Staff wages"] = ST.spend(c)
	return {"income": inc, "spend": out}


func season_net(c: Dictionary) -> int:
	var fc = fin_forecast(c, true)
	var n = 0
	for k in fc.income: n += int(fc.income[k])
	for k in fc.spend: n -= int(fc.spend[k])
	return n


# ---- the budget (Sudhi 2026-12-19, like FIFA's wage/transfer split): move bank money into the auction purse (or
# back), and raise the staff budget. The owner decides how far: a money-minded owner allows the least.
const OWNER_PURSE_ROOM = {"money": 0.05, "youth": 0.10, "win": 0.15}


# ---- money the IPL / FM way (Sudhi 2026-12-19): the franchise keeps an operating reserve (two seasons of running
# costs); each pre-season everything above it goes to the owners as their profit, so the bank never compounds into
# thousands of crores. The owners set the season's budgets (purse top-up, staff, building work) from last season's
# profit, the results and their personality, and they put their own money into building projects: an ambitious owner
# funds a lot, a money-minded one little. The auction purse stays capped by the league. Once a season the coach
# may ask for more.
const OWNER_STAFF_ROOM = {"money": 0.25, "youth": 0.5, "win": 0.5}
const OWNER_REINVEST = {"money": 0.35, "youth": 0.5, "win": 0.6}      # share of last season's profit put back into your budgets
const OWNER_INVEST = {"money": 0.04, "youth": 0.10, "win": 0.10}        # building money they put in, x league purse
const RESERVE_SEASONS = 2.0


func running_costs(c: Dictionary) -> int:
	# a season of salaries, staff and upkeep
	var fc = fin_forecast(c, true)
	var n = 0
	for k in fc.spend:
		n += int(fc.spend[k])
	return n


func reserve(c: Dictionary) -> int:
	var b = c.get("board", {})
	if b.has("reserve"):
		return int(b.reserve)
	return int(running_costs(c) * RESERVE_SEASONS)


func board(c: Dictionary) -> Dictionary:
	# this season's budget; worked out once a year (lazily for the first season of a career)
	var b = c.get("board", {})
	if b.is_empty() or int(b.get("year", 0)) != s.year:
		b = _set_board(c, 0)
	return b


func _set_board(c: Dictionary, payout: int) -> Dictionary:
	var lg = s.leagues[c.lg]
	var ow = str(c.get("owner", "win"))
	var last = int(c.balance) - int(c.get("bal_jan", c.balance)) + payout      # last season's profit
	var re = int(max(0, last) * OWNER_REINVEST.get(ow, 0.5))
	var mood = 1.0
	if last > 0:
		mood += clampf(float(last) / lg.purse, 0.0, 0.4)
	elif last < 0:
		mood -= clampf(float(-last) / lg.purse, 0.0, 0.3)
	if c.id == s.user.club:
		mood *= 0.75 + clampf(float(s.user.conf) / 100.0, 0.0, 1.0) * 0.5     # trusted coaches get more
	# more revenue = bigger budgets: a quarter of the reinvested profit can go into the auction purse on top of the
	# owner's usual allowance
	var b = {"year": s.year, "mood": snappedf(mood, 0.01), "asked": false, "payout": payout, "last": last, "reinvest": re,
		"reserve": int(running_costs(c) * RESERVE_SEASONS),
		"purse": int(min(lg.purse * OWNER_PURSE_ROOM.get(ow, 0.1) * mood + re * 0.25, max(0, c.balance))),
		"staff": snappedf(OWNER_STAFF_ROOM.get(ow, 0.5) * mood, 0.01),
		"invest": int(lg.purse * OWNER_INVEST.get(ow, 0.08) * mood / 10000) * 10000}
	b["invest_left"] = b.invest
	c["board"] = b
	return b


func _board_text(c: Dictionary, b: Dictionary) -> String:
	var t = ""
	if int(b.last) > 0:
		t += "Last season's profit: %s. %s is reinvested in your budgets; %s went to the owners. The club keeps a reserve of %s (two seasons of running costs).\n\n" % [money(int(b.last)), money(int(b.reinvest)), money(int(b.payout)), money(int(b.reserve))]
	else:
		t += "No profit last season, so nothing extra to reinvest. The club keeps its reserve of %s.\n\n" % money(int(b.reserve))
	t += "This season's budget:\n• Auction purse top-up from the bank: up to %s\n• Staff budget: up to +%d%%\n• Owners' money for building work: %s\n\nYou can ask for more once a season on the Finances page." % [money(int(b.purse)), int(float(b.staff) * 100), money(int(b.invest))]
	return t


func owner_payout(c: Dictionary) -> int:
	# pre-season: part of last season's profit is reinvested in the coach's budgets (stays in the bank); the owners
	# take everything above the reserve plus that reinvested share, so the bank can't pile up year after year
	var last = int(c.balance) - int(c.get("bal_jan", c.balance))
	var re = int(max(0, last) * OWNER_REINVEST.get(str(c.get("owner", "win")), 0.5))
	var over = int(c.balance) - int(running_costs(c) * RESERVE_SEASONS) - re
	if over <= 0:
		return 0
	var d = int(over / 10000) * 10000
	c.balance -= d
	_fin(c, "spend", "Profit to the owners", d)
	return d


func ask_board(c: Dictionary) -> Dictionary:
	# the coach asks for more, once a season: the owner's mood and his confidence in you decide
	var b = board(c)
	if b.asked:
		return {"ok": false, "text": "You have already asked this season."}
	b.asked = true
	var ow = str(c.get("owner", "win"))
	var chance = 0.2 + clampf(float(s.user.conf) / 100.0, 0.0, 1.0) * 0.5 + (0.15 if int(b.last) > 0 else -0.1) - (0.15 if ow == "money" else 0.0)
	if rng.randf() < chance:
		var lg = s.leagues[c.lg]
		b.purse = int(min(b.purse * 1.5 + lg.purse * 0.02, max(0, c.balance)))
		b.staff = snappedf(b.staff + 0.15, 0.01)
		var more = int(lg.purse * 0.05 / 10000) * 10000
		b.invest += more
		b.invest_left += more
		return {"ok": true, "text": "The owner agrees: purse top-up up to %s, staff budget up to +%d%%, and %s more of his own money for building work." % [money(b.purse), int(b.staff * 100), money(more)]}
	s.user.conf = clampf(s.user.conf - 3.0, 0, 100)
	conf_log("Asked for more money")
	return {"ok": false, "text": "The owner says no: \"Show me results first.\" His confidence in you drops a little."}


func purse_room(c: Dictionary) -> int:
	# how much of the bank may go into the purse this season (the owner's budget)
	return int(board(c).purse)


func move_purse(c: Dictionary, amt: int):
	# amt > 0: bank -> purse; amt < 0: purse -> bank
	amt = clampi(amt, -c.purse, c.balance)
	if amt == 0:
		return
	c.purse += amt
	c.balance -= amt
	c["purse_moved"] = int(c.get("purse_moved", 0)) + amt
	if amt > 0:
		_fin(c, "spend", "Into the auction purse", amt)
	else:
		_fin(c, "income", "Back from the auction purse", -amt)


func staff_room(c: Dictionary) -> int:
	return int(ST.budget(c) * float(board(c).staff))


func set_staff_extra(c: Dictionary, extra: int):
	c["staff_extra"] = clampi(extra, 0, staff_room(c))
	c["staff_budget"] = ST.budget(c) + int(c.staff_extra)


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
	u.conf = clampf(u.conf + (2.5 if won else -2.5 * [0.6, 1.0, 1.35][diff()]) + (3.0 if f.stage != "" and won else 0.0), 0.0, 100.0)
	conf_log("W" if won else "L")
	if u.conf <= 0.0 and not u.sacked:
		_sack_now()
	var c = uc()
	c.fans = clampf(c.fans + (1.5 if won else -1.2), 5.0, 100.0)


# ---------------------------------------------------------------- the day

# ---------------------------------------------------------------- international duty

const TOURING = ["Pakistan", "South Africa", "New Zealand", "Sri Lanka", "Afghanistan", "Bangladesh", "Zimbabwe", "Ireland"]


func make_intl(year: int):
	# three short series a year during the league stage; the nations whose own league is running stay at home
	var r = RandomNumberGenerator.new()
	r.seed = s.seed + year * 17
	var nats = TOURING.duplicate()
	for i in nats.size():
		var j = r.randi() % nats.size()
		var t = nats[i]
		nats[i] = nats[j]
		nats[j] = t
	s.intl = []
	var starts = [ymd(year, 3, 28), ymd(year, 4, 14), ymd(year, 5, 1)]
	for k in 3:
		var a = nats[k * 2]
		var b = nats[k * 2 + 1]
		var st = starts[k] + r.randi_range(0, 4)
		s.intl.append({"name": "%s v %s" % [a, b], "nats": [a, b], "start": st, "end": st + r.randi_range(8, 12), "squads": [], "told": false})


func _intl_squad(nat: String) -> Array:
	var ps = s.players.values().filter(func(p): return p.nat == nat and not p.get("retired", false) and p.club >= 0)
	ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	return ps.slice(0, 12).map(func(p): return p.id)


func _intl_daily():
	for p in s.players.values():
		if int(p.get("tired", 0)) > 0:
			p.tired -= 1
	for w in s.get("intl", []):
		if s.day == w.start - 14 and not w.told:
			w.told = true
			var mine = []
			for n in w.nats:
				for pid in _intl_squad(n):
					if s.players[pid].club == s.user.club:
						mine.append(pfull(s.players[pid]))
			if not mine.is_empty():
				msg("International call-ups: %s" % w.name, "%s will miss your matches from %s to %s for the %s series." % [", ".join(mine), fmt_date(w.start), fmt_date(w.end), w.name], "squad", null, true)
		if s.day == w.start:
			w.squads = []
			for n in w.nats:
				w.squads.append_array(_intl_squad(n))
			for pid in w.squads:
				s.players[pid]["away"] = w.end
		if s.day == w.end:
			var lines = []
			for pid in w.squads:
				var p = s.players[pid]
				p["away"] = 0
				var physio = ST.stars(s.clubs[p.club], "physio") if p.club >= 0 else 0.0
				var x = rng.randf() + physio * 0.03
				var what = ""
				if x < 0.08:
					p.inj = rng.randi_range(4, 14)
					what = "came back injured (%d days)" % p.inj
				elif x < 0.32:
					p["tired"] = 10
					p.form = clampf(p.form - 6, 5, 95)
					what = "came back tired"
				elif x > 0.78:
					p.form = clampf(p.form + 12, 5, 95)
					p.conf = clampf(p.conf + 8, 10, 100)
					what = "came back in great form"
				else:
					what = "is back and ready"
				if p.club == s.user.club:
					lines.append("%s %s." % [pfull(p), what])
			if not lines.is_empty():
				msg("Back from international duty", "\n".join(lines), "squad", null, true)
	for p in s.players.values():
		if int(p.get("away", 0)) > 0 and s.day >= int(p.away):
			p.away = 0


func intl_for(pid: int) -> Array:
	# the windows this player will be called up for this season (best guess: he is in his nation's top twelve now)
	var out = []
	var p = s.players[pid]
	for w in s.get("intl", []):
		if p.nat in w.nats and w.end > s.day and pid in _intl_squad(p.nat):
			out.append(w)
	return out


# ---------------------------------------------------------------- retention

const MEGA_SLABS = [0.15, 0.117, 0.092, 0.067]     # share of the purse for the 1st to 4th retained player


func is_mega(year: int) -> bool:
	return year > int(s.get("start_year", year)) and (year - int(s.get("start_year", year))) % 3 == 0


func SN_auction_day() -> int:
	return SN.auction_day(ul())


func next_mega() -> bool:
	# the decisions made now apply on 15 November, when the next season year begins
	return is_mega(s.year + 1)


func slab_price(lg: Dictionary, i: int) -> int:
	return int(lg.purse * MEGA_SLABS[i] / 10000.0) * 10000


func resign_price(p: Dictionary, lg: Dictionary) -> int:
	return int(value(p, lg) * 1.05 / 10000.0) * 10000


func can_release() -> bool:
	# players can be released between the end of the season and the auction
	return s.auction == null and (s.review != null or not ul().auction_done or int(ul().get("reviewed", 0)) == s.year)


func release(pid: int) -> String:
	var c = uc()
	if not can_release():
		return "You can release players after the season, before the auction"
	var p = s.players[pid]
	c.players.erase(pid)
	c.xi.erase(pid)
	c.subs.erase(pid)
	p.club = -1
	p.years = 0
	s.pool.append(pid)
	c.purse += p.price          # the purse was worked out on 15 November
	news("%s released by %s" % [pfull(p), c.name])
	return ""


# ---------------------------------------------------------------- injury replacements

const MAX_REPL = 3


func replacement_block(p: Dictionary) -> String:
	# "" when the user may sign this unsold player as an injury replacement now
	var c = uc()
	var lg = ul()
	if p.club != -1 or p.get("retired", false):
		return "Not available"
	if not lg.auction_done or s.auction != null or SN.league_over(lg):
		return "Replacements can be signed during the season"
	var long_inj = c.players.filter(func(pid): return int(s.players[pid].inj) >= 10).size()
	if long_inj == 0:
		return "Only when a player is out injured for ten days or more"
	if int(c.get("repl_year", {}).get(str(s.year), 0)) >= MAX_REPL:
		return "Three replacements a season at most"
	if c.players.size() >= SQUAD_MAX:
		return "The squad is full (%d)" % SQUAD_MAX
	if AU.can_buy(c, p) != "":
		return AU.can_buy(c, p)
	if AU.base_price(p, lg) > c.purse:
		return "Not enough in the purse"
	return ""


func sign_replacement(pid: int) -> String:
	var p = s.players[pid]
	var why = replacement_block(p)
	if why != "":
		return why
	var c = uc()
	var price = AU.base_price(p, ul())
	p.club = c.id
	p["unsold"] = 0
	p.price = price
	p.years = 1
	c.players.append(pid)
	c.purse -= price
	s.pool.erase(pid)
	if not c.has("repl_year"):
		c["repl_year"] = {}
	c.repl_year[str(s.year)] = int(c.repl_year.get(str(s.year), 0)) + 1
	msg("Injury replacement: %s" % pfull(p), "%s joins for the rest of the season at %s." % [pfull(p), money(price)], "squad", pid)
	return ""


func _sack_now():
	# confidence gone in the middle of a season
	var u = s.user
	var c = uc()
	u.sacked = true
	_offers()
	if u.jobs.is_empty():
		_lower_offers()
	s.history.append({"year": s.year, "club": c.id, "club_name": c.name, "lg": ul().name, "pos": SN.position(c.id), "finish": SN.position(c.id), "goal": u.goal.get("text", ""),
		"verdict": "sacked", "w": ul().table[c.id].w, "l": ul().table[c.id].l})
	msg("You have been sacked", "The owner of %s has lost all confidence and ended your contract.\n\nThe Jobs screen lists the franchises that will talk to you." % c.name, "owner", null, true)


func _lower_offers():
	# after a sacking somebody always calls: the franchises a step below your reputation
	var u = s.user
	var opts = s.clubs.filter(func(c): return c.id != u.club and c.rep <= u.rep + 2)
	opts.sort_custom(func(a, b): return a.rep > b.rep)
	u.jobs = opts.slice(0, 3).map(func(c): return c.id)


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
	FT.daily(s, s.user.club, rng, msg)
	for p in s.players.values():
		if p.inj > 0:
			p.inj -= 1
			if p.inj == 0 and p.club == s.user.club:
				# the World Class Doctor perk is once per injury
				s.user.get("perks", {}).get("used", {}).erase("doctor:%d" % p.id)
				msg("%s is fit again" % pname(p), "%s has recovered and is available for selection." % pfull(p), "medical", p.id)
	var d = cur
	if d.weekday == 1:
		ST.scout_week()
	_intl_daily()
	# upgrades finishing
	for c in s.clubs:
		var up = c.get("upgrade")
		if up != null and s.day >= up.done:
			c.fac[up.key] += 1
			c.upgrade = null
			if c.id == s.user.club:
				msg("%s upgraded" % FAC_NAME[up.key], "Work is finished: the %s is now level %d. %s" % [FAC_NAME[up.key].to_lower(), c.fac[up.key], fac_effect(up.key, c.fac[up.key])], "club", null, true)
	# the week before your auction (Sudhi 2026-12-22): a heads-up a week out and the day before
	var ulg = ul()
	if not s.has("catchup") and not ulg.auction_done and not s.user.sacked:
		var togo = SN.auction_day(ulg) - s.day
		if togo == 7:
			_auction_week_mail(ulg)
		elif togo == 1:
			msg("The auction is tomorrow", "The %s auction starts tomorrow. You have %s in the purse and %d places to fill. Check your shortlist in the Auction Pool: from a player's page, \"Bid for this player\" takes you straight to his lot." % [ulg.name, money(uc().purse), max(0, SQUAD_MAX - uc().players.size())], "owner", "pool", true)
	# auctions
	for lg in s.leagues:
		if not lg.auction_done and s.day >= SN.auction_day(lg):
			if lg.id == uc().lg and s.has("catchup") and s.auction == null:
				AU.start(lg)          # before a new career's first day: the AI bids for the user's franchise too
				AU.sim_rest(true)
				AU.finish()
			elif lg.id == uc().lg and s.auction == null and not s.user.sacked:
				AU.start(lg)          # the user's own auction waits for the auction screen
				stop_flag = true
			elif lg.id != uc().lg or s.user.sacked:
				AU.start(lg)
				AU.sim_rest()
				AU.finish()
	# each league on its own real calendar (season.gd CAL)
	for lg in s.leagues:
		if s.day == SN.cal_day(lg, "start") - 21:
			_season_start(lg)
		if s.day >= SN.cal_day(lg, "review") and int(lg.get("reviewed", 0)) != s.year and SN.league_over(lg):
			_season_end(lg)
	if not s.has("catchup") and not s.user.sacked:
		var tw = TR.window(ul())
		if s.day == tw[0]:
			msg("Trade window open", "Until %s you can trade players with the other franchises of the %s: Season → Trade window." % [short_date(tw[1]), ul().name], "squad", null, true)
	if d.month == WC.DRAW[0] and d.day == WC.DRAW[1] and WC.current() == null:
		WC.draw()
	if d.month == 10 and d.day == 1:
		_academy()
	if d.month == 10 and d.day == 20:
		_develop(1.0)
		_contracts_run_down()
	if d.month == SN.NEW_YEAR[0] and d.day == SN.NEW_YEAR[1]:
		_new_year()
	if d.month == SN.NEW_YEAR[0] and d.day == 1 and not s.user.sacked:
		if is_mega(s.year + 1):
			msg("Mega auction this season", "On 15 November every squad is broken up. Choose up to four players to keep on the Contracts screen. If you don't choose, your four most valuable players are kept.", "owner", null, true)
		else:
			msg("Contracts ending", "Some deals end on 15 November. Re-sign the players you want to keep on the Contracts screen; the rest go into the auction.", "squad", null, true)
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
	cands.append(SN.cal_day(lg, "start") - 21)
	cands.append(SN.cal_day(lg, "review"))
	for md in [WC.DRAW, [10, 1], [10, 20], [SN.NEW_YEAR[0], 1], SN.NEW_YEAR]:
		for yy in [y - 1, y, y + 1]:
			var dd = ymd(yy, md[0], md[1])
			if dd > s.day:
				cands.append(dd)
	var best = 999999
	for dd in cands:
		if dd >= s.day and dd < best:
			best = dd
	return best


func _season_start(league: Dictionary):
	# three weeks before a league starts: its franchises' money for the season, and the user's goals
	for cid in league.clubs:
		var c = s.clubs[cid]
		var lg = league
		var tv = [0, 2000000, 4500000, 10000000][lg.tier]
		var sp = int(SP.season_value(c, lg))
		if cid == s.user.club and not s.has("catchup") and not s.user.sacked:
			sp = SP.season_pay(c, lg)        # the user's own sponsor deals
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
	ST.season_start(league)
	# the pre-season pecking order, for Coach of the Year at the awards night
	var ids = league.clubs.duplicate()
	var stv = {}
	for cid in ids:
		stv[cid] = SN.squad_strength(cid)
	ids.sort_custom(func(a, b): return stv[a] > stv[b])
	league["pre_rank"] = {}
	for i in ids.size():
		league.pre_rank[ids[i]] = i + 1
	if not s.user.sacked and league.id == uc().lg:
		SN.set_goal()


func _season_end(league: Dictionary):
	# a few days after a league's final: its awards and prize money; for the user's league also the owner's verdict
	league["reviewed"] = s.year
	league["awards"] = _awards(league)
	for cid in league.clubs:
		var f2 = SN.finish(cid)
		var prize = int([0, 1, 1.6, 3.2][league.tier] * [0, 2000000, 1200000, 700000, 600000, 300000, 250000, 200000, 150000][mini(f2, 8)])
		s.clubs[cid].balance += prize
		_fin(s.clubs[cid], "income", "Prize money", prize)
	if league.id != uc().lg or s.has("catchup"):
		return
	var u = s.user
	var c = uc()
	var lg = ul()
	var awards = [league.awards]
	s.awards = awards
	var champ = SN.finish(c.id) == 1
	var sb = SP.season_end(c, lg, SN.position(c.id), champ)
	if sb > 0:
		c.balance += sb
		_fin(c, "income", "Sponsor bonuses", sb)
	# owner verdict: each goal moves confidence; at zero you are out
	var fin = SN.finish(c.id)
	var met = SN.goal_met(c.id)
	var delta = 0.0
	for x in u.get("goals", []):
		var st = SN.goal_status(x)[0]
		delta += [-18.0 * [0.65, 1.0, 1.3][diff()], 12.0, 18.0, 12.0][st]
	if u.goal.get("key", "") == "wcc" and met >= 1:
		delta += 8.0          # reaching the World Club Championship is the big one for the strongest sides
	u.conf = clampf(u.conf + delta, 0, 100)
	conf_log("Goals")
	var verdict = ["missed", "met", "beaten"][met]
	u.misses = u.misses + 1 if met == 0 else 0
	u.rep = clampf(u.rep + (6 if fin == 1 else (3 if fin <= 4 else (-2 if fin >= 7 else 0))) + (4 if met == 2 else 0), 10, 100)
	u.seasons += 1
	var sacked = u.conf <= 0.5
	s.history.append({"year": s.year, "club": c.id, "club_name": c.name, "lg": lg.name, "pos": SN.position(c.id), "finish": fin, "goal": u.goal.get("text", ""),
		"verdict": verdict, "w": lg.table[c.id].w, "l": lg.table[c.id].l})
	_offers()
	s.review = {"year": s.year, "finish": fin, "verdict": verdict, "sacked": sacked, "awards": awards}
	if sacked:
		u.sacked = true
		if u.jobs.is_empty():
			_lower_offers()
		msg("You have been sacked", "The owner of %s has ended your contract. %s\n\nLook for a new job: the Jobs screen lists the franchises that want you." % [c.name, "The owner's confidence has run out."], "owner", null, true)


func _awards(lg: Dictionary) -> Dictionary:
	var vals = {}
	var emg = -1
	var emg_v = -1.0
	var catcher = -1
	var best_c = -1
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
			vals[pid] = v
			if age(s.players[pid]) <= 23 and v > emg_v:
				emg_v = v
				emg = pid
			if st.ct > best_c:
				best_c = st.ct
				catcher = pid
	# Coach of the Year: the side that beat its pre-season ranking by the most (the user can win it)
	var coy = -1
	var coy_v = -99
	for cid in lg.clubs:
		var gain = int(lg.get("pre_rank", {}).get(cid, lg.clubs.size())) - SN.finish(cid)
		if gain > coy_v or (gain == coy_v and SN.finish(cid) < SN.finish(coy)):
			coy_v = gain
			coy = cid
	# Team of the Season: four batters, a keeper, two all-rounders and four bowlers, by season value
	var ranked = vals.keys()
	ranked.sort_custom(func(a, b): return vals[a] > vals[b])
	var need = {"BAT": 4, "WK": 1, "AR": 2, "BOWL": 4}
	var tos = []
	for pid in ranked:
		var rl = s.players[pid].role
		if need.get(rl, 0) > 0:
			need[rl] -= 1
			tos.append(pid)
	for pid in ranked:
		if tos.size() >= 11:
			break
		if not pid in tos:
			tos.append(pid)
	var out = {"lg": lg.id, "year": s.year, "bat": best_bat, "runs": best_r, "bowl": best_bowl, "wkts": best_w, "mvp": mvp,
		"emerging": emg, "catches": best_c, "catcher": catcher, "coach": coy, "coach_gain": coy_v, "team": tos}
	# honours stay with the players (player screen, hall of fame)
	for it in [["bat", "Golden Bat"], ["bowl", "Golden Ball"], ["mvp", "Most Valuable Player"], ["emerging", "Emerging Player"], ["catcher", "Safest Hands"]]:
		var pid2 = int(out[it[0]])
		if pid2 >= 0:
			var p = s.players[pid2]
			if not p.has("honours"):
				p["honours"] = []
			p.honours.append("%d %s (%s)" % [s.year, it[1], lg.short])
	return out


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
			g = (p.pot - o) * (0.11 + tr * 0.02)
		elif a <= 27:
			g = (p.pot - o) * (0.05 + tr * 0.01)
		elif a >= 31:
			g = -min(4.5, (a - 30) * 0.8)     # slower in the late thirties than a straight line
		# playing time: young players who play grow faster than those who sit on the bench
		if a <= 27:
			var mp = p.st.get(s.year, {}).get("m", 0)
			g *= 0.7 + min(mp, 14) / 14.0 * 0.6
		g += (p.form - 50.0) * 0.04
		if a <= 23 and g > 0 and p.club == s.user.club:
			g *= 1.0 + (coach("youth") - 5) * 0.05 + (0.15 if style() == 3 else 0.0)
		g = g * k + rng.randfn(0, 0.8 * k)
		if absf(g) < 0.3:
			continue
		_grow(p, g)
		if W.ovr(p) > p.pot:
			p.pot = W.ovr(p)


func _grow(p: Dictionary, g: float):
	# spread a change in overall over the 1-20 attributes that make up the player's role, then rework the composites
	var keys = []
	match p.role:
		"BAT": keys = ["tec", "pow", "tim", "run", "vpa", "vsp", "cmp", "tem"]
		"WK": keys = ["tec", "pow", "tim", "vpa", "vsp", "kee", "cmp", "tem"]
		"BOWL": keys = ["spd", "acc", "mov", "var", "dth", "cat"]
		_: keys = ["tec", "pow", "vpa", "vsp", "spd", "acc", "var", "dth"]
	var step = g / 5.0
	for kk in keys:
		var coach = _coach_boost(p, kk)
		p.r[kk] = clampf(p.r[kk] + step * rng.randf_range(0.7, 1.3) * (coach if step > 0 else 1.0), 1.0, 20.0)
	if G_age_decline(p) and step < 0:
		p.r.fit = clampf(p.r.fit + step * 0.6, 1.0, 20.0)
		p.r.sta = clampf(p.r.sta + step * 0.4, 1.0, 20.0)
	W.sync(p)


func G_age_decline(p: Dictionary) -> bool:
	return age(p) >= 32


func _coach_boost(p: Dictionary, key: String) -> float:
	# the franchise's coaches speed up growth in their area
	if p.club < 0:
		return 1.0
	var c = s.clubs[p.club]
	var role = "bat" if key in ["tec", "pow", "tim", "run", "vpa", "vsp"] else ("bowl" if key in ["spd", "acc", "mov", "var", "dth"] else ("field" if key in ["cat", "thr", "agi", "kee"] else ""))
	if role == "":
		return 1.0
	return 1.0 + ST.stars(c, role) * 0.09


func _contracts_run_down():
	s["ran_down"] = s.year
	for c in s.clubs:
		for pid in c.players:
			var p = s.players[pid]
			p.years -= 1
			p["age_seen"] = age(p)


func _new_year():
	# the new season year: retirements, contracts that ended go to the auction, purses reset
	s.year += 1
	s.review = null
	for c in s.clubs:
		# the owners take last season's surplus above the operating reserve, then set this season's budget
		var pay = owner_payout(c)
		c["paid_out"] = int(c.get("paid_out", 0)) + pay
		var bd = _set_board(c, pay)
		if c.id == s.user.club:
			msg("The owner's budget for %d" % s.year, _board_text(c, bd), "owner", null, false)
		c["bal_jan"] = c.balance
		c.fin = {"income": {}, "spend": {}}
		c["purse_moved"] = 0
	for lg in s.leagues:
		lg.auction_done = false
	var u = s.user
	var gone = []
	for p in s.players.values():
		var a = age(p)
		if a >= 42 or (a >= 36 and (W.ovr(p) < 66 or rng.randf() < 0.25)) or (a >= 33 and W.ovr(p) < 55 and rng.randf() < 0.5):
			gone.append(p.id)
		elif p.club == -1 and not p.get("retired", false):
			p["unsold"] = int(p.get("unsold", 0)) + 1
			if a >= 31 or (a >= 25 and W.ovr(p) < 56 and rng.randf() < 0.5) or (p.unsold >= 3 and W.ovr(p) < 70):
				gone.append(p.id)     # unsold and not getting younger: leaves the professional game
	for pid in gone:
		var p = s.players[pid]
		if p.club >= 0:
			s.clubs[p.club].players.erase(pid)
			if p.club == u.club:
				msg("%s retires" % pfull(p), "%s has retired at %d." % [pfull(p), age(p)], "squad", pid)
		s.pool.erase(pid)
		RC.induct(p)
		p.club = -1
		p["retired"] = true
		ST.retire_to_staff(p, rng)
	var mega = is_mega(s.year)
	for c in s.clubs:
		var lg = s.leagues[c.lg]
		var keep = []
		if mega:
			# mega auction: everyone goes back into the pool except up to four retained at fixed slab prices
			var ret = []
			if c.id == u.club and c.get("retain_touched", false):
				ret = c.get("retain", []).filter(func(pid): return pid in c.players)
			else:
				var best = c.players.duplicate()
				best.sort_custom(func(a, b): return value(s.players[a], lg) > value(s.players[b], lg))
				for pid in best:
					if ret.size() >= MEGA_SLABS.size():
						break
					if value(s.players[pid], lg) >= slab_price(lg, ret.size()) * 0.55 and age(s.players[pid]) <= 32:
						ret.append(pid)
			ret = ret.slice(0, MEGA_SLABS.size())
			for i in ret.size():
				var p = s.players[ret[i]]
				p.price = slab_price(lg, i)
				p.years = 3
				keep.append(ret[i])
			for pid in c.players:
				if not pid in keep:
					var p = s.players[pid]
					p.club = -1
					p.years = 0
					s.pool.append(pid)
		else:
			for pid in c.players:
				var p = s.players[pid]
				if p.years > 0:
					keep.append(pid)
					continue
				# contract over: the user decided on the contracts screen; the AI keeps its better players
				var retain = false
				if c.id == u.club:
					retain = pid in c.get("retain", [])
				else:
					retain = W.ovr(p) >= 62 + lg.tier * 2 and age(p) <= 31 and rng.randf() < 0.65
				if retain:
					p.years = rng.randi_range(1, 3)
					p.price = resign_price(p, lg)
					keep.append(pid)
				else:
					p.club = -1
					s.pool.append(pid)
					if c.id == u.club:
						news("%s leaves %s and goes into the auction" % [pfull(p), c.name])
		c.players = keep
		c.erase("retain")
		c.erase("retain_touched")
		var spent = 0
		for pid in c.players:
			spent += s.players[pid].price
		c.purse = max(lg.purse - spent, int(lg.purse * 0.1))
		fair_purse(c, lg)
		if c.id == u.club and owned("wheeler"):
			c.purse += int(lg.purse * WHEELER / 10000.0) * 10000     # the Wheeler Dealer extra
	if mega:
		msg("Mega auction year", "Every squad has been broken up: each franchise kept at most four players and the rest are in the auction pool. You have %s to rebuild with." % money(uc().purse), "owner", null, true)
	# new talent every year
	for i in 75:
		var role = W.SQUAD_PLAN[rng.randi() % W.SQUAD_PLAN.size()]
		var p = W.make_player(rng, s.next_pid, role[0], NM.pick_nat(rng), rng.randfn(54, 8), s.year, role[1])
		p.born = s.year - rng.randi_range(18, 23)
		s.players[p.id] = p
		s.next_pid += 1
		s.pool.append(p.id)
	W.unique_names(s, rng)
	SN.make_fixtures(s.year)
	make_intl(s.year)
	if u.sacked and s.user.get("club", -1) >= 0:
		pass
	msg("Season %d" % s.year, "A new season. The %s auction is on %s. You have %s to spend and %d players under contract." % [ul().name, fmt_date(SN.auction_day(ul())), money(uc().purse), uc().players.size()], "owner")


func _academy():
	# every academy finds local youngsters each October; they go into the auction pool at the lowest base price.
	# Their own franchise knows their true ratings, everyone else only a rough range (see CW.known).
	for c in s.clubs:
		var lg = s.leagues[c.lg]
		var n = 1 + (1 if c.fac.academy >= 3 else 0)
		for i in n:
			var role = W.SQUAD_PLAN[rng.randi() % W.SQUAD_PLAN.size()]
			var p = W.make_player(rng, s.next_pid, role[0], lg.country, 44 + c.fac.academy * 3 + rng.randfn(0, 5), s.year, role[1])
			p.born = s.year - rng.randi_range(17, 19)
			p.pot = clampi(W.ovr(p) + rng.randi_range(8, 16 + c.fac.academy * 3), 0, 92)
			p["academy"] = c.id
			s.players[p.id] = p
			s.next_pid += 1
			p.club = -1
			s.pool.append(p.id)
			if c.id == s.user.club:
				msg("Academy graduate: %s" % pfull(p), "Your academy has produced %s, %d, a %s from %s: overall %d, potential up to %d.\n\nHe goes into the %s auction at the lowest base price. Only you know his real ratings; the other franchises see a rough range." % [pfull(p), age(p), W.ROLE_NAMES[p.role].to_lower(), lg.country, W.ovr(p), p.pot, lg.short], "squad", p.id)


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


# Stadium paintings (Sudhi's ChatGPT sheets, cut by dev/cut_stadium.py into assets/stadiums/s<N>_<level>.jpg):
# 1-5 Indian grounds, 6-9 Australian, 10-12 England and Wales, 13-15 Caribbean. A franchise gets one of its region's
# set; while a region has none yet, any painted stadium stands in.
const STADIUM_SETS = {"India": [1, 2, 3, 4, 5], "Pakistan": [1, 2, 3, 4, 5], "Bangladesh": [1, 2, 3, 4, 5], "Sri Lanka": [1, 2, 3, 4, 5],
	"UAE": [1, 2, 3, 4, 5], "Australia": [6, 7, 8, 9], "New Zealand": [6, 7, 8, 9], "South Africa": [6, 7, 8, 9],
	"England": [10, 11, 12], "West Indies": [13, 14, 15], "USA": [13, 14, 15]}


# grounds drawn for one franchise (matched by city and seat colour); everyone else shares their country's sets
const STADIUM_OF = {"HYS": 1, "DLE": 2, "CSL": 3, "MOW": 4, "JPM": 5, "MCO": 6, "WSS": 7, "PRI": 8, "LSP": 10, "MST": 11, "CDF": 12}


func stadium_art(c: Dictionary, level := -1) -> Texture2D:
	var l = clampi(int(c.fac.stadium) if level < 0 else level, 1, 5)
	var own = int(STADIUM_OF.get(str(c.get("key", "")), 0))
	if own > 0 and ResourceLoader.exists("res://assets/stadiums/s%d_%d.jpg" % [own, l]):
		return load("res://assets/stadiums/s%d_%d.jpg" % [own, l])
	var lg = s.leagues[c.lg] if s != null else {"country": "India"}
	var set = STADIUM_SETS.get(str(lg.get("country", "")), [1])
	var have = set.filter(func(n): return ResourceLoader.exists("res://assets/stadiums/s%d_1.jpg" % n))
	if have.is_empty():
		for n in range(1, 16):
			if ResourceLoader.exists("res://assets/stadiums/s%d_1.jpg" % n):
				have.append(n)
	if have.is_empty():
		return null
	var n = have[int(c.id) % have.size()]
	return load("res://assets/stadiums/s%d_%d.jpg" % [n, l])


func capacity(c: Dictionary) -> int:
	return CAPACITY[clampi(c.fac.stadium, 1, 5) - 1]


func upgrade_cost(c: Dictionary, key: String) -> int:
	# priced to the league's money (Sudhi 2026-12-19: the top stadium level should be in reach after 2-4 good
	# seasons, in every league)
	var l = c.fac[key]
	var base = (1000000 if key == "stadium" else 450000) * W.league_factor(s.leagues[c.lg])
	return int(base * l * (0.6 + l * 0.4) / 10000.0) * 10000


func upgrade_days(c: Dictionary, key: String) -> int:
	return (150 if key == "stadium" else 60) + c.fac[key] * 20


func start_upgrade(key: String) -> String:
	var c = uc()
	if c.upgrade != null:
		return "Work is already going on (%s)" % FAC_NAME[c.upgrade.key]
	if c.fac[key] >= 5:
		return "Already at the top level"
	var cost = upgrade_cost(c, key)
	# the owners put in their building money first; the club's bank pays the rest
	var bd = board(c)
	var inv = mini(cost, int(bd.invest_left))
	if c.balance + inv < cost:
		return "Not enough money: it costs %s (the owners put in %s, the bank has %s)" % [money(cost), money(inv), money(c.balance)]
	if inv > 0:
		bd.invest_left = int(bd.invest_left) - inv
		c.balance += inv
		_fin(c, "income", "Owners' investment", inv)
	c.balance -= cost
	_fin(c, "spend", "Building work", cost)
	c.upgrade = {"key": key, "done": s.day + upgrade_days(c, key)}
	return ""


func fac_effect(key: String, l: int) -> String:
	# exactly what a facility does at level l, in plain words and numbers (Sudhi: no dots, say what changes)
	match key:
		"stadium": return "%s seats." % _thousands(CAPACITY[l - 1])
		"training":
			var tp = int(round(((0.11 + 0.02 * l) / 0.13 - 1.0) * 100))
			return "Basic: young players grow at the normal rate." if tp <= 0 else "Players improve %d%% faster." % tp
		"academy": return "%d graduate%s a year, around %d overall, up to about %d." % [1 + (1 if l >= 3 else 0), "" if l < 3 else "s", 44 + l * 3, min(92, 44 + l * 3 + 16 + l * 3)]
		"medical":
			if l <= 1:
				return "Basic: normal injury risk and recovery."
			return "%d%% fewer injuries; +%.1f fitness a day." % [int(round((1.0 - (1.15 - 0.06 * l) / 1.09) * 100)), (l - 1) * 0.8]
		"analytics":
			if l <= 1:
				return "Basic: no match edge yet."
			return "+%.2f match edge; ratings clear %d%% faster." % [(l - 1) * 0.15, (l - 1) * 6]
		_:
			var cp = int(round(((0.8 + 0.15 * l) / 0.95 - 1.0) * 100))
			return "Basic: standard sponsor offers." if cp <= 0 else "Sponsor offers %d%% bigger." % cp


func upkeep(l: int) -> int:
	return l * l * 40000


func gate_estimate(c: Dictionary, cap: int) -> int:
	# a normal home game's gate money with this many seats
	var lg = s.leagues[c.lg]
	var tk = int(c.get("ticket", 2))
	var fill = clampf(0.55 + c.fans / 200.0 + TICKET_FILL[tk], 0.25, 1.0)
	var price = [0, 14, 30, 26][lg.tier] * TICKET_MULT[tk]
	if lg.tier == 2 and lg.country == "England": price = 34 * TICKET_MULT[tk]
	return int(cap * fill * price)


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
	load_err = ""
	var d = read_save(save_path())
	if typeof(d) != TYPE_DICTIONARY or not d.has("players"):
		load_err = "unreadable"
		return false
	if int(d.get("v", 0)) < SAVE_V:
		load_err = "old"
		return false
	s = d
	W.unique_names(s, rng)	# older careers could hold two players with one name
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
