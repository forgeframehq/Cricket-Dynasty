extends "res://scripts/screens/screen.gd"
# World Club Championship: the four groups, the knockouts, the places each league has, and past winners.

const WC = preload("res://scripts/wcc.gd")
const SN = preload("res://scripts/season.gd")


func build():
	var s = G.s
	var w = WC.current()
	body.add_child(UI.topbar(WC.NAME, true))
	var h = panes()
	if w == null:
		_before(h)
	else:
		_groups(h, w)
	var rp = pane(360 if get_viewport_rect().size.x >= 1250 else 250, 6)
	h.add_child(rp[0])
	var r = rp[1]
	if w != null:
		r.add_child(UI.caps("Knockouts", 15, UI.accent))
		var any = false
		for st in ["Semi-final 1", "Semi-final 2", "Final"]:
			for f in s.fixtures:
				if f.get("wcc", false) and f.stage == st:
					any = true
					r.add_child(UI.caps(st, 13, UI.GOLD if st == "Final" else UI.MUTED))
					r.add_child(_fx_row(f))
		if not any:
			r.add_child(UI.wrap("Semi-finals on %s: the four group winners. Final on %s." % [G.short_date(G.ymd(s.year, WC.SEMI_DAY[0], WC.SEMI_DAY[1])), G.short_date(G.ymd(s.year, WC.FINAL_DAY[0], WC.FINAL_DAY[1]))], 16, UI.MUTED))
		if w.get("done", false):
			var cr = UI.hb(8)
			cr.add_child(UI.icon("trophy", 26, UI.GOLD))
			cr.add_child(UI.badge(s.clubs[w.champion], 30))
			cr.add_child(UI.lbl_fill(s.clubs[w.champion].name, 19, UI.GOLD, "bold"))
			r.add_child(cr)
		r.add_child(UI.sp(0, 6))
	r.add_child(UI.caps("Past winners", 15, UI.accent))
	var past = s.get("wcc_past", [])
	if past.is_empty():
		r.add_child(UI.wrap("The first championship is played in October %d." % (s.year if w == null else s.year), 16, UI.DIM))
	for e in past.slice(max(0, past.size() - 8)):
		var pr = UI.hb(8)
		pr.add_child(UI.lbl(str(e[0]), 16, UI.MUTED, "cond"))
		pr.add_child(UI.badge(s.clubs[e[1]], 24))
		pr.add_child(UI.lbl_fill(s.clubs[e[1]].name, 17, UI.TEXT))
		r.add_child(pr)


func _before(h: HBoxContainer):
	# before the draw: how teams get in, and each league's places this year
	var s = G.s
	var p = UI.panel(Color(1, 1, 1, 0.045), 18, 22, 14)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(6)
	p.add_child(v)
	h.add_child(p)
	var hl = WC.host(s.year)
	v.add_child(UI.caps("October %d  ·  hosted by the %s" % [s.year, hl.name], 15, UI.accent))
	v.add_child(UI.wrap("Sixteen franchises from every league. Four groups of four, the group winners to the semi-finals, then the final. Prize money goes into the bank. The draw is on %s." % G.short_date(G.ymd(s.year, WC.DRAW[0], WC.DRAW[1])), 16, UI.MUTED))
	v.add_child(UI.sp(0, 2))
	var g = GridContainer.new()
	g.columns = 2
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 4)
	for lg in s.leagues:
		var row = UI.hb(8)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(UI.flag(lg.country, 28))
		row.add_child(UI.lbl_fill(lg.name, 16, UI.TEXT if lg.id != G.uc().lg else UI.GOLD, "semi"))
		var n = G.wcc_spots(lg) + (1 if lg.id == hl.id else 0)
		row.add_child(UI.lbl("%d %s" % [n, "place" if n == 1 else "places"], 16, UI.MUTED, "cond"))
		g.add_child(row)
	v.add_child(g)
	v.add_child(UI.wrap("Places follow results: a league whose sides win more at the championship can earn a second place.", 14, UI.DIM))


func _groups(h: HBoxContainer, w: Dictionary):
	var s = G.s
	var g = GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	h.add_child(g)
	for gi in 4:
		var p = UI.panel(Color(1, 1, 1, 0.045), 14, 14, 8)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var v = UI.vb(2)
		p.add_child(v)
		var hd = UI.hb(8)
		var tl = UI.caps("Group " + WC.GROUPS[gi], 15, UI.accent)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hd.add_child(tl)
		for c in [["P", 26], ["W", 26], ["NRR", 54], ["Pts", 34]]:
			var l = UI.lbl(c[0].to_upper(), 13, UI.MUTED, "xbold")
			l.custom_minimum_size = Vector2(c[1], 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			hd.add_child(l)
		v.add_child(hd)
		var st = WC.standings(gi)
		for i in st.size():
			var cid = st[i]
			var c = s.clubs[cid]
			var t = w.table[cid]
			var me = cid == s.user.club
			var row = UI.panel(Color(UI.accent, 0.3) if me else Color(0, 0, 0, 0), 6, 4, 2)
			row.size_flags_vertical = Control.SIZE_EXPAND_FILL
			var rh = UI.hb(8)
			var edge = ColorRect.new()
			edge.custom_minimum_size = Vector2(4, 0)
			edge.color = UI.GOLD if i == 0 else Color(0, 0, 0, 0)
			rh.add_child(edge)
			rh.add_child(UI.badge(c, 22))
			var nv = UI.vb(0)
			nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nv.alignment = BoxContainer.ALIGNMENT_CENTER
			nv.add_child(UI.fit(UI.lbl(c.name, 15, UI.TEXT, "bold" if me else "semi"), 0.6, UI.cshort(c.name)))
			nv.add_child(UI.fit(UI.lbl(str(w.how.get(cid, "")), 12, UI.DIM), 0.6))
			rh.add_child(nv)
			var n = SN.nrr(t)
			for cc in [[str(t.p), 26], [str(t.w), 26], [("+" if n >= 0 else "") + "%.2f" % n, 54], [str(t.pts), 34]]:
				var l = UI.lbl(cc[0], 15, UI.TEXT if cc[1] == 34 else UI.MUTED, "xbold" if cc[1] == 34 else "semi")
				l.custom_minimum_size = Vector2(cc[1], 0)
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				rh.add_child(l)
			row.add_child(rh)
			var id = cid
			UI.tap(row, func(): UI.main.open("clubview", {"cid": id}))
			v.add_child(row)
		g.add_child(p)


func _fx_row(f: Dictionary) -> Control:
	var s = G.s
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
	if f.res != null:
		var ff = f
		UI.tap(row, func(): UI.main.open("match", {"fx": ff, "view": true}))
	return row
