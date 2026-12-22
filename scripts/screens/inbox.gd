extends "res://scripts/screens/screen.gd"
# Messages from the owner, the medical room, the league; news from around the leagues.

var sel := -1


func build():
	var s = G.s
	sel = int(args.get("open", sel))
	if sel < 0 and not s.inbox.is_empty():
		sel = s.inbox[0].id
	var right = UI.chip("MARK ALL READ", Color(1, 1, 1, 0.06), UI.TEXT, 15)
	UI.tap(right, func():
		for m in s.inbox:
			m.read = true
		UI.main.refresh_nav()
		refresh(), true)
	body.add_child(UI.topbar("Inbox", true, right))
	var h = panes()
	var lp = pane(400, 3)
	h.add_child(lp[0])
	var v = lp[1]
	var cur = null
	for m in s.inbox:
		if m.id == sel:
			cur = m
		var on = m.id == sel
		var r = UI.panel(Color(UI.accent, 0.16) if on else Color(1, 1, 1, 0.02), 8, 10, 6)
		var rh = UI.hb(8)
		rh.add_child(UI.icon({"owner": "user", "medical": "stethoscope", "squad": "users", "trophy": "trophy", "league": "list-ordered", "club": "building"}.get(m.kind, "mail"), 20, UI.accent if not m.read else UI.DIM))
		var tv = UI.vb(-4)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl_fill(m.title, 17, UI.TEXT if not m.read else UI.MUTED, "semi" if not m.read else "body"))
		tv.add_child(UI.lbl_fill(G.fmt_date(m.day), 13, UI.DIM))
		rh.add_child(tv)
		r.add_child(rh)
		var id = m.id
		UI.tap(r, func():
			args["open"] = id
			refresh())
		v.add_child(r)
	var rp = pane(0, 8)
	h.add_child(rp[0])
	var rv = rp[1]
	if cur != null:
		if not cur.read:
			cur.read = true
			UI.main.refresh_nav()
		rv.add_child(UI.wrap(cur.title, 26, UI.TEXT, "xbold"))
		rv.add_child(UI.lbl(G.fmt_date(cur.day, true), 15, UI.DIM))
		rv.add_child(UI.wrap(cur.body, 19, UI.MUTED))
		if cur.ref != null and typeof(cur.ref) == TYPE_INT and s.players.has(cur.ref) and cur.kind in ["medical", "squad"]:
			var pid = cur.ref
			rv.add_child(UI.btn("See the player", func(): UI.main.open("player", {"pid": pid}), "secondary", "", 48))
		if typeof(cur.ref) == TYPE_STRING and cur.ref == "sponsors":
			rv.add_child(UI.btn("See the sponsor offers", func(): UI.main.root("club", {"tab": 2}), "primary", "tags", 52))
		if typeof(cur.ref) == TYPE_STRING and cur.ref == "pool":
			rv.add_child(UI.btn("Open the Auction Pool", func(): UI.main.root("search", {"list": "pool"}), "primary", "hammer", 52))
		if typeof(cur.ref) == TYPE_STRING and cur.ref == "perks":
			rv.add_child(UI.btn("See the club perks", func(): load("res://scripts/perks.gd").open_sheet(), "primary", "sparkles", 52))
	rv.add_child(UI.sp(0, 6))
	rv.add_child(UI.caps("Around the leagues", 15, UI.accent))
	for n in s.news.slice(0, 10):
		rv.add_child(UI.wrap("%s · %s" % [G.short_date(n.day), n.text], 15, UI.DIM))
