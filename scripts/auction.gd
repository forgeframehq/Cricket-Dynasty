extends RefCounted
# The player auction. Each league holds one before its season: every unsigned player is a lot, sold to the
# highest bidder or left unsold. Franchises bid with their purse (the league's cap minus the salaries already
# owed), need at least SQUAD_MIN players and can have at most SQUAD_MAX and the league's overseas limit.
#
# s.auction while one is running: {"lg", "lots": [pid], "i", "price", "leader", "max": {cid: their limit},
#   "sold": [[pid, cid, price]], "unsold": [pid], "log": [text], "base"}

const W = preload("res://scripts/world.gd")

# a squad the AI aims for: role -> how many
const TARGET = {"BAT": 6, "WK": 2, "AR": 5, "PACE": 6, "SPIN": 4}


static func kind(p: Dictionary) -> String:
	if p.role in ["BAT", "WK", "AR"]:
		return p.role
	return "SPIN" if W.is_spin(p) else "PACE"


static func counts(c: Dictionary) -> Dictionary:
	var d = {"BAT": 0, "WK": 0, "AR": 0, "PACE": 0, "SPIN": 0, "os": 0}
	var lg = G.s.leagues[c.lg]
	for pid in c.players:
		var p = G.s.players[pid]
		d[kind(p)] += 1
		if W.overseas(p, lg):
			d.os += 1
	return d


const INR = 89.3      # rupees per internal unit, so the Indian league reads in real IPL lakh and crore


static func lakh(l: float) -> int:
	return int(round(l * 100000.0 / INR / 100.0)) * 100


static func worth(p: Dictionary, lg: Dictionary) -> int:
	# what a player fetches at a T20 auction: only the very best go for big money; most go near their base price
	# (real IPL: a handful at 10-25 Cr, most under 2 Cr). Steeper than W.value, which pays salaries.
	var o = float(W.ovr(p))
	var age = G.s.year - p.born
	# scaled so a 90+ star is worth about 12-18 Cr of a 125 Cr cap (Sudhi 2026-12-22)
	var v = pow(max(0.0, o - 52.0) / 38.0, 4.2) * 1560000.0 + 20000.0
	if age <= 23:
		v *= 1.0 + max(0, p.pot - o) * 0.03
	if age >= 32:
		v *= max(0.35, 1.0 - (age - 31) * 0.12)
	v *= 0.85 + float(p.form) / 333.0
	v *= W.league_factor(lg)
	v = min(v, lg.purse * 0.15)
	return int(max(min_base(lg), round(v / 10000.0) * 10000))


static func min_base(lg: Dictionary) -> int:
	return lakh(30) if str(lg.get("country", "")) == "India" else 20000


static func base_price(p: Dictionary, lg: Dictionary) -> int:
	var india = str(lg.get("country", "")) == "India"
	var low = lakh(30) if india else 20000
	if int(p.get("academy", -1)) >= 0 and p.st.is_empty():
		return low            # academy graduates start at the lowest price
	var v = worth(p, lg)
	var b = v * 0.35
	var steps = [20000, 30000, 50000, 75000, 100000, 150000, 200000, 300000, 500000, 750000, 1000000, 1500000, 2000000]
	if india:
		# the real IPL base-price slabs: 30 L up to 2 Cr
		steps = [30, 40, 50, 75, 100, 125, 150, 200].map(func(l): return lakh(l))
	var out = low
	for st in steps:
		if st <= b:
			out = st
	return out


static func inc(price: int) -> int:
	# bid steps; in rupees these are the IPL's 5 L up to 1 Cr, 10 L to 2 Cr, 20 L to 5 Cr, then 25 L
	if G.s != null and G.s.get("auction") != null and str(G.s.leagues[G.s.auction.lg].get("country", "")) == "India":
		if price < lakh(100): return lakh(5)
		if price < lakh(200): return lakh(10)
		if price < lakh(500): return lakh(20)
		return lakh(25)
	if price < 100000: return 10000
	if price < 500000: return 25000
	if price < 1000000: return 50000
	if price < 2000000: return 100000
	return 200000


static func reserve(c: Dictionary) -> int:
	# money a franchise must keep to reach the minimum squad
	return min_base(G.s.leagues[c.lg]) * max(0, G.SQUAD_MIN - c.players.size() - 1)


