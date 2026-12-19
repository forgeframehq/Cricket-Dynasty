extends "res://scripts/screens/screen.gd"
# Another franchise: squad, results, ground.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const SN = preload("res://scripts/season.gd")
const SV = preload("res://scripts/stadium_view.gd")


func build():
	var s = G.s
	var c = s.clubs[int(args.get("cid", G.uc().id))]
	var lg = s.leagues[c.lg]
	body.add_child(UI.topbar(c.name))
	var h = panes()
	var lp = pane(340, 6)
	h.add_child(lp[0])
	var v = lp[1]
	var top = UI.hb(12)
	top.add_child(UI.badge(c, 70))
	var tv = UI.vb(-3)
	tv.add_child(UI.lbl(lg.short, 16, UI.accent, "semi"))
	tv.add_child(UI.lbl("%s in the table" % SN.ordinal(SN.position(c.id)), 18, UI.TEXT))
	top.add_child(tv)
	v.add_child(top)
	var art = G.stadium_art(c)
	if art != null:
		var sv = SV.new()
		sv.tex = art
		sv.title = c.ground
		sv.sub = c.city
		sv.custom_minimum_size = Vector2(0, 190)
		v.add_child(sv)
	v.add_child(UI.kv("Ground", c.ground, UI.TEXT, 16))
	v.add_child(UI.kv("Seats", G._thousands(G.capacity(c)), UI.TEXT, 16))
	v.add_child(UI.kv("Pitch", W.PITCH_NAMES[c.pitch], UI.TEXT, 16))
	v.add_child(UI.kv("Titles", str(c.get("titles", []).size()), UI.GOLD, 16))
	v.add_child(UI.kv("Purse", G.money(c.purse), UI.TEXT, 16))
	v.add_child(UI.caps("Results", 14, UI.accent))
	for f in G.club_fixtures(c.id).filter(func(x): return x.played).slice(-5):
		v.add_child(CW.fx_row(f, c.id))
	var rp = pane(0, 3)
	h.add_child(rp[0])
	var ps = c.players.map(func(pid): return s.players[pid])
	ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	rp[1].add_child(UI.caps("Squad · %d players" % ps.size(), 14, UI.accent))
	for p in ps:
		var id = p.id
		rp[1].add_child(CW.prow(p, func(): CW.open_player(id), [G.money(p.price)]))
