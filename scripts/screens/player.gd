extends "res://scripts/screens/screen.gd"
# One player: ratings, traits, form, contract and stats by season.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")


func build():
	var s = G.s
	var p = s.players.get(int(args.get("pid", -1)), null)
	if p == null:
		body.add_child(UI.topbar("Player"))
		return
	body.add_child(UI.topbar("%s %s" % [p.fn, p.ln]))
	var h = panes()
	# ---- who he is
	var lp = pane(340, 6)
	h.add_child(lp[0])
	var v = lp[1]
	var top = UI.hb(12)
	top.add_child(UI.flag(p.nat, 54))
	var tv = UI.vb(-4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.lbl_fill("%s %s" % [p.fn, p.ln], 24, UI.TEXT, "xbold"))
	tv.add_child(UI.lbl_fill("%s · %d" % [p.nat, G.age(p)], 16, UI.MUTED))
	top.add_child(tv)
	v.add_child(top)
	var rr = UI.hb(8)
	rr.add_child(CW.role_chip(p, 16))
	rr.add_child(UI.ovr(W.ovr(p), 24))
	var pot = UI.lbl("potential %d" % p.pot if G.age(p) <= 27 else "", 15, UI.DIM)
	rr.add_child(pot)
	v.add_child(rr)
	v.add_child(UI.kv("Role", W.ROLE_NAMES[p.role] + (" · " + W.bat_role(p) if p.role != "BOWL" else ""), UI.TEXT, 17))
	v.add_child(UI.kv("Bats", "Left-handed" if p.hand == "L" else "Right-handed", UI.TEXT, 17))
	v.add_child(UI.kv("Bowls", W.STYLE_NAMES.get(p.style, "Does not bowl"), UI.TEXT, 17))
	if p.club >= 0:
		var c = s.clubs[p.club]
		var cr = UI.hb(8)
		cr.add_child(UI.lbl("Franchise", 17, UI.MUTED))
		cr.add_child(UI.sp())
		cr.add_child(UI.badge(c, 24))
		cr.add_child(UI.lbl(c.name, 17, UI.TEXT, "semi"))
		UI.tap(cr, func(): UI.main.open("clubview", {"cid": c.id}))
		v.add_child(cr)
		v.add_child(UI.kv("Salary", "%s a season" % G.money(p.price), UI.TEXT, 17))
		v.add_child(UI.kv("Contract", "%d more season%s" % [p.years, "" if p.years == 1 else "s"], UI.TEXT, 17))
		if G.is_overseas(p, c):
			v.add_child(UI.kv("Overseas", "Yes, counts toward the limit", UI.BLUE, 17))
	else:
		v.add_child(UI.kv("Status", "Retired" if p.get("retired", false) else "In the auction pool", UI.AMBER, 17))
	v.add_child(UI.kv("Value", G.money(G.value(p)), UI.GREEN, 17))
	if p.inj > 0:
		v.add_child(UI.kv("Injury", "out %d more days" % p.inj, UI.RED, 17))
	for it in [["Form", p.form], ["Confidence", p.conf]]:
		var fr = UI.hb(8)
		var fl = UI.lbl(it[0], 16, UI.MUTED)
		fl.custom_minimum_size = Vector2(100, 0)
		fr.add_child(fl)
		var b = UI.bar(it[1] / 100.0, UI.cond_color(it[1]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fr.add_child(b)
		v.add_child(fr)
	# ---- ratings and traits
	var mp = pane(330, 5)
	h.add_child(mp[0])
	var m = mp[1]
	m.add_child(UI.caps("Ratings", 15, UI.accent))
	m.add_child(UI.kv("Batting", str(W.bat_ovr(p)), UI.ovr_color(W.bat_ovr(p)), 18))
	m.add_child(UI.kv("Bowling", str(W.bowl_ovr(p)) if p.style != "" else "-", UI.ovr_color(W.bowl_ovr(p)) if p.style != "" else UI.DIM, 18))
	var keys = ["bp", "bs", "pw", "rn", "tm", "fd"]
	if p.style != "":
		keys += ["bw", "vr", "dt"]
	if p.role == "WK":
		keys.append("kp")
	for kk in keys:
		var val = int(p.a[kk])
		var r = UI.hb(8)
		var nl = UI.lbl(W.ATTR_NAMES[kk], 16, UI.MUTED)
		nl.custom_minimum_size = Vector2(130, 0)
		r.add_child(nl)
		var b = UI.bar(val / 100.0, UI.ovr_color(val))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(b)
		var vl = UI.lbl(str(val), 16, UI.ovr_color(val), "cond")
		vl.custom_minimum_size = Vector2(30, 0)
		vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(vl)
		m.add_child(r)
	if not p.traits.is_empty():
		m.add_child(UI.caps("Traits", 15, UI.accent))
		for t in p.traits:
			var tr = W.TRAITS.get(t, [t, ""])
			m.add_child(UI.lbl(tr[0], 17, UI.GOLD, "semi"))
			m.add_child(UI.wrap(tr[1], 14, UI.MUTED))
	# ---- stats
	var rp = pane(0, 3)
	h.add_child(rp[0])
	var r2 = rp[1]
	r2.add_child(UI.caps("Batting", 15, UI.accent))
	var bw = [-50, -36, -48, -40, -50, -60, -40]
	r2.add_child(UI.trow(["Year", "M", "Runs", "HS", "Avg", "SR", "50s"], bw, {"head": true}))
	var years = p.st.keys()
	years.sort()
	years.reverse()
	for y in years:
		var st = p.st[y]
		var outs = st.inn - st.no
		var avg = "%.1f" % (float(st.r) / outs) if outs > 0 else ("-" if st.inn == 0 else "%d*" % st.r)
		var sr = "%.0f" % (st.r * 100.0 / st.b) if st.b > 0 else "-"
		r2.add_child(UI.trow([str(y), str(st.m), str(st.r), str(st.hs), avg, sr, str(st["50"] + st["100"])], bw))
	if years.is_empty():
		r2.add_child(UI.lbl("No matches yet", 16, UI.DIM))
	if p.style != "":
		r2.add_child(UI.sp(0, 6))
		r2.add_child(UI.caps("Bowling", 15, UI.accent))
		var ww = [-50, -40, -48, -60, -50, -60]
		r2.add_child(UI.trow(["Year", "Ov", "Wkts", "Best", "Avg", "Econ"], ww, {"head": true}))
		for y in years:
			var st = p.st[y]
			if st.bb == 0:
				continue
			var avg2 = "%.1f" % (float(st.rc) / st.wk) if st.wk > 0 else "-"
			r2.add_child(UI.trow([str(y), "%d" % (st.bb / 6), str(st.wk), "%d/%d" % [st.best[0], st.best[1]], avg2, "%.2f" % (st.rc * 6.0 / st.bb)], ww))
