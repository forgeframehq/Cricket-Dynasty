extends Control
# Application shell (landscape): icon rail, slide-out menus, top bar with Continue,
# screen stack, sheets and toasts.

const SN = preload("res://scripts/season.gd")
const ST = preload("res://scripts/staff.gd")
const TIPS = preload("res://scripts/tips.gd")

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
const RAIL_ICON = {"inbox": "mail", "home": "house", "club": "", "manager": "user", "world": "globe", "search": "search", "options": "settings"}
const RAIL = [["inbox", "mail"], ["home", "house"], ["club", ""], ["manager", "user"], ["world", "globe"], ["search", "search"], ["options", "settings"]]
const RAIL_W = 84
var hole := Vector2(-1, -1)   # top and bottom of the camera cut-out on the left edge, in rail units (-1 = none known)
var hole_x := Vector2(-1, -1) # left and right of that cut-out, in viewport units
var notch_l := 0            # width of the camera cut-out strip on the left, in viewport units
const TOP_H = 70

var holder: Control
var rail: PanelContainer
var topbar: PanelContainer
var safe: MarginContainer
var overlay: Control
var glow: TextureRect
var bg: ColorRect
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
	bg = ColorRect.new()
	bg.color = UI.BG
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	glow = TextureRect.new()
	var g = Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.22))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var gt = GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.0)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 128
	gt.height = 128
	glow.texture = gt
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	glow.offset_bottom = 520
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)
	safe = MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var frame = UI.hb(0)
	safe.add_child(frame)
	rail = UI.panel(UI.RAIL, 0, 0, 0)
	rail.custom_minimum_size = Vector2(RAIL_W, 0)
	rail.get_theme_stylebox("panel").border_color = UI.LINE
	rail.get_theme_stylebox("panel").border_width_right = 1
	frame.add_child(rail)
	var right = UI.vb(0)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.add_child(right)
	topbar = UI.panel(Color(0, 0, 0, 0), 0, 20, 0)
	topbar.custom_minimum_size = Vector2(0, TOP_H)
	right.add_child(topbar)
	holder = Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	right.add_child(holder)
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
	# a long notch (or a cut-out we cannot locate) leaves no room for icons beside it: they sit to its right.
	# A small camera hole does: the icons use the whole strip and simply skip the hole.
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


func rail_col() -> int:
	return 66 if rail_wide() else rail_w()


func rail_w() -> int:
	if rail_wide():
		return notch_l + 66
	return max(RAIL_W, notch_l + 6) if notch_l > 16 else RAIL_W


func _apply_left():
	if safe == null or rail == null:
		return
	safe.add_theme_constant_override("margin_left", 0)
	if stack.size() > 0 and is_instance_valid(stack[-1]) and stack[-1].has_method("_inset"):
		stack[-1]._inset()
	if int(rail.custom_minimum_size.x) != rail_w():
		rail.custom_minimum_size = Vector2(rail_w(), 0)
		if rail.visible and uses_chrome():
			_build_rail()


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
	bg.color = UI.BG
	rail.get_theme_stylebox("panel").bg_color = UI.RAIL
	if stack.size() > 0:
		stack[-1].refresh()
	_update_chrome()


func _update_chrome():
	UI.apply_accent()
	glow.modulate = UI.accent
	var on = uses_chrome()
	rail.visible = on
	topbar.visible = on
	_apply_left()
	if not on:
		return
	_build_rail()
	_build_top()


func _rail_key() -> String:
	if menu_key != "":
		return menu_key
	if stack.size() == 0:
		return ""
	var nm = stack[0].sname
	var groups = {"inbox": ["inbox"], "home": ["home"],
		"club": ["squad", "fixtures", "finances", "club", "retain"],
		"manager": ["owner", "history", "jobs"], "world": ["table", "stats", "clubview"],
		"search": ["search", "auction", "player"]}
	if stack[0].args.has("grp"):
		return str(stack[0].args.grp)
	for k in groups:
		if nm in groups[k]:
			return k
	return ""


