extends "res://scripts/screens/screen.gd"
# Extras: one-time buys (Sudhi, 2026-12-19). The full career is free; adverts only as opt-in club perks (2026-12-21).
# Google Play Billing is not connected yet: buying stays locked until the products exist in Play Console.
# Test builds can unlock everything to try it.

const TEST_BUILD = true
const PASS_PRICE = "₹149"     # suggested; the real price comes from Play Console once billing is connected
const ITEMS = [
	["perkpass", "sparkles", "Club Perks Pass", "Every club perk works straight away, with no advert and no daily limit. Cooldowns still apply.", "once"],
	["editor", "pencil", "In-game Editor", "Rename players, teams and nicknames, and change player ratings. Make the world your own.", "once"],
	["wheeler", "hand-coins", "Wheeler Dealer", "A tenth more purse at every auction, for every season of every career.", "once"],
	["boost_s", "wallet", "Purse Boost", "A one-off top-up of your current purse: 5% of the league cap.", "boost"],
	["boost_l", "banknote", "Big Purse Boost", "A one-off top-up of your current purse: 15% of the league cap.", "boost"],
	["looks", "shirt", "Kits and themes", "Extra kit designs and colour themes. Coming in a later update.", "soon"],
	["tip", "heart", "Buy the team a chai", "No extras, just a thank-you that keeps the updates coming.", "tip"],
]

var sel := 0


func build():
	chrome = false
	body.add_child(UI.topbar("Extras"))
	var h = panes()
	var lp = UI.panel(UI.CARD if UI.light else Color(1, 1, 1, 0.045), 16, 14, 12, UI.LINE)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var g = GridContainer.new()
	g.columns = 2
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	var lv = UI.vb(10)
	lp.add_child(lv)
	lv.add_child(_pass_hero())
	lv.add_child(g)
	for i in ITEMS.size():
		var it = ITEMS[i]
		if it[0] == "perkpass":
			continue
		var on = i == sel
		var c = UI.panel(Color(UI.accent, 0.18) if on else Color(1, 1, 1, 0.04), 12, 14, 10, Color(UI.accent, 0.7) if on else UI.LINE)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var ch = UI.hb(12)
		ch.add_child(UI.icon(it[1], 38, UI.accent))
		var cv = UI.vb(0)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_child(UI.lbl_fill(it[2], 22, UI.TEXT, "semi"))
		cv.add_child(UI.lbl_fill(_state(it), 15, UI.GREEN if G.owned(it[0]) else UI.MUTED, "semi"))
		ch.add_child(cv)
		c.add_child(ch)
		var ii = i
		UI.tap(c, func():
			sel = ii
			refresh(), true)
		g.add_child(c)
	h.add_child(lp)
	var rp = UI.panel(UI.CARD if UI.light else Color(1, 1, 1, 0.045), 16, 22, 18, UI.LINE)
	rp.custom_minimum_size = Vector2(440, 0)
	rp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var r = UI.vb(12)
	rp.add_child(r)
	var it = ITEMS[sel]
	if it[0] == "perkpass":
		_pass_panel(r)
		h.add_child(rp)
		return
	r.add_child(UI.icon(it[1], 64, UI.accent))
	r.add_child(UI.lbl(UI.t(it[2]).to_upper(), 34, UI.TEXT, "xbold"))
	r.add_child(UI.wrap(it[3], 20, UI.MUTED))
	var gap = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_child(gap)
	r.add_child(UI.wrap("The whole career is free. Adverts only play when you choose a club perk; extras are optional.", 16, UI.DIM))
	if it[4] == "soon":
		r.add_child(UI.btn("Coming soon", func(): pass, "secondary", "clock", 56))
	elif G.owned(it[0]) and it[4] == "once":
		if it[0] == "editor":
			r.add_child(UI.btn("Open the editor", func():
				if not G.active:
					UI.toast("Start or load a career first", UI.AMBER)
					return
				UI.main.open("editor"), "primary", "pencil", 56))
		else:
			r.add_child(UI.btn("Owned", func(): pass, "secondary", "check", 56))
	elif it[4] == "boost" and G.owned(it[0]):
		r.add_child(UI.btn("Use it now", func(): _use_boost(it[0]), "gold", "wallet", 56))
	else:
		r.add_child(UI.btn("On Google Play soon", func():
			UI.toast("Buying opens when the game is on Google Play", UI.AMBER), "secondary", "lock", 56))
		if TEST_BUILD:
			r.add_child(UI.btn("Unlock (test build)", func(): _unlock(it[0]), "ghost", "", 50))
	h.add_child(rp)


