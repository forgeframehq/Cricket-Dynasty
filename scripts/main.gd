extends Control
# Application shell (landscape), "Match Night" look: a score-bug strip along the top, a dock of slanted tabs
# along the bottom with the gold NEXT button, menus rising from the dock, the screen stack, sheets and toasts.

const SN = preload("res://scripts/season.gd")
const ST = preload("res://scripts/staff.gd")
const TIPS = preload("res://scripts/tips.gd")
const NIGHTBG = preload("res://scripts/widgets/nightbg.gd")

const SCREENS = {
	"menu": preload("res://scripts/screens/menu.gd"),
	"new_career": preload("res://scripts/screens/new_career.gd"),
	"home": preload("res://scripts/screens/home.gd"),
	"inbox": preload("res://scripts/screens/inbox.gd"),
	"squad": preload("res://scripts/screens/squad.gd"),
	"player": preload("res://scripts/screens/player.gd"),
	"match": preload("res://scripts/screens/match.gd"),
	"table": preload("res://scripts/screens/table.gd"),
	"fixtures": preload("res://scripts/screens/fixtures.gd"),
	"stats": preload("res://scripts/screens/stats.gd"),
	"finances": preload("res://scripts/screens/finances.gd"),
	"club": preload("res://scripts/screens/club.gd"),
	"owner": preload("res://scripts/screens/owner.gd"),
	"auction": preload("res://scripts/screens/auction.gd"),
	"retain": preload("res://scripts/screens/retain.gd"),
	"review": preload("res://scripts/screens/review.gd"),
	"jobs": preload("res://scripts/screens/jobs.gd"),
	"search": preload("res://scripts/screens/search.gd"),
	"clubview": preload("res://scripts/screens/clubview.gd"),
	"history": preload("res://scripts/screens/history.gd"),
	"settings": preload("res://scripts/screens/settings.gd"),
	"staff": preload("res://scripts/screens/staff.gd"),
}
var hole := Vector2(-1, -1)   # top and bottom of the camera cut-out on the left edge (-1 = none known)
var hole_x := Vector2(-1, -1) # left and right of that cut-out, in viewport units
var notch_l := 0            # width of the camera cut-out strip on the left, in viewport units
const TOP_H = 58
const DOCK_H = 64
# the dock: tab key, label. Home opens straight away; the others open a menu above the dock.
const DOCK = [["home", "HOME"], ["squad", "SQUAD"], ["auction", "AUCTION"], ["season", "SEASON"], ["club", "CLUB"], ["you", "YOU"]]
const DOCK_ROWS = {
	"squad": ["Squad", "Playing XI", "Batting plan", "Bowling plan", "Medical", "Contracts"],
	"auction": ["Auction", "Auction Pool", "Player Search", "Scouting"],
	"season": ["Fixtures", "Points Table", "Leaders", "*leagues"],
	"club": ["Inbox", "Staff", "Finances", "Ground", "Academy"],
	"you": ["Owner", "Trophy Cabinet", "Jobs", "Save Game", "Settings", "Exit to Menu"],
}
const DOCK_OF = {"home": "home", "squad": "squad", "retain": "squad", "auction": "auction", "search": "auction", "player": "auction",
	"fixtures": "season", "table": "season", "stats": "season", "clubview": "season", "inbox": "club", "staff": "club",
	"finances": "club", "club": "club", "owner": "you", "history": "you", "jobs": "you", "settings": "you"}

var holder: Control
var topbar: Control
var dock: Control
var dock_tabs := {}
var safe: MarginContainer
var overlay: Control
var bg: Control
var stack: Array = []
var sheet_node: Control = null
var menu_node: Control = null
var menu_key := ""
var dev = null
var t_title := ""
var t_sub := ""
var t_right: Control = null
var busy := false
var press_t := 0.0
var pressing := false


func _ready():
	UI.main = self
	var ua = OS.get_cmdline_user_args()
	if "--mock" in ua or "--mock2" in ua or "--mock3" in ua:
		_build()
		root("menu")
		dev = load("res://dev/mock3.gd" if "--mock3" in ua else ("res://dev/mock2.gd" if "--mock2" in ua else "res://dev/mock.gd")).new()
		dev.run(self)
		return
	if "--seasontest" in ua:
		load("res://dev/seasontest.gd").new().run(self)
		return
	_build()
	root("menu")
	if "--shots" in ua and not ("--intro" in ua):
		UI.music(true)
	elif not _play_intro():
		UI.music(true)
	if "--tips" in ua:
		G.settings.erase("tips_seen")
	if "--shots" in ua:
		dev = load("res://dev/shots.gd").new()
		dev.run(self)


# ---------------------------------------------------------------- studio card

var intro_node: Control = null