static func can_buy(c: Dictionary, p: Dictionary) -> String:
	var lg = G.s.leagues[c.lg]
	if c.players.size() >= G.SQUAD_MAX:
		return "Squad full (%d)" % G.SQUAD_MAX
	if lg.country == "India" and p.nat == "Pakistan":
		return "Not eligible in this league"      # as in the real Indian league
	if W.overseas(p, lg) and counts(c).os >= lg.overseas_squad:
		return "No overseas places left (%d)" % lg.overseas_squad
	return ""


static func limit(c: Dictionary, p: Dictionary, r: RandomNumberGenerator) -> int:
	# the most this franchise will pay for this player
	if can_buy(c, p) != "":
		return 0
	var lg = G.s.leagues[c.lg]
	var cn = counts(c)
	var k = kind(p)
	var need = 1.0
	var have = cn[k]
	var want = TARGET[k]
	if have < want - 1: need = 1.4
	elif have < want: need = 1.15
	elif have >= want + 1: need = 0.45
	var slots_left = G.SQUAD_MAX - c.players.size()
	if slots_left <= 3: need *= 0.8
	var v = worth(p, lg) * need * r.randf_range(0.75, 1.3)
	var ac = int(p.get("academy", -1))
	if ac >= 0 and ac != c.id and p.st.is_empty():
		v *= r.randf_range(0.3, 0.9)      # someone else's graduate: they can only guess how good he is
	# quality relative to the league: a bargain for a small league is a star there
	var top = v
	var spend = c.purse - reserve(c)
	# don't blow the whole purse on one player unless the squad is nearly done
	var share = 0.4 if slots_left > 6 else (0.6 if slots_left > 2 else 1.0)
	top = min(top, spend * share)
	return int(max(0.0, top))


static func start(lg: Dictionary):
	var s = G.s
	var lots = []
	for pid in s.pool:
		var p = s.players[pid]
		if not p.get("retired", false) and p.club == -1:
			lots.append(pid)
	lots.sort_custom(func(a, b): return G.value(s.players[a]) > G.value(s.players[b]))
	# how many lots: the places to fill, with some to spare
	var open = 0
	for cid in lg.clubs:
		open += max(0, G.SQUAD_MAX - s.clubs[cid].players.size())
	lots = lots.slice(0, int(open * 1.4) + 8)
	# marquee players first, then sets by role in falling value
	var marquee = lots.slice(0, 8)
	var rest = lots.slice(8)
	var sets = {"BAT": [], "WK": [], "AR": [], "PACE": [], "SPIN": []}
	for pid in rest:
		sets[kind(s.players[pid])].append(pid)
	var ordered = marquee.duplicate()
	var chunks = 6
	for ci in range(0, 200, chunks):
		var any = false
		for k in ["BAT", "PACE", "AR", "WK", "SPIN"]:
			var sl = sets[k].slice(ci, ci + chunks)
			if not sl.is_empty():
				any = true
				ordered.append_array(sl)
		if not any:
			break
	s.auction = {"lg": lg.id, "lots": ordered, "i": -1, "price": 0, "leader": -1, "max": {}, "sold": [], "unsold": [], "log": [], "base": 0, "done": false}
	next_lot()


static func lot_pid() -> int:
	var a = G.s.auction
	if a == null or a.i < 0 or a.i >= a.lots.size():
		return -1
	return a.lots[a.i]


static func next_lot() -> bool:
	var s = G.s
	var a = s.auction
	a.i += 1
	# skip players already signed (by another league's auction or an earlier lot)
	while a.i < a.lots.size() and s.players[a.lots[a.i]].club != -1:
		a.i += 1
	if a.i >= a.lots.size() and not a.get("round2", false):
		# day two: the unsold players come back at a lower price
		var back = a.unsold.filter(func(pid): return s.players[pid].club == -1)
		a["round2"] = true
		a["r2_start"] = a.lots.size()
		a.unsold = []
		a.lots.append_array(back)
		if not back.is_empty():
			a.log.push_front("Day two: %d unsold players come back cheaper" % back.size())
		while a.i < a.lots.size() and s.players[a.lots[a.i]].club != -1:
			a.i += 1
	if a.i >= a.lots.size():
		a.done = true
		return false
	var lg = s.leagues[a.lg]
	var p = s.players[a.lots[a.i]]
	a.base = base_price(p, lg)
	if a.get("round2", false) and a.i >= a.get("r2_start", 0):
		a.base = max(lakh(30) if str(lg.get("country", "")) == "India" else 20000, int(a.base / 2 / 10000) * 10000)
	a.price = a.base
	a.leader = -1
	a.max = {}
	a["bids"] = []
	var r = RandomNumberGenerator.new()
	r.seed = s.seed + p.id * 31 + s.year
	for cid in lg.clubs:
		if cid == s.user.club and not s.user.sacked and lg.id == G.uc().lg and not a.get("auto_user", false):
			continue
		var m = limit(s.clubs[cid], p, r)
		if m >= a.base:
			a.max[cid] = m
	return true


