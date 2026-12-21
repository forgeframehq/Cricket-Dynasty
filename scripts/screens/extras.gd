extends "res://scripts/screens/screen.gd"
# Extras: one-time buys (Sudhi, 2026-12-19). The full career is free; adverts only as opt-in club perks (2026-12-21).
# Google Play Billing is not connected yet: buying stays locked until the products exist in Play Console.
# Test builds can unlock everything to try it.

const TEST_BUILD = true
const ITEMS = [
	["editor", "pencil", "In-game Editor", "Rename players, teams and nicknames, and change player ratings. Make the world your own.", "once"],
	["wheeler", "hand-coins", "Wheeler Dealer", "A tenth more purse at every auction, for every season of every career.", "once"],
	["perkpass", "sparkles", "Club Perks Pass", "Every club perk works straight away, with no advert and no daily limit. Cooldowns still apply.", "once"],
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
	lp.add_child(g)
	for i in ITEMS.size():
		var it = ITEMS[i]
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
