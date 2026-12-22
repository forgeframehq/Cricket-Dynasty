extends "res://scripts/screens/screen.gd"
const FITBAR = preload("res://scripts/widgets/fitbar.gd")
# Squad: the whole squad by role, the playing XI (batting order, keeper, reserves), and the medical room.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const MN = preload("res://scripts/mn.gd")
const PK = preload("res://scripts/perks.gd")

var tab := 1           # internal ids: 0 squad, 1 XI, 2 batting plan, 3 bowling plan, 4 medical
const TABS = [[1, "Playing XI"], [0, "Squad"], [2, "Batting"], [3, "Bowling"], [5, "Fielding"], [4, "Medical"]]
const FLD = preload("res://scripts/field.gd")
const FE = preload("res://scripts/screens/field_edit.gd")
var sort_k := 0
var sort_up := false
var pick_out := -1      # XI player chosen to be replaced


func build():
	tab = int(args.get("tab", tab))
	var shown = TABS.map(func(t): return t[0]).find(tab)
	var right = UI.seg(TABS.map(func(t): return t[1]), max(0, shown), func(i):
		args["tab"] = TABS[i][0]
		tab = TABS[i][0]
		pick_out = -1
		refresh(), 16, 7)
	right.custom_minimum_size = Vector2(520, 0)
	body.add_child(UI.clubbar(right))
	match tab:
		0: _squad()
		1: _xi()
		2: _batting()
		3: _bowling()
		4: _medical()
		5: _fielding()


func _squad():
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	var h = panes()
	var lp = pane(0, 4)
	h.add_child(lp[0])
	var v = lp[1]
	var nos = c.players.filter(func(pid): return G.is_overseas(s.players[pid], c)).size()
	var top = UI.hb(8)
	top.add_child(UI.lbl("%d / %d players" % [c.players.size(), G.SQUAD_MAX], 22, UI.TEXT, "xbold"))
	top.add_child(UI.sp())
	top.add_child(UI.seg(["Role", "Overall", "Age", "Salary"], sort_k, func(i):
		sort_k = i
		refresh(), 15, 4))
	var od = UI.panel(Color(1, 1, 1, 0.06), 10, 10, 4)
	od.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	od.add_child(UI.lbl("▲" if sort_up else "▼", 18, UI.TEXT, "xbold"))
	UI.tap(od, func():
		sort_up = not sort_up
		refresh(), true)
	top.add_child(od)
	v.add_child(top)
	v.add_child(CW.ledger_head([["XI", 40, HORIZONTAL_ALIGNMENT_CENTER], ["Fitness", 64, HORIZONTAL_ALIGNMENT_CENTER], ["Salary", 92], ["Years", 56]]))
	var ps = c.players.map(func(pid): return s.players[pid])
	match sort_k:
		0: ps.sort_custom(func(a, b):
			var ra = W.role_sort(a)
			var rb = W.role_sort(b)
			return ra < rb if ra != rb else W.ovr(a) > W.ovr(b))
		1: ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
		2: ps.sort_custom(func(a, b): return G.age(a) < G.age(b))
		3: ps.sort_custom(func(a, b): return a.price > b.price)
	if sort_up:
		ps.reverse()
	for p in ps:
		var inxi = UI.icon("check", 22, UI.GREEN) if p.id in c.get("xi", []) else Control.new()
		var extra = [[inxi, 40, HORIZONTAL_ALIGNMENT_CENTER], [FITBAR.new().setup(p, 48), 64, HORIZONTAL_ALIGNMENT_CENTER], [G.money(p.price), 92], [str(p.years), 56]]
		var id = p.id
		v.add_child(CW.prow(p, func(): CW.open_player(id), extra))
	# limits and balance of the squad
	var rp = pane(280, 6)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(UI.caps("Squad rules", 15, UI.accent))
	r.add_child(UI.kv("Players", "%d / %d" % [c.players.size(), G.SQUAD_MAX], UI.TEXT if c.players.size() >= G.SQUAD_MIN else UI.RED, 17))
	r.add_child(UI.kv("Overseas slots taken", "%d / %d" % [nos, lg.overseas_squad], UI.TEXT, 17))
	r.add_child(UI.kv("Overseas in the XI", "max %d" % lg.overseas_xi, UI.TEXT, 17))
	r.add_child(UI.divider())
	r.add_child(UI.caps("Balance", 15, UI.accent))
	var counts = {}
	var names = []
	for p in ps:
		var rl = W.role_long(p)
		if not counts.has(rl):
			names.append(rl)
		counts[rl] = counts.get(rl, 0) + 1
	names.sort_custom(func(a, b): return ["Opener", "Top-order batter", "Finisher", "Batter", "Wicket-keeper", "Pace all-rounder", "Spin all-rounder", "Pace bowler", "Spin bowler"].find(a) < ["Opener", "Top-order batter", "Finisher", "Batter", "Wicket-keeper", "Pace all-rounder", "Spin all-rounder", "Pace bowler", "Spin bowler"].find(b))
	for rl in names:
		r.add_child(UI.kv(rl + ("s" if counts[rl] != 1 else ""), str(counts[rl]), UI.TEXT, 17))
	r.add_child(UI.divider())
	var wages = 0
	for p in ps:
		wages += p.price
	r.add_child(UI.kv("Salaries", G.money(wages), UI.TEXT, 17))
	r.add_child(UI.kv("Purse left", G.money(c.purse), UI.GREEN, 17))