static func next_price() -> int:
	var a = G.s.auction
	return a.price if a.leader == -1 else a.price + inc(a.price)


static func ai_step(r: RandomNumberGenerator) -> bool:
	# one AI franchise raises the bid; false when nobody will go higher
	var a = G.s.auction
	var np = next_price()
	var keen = []
	for cid in a.max:
		if cid != a.leader and a.max[cid] >= np and can_afford(G.s.clubs[cid], np):
			keen.append(cid)
	if keen.is_empty():
		return false
	var cid = keen[r.randi() % keen.size()]
	a.leader = cid
	a.price = np
	_log_bid(cid, np)
	return true


static func _log_bid(cid: int, price: int):
	var a = G.s.auction
	if not a.has("bids"):
		a["bids"] = []
	a.bids.push_front([cid, price])
	if a.bids.size() > 12:
		a.bids.resize(12)


static func can_afford(c: Dictionary, price: int) -> bool:
	# checked on every bid against the purse as it is now, keeping enough back to fill the squad
	return price <= c.purse - reserve(c)


static func still_in() -> Array:
	# the franchises whose paddles are still up for this lot (the leader and anyone keen at the next price)
	var a = G.s.auction
	var np = next_price()
	var out = []
	for cid in a.max:
		if cid == a.leader or (a.max[cid] >= np and can_afford(G.s.clubs[cid], np)):
			out.append(cid)
	if a.leader >= 0 and not a.leader in out:
		out.append(a.leader)
	return out


static func next_short() -> int:
	# the lot number of the next shortlisted player still unsigned, after the current lot; -1 if none
	var s = G.s
	var a = s.auction
	for j in range(a.i + 1, a.lots.size()):
		var pid = a.lots[j]
		if G.is_short(pid) and s.players[pid].club == -1:
			return j
	return -1


static func lot_ahead(pid: int) -> bool:
	# is this player still to come in this auction (this lot, a later one, or back on day two)?
	var s = G.s
	var a = s.auction
	if a == null or a.done or s.players[pid].club != -1:
		return false
	if pid in a.lots.slice(a.i):
		return true
	return not a.get("round2", false) and pid in a.unsold


static func skip_to_short(ai_bids: bool, target := -1) -> Array:
	# fast-forward in the real lot order: every lot before the next shortlisted player is settled at once (your scouts
	# bid for you on them if ai_bids), then the auction stops on him. Returns what happened: [pid, club or -1, price]
	var s = G.s
	var a = s.auction
	var from = a.sold.size()
	var before_unsold = a.unsold.duplicate()
	var seen = []
	if target >= 0 and (lot_pid() == target or not lot_ahead(target)):
		return []
	a["auto_user"] = ai_bids
	if lot_pid() >= 0 and not a.done:
		seen.append(lot_pid())
		resolve_quick()
	while next_lot():
		var pid = lot_pid()
		if (pid == target) if target >= 0 else G.is_short(pid):
			break
		seen.append(pid)
		resolve_quick()
	a["auto_user"] = false
	# the stop lot was opened while the scouts held the paddle: take it back
	if not a.done and a.max.has(G.uc().id):
		a.max.erase(G.uc().id)
	var out = []
	var sold_at = {}
	for e in a.sold.slice(from):
		sold_at[e[0]] = e
	for pid in seen:
		if sold_at.has(pid):
			out.append(sold_at[pid])
		else:
			out.append([pid, -1, 0])
	return out


static func user_bid() -> String:
	var s = G.s
	var a = s.auction
	var c = G.uc()
	var p = s.players[lot_pid()]
	var why = can_buy(c, p)
	if why != "":
		return why
	var np = next_price()
	if np > c.purse - reserve(c):
		return "Not enough in the purse (you must keep %s for the minimum squad)" % G.money(reserve(c))
	a.leader = c.id
	a.price = np
	_log_bid(c.id, np)
	return ""


