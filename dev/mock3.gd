extends "res://dev/mock.gd"
# Dev tool: a second new look, "Scorebook": cream paper, ink and ball red. Four key screens.
#   xvfb-run ... godot --path . --resolution 2400x1080 -- --mock3

const GROUND = preload("res://scripts/widgets/ground.gd")

const PAPER = Color("f4eddc")
const PAPER2 = Color("fbf7ee")
const GRID = Color(0.25, 0.45, 0.7, 0.09)
const INKC = Color("1d2a3a")
const PENCIL = Color("7d7768")
const REDC = Color("c8272d")
const GREENC = Color("2f7d4a")
const HILITE = Color(1.0, 0.88, 0.3, 0.55)
const TABS = [["HOME", "f6c5c0"], ["SQUAD", "c9e2c3"], ["AUCTION", "ffe08a"], ["MATCHES", "bfd8f2"], ["LEAGUE", "e2cdf0"], ["CLUB", "f7d3a8"]]

var club: Dictionary
var other: Dictionary


func run(m):
	main = m
	var r = RandomNumberGenerator.new()
	r.seed = 7
	var w = W.new_world(r, 2027)
	G.new_game({"name": "Sudhi"}, w, w.leagues[0].clubs[2], 2027)
	club = G.uc()
	other = G.s.clubs[w.leagues[0].clubs[5]]
	var ps = []
	for pid in G.s.pool:
		ps.append(G.s.players[pid])
	ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	var star = null
	for pid in G.s.players:
		if G.s.players[pid].ln == "Bumrha":
			star = G.s.players[pid]
	for v in [["s1_home", _home, _home_place, 0], ["s2_auction", _pool, _pool_place, 2], ["s3_player", _player, _player_place, 1], ["s4_match", _match, _match_place, 3]]:
		var b = Board.new()
		b.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.set_meta("ps", ps)
		b.set_meta("pp", star)
		b.set_meta("tab", v[3])
		b.set_meta("name", v[0])
		b.painter = func(c): _frame(c); v[1].call(c); _stamp(c)
		b.placer = func(c): v[2].call(c)
		main.add_child(b)
		await snap(v[0])
		b.queue_free()
	main.get_tree().quit()


# ---------------------------------------------------------------- paper, header, index tabs, stamp

const TABW = 58.0


func page(c: Control) -> Rect2:
	return Rect2(0, 0, c.size.x - TABW, c.size.y)


