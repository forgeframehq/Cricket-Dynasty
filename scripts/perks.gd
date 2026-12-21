extends RefCounted
# Club perks paid for by an advert the player CHOOSES to watch (Sudhi 2026-12-21: no forced or full-screen ads;
# "Treatment with World Class Doctor" style names). Never during a live match, every perk has a cooldown,
# at most DAILY_CAP adverts a real day, and the game stays fully winnable without any of them.
# Until an AdMob account exists the advert is a placeholder card (ADS_LIVE false).

const W = preload("res://scripts/world.gd")
const SP = preload("res://scripts/sponsors.gd")
const FT = preload("res://scripts/fitness.gd")
const CW = preload("res://scripts/cw.gd")

const ADS_LIVE = false        # true once the AdMob plugin and ad unit ids are in
const DAILY_CAP = 5           # adverts per real day
const AD_SECONDS = 5          # the placeholder advert's length

# id: [title, what it does, cooldown in game days (0 = once per target), icon]
const PERKS = {
	"doctor": ["Treatment with a World Class Doctor", "Halves an injured player's time out. Once per injury.", 0, "stethoscope"],
	"spa": ["Recovery Spa Day", "One player gets +30 fitness. Every 3 days per player.", 3, "sparkles"],
	"icebath": ["Squad Ice-Bath Session", "The whole squad recovers 15 fitness. Once a week.", 7, "dumbbell"],
	"agent": ["Agent's Phone Call", "One more sponsor offer for an open slot. Once a week.", 7, "handshake"],
	"fanday": ["Fan Day", "A fuller ground and happier fans at the next home game. Every 10 days.", 10, "users"],
	"bonus": ["Sponsor Bonus", "After a win, your sponsors pay a one-off bonus. Once per win.", 0, "wallet"],
	"scout": ["Star Scout Report", "Shows one player's exact potential. Once per player.", 0, "binoculars"],
	"insider": ["Auction Insider", "See which teams plan to bid big on this lot, and how high.", 0, "hammer"],
	"analyst": ["Opposition Analyst", "Their likely XI, best bowlers and danger man before the next match.", 0, "chart-bar"],
	"second": ["Second Opinion", "Ask again after a rejected trade, at fair value. Once per offer.", 0, "repeat"],
	"youth": ["Youth Camp Invite", "One extra academy prospect for the next auction. Once a season.", -1, "graduation-cap"],
	"dinner": ["Owner's Dinner", "A small boost to the owner's confidence. Once a season.", -1, "crown"],
}


static func _st() -> Dictionary:
	var u = G.s.user
	if not u.has("perks"):
		u["perks"] = {"used": {}, "date": "", "n": 0}
	return u.perks


static func _today() -> String:
	return Time.get_date_string_from_system()


static func has_pass() -> bool:
	# the Club Perks Pass (Extras): no advert and no daily limit
	return G.owned("perkpass")


static func left_today() -> int:
	if has_pass():
		return 99
	var st = _st()
	if str(st.date) != _today():
		return DAILY_CAP
	return max(0, DAILY_CAP - int(st.n))


static func why_not(id: String, key := "") -> String:
	# "" when the perk can be used now, else the reason shown under its button
	if G.s == null:
		return "No career loaded"
	if left_today() <= 0:
		return "That's today's %d. More tomorrow." % DAILY_CAP
	var cd = int(PERKS[id][2])
	var k = id + ":" + key
	var used = _st().used
	if cd == -1:
		if int(used.get(k, -1)) == int(G.s.year):
			return "Used this season"
	elif cd == 0:
		if used.has(k):
			return "Already used"
	elif used.has(k):
		var back = int(used[k]) + cd - int(G.s.day)
		if back > 0:
			return "Ready again in %d day%s" % [back, "" if back == 1 else "s"]
	return ""