func _state(it: Array) -> String:
	if it[4] == "soon":
		return "Coming soon"
	if G.owned(it[0]):
		return "Ready to use" if it[4] == "boost" else "Owned"
	return "One-off" if it[4] == "boost" else ("Thank you!" if it[4] == "tip" else "One-time purchase")


func _unlock(id: String):
	var o = G.settings.get("owned", [])
	if not id in o:
		o.append(id)
	G.settings["owned"] = o
	G.save_settings()
	refresh()


func _use_boost(id: String):
	if not G.active:
		UI.toast("Start or load a career first", UI.AMBER)
		return
	var c = G.uc()
	var lg = G.s.leagues[c.lg]
	var add = int(lg.purse * G.BOOSTS[id] / 10000.0) * 10000
	c.purse += add
	var o = G.settings.get("owned", [])
	o.erase(id)
	G.settings["owned"] = o
	G.save_settings()
	G.save_game()
	UI.toast("%s added to your purse" % G.money(add), UI.GREEN)
	refresh()


func _pass_hero() -> Control:
	# the Club Perks Pass gets the big gold card on top (Sudhi: it should look like a great deal)
	var it = ITEMS[0]
	var owned = G.owned("perkpass")
	var on = sel == 0
	var p = UI.panel(Color(UI.GOLD, 0.22 if on else 0.14), 14, 18, 12, UI.GOLD)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h = UI.hb(14)
	h.add_child(UI.icon("sparkles", 46, UI.GOLD))
	var v = UI.vb(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top = UI.hb(10)
	top.add_child(UI.lbl("CLUB PERKS PASS", 26, UI.GOLD, "xbold"))
	top.add_child(UI.chip("BEST VALUE" if not owned else "OWNED", UI.GOLD if not owned else UI.GREEN, UI.on_color(UI.GOLD), 13))
	v.add_child(top)
	v.add_child(UI.lbl_fill("All 12 club perks, no adverts, no daily limit. Every season, every career, forever.", 16, UI.TEXT, "semi"))
	h.add_child(v)
	var pv = UI.vb(0)
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pr = UI.lbl("Owned" if owned else PASS_PRICE, 30, UI.GOLD, "xbold")
	pr.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pv.add_child(pr)
	if not owned:
		var once = UI.lbl("ONE TIME", 13, UI.MUTED, "xbold")
		once.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pv.add_child(once)
	h.add_child(pv)
	p.add_child(h)
	UI.tap(p, func():
		sel = 0
		refresh(), true)
	return p


func _pass_panel(r: VBoxContainer):
	var PK = load("res://scripts/perks.gd")
	var owned = G.owned("perkpass")
	var hd = UI.hb(10)
	hd.add_child(UI.icon("sparkles", 44, UI.GOLD))
	hd.add_child(UI.fit(UI.lbl_fill("CLUB PERKS PASS", 30, UI.GOLD, "xbold"), 0.7))
	r.add_child(hd)
	r.add_child(UI.wrap("Every perk works the moment you tap it.", 18, UI.TEXT))
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 2)
	for k in PK.PERKS:
		var row = UI.hb(6)
		row.add_child(UI.icon("check", 16, UI.GREEN))
		row.add_child(UI.fit(UI.lbl_fill(PK.PERKS[k][0].replace("Treatment with a ", ""), 14, UI.MUTED), 0.8))
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(row)
	r.add_child(g)
	r.add_child(UI.wrap("No adverts  ·  No daily limit  ·  Yours on every career", 15, UI.GOLD))
	var gap = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_child(gap)
	if owned:
		r.add_child(UI.btn("Owned: perks need no adverts", func(): pass, "secondary", "check", 56))
		return
	r.add_child(UI.lbl("One payment. No subscription.", 15, UI.DIM))
	r.add_child(UI.btn("Get the pass  ·  %s" % PASS_PRICE, func():
		UI.toast("Buying opens when the game is on Google Play", UI.AMBER), "gold", "sparkles", 58))
	if TEST_BUILD:
		r.add_child(UI.btn("Unlock (test build)", func(): _unlock("perkpass"), "ghost", "", 46))