func _xi():
	# the eleven in batting order on one page, no scrolling (Sudhi): compact one-line rows sized to the screen.
	# Tap a player, then another in the XI to swap batting places, or one on the right to bring him in.
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	if c.get("xi", []).size() == 11:
		G.fix_selection(c)
	else:
		G.auto_select(c)
	var h = panes()
	var lp = _box(0)
	h.add_child(lp[0])
	var v = lp[1]
	var os_xi = c.xi.filter(func(pid): return G.is_overseas(s.players[pid], c)).size()
	var os_sq = c.players.filter(func(pid): return G.is_overseas(s.players[pid], c)).size()
	var top = UI.hb(10)
	top.add_child(UI.caps("Batting order", 15, UI.accent))
	top.add_child(UI.sp())
	top.add_child(UI.lbl("Overseas in XI %d / %d" % [os_xi, lg.overseas_xi], 16, UI.RED if os_xi > lg.overseas_xi else UI.TEXT, "semi"))
	top.add_child(UI.lbl("·  Squad %d / %d  ·  Overseas %d / %d" % [c.players.size(), G.SQUAD_MAX, os_sq, lg.overseas_squad], 16, UI.MUTED, "semi"))
	var auto = UI.chip("AUTO PICK", Color(1, 1, 1, 0.06), UI.TEXT, 14)
	UI.tap(auto, func():
		G.auto_select(c)
		pick_out = -1
		refresh(), true)
	top.add_child(auto)
	v.add_child(top)
	var warn = G.check_selection(c)
	if not warn.is_empty():
		v.add_child(UI.fit(UI.lbl("  ".join(warn), 14, UI.AMBER), 0.7))
	# row height from the room there is: eleven rows always fit
	var room = 470.0
	if UI.main != null and UI.main.holder != null and UI.main.holder.size.y > 100:
		room = UI.main.holder.size.y - 96 - (22 if not warn.is_empty() else 0)
	var rh = clampf(room / 11.0 - 3, 30, 40)     # least height; the rows then share whatever room there is
	for i in c.xi.size():
		var pid = c.xi[i]
		var p = s.players[pid]
		var idx = i
		var id = pid
		var ln = _line(p, rh, "%d" % (i + 1), pid == c.wk, pid == pick_out, func():
			if pick_out >= 0 and pick_out != id and pick_out in c.xi:
				var j = c.xi.find(pick_out)
				c.xi[j] = id
				c.xi[idx] = pick_out
				pick_out = -1
			else:
				pick_out = -1 if pick_out == id else id
			refresh())
		ln.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(ln)
	# the XI at a glance, then reserves and bench
	var rp = pane(440, 2)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(_balance(c))
	r.add_child(UI.sp(0, 6))
	if pick_out >= 0:
		var po = s.players[pick_out]
		r.add_child(UI.wrap("%s chosen. Tap another player in the XI to swap batting places, or one below to bring him in." % G.pname(po), 15, UI.accent))
		if pick_out in c.xi and pick_out != c.wk and W.can_keep(po):
			r.add_child(UI.btn("Make %s the keeper" % G.pname(po), func():
				c.wk = pick_out
				pick_out = -1
				refresh(), "secondary", "", 46))
	else:
		r.add_child(UI.wrap("Tap a player in the XI to move him or swap him out. Tap a bench player to name him a reserve.", 15, UI.DIM))
	r.add_child(UI.caps("Reserves (up to 5)", 15, UI.accent))
	for pid in c.subs:
		var id = pid
		r.add_child(_line(s.players[pid], 44, "", false, false, func(): _bench_tap(id)))
	r.add_child(UI.sp(0, 4))
	r.add_child(UI.caps("Bench", 15, UI.MUTED))
	var bench = c.players.filter(func(pid): return not pid in c.xi and not pid in c.subs)
	bench.sort_custom(func(a, b): return W.ovr(s.players[a]) > W.ovr(s.players[b]))
	for pid in bench:
		var id = pid
		r.add_child(_line(s.players[pid], 44, "", false, false, func(): _bench_tap(id)))


