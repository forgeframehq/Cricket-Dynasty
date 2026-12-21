extends RefCounted
# Dev tool: plays a scripted tour of the game for the trailer and records it with Godot's Movie Maker.
#   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 \
#     --resolution 1920x1080 --fixed-fps 30 --write-movie /tmp/trailer/raw.avi -- --trailer out=/tmp/trailer
# Every shot is marked by frame number in <out>/cues.json, so tools/trailer/make_trailer.py can cut the shots it wants
# and skip the frames where the game is working between them (sims, the auction running on).

var main
var out_dir := "/tmp/trailer"
var cues: Array = []
var club_name := "Bengaluru Royals"
var png := false        # png: also save a PNG still of every held shot


func frame() -> int:
	return Engine.get_frames_drawn()


func hold(tag: String, secs: float):
	# let the screen settle, then mark the shot and let it run for secs
	await main.get_tree().create_timer(0.35).timeout
	var a = frame()
	if png:
		# full-quality stills for store pages and hand-made trailers
		DirAccess.make_dir_recursive_absolute(out_dir + "/stills")
		main.get_viewport().get_texture().get_image().save_png(out_dir + "/stills/%02d_%s.png" % [cues.size(), tag])
	await main.get_tree().create_timer(secs).timeout
	cues.append({"tag": tag, "start": a, "end": frame()})
	print("cue ", tag, " ", a, "-", frame())


func mark_start(tag: String) -> Dictionary:
	var c = {"tag": tag, "start": frame(), "end": -1}
	cues.append(c)
	return c


func mark_end(c: Dictionary):
	c.end = frame()
	if png:
		DirAccess.make_dir_recursive_absolute(out_dir + "/stills")
		main.get_viewport().get_texture().get_image().save_png(out_dir + "/stills/%02d_%s_end.png" % [cues.size(), c.tag])
	print("cue ", c.tag, " ", c.start, "-", c.end)


func top():
	return main.stack[-1]