static func close_lot():
	var s = G.s
	var a = s.auction
	var pid = lot_pid()
	if pid < 0:
		return
	var p = s.players[pid]
	var lg = s.leagues[a.lg]
	if a.leader >= 0:
		var c = s.clubs[a.leader]
		p.club = c.id
		p["unsold"] = 0
		p.price = a.price
		p.years = 1 + (G.rng.randi() % 3)
		p["since"] = s.year
		c.players.append(pid)
		c.purse -= a.price
		s.pool.erase(pid)
		a.sold.append([pid, c.id, a.price])
		a.log.push_front("%s sold to %s for %s" % [G.pname(p), c.short, G.money(a.price)])
		G.paper_sale(p, c, a.price, a.lg)
		if c.id == s.user.club:
			G.msg("Signed at the auction: %s" % G.pfull(p), "%s joins %s for %s a season (%d year%s)." % [G.pfull(p), c.name, G.money(a.price), p.years, "" if p.years == 1 else "s"], "squad", pid)
	else:
		a.unsold.append(pid)
		a.log.push_front("%s unsold" % G.pname(p))
	if a.log.size() > 30:
		a.log.resize(30)


static func can_match() -> bool:
	# the user's academy match card: once per auction, on the user's own graduate, when another franchise is winning
	var s = G.s
	var a = s.auction
	var pid = lot_pid()
	if pid < 0 or a.get("auto_user", false) or a.get("match_used", false):
		return false
	var p = s.players[pid]
	var c = G.uc()
	return int(p.get("academy", -1)) == c.id and a.leader >= 0 and a.leader != c.id and can_buy(c, p) == "" and a.price <= c.purse - reserve(c)


static func use_match():
	var a = G.s.auction
	var other = G.s.clubs[a.leader].short
	a.leader = G.uc().id
	a["match_used"] = true
	a.log.push_front("%s used the academy match card to beat %s" % [G.uc().short, other])


static func resolve_quick():
	# settle the current lot without the user: the highest limit wins at one step above the second highest
	var a = G.s.auction
	var tops = []
	for cid in a.max:
		var k = G.s.clubs[cid]
		var m = min(a.max[cid], k.purse - reserve(k))
		if m >= a.base:
			tops.append([m, cid])
	tops.sort_custom(func(x, y): return x[0] > y[0])
	if tops.is_empty():
		if a.leader == -1:
			close_lot()
			return
	if a.leader != -1 and (tops.is_empty() or tops[0][1] == a.leader):
		close_lot()
		return
	if tops.size() >= 1:
		var win = tops[0][1]
		var second = tops[1][0] if tops.size() >= 2 else a.base
		if a.leader != -1 and a.leader != win:
			second = max(second, a.price)
		var price = a.base
		while price < second and price + inc(price) <= tops[0][0]:
			price += inc(price)
		a.leader = win
		a.price = price
	close_lot()


static func sim_rest(auto_user := false):
	# finish the auction at once; with auto_user the AI also bids for the user's franchise
	var a = G.s.auction
	a["auto_user"] = auto_user
	if a.i >= 0 and a.i < a.lots.size() and not a.done:
		resolve_quick()
	while next_lot():
		resolve_quick()


static func finish():
	# every franchise reaches the minimum squad: cheapest unsold players at the base price
	var s = G.s
	var a = s.auction
	var lg = s.leagues[a.lg]
	for cid in lg.clubs:
		var c = s.clubs[cid]
		var guard = 0
		while c.players.size() < G.SQUAD_MIN and guard < 40:
			guard += 1
			var best = -1
			var best_v = -1
			for pid in s.pool:
				var p = s.players[pid]
				if p.club != -1 or p.get("retired", false) or can_buy(c, p) != "":
					continue
				var v = W.ovr(p)
				if v > best_v:
					best_v = v
					best = pid
			if best == -1:
				break
			var p2 = s.players[best]
			p2.club = cid
			p2["unsold"] = 0
			p2.price = 20000
			p2.years = 1
			c.players.append(best)
			c.purse -= 20000
			s.pool.erase(best)
		if cid == s.user.club:
			G.auto_select(c)
	lg.auction_done = true
	if a.lg == G.uc().lg:
		var mine = a.sold.filter(func(x): return x[1] == s.user.club)
		var spent = 0
		for x in mine:
			spent += x[2]
		G.msg("Auction over", "%d players bought for %s. The squad now has %d players and %s is left in the purse." % [mine.size(), G.money(spent), G.uc().players.size(), G.money(G.uc().purse)], "squad")
		# the most expensive buy in the league makes the news
		var top = null
		for x in a.sold:
			if top == null or x[2] > top[2]:
				top = x
		if top != null:
			G.news("%s goes for %s to %s, the top price at the %s auction" % [G.pfull(s.players[top[0]]), G.money(top[2]), s.clubs[top[1]].name, lg.name])
	s.auction = null
