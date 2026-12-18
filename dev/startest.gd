extends SceneTree
const W = preload("res://scripts/world.gd")
func _init():
	var r = RandomNumberGenerator.new(); r.seed = 5
	var t = Time.get_ticks_msec()
	var w = W.new_world(r, 2027)
	print("world ms ", Time.get_ticks_msec() - t)
	var n = 0; var inclub = 0; var gaps = 0.0
	var names = {}
	for pid in w.players:
		var p = w.players[pid]
		if p.get("star", false):
			n += 1
			if p.club >= 0: inclub += 1
	print("stars ", n, " in clubs ", inclub, " pool ", w.pool.size())
	for nm in ["Kohly", "Bumrha", "Khaan", "Klassen", "Hedd", "Dhonee", "Suryavanshee", "Buttlar"]:
		for pid in w.players:
			var p = w.players[pid]
			if p.ln == nm:
				print("%s %s %s age %d %s %s ovr %d pot %d club %s price %d style %s" % [p.fn, p.ln, p.nat, 2027 - p.born, p.role, W.bat_role(p), W.ovr(p), p.pot, (w.clubs[p.club].name if p.club >= 0 else "pool"), p.price, p.style])
	for c in w.clubs.slice(0, 8):
		var k = 0
		for pid in c.players:
			if w.players[pid].get("star", false): k += 1
		print(c.name, " stars ", k, "/", c.players.size(), " purse ", c.purse)
	quit()