func _balance(c: Dictionary) -> Control:
	# the XI at a glance: batting, bowling and fielding strength, bowling options and overs covered
	var s = G.s
	var v = UI.vb(6)
	v.add_child(UI.caps("XI balance", 15, UI.accent))
	var xi = c.xi.map(func(pid): return s.players[pid])
	var bowl = xi.filter(func(p): return p.role == "BOWL" or p.role == "AR")
	var spin = bowl.filter(func(p): return W.is_spin(p)).size()
	var avg = func(list: Array, g: int) -> Vector2:
		var t = Vector2.ZERO
		for p in list:
			t += MN.group_avg(p, g)
		return t / max(1, list.size())
	var bats = xi.slice(0, 7)
	var best_bowl = bowl.duplicate()
	best_bowl.sort_custom(func(a, b): return MN.group_avg(a, 1).x > MN.group_avg(b, 1).x)
	for row in [["Batting (top 7)", avg.call(bats, 0)], ["Bowling (best 5)", avg.call(best_bowl.slice(0, 5), 1)], ["Fielding", avg.call(xi, 2)]]:
		var hh = UI.hb(10)
		hh.add_child(UI.lbl_fill(row[0], 17, UI.MUTED, "semi"))
		hh.add_child(MN.gbar(row[1], 120))
		v.add_child(hh)
	var overs = mini(20, bowl.size() * 4)
	v.add_child(UI.kv("Bowling options", "%d  (%d pace, %d spin)" % [bowl.size(), bowl.size() - spin, spin], UI.TEXT, 17))
	v.add_child(UI.kv("Overs covered", "%d of 20" % overs, UI.GREEN if overs >= 20 else UI.RED, 17))
	return v


func _box(w := 0.0) -> Array:
	# a card like pane() but without scrolling: for pages that are made to fit
	var p = UI.panel(Color(1, 1, 1, 0.045), 18, 18, 10)
	var v = UI.vb(3)
	p.add_child(v)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if w > 0:
		p.custom_minimum_size = Vector2(w, 0)
	else:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return [p, v]


func _line(p: Dictionary, rh: float, num: String, keeper: bool, on: bool, cb: Callable) -> Control:
	# one compact line: number, flag, name with role in small text, role tag, keeper gloves, rating
	var r = UI.upright(UI.panel((Color("fff1bf") if UI.light else Color(UI.accent, 0.22)) if on else (UI.CARD if UI.light else Color(1, 1, 1, 0.03)), 6, 10, 0, UI.accent if on else UI.LINE))
	r.custom_minimum_size = Vector2(0, rh)
	var h = UI.hb(10)
	if num != "":
		var nl = UI.lbl(num, 17, UI.DIM, "xbold")
		nl.custom_minimum_size = Vector2(24, 0)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(nl)
	var fl = UI.flag(p.nat, 26)
	fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(fl)
	var nm = UI.lbl("%s %s" % [p.fn, p.ln], 19 if rh >= 36 else 17, UI.TEXT, "semi")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_stretch_ratio = 1.4
	UI.fit(nm, 0.6, ("%s. %s" % [p.fn.left(1), p.ln]) if p.fn != "" else "")
	h.add_child(nm)
	# the bench (no number) is narrow: name in full and age; the XI also gets the role written out
	var sub = W.role_long(p) if p.inj <= 0 else "Injured, %d days" % p.inj
	if num == "":
		sub = "Injured" if p.inj > 0 else ""
	var sl = UI.lbl(("%d · %s" % [G.age(p), sub]) if sub != "" else "%d" % G.age(p), 14, UI.RED if p.inj > 0 else UI.MUTED)
	if num != "":
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(sl, 0.7)
	h.add_child(sl)
	h.add_child(CW.cell(UI.lbl(W.role_label(p), 16, MN.role_ink(p), "xbold"), 50, HORIZONTAL_ALIGNMENT_LEFT))
	if num != "":
		h.add_child(CW.cell(UI.chip("Keeper", Color(UI.GOLD, 0.18), UI.GOLD, 12) if keeper else Control.new(), 64, HORIZONTAL_ALIGNMENT_CENTER))
	h.add_child(CW.cell(FITBAR.new().setup(p, 46 if num == "" else 56), 60 if num != "" else 50, HORIZONTAL_ALIGNMENT_CENTER))
	h.add_child(CW.cell(CW.ovr_chip(p, 16), 54, HORIZONTAL_ALIGNMENT_CENTER))
	r.add_child(h)
	UI.tap(r, cb)
	return r