static func _mark(id: String, key: String):
	var st = _st()
	var cd = int(PERKS[id][2])
	st.used[id + ":" + key] = int(G.s.year) if cd == -1 else int(G.s.day)
	if str(st.date) != _today():
		st.date = _today()
		st.n = 0
	st.n = int(st.n) + 1


static func watch(id: String, key: String, reward: Callable):
	# shows the advert; the reward only comes when it has played to the end
	var w = why_not(id, key)
	if w != "":
		UI.toast(w, UI.AMBER)
		return
	var give = func():
		_mark(id, key)
		reward.call()
		G.save_game()
	if has_pass():
		give.call()
	else:
		_show_ad(PERKS[id][0], give)


static func button(id: String, key: String, reward: Callable, note := "") -> Control:
	# a perk row: icon, name, what it does (or why not now), and a "Watch ad" pill
	var w = why_not(id, key)
	var ok = w == ""
	var p = UI.panel(Color(UI.GOLD, 0.10) if ok else Color(1, 1, 1, 0.04), 12, 14, 8, Color(UI.GOLD, 0.35) if ok else UI.LINE)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h = UI.hb(10)
	h.add_child(UI.icon(PERKS[id][3], 22, UI.GOLD if ok else UI.DIM))
	var v = UI.vb(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.lbl_fill(PERKS[id][0], 17, UI.TEXT if ok else UI.MUTED, "semi"))
	var sub = UI.wrap(note if (ok and note != "") else (PERKS[id][1] if ok else w), 14, UI.MUTED if ok else UI.DIM)
	v.add_child(sub)
	h.add_child(v)
	var pill = UI.panel(UI.GOLD if ok else Color(1, 1, 1, 0.06), 18, 12, 4)
	var ph = UI.hb(4)
	ph.add_child(UI.icon("play", 14, UI.on_color(UI.GOLD) if ok else UI.DIM))
	ph.add_child(UI.lbl("USE" if has_pass() else "WATCH AD", 13, UI.on_color(UI.GOLD) if ok else UI.DIM, "xbold"))
	pill.add_child(ph)
	pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pill)
	p.add_child(h)
	UI.tap(p, func(): watch(id, key, reward), true)
	return p


static func pass_card() -> Control:
	# the upsell: skip every advert for good
	var p = UI.panel(Color(UI.GOLD, 0.18), 12, 14, 8, UI.GOLD)
	var h = UI.hb(10)
	h.add_child(UI.icon("sparkles", 24, UI.GOLD))
	var v = UI.vb(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UI.lbl_fill("Club Perks Pass: skip every advert", 17, UI.GOLD, "xbold"))
	v.add_child(UI.lbl_fill("All 12 perks instantly, no daily limit, forever. One payment.", 14, UI.TEXT))
	h.add_child(v)
	h.add_child(UI.chip("SEE DEAL", UI.GOLD, UI.on_color(UI.GOLD), 13))
	p.add_child(h)
	UI.tap(p, func():
		UI.close_sheet()
		UI.main.open("extras"), true)
	return p


