extends "res://scripts/screens/screen.gd"
# Squad: the whole squad by role, the playing XI (batting order, keeper, Super Subs), and the medical room.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")

var tab := 0
var sort_k := 0
var pick_out := -1      # XI player chosen to be replaced


func build():
	tab = int(args.get("tab", tab))
	var right = UI.seg(["Squad", "Playing XI", "Medical"], tab, func(i):
		args["tab"] = i
		tab = i
		refresh(), 18, 7)
	right.custom_minimum_size = Vector2(420, 0)
	body.add_child(UI.clubbar(right))
	match tab:
		0: _squad()
		1: _xi()
		2: _medical()


func _squad():
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	var h = panes()
	var lp = pane(0, 4)
	h.add_child(lp[0])
	var v = lp[1]
	var top = UI.hb(8)
	top.add_child(UI.caps("%d players · %d overseas (max %d)" % [c.players.size(), c.players.filter(func(pid): return G.is_overseas(s.players[pid], c)).size(), lg.overseas_squad], 15, UI.MUTED))
	top.add_child(UI.sp())
	top.add_child(UI.seg(["Role", "Overall", "Age", "Salary"], sort_k, func(i):
		sort_k = i
		refresh(), 14, 4))
	v.add_child(top)
	var ps = c.players.map(func(pid): return s.players[pid])
	var order = ["OPN", "ANC", "FIN", "BAT", "WK", "AR-P", "AR-S", "PACE", "SPIN"]
	match sort_k:
		0: ps.sort_custom(func(a, b):
			var ra = order.find(W.role_label(a))
			var rb = order.find(W.role_label(b))
			return ra < rb if ra != rb else W.ovr(a) > W.ovr(b))
		1: ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
		2: ps.sort_custom(func(a, b): return G.age(a) < G.age(b))
		3: ps.sort_custom(func(a, b): return a.price > b.price)
	for p in ps:
		var extra = [G.money(p.price), "%d yr%s" % [p.years, "" if p.years == 1 else "s"]]
		if G.is_overseas(p, c):
			extra.insert(0, UI.chip("OS", Color(UI.BLUE, 0.16), UI.BLUE, 12))
		if p.id in c.get("xi", []):
			extra.insert(0, UI.chip("XI", Color(UI.GREEN, 0.16), UI.GREEN, 12))
		var id = p.id
		v.add_child(CW.prow(p, func(): CW.open_player(id), extra))
	# balance of the squad
	var rp = pane(300, 6)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(UI.caps("Balance", 15, UI.accent))
	var counts = {}
	for p in ps:
		var rl = W.role_label(p)
		counts[rl] = counts.get(rl, 0) + 1
	for rl in order:
		if counts.has(rl):
			r.add_child(UI.kv({"OPN": "Openers", "ANC": "Anchors", "FIN": "Finishers", "BAT": "Batters", "WK": "Keepers", "AR-P": "Pace all-rounders", "AR-S": "Spin all-rounders", "PACE": "Pace bowlers", "SPIN": "Spinners"}[rl], str(counts[rl]), UI.TEXT, 17))
	r.add_child(UI.divider())
	var wages = 0
	for p in ps:
		wages += p.price
	r.add_child(UI.kv("Salaries", G.money(wages), UI.TEXT, 17))
	r.add_child(UI.kv("Purse left", G.money(c.purse), UI.GREEN, 17))


func _xi():
	var s = G.s
	var c = G.uc()
	if c.get("xi", []).size() == 11:
		G.fix_selection(c)
	else:
		G.auto_select(c)
	var h = panes()
	var lp = pane(0, 4)
	h.add_child(lp[0])
	var v = lp[1]
	var top = UI.hb(8)
	top.add_child(UI.caps("Batting order", 15, UI.accent))
	top.add_child(UI.sp())
	var auto = UI.chip("AUTO PICK", Color(1, 1, 1, 0.06), UI.TEXT, 14)
	UI.tap(auto, func():
		G.auto_select(c)
		pick_out = -1
		refresh(), true)
	top.add_child(auto)
	v.add_child(top)
	for p in G.check_selection(c):
		v.add_child(UI.wrap(p, 15, UI.AMBER))
	for i in c.xi.size():
		var pid = c.xi[i]
		var p = s.players[pid]
		var row = UI.hb(4)
		row.add_child(UI.lbl("%d" % (i + 1), 16, UI.DIM, "cond"))
		var extra = []
		if pid == c.wk:
			extra.append(UI.chip("WK", Color(UI.GOLD, 0.18), UI.GOLD, 12))
		else:
			var wkc = UI.chip("wk?", Color(1, 1, 1, 0.04), UI.DIM, 12)
			var id0 = pid
			UI.tap(wkc, func():
				c.wk = id0
				refresh(), true)
			extra.append(wkc)
		if G.is_overseas(p, c):
			extra.append(UI.chip("OS", Color(UI.BLUE, 0.16), UI.BLUE, 12))
		var id = pid
		var pr = CW.prow(p, func():
			pick_out = -1 if pick_out == id else id
			refresh(), extra, pid == pick_out)
		pr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(pr)
		for d in [[-1, "chevron-up"], [1, "chevron-down"]]:
			var b = UI.panel(Color(1, 1, 1, 0.05), 8, 6, 6)
			b.add_child(UI.icon(d[1], 18, UI.MUTED))
			b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var dir = d[0]
			var idx = i
			UI.tap(b, func():
				var j = idx + dir
				if j < 0 or j >= c.xi.size():
					return
				var t = c.xi[idx]
				c.xi[idx] = c.xi[j]
				c.xi[j] = t
				refresh(), true)
			row.add_child(b)
		v.add_child(row)
	# bench and subs
	var rp = pane(430, 4)
	h.add_child(rp[0])
	var r = rp[1]
	if pick_out >= 0:
		r.add_child(UI.wrap("Tap a player below to bring him in for %s." % G.pname(s.players[pick_out]), 16, UI.accent))
	else:
		r.add_child(UI.wrap("Tap a player in the XI, then one here to swap them. Tap a bench player to make him a Super Sub.", 15, UI.DIM))
	r.add_child(UI.caps("Super Subs (up to 5)", 15, UI.accent))
	for pid in c.subs:
		var p = s.players[pid]
		var id = pid
		r.add_child(CW.prow(p, func(): _bench_tap(id), [UI.chip("SUB", Color(UI.accent, 0.16), UI.accent, 12)]))
	r.add_child(UI.caps("Bench", 15, UI.MUTED))
	var bench = c.players.filter(func(pid): return not pid in c.xi and not pid in c.subs)
	bench.sort_custom(func(a, b): return W.ovr(s.players[a]) > W.ovr(s.players[b]))
	for pid in bench:
		var p = s.players[pid]
		var id = pid
		r.add_child(CW.prow(p, func(): _bench_tap(id)))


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
			c.wk = pid if p.role == "WK" else c.xi[0]
		pick_out = -1
	elif pid in c.subs:
		c.subs.erase(pid)
	elif c.subs.size() < 5:
		c.subs.append(pid)
	else:
		UI.toast("Five Super Subs already: tap one to take him off the list", UI.AMBER)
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