func _bench_tap(pid: int):
	var c = G.uc()
	var p = G.s.players[pid]
	if pick_out >= 0:
		if not G.available(p):
			UI.toast("%s is injured" % G.pname(p), UI.RED)
			return
		var i = c.xi.find(pick_out)
		c.xi[i] = pid
		if pid in c.subs:
			c.subs[c.subs.find(pid)] = pick_out
		if c.wk == pick_out:
			# the gloves go to a wicket-keeper in the XI, else whoever keeps best
			var best = c.xi[0]
			for q in c.xi:
				var qa = G.s.players[q]
				var qb = G.s.players[best]
				if (qa.role == "WK" and qb.role != "WK") or (qa.role == qb.role and qa.a.kp > qb.a.kp):
					best = q
			c.wk = best
		pick_out = -1
	elif pid in c.subs:
		c.subs.erase(pid)
	elif c.subs.size() < 5:
		c.subs.append(pid)
	else:
		UI.toast("Five reserves already: tap one to take him off the list", UI.AMBER)
	refresh()


func _medical():
	var s = G.s
	var c = G.uc()
	var h = panes()
	var lp = pane(0, 4)
	h.add_child(lp[0])
	var v = lp[1]
	var inj = c.players.map(func(pid): return s.players[pid]).filter(func(p): return p.inj > 0)
	v.add_child(UI.caps("Injured", 15, UI.accent))
	if inj.is_empty():
		v.add_child(UI.lbl("Everyone is fit.", 19, UI.GREEN))
	for p in inj:
		v.add_child(CW.prow(p, func(): CW.open_player(p.id), ["back in %d days" % p.inj]))
	var rp = pane(360, 6)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(UI.caps("Medical centre", 15, UI.accent))
	r.add_child(UI.kv("Level", str(c.fac.medical), UI.TEXT, 18))
	r.add_child(UI.wrap(G.fac_effect("medical", c.fac.medical), 16, UI.MUTED))
	r.add_child(UI.btn("Facilities", func(): UI.main.root("club"), "secondary", "", 48))
	# club perks (opt-in adverts)
	r.add_child(UI.sp(0, 6))
	r.add_child(UI.caps("Club perks", 15, UI.accent))
	for p in inj.slice(0, 3):
		var id = int(p.id)
		r.add_child(PK.button("doctor", str(id), func():
			PK.doctor(id)
			refresh(), "%s: out %d days" % [G.pname(p), p.inj]))
	r.add_child(PK.button("icebath", "", func():
		PK.icebath()
		refresh()))


# ---------------------------------------------------------------- plans used whenever your side plays on automatic

const PH = [["pp", "Powerplay", "Overs 1-6, two fielders out"], ["mid", "Middle overs", "Overs 7-15"], ["death", "Death overs", "Overs 16-20"]]


static func tac_of(c: Dictionary) -> Dictionary:
	if not c.has("tac"):
		c["tac"] = {"bat": {"pp": -1, "mid": -1, "death": -1, "behind": true}, "bowl": {"pp": [], "mid": [], "death": []}, "field": {"pp": -1, "mid": -1, "death": -1}}
	return c.tac


