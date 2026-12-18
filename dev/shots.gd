extends RefCounted
# Dev tool: opens screens and saves screenshots to /tmp/shots.
#   xvfb-run -a -s "-screen 0 1600x720x24" godot --path . --audio-driver Dummy --rendering-driver opengl3 --resolution 1600x720 -- --shots [only=a,b] [club=ID] [days=N] [notch=PX]

var main
var n := 0


func snap(tag: String, wait := 0.3):
	for i in 4:
		await main.get_tree().process_frame
	await main.get_tree().create_timer(wait).timeout
	var img = main.get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute("/tmp/shots")
	img.save_png("/tmp/shots/%02d_%s.png" % [n, tag])
	n += 1


func run(m):
	main = m
	var only: Array = []
	var club = 1
	var days = 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="):
			only = Array(a.substr(5).split(","))
		if a.begins_with("club="):
			club = int(a.substr(5))
		if a.begins_with("days="):
			days = int(a.substr(5))
	var want = func(k): return only.is_empty() or k in only
	if "--intro" in OS.get_cmdline_user_args():
		await snap("intro_card", 1.2)
		await snap("intro_film", 4.4)
		await snap("intro_title", 6.6)
		main._end_intro()
	if want.call("menu"):
		await snap("menu")
	if want.call("settings0"):
		main.open("settings")
		await snap("settings_title")
		main.back()
	if want.call("faces") and not only.is_empty():
		var cv2 = ColorRect.new()
		cv2.color = Color("1a1530")
		cv2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		main.add_child(cv2)
		var g2 = GridContainer.new()
		g2.columns = 8
		g2.position = Vector2(20, 10)
		cv2.add_child(g2)
		var FC = load("res://scripts/widgets/face.gd")
		for i in 16:
			var fc = FC.new()
			fc.custom_minimum_size = Vector2(150, 150)
			fc.setup(FC.default_face() if i == 0 else FC.random(i * 7919))
			g2.add_child(fc)
		await snap("faces", 0.5)
		cv2.queue_free()
		load("res://scripts/face_editor.gd").open({}, func(nf): pass)
		await snap("face_editor", 0.5)
		UI.close_sheet()
	if want.call("badges") and not only.is_empty():
		# small (flat) and big (premium) badge side by side for the first 24 database clubs
		var raw = DB.load_db()
		var cv = ColorRect.new()
		cv.color = Color("1a1530")
		cv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		main.add_child(cv)
		var g = GridContainer.new()
		g.columns = 6
		g.position = Vector2(20, 10)
		cv.add_child(g)
		for i in 24:
			var c = raw.clubs[i]
			var d = {"c1": c.c1, "c2": c.c2, "short": c.short, "id": i, "name": c.name}
			var hb = HBoxContainer.new()
			hb.add_child(UI.badge(d, 22))
			hb.add_child(UI.badge(d, 34))
			hb.add_child(UI.badge(d, 90))
			g.add_child(hb)
		await snap("badges", 0.5)
		cv.queue_free()
	if want.call("divs") and not only.is_empty():
		# the new divisions: Spain's league list, Primera Federación's clubs with the divisions row, Portugal (world)
		main.open("new_career", {"slot": 0})
		var nc2 = main.stack[-1]
		nc2.nat = "Spain"
		nc2.refresh()
		await snap("divs_spain")
		var allc = G.WD.all_cat()
		for wi in allc.size():
			if allc[wi][0] == "Primera Federación":
				nc2.wl = wi
		nc2.refresh()
		await snap("divs_primera")
		nc2.wl = -1
		nc2.nat = "Brazil"
		nc2.refresh()
		await snap("divs_brazil")
		nc2.nat = ""
		nc2.cont = "South America"
		nc2.refresh()
		await snap("divs_samerica")
		main.back()
	if want.call("new"):
		main.open("new_career", {"slot": 0})
		await snap("new_0")
		var nc = main.stack[-1]
		if nc.has_method("dev_step"):
			for i in 6:
				if not nc.dev_step():
					break
				await snap("new_%d" % (i + 1))
	G.new_game("Sudhi", club)
	if want.call("intro"):
		main.root("intro", {"kind": "appoint"})
		await snap("intro", 1.2)
		main.root("intro", {"kind": "board"})
		await snap("intro_board")
	if want.call("swap") and not only.is_empty():
		G.s.user["swap_until"] = G.s.day + 28
		main.root("worldmap")
		await snap("swap_world")
		load("res://scripts/screens/worldmap.gd").playable_sheet()
		await snap("swap_sheet")
		UI.close_sheet()
	for i in 3:
		G.advance()
	for i in days:
		# play on so screens have results, finances and news to show
		var fx0 = G.user_fixture_today()
		if fx0 != null:
			var sim0 = G.new_sim(fx0, false)
			while sim0.phase < 4:
				sim0.step()
			G.apply_match(sim0)
		G.advance()
	var c = G.uc()
	if want.call("tacsetup") and not only.is_empty():
		main.root("home")
		await snap("setup_style", 0.8)
		main.close_sheet()
		G.TC.set_style(c, 1)
		preload("res://scripts/screens/tac_sheets.gd").pick_link(-1, func(): pass)
		await snap("setup_link", 0.8)
		main.close_sheet()
		UI.confirm("Take Overlap?", "This is permanent. Link-up plays cannot be swapped for another later; you only gain more with each coaching badge.", "Lock it in", func(): pass, false, func(): pass)
		await snap("setup_confirm", 0.6)
		main.close_sheet()
	G.s.user["tac_set"] = true
	var simple = ["home", "inbox", "squad", "tactics", "training", "fixtures", "finances", "campus", "board", "trophies", "jobs", "table", "comps", "stats", "transfers", "scouting", "club"]
	if want.call("trophies"):
		G.s.user.trophies = ["Premier League 2026/27", "FA Cup 2026/27", "UEFA Champions League 2027/28", "EFL Cup 2027/28"]
	for k in simple:
		if want.call(k):
			main.root(k, {"lg": c.lg} if k in ["table", "stats"] else {})
			await snap(k)
	if want.call("dense"):
		main.root("fixtures")
		main.stack[-1].mode = 1
		main.stack[-1].refresh()
		await snap("fixtures_round")
		main.root("clubview", {"cid": 2})
		await snap("clubview")
	if want.call("srch"):
		main.root("search", {"list": "bargains", "grp": "search"})
		await snap("bargains")
		main.stack[-1].cust = true
		main.stack[-1].refresh()
		await snap("cust_general")
		main.stack[-1].ctab = 1
		main.stack[-1].refresh()
		await snap("cust_pos")
		main.stack[-1].ctab = 2
		main.stack[-1].refresh()
		await snap("cust_attr")
		main.stack[-1]._template(G.s.players[G.uc().xi[9]])
		main.stack[-1].cust = false
		main.stack[-1].refresh()
		await snap("similar")
	if want.call("manage"):
		main.root("player", {"pid": G.uc().xi[9], "page": 6})
		await snap("manage_own")
		var other = -1
		for q in G.s.players.values():
			if q.club >= 0 and q.club != G.uc().id and q.ovr > 84:
				other = q.id
				break
		main.root("player", {"pid": other, "page": 6})
		await snap("manage_other")
	if want.call("plans"):
		var pc = G.uc()
		G.TC.plans_init(pc)
		pc.plans.append({"n": "Main 4-3-3", "pr": G.make_preset(pc)})
		G.set_formation(pc, "4-2-3-1")
		pc.ment = 3
		pc.plans.append({"n": "Chase the game", "pr": G.make_preset(pc)})
		G.set_formation(pc, "5-3-2")
		pc.ment = 1
		pc.plans.append({"n": "Shut up shop", "pr": G.make_preset(pc)})
		G.TC.plan_use(pc, 0)
		pc.sheets[0] = {"n": "First team", "xi": pc.xi.duplicate(), "bench": pc.bench.duplicate()}
		main.root("plans")
		await snap("plans")
		for ti in [1, 2, 3]:
			main.stack[-1].tab = ti
			main.stack[-1].refresh()
			await snap("plans_%d" % ti)
		for ti in [2, 3]:
			main.root("tactics", {"tab": ti})
			await snap("tac_overlay_%d" % ti)
	if want.call("home3d"):
		main.root("home3d")
		await snap("home3d", 1.0)
		for ri in [0, 1, 2, 3, 4]:
			main.stack[-1].room = ri
			main.stack[-1].refresh()
			await snap("home3d_room%d" % ri, 0.6)
		G.OPS.life().home = 4
		main.stack[-1].room = -1
		main.stack[-1].refresh()
		await snap("home3d_mansion", 0.8)
	if want.call("cal"):
		main.root("calendar")
		await snap("calendar")
		main.travel_menu()
		await snap("travel", 0.6)
		main.close_sheet()
	if want.call("kit"):
		main.root("kit")
		await snap("kit")
		main.stack[-1].preview = G.OPS.sponsor_offers()[1].name
		G.uc()["kitp"] = 1
		main.stack[-1].refresh()
		await snap("kit_preview")
		G.s.user["sponsor"] = G.OPS.sponsor_offers()[1]
		G.uc()["kitp"] = 4
		main.stack[-1].refresh()
		await snap("kit_signed")
		G.OPS.spx_sign("back", G.OPS.spx_offers("back")[0])
		G.OPS.spx_sign("sleeve", G.OPS.spx_offers("sleeve")[0])
		main.stack[-1].facing_back = true
		main.stack[-1].refresh()
		await snap("kit_back", 0.8)
		main.stack[-1].which = 1
		main.stack[-1].facing_back = false
		main.stack[-1].refresh()
		await snap("kit_away", 0.8)
	if want.call("rail"):
		for k in ["club", "manager", "world", "search", "options"]:
			main.root("home")
			main.open_menu(k)
			await snap("menu_" + k)
		main.close_menu()
	if want.call("settings"):
		main.root("settings", {"grp": "options"})
		await snap("settings")
	if want.call("skins"):
		for k in ["midnight", "pitch", "crimson", "graphite"]:
			G.settings["skin"] = k
			main.root("home")
			main.reskin()
			await snap("skin_" + k)
		G.settings["skin"] = "dynasty"
		G.settings["club_accent"] = true
		main.root("squad")
		main.reskin()
		await snap("skin_club")
		G.settings["club_accent"] = false
		main.reskin()
	if want.call("exit"):
		main.root("home")
		main.back()
		await snap("exit", 0.6)
		main.close_sheet()
	if want.call("market"):
		G.MK.brief_start({"pos": "CB", "age": 1, "fee": 3, "foot": 0, "style": true, "link": ""})
		G.s.scout.brief.done = G.s.day
		G.MK.daily()
		main.root("scouting")
		await snap("scouting_brief")
		var lp = null
		for pid in G.s.clubs[6].players:
			var q = G.s.players[pid]
			if G.age(q) <= 21 and G.MK.loan_view(q).ok:
				lp = q
				break
		if lp != null:
			main.root("player", {"pid": lp.id, "page": 6})
			await snap("player_manage")
			main.stack[-1]._loan_in(lp)
			await snap("loan_sheet", 0.7)
			main.close_sheet()
		G.MK.dd_start()
		for i in 9:
			G.MK.dd_hour()
		main.root("deadline")
		await snap("deadline")
		G.s.erase("dd")
	if want.call("menus"):
		main.root("home")
		for k in ["club", "manager", "world", "search", "options"]:
			main.open_menu(k)
			await snap("menu_" + k)
		main.close_menu()
	if want.call("lists"):
		for k in ["medical", "contracts", "top50", "bargains"]:
			main.root("lists", {"kind": k, "grp": "club"})
			await snap("list_" + k)
	if want.call("social"):
		for i in 30:
			G.advance()
			var fx = G.user_fixture_today()
			if fx != null:
				var sim = G.new_sim(fx, false)
				while sim.phase < 4:
					sim.step()
				G.apply_match(sim)
		print("posts ", G.SOC.data().posts.size(), " ", G.SOC.post("Proud of the lads, great win. Haaland was superb"))
		main.root("hub", {"kind": "social", "grp": "manager"})
		await snap("social")
	if want.call("staff"):
		main.root("staff", {"grp": "club"})
		await snap("staff", 0.6)
		var st = main.stack[-1]
		st.role_f = 1
		st.refresh()
		await snap("staff_ass")
		var sid = G.s.staff_free[0]
		st.detail(G.s.staff[sid], "ass", st.refresh)
		await snap("staff_offer", 0.5)
		UI.close_sheet()
	if want.call("ssearch"):
		main.root("staffsearch", {"grp": "search"})
		await snap("staffsearch", 0.6)
		var sq = main.stack[-1]
		sq.job = 2
		sq.min_i = 2
		sq.refresh()
		await snap("staffsearch_coach")
	if want.call("snet"):
		G.SN.ensure()
		var scs = G.SN.scouts()
		if scs.size() > 0:
			G.SN.start(scs[0], "youth", "South America", 2, 0, 0, 0, 0)
		var mk = G.SN.market()
		if mk.size() > 0 and G.SN.hire(G.s.staff[mk[0]]) == "":
			G.SN.start(G.s.staff[mk[0]], "senior", "Iberia", 3, 0, 1, 0, 2)
		for d in 40:
			G.advance_day()
		main.root("scoutnet", {"grp": "search"})
		await snap("scout_net", 0.6)
		var sn = main.stack[-1]
		sn.tab = 1
		sn.refresh()
		await snap("scout_reports")
		sn.tab = 2
		sn.refresh()
		await snap("scout_youth")
	if want.call("world"):
		for d in 30:
			G.advance_day()
		main.root("worldmap", {"grp": "world"})
		await snap("world_eu", 0.6)
		var wm = main.stack[-1]
		wm.cont = "South America"
		wm.refresh()
		await snap("world_sa")
		var bra = -1
		for l in G.s.leagues:
			if l.name == "Brasileirão":
				bra = l.id
		main.open("table", {"lg": bra})
		await snap("world_table", 0.5)
	if want.call("newworld"):
		main.root("new_career", {"slot": 0})
		var nc = main.stack[-1]
		nc.cont = "South America"
		nc.refresh()
		await snap("new_world", 0.5)
		nc.wl = 5
		nc.nat = "Brazil"
		nc.refresh()
		await snap("new_world_clubs", 0.5)
	if want.call("intl"):
		# play into February so the Asian Cup has been played
		var guard = 0
		while G.s.day < G.ymd(2027, 1, 20) and guard < 400:
			guard += 1
			var f = G.user_fixture_today()
			if f != null:
				G.sim_fixture(f)
			G.advance_day()
		main.root("intl", {"grp": "world"})
		await snap("intl", 0.6)
	if want.call("playable"):
		main.root("new_career", {"slot": 0})
		var nc2 = main.stack[-1]
		nc2._playable_sheet()
		await snap("playable", 0.6)
		UI.close_sheet()
	if want.call("mgrs"):
		main.root("managers", {"grp": "world"})
		await snap("managers", 0.6)
	if want.call("social"):
		G.SOC.data().handle = "KingSudhi"
		var oid = G.s.leagues[G.uc().lg].clubs[0] if G.s.leagues[G.uc().lg].clubs[0] != G.uc().id else G.s.leagues[G.uc().lg].clubs[1]
		G.MG.of(oid).feud = 55.0
		G.SOC.manager_post(oid, "Some people talk a lot. Saturday will tell us who is right.")
		var pl = G.s.players[G.uc().players[3]]
		G.SOC.player_post(pl, "Some people just don't see it.")
		G.SOC._rumour()
		main.root("social", {"grp": "manager"})
		await snap("social", 0.6)
		var so = main.stack[-1]
		so.tab = 3
		so.refresh()
		await snap("social_mentions")
	if want.call("story"):
		G.STY._post("Test story", "%s has knocked on your door." % G.pname(G.s.players[G.uc().players[5]]), "time", G.uc().players[5], ["Promise him games (3 starts in 6 weeks)", "Tell him to fight for his place", "Say you'd listen to loan offers"])
		main.root("inbox")
		var ib = main.stack[-1]
		ib.sel = 0
		ib.refresh()
		await snap("story", 0.5)
	if want.call("invest"):
		var lfi = G.OPS.life()
		lfi.cash = max(lfi.cash, 3000000)
		G.OPS.invest_week(lfi)
		G.OPS.market_init(lfi)
		G.OPS.trade(lfi, 4, 2000)
		G.OPS.trade(lfi, 9, 5000)
		G.OPS.trade(lfi, 13, 3000)
		for d in 25:
			G.advance_day()
		main.root("invest", {"grp": "manager"})
		await snap("invest", 2.0)
		var iv = main.stack[-1]
		iv.side = 1
		iv.refresh()
		await snap("invest_news")
		iv.side = 3
		iv.rng_i = 4
		iv.sel = 9
		iv.refresh()
		await snap("invest_prop")
	if want.call("hub"):
		for k in ["press", "doc", "invest", "owner", "life", "contract", "dressing", "fans", "sponsors", "request", "report", "identity", "analysis", "timeline", "philosophy", "tcentre", "awards", "scores", "standards", "findclub", "rolefinder", "status", "manual", "achieve", "fame", "editor"]:
			main.root("hub", {"kind": k, "grp": "club"})
			await snap("hub_" + k)
		main.root("lists", {"kind": "similar", "pid": c.xi[9], "grp": "search"})
		await snap("list_similar")
		main.root("lists", {"kind": "role", "rid": c.roles[9], "pos": c.slots[9][0], "grp": "search"})
		await snap("list_role")
	if want.call("growth"):
		# the player with the most movement in the squad, then the world's risers
		var best = c.players[0]
		for pid in c.players:
			if G.LV.history(G.s.players[pid]).size() > G.LV.history(G.s.players[best]).size():
				best = pid
		main.root("player", {"pid": best})
		await snap("growth_card")
		main.root("player", {"pid": best, "page": 5})
		await snap("growth")
		var rs = G.LV.risers(5)
		if rs.size() > 0:
			main.root("player", {"pid": rs[0].id, "page": 5})
			await snap("growth_riser")
		main.root("search", {"list": "risers", "grp": "world"})
		await snap("risers")
	if want.call("player"):
		main.root("search")
		await snap("search")
		main.stack[-1].view = 2
		main.stack[-1].refresh()
		await snap("search_attr")
		main.root("player", {"pid": c.xi[9]})
		await snap("player")
		for pg in [1, 2, 3, 4, 5, 6]:
			main.stack[-1].page = pg
			main.stack[-1].refresh()
			await snap("player_p%d" % pg)
		main.root("player", {"pid": G.s.clubs[2].players[0]})
		await snap("player_other")
		main.root("clubview", {"cid": 2})
		await snap("clubview")
	if want.call("deal"):
		var tp = G.s.players[G.s.clubs[2].players[7]]
		main.root("nego", {"pid": tp.id, "mode": "buy"})
		await snap("deal_new")
		var dd = G.DL.find(tp.id)
		var scd = main.stack[-1]
		scd.reply = "\u201c%s\u201d" % G.DL.enquire(dd)
		scd.reply_col = UI.AMBER
		scd.refresh()
		await snap("deal_club")
		scd.fee = int(dd.ask * 0.85)
		scd.swap = c.players[20]
		scd._bid(tp, false)
		await snap("deal_counter1")
		scd.fee = int(dd.ask)
		scd.swap = -1
		scd._bid(tp, false)
		await snap("deal_meet")
		G.s.day += 1
		G.DL.tick()
		main.root("nego", {"pid": tp.id, "mode": "buy"})
		await snap("deal_talks")
		var sc = main.stack[-1]
		sc.t.wage = int(sc.t.wage * 0.95)
		sc.t.bon = 3
		sc._offer_terms(tp)
		await snap("deal_counter")
		var dm = G.DL.demand(dd, sc.t)
		sc.t.wage = dm.wage
		sc.t.sign = dm.sign
		sc.t.agent = dm.agent
		c.budget = max(c.budget, dd.fee * 2)
		c.wage_budget += dm.wage * 2
		sc._offer_terms(tp)
		await snap("deal_done", 0.8)
		main.root("inbox")
		await snap("deal_inbox")
		main.root("player", {"pid": tp.id})
		main.stack[-1].page = 1
		main.stack[-1].refresh()
		await snap("deal_personal")
		main.stack[-1].page = 4
		main.stack[-1].refresh()
		await snap("deal_stats")
		G.s.offers.append({"id": 999, "pid": c.xi[5], "from": 3, "fee": G.nice(G.value(G.s.players[c.xi[5]]) * 1.1), "exp": G.s.day + 5, "haggled": false})
		if G.s.offers.size() > 0:
			main.root("nego", {"pid": c.xi[5], "mode": "sell", "oid": 999})
			await snap("deal_sell")
		main.root("nego", {"pid": c.xi[3], "mode": "renew"})
		await snap("deal_renew")
	if want.call("life"):
		G.OPS.life().cash = 2400000
		main.root("life")
		for i in 5:
			main.stack[-1].tab = i
			main.stack[-1].pick = -1
			main.stack[-1].refresh()
			await snap("life_%d" % i)
	if want.call("mycontract"):
		main.root("hub", {"kind": "contract", "grp": "manager"})
		await snap("mycontract")
		var hc = main.stack[-1]
		hc.mc_ask = int(G.OPS.salary() * 1.6)
		hc.mc_last = G.OPS.mc_propose(hc.mc_ask, 2, 1, 0)
		hc.refresh()
		await snap("mycontract_reply")
	if want.call("tactics2"):
		if G.s.user.links.is_empty():
			for id in G.TC.LINK_ORDER:
				if not G.TC.user_pair(id, c).is_empty() and G.s.user.links.size() < 2:
					G.s.user.links.append(id)
		main.root("tactics")
		await snap("tactics_0")
		var t = main.stack[-1]
		for i in [1, 2, 3, 4, 5]:
			t.tab = i
			t.refresh()
			await snap("tactics_%d" % i)
	if want.call("city"):
		for lv in [1, 3, 5]:
			for k in G.OPS.FAC:
				c.fac[k] = lv
			c.build = {"key": "training", "done": G.s.day + 40, "cost": 0} if lv == 3 else null
			main.root("campus")
			await snap("city%d" % lv)
			if lv == 3:
				main.stack[-1].sel = "stadium"
				main.stack[-1].zoom = 1.0
				main.stack[-1].refresh()
				await snap("city_sel")
	if want.call("md"):
		while G.user_fixture_today() == null:
			G.advance()
		G.settings["view"] = 1
		main.root("match", {"fx": G.user_fixture_today()})
		await snap("md_pre", 1.0)
		var ms = main.stack[-1]
		ms._kickoff()
		await snap("md_live", 2.0)
		ms._sim_to(30, false)
		await snap("md_missed", 0.6)
		main.close_sheet()
		print("M3DRUN playing=", ms.view3d.playing() if ms.view3d != null else "none", " stage=", ms.stage)
		ms._open_tactics()
		print("M3DRUN stack=", main.stack.size(), " top=", main.stack[-1].sname, " vis=", main.stack[-1].visible, " holder=", main.holder.get_child_count())
		await snap("md_tactics", 0.6)
		var cc = G.uc()
		var o1 = cc.xi[9]
		cc.xi[9] = cc.bench[0]
		main.stack[-1].refresh()
		await snap("md_tactics_sub", 0.6)
		main.back()
		await snap("md_back", 0.6)
		ms._team_sheet()
		await snap("md_shouts", 0.6)
		main.close_sheet()
		ms._sim_sheet()
		await snap("md_simsheet", 0.6)
		main.close_sheet()
		ms._sim_to(45, false)
		main.close_sheet()
		await snap("md_ht", 0.8)
		ms._resume_ht(0)
		ms._skip()
		await snap("md_ft", 0.8)
	if want.call("m3d"):
		for i in 8:
			if G.user_fixture_today() != null:
				break
			G.advance()
		G.settings["view"] = 0
		main.root("match", {"fx": G.user_fixture_today()})
		await snap("m3d_pre")
		var m3 = main.stack[-1]
		m3._kickoff()
		await snap("m3d_open", 2.5)
		m3.set_process(false)
		var sd0 = m3.sim.sd[0]
		for kind in ["cross", "big", "fk"]:
			m3.view3d.play({"t": "goal" if kind != "big" else "save", "s": 0, "p": sd0.xi[10], "k": kind, "as": sd0.xi[7], "blk": false})
			await snap("m3d_%s_a" % kind, 1.5)
			await snap("m3d_%s_b" % kind, 0.75)
			await snap("m3d_%s_c" % kind, 1.3)
			while m3.view3d.playing():
				await main.get_tree().process_frame
		m3.set_process(true)
		m3._skip()
		await main.get_tree().process_frame
	if want.call("m3drun"):
		for i in 8:
			if G.user_fixture_today() != null:
				break
			G.advance()
		G.settings["view"] = 1
		main.root("match", {"fx": G.user_fixture_today()})
		var mr = main.stack[-1]
		mr._kickoff()
		var waited = 0.0
		var shots_n = 0
		while mr.stage != "ft" and waited < 150.0:
			await main.get_tree().create_timer(0.5).timeout
			waited += 0.5
			if mr.stage == "ht":
				mr.stage = "live"
				mr.sim.phase = 3
			if mr.view3d != null and mr.view3d.playing() and shots_n < 3:
				shots_n += 1
				await snap("m3drun_%d" % shots_n, 0.9)
		print("M3DRUN stage=%s minute=%d score=%s waited=%.0f events=%d" % [mr.stage, mr.sim.minute, mr.sim.score_text(), waited, mr.sim.events.size()])
		await snap("m3drun_end")
		for e in mr.sim.events.slice(0, 14):
			if e.x != "":
				print("M3DRUN  ", e.m, " ", e.x)
		print("M3DRUN errlog ", G.errlog.snapshot())
		mr._skip()
	if want.call("city3d"):
		main.root("city3d")
		await snap("city3d", 1.0)
		main.stack[-1].sel = "training"
		main.stack[-1].yaw = 2.4
		main.stack[-1].dist = 12.0
		main.stack[-1].refresh()
		await snap("city3d_sel", 1.0)
	if want.call("scout"):
		for i in 8:
			if G.user_fixture_today() != null:
				break
			G.advance()
		G.TC.set_style(G.uc(), 0)
		main.root("match", {"fx": G.user_fixture_today()})
		await snap("scout_possession")
		G.TC.set_style(G.uc(), 2)
		main.root("match", {"fx": G.user_fixture_today()})
		await snap("scout_longcounter")
	if want.call("match"):
		for i in 8:
			if G.user_fixture_today() != null:
				break
			G.advance()
		main.root("home")
		await snap("home_matchday")
		var fx = G.user_fixture_today()
		main.root("match", {"fx": fx})
		await snap("match_pre")
		var ms = main.stack[-1]
		ms._kickoff()
		ms.speed = 2
		await main.get_tree().create_timer(6.0).timeout
		await snap("match_live")
		ms._open_tactics()
		await snap("match_live_tactics", 0.6)
		main.back()
		await main.get_tree().process_frame
		for tb in [1, 2, 3]:
			ms.tab = tb
			ms._build_tabs()
			ms._refresh_tab()
			await snap("match_tab%d" % tb)
		ms._team_sheet()
		await snap("match_team")
		main.close_sheet()
		ms._skip()
		await snap("match_ft")
	main.get_tree().quit()
