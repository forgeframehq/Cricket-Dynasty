extends "res://scripts/screens/screen.gd"
const FT = preload("res://scripts/fitness.gd")
# One player. Page 1: twenty attributes on a 1-20 scale in four groups (ranges until your scouts know him).
# Page 2: form, fitness, contract, value, traits, international duty. Page 3: stats by season.

const CW = preload("res://scripts/cw.gd")
const W = preload("res://scripts/world.gd")
const ST = preload("res://scripts/staff.gd")
const AU = preload("res://scripts/auction.gd")
const MN = preload("res://scripts/mn.gd")
const PK = preload("res://scripts/perks.gd")

var page := 0


func build():
	var s = G.s
	var p = s.players.get(int(args.get("pid", -1)), null)
	if p == null:
		body.add_child(UI.topbar("Player"))
		return
	page = int(args.get("page", page))
	var mine = p.club == s.user.club
	var tabs = UI.seg(["Attributes", "Profile", "Stats", "Training"] if mine else ["Attributes", "Profile", "Stats"], page, func(i):
		args["page"] = i
		refresh(), 17, 7)
	tabs.custom_minimum_size = Vector2(560 if mine else 420, 0)
	if page == 3 and not mine:
		page = 0
	body.add_child(UI.topbar("%s %s" % [p.fn, p.ln], true, tabs))
	var h = panes()
	_card(h, p)
	match page:
		0: _attributes(h, p)
		1: _profile(h, p)
		2: _stats(h, p)
		3: _training(h, p)