func run(m):
	main = m
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out_dir = a.substr(4)
		if a == "png":
			png = true
		if a.begins_with("club="):
			club_name = a.substr(5)
	G.settings["mspeed"] = 1
	# no first-launch language sheet in the trailer
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	UI.close_sheet()
	G.settings["lang"] = "en"
	main.root("menu")
	await hold("menu", 4.0)
	# a new career: league, then the franchise
	main.open("new_career", {"slot": 2})
	var nc = top()
	nc.fn = "Arjun"
	nc.ln = "Mehta"
	nc.step = 2
	nc.refresh()
	await hold("new_league", 3.0)
	nc.lg_i = 0
	nc.step = 4
	nc.refresh()
	for c in nc.world.leagues[0].clubs:
		if nc.world.clubs[c].name == club_name:
			nc.club_i = c
	if nc.club_i < 0:
		nc.club_i = nc.world.leagues[0].clubs[7]
	nc.refresh()
	await hold("new_club", 3.0)
	nc._start()
	_plain_names()
	await hold("home_jan", 3.0)
	main.root("squad", {"tab": 1})
	await hold("squad_xi", 3.0)
	main.root("player", {"pid": G.uc().players[0]})
	await hold("player", 3.0)
	main.root("club", {"tab": 0})
	await hold("club_0", 3.0)
	main.root("finances")
	await hold("finances", 3.0)
	# the auction
	var s = G.s
	while s.auction == null and not G.ul().auction_done and s.day < G.ymd(s.year, 6, 1):
		G.advance_day()
	if s.auction != null:
		main.root("auction")
		await hold("auction_lot", 2.5)
		var au = top()
		var c1 = mark_start("auction_bidding")
		au._bid()
		await main.get_tree().create_timer(0.8).timeout
		au._start_ticks()
		await main.get_tree().create_timer(12.0).timeout
		mark_end(c1)
		au.ticking = false
		AU_sim_rest()
	main.root("squad")
	await hold("squad_after", 2.5)
	# the first match
	var guard = 0
	while G.user_fixture_today() == null and guard < 400:
		G.advance_day()
		guard += 1
	main.root("home")
	await hold("home_matchday", 3.0)
	_boost_xi()
	var f = G.user_fixture_today()
	main.root("match", {"fx": f})
	await hold("match_pre", 3.0)
	var mt = top()
	mt._do_toss()
	await hold("match_toss", 2.5)
	if mt.m.toss.get("bat", -1) == -1:
		mt.m.choose_toss(false)
		mt.refresh()
	await hold("match_break0", 2.5)
	for ov in 2:
		var c2 = mark_start("match_over%d" % ov)
		await play_over(mt)
		mark_end(c2)
	mt._set_page(3)
	await hold("match_plan", 3.0)
	mt._set_page(0)
	mt.to_over = 12
	G.settings["mspeed"] = 2
	mt._go("to")
	while mt.running:
		await main.get_tree().create_timer(0.3).timeout
	G.settings["mspeed"] = 1
	var c3 = mark_start("match_over_mid")
	await play_over(mt)
	mark_end(c3)
	mt._set_page(1)
	await hold("match_scorecard", 3.0)
	mt._set_page(2)
	await hold("match_stats", 3.0)
	mt._set_page(0)
	# ball tracking, played out
	var dw = load("res://scripts/widgets/drs.gd").new()
	dw.setup({"kind": "lbw", "given": false, "truth": true, "side": 0, "reviewed": true, "overturned": true}, 77)
	main.add_child(dw)
	var c4 = mark_start("drs")
	await main.get_tree().create_timer(7.0).timeout
	mark_end(c4)
	dw.queue_free()
	# the chase, then the last over
	mt._go("inns")
	while mt.running:
		await main.get_tree().create_timer(0.3).timeout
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
	await hold("match_second", 2.5)
	mt.to_over = 18
	G.settings["mspeed"] = 2
	mt._go("to")
	while mt.running:
		await main.get_tree().create_timer(0.3).timeout
		if mt.m.pending != null:
			mt._answer_review(false)
	G.settings["mspeed"] = 1
	if not mt.m.done:
		var c5 = mark_start("match_death")
		await play_over(mt)
		mark_end(c5)
	mt._go("all")
	await hold("match_result", 3.5)
	main.root("table", {"lg": 0})
	await hold("table", 3.0)
	main.root("wcc")
	await hold("wcc", 3.0)
	var big = G.uc().players[0]
	G.paper_sale(G.s.players[big], G.uc(), int(G.ul().purse * 0.14), G.uc().lg)
	main.show_papers()
	await hold("paper", 3.5)
	UI.close_sheet()
	var lgu = G.ul()
	lgu["awards"] = G._awards(lgu)
	G.s.review = {"year": G.s.year, "finish": 1, "verdict": "", "sacked": false, "awards": [lgu.awards]}
	main.root("awards")
	var c6 = mark_start("awards")
	await main.get_tree().create_timer(5.0).timeout
	mark_end(c6)
	G.s.review = null
	main.root("records", {"tab": 0})
	await hold("records", 3.0)
	finish()


const FAMOUS = {"Kohli": "Kohl", "Dhoni": "Dhonde", "Tendulkar": "Tendle", "Bumrah": "Bumra", "Pandya": "Pande",
	"Gill": "Gilles", "Jadeja": "Jadhav", "Rohit": "Rohan"}


func _plain_names():
	# made-up names can still land on a famous surname (a "V Kohli" at Bengaluru): swap those for the trailer
	var ps = G.s.players
	for p in (ps.values() if ps is Dictionary else ps):
		if p is Dictionary:
			for k in ["fn", "ln"]:
				if FAMOUS.has(str(p.get(k, ""))):
					p[k] = FAMOUS[p[k]]


func _boost_xi():
	# staged for the trailer: the user's side gets a few points everywhere so the featured match is usually a win
	for pid in G.uc().players:
		var p = G.s.players[pid]
		for k in p.r:
			p.r[k] = minf(20.0, p.r[k] + 3.0)
		load("res://scripts/world.gd").sync(p)


func play_over(mt):
	# one whole over at normal speed; reviews the AI asks about are turned down so play goes on
	for i in 4:
		mt._go("over")
		while mt.running:
			await main.get_tree().create_timer(0.1).timeout
		if mt.m.pending != null:
			await main.get_tree().create_timer(1.2).timeout
			mt._answer_review(false)
			continue
		break
	await main.get_tree().create_timer(1.0).timeout


func AU_sim_rest():
	load("res://scripts/auction.gd").sim_rest(true)


func finish():
	DirAccess.make_dir_recursive_absolute(out_dir)
	var f = FileAccess.open(out_dir + "/cues.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(cues, "  "))
	f.close()
	print("TRAILER DONE")
	main.get_tree().quit()