func _batting():
	var c = G.uc()
	var t = tac_of(c)
	var h = panes()
	var lp = pane(0, 10)
	h.add_child(lp[0])
	var v = lp[1]
	v.add_child(UI.wrap("How your batters go about it in each phase. Used whenever you sim or leave a batter on automatic in a live match; you can still change anything at an over break.", 16, UI.MUTED))
	for ph in PH:
		var k = ph[0]
		var row = UI.vb(3)
		var hd = UI.hb(8)
		hd.add_child(UI.lbl(ph[1], 20, UI.TEXT, "semi"))
		hd.add_child(UI.lbl(ph[2], 14, UI.DIM))
		row.add_child(hd)
		row.add_child(UI.seg(["Auto", "Defend", "Rotate", "Balanced", "Attack", "All-out"], int(t.bat[k]) + 1, func(i):
			t.bat[k] = i - 1
			refresh(), 15, 6))
		v.add_child(row)
	var bh = UI.hb(10)
	bh.add_child(UI.wrap("Behind the rate in a chase: send in the biggest hitter next", 18, UI.TEXT))
	bh.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(UI.seg(["Off", "On"], 1 if t.bat.get("behind", true) else 0, func(i):
		t.bat.behind = i == 1
		refresh(), 15, 6))
	v.add_child(bh)
	var rp = pane(320, 6)
	h.add_child(rp[0])
	rp[1].add_child(UI.caps("Approaches", 15, UI.accent))
	for it in [["Defend", "Protect the wicket. Few boundaries."], ["Rotate", "Ones and twos, keep the strike moving."], ["Balanced", "Pick the bad ball."], ["Attack", "Look for boundaries, more risk."], ["All-out", "Swing at everything."], ["Auto", "The batter judges it from the match situation and his role."]]:
		rp[1].add_child(UI.lbl(it[0], 17, UI.TEXT, "semi"))
		rp[1].add_child(UI.wrap(it[1], 14, UI.MUTED))


func _bowling():
	var s = G.s
	var c = G.uc()
	var t = tac_of(c)
	var xi_bowlers = c.xi.filter(func(pid): return s.players[pid].style != "")
	for k in ["pp", "mid", "death"]:
		t.bowl[k] = t.bowl[k].filter(func(pid): return pid in c.players)
	var h = panes()
	for ph in PH:
		var k = ph[0]
		var pp = pane(0, 5)
		h.add_child(pp[0])
		var v = pp[1]
		v.add_child(UI.lbl(ph[1], 20, UI.TEXT, "semi"))
		v.add_child(UI.lbl(ph[2], 14, UI.DIM))
		v.add_child(UI.caps("Field", 13, UI.MUTED))
		v.add_child(_field_chip(t, k == "pp", t.field.get(k, -1), func(val):
			t.field[k] = val
			refresh()))
		v.add_child(UI.caps("Bowlers, first choice first", 13, UI.MUTED))
		for i in t.bowl[k].size():
			var pid = t.bowl[k][i]
			var p = s.players[pid]
			var row = UI.hb(6)
			row.add_child(UI.lbl("%d" % (i + 1), 15, UI.DIM, "cond"))
			row.add_child(UI.lbl_fill("%s %s" % [p.fn[0], p.ln], 17, UI.TEXT if pid in c.xi else UI.DIM, "semi"))
			row.add_child(UI.lbl(p.style, 13, UI.MUTED, "cond"))
			var x = UI.panel(Color(1, 1, 1, 0.05), 8, 6, 4)
			x.add_child(UI.icon("x", 16, UI.MUTED))
			var id = pid
			UI.tap(x, func():
				t.bowl[k].erase(id)
				refresh(), true)
			row.add_child(x)
			v.add_child(row)
		if t.bowl[k].size() < 4:
			var add = UI.chip("+ ADD BOWLER", Color(1, 1, 1, 0.06), UI.TEXT, 14)
			UI.tap(add, func(): _add_bowler_sheet(k, xi_bowlers), true)
			v.add_child(add)
		if t.bowl[k].is_empty():
			v.add_child(UI.wrap("Empty: the best options are chosen as the match goes.", 13, UI.DIM))
	var note = UI.wrap("Backups are automatic: if a planned bowler is injured, not picked or has bowled his four overs, the next best takes over.", 14, UI.DIM)
	body.add_child(UI.margin(note, 24, 0, 24, 8))