func _card(h: HBoxContainer, p: Dictionary):
	# the hero card: overall, role and style, name bar, age and potential, traits, last five, the money
	var s = G.s
	var rc = MN.role_col(p)
	var card = UI.panel(Color(rc.darkened(0.55), 0.42), 22, 26, 14)
	card.custom_minimum_size = Vector2(420 if UI.ts() < 1.2 else 390, 0)
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(8)
	card.add_child(UI.scroll(v))
	h.add_child(card)
	var top = UI.hb(12)
	var ov = UI.vb(-14)
	ov.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var o = W.ovr(p)
	var ot = str(o) if CW.known(p) else CW.range_text(o, p)
	ov.add_child(MN.big(ot, 104 if ot.length() <= 2 else 64, Color.WHITE))
	var style = W.STYLE_NAMES.get(p.style, "Does not bowl") if p.role in ["BOWL", "AR"] else ("%s-hand bat" % ("Left" if p.hand == "L" else "Right"))
	ov.add_child(UI.lbl(("%s  ·  %s" % [W.role_label(p), style]).to_upper(), 20, UI.TEXT, "xbold"))
	top.add_child(ov)
	if p.club >= 0:
		var c = s.clubs[p.club]
		var b = UI.badge(c, 104)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		UI.tap(b, func(): UI.main.open("clubview", {"cid": c.id}), true)
		top.add_child(b)
	v.add_child(top)
	var nb = UI.panel(Color(0, 0, 0, 0.5), 12, 16, 6)
	var nh = UI.hb(14)
	nh.add_child(UI.flag(p.nat, 52))
	nh.add_child(UI.fit(UI.lbl_fill(("%s %s" % [p.fn, p.ln]).to_upper(), 36, UI.TEXT, "xbold"), 0.6, ("%s. %s" % [p.fn.left(1), p.ln]).to_upper()))
	nb.add_child(nh)
	v.add_child(nb)
	var info = "%s  ·  Age %d" % [p.nat, G.age(p)]
	if G.age(p) <= 27:
		info += "  ·  Potential %s" % CW.pot_text(p)
	if p.club < 0:
		info += "  ·  " + ("Retired" if p.get("retired", false) else "Unsigned")
	v.add_child(UI.lbl(info.to_upper(), 17, UI.MUTED, "xbold"))
	if p.club != s.user.club and not p.get("retired", false):
		# the scouts' value and the shortlist (Sudhi: add him to the auction list from here)
		var sv = G.scout_value(p)
		v.add_child(UI.kv("Scouts' value", G.money_range(sv.x, sv.y), UI.GOLD, 19))
		var on = G.is_short(p.id)
		var a = s.auction
		var live = a != null and a.lg == G.uc().lg and AU.lot_ahead(p.id)
		var sb = UI.btn(("On shortlist" if on else "Shortlist") if live else ("On your shortlist" if on else "Add to shortlist"), func():
			G.toggle_short(p.id)
			refresh(), "secondary" if on or live else "gold", "star-f" if on else "star", 50)
		if live:
			# Sudhi 2026-12-22: pick a player in the pool, then go straight to his lot in the live auction
			var br = UI.hb(10)
			sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			br.add_child(sb)
			var bb = UI.btn("Bid for this player", func(): UI.main.root("auction", {"jump": p.id}), "gold", "hammer", 50)
			bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bb.size_flags_stretch_ratio = 1.6
			br.add_child(bb)
			v.add_child(br)
		else:
			v.add_child(sb)
	if not p.traits.is_empty():
		var tr = UI.hb(6)
		for t in p.traits:
			var tp = UI.panel(Color(UI.GOLD, 0.16), 10, 12, 3)
			tp.add_child(UI.lbl(str(W.TRAITS.get(t, [t, ""])[0]).to_upper(), 16, UI.GOLD, "xbold"))
			tr.add_child(tp)
		v.add_child(tr)
	var last = p.get("last", [])
	if not last.is_empty():
		v.add_child(MN.tag("Last %d" % last.size(), UI.MUTED, 15))
		var lr = UI.hb(6)
		for e in last:
			var col = [UI.RED, UI.AMBER, UI.GREEN][int(e.g)]
			var lp = UI.panel(Color(col, 0.18), 10, 12, 3)
			lp.add_child(UI.lbl(e.t, 20, col, "xbold"))
			lr.add_child(lp)
		v.add_child(lr)
	var facts = UI.hb(8)
	var st = p.st.get(s.year, p.st.get(s.year - 1, null))
	if p.club >= 0:
		facts.add_child(_fact("Salary", G.money(p.price), UI.GOLD))
		facts.add_child(_fact("Contract", "%d YR%s" % [p.years, "" if p.years == 1 else "S"], UI.TEXT))
	else:
		facts.add_child(_fact("Value", G.money(G.value(p)), UI.GOLD))
	if st != null and st.m > 0:
		if p.role == "BOWL" or (p.role == "AR" and st.wk > st.r / 25):
			facts.add_child(_fact("Wickets", str(st.wk), UI.TEXT))
			facts.add_child(_fact("Economy", "%.1f" % (st.rc * 6.0 / st.bb) if st.bb > 0 else "-", UI.TEXT))
		else:
			facts.add_child(_fact("Runs", str(st.r), UI.TEXT))
			facts.add_child(_fact("Strike rate", "%.0f" % (st.r * 100.0 / st.b) if st.b > 0 else "-", UI.TEXT))
	v.add_child(facts)
	var cr = UI.hb(14)
	for it in [["Form", p.form], ["Confidence", p.conf]]:
		var cv = UI.vb(2)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ch = UI.hb(6)
		ch.add_child(UI.lbl_fill(it[0].to_upper(), 14, UI.MUTED, "xbold"))
		ch.add_child(UI.lbl("%d" % int(it[1]), 16, UI.cond_color(it[1]), "xbold"))
		cv.add_child(ch)
		cv.add_child(UI.bar(it[1] / 100.0, UI.cond_color(it[1]), 10))
		cr.add_child(cv)
	v.add_child(cr)
	if G.age(p) <= 27 and G.know(p) < 0.999:
		v.add_child(UI.wrap("Potential is your scouts' estimate. Send your head scout to %s to sharpen it." % ST.region_of(p.nat), 14, UI.MUTED))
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
				refresh(), "gold", "", 46))
		elif G.ul().auction_done and G.s.auction == null:
			v.add_child(UI.wrap("Injury replacement: " + why.to_lower(), 14, UI.MUTED))