func _play_intro() -> bool:
	# the ForgeFrame card, then the title screen. Tap to skip.
	if not G.settings.get("intro", true):
		return false
	var o = Control.new()
	o.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	o.mouse_filter = Control.MOUSE_FILTER_STOP
	o.z_index = 100
	var black = ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(black)
	var card = UI.vb(2)
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	if ResourceLoader.exists("res://assets/forgeframe.png"):
		var sl = TextureRect.new()
		sl.texture = load("res://assets/forgeframe.png")
		sl.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sl.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sl.custom_minimum_size = Vector2(420, 384)
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(sl)
	var c2 = UI.caps("presents", 18, UI.MUTED)
	c2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(c2)
	card.modulate.a = 0.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	o.add_child(card)
	o.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			_end_intro())
	add_child(o)
	intro_node = o
	var tw = o.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.5)
	tw.tween_interval(1.6)
	tw.tween_property(card, "modulate:a", 0.0, 0.4)
	tw.tween_callback(_end_intro)
	return true


func _end_intro():
	if intro_node == null or not is_instance_valid(intro_node):
		return
	var o = intro_node
	intro_node = null
	o.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw = create_tween()
	tw.tween_property(o, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func():
		o.queue_free()
		UI.music(true))


func _build():
	bg = NIGHTBG.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	safe = MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var frame = UI.vb(0)
	safe.add_child(frame)
	topbar = Control.new()
	topbar.custom_minimum_size = Vector2(0, TOP_H)
	topbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(topbar)
	holder = Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	frame.add_child(holder)
	dock = Control.new()
	dock.custom_minimum_size = Vector2(0, DOCK_H)
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(dock)
	overlay = Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	_safe_area()
	get_viewport().size_changed.connect(_safe_area)


func _safe_area():
	var win = DisplayServer.window_get_size()
	var sa = DisplayServer.get_display_safe_area()
	var l = 0.0
	var r = 0.0
	var t = 0.0
	var b = 0.0
	if OS.has_feature("mobile") and win.x > 0 and sa.size.x > 0:
		var k = size.y / float(win.y)
		l = max(0.0, sa.position.x * k)
		r = max(0.0, (win.x - sa.end.x) * k)
		t = max(0.0, sa.position.y * k)
		b = max(0.0, (win.y - sa.end.y) * k)
	hole = Vector2(-1, -1)
	hole_x = Vector2(-1, -1)
	if l > 16 and win.y > 0:
		var k2 = size.y / float(win.y)
		for rc in DisplayServer.get_display_cutouts():
			if rc.position.x < win.x * 0.2 and rc.size.y > 0:
				hole = Vector2(rc.position.y * k2 - t - 8, rc.end.y * k2 - t + 8)
				hole_x = Vector2(rc.position.x * k2, rc.end.x * k2)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("notch="):
			l = float(arg.substr(6))      # dev: pretend there is a camera cut-out on the left
			if hole.x < 0:
				hole = Vector2(272, 348)
			hole_x = Vector2(l * 0.34, l * 0.72)
			_dev_hole()
		if arg.begins_with("hole="):
			var hp = arg.substr(5).split("-")
			hole = Vector2(float(hp[0]), float(hp[1]))
			hole_x = Vector2(l * 0.34, l * 0.72)
			_dev_hole()
	# with the rail showing, its background runs under the camera cut-out and only the icons stay clear of it
	notch_l = int(l)
	_apply_left()
	safe.add_theme_constant_override("margin_right", int(r))
	safe.add_theme_constant_override("margin_top", int(t))
	safe.add_theme_constant_override("margin_bottom", int(b))


func rail_wide() -> bool:
	# a long notch (or a cut-out we cannot locate): everything steps right of it
	return notch_l > 16 and (hole.x < 0 or hole.y - hole.x > 190)


func left_inset() -> int:
	# screens without the rail: a small camera hole no longer costs the whole strip beside it. The page runs to the
	# edge of the glass (a corner of a panel may sit behind the hole); only a long notch still pushes everything right.
	# full screen, but no text behind the camera: backgrounds run edge to edge (they hang off the screen, not its
	# content); panel edges may reach into the cut-out strip, while the text inside them (about 16 px in) starts past it
	# FM Mobile style: the content block is centred with the same margin both sides, wide enough to clear the camera
	var edge = notch_l if rail_wide() else (int(hole_x.y) if hole_x.y > 0 else 0)
	# two thirds of the strip: the camera itself is narrower than the strip Android reports, and panels pad their text
	return int(edge * 0.66) if edge > 0 else 0


func _dev_hole():
	# dev: draw the pretend camera hole so screenshots show what it would cover
	if has_node("devhole"):
		get_node("devhole").queue_free()
	var d = Panel.new()
	d.name = "devhole"
	var sb = StyleBoxFlat.new()
	sb.bg_color = Color.BLACK
	sb.set_corner_radius_all(40)
	d.add_theme_stylebox_override("panel", sb)
	d.position = Vector2(hole_x.x, hole.x + 8)
	d.size = Vector2(hole_x.y - hole_x.x, hole.y - hole.x - 16)
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.z_index = 100
	add_child.call_deferred(d)