static func _show_ad(title: String, done: Callable):
	# placeholder advert until AdMob is in: a full-screen card with a countdown. Closing early gives nothing.
	var main = UI.main
	if main == null:
		return
	var root_c = Control.new()
	root_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg = ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.06, 0.96)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_c.add_child(bg)
	var cc = CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_c.add_child(cc)
	var v = UI.vb(14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	cc.add_child(v)
	var tag = UI.lbl("ADVERT" if ADS_LIVE else "ADVERT (TEST: A REAL AD PLAYS HERE)", 16, UI.DIM, "xbold")
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tag)
	var t = UI.lbl(title, 30, UI.GOLD, "xbold")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var cnt = UI.lbl("Reward in %d" % AD_SECONDS, 22, UI.TEXT, "semi")
	cnt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cnt)
	var row = UI.hb(12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.set_meta("ad_open", true)
	var close = func():
		if UI.has_meta("ad_open"):
			UI.remove_meta("ad_open")
		if is_instance_valid(root_c):
			root_c.queue_free()
	row.add_child(UI.btn("Close (no reward)", close, "ghost", "", 52))
	var collect = UI.btn("Collect reward", func():
		close.call()
		done.call(), "gold", "check", 52)
	collect.visible = false
	row.add_child(collect)
	v.add_child(row)
	var up = UI.lbl("No adverts ever with the Club Perks Pass (Extras)", 15, UI.GOLD, "semi")
	up.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(up)
	main.overlay.add_child(root_c)
	var left = [AD_SECONDS]
	var tick = func(): pass
	tick = func():
		if not is_instance_valid(root_c):
			return
		left[0] -= 1
		if left[0] <= 0:
			cnt.text = "Thanks for watching"
			collect.visible = true
		else:
			cnt.text = "Reward in %d" % left[0]
			main.get_tree().create_timer(1.0).timeout.connect(tick)
	main.get_tree().create_timer(1.0).timeout.connect(tick)


# ---- the rewards --------------------------------------------------------------------------------------------

static func doctor(pid: int):
	var p = G.s.players[pid]
	p.inj = int(ceil(int(p.inj) / 2.0))
	UI.toast("%s: back in %d day%s" % [G.pfull(p), p.inj, "" if p.inj == 1 else "s"], UI.GREEN)


static func spa(pid: int):
	var p = G.s.players[pid]
	p["fresh"] = minf(100.0, FT.fresh(p) + 30.0)
	UI.toast("%s: fitness %d" % [G.pfull(p), int(p.fresh)], UI.GREEN)


static func icebath():
	for pid in G.uc().players:
		var p = G.s.players[pid]
		p["fresh"] = minf(100.0, FT.fresh(p) + 15.0)
	UI.toast("The squad feels fresher", UI.GREEN)


static func agent():
	var c = G.uc()
	var lg = G.ul()
	SP.refresh_offers(c, lg)
	var open = SP.open_slots(c)
	if open.is_empty():
		UI.toast("Every sponsor slot is already filled", UI.AMBER)
		return
	var slot = open[0]
	var have = c.sp_offers.get(slot, []).map(func(o): return str(o.brand))
	var extra = SP.offers(c, lg, slot, int(G.s.day) * 977 + 13).filter(func(o): return not str(o.brand) in have)
	if extra.is_empty():
		UI.toast("No new brands are calling right now", UI.AMBER)
		return
	var best = extra[0]
	for o in extra:
		if int(o.per_year) > int(best.per_year):
			best = o
	best = best.duplicate()
	best.per_year = int(G.nice(int(best.per_year) * 1.1))
	c.sp_offers[slot].append(best)
	G.msg("New sponsor offer: %s" % best.brand, "Your agent found %s for the %s slot: %s a year for %d year%s." % [best.brand, slot, G.money(best.per_year), best.years, "" if int(best.years) == 1 else "s"], "owner", "sponsors")
	UI.toast("%s offers %s a year" % [best.brand, G.money(best.per_year)], UI.GREEN)


static func fanday():
	G.uc()["fan_day"] = true
	UI.toast("Fan Day set for the next home game", UI.GREEN)


static func last_win() -> Dictionary:
	# the user's most recent result if it was a win in the last 3 days, else {}
	var c = G.uc()
	var best = {}
	for f in G.s.fixtures:
		if f.get("played", false) and (int(f.h) == c.id or int(f.a) == c.id) and int(f.get("day", -99)) >= int(G.s.day) - 3:
			if best.is_empty() or int(f.day) > int(best.day):
				best = f
	if best.is_empty() or not CW.won(best, c.id):
		return {}
	return best


static func bonus(f: Dictionary):
	var c = G.uc()
	var x = int(G.nice(max(10000.0, SP.season_value(c, G.ul()) * 0.03)))
	c.balance += x
	G._fin(c, "income", "Sponsor bonus", x)
	UI.toast("Sponsors paid a %s bonus" % G.money(x), UI.GREEN)


static func scout(pid: int):
	var u = G.s.user
	if not u.has("know"):
		u["know"] = {}
	u.know[pid] = 1.0
	UI.toast("Full report on %s" % G.pfull(G.s.players[pid]), UI.GREEN)


static func youth():
	var c = G.uc()
	var lg = G.ul()
	var r = G.rng
	var role = W.SQUAD_PLAN[r.randi() % W.SQUAD_PLAN.size()]
	var p = W.make_player(r, G.s.next_pid, role[0], lg.country, 46 + c.fac.academy * 3 + r.randfn(0, 5), G.s.year, role[1])
	p.born = G.s.year - r.randi_range(17, 19)
	p.pot = clampi(W.ovr(p) + r.randi_range(10, 18 + c.fac.academy * 3), 0, 92)
	p["academy"] = c.id
	G.s.players[p.id] = p
	G.s.next_pid += 1
	p.club = -1
	G.s.pool.append(p.id)
	G.msg("Youth camp find: %s" % G.pfull(p), "The camp turned up %s, %d, a %s: overall %d, potential up to %d. He goes into the auction pool at the lowest base price, and only you know his real ratings." % [G.pfull(p), G.age(p), W.ROLE_NAMES[p.role].to_lower(), W.ovr(p), p.pot], "squad", p.id)
	UI.toast("New prospect: %s" % G.pfull(p), UI.GREEN)


static func dinner():
	var u = G.s.user
	u.conf = minf(100.0, float(u.conf) + 4.0)
	G.conf_log("Owner's dinner")
	UI.toast("The owner enjoyed the evening (+4 confidence)", UI.GREEN)


static func analyst(f: Dictionary):
	# a sheet: their likely XI with ratings, best bowlers, and the danger man
	var cid = CW.opp(f, G.s.user.club)
	var c = G.s.clubs[cid]
	var pk = G.pick_xi(c)
	var xi: Array = pk.xi
	var build = func(v: VBoxContainer):
		v.add_child(UI.wrap("%s, %s. Their likely eleven in batting order:" % [c.name, G.short_date(f.day)], 18, UI.MUTED))
		var danger = -1
		var bowlers = []
		for pid in xi:
			var p = G.s.players[pid]
			var row = UI.hb(10)
			row.add_child(UI.lbl_fill("%s  ·  %s" % [G.pfull(p), W.ROLE_NAMES[p.role]], 17, UI.TEXT, "semi"))
			row.add_child(UI.lbl(str(W.ovr(p)), 18, UI.GOLD, "xbold"))
			v.add_child(row)
			if danger == -1 or W.ovr(p) > W.ovr(G.s.players[danger]):
				danger = pid
			if p.role in ["BOWL", "AR"]:
				bowlers.append(pid)
		bowlers.sort_custom(func(a, b): return W.ovr(G.s.players[a]) > W.ovr(G.s.players[b]))
		v.add_child(UI.sp(0, 6))
		v.add_child(UI.caps("Best bowlers", 16, UI.GOLD))
		for pid in bowlers.slice(0, 3):
			var p = G.s.players[pid]
			v.add_child(UI.lbl("%s  ·  %s  ·  %d" % [G.pfull(p), str(p.style), W.ovr(p)], 17, UI.TEXT))
		if danger >= 0:
			v.add_child(UI.sp(0, 6))
			v.add_child(UI.caps("Danger man", 16, UI.GOLD))
			var d = G.s.players[danger]
			v.add_child(UI.wrap("%s (%d). Plan your bowling and field for him." % [G.pfull(d), W.ovr(d)], 17, UI.TEXT))
	UI.sheet("Opposition Analyst", build)


static func insider_sheet():
	# who is ready to go high on the current lot, from the auction's own bidding limits
	var a = G.s.auction
	if a == null:
		return
	var rows = []
	for k in a.get("max", {}):
		var cid = int(k)
		if cid == G.s.user.club:
			continue
		rows.append([cid, int(a.max[k])])
	rows.sort_custom(func(x, y): return x[1] > y[1])
	var build = func(v: VBoxContainer):
		if rows.is_empty() or rows[0][1] <= 0:
			v.add_child(UI.wrap("Nobody else is keen on this player. A bid at the base price could win him.", 18, UI.TEXT))
			return
		v.add_child(UI.wrap("The most each team is ready to pay for this player:", 18, UI.MUTED))
		for x in rows.slice(0, 5):
			if x[1] <= 0:
				continue
			var row = UI.hb(10)
			row.add_child(UI.badge(G.s.clubs[x[0]], 30))
			row.add_child(UI.lbl_fill(G.s.clubs[x[0]].name, 18, UI.TEXT, "semi"))
			row.add_child(UI.lbl(G.money(x[1]), 18, UI.GOLD, "xbold"))
			v.add_child(row)
	UI.sheet("Auction Insider", build)


static func open_sheet():
	# every perk in one place (Club menu > Club Perks), with the ones that need a target listed per player
	var build = func(v: VBoxContainer):
		_fill_sheet(v)
	UI.sheet("Club Perks", build)


static func _again(cb: Callable) -> Callable:
	# use the perk, then reopen the perks sheet so it shows the new state
	return func():
		cb.call()
		open_sheet()


static func _fill_sheet(v: VBoxContainer):
	var c = G.uc()
	if has_pass():
		v.add_child(UI.wrap("Club Perks Pass: every perk works straight away, no adverts.", 16, UI.GREEN))
	else:
		v.add_child(UI.wrap("Optional: watch a short advert for a club perk. %d left today. Never during a match, and you can win everything without them." % left_today(), 16, UI.MUTED))
		v.add_child(pass_card())
	var inj = c.players.filter(func(pid): return int(G.s.players[pid].inj) > 0)
	for pid in inj.slice(0, 4):
		var id = pid
		var p = G.s.players[pid]
		v.add_child(button("doctor", str(pid), _again(func(): doctor(id)), "%s: out for %d days" % [G.pfull(p), p.inj]))
	var tired = c.players.filter(func(pid): return FT.fresh(G.s.players[pid]) < 70.0 and int(G.s.players[pid].inj) <= 0)
	tired.sort_custom(func(a, b): return FT.fresh(G.s.players[a]) < FT.fresh(G.s.players[b]))
	for pid in tired.slice(0, 3):
		var id = pid
		var p = G.s.players[pid]
		v.add_child(button("spa", str(pid), _again(func(): spa(id)), "%s: fitness %d" % [G.pfull(p), int(FT.fresh(p))]))
	v.add_child(button("icebath", "", _again(icebath)))
	if not SP.open_slots(c).is_empty():
		v.add_child(button("agent", "", _again(agent)))
	var f = G.next_user_fixture()
	if f != null and int(f.h) == c.id and not c.get("fan_day", false):
		v.add_child(button("fanday", "", _again(fanday), "Next home game: v %s, %s" % [G.s.clubs[f.a].name, G.short_date(f.day)]))
	var lw = last_win()
	if not lw.is_empty():
		var fx = lw
		v.add_child(button("bonus", str(lw.get("id", lw.day)), _again(func(): bonus(fx))))
	if f != null:
		var fx2 = f
		var ak = str(f.get("id", f.day))
		if why_not("analyst", ak) == "Already used":
			v.add_child(UI.btn("See the analyst's report", func(): analyst(fx2), "secondary", "chart-bar", 50))
		else:
			v.add_child(button("analyst", ak, func(): analyst(fx2), "Next: v %s, %s" % [G.s.clubs[CW.opp(f, c.id)].name, G.short_date(f.day)]))
	v.add_child(button("youth", "", _again(youth)))
	v.add_child(button("dinner", "", _again(dinner)))
	v.add_child(UI.wrap("Also: Star Scout Report on any other team's player page, Auction Insider during a live lot, Second Opinion after a rejected trade.", 14, UI.DIM))
