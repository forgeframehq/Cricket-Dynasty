extends "res://scripts/screens/screen.gd"
# One player. Page 1: twenty attributes on a 1-20 scale in four groups (ranges until your scouts know him).
# Page 2: form, fitness, contract, value, traits, international duty. Page 3: stats by season.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const ST = preload("res://scripts/staff.gd")
const AU = preload("res://scripts/auction.gd")

var page := 0


func build():
	var s = G.s
	var p = s.players.get(int(args.get("pid", -1)), null)
	if p == null:
		body.add_child(UI.topbar("Player"))
		return
	page = int(args.get("page", page))
	var tabs = UI.seg(["Attributes", "Profile", "Stats"], page, func(i):
		args["page"] = i
		refresh(), 17, 7)
	tabs.custom_minimum_size = Vector2(420, 0)
	body.add_child(UI.topbar("%s %s" % [p.fn, p.ln], true, tabs))
	var h = panes()
	_card(h, p)
	match page:
		0: _attributes(h, p)
		1: _profile(h, p)
		2: _stats(h, p)


func _card(h: HBoxContainer, p: Dictionary):
	var s = G.s
	var lp = pane(320, 6)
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
	rr.add_child(CW.ovr_chip(p, 24))
	if G.age(p) <= 27 and CW.known(p):
		rr.add_child(UI.lbl("potential %d" % p.pot, 15, UI.DIM))
	v.add_child(rr)
	v.add_child(UI.kv("Role", W.ROLE_NAMES[p.role] + (" · " + W.bat_role(p) if p.role != "BOWL" else ""), UI.TEXT, 16))
	v.add_child(UI.kv("Bats", "Left-handed" if p.hand == "L" else "Right-handed", UI.TEXT, 16))
	v.add_child(UI.kv("Bowls", W.STYLE_NAMES.get(p.style, "Does not bowl"), UI.TEXT, 16))
	if p.club >= 0:
		var c = s.clubs[p.club]
		var cr = UI.hb(8)
		cr.add_child(UI.lbl("Franchise", 16, UI.MUTED))
		cr.add_child(UI.sp())
		cr.add_child(UI.badge(c, 24))
		cr.add_child(UI.lbl(c.short, 16, UI.TEXT, "semi"))
		UI.tap(cr, func(): UI.main.open("clubview", {"cid": c.id}))
		v.add_child(cr)
	else:
		v.add_child(UI.kv("Status", "Retired" if p.get("retired", false) else "Unsigned", UI.AMBER, 16))
	if not CW.known(p):
		v.add_child(UI.wrap("Ratings are a scout's estimate. Send your head scout to %s to learn more." % ST.region_of(p.nat), 14, UI.DIM))
	# actions
	var c2 = G.uc()
	if p.club == c2.id and G.can_release():
		v.add_child(UI.btn("Release", func(): UI.confirm("Release %s?" % G.pname(p), "He goes into the auction pool and his salary comes off your books.", "Release", func():
			G.release(p.id)
			UI.main.back(), true), "danger", "", 44))
	if p.club == -1 and not p.get("retired", false):
		var why = G.replacement_block(p)
		if why == "":
			v.add_child(UI.btn("Sign as injury replacement · %s" % G.money(AU.base_price(p, G.ul())), func():
				var err = G.sign_replacement(p.id)
				UI.toast(err if err != "" else "%s signed" % G.pname(p), UI.RED if err != "" else UI.GREEN)
				refresh(), "primary", "", 46))
		elif G.ul().auction_done and G.s.auction == null:
			v.add_child(UI.wrap("Injury replacement: " + why.to_lower(), 14, UI.DIM))