func _fact(label: String, value: String, col: Color) -> Control:
	var p = UI.panel(Color(0, 0, 0, 0.35), 10, 14, 6)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v = UI.vb(-4)
	# both lines shrink to the cell (three cells share a column; big money values at Extra large text pushed it)
	v.add_child(UI.fit(UI.lbl(label.to_upper(), 13, UI.MUTED, "xbold"), 0.8))
	v.add_child(UI.fit(MN.big(value, 28, col), 0.6))
	p.add_child(v)
	return p


func _attributes(h: HBoxContainer, p: Dictionary):
	# four columns, one per group: the group average big, then every attribute with a 20-segment bar
	var spin = W.is_spin(p)
	var known = CW.known(p)
	for grp in W.R_GROUPS:
		var col = UI.panel(MN.PANEL, 16, 20, 14)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var v = UI.vb(4)
		col.add_child(UI.scroll(v))
		h.add_child(col)
		var gt = MN.tag(grp[0], UI.GOLD, 18)
		gt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(gt, 0.6)
		v.add_child(gt)
		var tot = 0.0
		for k in grp[1]:
			tot += p.r[k]
		var avg = tot / grp[1].size()
		var ar = UI.hb(10)
		ar.add_child(MN.big(("%d" if known else "~%d") % int(round(avg)), 50, W.band(avg)))
		var al = UI.lbl("AVERAGE", 13, UI.DIM, "xbold")
		al.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(al, 0.6)
		ar.add_child(al)
		v.add_child(ar)
		for k in grp[1]:
			var nm = W.R_SPIN_NAMES.get(k, W.R_NAMES[k]) if spin else W.R_NAMES[k]
			var row = UI.hb(6)
			row.add_child(UI.lbl_fill(nm.to_upper(), 17, UI.TEXT, "xbold"))
			var rr = CW.r_range(p, k)
			row.add_child(MN.big(CW.r_text(p, k), 22, W.band((rr.x + rr.y) * 0.5)))
			v.add_child(row)
			v.add_child(MN.segbar(p, k, 90, 12, 20))
			v.add_child(UI.sp(0, 4))


func _cond_row(v: VBoxContainer, label: String, val: float, note := ""):
	var hh = UI.hb(10)
	hh.add_child(UI.lbl_fill(label.to_upper(), 18, UI.TEXT, "xbold"))
	if note != "":
		hh.add_child(UI.lbl(note.to_upper(), 15, UI.cond_color(val), "xbold"))
	hh.add_child(MN.big("%d" % int(val), 26, UI.cond_color(val)))
	v.add_child(hh)
	v.add_child(UI.bar(val / 100.0, UI.cond_color(val), 14))
	v.add_child(UI.sp(0, 4))


