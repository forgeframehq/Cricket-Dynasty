extends RefCounted
# Dev tool: drives the game through its screens and saves screenshots to /tmp/shots.
#   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1600x720 -- --shots [only=a,b]

const W = preload("res://scripts/world.gd")
const AU = preload("res://scripts/auction.gd")

var main
var n := 0
var only: Array = []
var inner := Rect2()
var stop_at := ""
var out_dir := "/tmp/shots"   # out=<dir>         # dev: stop=<tag> ends the walk after that shot
var problems: Array = []


# ---------------------------------------------------------------- layout audit
# Every visible text on screen must show in full: no ellipsis, no letters cut by its own box or by a clipping parent,
# nothing off the glass or under the camera cut-out. Run at several phone shapes before an APK ships (dev/layout_check.sh).

func audit(root: Node) -> Array:
	var out = []
	var vp = root.get_viewport().get_visible_rect()
	var hole = Rect2()
	if "notch_l" in root and root.notch_l > 0:
		# the camera itself: a long notch covers the whole strip, a punch hole only its own box
		if root.rail_wide() or root.hole.x < 0:
			hole = Rect2(0, 0, root.notch_l, vp.size.y)
		else:
			hole = Rect2(root.hole_x.x, root.hole.x, root.hole_x.y - root.hole_x.x, root.hole.y - root.hole.x)
	inner = vp
	if "pad" in root:
		# text and buttons keep clear of the curved edges and rounded corners (3% in from every side)
		inner = vp.grow_individual(-root.pad.x * 0.9, -root.pad.y * 0.9, -root.pad.x * 0.9, -root.pad.y * 0.9)
	_walk(root, vp, hole, out)
	return out


func _desc(n: Node) -> String:
	# a name for a box: the first text inside it
	if n is Label and n.text.strip_edges() != "":
		return n.text.replace("\n", " ").substr(0, 40)
	for c in n.get_children():
		var d = _desc(c)
		if d != "":
			return d
	return ""


func _view_box(n: Control, vp: Rect2) -> Array:
	# the box n has to fit in: the nearest clipping parent or scroll box (if it doesn't scroll sideways), else the glass
	var p = n.get_parent()
	while p != null and p is Control:
		if p is ScrollContainer:
			if p.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				return [null, "scroll"]
			if p.size.x < 2:
				return [null, "scroll"]      # a page not laid out yet (mid-swipe): nothing on it shows
			return [p.get_global_rect(), "its scroll box"]
		if p.clip_contents:
			return [p.get_global_rect(), "its panel"]
		p = p.get_parent()
	return [vp, "the screen"]


func _walk(n: Node, vp: Rect2, hole: Rect2, out: Array):
	if n is CanvasItem and not n.is_visible_in_tree():
		return
	if n.is_queued_for_deletion():
		return
	if n.has_meta("may_overflow"):
		return
	if n is Label and n.text.strip_edges() != "" and n.modulate.a > 0.05:
		_check_label(n, vp, hole, out)
	elif n is Control and n.get_parent() is Container and n.size.x > 2 and n.modulate.a > 0.05:
		# a box laid out by a container that is wider than the room it has: pushed past the edge of the screen or its
		# panel (what hid the auction pool's side panel on a 20:9 phone)
		var r = n.get_global_rect()
		var vb = _view_box(n, vp)
		if vb[0] != null:
			var b: Rect2 = vb[0]
			var scrolled = vb[1] == "its scroll box" and (r.end.y < b.position.y or r.position.y > b.end.y)
			if not scrolled and (r.position.x < b.position.x - 2 or r.end.x > b.end.x + 2):
				out.append("box pushed past %s (%d px): \"%s\" (%s, needs %d of %d)" % [vb[1], max(b.position.x - r.position.x, r.end.x - b.end.x), _desc(n), n.get_class(), n.get_combined_minimum_size().x, b.size.x])
				return
	for c in n.get_children():
		_walk(c, vp, hole, out)