func _apply_left():
	if safe == null:
		return
	safe.add_theme_constant_override("margin_left", 0)
	if stack.size() > 0 and is_instance_valid(stack[-1]) and stack[-1].has_method("_inset"):
		stack[-1]._inset()
	if topbar != null and uses_chrome():
		_build_top()
		_build_dock()


func exit_prompt():
	# with autosave on, leaving saves; with it off, the player chooses
	if G.settings.get("autosave", true):
		UI.confirm("Leave the game?", "Your career is saved automatically.", "Save & exit to menu", func():
			G.save_game()
			G.active = false
			root("menu"))
		return
	var build = func(v):
		v.add_child(UI.wrap("Autosave is off. Last saved on %s." % G.fmt_date(int(G.s.user.get("last_save", G.s.day)), true), 18, UI.MUTED))
		v.add_child(UI.btn("Save & exit to menu", func():
			UI.close_sheet()
			G.save_game()
			G.active = false
			root("menu"), "primary", "save", 54))
		v.add_child(UI.btn("Exit without saving", func():
			UI.close_sheet()
			G.active = false
			root("menu"), "ghost", "log-out", 50))
	UI.sheet("Leave the game?", build)


func _notification(what):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if G.active and (stack.size() == 0 or stack[-1].sname != "match") and G.settings.get("autosave", true):
			G.save_game()


func _process(dt):
	if pressing:
		press_t += dt
		if press_t > 0.65:
			pressing = false
			press_t = 0.0
			_continue(true)


func _mk(sname: String, args: Dictionary) -> Control:
	var scr = SCREENS[sname].new()
	scr.args = args
	scr.sname = sname
	return scr


func _enter(scr: Control, dx := 26.0):
	# short slide-and-fade when a screen appears
	scr.modulate.a = 0.0
	var tw = create_tween().set_parallel(true)
	tw.tween_property(scr, "modulate:a", 1.0, 0.16)
	scr.position.x = dx
	tw.tween_property(scr, "position:x", 0.0, 0.2).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _tip(sname: String, scr: Control):
	# each screen explains itself the first time it opens
	if not TIPS.has(sname) or not G.active:
		return
	if dev != null and not ("--tips" in OS.get_cmdline_user_args()):
		return
	var seen: Array = G.settings.get("tips_seen", [])
	if sname in seen:
		return
	await get_tree().create_timer(0.45).timeout
	if not is_instance_valid(scr) or stack.is_empty() or stack[-1] != scr or sheet_node != null:
		return
	seen = G.settings.get("tips_seen", []).duplicate()
	seen.append(sname)
	G.settings["tips_seen"] = seen
	G.save_settings()
	var t = TIPS.TIPS[sname]
	open_sheet(t[0], func(v):
		for line in t[1]:
			v.add_child(UI.wrap("•  " + line, 21, UI.TEXT))
		v.add_child(UI.sp(0, 6))
		v.add_child(UI.btn("Got it", close_sheet, "primary", "check", 60)))


func uses_chrome() -> bool:
	return G.active and G.live == null and stack.size() > 0 and stack[-1].chrome


func set_title(title: String, sub := "", right: Control = null):
	t_title = title
	t_sub = sub
	t_right = right


func root(sname: String, args := {}):
	close_sheet()
	close_menu()
	for old in stack:
		old.queue_free()
	stack = []
	t_right = null
	t_title = ""
	t_sub = ""
	var scr = _mk(sname, args)
	stack.append(scr)
	holder.add_child(scr)
	_enter(scr, 0.0)
	_update_chrome()
	_tip(sname, scr)


func open(sname: String, args := {}):
	close_sheet()
	close_menu()
	if stack.size() > 0:
		stack[-1].visible = false
	t_right = null
	t_title = ""
	t_sub = ""
	var scr = _mk(sname, args)
	stack.append(scr)
	holder.add_child(scr)
	_enter(scr)
	_update_chrome()
	_tip(sname, scr)


func back():
	if intro_node != null:
		_end_intro()
		return
	if sheet_node != null:
		close_sheet()
		UI.sfx("back", -12.0)
		return
	if menu_node != null:
		close_menu()
		return
	if stack.size() == 0:
		return
	if stack[-1].has_method("can_leave") and not stack[-1].can_leave():
		return
	if stack.size() <= 1:
		var nm = stack[-1].sname
		if nm == "menu":
			get_tree().quit()
		elif nm == "home":
			exit_prompt()
		elif G.active:
			root("home")
		return
	var top = stack.pop_back()
	top.queue_free()
	t_right = null
	stack[-1].visible = true
	stack[-1].on_resume()
	_update_chrome()


func tab(sname: String):
	root(sname)


func refresh_nav():
	_update_chrome()


# ---------------------------------------------------------------- chrome

func _clear(n: Node):
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func reskin():
	# a new skin or accent was chosen: recolour the frame and redraw what is on screen
	UI.apply_skin()
	bg.queue_redraw()
	if stack.size() > 0:
		stack[-1].refresh()
	_update_chrome()


