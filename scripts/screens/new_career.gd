extends "res://scripts/screens/screen.gd"
# New career: your name and nation, then a league, then a franchise. The world is made up fresh each time
# (every team, player and ground is fictional); "New names" rolls a different one.

const W = preload("res://scripts/world.gd")
const NM = preload("res://scripts/names.gd")
const MN = preload("res://scripts/mn.gd")

const FACE = preload("res://scripts/widgets/face.gd")

# the steps of a new career
const S_YOU = 0
const S_SKILL = 1
const S_LG = 2
const S_CUS = 3
const S_CLUB = 4
const S_JOBS = 5
const TITLES = ["Head coach", "Coaching skills", "Pick a league", "Customise league", "Pick your franchise", "Job offers"]

const MONTHS = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

var step := 0
var world = null
var seed_v := 0
var lg_i := 0
var club_i := -1
var year := 2027
var swaps := {}   # classic franchise key -> id of the club it replaces (the "Customise league" step)
# your own franchise (Sudhi 2026-12-19): replaces one team, starts weak like a classic side
var own := {"place": "", "nick": "", "code": "", "c1": "1d4ed8", "c2": "f59e0b", "shape": 0, "emb": 3, "ground": "", "cid": -1}
var own_edit := false
const OWN_COLS = ["1d4ed8", "0ea5e9", "14b8a6", "16a34a", "84cc16", "eab308", "f59e0b", "ea580c", "dc2626", "be185d", "9333ea", "4c1d95", "0f172a", "64748b", "f8fafc", "7c2d12"]
# the head coach (Sudhi, 2026-12-19: an FM-style profile, so you can create a coach you like)
var fn := ""
var ln := ""
var mnat := "India"
var dob := [1984, 6, 15]
var face := {}
var badge := 3      # G.BADGES
var past := 2       # G.PASTS
var style := 0      # G.STYLES
var skills := {}    # G.COACH_SKILLS key -> 1..10
var diff := 1       # G.DIFFS
var unemployed := false
var offers := []


func build():
	chrome = false
	if world == null:
		_roll()
	if face.is_empty():
		face = FACE.default_face()
	if skills.is_empty():
		for k in G.COACH_SKILLS:
			skills[k] = 5
		_fit_points()
	body.add_child(UI.topbar("New career" if step == S_YOU else TITLES[step]))
	var h = panes()
	match step:
		S_YOU: _you(h)
		S_SKILL: _skills(h)
		S_LG: _leagues(h)
		S_CUS: _custom(h)
		S_CLUB: _clubs(h)
		S_JOBS: _jobs(h)


func _roll():
	var r = RandomNumberGenerator.new()
	seed_v = randi()
	r.seed = seed_v
	world = W.new_world(r, year)
	club_i = -1
	swaps = {}


func _rebuild():
	# the same world again from its seed, then every chosen classic swap applied in turn (so a swap can be undone)
	var r = RandomNumberGenerator.new()
	r.seed = seed_v
	world = W.new_world(r, year)
	for k in swaps:
		var F = _classic(k)
		if F.is_empty():
			continue
		var r2 = RandomNumberGenerator.new()
		r2.seed = seed_v + k.hash()
		W.revive(world, swaps[k], F, r2, year)
	if int(own.cid) >= 0 and own.place.strip_edges() != "" and own.nick.strip_edges() != "":
		var r3 = RandomNumberGenerator.new()
		r3.seed = seed_v + 77
		var code = own.code.strip_edges().to_upper()
		if code.length() < 2:
			code = (own.place.strip_edges().left(2) + own.nick.strip_edges().left(1)).to_upper()
		var F2 = {"key": code, "place": own.place.strip_edges(), "nick": own.nick.strip_edges(), "city": own.place.strip_edges(),
			"c1": "#" + own.c1, "c2": "#" + own.c2, "founded": year, "was": "your own franchise", "pre": 62, "str": 74}
		W.revive(world, int(own.cid), F2, r3, year)
		var c = world.clubs[int(own.cid)]
		c["crest"] = [int(own.shape), int(own.emb), 0]
		c["own"] = true
		if own.ground.strip_edges() != "":
			c.ground = own.ground.strip_edges()


func _classic(k: String) -> Dictionary:
	for lg in NM.CLASSICS:
		for F in NM.CLASSICS[lg]:
			if F.key == k:
				return F
	return {}


# ---------------------------------------------------------------- the head coach

func _profile() -> Dictionary:
	return {"name": ("%s %s" % [fn.strip_edges(), ln.strip_edges()]).strip_edges(), "fn": fn.strip_edges(), "ln": ln.strip_edges(),
		"nat": mnat, "dob": dob.duplicate(), "face": face.duplicate(), "badge": badge, "past": past, "style": style,
		"skills": skills.duplicate(), "diff": diff}


func _cred() -> int:
	# coaching record: the badge plus the playing past, 0..7. The biggest franchises want a strong one.
	return badge + past


func _rep() -> float:
	# starting reputation before the league is known (the league adds its own part)
	return 40.0 + G.BADGE_REP[badge] + G.PAST_REP[past]


func _points() -> int:
	# skill points to spread: more with a higher badge and a bigger playing past
	return G.COACH_SKILLS.size() * 5 + [-3, 0, 2, 4, 7][badge] + [0, 1, 2, 3][past]


func _used() -> int:
	var t = 0
	for k in skills:
		t += int(skills[k])
	return t


func _fit_points():
	# keep the spread inside the points the badge and past give (take from the biggest skill first)
	while _used() > _points():
		var best = ""
		for k in skills:
			if best == "" or skills[k] > skills[best]:
				best = k
		if skills[best] <= 1:
			break
		skills[best] -= 1