func _check_label(l: Label, vp: Rect2, hole: Rect2, out: Array):
	var r = l.get_global_rect()
	if r.size.x < 2 or r.size.y < 2:
		return
	var name = l.text.replace("\n", " ").substr(0, 40)
	if l.get_theme_font_size("font_size") < 14:
		out.append("text too small (%d px): \"%s\"" % [l.get_theme_font_size("font_size"), name])
		return
	if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var fn = l.get_theme_font("font")
		var fs = l.get_theme_font_size("font_size")
		var w = 0.0
		for line in l.text.split("\n"):
			w = max(w, fn.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		w *= l.get_global_transform().get_scale().x      # a scaled panel scales its text too
		if w > r.size.x + 2 and (l.clip_text or l.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING):
			out.append("cut off (%d of %d px): \"%s\"" % [r.size.x, w, name])
			return
		# the text drawn may be wider than the box when nothing clips it
		var al = l.horizontal_alignment
		var x0 = r.position.x if al == HORIZONTAL_ALIGNMENT_LEFT else (r.end.x - w if al == HORIZONTAL_ALIGNMENT_RIGHT else r.get_center().x - w / 2)
		r = Rect2(x0, r.position.y, max(w, 1), r.size.y)
	# clipped by an ancestor (horizontal only: vertical clipping is scrolling)
	var p = l.get_parent()
	while p != null and p is Control:
		if p.clip_contents and not (p is ScrollContainer):
			var pr = p.get_global_rect()
			if r.position.x < pr.position.x - 2 or r.end.x > pr.end.x + 2:
				out.append("cut by its panel: \"%s\"" % name)
				return
			if r.end.y < pr.position.y or r.position.y > pr.end.y:
				return      # clipped out of view
			r = r.intersection(pr)
			if r.size.x < 1 or r.size.y < 1:
				return
		if p is ScrollContainer:
			var pr2 = p.get_global_rect()
			if r.end.y < pr2.position.y or r.position.y > pr2.end.y:
				return      # scrolled out of view
			if (r.position.x < pr2.position.x - 2 or r.end.x > pr2.end.x + 2) and p.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
				out.append("cut by its scroll box: \"%s\"" % name)
				return
			r = r.intersection(pr2)      # only the part inside the scroll box shows
			if r.size.x < 1 or r.size.y < 1:
				return
			break
		p = p.get_parent()
	if r.position.x < vp.position.x - 1 or r.end.x > vp.end.x + 1 or r.end.y > vp.end.y + 1 or r.position.y < vp.position.y - 1:
		out.append("off screen: \"%s\"" % name)
	elif r.position.x < inner.position.x or r.end.x > inner.end.x or r.end.y > inner.end.y or r.position.y < inner.position.y:
		out.append("too close to the edge of the glass: \"%s\"" % name)
	elif hole.size.x > 0 and r.grow(-2).intersects(hole):
		out.append("under the camera: \"%s\"" % name)


func snap(tag: String, wait := 0.3):
	# a live auction rebuilds itself every 0.8 s: hold it still so the shot is not taken halfway through a rebuild
	if main.stack.size() > 0 and "ticking" in main.stack[-1]:
		main.stack[-1].ticking = false
	for i in 4:
		await main.get_tree().process_frame
	await main.get_tree().create_timer(wait).timeout
	var img = main.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out_dir)
	img.save_png(out_dir + "/%02d_%s.png" % [n, tag])
	var bad = audit(main)
	print("shot ", n, " ", tag, "  layout problems: ", bad.size())
	for b in bad:
		print("   ! ", b)
		problems.append("%02d_%s: %s" % [n, tag, b])
	n += 1
	if tag == stop_at:
		finish()
		await main.get_tree().create_timer(60).timeout


func want(k: String) -> bool:
	return only.is_empty() or k in only


func top():
	return main.stack[-1]


