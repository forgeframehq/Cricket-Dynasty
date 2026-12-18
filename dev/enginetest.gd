extends SceneTree
# Headless engine check: generate a world, play many matches, print averages to compare with real T20 numbers.
# godot --headless --path . --script dev/enginetest.gd -- [n=2000]

const W = preload("res://scripts/world.gd")
const E = preload("res://scripts/engine.gd")


func _pick_xi(w: Dictionary, c: Dictionary, lg: Dictionary) -> Array:
	var ps = c.players.map(func(i): return w.players[i])
	ps.sort_custom(func(a, b): return W.ovr(a) > W.ovr(b))
	var xi = []
	var os = 0
	var wk = false
	for p in ps:
		if xi.size() >= 11: break
		var o = W.overseas(p, lg)
		if o and os >= lg.overseas_xi: continue
		if p.role == "WK":
			if wk: continue
			wk = true
		xi.append(p)
		if o: os += 1
	# batting order: by batting rating
	xi.sort_custom(func(a, b): return W.bat_ovr(a) > W.bat_ovr(b))
	return xi.map(func(p): return p.id)


func _init():
	var n = 2000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="): n = int(a.substr(2))
	var r = RandomNumberGenerator.new()
	r.seed = 7
	var t0 = Time.get_ticks_msec()
	var w = W.new_world(r, 2027)
	print("world: %d players, %d clubs in %d ms" % [w.players.size(), w.clubs.size(), Time.get_ticks_msec() - t0])
	var tot = {"r1": 0, "w1": 0, "r2": 0, "w2": 0, "4": 0, "6": 0, "ext": 0, "chase": 0, "so": 0, "pp": 0, "death": 0, "allout": 0, "rev": 0, "over": 0, "hi": 0, "lo": 999, "200": 0, "120": 0, "drop": 0}
	var bat = {}
	var bowl = {}
	t0 = Time.get_ticks_msec()
	for i in n:
		var lg = w.leagues[r.randi() % w.leagues.size()]
		var a = lg.clubs[r.randi() % 8]
		var b = lg.clubs[(lg.clubs.find(a) + 1 + r.randi() % 7) % 8]
		var ca = w.clubs[a]
		var cb = w.clubs[b]
		var m = E.new()
		m.setup(w.players, {"cid": a, "name": ca.name, "xi": _pick_xi(w, ca, lg)}, {"cid": b, "name": cb.name, "xi": _pick_xi(w, cb, lg)}, {"seed": i, "pitch": ca.pitch})
		m.sim_all()
		var i0 = m.inns[0]
		var i1 = m.inns[1]
		tot.r1 += i0.runs; tot.w1 += i0.wkts; tot.r2 += i1.runs; tot.w2 += i1.wkts
		tot["4"] += i0.fours + i1.fours; tot["6"] += i0.sixes + i1.sixes
		tot.ext += i0.ext.w + i0.ext.nb + i0.ext.lb + i1.ext.w + i1.ext.nb + i1.ext.lb
		if m.result.winner == i1.bat: tot.chase += 1
		if m.result.get("so", false): tot.so += 1
		if i0.wkts >= 10: tot.allout += 1
		tot["sq"] = tot.get("sq", 0) + i0.runs * i0.runs
		var tk = "t%d" % lg.tier
		tot[tk] = tot.get(tk, 0) + i0.runs
		tot[tk + "n"] = tot.get(tk + "n", 0) + 1
		tot.hi = max(tot.hi, i0.runs); tot.lo = min(tot.lo, i0.runs)
		if i0.runs >= 200: tot["200"] += 1
		if i0.runs < 120: tot["120"] += 1
		for ov in i0.overs:
			if ov.score - ov.runs >= 0:
				pass
		if i0.overs.size() >= 6: tot.pp += i0.overs[5].score
		if i0.overs.size() == 20: tot.death += i0.runs - i0.overs[15].score
		for ev in m.events:
			if ev.has("appeal") and ev.appeal.get("reviewed", false): tot.rev += 1
			if ev.has("dropped"): tot.drop += 1
		for inn in [i0, i1]:
			for pid in inn.card:
				var c = inn.card[pid]
				var s = bat.get(pid, {"r": 0, "b": 0, "o": 0, "i": 0})
				s.r += c.r; s.b += c.b; s.i += 1; s.o += 1 if c.out else 0
				bat[pid] = s
			for pid in inn.bowling:
				var bw = inn.bowling[pid]
				var s2 = bowl.get(pid, {"r": 0, "b": 0, "w": 0})
				s2.r += bw.r; s2.b += bw.balls; s2.w += bw.w
				bowl[pid] = s2
	var dt = Time.get_ticks_msec() - t0
	print("%d matches in %d ms (%.2f ms each)" % [n, dt, dt / float(n)])
	print("1st inns avg %.1f/%.1f  2nd inns %.1f/%.1f  hi %d lo %d  200+ %.1f%%  <120 %.1f%%  all out %.1f%%" % [tot.r1 / float(n), tot.w1 / float(n), tot.r2 / float(n), tot.w2 / float(n), tot.hi, tot.lo, tot["200"] * 100.0 / n, tot["120"] * 100.0 / n, tot.allout * 100.0 / n])
	print("per match: 4s %.1f  6s %.1f  extras %.1f  reviews %.2f  drops %.2f | chasing wins %.1f%%  super overs %.2f%%" % [tot["4"] / float(n), tot["6"] / float(n), tot.ext / float(n), tot.rev / float(n), tot.drop / float(n), tot.chase * 100.0 / n, tot.so * 100.0 / n])
	var mu = tot.r1 / float(n)
	print("1st inns sd %.1f | by tier: 1 %.1f  2 %.1f  3 %.1f" % [sqrt(tot.sq / float(n) - mu * mu), tot.get("t1", 0) / max(1.0, tot.get("t1n", 0)), tot.get("t2", 0) / max(1.0, tot.get("t2n", 0)), tot.get("t3", 0) / max(1.0, tot.get("t3n", 0))])
	print("1st inns powerplay %.1f  death (16-20) %.1f" % [tot.pp / float(n), tot.death / float(n)])
	# by role
	var by = {}
	for pid in bat:
		var p = w.players[pid]
		var k = W.role_label(p)
		var s = by.get(k, {"r": 0, "b": 0, "o": 0})
		s.r += bat[pid].r; s.b += bat[pid].b; s.o += bat[pid].o
		by[k] = s
	for k in by:
		print("  %-5s avg %.1f  SR %.1f" % [k, float(by[k].r) / max(1, by[k].o), by[k].r * 100.0 / max(1, by[k].b)])
	var byb = {}
	for pid in bowl:
		var p = w.players[pid]
		var k = "spin" if W.is_spin(p) else ("pace" if W.is_pace(p) else "part")
		var s = byb.get(k, {"r": 0, "b": 0, "w": 0})
		s.r += bowl[pid].r; s.b += bowl[pid].b; s.w += bowl[pid].w
		byb[k] = s
	for k in byb:
		print("  %-5s econ %.2f  avg %.1f  overs %d" % [k, byb[k].r * 6.0 / max(1, byb[k].b), float(byb[k].r) / max(1, byb[k].w), byb[k].b / 6])
	quit()
