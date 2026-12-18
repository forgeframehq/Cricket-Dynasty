extends "res://dev/mock.gd"
# Dev tool: a new look from scratch ("Match Night"), four key screens drawn full-screen with game data.
#   xvfb-run ... godot --path . --resolution 2400x1080 -- --mock2

const GROUND = preload("res://scripts/widgets/ground.gd")

const BG_TOP = Color("0c2219")
const BG_BOT = Color("030605")
const GOLDC = Color("ffc83d")
const BALL = Color("e5383b")
const INK = Color("f4f7f5")
const SOFT = Color("93a7a0")
const FAINT = Color("4f625b")
const PANEL = Color(1, 1, 1, 0.045)
const SK = 16.0          # the slant used everywhere

var club: Dictionary
var other: Dictionary
var tc: Color


func run(m):
	main = m
	var r = RandomNumberGenerator.new()
	r.seed = 7
	var w = W.new_world(r, 2027)
	G.new_game({"name": "Sudhi"}, w, w.leagues[0].clubs[2], 2027)
	club = G.uc()
	other = G.s.clubs[w.leagues[0].clubs[5]]
	tc = Color(club.c1)
	if tc.get_luminance() < 0.25:
		tc = tc.lightened(0.35)
	var ps = []
	for pid in G.s.pool:
		ps.append(G.s.players[pid])
	ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	var star = null
	for pid in G.s.players:
		if G.s.players[pid].ln == "Bumrha":
			star = G.s.players[pid]
	for v in [["n1_home", _home, _home_place, 0], ["n2_auction", _pool, _pool_place, 2], ["n3_player", _player, _player_place, 1], ["n4_match", _match, _match_place, 3]]:
		var b = Board.new()
		b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.set_meta("ps", ps)
		b.set_meta("pp", star)
		b.set_meta("tab", v[3])
		b.set_meta("name", v[0])
		b.painter = func(c): _frame(c); v[1].call(c)
		b.placer = func(c): _frame_place(c); v[2].call(c)
		main.add_child(b)
		await snap(v[0])
		b.queue_free()
	main.get_tree().quit()


# ---------------------------------------------------------------- the frame: background, score bug, dock

func _bg(c: Control):
	grad_rect(c, Rect2(Vector2.ZERO, c.size), BG_TOP, BG_BOT, false)
	# floodlight beams
	for k in 3:
		var x0 = c.size.x * (0.2 + k * 0.33)
		c.draw_colored_polygon(PackedVector2Array([Vector2(x0 - 30, -10), Vector2(x0 + 30, -10), Vector2(x0 + 260, c.size.y), Vector2(x0 - 140, c.size.y)]), Color(1, 1, 1, 0.022))
	# the boundary rope as a big arc low on the screen
	c.draw_arc(Vector2(c.size.x / 2, c.size.y * 2.1), c.size.y * 1.75, PI * 1.2, PI * 1.8, 96, Color(1, 1, 1, 0.05), 2, true)