func _profile(h: HBoxContainer, p: Dictionary):
	var s = G.s
	var lp = UI.panel(MN.PANEL, 16, 24, 14)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(6)
	lp.add_child(UI.scroll(v))
	h.add_child(lp)
	v.add_child(MN.tag("Condition", UI.GOLD, 18))
	_cond_row(v, "Form", p.form)
	_cond_row(v, "Confidence", p.conf)
	var fit = FT.fresh(p) if p.inj <= 0 else 20.0
	var note = ""
	if p.inj > 0:
		note = "Injured, out %d more days" % p.inj
	elif int(p.get("tired", 0)) > 0:
		note = "Tired for %d more days" % p.tired
	elif fit < FT.EXHAUSTED:
		note = "Exhausted: rest him"
	elif fit < FT.TIRED:
		note = "Tired"
	_cond_row(v, "Fitness", fit, note)
	v.add_child(MN.tag("Contract", UI.GOLD, 18))
	var fr = UI.hb(8)
	if p.club >= 0:
		fr.add_child(_fact("Salary", G.money(p.price), UI.GOLD))
		fr.add_child(_fact("Years left", str(p.years), UI.TEXT))
	fr.add_child(_fact("Value", G.money(G.value(p)), UI.GREEN))
	v.add_child(fr)
	if p.club >= 0 and G.is_overseas(p, s.clubs[p.club]):
		v.add_child(UI.lbl("OVERSEAS: COUNTS TOWARD THE LIMIT", 15, UI.BLUE, "xbold"))
	var rp = UI.panel(MN.PANEL, 16, 24, 14)
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var r = UI.vb(6)
	rp.add_child(UI.scroll(r))
	h.add_child(rp)
	# club perks (opt-in adverts): the doctor and the spa for your own players, the scout report for anyone else's
	var pid = int(p.id)
	if p.club == s.user.club and not s.user.sacked:
		if int(p.inj) > 0:
			r.add_child(PK.button("doctor", str(pid), func():
				PK.doctor(pid)
				refresh(), "Out for %d days: halve it" % p.inj))
		elif FT.fresh(p) < 95.0:
			r.add_child(PK.button("spa", str(pid), func():
				PK.spa(pid)
				refresh(), "Fitness %d: +30" % int(FT.fresh(p))))
	elif G.know(p) < 1.0:
		r.add_child(PK.button("scout", str(pid), func():
			PK.scout(pid)
			refresh(), "Potential now %s stars: see it exactly" % CW.pot_text(p)))
	r.add_child(MN.tag("Traits", UI.GOLD, 18))
	if p.traits.is_empty():
		r.add_child(UI.lbl("No special traits", 18, UI.MUTED, "semi"))
	for t in p.traits:
		var tr = W.TRAITS.get(t, [t, ""])
		r.add_child(MN.big(str(tr[0]).to_upper(), 26, UI.GOLD))
		r.add_child(UI.wrap(tr[1], 17, UI.TEXT))
	if int(p.get("academy", -1)) >= 0:
		r.add_child(UI.wrap("Academy graduate of %s" % s.clubs[p.academy].name, 17, UI.GREEN))
	var ws = G.intl_for(p.id)
	r.add_child(UI.sp(0, 6))
	r.add_child(MN.tag("International duty", UI.GOLD, 18))
	if int(p.get("away", 0)) > 0:
		r.add_child(UI.lbl("Away now, back %s" % G.short_date(p.away), 18, UI.BLUE, "semi"))
	if ws.is_empty() and int(p.get("away", 0)) <= 0:
		r.add_child(UI.lbl("No call-ups expected", 18, UI.MUTED, "semi"))
	for w in ws:
		r.add_child(UI.wrap("%s, %s to %s" % [w.name, G.short_date(w.start), G.short_date(w.end)], 17, UI.BLUE))


func _stats(h: HBoxContainer, p: Dictionary):
	var s = G.s
	var rp = pane(0, 3)
	h.add_child(rp[0])
	var r2 = rp[1]
	r2.add_child(MN.tag("Batting", UI.GOLD, 18))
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
		r2.add_child(UI.lbl("No matches yet", 18, UI.MUTED, "semi"))
	if not p.get("honours", []).is_empty():
		r2.add_child(UI.sp(0, 8))
		r2.add_child(MN.tag("Honours", UI.GOLD, 18))
		for hn in p.honours.slice(-8):
			r2.add_child(UI.wrap("★ " + str(hn), 17, UI.TEXT))
	if p.style != "":
		var bp = [null, r2]       # batting and bowling one above the other: side by side they ran past the edge
		r2.add_child(UI.sp(0, 10))
		bp[1].add_child(MN.tag("Bowling", UI.GOLD, 18))
		var ww = [-50, -40, -48, -60, -50, -60]
		bp[1].add_child(UI.trow(["Year", "Ov", "Wkts", "Best", "Avg", "Econ"], ww, {"head": true}))
		for y in years:
			var st = p.st[y]
			if st.bb == 0:
				continue
			var avg2 = "%.1f" % (float(st.rc) / st.wk) if st.wk > 0 else "-"
			bp[1].add_child(UI.trow([str(y), "%d" % (st.bb / 6), str(st.wk), "%d/%d" % [st.best[0], st.best[1]], avg2, "%.2f" % (st.rc * 6.0 / st.bb)], ww))