func _field_chip(t: Dictionary, pp: bool, cur, cb: Callable) -> Control:
	# the chosen field's name; tap to choose another (or make one)
	var p = UI.panel(Color(1, 1, 1, 0.06), 10, 12, 6, UI.LINE)
	var h = UI.hb(8)
	h.add_child(UI.icon("move", 18, UI.accent))
	h.add_child(UI.lbl_fill(FLD.name_of(cur, t), 17, UI.TEXT, "semi"))
	h.add_child(UI.icon("chevron-down", 18, UI.MUTED))
	p.add_child(h)
	UI.tap(p, func(): FE.pick(t, pp, cur, cb), true)
	return p


func _fielding():
	var s = G.s
	var c = G.uc()
	var t = tac_of(c)
	if not t.has("per"):
		t["per"] = {}
	var h = panes()
	var lp = pane(0, 8)
	h.add_child(lp[0])
	var v = lp[1]
	v.add_child(UI.wrap("The field for each phase. A bowler's own field (middle) wins over the phase field, and you can still change it at any over break.", 15, UI.MUTED))
	for ph in PH:
		var k = ph[0]
		var hd = UI.hb(8)
		hd.add_child(UI.lbl(ph[1], 19, UI.TEXT, "semi"))
		hd.add_child(UI.lbl(ph[2], 14, UI.DIM))
		v.add_child(hd)
		v.add_child(_field_chip(t, k == "pp", t.field.get(k, -1), func(val):
			t.field[k] = val
			refresh()))
	var mp = pane(0, 6)
	h.add_child(mp[0])
	var m = mp[1]
	m.add_child(UI.caps("Each bowler's field", 14, UI.accent))
	var bowlers = c.xi.filter(func(pid): return s.players[pid].style != "")
	if bowlers.is_empty():
		m.add_child(UI.wrap("Pick your XI first.", 15, UI.DIM))
	for pid in bowlers:
		var p = s.players[pid]
		var row = UI.hb(8)
		var nm = UI.lbl_fill("%s %s" % [p.fn[0], p.ln], 17, UI.TEXT, "semi")
		row.add_child(nm)
		row.add_child(UI.lbl(p.style, 13, UI.MUTED, "cond"))
		m.add_child(row)
		var key = str(pid)
		m.add_child(_field_chip(t, false, t.per.get(key, {}).get("field", -1), func(val):
			var pp = t.per.get(key, {})
			pp["field"] = val
			t.per[key] = pp
			refresh()))
	var rp = pane(330, 6)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(UI.caps("Your fields", 14, UI.accent))
	var lib = FLD.lib(t)
	if lib.is_empty():
		r.add_child(UI.wrap("None yet. Make one: drag the fielders where you want them.", 15, UI.DIM))
	for f in lib:
		var row = UI.panel(Color(1, 1, 1, 0.04), 10, 10, 6)
		var rh = UI.hb(8)
		var tv = UI.vb(-3)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl_fill(f.name, 18, UI.TEXT, "semi"))
		var n = FLD.count(f.spots)
		tv.add_child(UI.lbl_fill("%d out · %d close · %s" % [n.out, n.close, "powerplay" if f.get("pp", false) else "after the powerplay"], 14, UI.MUTED))
		rh.add_child(tv)
		rh.add_child(UI.icon("pencil", 18, UI.MUTED))
		row.add_child(rh)
		var fid = f.id
		UI.tap(row, func(): UI.main.open("field_edit", {"id": fid}), true)
		r.add_child(row)
	r.add_child(UI.btn("New field", func(): UI.main.open("field_edit", {"id": ""}), "gold", "plus", 50))
	r.add_child(UI.wrap("Ready-made fields: %s." % ", ".join(FLD.PRESETS.map(func(p): return p.name)), 14, UI.DIM))


func _add_bowler_sheet(k: String, opts: Array):
	var c = G.uc()
	var t = tac_of(c)
	UI.sheet("Add a bowler", func(v):
		for pid in opts:
			if pid in t.bowl[k]:
				continue
			var p = G.s.players[pid]
			var id = pid
			v.add_child(CW.prow(p, func():
				t.bowl[k].append(id)
				UI.close_sheet()
				refresh(), [p.style])))