const RAIL_LABEL = {"inbox": "Inbox", "home": "Home", "club": "Franchise", "manager": "You", "world": "Leagues", "search": "Players", "options": "Settings"}
const RAIL_GROUPS = [["inbox", "home"], ["club", "manager"], ["world", "search"]]   # Settings sits alone at the bottom


func _build_rail():
	# the FM Mobile way: eight equal cells down the full height, full-width highlight on the open one.
	# A small camera hole is ignored: a button may sit partly behind it but always stays visible and tappable.
	_clear(rail)
	var lay = Control.new()
	lay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rail.add_child(lay)
	var cur = _rail_key()
	var w = rail_w()
	var pad_l = notch_l if rail_wide() else 0
	var H = size.y - safe.get_theme_constant("margin_top") - safe.get_theme_constant("margin_bottom")
	var keys = ["back"]
	for g in RAIL_GROUPS:
		keys.append_array(g)
	keys.append("options")
	var cell = H / float(keys.size())
	var n = G.unread()
	var can_back = stack.size() > 1 or (stack.size() == 1 and stack[0].sname != "home")
	var isz = int(clamp(cell * 0.5, 30.0, 40.0))
	var div_after = ["back"]
	for g in RAIL_GROUPS:
		div_after.append(g[-1])
	for i in keys.size():
		var key = keys[i]
		var sel = key == cur
		var c = Control.new()
		c.position = Vector2(0, i * cell)
		c.size = Vector2(w, cell)
		if sel:
			var hl = ColorRect.new()
			hl.color = Color(UI.accent, 0.22)
			hl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(hl)
			var bar = ColorRect.new()
			bar.color = UI.accent
			bar.position = Vector2(w - 4, 0)
			bar.size = Vector2(4, cell)
			bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(bar)
		var fg = UI.TEXT
		if key == "back":
			fg = UI.TEXT if can_back else UI.DIM
		elif sel:
			fg = UI.accent.lightened(0.35)
		elif key == "options":
			fg = UI.MUTED
		var ic: Control
		if key == "back":
			ic = UI.icon("chevron-left", isz, fg)
		elif key == "club":
			ic = UI.badge(G.uc(), isz + 6)
		else:
			ic = UI.gicon(RAIL_ICON[key], isz + 4, UI.TEXT if (sel or key == "inbox") else UI.DIM)
		var ctr = UI.center(ic)
		ctr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ctr.offset_left = pad_l
		ctr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(ctr)
		if key == "inbox" and n > 0:
			var bd = UI.chip(str(n), UI.RED, Color.WHITE, 14)
			bd.position = Vector2(pad_l + (w - pad_l) * 0.5 + 8, max(1.0, cell * 0.5 - isz * 0.5 - 8))
			c.add_child(bd)
		if key in div_after and i < keys.size() - 1:
			var ln = ColorRect.new()
			ln.color = Color(1, 1, 1, 0.09)
			ln.position = Vector2(pad_l + 12, cell - 1)
			ln.size = Vector2(w - pad_l - 24, 1)
			ln.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.add_child(ln)
		if key == "back":
			UI.tap(c, back, true)
		else:
			UI.tap(c, func(): _rail_tap(key), true)
		lay.add_child(c)


func _rail_tap(key: String):
	if key == "inbox" or key == "home":
		root(key)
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