func _small_input(text: String, ph: String, cb: Callable) -> LineEdit:
	var le = UI.input(text, ph, cb)
	le.custom_minimum_size = Vector2(0, 54)
	le.add_theme_font_size_override("font_size", 22)
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return le


func _age() -> int:
	var a = year - 1 - int(dob[0])
	return a


func _option(items: Array, sel: int, cb: Callable, minw := 0) -> OptionButton:
	var ob = OptionButton.new()
	for it in items:
		ob.add_item(str(it))
	ob.select(clampi(sel, 0, items.size() - 1))
	ob.custom_minimum_size = Vector2(minw, 48)
	ob.add_theme_font_override("font", UI.fonts["semi"])
	ob.add_theme_font_size_override("font_size", 19)
	ob.get_popup().add_theme_font_size_override("font_size", 22)
	ob.item_selected.connect(cb)
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return ob


func _you(h: HBoxContainer):
	# left: who you are; right: your record and how you like to play
	var lv = _box(0, 8)
	h.add_child(lv[0])
	var v = lv[1]
	# names only: the face picker is gone (Sudhi 2026-12-19)
	var top = UI.hb(14)
	var nv = UI.vb(6)
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nv.add_child(UI.caps("Head coach", 16, UI.accent))
	nv.add_child(_small_input(fn, "First name", func(t): fn = t))
	nv.add_child(_small_input(ln, "Surname", func(t): ln = t))
	top.add_child(nv)
	v.add_child(top)
	v.add_child(UI.caps("Date of birth", 15, UI.MUTED))
	var dr = UI.hb(8)
	var days = []
	for i in 31:
		days.append(str(i + 1))
	var years = []
	for y in range(year - 75, year - 23):
		years.append(str(y))
	dr.add_child(_option(days, int(dob[2]) - 1, func(i): dob[2] = i + 1))
	dr.add_child(_option(MONTHS, int(dob[1]) - 1, func(i): dob[1] = i + 1))
	dr.add_child(_option(years, int(dob[0]) - (year - 75), func(i):
		dob[0] = year - 75 + i
		refresh()))
	var al = UI.lbl("Age %d" % _age(), 18, UI.TEXT, "semi")
	dr.add_child(al)
	v.add_child(dr)
	v.add_child(UI.caps("Nationality", 15, UI.MUTED))
	var nr = UI.panel(Color(1, 1, 1, 0.05), 10, 12, 8, UI.LINE)
	var nh = UI.hb(10)
	nh.add_child(UI.flag(mnat, 32))
	nh.add_child(UI.lbl_fill(mnat, 20, UI.TEXT, "semi"))
	nh.add_child(UI.lbl("ANY NATION  ▾", 14, UI.accent, "xbold"))
	nr.add_child(nh)
	UI.tap(nr, _nation_sheet, true)
	v.add_child(nr)
	# quick picks: the cricket nations
	var g = GridContainer.new()
	g.columns = 4
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 5)
	g.add_theme_constant_override("v_separation", 5)
	for n in NM.NATS.keys():
		var on = n == mnat
		var b = UI.panel(Color(UI.accent, 0.22) if on else Color(1, 1, 1, 0.04), 8, 8, 3, Color(UI.accent, 0.7) if on else UI.LINE)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bh = UI.hb(6)
		bh.add_child(UI.flag(n, 22))
		var bl = UI.lbl_fill(n, 15, UI.TEXT if on else UI.MUTED, "semi")
		UI.fit(bl, 0.7)
		bh.add_child(bl)
		b.add_child(bh)
		var nn = n
		UI.tap(b, func():
			mnat = nn
			refresh(), true)
		g.add_child(b)
	v.add_child(g)

	var rv = _box(0, 6)
	h.add_child(rv[0])
	var r = rv[1]
	r.add_child(UI.caps("Coaching badge", 15, UI.accent))
	r.add_child(UI.seg(G.BADGES, badge, func(i):
		badge = i
		_fit_points()
		refresh(), 15, 7))
	r.add_child(UI.lbl_fill(G.BADGE_NOTE[badge], 15, UI.DIM))
	r.add_child(UI.caps("Playing past", 15, UI.accent))
	r.add_child(UI.seg(G.PASTS, past, func(i):
		past = i
		_fit_points()
		refresh(), 15, 7))
	r.add_child(UI.lbl_fill(G.PAST_NOTE[past], 15, UI.DIM))
	r.add_child(UI.caps("Coaching style", 15, UI.accent))
	var sg = GridContainer.new()
	sg.columns = 3
	sg.add_theme_constant_override("h_separation", 5)
	sg.add_theme_constant_override("v_separation", 5)
	for i in G.STYLES.size():
		var on = i == style
		var b = UI.panel(UI.accent if on else Color(1, 1, 1, 0.04), 8, 8, 5, Color(UI.accent, 0.7) if on else UI.LINE)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sl = UI.lbl(G.STYLES[i], 15, UI.on_color(UI.accent) if on else UI.MUTED, "semi")
		sl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.fit(sl, 0.7)
		b.add_child(sl)
		var ii = i
		UI.tap(b, func():
			style = ii
			refresh(), true)
		sg.add_child(b)
	r.add_child(sg)
	r.add_child(UI.lbl_fill(G.STYLE_NOTE[style], 15, UI.DIM))
	var gap = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_child(gap)
	var sr = UI.hb(10)
	sr.add_child(UI.lbl("Starting reputation", 16, UI.MUTED))
	sr.add_child(UI.sp())
	sr.add_child(UI.stars(_rep() + 14.0, 20))
	r.add_child(sr)
	r.add_child(UI.btn("Next: coaching skills", func():
		if fn.strip_edges() == "" or ln.strip_edges() == "":
			UI.toast("Type your first name and surname", UI.AMBER)
			return
		step = S_SKILL
		refresh(), "primary", "chevron-right", 54))


