extends "res://scripts/screens/screen.gd"
# League leaders this season: runs, wickets, sixes, strike rate, economy.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")

const CATS = [["Most runs", "r"], ["Most wickets", "wk"], ["Most sixes", "6"], ["Strike rate", "sr"], ["Economy", "ec"], ["Player of the match", "pom"]]


func build():
	var s = G.s
	var lg = s.leagues[int(args.get("lg", G.uc().lg))]
	var tabs = UI.hb(6)
	for L in s.leagues:
		var on = L.id == lg.id
		var ch = UI.chip(L.short, UI.accent if on else Color(1, 1, 1, 0.06), UI.on_color(UI.accent) if on else UI.TEXT, 16)
		var lid = L.id
		UI.tap(ch, func():
			args["lg"] = lid
			refresh(), true)
		tabs.add_child(ch)
	body.add_child(UI.topbar("Leaders %d" % s.year, true, tabs))
	var ps = []
	for cid in lg.clubs:
		for pid in s.clubs[cid].players:
			var p = s.players[pid]
			if p.st.has(s.year):
				ps.append(p)
	cols = 3
	var v = content()
	for cat in CATS:
		var key = cat[1]
		var list = ps.duplicate()
		var val = func(p) -> float:
			var st = p.st[s.year]
			match key:
				"sr": return st.r * 100.0 / st.b if st.b >= 60 else -1.0
				"ec": return -(st.rc * 6.0 / st.bb) if st.bb >= 60 else -99.0
				_: return float(st[key])
		list = list.filter(func(p): return val.call(p) > (-50.0 if key == "ec" else 0.0))
		list.sort_custom(func(a, b): return val.call(a) > val.call(b))
		var card = UI.panel(UI.CARD, 16, 14, 12, UI.LINE)
		var cv = UI.vb(3)
		cv.add_child(UI.caps(cat[0], 15, UI.accent))
		if list.is_empty():
			cv.add_child(UI.lbl("No matches yet", 16, UI.DIM))
		for i in min(6, list.size()):
			var p = list[i]
			var row = UI.hb(8)
			row.add_child(UI.lbl("%d" % (i + 1), 15, UI.DIM, "cond"))
			row.add_child(UI.badge(s.clubs[p.club], 22))
			row.add_child(UI.lbl_fill("%s %s" % [p.fn[0], p.ln], 17, UI.TEXT, "semi" if i == 0 else "body"))
			var x = val.call(p)
			var txt = "%.1f" % x if key == "sr" else ("%.2f" % -x if key == "ec" else str(int(x)))
			row.add_child(UI.lbl(txt, 17, UI.GOLD if i == 0 else UI.TEXT, "cond"))
			var id = p.id
			UI.tap(row, func(): CW.open_player(id))
			cv.add_child(row)
		card.add_child(cv)
		v.add_child(card)