func _update_chrome():
	UI.apply_accent()
	bg.queue_redraw()
	var on = uses_chrome()
	topbar.visible = on
	dock.visible = on
	_apply_left()


func _dock_key() -> String:
	if menu_key != "":
		return menu_key
	if stack.size() == 0:
		return ""
	if stack[0].args.has("grp"):
		return str(stack[0].args.grp)
	var nm = stack[0].sname
	if nm == "staff" and int(stack[0].args.get("tab", 0)) == 2:
		return "auction"
	return DOCK_OF.get(nm, "")


func _seg_panel(col: Color, h := 42.0) -> PanelContainer:
	# one slanted segment of the score bug
	var p = UI.panel(col, 12, 18, 0)
	p.custom_minimum_size = Vector2(0, h)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


func _fit(text: String, size: int, font: String, maxw: float) -> Label:
	var l = UI.lbl(text, size, UI.TEXT, font)
	var w = UI.fonts[font].get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 6
	l.custom_minimum_size = Vector2(min(w, maxw), 0)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


func _build_top():
	# the score bug: back, franchise block with the screen title, a dark block with the season, then inbox, purse, date
	_clear(topbar)
	var c = G.uc()
	var tcol = UI.team_col(c)
	var h = UI.hb(8)
	var m = UI.margin(h, left_inset() + 10, 8, 14, 6)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	topbar.add_child(m)
	var can_back = stack.size() > 1 or (stack.size() == 1 and stack[0].sname != "home")
	if can_back:
		var bk = _seg_panel(Color(0, 0, 0, 0.55), 44)
		bk.get_theme_stylebox("panel").content_margin_left = 12
		bk.get_theme_stylebox("panel").content_margin_right = 12
		bk.add_child(UI.icon("chevron-left", 28, UI.TEXT))
		UI.tap(bk, back, true)
		h.add_child(bk)
	var fb = _seg_panel(tcol, 44)
	fb.get_theme_stylebox("panel").content_margin_left = 8
	var fh = UI.hb(10)
	var bdg = UI.badge(c, 40)
	bdg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fh.add_child(bdg)
	var title = t_title.to_upper() if t_title != "" else c.name.to_upper()
	var tl = _fit(title, 26, "xbold", 420)
	tl.add_theme_color_override("font_color", UI.on_color(tcol))
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fh.add_child(tl)
	fb.add_child(fh)
	h.add_child(fb)
	var sub = t_sub if t_sub != "" else "Season %d  ·  %s" % [G.s.year, phase_chip()]
	var sb = _seg_panel(Color(0, 0, 0, 0.5), 44)
	var sl = _fit(sub.to_upper(), 18, "xbold", 360 if t_right == null else 220)
	sl.add_theme_color_override("font_color", UI.MUTED)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sb.add_child(sl)
	h.add_child(sb)
	var spacer = UI.sp()
	h.add_child(spacer)
	if t_right != null and is_instance_valid(t_right):
		if t_right.get_parent() != null:
			t_right.get_parent().remove_child(t_right)
		t_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(t_right)
	# inbox
	var n = G.unread()
	var ib = _seg_panel(Color(0, 0, 0, 0.55), 44)
	var ih = UI.hb(6)
	ih.add_child(UI.icon("mail", 22, UI.TEXT))
	if n > 0:
		ih.add_child(UI.lbl(str(n), 22, UI.TEXT, "xbold"))
		var dt = UI.upright(UI.panel(UI.BALL, 5, 0, 0))
		dt.custom_minimum_size = Vector2(10, 10)
		dt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ih.add_child(dt)
	ib.add_child(ih)
	UI.tap(ib, func(): root("inbox"), true)
	h.add_child(ib)
	if t_right == null:
		var pb = _seg_panel(Color(0, 0, 0, 0.55), 44)
		pb.add_child(UI.lbl("PURSE  %s" % G.money(c.purse), 20, UI.GOLD, "xbold"))
		UI.tap(pb, func(): root("finances"), true)
		h.add_child(pb)
	var d = G.date(G.s.day)
	var db = _seg_panel(Color(0, 0, 0, 0.55), 44)
	db.add_child(UI.lbl("%s %d %s" % [["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"][d.weekday], d.day, G.MONTHS[d.month - 1].substr(0, 3).to_upper()], 20, UI.TEXT, "xbold"))
	UI.tap(db, func(): root("fixtures"), true)
	h.add_child(db)


const NEXT_WORD = {"Continue": "NEXT", "Match day": "PLAY", "Auction": "AUCTION", "Season review": "REVIEW", "Find a job": "JOBS"}


