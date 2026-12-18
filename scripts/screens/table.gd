extends "res://scripts/screens/screen.gd"
# Points table of one league, the playoffs and past champions.

const CW = preload("res://scripts/cw.gd")
const SN = preload("res://scripts/season.gd")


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
	body.add_child(UI.topbar(lg.name, true, tabs))
	var h = panes()
	var lp = pane(0, 3)
	h.add_child(lp[0])
	CW.table_rows(lp[1], lg)
	lp[1].add_child(UI.sp(0, 4))
	lp[1].add_child(UI.wrap("Two points for a win. Level on points: net run rate decides (an all-out side counts its full 20 overs). The top four go to the playoffs: first plays second for a place in the final, the loser gets a second chance.", 14, UI.DIM))
	var rp = pane(360, 6)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(UI.caps("Playoffs", 15, UI.accent))
	var po = lg.get("playoffs", {})
	if po.is_empty():
		r.add_child(UI.wrap("Start on %s, after the league stage." % G.short_date(SN.cal_day(lg, "po")), 16, UI.MUTED))
	for stage in SN.STAGES:
		for f in s.fixtures:
			if f.lg == lg.id and f.stage == stage:
				r.add_child(UI.caps(stage, 13, UI.GOLD if stage == "Final" else UI.MUTED))
				var row = UI.hb(6)
				for cid in [f.h, f.a]:
					var c = s.clubs[cid]
					var won = f.res != null and f.res.win_cid == cid
					row.add_child(UI.badge(c, 26))
					row.add_child(UI.lbl(c.short, 18, UI.GOLD if won else (UI.TEXT if f.res == null else UI.DIM), "semi"))
					if cid == f.h:
						row.add_child(UI.lbl("v", 15, UI.DIM))
				row.add_child(UI.sp())
				row.add_child(UI.lbl(f.res.text.split(" won")[1].strip_edges() if f.res != null and " won" in f.res.text else G.short_date(f.day), 14, UI.MUTED, "cond"))
				var ff = f
				if f.res != null:
					UI.tap(row, func(): UI.main.open("match", {"fx": ff, "view": true}))
				r.add_child(row)
	r.add_child(UI.sp(0, 6))
	r.add_child(UI.caps("Champions", 15, UI.accent))
	if lg.champions.is_empty():
		r.add_child(UI.lbl("None yet", 16, UI.DIM))
	for ch in lg.champions.slice(max(0, lg.champions.size() - 8)):
		var cr = UI.hb(8)
		cr.add_child(UI.lbl(str(ch[0]), 16, UI.MUTED, "cond"))
		cr.add_child(UI.badge(s.clubs[ch[1]], 24))
		cr.add_child(UI.lbl_fill(s.clubs[ch[1]].name, 17, UI.TEXT))
		r.add_child(cr)
