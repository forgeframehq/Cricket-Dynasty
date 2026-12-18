extends RefCounted
# Dev tool: drives the game through its screens and saves screenshots to /tmp/shots.
#   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1600x720 -- --shots [only=a,b]

const W = preload("res://scripts/world.gd")
const AU = preload("res://scripts/auction.gd")

var main
var n := 0
var only: Array = []


func snap(tag: String, wait := 0.3):
	for i in 4:
		await main.get_tree().process_frame
	await main.get_tree().create_timer(wait).timeout
	var img = main.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%02d_%s.png" % [n, tag])
	print("shot ", n, " ", tag)
	n += 1


func want(k: String) -> bool:
	return only.is_empty() or k in only


func top():
	return main.stack[-1]


func run(m):
	main = m
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.substr(5).split(","))
	await snap("menu", 0.6)
	# new career, step by step
	main.open("new_career", {"slot": 2})
	var nc = top()
	await snap("new_you")
	nc.mname = "Sudhi Test"
	nc.step = 1
	nc.refresh()
	await snap("new_league")
	nc.lg_i = 2 if "eng" in only else 0
	nc.step = 2
	nc.refresh()
	nc.club_i = nc.world.leagues[nc.lg_i].clubs[3]
	nc.refresh()
	await snap("new_club")
	nc._start()
	await snap("home_jan")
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
	for pg in [0, 1, 2]:
		main.root("player", {"pid": G.uc().players[1], "page": pg})
		await snap("player_p%d" % pg)
	var other = G.s.pool[0]
	main.root("player", {"pid": other})
	await snap("player_pool")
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
		await main.get_tree().create_timer(3.5).timeout
		await snap("auction_later")
		au.ticking = false
		AU.sim_rest(true)
	main.root("auction")
	await snap("auction_done", 0.6)
	main.root("squad")
	await snap("squad_after")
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
	print("SHOTS DONE")
	main.get_tree().quit()