func _build_dock():
	# slanted tabs along the bottom and the big gold NEXT button on the right
	_clear(dock)
	dock_tabs = {}
	var strip = ColorRect.new()
	strip.color = Color(0, 0, 0, 0.55)
	strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_child(strip)
	var line = ColorRect.new()
	line.color = Color(UI.accent, 0.6)
	line.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	line.offset_bottom = 2
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_child(line)
	var h = UI.hb(6)
	var m = UI.margin(h, left_inset() + 12, 6, 12, 6)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dock.add_child(m)
	var cur = _dock_key()
	for t in DOCK:
		var key = t[0]
		var on = key == cur
		var p = UI.panel(UI.accent if on else Color(0, 0, 0, 0), 12, 8, 0)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l = UI.lbl(t[1], 25 if on else 22, UI.on_color(UI.accent) if on else UI.MUTED, "xbold")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		p.add_child(l)
		if key == "club" and G.unread() > 0 and not on:
			var dot = UI.upright(UI.panel(UI.BALL, 5, 0, 0))
			dot.custom_minimum_size = Vector2(10, 10)
			dot.size_flags_horizontal = Control.SIZE_SHRINK_END
			dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			p.add_child(dot)
		UI.tap(p, func(): _dock_tap(key), true)
		h.add_child(p)
		dock_tabs[key] = p
	h.add_child(UI.sp(10, 0))
	# NEXT
	var st = cont_state()
	var nw = Control.new()
	nw.custom_minimum_size = Vector2(290, 0)
	nw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(nw)
	var cb = UI.panel(UI.GOLD, 12, 22, 0)
	cb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cb.offset_top = -16
	cb.offset_right = -52 if st.label == "Continue" else 0
	UI.lean(cb, 22)
	cb.resized.connect(func(): UI.lean(cb, 22))
	var dark = Color("1a1003")
	var ch = UI.hb(10)
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	var big = UI.lbl(NEXT_WORD.get(st.label, st.label.to_upper()), 36, dark, "xbold")
	ch.add_child(big)
	ch.add_child(UI.icon(st.icon if st.label != "Continue" else "play", 24, dark))
	if st.sub != "":
		var sl = UI.lbl(st.sub.to_upper(), 15, Color(dark, 0.75), "xbold")
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.custom_minimum_size = Vector2(96, 0)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ch.add_child(sl)
	cb.add_child(ch)
	cb.mouse_filter = Control.MOUSE_FILTER_STOP
	cb.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				pressing = true
				press_t = 0.0
				cb.modulate = Color(1, 1, 1, 0.7)
			else:
				cb.modulate = Color.WHITE
				if pressing:
					pressing = false
					_continue(false))
	cb.mouse_exited.connect(func():
		pressing = false
		cb.modulate = Color.WHITE)
	if st.label == "Match day":
		var pt = cb.create_tween().set_loops()
		pt.tween_property(cb, "modulate", Color(1.2, 1.2, 1.2), 0.7).set_trans(Tween.TRANS_SINE)
		pt.tween_property(cb, "modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)
	nw.add_child(cb)
	if st.label == "Continue":
		var ar = UI.panel(Color("3a2a06"), 12, 6, 0, Color(UI.GOLD, 0.7))
		ar.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		ar.offset_left = -46
		ar.offset_top = -16
		ar.add_child(UI.center(UI.icon("chevrons-right", 24, UI.GOLD)))
		UI.tap(ar, travel_menu, true)
		nw.add_child(ar)
	var todo = SCREENS["home"].todo_count() if st.label == "Continue" else 0
	if todo > 0:
		var bd = UI.chip(str(todo), UI.BALL, Color.WHITE, 15)
		bd.position = Vector2(-10, -26)
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		nw.add_child(bd)


func _dock_tap(key: String):
	if key == "home":
		root("home")
		return
	if menu_key == key:
		close_menu()
	else:
		open_menu(key)


func cont_state() -> Dictionary:
	var s = G.s
	if s.review != null:
		return {"label": "Season review", "sub": "", "icon": "trophy"}
	if s.user.sacked:
		return {"label": "Find a job", "sub": "", "icon": "briefcase"}
	if s.auction != null and s.auction.lg == G.uc().lg:
		return {"label": "Auction", "sub": "%s is live" % G.ul().short, "icon": "hammer"}
	var f = G.next_user_fixture()
	if f != null and f.day == s.day:
		return {"label": "Match day", "sub": "v %s (%s)" % [s.clubs[f.a if f.h == s.user.club else f.h].short, "H" if f.h == s.user.club else "A"], "icon": "play"}
	var sub = ""
	if f != null and f.day - s.day <= 30:
		var d = f.day - s.day
		sub = "%s (%s) in %d day%s" % [s.clubs[f.a if f.h == s.user.club else f.h].short, "H" if f.h == s.user.club else "A", d, "" if d == 1 else "s"]
	elif quiet():
		return {"label": "Continue", "sub": "To %s" % G.short_date(G.next_event_day()), "icon": "fast-forward"}
	return {"label": "Continue", "sub": sub, "icon": "fast-forward"}


func quiet() -> bool:
	# nothing for the user in the next fortnight: Continue jumps to the next event instead of one day
	var f = G.next_user_fixture()
	if f != null and f.day - G.s.day <= 14:
		return false
	return G.next_event_day() - G.s.day > 1


func phase_chip() -> String:
	var s = G.s
	if s.auction != null:
		return "AUCTION LIVE"
	var d = G.cur
	if d.month == 3 and d.day >= 20 or d.month == 4 or (d.month == 5 and d.day < 21):
		return "LEAGUE STAGE"
	if d.month == 5:
		return "PLAYOFFS"
	if d.month == 1 or d.month == 2:
		return "AUCTION SEASON"
	return "OFF-SEASON"


func _continue(to_match: bool):
	_go("match" if to_match else "day")


func _go(mode: String, target := 0):
	# Continue is one day, or a jump to the next event when nothing is happening.
	# It stops for the user's match, the auction, the season review and anything urgent in the inbox.
	if busy or not G.active:
		return
	var s = G.s
	if s.review != null:
		root("review")
		return
	if s.user.sacked:
		root("jobs", {"sacked": true})
		return
	if s.auction != null and s.auction.lg == G.uc().lg:
		root("auction")
		return
	var f = G.user_fixture_today()
	if f != null:
		root("match", {"fx": f})
		return
	busy = true
	UI.sfx("continue", -10.0)
	var days = 1
	if mode == "match":
		var nf = G.next_user_fixture()
		days = clamp(nf.day - s.day, 1, 400) if nf != null else max(1, G.next_event_day() - s.day)
	elif mode == "week":
		days = 7
	elif mode == "event" or (mode == "day" and quiet()):
		days = max(1, G.next_event_day() - s.day)
	if days > 1:
		UI.toast("Moving on %d days…" % days, UI.MUTED)
	await get_tree().process_frame
	await get_tree().process_frame
	var before = G.unread()
	var first_id = s.inbox[0].id if s.inbox.size() > 0 else -1
	var why = ""
	for i in days:
		G.stop_flag = false
		G.advance_day()
		if G.user_fixture_today() != null or s.review != null or s.user.sacked or (s.auction != null and s.auction.lg == G.uc().lg):
			break
		if days > 1 and G.stop_flag:
			why = str(s.inbox[0].title) if s.inbox.size() > 0 else "Something needs you"
			break
		if i % 3 == 2:
			await get_tree().process_frame
	G.autosave()
	busy = false
	if s.review != null:
		root("review")
		return
	if s.user.sacked:
		root("jobs", {"sacked": true})
		return
	if s.auction != null and s.auction.lg == G.uc().lg:
		root("auction")
		return
	if days > 1 and stack.size() > 0 and stack[0].sname != "home":
		root("home")
	elif stack.size() > 0:
		stack[-1].refresh()
	_update_chrome()
	if why != "":
		UI.sfx("message", -8.0)
		UI.toast("Stopped: %s" % why, UI.AMBER)
	elif G.unread() > before and s.inbox.size() > 0 and s.inbox[0].id != first_id:
		UI.sfx("message", -8.0)
		UI.toast("New message: %s" % s.inbox[0].title, UI.accent)


func travel_menu():
	UI.sheet("Move on", func(v):
		var f = G.next_user_fixture()
		var d = (f.day - G.s.day) if f != null else 0
		var nd = G.next_event_day() - G.s.day
		var row = UI.hb(8)
		for o in [["One day", "day", "play", "The normal Continue"], ["Next match", "match", "skip-forward", "%d day%s away" % [d, "" if d == 1 else "s"] if f != null else "None scheduled"],
				["One week", "week", "fast-forward", "Seven days"], ["Next event", "event", "calendar-days", "%d day%s away" % [nd, "" if nd == 1 else "s"]]]:
			var b = UI.panel(Color(1, 1, 1, 0.06), 12, 14, 10, UI.LINE)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var bv = UI.vb(0)
			bv.add_child(UI.center(UI.icon(o[2], 26, UI.accent)))
			var l = UI.lbl(o[0].to_upper(), 20, UI.TEXT, "xbold")
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bv.add_child(l)
			var l2 = UI.lbl(o[3], 14, UI.MUTED)
			l2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bv.add_child(l2)
			b.add_child(bv)
			var md = o[1]
			UI.tap(b, func():
				close_sheet()
				_go(md), true)
			row.add_child(b)
		v.add_child(row)
		v.add_child(UI.caps("Moving on always stops for your matches, the auction and urgent messages.", 14, UI.DIM)))


# ---------------------------------------------------------------- dock menus

func _row(icon_name: String, label: String, info: String, cb: Callable, flag := "") -> Array:
	return [icon_name, label, info, cb, flag]


func _rows(key: String) -> Array:
	var s = G.s
	var c = G.uc()
	var lg = G.ul()
	var a: Array = []
	if key == "club":
		var inj = 0
		var ending = 0
		for pid in c.players:
			var p = s.players[pid]
			if p.inj > 0: inj += 1
			if p.years <= 1: ending += 1
		var f = G.next_user_fixture()
		a.append(_row("shirt", "Squad", "%d players · %s in the purse" % [c.players.size(), G.money(c.purse)], func(): root("squad", {"tab": 0})))
		a.append(_row("layout-grid", "Playing XI", "Eleven, batting order, reserves", func(): root("squad", {"tab": 1})))
		a.append(_row("stethoscope", "Medical", "%d injured" % inj if inj > 0 else "All fit", func(): root("squad", {"tab": 4})))
		a.append(_row("file-text", "Contracts", ("Mega auction next: keep up to 4" if G.next_mega() else "%d ending this season" % ending), func(): root("retain")))
		a.append(_row("layout-list", "Batting plan", "Approach by phase", func(): root("squad", {"tab": 2})))
		a.append(_row("target", "Bowling plan", "Bowlers and fields by phase", func(): root("squad", {"tab": 3})))
		a.append(_row("users", "Staff", "%d of 5 jobs filled · %s budget" % [c.get("staff", {}).values().filter(func(x): return int(x) >= 0).size(), G.money(c.get("staff_budget", 0))], func(): root("staff", {"tab": 0})))
		a.append(_row("search", "Scouting", str(s.user.get("scout_region", "")) if str(s.user.get("scout_region", "")) != "" else "No region set", func(): root("staff", {"tab": 2})))
		a.append(_row("calendar", "Fixtures", "Next: %s" % s.clubs[f.a if f.h == c.id else f.h].short if f != null else "No match scheduled", func(): root("fixtures")))
		a.append(_row("wallet", "Finances", "%s in the bank" % G.money(c.balance), func(): root("finances")))
		a.append(_row("building", "Ground", "%s seats · facilities" % G._thousands(G.capacity(c)), func(): root("club")))
		var grads = s.pool.filter(func(pid): return s.players[pid].get("academy", -1) == c.id).size()
		a.append(_row("graduation-cap", "Academy", "%d graduate%s in the auction pool" % [grads, "" if grads == 1 else "s"], func(): root("club", {"tab": 1})))
	elif key == "manager":
		a.append(_row("user", "Owner", "%d%% confidence · %s" % [int(s.user.conf), s.user.goal.get("text", "No goal yet")], func(): root("owner")))
		a.append(_row("trophy", "Trophy Cabinet", "%d won" % s.user.trophies.size(), func(): root("history")))
		a.append(_row("briefcase", "Jobs", "%d franchise%s interested" % [s.user.jobs.size(), "" if s.user.jobs.size() == 1 else "s"], func(): root("jobs")))
	elif key == "world":
		a.append(_row("list-ordered", "Points Table", "%s in the %s" % [SN.ordinal(SN.position(c.id)), lg.name], func(): root("table", {"lg": c.lg})))
		for L in s.leagues:
			if L.id != c.lg:
				var lid = L.id
				a.append(_row("", L.name, "%s · tier %d" % [L.country, L.tier], func(): root("table", {"lg": lid}), L.country))
		a.append(_row("chart-bar", "Leaders", "Most runs, most wickets", func(): root("stats", {"lg": c.lg})))
	elif key == "search":
		a.append(_row("hammer", "Auction", ("Live now" if s.auction != null else ("On %s" % G.short_date(SN.auction_day(lg)) if not lg.auction_done else "Done for %d" % s.year)), func(): root("auction")))
		a.append(_row("search", "Player Search", "Every player, sortable", func(): root("search")))
		a.append(_row("users", "Auction Pool", "%d unsigned players" % s.pool.size(), func(): root("search", {"list": "pool", "grp": "search"})))
	elif key == "options":
		a.append(_row("save", "Save Game", "Autosave is on" if G.settings.get("autosave", true) else "Autosave off", func():
			G.save_game()
			close_menu()
			UI.toast("Game saved", UI.GREEN)))
		a.append(_row("settings", "Settings", "Sound, soundtrack, skins", func(): root("settings", {"grp": "options"})))
		a.append(_row("log-out", "Exit to Menu", "Saves first" if G.settings.get("autosave", true) else "Save or leave without saving", func():
			close_menu()
			exit_prompt()))
	return a


func menu_items(key: String) -> Array:
	# the rows of one dock menu, in DOCK_ROWS order
	var by = {}
	var leagues = []
	for k in ["club", "manager", "world", "search", "options"]:
		for r in _rows(k):
			if r[4] != "":
				leagues.append(r)
			else:
				by[r[1]] = r
	by["Inbox"] = _row("mail", "Inbox", "%d unread" % G.unread() if G.unread() > 0 else "All read", func(): root("inbox"))
	var a = []
	for nm in DOCK_ROWS.get(key, []):
		if nm == "*leagues":
			a.append_array(leagues)
		elif by.has(nm):
			a.append(by[nm])
	return a


func open_menu(key: String):
	close_menu()
	UI.sfx("open", -14.0)
	menu_key = key
	var root_c = Control.new()
	root_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dock_top = dock.global_position.y
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.offset_bottom = -(size.y - dock_top)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close_menu())
	root_c.add_child(dim)
	var rows = menu_items(key)
	var two = rows.size() > 6
	var w = 760.0 if two else 400.0
	var p = UI.panel(Color("08120d"), 14, 6, 10, Color(UI.accent, 0.7))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var tab = dock_tabs.get(key, null)
	var x = 20.0
	if tab != null:
		x = clamp(tab.global_position.x, left_inset() + 12.0, size.x - w - 20.0)
	var v = UI.vb(0)
	var head = UI.hb(10)
	var lab = {"squad": "Squad", "auction": "Players & auction", "season": "Season", "club": "Franchise", "you": "You"}[key]
	head.add_child(UI.lbl(lab.to_upper(), 22, UI.accent.lightened(0.25), "xbold"))
	v.add_child(UI.margin(head, 18, 2, 18, 6))
	var grid = GridContainer.new()
	grid.columns = 2 if two else 1
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 0)
	for it in rows:
		var r = UI.upright(UI.panel(Color(0, 0, 0, 0), 4, 14, 7))
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h = UI.hb(12)
		if it[4] != "":
			h.add_child(UI.flag(it[4], 28))
		else:
			h.add_child(UI.gicon(it[0], 30, UI.TEXT))
		var tv = UI.vb(-4)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.add_child(UI.lbl_fill(it[1], 22, UI.TEXT, "semi"))
		if it[2] != "":
			tv.add_child(UI.lbl_fill(it[2], 15, UI.MUTED))
		h.add_child(tv)
		h.add_child(UI.icon("chevron-right", 16, UI.DIM))
		r.add_child(h)
		UI.tap(r, it[3])
		grid.add_child(r)
	var sc2 = UI.scroll(grid)
	v.add_child(sc2)
	p.add_child(v)
	p.custom_minimum_size = Vector2(w, 0)
	p.position = Vector2(x, dock_top)
	root_c.add_child(p)
	overlay.add_child(root_c)
	menu_node = root_c
	# rise from the dock: size to the rows, at most up to the score bug
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	var hgt = min(grid.get_combined_minimum_size().y + 60, dock_top - TOP_H - 10)
	sc2.custom_minimum_size = Vector2(0, hgt - 60)
	p.size = Vector2(w, hgt)
	p.position = Vector2(x, dock_top - hgt + 10)
	p.modulate.a = 0.0
	var tw = create_tween().set_parallel(true)
	tw.tween_property(p, "modulate:a", 1.0, 0.12)
	tw.tween_property(p, "position:y", dock_top - hgt - 6, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_build_dock()


func close_menu():
	if menu_node != null:
		menu_node.queue_free()
		menu_node = null
	if menu_key != "":
		menu_key = ""
		if dock != null and dock.visible:
			_build_dock()


# ---------------------------------------------------------------- overlays

func open_sheet(title: String, build: Callable):
	close_sheet()
	var root_c = Control.new()
	root_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close_sheet())
	root_c.add_child(dim)
	var p = UI.panel(UI.BG2, 26, 24, 20, Color(1, 1, 1, 0.1))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.custom_minimum_size = Vector2(min(680.0, size.x - 80), 0)
	var outer = UI.vb(12)
	var head = UI.hb(8)
	head.add_child(UI.lbl_fill(title.to_upper(), 30, UI.TEXT, "xbold"))
	var x = UI.panel(Color(1, 1, 1, 0.07), 14, 9, 9)
	x.add_child(UI.icon("x", 24, UI.MUTED))
	UI.tap(x, close_sheet, true)
	head.add_child(x)
	outer.add_child(head)
	var v = UI.vb(10)
	var s = UI.scroll(v)
	s.size_flags_vertical = Control.SIZE_FILL
	outer.add_child(s)
	p.add_child(outer)
	var cc = CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cc.add_child(p)
	root_c.add_child(cc)
	overlay.add_child(root_c)
	sheet_node = root_c
	build.call(v)
	_layout_sheet(s, v)


func _layout_sheet(s: ScrollContainer, v: Control):
	for i in 2:
		await get_tree().process_frame
		if not is_instance_valid(s):
			return
		s.custom_minimum_size = Vector2(0, min(v.get_combined_minimum_size().y, size.y - 150))


func close_sheet():
	if sheet_node != null:
		sheet_node.queue_free()
		sheet_node = null


func toast(text: String, color := UI.TEXT):
	var p = UI.panel(Color("0b1712"), 16, 24, 12, Color(UI.accent, 0.6))
	p.add_child(UI.lbl(text, 22, color, "semi"))
	var c = CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	c.offset_top = TOP_H + 8
	c.add_child(p)
	overlay.add_child(c)
	var tw = create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(c, "modulate:a", 0.0, 0.4)
	tw.tween_callback(c.queue_free)