func _look_sheet():
	UI.sheet("Your look", func(v):
		var fw = FACE.new()
		fw.custom_minimum_size = Vector2(150, 150)
		fw.setup(face)
		var c = CenterContainer.new()
		c.add_child(fw)
		v.add_child(c)
		var g = GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 6)
		for k in FACE.OPTS:
			var row = UI.hb(6)
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(UI.lbl_fill(FACE.LABELS[k], 18, UI.MUTED))
			var kk = k
			var val = UI.lbl("", 18, UI.TEXT, "semi")
			var show = func():
				var o = FACE.OPTS[kk][int(face.get(kk, 0))]
				val.text = o if not (o is String and o.length() == 6 and o.is_valid_hex_number()) else "%d / %d" % [int(face.get(kk, 0)) + 1, FACE.OPTS[kk].size()]
			show.call()
			var step_f = func(d):
				face[kk] = posmod(int(face.get(kk, 0)) + d, FACE.OPTS[kk].size())
				fw.setup(face)
				show.call()
			row.add_child(UI.btn("", func(): step_f.call(-1), "secondary", "chevron-left", 44))
			val.custom_minimum_size = Vector2(110, 0)
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(val)
			row.add_child(UI.btn("", func(): step_f.call(1), "secondary", "chevron-right", 44))
			g.add_child(row)
		v.add_child(g)
		var br = UI.hb(10)
		br.add_child(UI.btn("Random", func():
			face = FACE.random(randi())
			UI.close_sheet()
			_look_sheet(), "secondary", "", 54))
		br.add_child(UI.btn("Done", func():
			UI.close_sheet()
			refresh(), "primary", "check", 54))
		v.add_child(br))


func _nation_sheet():
	UI.sheet("Nationality", func(v):
		var list = UI.vb(2)
		var fill = func(q: String):
			for ch in list.get_children():
				ch.queue_free()
			var ql = q.strip_edges().to_lower()
			var names = NM.NATS.keys() + NM.COUNTRIES.filter(func(n): return not NM.NATS.has(n)) if ql == "" else NM.COUNTRIES.filter(func(n): return ql in n.to_lower())
			for n in names:
				var row = UI.panel(Color(UI.accent, 0.2) if n == mnat else Color(0, 0, 0, 0), 8, 12, 6)
				var rh = UI.hb(12)
				rh.add_child(UI.flag(n, 30))
				rh.add_child(UI.lbl_fill(n, 21, UI.TEXT, "semi"))
				row.add_child(rh)
				var nn = n
				UI.tap(row, func():
					mnat = nn
					UI.close_sheet()
					refresh())
				list.add_child(row)
		var search = UI.input("", "Search any nation", func(t): fill.call(t))
		search.custom_minimum_size = Vector2(0, 58)
		v.add_child(search)
		v.add_child(UI.caps("Cricket nations first, then every other country", 14, UI.DIM))
		v.add_child(list)
		fill.call(""))