func _build_top():
	_clear(topbar)
	var h = UI.hb(14)
	var c = G.uc()
	var b = UI.badge(c, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	var tv = UI.vb(-4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tv.add_child(UI.lbl_fill(t_title.to_upper() if t_title != "" else c.name.to_upper(), 30, UI.TEXT, "xbold"))
	var sub = t_sub if t_sub != "" else c.name
	tv.add_child(UI.lbl_fill(sub, 18, UI.MUTED))
	h.add_child(tv)
	if t_right != null and is_instance_valid(t_right):
		if t_right.get_parent() != null:
			t_right.get_parent().remove_child(t_right)
		t_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(t_right)
	var ph = phase_chip()
	if ph != "":
		h.add_child(UI.chip(ph, Color(UI.GREEN, 0.14), UI.GREEN, 16))
	var d = G.date(G.s.day)
	var dv = UI.vb(-6)
	dv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var d1 = UI.caps(["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"][d.weekday], 16, UI.MUTED)
	d1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var d2 = UI.lbl("%d %s %d" % [d.day, G.MONTHS[d.month - 1].to_upper(), d.year], 22, UI.TEXT, "disp")
	d2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(d1)
	dv.add_child(d2)
	var dp = UI.panel(Color(1, 1, 1, 0.05), 12, 14, 6)
	dp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dp.add_child(dv)
	UI.tap(dp, func(): root("fixtures"), true)
	h.add_child(dp)
	var st = cont_state()
	var cb = UI.panel(UI.accent, 12, 18, 4)
	cb.custom_minimum_size = Vector2(210, 54)
	cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fg = UI.on_color(UI.accent)
	var ch = UI.hb(10)
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	ch.add_child(UI.icon(st.icon, 26, fg))
	var cv = UI.vb(-6)
	cv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cv.add_child(UI.lbl(st.label.to_upper(), 26, fg, "xbold"))
	if st.sub != "":
		cv.add_child(UI.lbl(st.sub, 15, Color(fg, 0.75), "semi"))
	ch.add_child(cv)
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
	if st.label == "Match day":
		var pt = cb.create_tween().set_loops()
		pt.tween_property(cb, "modulate", Color(1.25, 1.25, 1.25), 0.7).set_trans(Tween.TRANS_SINE)
		pt.tween_property(cb, "modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)
	cb.mouse_exited.connect(func():
		pressing = false
		cb.modulate = Color.WHITE)
	var todo = SCREENS["home"].todo_count() if st.label == "Continue" else 0
	var cw = Control.new()
	cw.custom_minimum_size = cb.custom_minimum_size
	cw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cw.add_child(cb)
	if todo > 0:
		var bd = UI.chip(str(todo), UI.AMBER, Color("14110a"), 14)
		bd.position = Vector2(cb.custom_minimum_size.x - 20, -7)
		bd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cw.add_child(bd)
	var hh = UI.hb(4)
	hh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(cw)
	if st.label == "Continue":
		var ar = UI.panel(Color(UI.accent, 0.22), 12, 9, 4, Color(UI.accent, 0.6))
		ar.custom_minimum_size = Vector2(44, 54)
		ar.add_child(UI.center(UI.icon("chevrons-right", 24, UI.accent.lightened(0.3))))
		UI.tap(ar, travel_menu, true)
		hh.add_child(ar)
	h.add_child(hh)
	topbar.add_child(h)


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


# ---------------------------------------------------------------- slide-out menus

func _row(icon_name: String, label: String, info: String, cb: Callable, flag := "") -> Array:
	return [icon_name, label, info, cb, flag]


func menu_items(key: String) -> Array:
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


# Menu layout: headings with the rows under them, "|" starts the second column. Rows not named land in the last group.
const MENU_GROUPS = {
	"club": [["Team", ["Squad", "Playing XI", "Batting plan", "Bowling plan", "Medical", "Contracts"]], "|", ["Franchise", ["Fixtures", "Finances", "Ground", "Academy", "Staff", "Scouting"]]],
	"manager": [["Career", ["Owner", "Trophy Cabinet", "Jobs"]]],
	"world": [["Your league", ["Points Table", "Leaders"]], "|", ["Other leagues", []]],
	"search": [["Players", ["Auction", "Player Search", "Auction Pool"]]],
	"options": [["Game", ["Save Game", "Settings", "Exit to Menu"]]],
}


func menu_columns(key: String) -> Array:
	# -> [[ [heading, rows], ... ], ...] one entry per column
	var rows = menu_items(key)
	var spec = MENU_GROUPS.get(key, [])
	var named = {}
	for g in spec:
		if g is Array:
			for nm in g[1]:
				named[nm] = true
	var cols = [[]]
	var spare = []
	for r in rows:
		if not named.has(r[1]):
			spare.append(r)
	var catch_all = -1
	for g in spec:
		if g is String:
			cols.append([])
			continue
		var got = []
		for nm in g[1]:
			for r in rows:
				if r[1] == nm:
					got.append(r)
		if g[1].is_empty():
			got = spare
			catch_all = 1
		if not got.is_empty():
			cols[-1].append([g[0], got])
	if catch_all < 0 and not spare.is_empty():
		cols[-1].append(["More", spare])
	return cols.filter(func(c): return not c.is_empty())


func open_menu(key: String):
	close_menu()
	UI.sfx("open", -14.0)
	menu_key = key
	var root_c = Control.new()
	root_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left = rail_w()
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.offset_left = left
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close_menu())
	root_c.add_child(dim)
	var cols = menu_columns(key)
	var p = UI.panel(UI.BG2, 0, 0, 0)
	p.get_theme_stylebox("panel").border_color = Color(UI.accent, 0.8)
	p.get_theme_stylebox("panel").border_width_left = 3
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	p.offset_left = left
	p.offset_right = left + min(380.0 * cols.size() + 12, size.x - left - 60)
	p.offset_top = safe.get_theme_constant("margin_top")
	var v = UI.vb(0)
	var head = UI.hb(12)
	head.add_child(UI.badge(G.uc(), 36))
	head.add_child(UI.lbl(G.uc().name, 22, UI.TEXT, "bold"))
	head.add_child(UI.caps({"club": "Franchise", "manager": "Career", "world": "Leagues", "search": "Players", "options": "Options"}[key], 17, UI.accent))
	v.add_child(UI.margin(head, 18, 8, 18, 6))
	v.add_child(UI.divider())
	var ch = UI.hb(0)
	ch.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for ci in cols.size():
		var lv = UI.vb(0)
		for g in cols[ci]:
			lv.add_child(UI.margin(UI.caps(g[0], 14, UI.accent), 18, 8, 18, 2))
			for it in g[1]:
				var r = UI.panel(Color(0, 0, 0, 0), 0, 18, 8)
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
				lv.add_child(r)
		var sc2 = UI.scroll(lv)
		sc2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ch.add_child(sc2)
		if ci < cols.size() - 1:
			var vl = ColorRect.new()
			vl.color = UI.LINE
			vl.custom_minimum_size = Vector2(1, 0)
			ch.add_child(vl)
	v.add_child(ch)
	p.add_child(v)
	root_c.add_child(p)
	overlay.add_child(root_c)
	menu_node = root_c
	p.modulate.a = 0.0
	p.position.x -= 30
	var tw = create_tween().set_parallel(true)
	tw.tween_property(p, "modulate:a", 1.0, 0.12)
	tw.tween_property(p, "position:x", p.position.x + 30, 0.12)
	_build_rail()


func close_menu():
	if menu_node != null:
		menu_node.queue_free()
		menu_node = null
	if menu_key != "":
		menu_key = ""
		if rail != null and rail.visible:
			_build_rail()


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
	var p = UI.panel(Color("1d2740"), 16, 20, 12, Color(1, 1, 1, 0.14))
	p.add_child(UI.lbl(text, 22, color, "semi"))
	var c = CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	c.offset_top = 84
	c.add_child(p)
	overlay.add_child(c)
	var tw = create_tween()
	tw.tween_interval(1.8)
	tw.tween_property(c, "modulate:a", 0.0, 0.4)
	tw.tween_callback(c.queue_free)
