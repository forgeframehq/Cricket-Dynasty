extends RefCounted
# dev: how many lookalike stars each league's squads hold at career start (--starcount)
const W = preload("res://scripts/world.gd")


func run(main):
	var r = RandomNumberGenerator.new()
	r.seed = 77
	var w = W.new_world(r, 2027)
	G.new_game({"name": "Test"}, w, 0, 2027)
	var s = G.s
	for lg in s.leagues:
		var n = 0
		var tot = 0
		var miss = {}
		for cid in lg.clubs:
			for pid in s.clubs[cid].players:
				tot += 1
				if s.players[pid].get("star", false):
					n += 1
				else:
					var k = "%s %s" % [s.players[pid].nat, s.players[pid].role]
					miss[k] = miss.get(k, 0) + 1
		print("%s (%s): %d of %d squad players are lookalikes" % [lg.short, lg.country, n, tot])
		print("   made up: ", miss)
	var pool = s.pool.filter(func(pid): return s.players[pid].get("star", false)).size()
	print("auction pool lookalikes: %d of %d" % [pool, s.pool.size()])
	main.get_tree().quit()