func _training(h: HBoxContainer, p: Dictionary):
	# one focus per player (real cricket skills), the intensity, progress to the next point, and rest
	var t = FT.train(p)
	var lp = UI.panel(MN.PANEL, 16, 20, 14)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v = UI.vb(6)
	lp.add_child(v)
	h.add_child(lp)
	v.add_child(MN.tag("Training focus", UI.GOLD, 18))
	for grp in [["Batting", "bat"], ["Bowling", "bowl"], ["Fielding and fitness", "field"]]:
		v.add_child(UI.caps(grp[0], 14, UI.MUTED))
		var g = GridContainer.new()
		g.columns = 4
		g.add_theme_constant_override("h_separation", 6)
		g.add_theme_constant_override("v_separation", 6)
		for k in FT.FOCUS:
			var who = FT.FOCUS[k][2]
			if not (who == grp[1] or (grp[1] == "field" and who == "any")):
				continue
			if k == "keeping" and p.role != "WK":
				continue
			if who == "bowl" and p.style == "":
				continue
			var on = k == t.focus
			var b = UI.panel(UI.accent if on else Color(1, 1, 1, 0.05), 8, 8, 6, Color(UI.accent, 0.7) if on else UI.LINE)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var bl = UI.lbl(FT.focus_name(p, k), 16, UI.on_color(UI.accent) if on else UI.TEXT, "semi")
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			UI.fit(bl, 0.65)
			b.add_child(bl)
			var kk = k
			UI.tap(b, func():
				t.focus = kk
				t.prog = 0.0
				refresh(), true)
			g.add_child(b)
		v.add_child(g)
	var rp = UI.panel(MN.PANEL, 16, 20, 14)
	rp.custom_minimum_size = Vector2(380, 0)
	rp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var r = UI.vb(8)
	rp.add_child(r)
	h.add_child(rp)
	r.add_child(MN.tag("Intensity", UI.GOLD, 18))
	r.add_child(UI.seg(FT.INTENSITY, int(t.int), func(i):
		t.int = i
		refresh(), 16, 6))
	r.add_child(UI.wrap(FT.INT_NOTE[int(t.int)], 15, UI.DIM))
	r.add_child(UI.sp(0, 4))
	var keys = FT.FOCUS[t.focus][1]
	var cur = []
	for k in keys:
		cur.append("%s %d" % [W.R_NAMES[k], int(round(p.r[k]))])
	r.add_child(UI.kv("Working on", ", ".join(cur), UI.TEXT, 16))
	r.add_child(UI.kv("Next point", "%d%%" % int(float(t.get("prog", 0.0)) * 100), UI.GOLD, 16))
	r.add_child(UI.bar(float(t.get("prog", 0.0)), UI.GOLD, 12))
	r.add_child(UI.sp(0, 4))
	var fv = FT.fresh(p)
	r.add_child(UI.kv("Fitness", "%d%%" % int(fv), FT.colour(fv), 16))
	r.add_child(UI.bar(fv / 100.0, FT.colour(fv), 12))
	var gap = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_child(gap)
	var resting = p.get("rest", false)
	r.add_child(UI.btn("Resting: tap to end" if resting else "Rest him", func():
		p["rest"] = not resting
		refresh(), "secondary" if resting else "primary", "bed", 52))
	r.add_child(UI.wrap("Coaches, the training centre and young age speed up progress. A rested player recovers faster and the auto-pick leaves him out.", 14, UI.DIM))
