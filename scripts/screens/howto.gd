extends "res://scripts/screens/screen.gd"
# How to play: the game in six cards (replaces the old "How it works" panel on New career).

const PAGES = [
	["user", "Your job", "You are the head coach of a T20 franchise. The owner sets goals each season and the confidence meter shows how happy they are. Hit the goals and bigger franchises call. Let confidence run out and you are sacked."],
	["calendar", "The cricket year", "Every league runs on its own real calendar. Each year: keep your best players, rebuild at the auction, play the league, then the top sides go to the playoffs. League champions meet in the World Club Championship in October."],
	["hand-coins", "The auction", "Bid against the other franchises with your purse. Keep enough for a full squad of 18 to 25 players and watch the overseas limit. Players nobody buys come back cheaper, and your academy graduates go in at the lowest price."],
	["users", "Squad and game plan", "Pick your eleven: at most four overseas players. The Game Plan sets how each batter plays in each phase, who bowls which over, the field and the plans. It is used whenever a match is simmed."],
	["play", "Match day", "Play the match and make the calls at every over break, or sim it from Home. Swipe for the scorecard, stats and game plan. Tap Sim to jump to the next stop, or hold it to pick the over."],
	["dumbbell", "Between matches", "Training, fitness and rest keep players sharp. Hire coaches, a physio and a scout, upgrade the stadium and facilities, and sign sponsors. News and offers arrive in your inbox."],
]

var page := 0


func build():
	chrome = false
	body.add_child(UI.topbar("How to play"))
	var h = panes()
	var P = PAGES[page]
	var left = UI.panel(Color(UI.accent, 0.14), 18, 24, 20, Color(UI.accent, 0.4))
	left.custom_minimum_size = Vector2(330, 0)
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var lc = CenterContainer.new()
	var lv = UI.vb(14)
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_child(UI.icon(P[0], 120, UI.accent))
	var n = UI.lbl("%d / %d" % [page + 1, PAGES.size()], 26, UI.MUTED, "xbold")
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv.add_child(n)
	lc.add_child(lv)
	left.add_child(lc)
	h.add_child(left)
	var rp = UI.panel(UI.CARD if UI.light else Color(1, 1, 1, 0.045), 18, 28, 22, UI.LINE)
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var r = UI.vb(16)
	rp.add_child(r)
	r.add_child(UI.lbl(UI.t(P[1]).to_upper(), 44, UI.TEXT, "xbold"))
	r.add_child(UI.wrap(P[2], 26, UI.MUTED))
	var gap = Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.add_child(gap)
	var dots = UI.hb(8)
	for i in PAGES.size():
		var d = UI.panel(UI.accent if i == page else Color(1, 1, 1, 0.15), 6, 0, 0)
		d.custom_minimum_size = Vector2(34 if i == page else 12, 12)
		dots.add_child(d)
	r.add_child(dots)
	var foot = UI.hb(10)
	if page > 0:
		foot.add_child(UI.btn("Back", func():
			page -= 1
			refresh(), "secondary", "chevron-left", 56))
	var g2 = Control.new()
	g2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(g2)
	if page < PAGES.size() - 1:
		foot.add_child(UI.btn("Next", func():
			page += 1
			refresh(), "primary", "chevron-right", 56))
	else:
		foot.add_child(UI.btn("Got it", func(): UI.main.back(), "gold", "check", 56))
	r.add_child(foot)
	h.add_child(rp)