func _skills(h: HBoxContainer):
	var lv = _box(0, 6)
	h.add_child(lv[0])
	var v = lv[1]
	var head = UI.hb(8)
	head.add_child(UI.caps("Coaching skills", 16, UI.accent))
	head.add_child(UI.sp())
	var left = _points() - _used()
	head.add_child(UI.lbl("%d point%s left" % [left, "" if left == 1 else "s"], 17, UI.GOLD if left > 0 else UI.MUTED, "xbold"))
	v.add_child(head)
	for k in G.COACH_SKILLS:
		var row = UI.panel(Color(1, 1, 1, 0.035), 8, 10, 4, UI.LINE)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var rh = UI.hb(8)
		var tv = UI.vb(-2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl_fill(G.COACH_SKILLS[k][0], 19, UI.TEXT, "semi"))
		var nl = UI.lbl_fill(G.COACH_SKILLS[k][1], 14, UI.DIM)
		tv.add_child(nl)
		rh.add_child(tv)
		var kk = k
		rh.add_child(UI.btn("", func():
			if skills[kk] > 1:
				skills[kk] -= 1
				refresh(), "secondary", "minus", 44))
		var val = UI.lbl(str(skills[k]), 24, UI.TEXT, "xbold")
		val.custom_minimum_size = Vector2(34, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rh.add_child(val)
		rh.add_child(UI.btn("", func():
			if skills[kk] < 10 and _used() < _points():
				skills[kk] += 1
				refresh(), "secondary", "plus", 44))
		row.add_child(rh)
		v.add_child(row)
	v.add_child(UI.lbl_fill("Points come from your badge and playing past. Each skill runs from 1 to 10.", 14, UI.DIM))

	var rv = _box(0, 6)
	h.add_child(rv[0])
	var r = rv[1]
	r.add_child(UI.caps("Difficulty", 16, UI.accent))
	r.add_child(UI.seg(G.DIFFS, diff, func(i):
		diff = i
		refresh(), 16, 8))
	r.add_child(UI.wrap(G.DIFF_NOTE[diff], 15, UI.DIM))
	r.add_child(UI.sp(0, 4))
	r.add_child(UI.caps("How to start", 16, UI.accent))
	for i in 2:
		var on = (i == 1) == unemployed
		var card = UI.panel(Color(UI.accent, 0.18) if on else Color(1, 1, 1, 0.035), 10, 12, 8, Color(UI.accent, 0.7) if on else UI.LINE)
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var cv = UI.vb(0)
		cv.add_child(UI.lbl_fill(["Pick any franchise", "Start unemployed"][i], 20, UI.TEXT, "semi"))
		cv.add_child(UI.wrap(["Choose a league and take the job you want.",
			"No club yet. Franchises that fit your reputation make you offers, and you choose one. A strong badge and past bring bigger offers."][i], 15, UI.DIM))
		card.add_child(cv)
		var ii = i
		UI.tap(card, func():
			unemployed = ii == 1
			refresh(), true)
		r.add_child(card)
	var foot = UI.hb(10)
	foot.add_child(UI.btn("Back", func():
		step = S_YOU
		refresh(), "secondary", "chevron-left", 54))
	var nb = UI.btn("See the offers" if unemployed else "Next: pick a league", func():
		if unemployed:
			offers = _make_offers()
			step = S_JOBS
		else:
			step = S_LG
		refresh(), "primary", "chevron-right", 54)
	nb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(nb)
	r.add_child(foot)


func _club_rep(c: Dictionary) -> float:
	return float(c.get("rep", 60.0))


func _make_offers() -> Array:
	# franchises from every league whose standing fits the coach's reputation: the better the record, the bigger the clubs
	var rep = _rep() + 18.0
	var all = world.clubs.filter(func(c): return _club_rep(c) <= rep + 4.0)
	if all.size() < 4:
		all = world.clubs.duplicate()
		all.sort_custom(func(a, b): return _club_rep(a) < _club_rep(b))
		all = all.slice(0, 6)
	all.shuffle()
	all.sort_custom(func(a, b): return _club_rep(a) > _club_rep(b))
	var out = []
	var lgs = {}
	for c in all:
		if out.size() >= 4:
			break
		if lgs.get(c.lg, 0) >= 2:
			continue
		lgs[c.lg] = lgs.get(c.lg, 0) + 1
		out.append(c.id)
	return out


func _jobs(h: HBoxContainer):
	var lv = _box(0, 6)
	h.add_child(lv[0])
	var v = lv[1]
	v.add_child(UI.caps("Franchises that want to talk to you", 16, UI.accent))
	for cid in offers:
		var c = world.clubs[cid]
		var L = world.leagues[c.lg]
		var on = cid == club_i
		var r = UI.panel(Color(UI.accent, 0.18) if on else Color(1, 1, 1, 0.035), 10, 12, 6, Color(UI.accent, 0.7) if on else UI.LINE)
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var rh = UI.hb(12)
		rh.add_child(UI.badge(c, 54))
		var tv = UI.vb(-2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.fit(UI.lbl(c.name, 22, UI.TEXT, "semi"), 0.7))
		var sub = UI.hb(6)
		sub.add_child(UI.flag(L.country, 20))
		sub.add_child(UI.lbl_fill(L.name, 15, UI.MUTED))
		tv.add_child(sub)
		rh.add_child(tv)
		rh.add_child(UI.ovr(int(_strength(c)), 18))
		r.add_child(rh)
		var idx = cid
		UI.tap(r, func():
			club_i = idx
			lg_i = c.lg
			refresh())
		v.add_child(r)
	var rv = _box(420, 8)
	h.add_child(rv[0])
	var d = rv[1]
	d.add_child(UI.caps("Your record", 16, UI.accent))
	d.add_child(UI.kv("Coaching badge", G.BADGES[badge], UI.TEXT, 17))
	d.add_child(UI.kv("Playing past", G.PASTS[past], UI.TEXT, 17))
	d.add_child(UI.kv("Style", G.STYLES[style], UI.TEXT, 17))
	d.add_child(UI.wrap("Offers come from franchises whose standing fits your reputation. Win things and the bigger names will call.", 15, UI.DIM))
	var gap = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.add_child(gap)
	d.add_child(UI.btn("Ask around again", func():
		offers = _make_offers()
		club_i = -1
		refresh(), "secondary", "", 50))
	var foot = UI.hb(10)
	foot.add_child(UI.btn("Back", func():
		step = S_SKILL
		refresh(), "secondary", "chevron-left", 54))
	var tb = UI.btn("Take the job", func():
		if club_i < 0:
			UI.toast("Pick one of the offers", UI.AMBER)
			return
		_start(), "gold", "check", 54)
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(tb)
	d.add_child(foot)


# Every league is its own competition, treated with the same respect (Sudhi, 2026-12-19): plain facts, no tiers
const LG_INFO = {
	"GTL": ["Late March to the end of May", "Ten franchises across India, from Mumbai and Chennai to Lucknow and Ahmedabad."],
	"SCS": ["Mid-December to late January", "Summer nights in Australia's cities through Christmas and New Year."],
	"NLT": ["Late July to the end of August", "Eight sides across England and Wales in the height of summer."],
	"ICT": ["Mid-August to late September", "Island to island across the Caribbean, from Trinidad to Jamaica."],
	"ITL": ["Late March to early May", "Eight franchises across Pakistan, from Lahore and Karachi to Peshawar and Quetta."],
	"DLT": ["December to early January", "Six franchises in Dubai, Abu Dhabi and Sharjah, with the most overseas players."],
	"RCT": ["Late December to late January", "Six franchises from Cape Town to Durban in the South African summer."],
	"PTL": ["Late December to late January", "Five franchises across Bangladesh, from Dhaka to Sylhet."],
	"LBT": ["Mid-June to mid-July", "Six franchises coast to coast across the United States."],
	"SER": ["Mid-July to early August", "Five franchises across Sri Lanka, from Jaffna to Galle."],
	"SAS": ["Mid-December to the end of January", "Six provincial sides across New Zealand through the summer."],
}


func _box(w := 0.0, sep := 8) -> Array:
	# a card that does not scroll: pages here are made to fit the screen
	var p = UI.panel(UI.CARD if UI.light else Color(1, 1, 1, 0.045), 14, 16, 12, UI.LINE)
	var v = UI.vb(sep)
	p.add_child(v)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if w > 0:
		p.custom_minimum_size = Vector2(w, 0)
	else:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return [p, v]


func _leagues(h: HBoxContainer):
	# eleven leagues: a grid of tiles that fits without scrolling, and the chosen one in full on the right
	if lg_i < 0 or lg_i >= world.leagues.size():
		lg_i = 0
	var gb = _box(0, 8)
	gb[0].size_flags_stretch_ratio = 1.5
	h.add_child(gb[0])
	gb[1].add_child(UI.caps("Pick a league", 16, UI.accent))
	var grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	gb[1].add_child(grid)
	for li in world.leagues.size():
		var L = world.leagues[li]
		var on = li == lg_i
		var t = UI.panel(Color(UI.accent, 0.22) if on else Color(1, 1, 1, 0.05), 10, 10, 6, Color(UI.accent, 0.8) if on else UI.LINE)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var r = UI.hb(10)
		r.add_child(UI.flag(L.country, 34))
		var tv = UI.vb(0)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.add_child(UI.fit(UI.lbl(L.name, 18, UI.TEXT, "bold"), 0.6))
		tv.add_child(UI.fit(UI.lbl(L.country, 14, UI.MUTED), 0.7))
		r.add_child(tv)
		t.add_child(r)
		var idx = li
		UI.tap(t, func():
			lg_i = idx
			refresh())
		grid.add_child(t)
	var L = world.leagues[lg_i]
	var info = LG_INFO.get(L.short, ["", ""])
	var bx = _box(0, 6)
	h.add_child(bx[0])
	var v = bx[1]
	var top = UI.hb(10)
	top.add_child(UI.flag(L.country, 36))
	top.add_child(UI.caps(L.country, 16, UI.MUTED))
	v.add_child(top)
	v.add_child(UI.fit(UI.lbl(L.name, 26, UI.TEXT, "xbold"), 0.6))
	v.add_child(UI.wrap(info[1], 16, UI.MUTED))
	v.add_child(UI.kv("Teams", str(L.clubs.size()), UI.TEXT, 17))
	v.add_child(UI.kv("Season", info[0], UI.TEXT, 17))
	v.add_child(UI.kv("Purse", G_money(L.purse), UI.TEXT, 17))
	v.add_child(UI.kv("Overseas", "%d in the XI, %d in the squad" % [L.overseas_xi, L.overseas_squad], UI.TEXT, 17))
	if not L.champions.is_empty():
		var ch = L.champions[-1]
		# the champions by name: nobody knows the crests yet (Sudhi 2026-12-19)
		var cr = UI.hb(8)
		cr.add_child(UI.lbl("Champions %d" % ch[0], 17, UI.MUTED))
		cr.add_child(UI.badge(world.clubs[ch[1]], 28))
		var cn = UI.lbl(world.clubs[ch[1]].name, 18, UI.GOLD, "semi")
		cn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cr.add_child(UI.fit(cn, 0.7))
		v.add_child(cr)
	# the franchises, each crest with its name
	var cg = GridContainer.new()
	cg.columns = 2
	cg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cg.add_theme_constant_override("h_separation", 14)
	cg.add_theme_constant_override("v_separation", 2)
	for cid in L.clubs:
		var cc = world.clubs[cid]
		var rr = UI.hb(6)
		rr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rr.add_child(UI.badge(cc, 26))
		var nl = UI.lbl(cc.name, 16, UI.TEXT)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rr.add_child(UI.fit(nl, 0.7, cc.nick))
		cg.add_child(rr)
	v.add_child(cg)
	var cus = UI.btn("Customise league teams", func():
		_pick_league()
		step = S_CUS
		refresh(), "secondary", "settings", 46)
	v.add_child(cus)
	v.add_child(UI.btn("Choose this league", func():
		var other = false
		for k in swaps:
			if int(world.clubs[swaps[k]].lg) != lg_i:
				other = true
		if other:
			swaps = {}
			_rebuild()
		club_i = -1
		step = S_CLUB
		refresh(), "primary", "chevron-right", 52))


func _pick_league():
	# moving to another league drops the customising done for the last one
	var other = false
	for k in swaps:
		if int(world.clubs[swaps[k]].lg) != lg_i:
			other = true
	if int(own.cid) >= 0 and int(world.clubs[int(own.cid)].lg) != lg_i:
		own.cid = -1
		other = true
	if other:
		swaps = {}
		_rebuild()
	club_i = -1


func _clubs(h: HBoxContainer):
	var L = world.leagues[lg_i]
	var lv = _box(540, 4)
	h.add_child(lv[0])
	var v = lv[1]
	var head = UI.hb(8)
	head.add_child(UI.caps(L.name, 17, UI.accent))
	head.add_child(UI.sp())
	var back = UI.chip("OTHER LEAGUES", Color(1, 1, 1, 0.06), UI.TEXT, 15)
	UI.tap(back, func():
		step = S_LG
		refresh(), true)
	head.add_child(back)
	var cus = UI.chip("CUSTOMISE", Color(1, 1, 1, 0.06), UI.TEXT, 15)
	UI.tap(cus, func():
		step = S_CUS
		refresh(), true)
	head.add_child(cus)
	var roll = UI.chip("NEW NAMES", Color(1, 1, 1, 0.06), UI.TEXT, 15)
	UI.tap(roll, func():
		_roll()
		refresh(), true)
	head.add_child(roll)
	v.add_child(head)
	var ids = L.clubs.duplicate()
	ids.sort_custom(func(a, b): return _strength(world.clubs[a]) > _strength(world.clubs[b]))
	# rows share the card's height, so the whole league fits without scrolling
	var rh = 30.0
	for cid in ids:
		var c = world.clubs[cid]
		var on = cid == club_i
		var r = UI.panel(Color(UI.accent, 0.18) if on else Color(0, 0, 0, 0), 8, 10, 0, Color(UI.accent, 0.6) if on else UI.LINE)
		r.custom_minimum_size = Vector2(0, rh)
		r.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var rh2 = UI.hb(10)
		rh2.add_child(UI.badge(c, 34 if ids.size() > 8 else 40))
		var nm = UI.lbl(c.name, 20, UI.TEXT, "semi")
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(nm, 0.75)
		rh2.add_child(nm)
		var t = c.get("titles", []).size()
		if t > 0:
			rh2.add_child(UI.lbl("%d title%s" % [t, "" if t == 1 else "s"], 14, UI.GOLD, "semi"))
		if _locked(ids, cid):
			rh2.add_child(UI.icon("lock", 18, UI.DIM))
		rh2.add_child(UI.ovr(int(_strength(c)), 18))
		r.add_child(rh2)
		var idx = cid
		UI.tap(r, func():
			club_i = idx
			refresh())
		v.add_child(r)
	var dv = _box(0, 8)
	h.add_child(dv[0])
	var d = dv[1]
	if club_i < 0:
		d.add_child(UI.caps("Pick a franchise", 18, UI.MUTED))
		d.add_child(UI.wrap("The number is the strength of the players already under contract. Weaker squads have more to spend at the auction, and the owner expects less.", 19, UI.DIM))
		return
	var c = world.clubs[club_i]
	var top = UI.hb(14)
	top.add_child(UI.badge(c, 72))
	var tv2 = UI.vb(-2)
	tv2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv2.add_child(UI.fit(UI.lbl(c.name, 30, UI.TEXT, "xbold"), 0.6))
	tv2.add_child(UI.lbl_fill("%s  ·  founded %d" % [c.ground, int(c.get("founded", year))], 16, UI.MUTED))
	if c.has("classic"):
		tv2.add_child(UI.lbl_fill("Classic franchise: %s" % c.classic, 14, UI.GOLD))
	top.add_child(tv2)
	d.add_child(top)
	var core = c.players.map(func(pid): return world.players[pid])
	# the first season: only the players the franchise really retained stay, with the real purse left
	var ret = W.STARS.RETAINED_2027.get(str(c.get("key", "")), []) if W.STARS.ENABLED and year == 2027 else []
	if not ret.is_empty():
		core = core.filter(func(p): return "%s %s" % [p.fn, p.ln] in ret)
	core.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	var spent = 0
	for p in core:
		spent += p.price
	var purse_left = max(L.purse - spent, int(L.purse * 0.1))
	if not ret.is_empty():
		purse_left = int(L.purse * W.STARS.PURSE_LEFT_2027[c.key] / 125.0)
	# the owner's top-up: every side can fill its squad and still buy a star (G.fair_purse)
	purse_left = max(purse_left, int((max(0, G.SQUAD_MAX - core.size()) + G.PURSE_MARQUEE) * L.purse / 125.0))
	# facts in one row of tiles
	var facts = UI.hb(8)
	for f in [["Retained" if not ret.is_empty() else "Players", "%d" % core.size(), UI.TEXT], ["Auction purse", G_money(purse_left), UI.GREEN],
			["Titles", str(c.get("titles", []).size()), UI.GOLD], ["Stadium", "level %d" % c.fac.stadium, UI.TEXT]]:
		var tile = UI.panel(Color(0, 0, 0, 0.04), 8, 10, 6)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tvv = UI.vb(-4)
		tvv.add_child(UI.caps(f[0], 13, UI.MUTED))
		tvv.add_child(UI.fit(UI.lbl(f[1], 22, f[2], "xbold"), 0.7))
		tile.add_child(tvv)
		facts.add_child(tile)
	d.add_child(facts)
	d.add_child(UI.caps("Key players", 15, UI.accent))
	var kg = GridContainer.new()
	kg.columns = 2
	kg.add_theme_constant_override("h_separation", 18)
	kg.add_theme_constant_override("v_separation", 4)
	for p in core.slice(0, 6):
		var rr = UI.hb(8)
		rr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rr.add_child(UI.flag(p.nat, 22))
		var pn = UI.lbl("%s %s" % [p.fn, p.ln], 17, UI.TEXT)
		pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.fit(pn, 0.75)
		rr.add_child(pn)
		rr.add_child(UI.lbl(W.role_label(p), 14, MN.role_ink(p), "xbold"))
		rr.add_child(UI.ovr(W.ovr(p), 15))
		kg.add_child(rr)
	d.add_child(kg)
	var sp = Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d.add_child(sp)
	d.add_child(UI.caps("Team nickname (tap to change)", 14, UI.MUTED))
	var row2 = UI.hb(10)
	var nm2 = UI.input(c.nick, "Nickname", func(t):
		var tt = t.strip_edges()
		if tt != "":
			c.nick = tt
			c.name = "%s %s" % [c.get("place", c.city), tt]
			c.short = W._short(c.get("place", c.city), tt))
	nm2.custom_minimum_size = Vector2(0, 54)
	nm2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(nm2)
	d.add_child(row2)
	if _locked(ids, club_i):
		d.add_child(UI.wrap("The owner wants a stronger coaching record for this job: %s. Raise your badge or playing past, or start somewhere smaller and earn the call." % ["Level 3 with a domestic playing career, or better", "Level 2 with a domestic playing career, or better", "Level 1 with a domestic playing career, or better"][ids.find(club_i)], 15, UI.AMBER))
		return
	d.add_child(UI.btn("Continue", _start, "gold", "chevron-right"))


func _custom(h: HBoxContainer):
	# optional: bring back classic franchises of this league, each one taking the place of a current team, or make
	# your own franchise
	if own_edit:
		_own_editor(h)
		return
	var L = world.leagues[lg_i]
	var cl = NM.CLASSICS.get(L.short, [])
	var taken = {}
	for k in swaps:
		taken[swaps[k]] = k
	var n = cl.size()
	var cols = 3 if n > 4 else max(2, n)
	var grid = GridContainer.new()
	grid.columns = cols
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	var outer = UI.vb(10)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var intro = UI.hb(10)
	intro.add_child(UI.flag(L.country, 30))
	var il = UI.lbl("%s  ·  Optional: bring back a classic franchise in place of a current team. Skip for the league as it is today." % L.name, 17, UI.MUTED)
	il.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.fit(il, 0.65)
	intro.add_child(il)
	outer.add_child(intro)
	outer.add_child(grid)
	for F in cl:
		var on = swaps.has(F.key)
		var bx = _box(0, 6)
		var p = bx[0]
		var v = bx[1]
		if on:
			p.get_theme_stylebox("panel").border_color = Color(UI.GOLD, 0.9)
			p.get_theme_stylebox("panel").set_border_width_all(2)
		var top = UI.hb(12)
		var preview = {"name": "%s %s" % [F.place, F.nick], "short": F.key, "c1": F.c1, "c2": F.c2}
		if on:
			preview = world.clubs[swaps[F.key]]
		top.add_child(UI.badge(preview, 56))
		var tv = UI.vb(-2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.fit(UI.lbl("%s %s" % [F.place, F.nick], 22, UI.TEXT, "xbold"), 0.6))
		tv.add_child(UI.lbl_fill("%s  ·  founded %d" % [F.city, F.founded], 15, UI.MUTED))
		top.add_child(tv)
		v.add_child(top)
		v.add_child(UI.wrap("Inspired by the " + F.was, 15, UI.DIM))
		var gap = Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(gap)
		var row = UI.hb(8)
		row.add_child(UI.lbl("Replaces", 15, UI.MUTED, "semi"))
		var ob = OptionButton.new()
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ob.custom_minimum_size = Vector2(0, 46)
		ob.fit_to_longest_item = false      # its width follows the card, not the longest club name
		ob.clip_text = true
		ob.add_theme_font_override("font", UI.fonts["semi"])
		ob.add_theme_font_size_override("font_size", 16)
		ob.get_popup().add_theme_font_size_override("font_size", 22)
		ob.add_item("Nobody (not in the league)")
		var ids = []
		for cid in L.clubs:
			if taken.has(cid) and taken[cid] != F.key:
				continue
			if swaps.get(F.key, -1) == cid:
				ob.add_item("%s (in its place)" % F.place)
			else:
				ob.add_item(world.clubs[cid].name)
			ids.append(cid)
			if swaps.get(F.key, -1) == cid:
				ob.select(ids.size())
		var fk = F.key
		ob.item_selected.connect(func(i):
			if i <= 0:
				swaps.erase(fk)
			else:
				swaps[fk] = ids[i - 1]
			club_i = -1
			_rebuild()
			refresh())
		row.add_child(ob)
		v.add_child(row)
		grid.add_child(p)
	# your own franchise: a card like the classics
	var ob2 = _box(0, 6)
	if int(own.cid) >= 0:
		ob2[0].get_theme_stylebox("panel").border_color = Color(UI.GOLD, 0.9)
		ob2[0].get_theme_stylebox("panel").set_border_width_all(2)
	var ot = UI.hb(12)
	ot.add_child(UI.badge(_own_preview(), 56))
	var otv = UI.vb(-2)
	otv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	otv.add_child(UI.fit(UI.lbl("%s %s" % [own.place, own.nick] if own.place != "" else "Create your own franchise", 22, UI.TEXT, "xbold"), 0.6))
	otv.add_child(UI.lbl_fill(("Replaces %s" % world.clubs[int(own.cid)].get("was_name", world.clubs[int(own.cid)].name)) if int(own.cid) >= 0 else "Name, colours, crest and home ground", 15, UI.MUTED))
	ot.add_child(otv)
	ob2[1].add_child(ot)
	ob2[1].add_child(UI.wrap("Starts weak like a classic side: a squad from the released pool and a full purse.", 15, UI.DIM))
	var g3 = Control.new()
	g3.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ob2[1].add_child(g3)
	ob2[1].add_child(UI.btn("Edit" if int(own.cid) >= 0 else "Create", func():
		own_edit = true
		refresh(), "secondary", "", 46))
	grid.add_child(ob2[0])
	if cl.is_empty():
		outer.add_child(UI.wrap("This league has no classic franchises.", 18, UI.MUTED))
	var foot = UI.hb(10)
	foot.add_child(UI.btn("Back", func():
		step = S_LG
		refresh(), "secondary", "chevron-left", 52))
	var gap2 = Control.new()
	gap2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(gap2)
	if not swaps.is_empty() or int(own.cid) >= 0:
		foot.add_child(UI.btn("Standard league", func():
			swaps = {}
			own.cid = -1
			club_i = -1
			_rebuild()
			refresh(), "secondary", "", 52))
	foot.add_child(UI.btn("Next: pick your franchise", func():
		step = S_CLUB
		refresh(), "primary", "chevron-right", 52))
	outer.add_child(foot)
	h.add_child(outer)


func _own_preview() -> Dictionary:
	return {"name": "%s %s" % [own.place, own.nick], "short": "OWN", "c1": "#" + own.c1, "c2": "#" + own.c2,
		"crest": [int(own.shape), int(own.emb), 0]}


func _own_editor(h: HBoxContainer):
	# make your own franchise: name, code, colours, crest, home ground, and the team it replaces
	var L = world.leagues[lg_i]
	var lb = _box(0, 8)
	h.add_child(lb[0])
	var v = lb[1]
	v.add_child(UI.caps("Your franchise", 16, UI.accent))
	v.add_child(UI.caps("City or region", 14, UI.MUTED))
	v.add_child(_small_input(own.place, "e.g. Kochi", func(t): own.place = t))
	v.add_child(UI.caps("Nickname", 14, UI.MUTED))
	v.add_child(_small_input(own.nick, "e.g. Tuskers", func(t): own.nick = t))
	var r2 = UI.hb(10)
	var cv = UI.vb(4)
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(UI.caps("Short code (3 letters)", 14, UI.MUTED))
	var ci = _small_input(own.code, "e.g. KTK", func(t): own.code = t.to_upper())
	ci.max_length = 3
	cv.add_child(ci)
	r2.add_child(cv)
	var gv = UI.vb(4)
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gv.size_flags_stretch_ratio = 2.0
	gv.add_child(UI.caps("Home ground", 14, UI.MUTED))
	gv.add_child(_small_input(own.ground, "e.g. Backwaters Oval", func(t): own.ground = t))
	r2.add_child(gv)
	v.add_child(r2)
	v.add_child(UI.caps("Replaces", 14, UI.MUTED))
	var ob = OptionButton.new()
	ob.custom_minimum_size = Vector2(0, 46)
	ob.fit_to_longest_item = false
	ob.clip_text = true
	ob.add_theme_font_override("font", UI.fonts["semi"])
	ob.add_theme_font_size_override("font_size", UI.fs(18))
	ob.get_popup().add_theme_font_size_override("font_size", UI.fs(22))
	var taken = {}
	for k in swaps:
		taken[swaps[k]] = true
	var ids = []
	for cid in L.clubs:
		if taken.has(cid):
			continue
		ob.add_item(world.clubs[cid].name if cid != int(own.cid) else "(the team it replaced)")
		ids.append(cid)
		if cid == int(own.cid):
			ob.select(ids.size() - 1)
	if int(own.cid) < 0 and not ids.is_empty():
		ob.select(ids.size() - 1)
	v.add_child(ob)
	# right: colours and crest with a live preview
	var rb = _box(0, 8)
	h.add_child(rb[0])
	var w = rb[1]
	var pv = UI.hb(14)
	var bd = UI.badge(_own_preview(), 96)
	pv.add_child(bd)
	var pn = UI.lbl("%s %s" % [own.place, own.nick] if own.place != "" else "Your franchise", 24, UI.TEXT, "xbold")
	pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.add_child(UI.fit(pn, 0.6))
	w.add_child(pv)
	for side in [["Main colour", "c1"], ["Second colour", "c2"]]:
		w.add_child(UI.caps(side[0], 14, UI.MUTED))
		var cg = GridContainer.new()
		cg.columns = 8
		cg.add_theme_constant_override("h_separation", 6)
		cg.add_theme_constant_override("v_separation", 6)
		for col in OWN_COLS:
			var on = own[side[1]] == col
			var sw = UI.panel(Color("#" + col), 8, 0, 0, Color(UI.GOLD) if on else Color(1, 1, 1, 0.2))
			if on:
				sw.get_theme_stylebox("panel").set_border_width_all(3)
			sw.custom_minimum_size = Vector2(38, 34)
			var kk = side[1]
			var cc = col
			UI.tap(sw, func():
				own[kk] = cc
				refresh(), true)
			cg.add_child(sw)
		w.add_child(cg)
	w.add_child(UI.caps("Crest", 14, UI.MUTED))
	for row in [["Shape", "shape", 8], ["Emblem", "emb", 80]]:
		var rr = UI.hb(8)
		rr.add_child(UI.lbl_fill(row[0], 18, UI.TEXT, "semi"))
		var k2 = row[1]
		var n2 = row[2]
		for d in [-1, 1]:
			var dd = d
			var b = UI.btn("◀" if d < 0 else "▶", func():
				own[k2] = posmod(int(own[k2]) + dd, n2)
				if k2 == "emb" and int(own[k2]) == 37:
					own[k2] = posmod(int(own[k2]) + dd, n2)
				refresh(), "secondary", "", 42)
			b.custom_minimum_size.x = 64
			rr.add_child(b)
		w.add_child(rr)
	var g = Control.new()
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	w.add_child(g)
	var foot = UI.hb(10)
	foot.add_child(UI.btn("Cancel", func():
		own_edit = false
		refresh(), "secondary", "", 50))
	if int(own.cid) >= 0:
		foot.add_child(UI.btn("Remove", func():
			own.cid = -1
			own_edit = false
			club_i = -1
			_rebuild()
			refresh(), "secondary", "", 50))
	var g2 = Control.new()
	g2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(g2)
	foot.add_child(UI.btn("Save franchise", func():
		if own.place.strip_edges() == "" or own.nick.strip_edges() == "":
			UI.toast("Give it a city and a nickname", UI.AMBER)
			return
		own.cid = ids[ob.selected] if ob.selected >= 0 and ob.selected < ids.size() else -1
		own_edit = false
		club_i = -1
		_rebuild()
		refresh(), "primary", "check", 50))
	w.add_child(foot)


func _strength(c: Dictionary) -> float:
	var ps = c.players.map(func(pid): return W.ovr(world.players[pid]))
	ps.sort()
	ps.reverse()
	var n = min(11, ps.size())
	var t = 0.0
	for i in n:
		t += ps[i]
	return t / max(1, n)


func _locked(ids: Array, cid: int) -> bool:
	# the three biggest franchises in a league want a coaching record (badge + playing past)
	var rank = ids.find(cid)
	return rank >= 0 and rank < 3 and _cred() < [5, 4, 3][rank]


func G_money(v: int) -> String:
	return G.money(v)


func _start():
	G.slot = args.get("slot", 0)
	G.new_game(_profile(), world, club_i, year)
	G.build_index()
	G.save_game()
	UI.main.root("home")


func can_leave() -> bool:
	# back goes one step at a time: franchise -> customise -> league -> you
	if own_edit:
		own_edit = false
		refresh()
		return false
	if step > 0:
		step = S_SKILL if step == S_JOBS else (S_LG if step == S_CLUB else step - 1)
		refresh()
		return false
	return true