func _frame(c: Control):
	_bg(c)
	if c.get_meta("name") == "n4_match":
		_match_frame(c)
		return
	var h = 56.0
	# score bug: franchise block
	para(c, Rect2(-SK, 10, 330, h - 14), SK, tc.darkened(0.1), tc.darkened(0.45))
	italic(c, Vector2(84, 42))
	txt(c, club.name.to_upper(), Vector2.ZERO, 24, Color.WHITE, "xbold")
	plain(c)
	para(c, Rect2(306, 10, 270, h - 14), SK, Color(0, 0, 0, 0.55))
	italic(c, Vector2(330, 39))
	txt(c, "SEASON 2027  ·  AUCTION SEASON", Vector2.ZERO, 17, SOFT, "xbold")
	plain(c)
	# right: inbox, purse, date
	var x = c.size.x - 16
	for seg in [["SUN 10 JAN", INK, 150], ["PURSE  $7.82M", GOLDC, 190], ["✉  3", INK, 80]]:
		x -= seg[2]
		para(c, Rect2(x, 10, seg[2] - 6, h - 14), SK, Color(0, 0, 0, 0.55))
		italic(c, Vector2(x + 22, 39))
		txt(c, seg[0], Vector2.ZERO, 19, seg[1], "xbold")
		plain(c)
	c.draw_circle(Vector2(c.size.x - 16 - 150 - 190 - 18, 18), 8, BALL)
	# dock
	var dy = c.size.y - 64
	c.draw_rect(Rect2(0, dy - 2, c.size.x, 66), Color(0, 0, 0, 0.55))
	c.draw_rect(Rect2(0, dy - 2, c.size.x, 2), Color(tc, 0.6))
	var tabs = ["HOME", "SQUAD", "AUCTION", "MATCHES", "LEAGUE", "CLUB"]
	var on = int(c.get_meta("tab"))
	var tx = 18.0
	var tw = (c.size.x - 18 - 300 - 18) / tabs.size()
	for i in tabs.size():
		var r = Rect2(tx + i * tw, dy + 8, tw - 8, 48)
		if i == on:
			para(c, Rect2(r.position.x, r.position.y - 10, r.size.x, r.size.y + 10), SK, tc, tc.darkened(0.3))
		italic(c, Vector2(r.position.x, r.position.y + 33 - (5 if i == on else 0)))
		txt(c, tabs[i], Vector2.ZERO, 24 if i == on else 21, Color.WHITE if i == on else SOFT, "xbold", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		plain(c)
	# the big NEXT button
	var nb = Rect2(c.size.x - 300, dy - 14, 290, 74)
	para(c, nb, 22, GOLDC, Color("f59e0b"))
	italic(c, nb.position + Vector2(34, 44))
	txt(c, "NEXT  ▶", Vector2.ZERO, 36, Color("1a1003"), "xbold")
	plain(c)
	txt(c, "AUCTION · 3 FEB", nb.position + Vector2(160, 30), 14, Color("1a1003", 0.7), "xbold")
	txt(c, "24 DAYS", nb.position + Vector2(160, 50), 14, Color("1a1003", 0.7), "xbold")


func _match_frame(c: Control):
	para(c, Rect2(-SK, 10, 520, 42), SK, Color(0, 0, 0, 0.6))
	italic(c, Vector2(24, 39))
	txt(c, "LEAGUE GAME 1  ·  %s v %s" % [club.short, other.short], Vector2.ZERO, 22, INK, "xbold")
	plain(c)
	var x = c.size.x - 16
	for seg in [["⏸  PAUSE", INK, 150], ["DEW ON", Color("7dd3fc"), 130], ["SEAM-FRIENDLY", Color("86efac"), 190], ["NIGHT", INK, 100]]:
		x -= seg[2]
		para(c, Rect2(x, 10, seg[2] - 6, 42), SK, Color(0, 0, 0, 0.55))
		italic(c, Vector2(x, 39))
		txt(c, seg[0], Vector2.ZERO, 19, seg[1], "xbold", HORIZONTAL_ALIGNMENT_CENTER, seg[2] - 6)
		plain(c)


func _frame_place(c: Control):
	if c.get_meta("name") == "n4_match":
		return
	var b = UI.badge(club, 52)
	b.position = Vector2(22, 4)
	c.add_child(b)


func body_rect(c: Control) -> Rect2:
	if c.get_meta("name") == "n4_match":
		return Rect2(18, 64, c.size.x - 36, c.size.y - 64 - 14)
	return Rect2(18, 66, c.size.x - 36, c.size.y - 66 - 84)


func label(c: Control, s: String, pos: Vector2, col := SOFT):
	italic(c, pos)
	txt(c, s, Vector2.ZERO, 16, col, "xbold")
	plain(c)


# ---------------------------------------------------------------- HOME

func _home(c: Control):
	var B = body_rect(c)
	var lw = B.size.x * 0.6
	# hero: up next
	var H = Rect2(B.position.x, B.position.y, lw, B.size.y * 0.66)
	para(c, H, 26, Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.02))
	label(c, "UP NEXT  ·  LEAGUE GAME 1", H.position + Vector2(36, 30), GOLDC)
	# the two sides
	var cy = H.position.y + H.size.y * 0.46
	italic(c, Vector2(H.position.x + 170, cy + 10))
	txt(c, club.nick.to_upper(), Vector2.ZERO, 40, INK, "xbold")
	plain(c)
	txt(c, "HOME  ·  4th last season", Vector2(H.position.x + 168, cy + 34), 15, SOFT, "semi")
	var vs = Rect2(H.position.x + lw / 2 - 40, cy - 34, 80, 64)
	para(c, vs, 14, BALL, BALL.darkened(0.3))
	italic(c, vs.position + Vector2(0, 46))
	txt(c, "VS", Vector2.ZERO, 40, Color.WHITE, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 80)
	plain(c)
	italic(c, Vector2(H.end.x - 170, cy + 10))
	rtxt(c, other.nick.to_upper(), Vector2.ZERO, 40, INK, "xbold")
	plain(c)
	rtxt(c, "%s  ·  2nd last season" % other.city, Vector2(H.end.x - 168, cy + 34), 15, SOFT, "semi")
	# conditions strip
	var chips = [["SAT 20 MAR", INK], ["NIGHT", INK], [club.ground.to_upper(), INK], ["SEAM-FRIENDLY", Color("86efac")], ["DEW LIKELY", Color("7dd3fc")]]
	var x = H.position.x + 36
	var y = H.end.y - 52
	for ch in chips:
		var wdt = F("xbold").get_string_size(ch[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 34
		para(c, Rect2(x, y, wdt, 32), 10, Color(0, 0, 0, 0.45))
		italic(c, Vector2(x + 17, y + 22))
		txt(c, ch[0], Vector2.ZERO, 16, ch[1], "xbold")
		plain(c)
		x += wdt + 6
	# team sheet button on the hero
	var tb = Rect2(H.end.x - 230, H.position.y + 12, 200, 40)
	para(c, tb, 12, tc, tc.darkened(0.3))
	italic(c, tb.position + Vector2(0, 28))
	txt(c, "PICK THE XI  ▸", Vector2.ZERO, 20, Color.WHITE, "xbold", HORIZONTAL_ALIGNMENT_CENTER, tb.size.x)
	plain(c)
	# stat tiles under the hero
	var ty = H.end.y + 14
	var tiles = [["LAST SEASON", "4TH", INK, "Lost the eliminator"], ["NET RUN RATE", "+0.84", Color("86efac"), "3rd best in the league"], ["SQUAD", "15 / 25", INK, "Need 3 more by 3 Feb"], ["SQUAD RATING", "78", GOLDC, "5th of 8 franchises"]]
	var tw = (lw - 24 - 3 * 12) / 4
	for i in tiles.size():
		var r = Rect2(B.position.x + i * (tw + 12), ty, tw, B.end.y - ty)
		para(c, r, 14, PANEL)
		label(c, tiles[i][0], r.position + Vector2(24, 30))
		italic(c, r.position + Vector2(24, r.size.y / 2 + 26))
		txt(c, tiles[i][1], Vector2.ZERO, 46, tiles[i][2], "xbold")
		plain(c)
		txt(c, tiles[i][3], r.position + Vector2(24, r.size.y - 18), 14, SOFT, "semi")
	# right column: owner
	var rx = B.position.x + lw + 20
	var rw = B.end.x - rx
	var O = Rect2(rx, B.position.y, rw, B.size.y * 0.5 - 6)
	para(c, O, 18, PANEL)
	label(c, "THE OWNER  ·  WIN-NOW", O.position + Vector2(30, 30), GOLDC)
	var gc = O.position + Vector2(100, O.size.y / 2 + 40)
	c.draw_arc(gc, 58, PI, TAU, 48, Color(1, 1, 1, 0.08), 12, true)
	c.draw_arc(gc, 58, PI, PI + PI * 0.6, 48, Color("86efac"), 12, true)
	txt(c, "60", gc + Vector2(-58, -6), 38, INK, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 116)
	txt(c, "CONFIDENCE", gc + Vector2(-58, 14), 12, SOFT, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 116)
	var goals = [["Reach the playoffs", "on track", Color("86efac")], ["Win 9 league games", "0 won", SOFT]]
	for i in goals.size():
		var gy = O.position.y + O.size.y / 2 - 22 + i * 54
		txt(c, goals[i][0], Vector2(O.position.x + 196, gy), 19, INK, "semi")
		txt(c, goals[i][1].to_upper(), Vector2(O.position.x + 196, gy + 20), 13, goals[i][2], "xbold")
	# right column: table
	var T = Rect2(rx, O.end.y + 12, rw, B.end.y - O.end.y - 12)
	para(c, T, 18, PANEL)
	label(c, "GRAND T20 LEAGUE  ·  LAST SEASON", T.position + Vector2(30, 30))
	var lg = G.ul()
	var ids = lg.clubs.duplicate()
	for i in 5:
		var cl = G.s.clubs[ids[i]]
		var ry = T.position.y + 46 + i * 30
		var me = cl.id == club.id
		if me:
			para(c, Rect2(T.position.x + 14, ry - 2, T.size.x - 28, 28), 8, Color(tc, 0.3))
		txt(c, str(i + 1), Vector2(T.position.x + 30, ry + 19), 17, SOFT, "xbold")
		txt(c, cl.name, Vector2(T.position.x + 84, ry + 19), 17, INK if me else SOFT, "bold" if me else "semi")
		rtxt(c, str(20 - i * 2), Vector2(T.end.x - 30, ry + 19), 18, INK, "xbold")
	# news ticker above the dock
	var ny = c.size.y - 64 - 34
	c.draw_rect(Rect2(0, ny, c.size.x, 28), Color(0, 0, 0, 0.5))
	para(c, Rect2(0, ny, 130, 28), 10, BALL)
	italic(c, Vector2(18, ny + 21))
	txt(c, "NEWS", Vector2.ZERO, 17, Color.WHITE, "xbold")
	plain(c)
	txt(c, "Rashid Khaan returns from international duty in form   ·   Owner sets two goals for 2027   ·   Mega auction in 2029: plan your four retentions", Vector2(150, ny + 20), 16, INK, "semi")


func _home_place(c: Control):
	var B = body_rect(c)
	var lw = B.size.x * 0.6
	var H = Rect2(B.position.x, B.position.y, lw, B.size.y * 0.66)
	var cy = H.position.y + H.size.y * 0.46
	var b1 = UI.badge(club, 110)
	b1.position = Vector2(H.position.x + 46, cy - 62)
	c.add_child(b1)
	var b2 = UI.badge(other, 110)
	b2.position = Vector2(H.end.x - 156, cy - 62)
	c.add_child(b2)
	var lg = G.ul()
	var T_y = B.position.y + B.size.y * 0.5 - 6 + 12
	for i in 5:
		var b = UI.badge(G.s.clubs[lg.clubs[i]], 24)
		b.position = Vector2(B.position.x + lw + 20 + 50, T_y + 46 + i * 30 + 1)
		c.add_child(b)


# ---------------------------------------------------------------- AUCTION POOL

func _pool(c: Control):
	var ps = c.get_meta("ps")
	var B = body_rect(c)
	# left: role filter as a vertical stack
	var tabs = counts(ps)
	var fw = 150.0
	for i in tabs.size():
		var r = Rect2(B.position.x, B.position.y + i * 58, fw, 50)
		para(c, r, 12, tc if i == 0 else PANEL, tc.darkened(0.3) if i == 0 else null)
		italic(c, r.position + Vector2(22, 34))
		txt(c, tabs[i][0], Vector2.ZERO, 26, Color.WHITE if i == 0 else INK, "xbold")
		plain(c)
		rtxt(c, str(tabs[i][1]), r.position + Vector2(fw - 20, 33), 18, Color.WHITE if i == 0 else FAINT, "xbold")
	label(c, "SORT", Vector2(B.position.x + 4, B.position.y + 6 * 58 + 24))
	italic(c, Vector2(B.position.x + 4, B.position.y + 6 * 58 + 52))
	txt(c, "OVERALL ▾", Vector2.ZERO, 22, INK, "xbold")
	plain(c)
	# middle: the list
	var lx = B.position.x + fw + 18
	var rw = 300.0
	var lw = B.size.x - fw - 18 - rw - 18
	label(c, "AUCTION POOL  //  %d PLAYERS  //  LOT ORDER DRAWN ON 3 FEB" % ps.size(), Vector2(lx + 8, B.position.y + 14), GOLDC)
	var rowh = (B.size.y - 30) / 6.0
	for i in 6:
		var p = ps[i]
		var r = Rect2(lx, B.position.y + 26 + i * rowh, lw, rowh - 8)
		var rc = role_col(p)
		para(c, r, SK, Color(1, 1, 1, 0.06), Color(1, 1, 1, 0.025))
		para(c, Rect2(r.position.x, r.position.y, 118, r.size.y), SK, rc.darkened(0.1), rc.darkened(0.55))
		italic(c, Vector2(r.position.x + 24, r.position.y + r.size.y / 2 + 16))
		txt(c, str(W.ovr(p)), Vector2.ZERO, 44, Color.WHITE, "xbold")
		plain(c)
		txt(c, W.role_label(p), Vector2(r.position.x + 76, r.position.y + r.size.y / 2 + 12), 14, Color(1, 1, 1, 0.85), "xbold")
		var nx = r.position.x + 176
		italic(c, Vector2(nx, r.position.y + r.size.y / 2 - 2))
		txt(c, ("%s %s" % [p.fn, p.ln]).to_upper(), Vector2.ZERO, 26, INK, "xbold")
		plain(c)
		txt(c, sub_line(p).to_upper(), Vector2(nx, r.position.y + r.size.y / 2 + 20), 14, SOFT, "xbold")
		var st = stats4(p)
		var sx = r.position.x + lw * 0.45
		var per = (r.end.x - 170 - sx) / 4.0
		for k in 4:
			var bx = sx + k * per
			txt(c, st[k][0], Vector2(bx, r.position.y + r.size.y / 2 - 8), 12, FAINT, "xbold")
			var segs = int(round(st[k][1] / 2.0))
			for sgi in 10:
				para(c, Rect2(bx + sgi * (per - 14) / 10.0, r.position.y + r.size.y / 2, (per - 14) / 10.0 - 1, 14), 3, band(st[k][1]) if sgi < segs else Color(1, 1, 1, 0.07))
		var pr = Rect2(r.end.x - 150, r.position.y + 10, 136, r.size.y - 20)
		para(c, pr, 10, GOLDC, Color("f59e0b"))
		italic(c, pr.position + Vector2(0, pr.size.y / 2 + 10))
		txt(c, base_price(p), Vector2.ZERO, 28, Color("1a1003"), "xbold", HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)
		plain(c)
	# right: your auction
	var R = Rect2(B.end.x - rw, B.position.y, rw, B.size.y)
	para(c, R, 18, PANEL)
	label(c, "YOUR AUCTION", R.position + Vector2(30, 32), GOLDC)
	var facts = [["PURSE", "$7.82M", GOLDC], ["SQUAD", "15 OF 18-25", INK], ["OVERSEAS", "6 OF 8", INK]]
	for i in facts.size():
		var y = R.position.y + 64 + i * 60
		txt(c, facts[i][0], Vector2(R.position.x + 30, y), 13, SOFT, "xbold")
		italic(c, Vector2(R.position.x + 30, y + 34))
		txt(c, facts[i][1], Vector2.ZERO, 32, facts[i][2], "xbold")
		plain(c)
	label(c, "NEEDS", Vector2(R.position.x + 30, R.position.y + 268))
	var needs = [["SPINNER", Color("fbbf24")], ["FINISHER", Color("f472b6")], ["KEEPER", Color("a78bfa")]]
	var x = R.position.x + 30
	for nd in needs:
		var wdt = F("xbold").get_string_size(nd[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 26
		para(c, Rect2(x, R.position.y + 282, wdt, 30), 8, Color(nd[1], 0.2))
		txt(c, nd[0], Vector2(x + 13, R.position.y + 303), 15, nd[1], "xbold")
		x += wdt + 6
	label(c, "SHORTLIST  ★", Vector2(R.position.x + 30, R.position.y + 352))
	for i in 3:
		var p = ps[[0, 3, 7][i]]
		var y = R.position.y + 372 + i * 34
		txt(c, "%s %s" % [p.fn, p.ln], Vector2(R.position.x + 30, y + 20), 17, INK, "semi")
		rtxt(c, base_price(p), Vector2(R.end.x - 30, y + 20), 17, GOLDC, "xbold")


func _pool_place(c: Control):
	var ps = c.get_meta("ps")
	var B = body_rect(c)
	var lx = B.position.x + 150 + 18
	var rowh = (B.size.y - 30) / 6.0
	for i in 6:
		var f = UI.flag(ps[i].nat, 30)
		f.position = Vector2(lx + 134, B.position.y + 26 + i * rowh + (rowh - 8) / 2 - 22)
		c.add_child(f)


# ---------------------------------------------------------------- PLAYER

func _player(c: Control):
	var p = c.get_meta("pp")
	var B = body_rect(c)
	var rc = role_col(p)
	var hw = B.size.x * 0.36
	# hero
	var H = Rect2(B.position.x, B.position.y, hw, B.size.y)
	para(c, H, 26, Color(rc, 0.28), Color(rc, 0.04))
	italic(c, H.position + Vector2(40, 120))
	txt(c, str(W.ovr(p)), Vector2.ZERO, 120, Color.WHITE, "xbold")
	plain(c)
	italic(c, H.position + Vector2(40, 150))
	txt(c, W.role_label(p) + "  ·  " + W.STYLE_NAMES.get(p.style, "").to_upper(), Vector2.ZERO, 18, Color(1, 1, 1, 0.85), "xbold")
	plain(c)
	# name plate
	var np = Rect2(H.position.x + 10, H.position.y + 172, hw - 20, 64)
	para(c, np, SK, Color(0, 0, 0, 0.55))
	italic(c, np.position + Vector2(76, 44))
	txt(c, ("%s %s" % [p.fn, p.ln]).to_upper(), Vector2.ZERO, 38, INK, "xbold")
	plain(c)
	txt(c, "%s  ·  AGE %d  ·  POTENTIAL %d" % [p.nat.to_upper(), G.age(p), p.pot], H.position + Vector2(30, 262), 15, SOFT, "xbold")
	# traits
	var x = H.position.x + 30
	for t in p.traits:
		var nm = str(W.TRAITS.get(t, [t])[0]).to_upper()
		var wdt = F("xbold").get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 26
		para(c, Rect2(x, H.position.y + 278, wdt, 30), 8, Color(GOLDC, 0.18))
		txt(c, nm, Vector2(x + 13, H.position.y + 299), 15, GOLDC, "xbold")
		x += wdt + 6
	# form + numbers
	var y = H.position.y + 336
	label(c, "LAST FIVE", Vector2(H.position.x + 30, y))
	var figs = ["3/24", "2/31", "1/40", "4/19", "0/45"]
	var fc = [Color("86efac"), Color("86efac"), Color("fbbf24"), Color("86efac"), BALL]
	for k in 5:
		var r = Rect2(H.position.x + 30 + k * 68, y + 12, 62, 40)
		para(c, r, 8, Color(fc[k], 0.2))
		italic(c, r.position + Vector2(0, 28))
		txt(c, figs[k], Vector2.ZERO, 20, fc[k], "xbold", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		plain(c)
	var tiles = [["SALARY", "$1.9M", GOLDC], ["CONTRACT", "2 YRS", INK], ["WICKETS", "21", INK], ["ECONOMY", "6.9", Color("86efac")]]
	var tw = (hw - 60 - 3 * 8) / 4
	for i in 4:
		var r = Rect2(H.position.x + 30 + i * (tw + 8), H.end.y - 82, tw, 66)
		para(c, r, 8, Color(0, 0, 0, 0.35))
		txt(c, tiles[i][0], r.position + Vector2(14, 22), 12, SOFT, "xbold")
		italic(c, r.position + Vector2(14, 54))
		txt(c, tiles[i][1], Vector2.ZERO, 26, tiles[i][2], "xbold")
		plain(c)
	# attributes: four slanted columns of segment bars
	var gx = H.end.x + 20
	var gw = (B.end.x - gx - 3 * 14) / 4
	for gi in W.R_GROUPS.size():
		var g = W.R_GROUPS[gi]
		var R = Rect2(gx + gi * (gw + 14), B.position.y, gw, B.size.y)
		para(c, R, 14, PANEL)
		var avg = 0.0
		for k in g[1]:
			avg += p.r[k]
		avg /= g[1].size()
		label(c, g[0].to_upper().replace(" AND ", " & "), R.position + Vector2(24, 32), GOLDC)
		italic(c, R.position + Vector2(24, 84))
		txt(c, str(int(round(avg))), Vector2.ZERO, 54, band(avg), "xbold")
		plain(c)
		txt(c, "GROUP AVERAGE", R.position + Vector2(84, 80), 12, FAINT, "xbold")
		var rowh = (R.size.y - 110) / 6.0
		var spin = W.is_spin(p)
		for j in g[1].size():
			var k = g[1][j]
			var v = p.r[k]
			var yy = R.position.y + 104 + j * rowh
			var nm2 = (W.R_SPIN_NAMES.get(k, W.R_NAMES[k]) if spin else W.R_NAMES[k]).to_upper()
			txt(c, nm2, Vector2(R.position.x + 24, yy + 18), 15, INK, "xbold")
			rtxt(c, str(int(round(v))), Vector2(R.end.x - 22, yy + 20), 24, band(v), "xbold")
			var segs = int(round(v))
			var sw = (R.size.x - 48) / 20.0
			for s in 20:
				para(c, Rect2(R.position.x + 24 + s * sw, yy + 28, sw - 2, 12), 3, band(v) if s < segs else Color(1, 1, 1, 0.07))


func _player_place(c: Control):
	var p = c.get_meta("pp")
	var B = body_rect(c)
	if p.club >= 0:
		var bd = UI.badge(G.s.clubs[p.club], 120)
		bd.position = Vector2(B.position.x + B.size.x * 0.36 - 160, B.position.y + 24)
		c.add_child(bd)
	var f = UI.flag(p.nat, 52)
	f.position = Vector2(B.position.x + 34, B.position.y + 172 + 14)
	c.add_child(f)


# ---------------------------------------------------------------- MATCH: the over break

func _match(c: Control):
	var B = body_rect(c)
	var gw = B.size.x * 0.4
	# TV score bug across the top of the ground
	var S = Rect2(B.position.x, B.position.y, gw, 64)
	para(c, S, SK, Color(0, 0, 0, 0.7))
	para(c, Rect2(S.position.x, S.position.y, 110, 64), SK, Color(other.c1), Color(other.c1).darkened(0.4))
	italic(c, S.position + Vector2(24, 42))
	txt(c, other.short, Vector2.ZERO, 30, Color.WHITE, "xbold")
	plain(c)
	italic(c, S.position + Vector2(130, 46))
	txt(c, "87-2", Vector2.ZERO, 44, INK, "xbold")
	txt(c, "10.0 OV", Vector2(118, -4), 18, SOFT, "xbold")
	plain(c)
	var tgt = Rect2(S.position.x + 330, S.position.y + 12, gw - 340, 40)
	para(c, tgt, 10, BALL)
	italic(c, tgt.position + Vector2(0, 29))
	txt(c, "NEED 92 OFF 60", Vector2.ZERO, 22, Color.WHITE, "xbold", HORIZONTAL_ALIGNMENT_CENTER, tgt.size.x)
	plain(c)
	# batters under the ground
	var by = B.end.y - 60
	para(c, Rect2(B.position.x, by, gw, 56), SK, Color(0, 0, 0, 0.6))
	txt(c, "● R. Hedd   41 (26)", Vector2(B.position.x + 26, by + 24), 18, INK, "bold")
	txt(c, "   P. Saltt  22 (19)", Vector2(B.position.x + 26, by + 46), 18, SOFT, "semi")
	rtxt(c, "RRR 9.20  ·  CRR 8.70", Vector2(B.position.x + gw - 26, by + 24), 16, GOLDC, "xbold")
	rtxt(c, "LAST OVER  4 1 . 6 1 W", Vector2(B.position.x + gw - 26, by + 46), 16, SOFT, "xbold")
	# decision side
	var dx = B.position.x + gw + 22
	var dw = B.end.x - dx
	italic(c, Vector2(dx, B.position.y + 34))
	txt(c, "OVER 11  ·  YOUR CALL", Vector2.ZERO, 34, INK, "xbold")
	plain(c)
	rtxt(c, "STRATEGIC TIMEOUT AVAILABLE  ·  REVIEWS 2", Vector2(B.end.x, B.position.y + 30), 15, SOFT, "xbold")
	label(c, "BOWLER", Vector2(dx, B.position.y + 72), GOLDC)
	var bow = [["J. BUMRHA", "RF", "2-0-11-1", "LEFT: 2", true, "vs LHB ✓"], ["K. YADHAV", "LWS", "3-0-24-1", "LEFT: 1", false, "SPIN · DEW ✗"], ["H. PANDIYA", "RFM", "2-0-19-0", "LEFT: 2", false, ""], ["A. PATELL", "SLA", "3-0-21-0", "LEFT: 1", false, "vs RHB ✓"]]
	var cw2 = (dw - 3 * 10) / 4
	for i in bow.size():
		var r = Rect2(dx + i * (cw2 + 10), B.position.y + 84, cw2, 132)
		var sel = bow[i][4]
		para(c, r, 14, tc if sel else PANEL, tc.darkened(0.35) if sel else null)
		italic(c, r.position + Vector2(22, 32))
		txt(c, bow[i][0], Vector2.ZERO, 22, Color.WHITE, "xbold")
		plain(c)
		txt(c, bow[i][1], r.position + Vector2(22, 54), 14, Color(1, 1, 1, 0.75), "xbold")
		italic(c, r.position + Vector2(22, 90))
		txt(c, bow[i][2], Vector2.ZERO, 26, Color.WHITE, "xbold")
		plain(c)
		txt(c, bow[i][3], r.position + Vector2(22, 114), 13, Color(1, 1, 1, 0.7), "xbold")
		if bow[i][5] != "":
			var ok = bow[i][5].ends_with("✓")
			rtxt(c, bow[i][5], r.position + Vector2(r.size.x - 18, 114), 13, Color("86efac") if ok else Color("fca5a5"), "xbold")
	# field
	label(c, "FIELD", Vector2(dx, B.position.y + 248), GOLDC)
	var fields = ["ATTACK", "BALANCED", "PROTECT"]
	var fw = (dw * 0.55 - 2 * 8) / 3
	for i in 3:
		var r = Rect2(dx + i * (fw + 8), B.position.y + 260, fw, 50)
		para(c, r, 12, Color.WHITE if i == 0 else PANEL)
		italic(c, r.position + Vector2(0, 34))
		txt(c, fields[i], Vector2.ZERO, 22, Color("0b1410") if i == 0 else INK, "xbold", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		plain(c)
	# plan
	var px = dx + dw * 0.55 + 20
	label(c, "PLAN", Vector2(px, B.position.y + 248), GOLDC)
	var plans = ["YORKERS", "SHORT", "SLOWER", "WIDE"]
	var pw = (B.end.x - px - 3 * 6) / 4
	for i in 4:
		var r = Rect2(px + i * (pw + 6), B.position.y + 260, pw, 50)
		para(c, r, 10, Color.WHITE if i == 0 else PANEL)
		italic(c, r.position + Vector2(0, 33))
		txt(c, plans[i], Vector2.ZERO, 18, Color("0b1410") if i == 0 else INK, "xbold", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		plain(c)
	# worm chart
	var Wr = Rect2(dx, B.position.y + 330, dw * 0.55, B.end.y - B.position.y - 330)
	para(c, Wr, 12, PANEL)
	label(c, "THE CHASE", Wr.position + Vector2(24, 26))
	var pts_us = PackedVector2Array()
	var pts_them = PackedVector2Array()
	var runs_a = [0, 9, 17, 30, 38, 52, 60, 66, 75, 84, 92, 101, 110, 118, 131, 142, 150, 161, 168, 175, 179]
	var runs_b = [0, 6, 16, 22, 35, 44, 52, 61, 70, 76, 87]
	for i in runs_a.size():
		pts_us.append(Vector2(Wr.position.x + 24 + i * (Wr.size.x - 48) / 20.0, Wr.end.y - 16 - runs_a[i] / 200.0 * (Wr.size.y - 50)))
	for i in runs_b.size():
		pts_them.append(Vector2(Wr.position.x + 24 + i * (Wr.size.x - 48) / 20.0, Wr.end.y - 16 - runs_b[i] / 200.0 * (Wr.size.y - 50)))
	for i in pts_us.size() - 1:
		c.draw_line(pts_us[i], pts_us[i + 1], tc, 3, true)
	for i in pts_them.size() - 1:
		c.draw_line(pts_them[i], pts_them[i + 1], Color(other.c1).lightened(0.3), 3, true)
	txt(c, "%s 179-6" % club.short, Wr.position + Vector2(Wr.size.x - 150, 26), 15, tc, "xbold")
	txt(c, "%s 87-2" % other.short, Wr.position + Vector2(Wr.size.x - 150, 46), 15, Color(other.c1).lightened(0.3), "xbold")
	# the go buttons
	var gx = dx + dw * 0.55 + 20
	var gb = Rect2(gx, Wr.position.y + 6, B.end.x - gx, 70)
	para(c, gb, 18, GOLDC, Color("f59e0b"))
	italic(c, gb.position + Vector2(0, 46))
	txt(c, "BOWL THE OVER  ▶", Vector2.ZERO, 32, Color("1a1003"), "xbold", HORIZONTAL_ALIGNMENT_CENTER, gb.size.x)
	plain(c)
	var sb = Rect2(gx, gb.end.y + 10, B.end.x - gx, 52)
	para(c, sb, 14, PANEL)
	italic(c, sb.position + Vector2(0, 34))
	txt(c, "SIM TO OVER 15  ▸▸", Vector2.ZERO, 22, INK, "xbold", HORIZONTAL_ALIGNMENT_CENTER, sb.size.x)
	plain(c)


func _match_place(c: Control):
	var B = body_rect(c)
	var gw = B.size.x * 0.4
	var g = GROUND.new()
	g.c1 = tc
	g.field = 0
	g.shots = [[0, 0.3, 0.9, 4], [0, -1.2, 0.8, 1], [0, 2.4, 1.0, 6], [0, -2.2, 0.95, 4], [0, 0.9, 0.5, 1], [0, -0.4, 1.0, 6]]
	g.position = Vector2(B.position.x, B.position.y + 70)
	g.size = Vector2(gw, B.size.y - 70 - 66)
	c.add_child(g)
