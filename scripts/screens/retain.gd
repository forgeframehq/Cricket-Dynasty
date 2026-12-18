extends "res://scripts/screens/screen.gd"
# Contracts: who stays. Players whose deals run out go into the auction pool on 5 January unless you keep them.
# Keeping a player costs his value as next season's salary, which comes out of the auction purse.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")


func build():
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	body.add_child(UI.clubbar())
	if not c.has("retain"):
		c["retain"] = []
	var h = panes()
	var lp = pane(0, 4)
	h.add_child(lp[0])
	var v = lp[1]
	var ending = c.players.map(func(pid): return s.players[pid]).filter(func(p): return p.years <= 0)
	var soon = c.players.map(func(pid): return s.players[pid]).filter(func(p): return p.years == 1)
	if not ending.is_empty():
		v.add_child(UI.caps("Contract over: keep or release by 5 January", 15, UI.AMBER))
		for p in ending:
			v.add_child(_row(c, p, lg, true))
	v.add_child(UI.caps("Last season of their deal", 15, UI.accent))
	if soon.is_empty():
		v.add_child(UI.lbl("Nobody", 16, UI.DIM))
	for p in soon:
		v.add_child(CW.prow(p, func(): CW.open_player(p.id), [G.money(p.price)]))
	var rp = pane(340, 6)
	h.add_child(rp[0])
	var r = rp[1]
	var committed = 0
	for pid in c.players:
		var p = s.players[pid]
		if p.years > 0:
			committed += p.price
		elif pid in c.retain:
			committed += _new_price(p, lg)
	r.add_child(UI.caps("Next auction", 15, UI.accent))
	r.add_child(UI.kv("League purse", G.money(lg.purse), UI.TEXT, 18))
	r.add_child(UI.kv("Salaries kept", G.money(committed), UI.TEXT, 18))
	r.add_child(UI.kv("To spend", G.money(max(lg.purse - committed, int(lg.purse * 0.1))), UI.GREEN, 18))
	r.add_child(UI.wrap("Players you release can still be bought back at the auction, if nobody outbids you.", 15, UI.DIM))


func _new_price(p: Dictionary, lg: Dictionary) -> int:
	return int(G.value(p, lg) * 1.05 / 10000.0) * 10000


func _row(c: Dictionary, p: Dictionary, lg: Dictionary, can: bool) -> Control:
	var keep = p.id in c.retain
	var ch = UI.chip("KEEP" if keep else "RELEASE", Color(UI.GREEN if keep else UI.RED, 0.16), UI.GREEN if keep else UI.RED, 13, 80)
	var id = p.id
	UI.tap(ch, func():
		if id in c.retain:
			c.retain.erase(id)
		else:
			c.retain.append(id)
		refresh(), true)
	return CW.prow(p, func(): CW.open_player(id), [G.money(_new_price(p, lg)), ch])
