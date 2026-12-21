extends RefCounted
# Mid-season trade window (Sudhi, 2026-12-19). Open from the league's first match to the halfway round.
# Trades are with franchises of your own league: players for players, with money from the auction purse
# to balance it. The receiving side takes over the player's salary, so purses move by the salary difference.
# A franchise says yes when what it gets is worth more than what it gives, keeps its best two unless overpaid,
# and never breaks its squad size or overseas limits.

const SN = preload("res://scripts/season.gd")
const W = preload("res://scripts/world.gd")


static func window(lg: Dictionary) -> Array:
	var n = lg.clubs.size()
	var rounds = (n - 1 + n % 2) * 2
	var start = SN.cal_day(lg, "start")
	return [start, start + (rounds / 2) * int(SN.cal(lg).gap)]


static func is_open() -> bool:
	var s = G.s
	if s.user.sacked or s.auction != null:
		return false
	var w = window(G.ul())
	return s.day >= w[0] and s.day <= w[1]


static func status_line() -> String:
	var w = window(G.ul())
	var d = G.s.day
	if is_open():
		return "Open until %s" % G.short_date(w[1])
	if d < w[0]:
		return "Opens %s" % G.short_date(w[0])
	return "Closed for this season"


static func untouchable(c: Dictionary) -> Array:
	var ids = c.players.duplicate()
	ids.sort_custom(func(a, b): return W.ovr(G.s.players[a]) > W.ovr(G.s.players[b]))
	return ids.slice(0, 2)


static func worth(p: Dictionary, lg: Dictionary) -> float:
	# what a player is worth in a trade: value now, a bit more for form
	return G.value(p, lg) * (0.9 + p.form / 250.0)


static func evaluate(other: Dictionary, give: Array, want: Array, cash: int, fair := false) -> Array:
	# fair: the Second Opinion perk, they take fair value (no premium, a smaller one for their best two)
	# -> [ok, reason]. give: the user's players; want: theirs; cash: money from the user's purse (negative: they pay)
	var s = G.s
	var me = G.uc()
	var lg = G.ul()
	if not is_open():
		return [false, "The trade window is closed. " + status_line() + "."]
	if give.is_empty() and want.is_empty():
		return [false, "Pick a player to ask for, or one to offer."]
	if me.players.size() - give.size() + want.size() < G.SQUAD_MIN:
		return [false, "Your squad would drop below %d players." % G.SQUAD_MIN]
	if me.players.size() - give.size() + want.size() > G.SQUAD_MAX:
		return [false, "Your squad would go over %d players." % G.SQUAD_MAX]
	if other.players.size() + give.size() - want.size() < G.SQUAD_MIN:
		return [false, "%s can't go below %d players." % [other.name, G.SQUAD_MIN]]
	if other.players.size() + give.size() - want.size() > G.SQUAD_MAX:
		return [false, "%s have no room: their squad would go over %d." % [other.name, G.SQUAD_MAX]]
	var os_me = _os(me, lg) - _os_of(give, lg) + _os_of(want, lg)
	if os_me > lg.overseas_squad:
		return [false, "You would have %d overseas players (limit %d)." % [os_me, lg.overseas_squad]]
	var os_them = _os(other, lg) - _os_of(want, lg) + _os_of(give, lg)
	if os_them > lg.overseas_squad:
		return [false, "%s would have too many overseas players." % other.name]
	var sal_in = 0
	var sal_out = 0
	for pid in want:
		sal_in += s.players[pid].price
		if s.players[pid].inj > 0:
			return [false, "%s is injured: no trades for injured players." % G.pname(s.players[pid])]
	for pid in give:
		sal_out += s.players[pid].price
	if me.purse - sal_in + sal_out - cash < 0:
		return [false, "Not enough in your purse (%s)." % G.money(me.purse)]
	if other.purse - sal_out + sal_in + cash < 0:
		return [false, "%s don't have the purse for this." % other.name]
	var v_get = 0.0
	var v_give = 0.0
	var star = false
	var keep = untouchable(other)
	for pid in want:
		v_get += worth(s.players[pid], lg)
		if pid in keep:
			star = true
	for pid in give:
		v_give += worth(s.players[pid], lg) * 0.92      # they value what they don't know less
	var premium = 1.0 if G.owned("wheeler") else 1.1
	premium -= (G.coach("man") - 5) * 0.01
	if star:
		premium *= 1.5
	if fair:
		premium = 1.2 if star else 1.0
	var offer = v_give + cash
	var need = v_get * premium
	if offer >= need:
		return [true, "%s would accept." % other.name]
	var short = need - offer
	if star and offer >= v_get * premium / 1.5:
		return [false, "%s won't part with one of their two best players unless you overpay (about %s more)." % [other.name, G.money(short)]]
	return [false, "%s want more: about %s more in players or money." % [other.name, G.money(short)]]


static func _os(c: Dictionary, lg: Dictionary) -> int:
	return _os_of(c.players, lg)


static func _os_of(ids: Array, lg: Dictionary) -> int:
	var n = 0
	for pid in ids:
		if W.overseas(G.s.players[pid], lg):
			n += 1
	return n


static func make(other: Dictionary, give: Array, want: Array, cash: int):
	var s = G.s
	var me = G.uc()
	var sal_in = 0
	var sal_out = 0
	for pid in want:
		var p = s.players[pid]
		sal_in += p.price
		other.players.erase(pid)
		me.players.append(pid)
		p.club = me.id
		p["since"] = s.year
	for pid in give:
		var p = s.players[pid]
		sal_out += p.price
		me.players.erase(pid)
		other.players.append(pid)
		p.club = other.id
		p["since"] = s.year
	me.purse += sal_out - sal_in - cash
	other.purse += sal_in - sal_out + cash
	var a = ", ".join(want.map(func(x): return G.pfull(s.players[x])))
	var b = ", ".join(give.map(func(x): return G.pfull(s.players[x])))
	var txt = ""
	if a != "":
		txt = "%s from %s to %s" % [a, other.name, me.name]
		if b != "":
			txt += "; %s the other way" % b
	else:
		txt = "%s from %s to %s" % [b, me.name, other.name]
	G.paper_trade(me, other, want, give)
	G.msg("Trade done", txt + ("." if cash == 0 else (". %s %s." % [G.money(absi(cash)), "paid" if cash > 0 else "received"])), "squad", null, false)
	G.fix_selection(me)
	G.auto_select(other)
	var hist = s.get("trades", [])
	hist.append({"day": s.day, "with": other.id, "give": give.duplicate(), "want": want.duplicate(), "cash": cash})
	s["trades"] = hist