func _attributes(h: HBoxContainer, p: Dictionary):
	var spin = W.is_spin(p)
	for gi in [[0, 2], [1, 3]]:
		var pp = pane(0, 3)
		h.add_child(pp[0])
		for g in gi:
			var grp = W.R_GROUPS[g]
			pp[1].add_child(UI.caps(grp[0], 15, UI.accent))
			for k in grp[1]:
				var row = UI.hb(8)
				var nm = W.R_SPIN_NAMES.get(k, W.R_NAMES[k]) if spin else W.R_NAMES[k]
				row.add_child(UI.lbl_fill(nm, 18, UI.MUTED))
				var txt = CW.r_text(p, k)
				var col = W.band(p.r[k]) if CW.known(p) else UI.TEXT
				var vl = UI.lbl(txt, 20, col, "disp")
				vl.custom_minimum_size = Vector2(56, 0)
				vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				row.add_child(vl)
				pp[1].add_child(row)
			pp[1].add_child(UI.sp(0, 6))
		if gi[0] == 1:
			var key = UI.hb(6)
			for b in [[16, "16-20"], [13, "13-15"], [10, "10-12"], [7, "7-9"], [3, "1-6"]]:
				key.add_child(UI.chip(b[1], Color(W.band(b[0]), 0.16), W.band(b[0]), 12))
			pp[1].add_child(key)


func _profile(h: HBoxContainer, p: Dictionary):
	var s = G.s
	var pp = pane(0, 6)
	h.add_child(pp[0])
	var v = pp[1]
	for it in [["Form", p.form], ["Confidence", p.conf], ["Fitness", (100.0 if int(p.get("tired", 0)) <= 0 else 55.0) if p.inj <= 0 else 20.0]]:
		var fr = UI.hb(8)
		var fl = UI.lbl(it[0], 17, UI.MUTED)
		fl.custom_minimum_size = Vector2(120, 0)
		fr.add_child(fl)
		var b = UI.bar(it[1] / 100.0, UI.cond_color(it[1]), 10)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fr.add_child(b)
		v.add_child(fr)
	if p.inj > 0:
		v.add_child(UI.kv("Injury", "out %d more days" % p.inj, UI.RED, 17))
	if int(p.get("tired", 0)) > 0:
		v.add_child(UI.kv("Tired", "for %d more days" % p.tired, UI.AMBER, 17))
	if int(p.get("away", 0)) > 0:
		v.add_child(UI.kv("International duty", "back %s" % G.short_date(p.away), UI.BLUE, 17))
	if p.club >= 0:
		v.add_child(UI.kv("Salary", "%s a season" % G.money(p.price), UI.TEXT, 17))
		v.add_child(UI.kv("Contract", "%d more season%s" % [p.years, "" if p.years == 1 else "s"], UI.TEXT, 17))
		if G.is_overseas(p, s.clubs[p.club]):
			v.add_child(UI.kv("Overseas", "Counts toward the limit", UI.BLUE, 17))
	v.add_child(UI.kv("Value", G.money(G.value(p)), UI.GREEN, 17))
	var ws = G.intl_for(p.id)
	for w in ws:
		v.add_child(UI.kv("Likely call-up", "%s, %s to %s" % [w.name, G.short_date(w.start), G.short_date(w.end)], UI.BLUE, 15))
	var rp = pane(380, 5)
	h.add_child(rp[0])
	var r = rp[1]
	r.add_child(UI.caps("Traits", 15, UI.accent))
	if p.traits.is_empty():
		r.add_child(UI.lbl("None", 16, UI.DIM))
	for t in p.traits:
		var tr = W.TRAITS.get(t, [t, ""])
		r.add_child(UI.lbl(tr[0], 18, UI.GOLD, "semi"))
		r.add_child(UI.wrap(tr[1], 15, UI.MUTED))
	if int(p.get("academy", -1)) >= 0:
		r.add_child(UI.wrap("Academy graduate of %s" % s.clubs[p.academy].name, 15, UI.GREEN))


func _stats(h: HBoxContainer, p: Dictionary):
	var s = G.s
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
		var bp = pane(0, 3)
		h.add_child(bp[0])
		bp[1].add_child(UI.caps("Bowling", 15, UI.accent))
		var ww = [-50, -40, -48, -60, -50, -60]
		bp[1].add_child(UI.trow(["Year", "Ov", "Wkts", "Best", "Avg", "Econ"], ww, {"head": true}))
		for y in years:
			var st = p.st[y]
			if st.bb == 0:
				continue
			var avg2 = "%.1f" % (float(st.rc) / st.wk) if st.wk > 0 else "-"
			bp[1].add_child(UI.trow([str(y), "%d" % (st.bb / 6), str(st.wk), "%d/%d" % [st.best[0], st.best[1]], avg2, "%.2f" % (st.rc * 6.0 / st.bb)], ww))