func run(m):
	main = m
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a.begins_with("stop="):
			stop_at = a.substr(5)
		if a.begins_with("text="):
			# the player's text size (0 normal, 1 large, 2 extra large): the fit check runs the biggest too
			G.settings["text"] = int(a.substr(5))
			main.reskin()
	await snap("menu", 0.6)
	UI.close_sheet()
	main.open("howto")
	await snap("howto")
	main.back()
	main.open("extras")
	await snap("extras")
	main.back()
	# new career, step by step
	main.open("new_career", {"slot": 2})
	var nc = top()
	await snap("new_you")
	# the year drop-down open (our own list: a drag scrolls, a clean tap picks)
	var dds = nc.find_children("*", "PanelContainer", true, false).filter(func(n): return n.has_meta("sel"))
	if dds.size() >= 3:
		for pr in [true, false]:
			var ev = InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = pr
			dds[2].gui_input.emit(ev)
		await snap("new_year_pick")
		UI.close_sheet()
	nc.fn = "Sudhi"
	nc.ln = "Test"
	nc.step = 1
	nc.refresh()
	await snap("new_skills")
	nc.unemployed = true
	nc.offers = nc._make_offers()
	nc.step = 5
	nc.refresh()
	await snap("new_jobs")
	nc.unemployed = false
	nc.step = 2
	nc.refresh()
	await snap("new_league")
	nc.lg_i = 2 if "eng" in only else 0
	nc.step = 3
	nc.refresh()
	if nc.lg_i == 0:
		nc.swaps = {"DCH": nc.world.leagues[0].clubs[9]}
		nc._rebuild()
		nc.refresh()
	await snap("new_custom")
	nc.own_edit = true
	nc.refresh()
	await snap("new_own")
	nc.own_edit = false
	nc.step = 4
	nc.refresh()
	nc.club_i = nc.world.leagues[nc.lg_i].clubs[3]
	nc.refresh()
	await snap("new_club")
	nc._start()
	await snap("home_jan")
	main.open("editor", {})
	var ed = top()
	ed.tab = 1
	ed.pid = G.uc().players[0]
	ed.refresh()
	await snap("editor")
	main.back()
	for sc in ["squad", "player", "table", "fixtures", "club", "owner", "finances", "retain", "search", "inbox", "history"]:
		if not want(sc) and not want("all"):
			continue
		var args = {}
		if sc == "player":
			args = {"pid": G.uc().players[0]}
		main.root(sc, args)
		await snap(sc)
	main.root("squad", {"tab": 1})
	await snap("squad_xi")
	for t in [2, 3]:
		main.root("squad", {"tab": t})
		await snap("squad_tab%d" % t)
	# fielding: a saved field of the user's own, the Fielding tab, the picker and the editor (a 5-out field checked
	# against the powerplay rules shows red fielders)
	var FLD = load("res://scripts/field.gd")
	var tac = load("res://scripts/screens/squad.gd").tac_of(G.uc())
	FLD.lib(tac).append({"id": "c1", "name": "Death trap with a very long name", "spots": FLD.preset("death").spots.duplicate(true), "pp": false})
	tac.field["death"] = "c1"
	main.root("squad", {"tab": 5})
	await snap("squad_fielding")
	load("res://scripts/screens/field_edit.gd").pick(tac, true, "c1", func(_v): pass)
	await snap("field_pick")
	UI.close_sheet()
	main.open("field_edit", {"id": "", "pp": true, "from": "defensive"})
	await snap("field_edit")
	main.open("field_edit", {"id": "c1"})
	await snap("field_edit_saved")
	for pg in [0, 1, 2]:
		main.root("player", {"pid": G.uc().players[1], "page": pg})
		await snap("player_p%d" % pg)
	var other = G.s.pool[0]
	main.root("player", {"pid": other})
	await snap("player_pool")
	# shortlist a few from the pool (one of them well down the lot order) so the auction can skip to them
	var vals = G.s.pool.duplicate()
	vals.sort_custom(func(x, y): return G.value(G.s.players[x]) > G.value(G.s.players[y]))
	for k in [3, 40, 90]:
		if k < vals.size():
			G.toggle_short(vals[k])
	main.root("search", {"list": "pool", "grp": "search"})
	await snap("auction_pool")
	top().f_attr = [["spd", 14]]
	top()._filters()
	await snap("pool_filters")
	UI.close_sheet()
	top().f_attr = []
	top().role = 6
	top().refresh()
	await snap("pool_shortlist")
	top().role = 0
	main.root("player", {"pid": vals[40]})
	await snap("player_unsigned")
	for t in [0, 1, 2]:
		main.root("staff", {"tab": t})
		await snap("staff_%d" % t)
	main.root("owner")
	await snap("owner_jan")
	# to the auction
	var s = G.s
	while s.auction == null and not G.ul().auction_done and s.day < G.ymd(s.year, 6, 1):
		G.advance_day()
	if s.auction != null:
		main.root("auction")
		await snap("auction_lot", 1.0)
		var au = top()
		au._bid()
		await snap("auction_bid", 0.2)
		# a busy room: every franchise keen, several raises (Sudhi's phone: the list ran under the BID button)
		var a = s.auction
		for cid in G.ul().clubs:
			if cid != G.uc().id:
				a.max[cid] = max(int(a.max.get(cid, 0)), a.price * 3)
		var rr = RandomNumberGenerator.new()
		for i in 8:
			AU.ai_step(rr)
		au.refresh()
		await snap("auction_busy", 0.4)
		au._start_ticks()
		await main.get_tree().create_timer(4.5).timeout
		await snap("auction_later")
		# pick a player in the pool, then "Bid for this player"
		if vals.size() > 60 and AU.lot_ahead(vals[60]):
			au.ticking = false
			main.root("player", {"pid": vals[60]})
			await snap("player_bid")
			main.root("auction", {"jump": vals[60]})
			await snap("auction_jump", 0.5)
			UI.close_sheet()
			au = top()
		if AU.next_short() >= 0:
			au.ticking = false
			au._skip()
			await snap("auction_skip", 0.4)
			UI.close_sheet()
			await snap("auction_short", 0.4)
		au.ticking = false
		AU.sim_rest(true)
	main.root("auction")
	await snap("auction_done", 0.6)
	main.root("squad")
	await snap("squad_after")
	# club perks: the sheet, and the placeholder advert
	var PKS = load("res://scripts/perks.gd")
	PKS.open_sheet()
	await snap("perks_sheet")
	UI.close_sheet()
	PKS._show_ad("Recovery Spa Day", func(): pass)
	await snap("perk_ad", 1.3)
	for n in main.overlay.get_children():
		n.queue_free()
	if UI.has_meta("ad_open"):
		UI.remove_meta("ad_open")
	# to the first match
	var guard = 0
	while G.user_fixture_today() == null and guard < 400:
		G.advance_day()
		guard += 1
	main.root("home")
	await snap("home_matchday")
	var f = G.user_fixture_today()
	main.root("match", {"fx": f})
	await snap("match_pre")
	var mt = top()
	mt._do_toss()
	await snap("match_toss")
	if mt.m.toss.get("bat", -1) == -1:
		mt.m.choose_toss(false)
		mt.refresh()
	await snap("match_break0")
	mt._go("over")
	await main.get_tree().create_timer(2.0).timeout
	await snap("match_playing")
	while mt.running:
		await main.get_tree().create_timer(0.3).timeout
	await snap("match_over1")
	mt.to_over = 10
	G.settings["mspeed"] = 2
	mt._go("to")
	while mt.running:
		await main.get_tree().create_timer(0.3).timeout
	await snap("match_to10")
	for pg in [1, 2, 3]:
		mt._set_page(pg)
		await snap("match_page%d" % pg)
	mt._set_page(0)
	for dv in [[{"kind": "lbw", "given": false, "truth": true, "side": 0, "reviewed": true, "overturned": true}, "drs_out"],
			[{"kind": "lbw", "given": true, "truth": false, "side": 0, "reviewed": true, "overturned": true}, "drs_notout"],
			[{"kind": "caught behind", "given": true, "truth": true, "side": 0, "reviewed": true}, "drs_edge"]]:
		var dw = load("res://scripts/widgets/drs.gd").new()
		dw.setup(dv[0], 77)
		main.add_child(dw)
		dw.t = 6.0
		dw.set_process(false)
		await snap(dv[1])
		dw.queue_free()
	mt._go("inns")
	while mt.running:
		await main.get_tree().create_timer(0.3).timeout
	await snap("match_inns_break")
	for g2 in 20:
		if mt.m.cur >= 1 or mt.m.done:
			break
		if mt.m.pending != null:
			mt._answer_review(false)
		mt._go("inns")
		while mt.running:
			await main.get_tree().create_timer(0.3).timeout
	if mt.m.pending != null:
		mt._answer_review(false)
	G.ui["break_seen"] = true
	mt.refresh()
	await snap("match_second")
	for pg in [1, 2, 3]:
		mt._set_page(pg)
		await snap("match_second_page%d" % pg)
	mt._set_page(0)
	mt._go("all")
	await snap("match_result", 0.5)
	mt.tab = 1
	mt.refresh()
	await snap("match_card2")
	main.root("home")
	await snap("home_after")
	main.root("owner")
	await snap("owner_season")
	main.root("fixtures")
	await snap("fixtures_season")
	main.root("table", {"lg": 0})
	await snap("table_after")
	main.root("stats")
	await snap("stats")
	main.root("table", {"lg": 0})
	main.stack[-1].pick_league()
	await snap("table_picker")
	UI.close_sheet()
	for t in 4:
		main.root("club", {"tab": t})
		await snap("club_%d" % t)
	main.root("wcc")
	await snap("wcc_before")
	main.root("trades")
	await snap("trades")
	for t in 3:
		main.root("records", {"tab": t})
		await snap("records_%d" % t)
	G.WC.draw()
	for wf in G.s.fixtures:
		if wf.get("wcc", false) and wf.stage.begins_with("Group") and wf.round == 1:
			G.play_fixture(wf)
	main.root("wcc")
	await snap("wcc_groups")
	var dl = load("res://scripts/widgets/dls.gd").new()
	dl.setup("Bengaluru Royals", 14, 131, [62, 2], 48, 184)
	main.add_child(dl)
	await snap("dls")
	dl.queue_free()
	# a front page and the awards night
	var big = G.uc().players[0]
	G.paper_sale(G.s.players[big], G.uc(), int(G.ul().purse * 0.14), G.uc().lg)
	main.show_papers()
	await snap("paper")
	UI.close_sheet()
	var lgu = G.ul()
	lgu["awards"] = G._awards(lgu)
	G.s.review = {"year": G.s.year, "finish": 3, "verdict": "", "sacked": false, "awards": [lgu.awards]}
	main.root("awards")
	await main.get_tree().create_timer(3.0).timeout
	await snap("awards")
	G.s.review = null
	finish()


func finish():
	var lf = FileAccess.open(out_dir + "/layout.txt", FileAccess.WRITE)
	lf.store_string("\n".join(problems) + "\n")
	lf.close()
	print("LAYOUT PROBLEMS: %d" % problems.size())
	print("SHOTS DONE")
	main.get_tree().quit()