func _frame(c: Control):
	var P = page(c)
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("2a2620"))
	c.draw_rect(P, PAPER)
	# graph-paper grid and the red margin
	var x = 0.0
	while x < P.size.x:
		c.draw_line(Vector2(x, 0), Vector2(x, P.size.y), GRID, 1)
		x += 26
	var y = 0.0
	while y < P.size.y:
		c.draw_line(Vector2(0, y), Vector2(P.size.x, y), GRID, 1)
		y += 26
	c.draw_line(Vector2(64, 0), Vector2(64, P.size.y), Color(REDC, 0.45), 2)
	c.draw_line(Vector2(68, 0), Vector2(68, P.size.y), Color(REDC, 0.25), 1)
	# binding holes
	for k in 4:
		c.draw_circle(Vector2(30, 90 + k * (P.size.y - 180) / 3.0), 9, Color("d9cfb8"))
		c.draw_circle(Vector2(30, 90 + k * (P.size.y - 180) / 3.0), 6, Color("2a2620"))
	# header
	txt(c, club.name.to_upper(), Vector2(92, 46), 34, INKC, "xbold")
	var tw = F("xbold").get_string_size(club.name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	txt(c, "SEASON 2027  ·  AUCTION SEASON", Vector2(92 + tw + 22, 44), 18, PENCIL, "cond")
	var hx = P.end.x - 26 - (0 if c.get_meta("name") == "s4_match" else 250)
	rtxt(c, "Sun 10 Jan 2027", Vector2(hx, 30), 18, INKC, "semi")
	rtxt(c, "Purse  $7.82M", Vector2(hx, 52), 20, GREENC, "bold")
	c.draw_line(Vector2(84, 62), Vector2(P.end.x - 20, 62), INKC, 2)
	c.draw_line(Vector2(84, 66), Vector2(P.end.x - 20, 66), INKC, 1)
	# index tabs down the right edge
	var on = int(c.get_meta("tab"))
	var th = (c.size.y - 40) / TABS.size()
	for i in TABS.size():
		var r = Rect2(P.end.x - (8 if i == on else 0), 20 + i * th, TABW + (8 if i == on else -4), th - 6)
		var sb = StyleBoxFlat.new()
		sb.bg_color = Color(TABS[i][1]) if i == on else Color(TABS[i][1]).darkened(0.18)
		sb.corner_radius_top_right = 12
		sb.corner_radius_bottom_right = 12
		c.draw_style_box(sb, r)
		c.draw_set_transform(r.position + Vector2(r.size.x / 2 + 8, r.position.y * 0 + r.size.y / 2), PI / 2)
		txt(c, TABS[i][0], Vector2(-r.size.y / 2, 0), 19 if i == on else 17, INKC if i == on else Color(INKC, 0.6), "xbold", HORIZONTAL_ALIGNMENT_CENTER, r.size.y)
		plain(c)


func _stamp(c: Control):
	if c.get_meta("name") == "s4_match":
		return
	# NEXT: a red rubber-stamp label in the header
	var r = Rect2(page(c).end.x - 250, 10, 230, 50)
	c.draw_set_transform(r.position + r.size / 2, -0.03)
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(REDC, 0.95)
	sb.set_corner_radius_all(10)
	c.draw_style_box(sb, Rect2(-r.size / 2, r.size))
	c.draw_rect(Rect2(-r.size / 2 + Vector2(4, 4), r.size - Vector2(8, 8)), Color(PAPER, 0.7), false, 1.5)
	txt(c, "NEXT ▸", Vector2(-r.size.x / 2 + 16, 11), 30, PAPER2, "xbold")
	txt(c, "AUCTION · 3 FEB", Vector2(-r.size.x / 2 + 116, -2), 14, PAPER2, "xbold")
	txt(c, "IN 24 DAYS", Vector2(-r.size.x / 2 + 116, 15), 13, Color(PAPER2, 0.8), "xbold")
	plain(c)


func body(c: Control) -> Rect2:
	return Rect2(92, 82, page(c).size.x - 92 - 24, c.size.y - 82 - 20)


func card(c: Control, r: Rect2, tape := true, col := PAPER2):
	c.draw_rect(Rect2(r.position + Vector2(3, 4), r.size), Color(0, 0, 0, 0.08))
	c.draw_rect(r, col)
	c.draw_rect(r, Color(INKC, 0.25), false, 1)
	if tape:
		c.draw_set_transform(r.position + Vector2(r.size.x / 2, 0), -0.04)
		c.draw_rect(Rect2(-46, -10, 92, 22), Color(0.95, 0.92, 0.75, 0.75))
		plain(c)


func head(c: Control, s: String, pos: Vector2, col := REDC, size := 18):
	txt(c, s, pos, size, col, "xbold")


func ruled(c: Control, x0: float, x1: float, y: float):
	c.draw_line(Vector2(x0, y), Vector2(x1, y), Color(INKC, 0.18), 1)


# ---------------------------------------------------------------- HOME

func _home(c: Control):
	var B = body(c)
	var lw = B.size.x * 0.58
	# ticket stub for the next match
	var T = Rect2(B.position.x, B.position.y + 6, lw, 250)
	card(c, T, false, Color("fffaf0"))
	c.draw_rect(Rect2(T.position.x, T.position.y, 14, T.size.y), REDC)
	var px = T.end.x - 150
	var yy = T.position.y + 8
	while yy < T.end.y - 6:
		c.draw_circle(Vector2(px, yy), 3, PAPER)
		yy += 14
	head(c, "NEXT FIXTURE  ·  LEAGUE GAME 1", T.position + Vector2(36, 34))
	var cy = T.position.y + 130
	txt(c, club.nick.to_upper(), Vector2(T.position.x + 160, cy + 6), 40, INKC, "xbold")
	txt(c, "at home", Vector2(T.position.x + 162, cy + 32), 17, PENCIL, "semi")
	txt(c, "v", Vector2(T.position.x + 382, cy + 4), 40, REDC, "xbold")
	txt(c, other.nick.to_upper(), Vector2(T.position.x + 430, cy + 6), 40, INKC, "xbold")
	txt(c, other.city, Vector2(T.position.x + 432, cy + 32), 17, PENCIL, "semi")
	txt(c, "Sat 20 Mar  ·  night  ·  %s  ·  seam-friendly, dew likely" % club.ground, T.position + Vector2(36, T.size.y - 26), 17, INKC, "semi")
	# stub side
	c.draw_set_transform(Vector2(px + 75, T.position.y + T.size.y / 2), -PI / 2)
	txt(c, "ADMIT ONE", Vector2(-110, -14), 22, REDC, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 220)
	txt(c, "PICK THE XI ▸", Vector2(-110, 18), 24, INKC, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 220)
	plain(c)
	# scorebook numbers under the ticket
	var ny = T.end.y + 22
	var nums = [["LAST SEASON", "4th", INKC], ["NET RUN RATE", "+0.84", GREENC], ["SQUAD", "15 / 25", INKC], ["SQUAD RATING", "78", REDC]]
	var nw = lw / 4.0
	for i in 4:
		var r = Rect2(B.position.x + i * nw, ny, nw - 12, B.end.y - ny - 4)
		c.draw_rect(r, Color(INKC, 0.6), false, 2)
		c.draw_rect(Rect2(r.position, Vector2(r.size.x, 30)), Color(INKC, 0.9))
		txt(c, nums[i][0], r.position + Vector2(0, 22), 15, PAPER2, "xbold", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		txt(c, nums[i][1], r.position + Vector2(0, r.size.y / 2 + 30), 52, nums[i][2], "xbold", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		var cap = ["lost the eliminator", "3rd best", "need 3 more", "5th of 8"][i]
		txt(c, cap, r.position + Vector2(0, r.size.y - 16), 15, PENCIL, "semi", HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# sticky note from the owner
	var sx = B.position.x + lw + 30
	var S = Rect2(0, 0, B.end.x - sx - 10, 200)
	c.draw_set_transform(Vector2(sx, B.position.y + 4), 0.025)
	c.draw_rect(Rect2(S.position + Vector2(4, 6), S.size), Color(0, 0, 0, 0.1))
	c.draw_rect(S, Color("fff2a8"))
	txt(c, "From the owner (win-now):", Vector2(18, 32), 19, INKC, "bold")
	txt(c, "☐  Reach the playoffs", Vector2(18, 70), 21, INKC, "semi")
	txt(c, "☐  Win 9 league games", Vector2(18, 102), 21, INKC, "semi")
	txt(c, "Confidence", Vector2(18, 150), 16, PENCIL, "semi")
	c.draw_rect(Rect2(110, 136, S.size.x - 140, 16), Color(INKC, 0.15))
	c.draw_rect(Rect2(110, 136, (S.size.x - 140) * 0.6, 16), GREENC)
	txt(c, "60", Vector2(S.size.x - 26, 151), 16, INKC, "xbold")
	plain(c)
	# league table, ruled
	var L = Rect2(sx, B.position.y + 232, B.end.x - sx, 0)
	head(c, "GRAND T20 LEAGUE — LAST SEASON", L.position + Vector2(0, 0))
	var lg = G.ul()
	for i in 6:
		var cl = G.s.clubs[lg.clubs[i]]
		var ry = L.position.y + 14 + i * 30
		if cl.id == club.id:
			c.draw_rect(Rect2(sx - 4, ry + 2, L.size.x, 26), HILITE)
		txt(c, str(i + 1), Vector2(sx, ry + 22), 18, PENCIL, "xbold")
		txt(c, cl.name, Vector2(sx + 60, ry + 22), 19, INKC, "semi")
		rtxt(c, str(20 - i * 2), Vector2(L.end.x - 6, ry + 22), 19, INKC, "xbold")
		ruled(c, sx, L.end.x, ry + 30)


func _home_place(c: Control):
	var B = body(c)
	var cy = B.position.y + 6 + 130
	var b1 = UI.badge(club, 96)
	b1.position = Vector2(B.position.x + 44, cy - 58)
	c.add_child(b1)
	var lg = G.ul()
	var sx = B.position.x + B.size.x * 0.58 + 30
	for i in 6:
		var bd = UI.badge(G.s.clubs[lg.clubs[i]], 22)
		bd.position = Vector2(sx + 28, B.position.y + 232 + 14 + i * 30 + 4)
		c.add_child(bd)


# ---------------------------------------------------------------- AUCTION: a ledger

func _pool(c: Control):
	var ps = c.get_meta("ps")
	var B = body(c)
	# folder tabs for roles
	var tabs = counts(ps)
	var x = B.position.x
	for i in tabs.size():
		var t = "%s  %d" % [tabs[i][0], tabs[i][1]]
		var tw = F("xbold").get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 34
		var r = Rect2(x, B.position.y, tw, 40)
		var sb = StyleBoxFlat.new()
		sb.bg_color = PAPER2 if i == 0 else Color("e6dcc6")
		sb.corner_radius_top_left = 10
		sb.corner_radius_top_right = 10
		sb.border_color = Color(INKC, 0.35)
		sb.border_width_left = 1
		sb.border_width_right = 1
		sb.border_width_top = 1
		c.draw_style_box(sb, r)
		txt(c, t, r.position + Vector2(17, 28), 20, INKC if i == 0 else PENCIL, "xbold")
		x += tw + 4
	rtxt(c, "sort: overall ▾     view: ledger · cards", Vector2(B.position.x + B.size.x * 0.72, B.position.y + 28), 17, PENCIL, "semi")
	# the ledger
	var lw = B.size.x * 0.72
	var L = Rect2(B.position.x, B.position.y + 40, lw, B.size.y - 40)
	c.draw_rect(L, PAPER2)
	c.draw_rect(L, Color(INKC, 0.35), false, 1)
	var cols = [["#", 40], ["PLAYER", 270], ["ROLE", 74], ["AGE", 56], ["BAT", 88], ["BOWL", 88], ["FIELD", 88], ["RATING", 80], ["BASE PRICE", 120]]
	var cx = L.position.x + 14
	var hy = L.position.y + 30
	var xs = []
	for col in cols:
		xs.append(cx)
		txt(c, col[0], Vector2(cx, hy), 15, REDC, "xbold")
		cx += col[1]
	c.draw_line(Vector2(L.position.x, hy + 10), Vector2(L.end.x, hy + 10), INKC, 2)
	var rowh = (L.size.y - 50) / 9.0
	for i in 9:
		var p = ps[i]
		var ry = hy + 10 + i * rowh
		if i in [0, 3]:
			c.draw_rect(Rect2(L.position.x + 2, ry + 3, lw - 4, rowh - 6), HILITE)
		var cyy = ry + rowh / 2 + 7
		txt(c, str(i + 1), Vector2(xs[0], cyy), 18, PENCIL, "xbold")
		txt(c, "%s %s" % [p.fn, p.ln], Vector2(xs[1] + 40, cyy), 21, INKC, "bold")
		txt(c, W.role_label(p), Vector2(xs[2], cyy), 18, role_col(p).darkened(0.35), "xbold")
		txt(c, str(G.age(p)), Vector2(xs[3], cyy), 18, INKC, "semi")
		var bat = (p.r.tec + p.r.tim + p.r["pow"]) / 3.0
		var bwl = (p.r.spd + p.r.acc + p.r["var"]) / 3.0
		var fld = (p.r.cat + p.r.agi) / 2.0
		for k in 3:
			var v = [bat, bwl, fld][k]
			var bx = xs[4 + k]
			c.draw_rect(Rect2(bx, ry + rowh / 2 - 9, 50, 18), Color(INKC, 0.08))
			c.draw_rect(Rect2(bx, ry + rowh / 2 - 9, 50 * v / 20.0, 18), Color(band(v).darkened(0.25), 0.8))
			txt(c, str(int(round(v))), Vector2(bx + 54, cyy - 1), 15, INKC, "xbold")
		# rating in a circled box like a scorer's mark
		c.draw_arc(Vector2(xs[7] + 22, ry + rowh / 2), 18, 0, TAU, 32, REDC if W.ovr(p) >= 85 else INKC, 2, true)
		txt(c, str(W.ovr(p)), Vector2(xs[7] + 4, cyy), 20, INKC, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 36)
		txt(c, base_price(p), Vector2(xs[8], cyy), 21, GREENC, "xbold")
		ruled(c, L.position.x, L.end.x, ry + rowh)
	# purse sums on the side, like a notebook calculation
	var rx = L.end.x + 26
	var rw = B.end.x - rx
	head(c, "YOUR AUCTION SUMS", Vector2(rx, B.position.y + 64))
	var lines = [["Purse", "$7.82M"], ["Kept (15 players)", "$6.18M"], ["Squad slots left", "3 to 10"], ["Overseas", "6 of 8"]]
	for i in lines.size():
		var y = B.position.y + 100 + i * 34
		txt(c, lines[i][0], Vector2(rx, y), 19, INKC, "semi")
		rtxt(c, lines[i][1], Vector2(rx + rw, y), 19, INKC, "bold")
		ruled(c, rx, rx + rw, y + 10)
	head(c, "WE NEED", Vector2(rx, B.position.y + 260))
	for i in 3:
		txt(c, ["a spinner", "a finisher", "a back-up keeper"][i], Vector2(rx + 26, B.position.y + 290 + i * 30), 20, INKC, "semi")
		c.draw_rect(Rect2(rx, B.position.y + 274 + i * 30, 16, 16), Color(INKC, 0.7), false, 2)
		if i < 2:
			txt(c, "✓", Vector2(rx + 1, B.position.y + 290 + i * 30), 20, GREENC, "xbold")


func _pool_place(c: Control):
	var ps = c.get_meta("ps")
	var B = body(c)
	var L = Rect2(B.position.x, B.position.y + 40, B.size.x * 0.72, B.size.y - 40)
	var hy = L.position.y + 30
	var rowh = (L.size.y - 50) / 9.0
	for i in 9:
		var f = UI.flag(ps[i].nat, 28)
		f.position = Vector2(L.position.x + 14 + 40, hy + 10 + i * rowh + rowh / 2 - 9)
		c.add_child(f)


# ---------------------------------------------------------------- PLAYER: an index card

func _player(c: Control):
	var p = c.get_meta("pp")
	var B = body(c)
	var cw = B.size.x * 0.34
	var C = Rect2(B.position.x, B.position.y + 6, cw, B.size.y - 12)
	card(c, C, true, Color("fffdf6"))
	# photo box with a monogram and a stamp
	var ph = Rect2(C.position.x + 20, C.position.y + 26, 150, 180)
	c.draw_rect(ph, Color(role_col(p), 0.25))
	c.draw_rect(ph, Color(INKC, 0.5), false, 1)
	txt(c, (p.fn[0] + p.ln[0]).to_upper(), ph.position + Vector2(0, 118), 72, Color(INKC, 0.6), "xbold", HORIZONTAL_ALIGNMENT_CENTER, ph.size.x)
	txt(c, ("%s %s" % [p.fn, p.ln]).to_upper(), Vector2(ph.end.x + 20, C.position.y + 64), 30, INKC, "xbold")
	txt(c, "%s · age %d" % [p.nat, G.age(p)], Vector2(ph.end.x + 20, C.position.y + 90), 18, PENCIL, "semi")
	txt(c, W.STYLE_NAMES.get(p.style, ""), Vector2(ph.end.x + 20, C.position.y + 114), 18, INKC, "semi")
	# rating circled in red pen
	var rc = Vector2(ph.end.x + 70, C.position.y + 168)
	c.draw_arc(rc, 40, 0, TAU, 48, REDC, 3, true)
	c.draw_arc(rc, 44, 0.3, TAU - 0.5, 48, Color(REDC, 0.6), 1.5, true)
	txt(c, str(W.ovr(p)), rc + Vector2(-40, 14), 40, REDC, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 80)
	txt(c, "%s  ·  pot %d" % [W.role_label(p), p.pot], rc + Vector2(56, 8), 18, INKC, "xbold")
	# notes on lines
	var ny = C.position.y + 240
	head(c, "SCOUT'S NOTES", Vector2(C.position.x + 20, ny))
	var notes = ["Yorker specialist: deadly at the death.", "Big-match player: lifts in the playoffs.", "Last five: 3/24, 2/31, 1/40, 4/19, 0/45.", "Salary $1.9M, contract 2 more seasons."]
	for i in notes.size():
		var y = ny + 32 + i * 32
		txt(c, notes[i], Vector2(C.position.x + 20, y), 18, INKC, "semi")
		ruled(c, C.position.x + 16, C.end.x - 16, y + 9)
	# attributes as scorecard grids: 20 boxes, ticked
	var gx = C.end.x + 26
	var gw = (B.end.x - gx - 20) / 2
	for gi in W.R_GROUPS.size():
		var g = W.R_GROUPS[gi]
		var col = gi % 2
		var row = gi / 2
		var R = Rect2(gx + col * (gw + 20), B.position.y + 6 + row * ((B.size.y - 12) * 0.5 + (0 if row == 0 else 0)), gw, (B.size.y - 24) * 0.5)
		if row == 1:
			R.position.y += 12
		head(c, g[0].to_upper(), R.position + Vector2(0, 18))
		var spin = W.is_spin(p)
		var rowh = (R.size.y - 30) / 6.0
		for j in g[1].size():
			var k = g[1][j]
			var v = p.r[k]
			var y = R.position.y + 30 + j * rowh
			var nm = W.R_SPIN_NAMES.get(k, W.R_NAMES[k]) if spin else W.R_NAMES[k]
			txt(c, nm, Vector2(R.position.x, y + rowh / 2 + 6), 17, INKC, "semi")
			var bx = R.position.x + 130
			var bw = (R.size.x - 130 - 40) / 20.0
			for s in 20:
				var br = Rect2(bx + s * bw, y + rowh / 2 - 8, bw - 2, 16)
				c.draw_rect(br, Color(INKC, 0.3), false, 1)
				if s < int(round(v)):
					c.draw_rect(br.grow(-2), Color(band(v).darkened(0.3), 0.85))
			rtxt(c, str(int(round(v))), Vector2(R.end.x, y + rowh / 2 + 7), 20, INKC, "xbold")


func _player_place(c: Control):
	var p = c.get_meta("pp")
	var B = body(c)
	var f = UI.flag(p.nat, 44)
	f.position = Vector2(B.position.x + 20 + 150 - 50, B.position.y + 6 + 26 + 180 - 36)
	c.add_child(f)


# ---------------------------------------------------------------- MATCH: the scorebook page

func _match(c: Control):
	var B = body(c)
	var lw = B.size.x * 0.52
	# innings card
	head(c, "%s v %s  ·  2ND INNINGS  ·  TARGET 180" % [club.short, other.short], Vector2(B.position.x, B.position.y + 16), INKC, 20)
	txt(c, "87 for 2", Vector2(B.position.x, B.position.y + 72), 52, INKC, "xbold")
	txt(c, "after 10 overs", Vector2(B.position.x + 190, B.position.y + 70), 20, PENCIL, "semi")
	c.draw_set_transform(Vector2(B.position.x + lw - 140, B.position.y + 52), -0.06)
	c.draw_rect(Rect2(-6, -24, 150, 44), Color(REDC, 0.12))
	c.draw_rect(Rect2(-6, -24, 150, 44), REDC, false, 2)
	txt(c, "NEED 92 OFF 60", Vector2(-6, 6), 20, REDC, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 150)
	plain(c)
	# batting card with ball-by-ball boxes
	var y = B.position.y + 100
	var bats = [["R. Hedd *", "41", "26", ["4", "1", ".", "6", "1", "4", ".", "2"]], ["P. Saltt", "22", "19", ["1", ".", "1", "4", ".", "1", "W"]], ["S. Gil", "17", "13", ["4", "1", "1", ".", "W"]]]
	for i in bats.size():
		var b = bats[i]
		txt(c, b[0], Vector2(B.position.x, y + 26), 21, INKC, "bold")
		for k in b[3].size():
			var br = Rect2(B.position.x + 150 + k * 30, y + 6, 26, 26)
			c.draw_rect(br, Color(INKC, 0.35), false, 1)
			var ch = b[3][k]
			txt(c, ch, br.position + Vector2(0, 20), 17, REDC if ch == "W" else (GREENC if ch in ["4", "6"] else INKC), "xbold", HORIZONTAL_ALIGNMENT_CENTER, 26)
		rtxt(c, "%s (%s)" % [b[1], b[2]], Vector2(B.position.x + lw - 10, y + 26), 22, INKC, "xbold")
		ruled(c, B.position.x, B.position.x + lw, y + 38)
		y += 44
	# the ground sketch below
	# (placed as a child)
	# decisions: tick boxes in the right half
	var dx = B.position.x + lw + 36
	var dw = B.end.x - dx
	head(c, "OVER 11 — WHO BOWLS?", Vector2(dx, B.position.y + 16), REDC, 22)
	var bow = [["J. Bumrha", "RF", "2-0-11-1", "2 left", true, "good v left-hander"], ["K. Yadhav", "LWS", "3-0-24-1", "1 left", false, "dew: ball is wet"], ["H. Pandiya", "RFM", "2-0-19-0", "2 left", false, ""], ["A. Patell", "SLA", "3-0-21-0", "1 left", false, ""]]
	for i in bow.size():
		var yy = B.position.y + 34 + i * 46
		c.draw_rect(Rect2(dx, yy + 10, 22, 22), Color(INKC, 0.7), false, 2)
		if bow[i][4]:
			txt(c, "✓", Vector2(dx + 2, yy + 30), 26, GREENC, "xbold")
			c.draw_rect(Rect2(dx + 30, yy + 6, dw - 30, 32), HILITE)
		txt(c, bow[i][0], Vector2(dx + 36, yy + 30), 21, INKC, "bold")
		txt(c, bow[i][1], Vector2(dx + 160, yy + 30), 17, PENCIL, "xbold")
		txt(c, bow[i][2], Vector2(dx + 210, yy + 30), 21, INKC, "xbold")
		txt(c, bow[i][3], Vector2(dx + 310, yy + 30), 16, PENCIL, "semi")
		if bow[i][5] != "":
			rtxt(c, bow[i][5], Vector2(dx + dw, yy + 30), 15, GREENC if i == 0 else REDC, "semi")
		ruled(c, dx, dx + dw, yy + 42)
	# field and plan as radio circles
	var fy = B.position.y + 240
	head(c, "FIELD", Vector2(dx, fy))
	var fx = dx
	for i in 3:
		var nm = ["Attack", "Balanced", "Protect"][i]
		c.draw_arc(Vector2(fx + 10, fy + 26), 10, 0, TAU, 24, INKC, 2, true)
		if i == 0:
			c.draw_circle(Vector2(fx + 10, fy + 26), 6, REDC)
		txt(c, nm, Vector2(fx + 26, fy + 33), 20, INKC, "semi")
		fx += 140
	var py = fy + 64
	head(c, "PLAN", Vector2(dx, py))
	fx = dx
	for i in 4:
		var nm = ["Yorkers", "Short", "Slower", "Wide"][i]
		c.draw_arc(Vector2(fx + 10, py + 26), 10, 0, TAU, 24, INKC, 2, true)
		if i == 0:
			c.draw_circle(Vector2(fx + 10, py + 26), 6, REDC)
		txt(c, nm, Vector2(fx + 26, py + 33), 20, INKC, "semi")
		fx += 118
	# the go stamp
	var ctr = Vector2(dx + dw - 100, B.end.y - 76)
	c.draw_set_transform(ctr, -0.1)
	c.draw_circle(Vector2.ZERO, 76, Color(REDC, 0.92))
	c.draw_arc(Vector2.ZERO, 68, 0, TAU, 64, Color(PAPER, 0.8), 2, true)
	txt(c, "BOWL", Vector2(-76, -6), 34, PAPER2, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 152)
	txt(c, "THE OVER", Vector2(-76, 24), 22, PAPER2, "xbold", HORIZONTAL_ALIGNMENT_CENTER, 152)
	plain(c)
	txt(c, "or sim to over 15 ▸▸", Vector2(dx, B.end.y - 30), 21, INKC, "bold")
	c.draw_line(Vector2(dx, B.end.y - 24), Vector2(dx + 190, B.end.y - 24), INKC, 1)


func _match_place(c: Control):
	var B = body(c)
	var lw = B.size.x * 0.52
	var g = GROUND.new()
	g.c1 = REDC
	g.field = 0
	g.lights = false
	g.shots = [[0, 0.3, 0.9, 4], [0, -1.2, 0.8, 1], [0, 2.4, 1.0, 6], [0, -2.2, 0.95, 4], [0, 0.9, 0.5, 1], [0, -0.4, 1.0, 6]]
	g.position = Vector2(B.position.x + lw * 0.15, B.position.y + 240)
	g.size = Vector2(lw * 0.7, B.end.y - B.position.y - 244)
	c.add_child(g)
