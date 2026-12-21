extends Control
# Application shell (landscape), "Scorebook" layout: a ruled header (title, date, purse, inbox, NEXT), coloured
# index tabs down the right edge whose menus open beside them, the screen stack, sheets and toasts.

const SN = preload("res://scripts/season.gd")
const ST = preload("res://scripts/staff.gd")
const W = preload("res://scripts/world.gd")
const TIPS = preload("res://scripts/tips.gd")
const NIGHTBG = preload("res://scripts/widgets/nightbg.gd")
const PK = preload("res://scripts/perks.gd")

const SCREENS = {
	"menu": preload("res://scripts/screens/menu.gd"),
	"extras": preload("res://scripts/screens/extras.gd"),
	"howto": preload("res://scripts/screens/howto.gd"),
	"field_edit": preload("res://scripts/screens/field_edit.gd"),
	"editor": preload("res://scripts/screens/editor.gd"),
	"new_career": preload("res://scripts/screens/new_career.gd"),
	"home": preload("res://scripts/screens/home.gd"),
	"inbox": preload("res://scripts/screens/inbox.gd"),
	"squad": preload("res://scripts/screens/squad.gd"),
	"player": preload("res://scripts/screens/player.gd"),
	"match": preload("res://scripts/screens/match.gd"),
	"table": preload("res://scripts/screens/table.gd"),
	"wcc": preload("res://scripts/screens/wcc.gd"),
	"records": preload("res://scripts/screens/records.gd"),
	"trades": preload("res://scripts/screens/trades.gd"),
	"fixtures": preload("res://scripts/screens/fixtures.gd"),
	"stats": preload("res://scripts/screens/stats.gd"),
	"finances": preload("res://scripts/screens/finances.gd"),
	"club": preload("res://scripts/screens/club.gd"),
	"owner": preload("res://scripts/screens/owner.gd"),
	"auction": preload("res://scripts/screens/auction.gd"),
	"retain": preload("res://scripts/screens/retain.gd"),
	"review": preload("res://scripts/screens/review.gd"),
	"awards": preload("res://scripts/screens/awards.gd"),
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
const TOP_H = 64
const DOCK_W = 50        # slim icon rail (Sudhi 2026-12-19: the wide sideways tabs took too much screen)
# the dock: tab key, label. Home opens straight away; the others open a menu above the dock.
const DOCK = [["home", "HOME", "house"], ["squad", "SQUAD", "users"], ["auction", "AUCTION", "hand-coins"], ["season", "SEASON", "calendar"], ["club", "CLUB", "building"], ["you", "YOU", "user"]]
const DOCK_ROWS = {
	"squad": ["Squad", "Playing XI", "Batting plan", "Bowling plan", "Medical", "Contracts"],
	"auction": ["Auction", "Auction Pool", "Player Search", "Scouting"],
	"season": ["Fixtures", "Points Table", "Other leagues", "World Club Championship", "Leaders", "Trade window"],
	"club": ["Inbox", "Club Perks", "Staff", "Finances", "Ground", "Academy", "Sponsors", "Tickets"],
	"you": ["Owner", "Trophy Cabinet", "Records", "Jobs", "Save Game", "Settings", "Exit to Menu"],
}
const DOCK_OF = {"home": "home", "squad": "squad", "retain": "squad", "auction": "auction", "search": "auction", "player": "auction",
	"fixtures": "season", "table": "season", "wcc": "season", "trades": "season", "records": "you", "stats": "season", "clubview": "season", "inbox": "club", "staff": "club", "field_edit": "squad",
	"finances": "club", "club": "club", "owner": "you", "history": "you", "jobs": "you", "settings": "you"}

var holder: Control
var topbar: Control
var dock: Control
var dock_tabs := {}
var safe: MarginContainer
var bg_layer: Control
var overlay: Control
var bg: Control
var stack: Array = []
var sheet_node: Control = null
var menu_node: Control = null
var menu_key := ""
var next_btn: Control = null       # the gold NEXT button (Space/Enter and a pad's Start press it)
var dev = null
var t_title := ""
var t_sub := ""
var t_right: Control = null
var pad := Vector2(40, 18)      # the clear band kept inside every edge (3% of the screen each way)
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
	if "--auctiontest" in ua:
		load("res://dev/auctiontest.gd").new().run(self)
		return
	if "--seasontest" in ua:
		load("res://dev/seasontest.gd").new().run(self)
		return
	if "--starcount" in ua:
		load("res://dev/starcount.gd").new().run(self)
		return
	if "--backtest" in ua:
		load("res://dev/backtest.gd").new().run(self)
		return
	_build()
	UI.set_lang(str(G.settings.get("lang", "en")))
	if UI.rtl():
		layout_direction = Control.LAYOUT_DIRECTION_RTL
	root("menu")
	if "--padtest" in ua:
		dev = load("res://dev/padtest.gd").new()
		dev.run(self)
		return
	if "--trailer" in ua:
		dev = load("res://dev/trailer.gd").new()
		dev.run(self)
		return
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

var intro_stage := 0
var intro_press := -1
var intro_film: Callable
var intro_hold: Callable
var intro_tw: Tween = null
var intro_node: Control = null


func _play_intro() -> bool:
	# the ForgeFrame card and the film, then the logo holding with TAP TO BEGIN. "Skip it" in Settings skips only the
	# card and the film: the logo hold always shows (Sudhi 2026-12-21: stand at our logo, tap, then the menu).
	var skip_film = not G.settings.get("intro", true)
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
		# one tap = one step: a step happens on release, and only if the press began in the same step (so a tap,
		# or Android's touch plus emulated click, can never jump two steps at once)
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				intro_press = intro_stage
			elif intro_press == intro_stage:
				intro_press = -1
				_intro_tap())
	add_child(o)
	intro_node = o
	# then the game's intro film (Sudhi, 2026-12-21): 10 s of match footage ending on the Cricket Boss 27 logo,
	# with No Saints starting under it and flowing on into the menu. The logo frame holds with TAP TO BEGIN.
	var gl = Control.new()
	gl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gl.modulate.a = 0.0
	gl.clip_contents = true
	o.add_child(gl)
	# the logo frame's own dark green, so the frame can shrink without a visible edge
	var gbg = ColorRect.new()
	gbg.color = Color8(1, 16, 11)
	gbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gl.add_child(gbg)
	var vp: VideoStreamPlayer = null
	if ResourceLoader.exists("res://assets/intro.ogv"):
		# the film fills the screen without stretching: 16:9 scaled to cover, the overflow cropped
		var arc = AspectRatioContainer.new()
		arc.ratio = 16.0 / 9.0
		arc.stretch_mode = AspectRatioContainer.STRETCH_COVER
		arc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gl.add_child(arc)
		vp = VideoStreamPlayer.new()
		vp.stream = _intro_stream()
		vp.expand = true
		vp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vp.volume_db = -80.0
		arc.add_child(vp)
	var endf = TextureRect.new()
	if ResourceLoader.exists("res://assets/intro_end.jpg"):
		endf.texture = load("res://assets/intro_end.jpg")
	endf.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	endf.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	endf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	endf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	endf.visible = vp == null
	gl.add_child(endf)
	var tap = UI.lbl("TAP TO BEGIN", 40, Color.WHITE, "xbold")
	tap.add_theme_constant_override("outline_size", 8)
	tap.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	tap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tap.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	tap.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tap.offset_top = -92
	tap.offset_bottom = -44
	tap.modulate.a = 0.0
	tap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gl.add_child(tap)
	intro_hold = func():
		# the film's last frame stays, then glides up and smaller to make room, and TAP TO BEGIN fades in under the
		# logo (never on top of it); the next tap opens the menu
		if intro_stage >= 2:
			return
		intro_stage = 2
		endf.visible = true
		if vp != null and is_instance_valid(vp):
			vp.stop()
			vp.visible = false
		gl.modulate.a = 1.0
		endf.pivot_offset = Vector2(endf.size.x * 0.5, 0.0)
		var mv = endf.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		mv.tween_interval(0.5)
		mv.tween_property(endf, "scale", Vector2(0.8, 0.8), 1.1)
		var pt = tap.create_tween()
		pt.tween_interval(1.3)
		pt.tween_property(tap, "modulate:a", 1.0, 0.6)
		pt.tween_callback(func():
			var lp = tap.create_tween().set_loops()
			lp.tween_property(tap, "modulate:a", 0.4, 0.8)
			lp.tween_property(tap, "modulate:a", 1.0, 0.8))
	var start_film = func():
		if intro_stage >= 1:
			return
		intro_stage = 1
		card.visible = false
		gl.modulate.a = 1.0
		UI.intro_song("no_saints")
		if vp != null:
			# the logo comes when the film has really reached its end (a phone that stopped early is sent on to the
			# logo by the watchdog below, never cut short by a stray "finished")
			vp.finished.connect(func():
				if not is_instance_valid(vp) or vp.stream_position >= 9.0:
					intro_hold.call()
				else:
					vp.play()
					vp.stream_position = intro_pos)
			vp.play()
			# safety nets: the watchdog (film stuck for 2 s) and a 14 s limit send it on to the logo
			get_tree().create_timer(14.0).timeout.connect(func():
				if intro_stage == 1:
					intro_hold.call())
			_intro_watch(vp)
		else:
			intro_hold.call()
	intro_film = start_film
	if skip_film:
		card.visible = false
		UI.music(true)
		intro_hold.call()
		return true
	var tw = o.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.5)
	tw.tween_interval(1.4)
	tw.tween_property(card, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func(): start_film.call())
	intro_tw = tw
	return true


func _intro_stream() -> VideoStream:
	# Android reads files inside the APK through a slow, compressed stream; the film plays from a plain copy in
	# user:// instead (made once, refreshed when the film changes size)
	var src = "res://assets/intro.ogv"
	var dst = "user://intro.ogv"
	var f = FileAccess.open(src, FileAccess.READ)
	if f != null:
		var n = f.get_length()
		var have = FileAccess.open(dst, FileAccess.READ)
		var same = have != null and have.get_length() == n
		if have != null:
			have.close()
		if not same:
			var buf = f.get_buffer(n)
			var w = FileAccess.open(dst, FileAccess.WRITE)
			if w != null:
				w.store_buffer(buf)
				w.close()
		f.close()
		if FileAccess.file_exists(dst):
			var vs = VideoStreamTheora.new()
			vs.file = dst
			return vs
	return load(src)


var intro_pos := 0.0


func _intro_watch(vp: VideoStreamPlayer):
	# remembers how far the film got; if it stops moving for 2 s mid-film, the logo comes
	var still = 0.0
	while intro_stage == 1 and is_instance_valid(vp):
		await get_tree().create_timer(0.25).timeout
		if not is_instance_valid(vp) or intro_stage != 1:
			return
		var pos = vp.stream_position
		if pos > intro_pos + 0.01:
			intro_pos = pos
			still = 0.0
		else:
			still += 0.25
			if still >= 2.0:
				intro_hold.call()
				return


func _intro_tap():
	# a tap moves the intro on one step: ForgeFrame card -> film -> logo with TAP TO BEGIN -> menu
	if intro_stage == 0:
		if intro_tw != null and intro_tw.is_valid():
			intro_tw.kill()
		intro_film.call()
	elif intro_stage == 1:
		intro_hold.call()
	else:
		_end_intro()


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
	# full-screen pictures behind the content (the title painting), not held in by the safe-area margins
	bg_layer = Control.new()
	bg_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_layer)
	safe = MarginContainer.new()
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(safe)
	var outer = UI.hb(0)
	safe.add_child(outer)
	# the index tabs run down the LEFT edge (Sudhi, 2026-12-18); the page is to their right
	dock = Control.new()
	dock.custom_minimum_size = Vector2(DOCK_W, 0)
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(dock)
	var frame = UI.vb(0)
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(frame)
	topbar = Control.new()
	topbar.custom_minimum_size = Vector2(0, TOP_H)
	topbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(topbar)
	holder = Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	frame.add_child(holder)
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
	# rounded corners and curved glass hide more than Android's safe area admits (Sudhi's screenshots showed the whole
	# screen, his eyes saw less): buttons and text keep about 3% clear of every edge, backgrounds still run edge to edge
	var vs = get_viewport().get_visible_rect().size
	pad = Vector2(roundf(vs.x * 0.03), roundf(vs.y * 0.025))
	safe.add_theme_constant_override("margin_right", int(max(r, pad.x)))
	safe.add_theme_constant_override("margin_top", int(max(t, pad.y)))
	safe.add_theme_constant_override("margin_bottom", int(max(b, pad.y)))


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
	# text sits about 16 px inside its panel: the panel edge may run under the camera strip, the text clears the hole
	return max(edge - 14 if edge > 0 else 0, int(pad.x))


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
	# no music over a match: crowd sounds only (the song pauses and comes back after)
	var in_match = stack.any(func(x): return is_instance_valid(x) and x.sname == "match")
	if in_match != UI.ducked:
		UI.music_duck(in_match)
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


func _fit(text: String, size: int, font: String, maxw: float, short := "") -> Label:
	var l = UI.lbl(text, size, UI.TEXT, font)
	var w = UI.fonts[font].get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, UI.fs(size)).x + 6
	l.custom_minimum_size = Vector2(min(w, maxw), 0)
	return UI.fit(l, 0.6, short)


func _build_top():
	# the ledger header: back, badge, the screen title with the season beside it, then date and purse, the inbox
	# and the NEXT button, over a ruled line
	_clear(topbar)
	var c = G.uc()
	var rule = ColorRect.new()
	rule.color = UI.TEXT
	rule.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	rule.offset_top = -2
	rule.offset_left = 18
	rule.offset_right = -10
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	topbar.add_child(rule)
	var h = UI.hb(14)
	var m = UI.margin(h, 18, 2, 4, 6)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	topbar.add_child(m)
	var can_back = stack.size() > 1 or (stack.size() == 1 and stack[0].sname != "home")
	if can_back:
		var bk = UI.panel(Color(1, 1, 1, 0.06), 10, 8, 6)
		bk.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bk.add_child(UI.icon("chevron-left", 30, UI.TEXT))
		UI.tap(bk, back, true)
		h.add_child(bk)
	var bdg = UI.badge(c, 46)
	bdg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.tap(bdg, func(): root("home"), true)
	h.add_child(bdg)
	var title = t_title.to_upper() if t_title != "" else c.name.to_upper()
	var busy_top = t_right != null and is_instance_valid(t_right)
	var tl = _fit(title, 32 if busy_top else 36, "xbold", 200 if busy_top else 460, UI.cshort(title) if title == c.name.to_upper() else (title.split("  ·  ")[0] if "  ·  " in title else title.split(" ")[-1]))
	if busy_top:
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(tl)
	var sl: Label = null
	var sub = t_sub if t_sub != "" else "Season %d  ·  %s" % [G.s.year, phase_chip()]
	if not busy_top and UI.ts() < 1.05:     # big text: the season line gives way up front
		sl = _fit(sub.to_upper(), 19, "cond", 340)
		sl.add_theme_color_override("font_color", UI.MUTED)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(sl)
	h.add_child(UI.sp())
	if t_right != null and is_instance_valid(t_right):
		if t_right.get_parent() != null:
			t_right.get_parent().remove_child(t_right)
		t_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(t_right)
	# date and purse
	var d = G.date(G.s.day)
	var dv = UI.vb(-6)
	dv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var dl = UI.lbl(("%s %d %s" if busy_top else "%s %d %s %d") % ([["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][d.weekday], d.day, G.MONTHS[d.month - 1].substr(0, 3)] + ([] if busy_top else [d.year])), 19, UI.TEXT, "semi")
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dv.add_child(dl)
	var pl = UI.lbl("Purse  %s" % G.money(c.purse), 20, UI.GREEN, "bold")
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	dv.add_child(pl)
	UI.tap(dv, func(): root("fixtures"), true)
	if not busy_top:
		h.add_child(dv)
	# inbox
	var n = G.unread()
	var ib = Control.new()
	ib.custom_minimum_size = Vector2(44, 44)
	ib.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ic = UI.icon("mail", 30, UI.TEXT)
	ic.position = Vector2(7, 7)
	ib.add_child(ic)
	if n > 0:
		var bd = UI.chip(str(n), UI.BALL, Color.WHITE, 14)
		bd.position = Vector2(24, -4)
		ib.add_child(bd)
	UI.tap(ib, func(): root("inbox"), true)
	h.add_child(ib)
	# NEXT
	var st = cont_state()
	var next_col = UI.BALL if UI.light else UI.GOLD
	var nfg = UI.on_color(next_col)
	var cb = UI.panel(next_col, 10, 18, 2)
	cb.custom_minimum_size = Vector2(160 if busy_top else 210, 54)
	cb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var ch = UI.hb(10)
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	ch.add_child(UI.lbl(NEXT_WORD.get(st.label, st.label.to_upper()) + "  ▸", 32, nfg, "xbold"))
	var sb2: Label = null
	if st.sub != "" and not busy_top:
		sb2 = UI.lbl(st.sub.to_upper(), 14, Color(nfg, 0.85), "xbold")
		sb2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sb2.custom_minimum_size = Vector2(92, 0)
		sb2.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ch.add_child(sb2)
	cb.add_child(ch)
	cb.mouse_filter = Control.MOUSE_FILTER_STOP
	cb.set_meta("pad", true)
	cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	next_btn = cb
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
					_continue(cont_state().get("season", false)))
	cb.mouse_exited.connect(func():
		pressing = false
		cb.modulate = Color.WHITE)
	if st.label == "Match day":
		var pt = cb.create_tween().set_loops()
		pt.tween_property(cb, "modulate", Color(1.15, 1.15, 1.15), 0.7).set_trans(Tween.TRANS_SINE)
		pt.tween_property(cb, "modulate", Color.WHITE, 0.7).set_trans(Tween.TRANS_SINE)
	var todo = SCREENS["home"].todo_count() if st.label == "Continue" else 0
	# the wrapper sizes itself from the button (big text makes it wider than its minimum); the to-do badge rides
	# on an overlay pinned to the button's top-right corner
	var cw = MarginContainer.new()
	cw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cw.add_child(cb)
	if todo > 0:
		var ov = Control.new()
		ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cw.add_child(ov)
		var bd2 = UI.chip(str(todo), UI.AMBER, Color.WHITE, 14)
		bd2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bd2.anchor_left = 1.0
		bd2.anchor_right = 1.0
		bd2.offset_left = -18
		bd2.offset_top = -4
		ov.add_child(bd2)
	# NEXT and the » "sim ahead" menu are two separate buttons with a clear gap (Sudhi 2026-12-19): the date,
	# purse and inbox move left into the header's spare room
	var hh = UI.hb(18)
	hh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hh.add_child(cw)
	if st.label == "Continue":
		var ar = UI.panel(Color(next_col, 0.12), 10, 6, 2, Color(next_col, 0.85))
		ar.custom_minimum_size = Vector2(58, 54)
		ar.add_child(UI.center(UI.icon("chevrons-right", 26, next_col)))
		UI.tap(ar, travel_menu, true)
		hh.add_child(ar)
	h.add_child(UI.sp(10))
	h.add_child(hh)
	# never wider than the screen: drop the least needed parts until the bar fits (FM Mobile keeps one line too)
	var steps = [
		func(): if sl != null: sl.visible = false,
		func(): dv.visible = false,
		func():
			if sb2 != null:
				sb2.visible = false
			cb.custom_minimum_size.x = 160,
		func(): if busy_top: tl.visible = false,
		func(): bdg.visible = false,
		func(): tl.visible = false,
	]
	_squeeze_top.call_deferred(h, m, steps)


func _squeeze_top(h, m, steps: Array):
	# untyped: the top bar may be rebuilt (and these freed) before the deferred call runs
	if not is_instance_valid(h) or not is_instance_valid(m):
		return
	var avail = topbar.size.x - m.get_theme_constant("margin_left") - m.get_theme_constant("margin_right")
	for st in steps:
		if not is_instance_valid(h) or h.get_combined_minimum_size().x <= avail:
			return
		st.call()
		# minimum sizes are recomputed on the next frame: measure again after it
		await get_tree().process_frame
		await get_tree().process_frame


const NEXT_WORD = {"Sim to season start": "SIM", "Continue": "NEXT", "Match day": "PLAY", "Auction": "AUCTION", "Season review": "REVIEW", "Find a job": "JOBS"}


class IndexTab extends Control:
	# one slot of the slim icon rail down the left edge: an icon with a small label under it (FM Mobile style)
	var label := ""
	var icon := ""
	var col := Color.WHITE
	var on := false
	var dot := false
	var count := 0          # what needs you behind this tab (shown as a number, not a bare dot)
	var inset := 0          # room left of the tab for a camera cut-out

	func _draw():
		var vis_l = float(inset)
		var cx = (vis_l + size.x) / 2
		if on:
			var sb = StyleBoxFlat.new()
			sb.bg_color = UI.CARD
			sb.corner_radius_top_right = 10
			sb.corner_radius_bottom_right = 10
			sb.corner_detail = 6
			sb.anti_aliasing = true
			draw_style_box(sb, Rect2(-20.0, 2, size.x + 20.0, size.y - 4))
			draw_rect(Rect2(size.x - 3, 2, 3, size.y - 4), UI.accent)
		var fg = UI.TEXT if on else UI.MUTED
		var isz = 26.0
		var f = UI.fonts["xbold"]
		var fs = 11
		var lh = 13.0
		var top = (size.y - isz - 3 - lh) / 2
		var tex = UI.icon_tex(icon)
		if tex != null:
			draw_texture_rect(tex, Rect2(cx - isz / 2, top, isz, isz), false, fg)
		var tw = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var room = size.x - vis_l - 4
		if tw > room:
			fs = int(fs * room / tw)
			tw = f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(cx - tw / 2, top + isz + 3 + lh - 2), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fg)
		if count > 0:
			var bx = cx + isz / 2 - 2
			draw_circle(Vector2(bx, top + 3), 9, UI.BALL)
			var t = str(min(count, 9))
			var tw2 = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(f, Vector2(bx - tw2 / 2, top + 8), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


func _build_dock():
	# the index tabs down the right edge
	_clear(dock)
	dock_tabs = {}
	# Sudhi: a little under the camera is fine, a dead band is not; a few px off a curved edge even with no camera
	var cut = max(int(notch_l * 0.4), 8)
	dock.custom_minimum_size = Vector2(DOCK_W + cut, 0)
	var bgr = ColorRect.new()
	bgr.color = UI.BG if UI.light else UI.RAIL
	bgr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bgr.offset_top = -pad.y - 2       # the rail's colour runs to the top and bottom of the glass
	bgr.offset_bottom = pad.y + 2
	bgr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_child(bgr)
	var v = UI.vb(6)
	var m = UI.margin(v, 0, 14, 0, 14)
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dock.add_child(m)
	var cur = _dock_key()
	for t in DOCK:
		var key = t[0]
		var tb = IndexTab.new()
		tb.label = t[1]
		tb.icon = t[2]
		tb.col = Color(UI.TAB_COLS[key])
		tb.on = key == cur
		tb.inset = cut
		tb.count = G.unread() if key == "club" and not tb.on else 0
		tb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		UI.tap(tb, func(): _dock_tap(key), true)
		v.add_child(tb)
		dock_tabs[key] = tb


func _dock_tap(key: String):
	if key == "home":
		root("home")
		return
	if menu_key == key:
		close_menu()
	else:
		open_menu(key)


func press_next():
	# keyboard / controller: the same as tapping the gold NEXT button
	if next_btn == null or not is_instance_valid(next_btn) or not next_btn.is_visible_in_tree():
		return
	if sheet_node != null or menu_node != null or intro_node != null:
		return
	UI.sfx("click", -16.0)
	_continue(cont_state().get("season", false))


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
	# auction over, season not yet begun: one press runs to the first match (it still stops for anything urgent)
	if f != null and G.ul().auction_done and f.day - s.day > 3 and not G.club_fixtures(s.user.club).any(func(x): return x.played):
		return {"label": "Sim to season start", "sub": "to the season, " + G.short_date(f.day), "icon": "fast-forward", "season": true}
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
		root("review" if s.review.get("aw_seen", false) else "awards")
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
		root("review" if s.review.get("aw_seen", false) else "awards")
		return
	if s.user.sacked:
		root("jobs", {"sacked": true})
		return
	if s.auction != null and s.auction.lg == G.uc().lg:
		root("auction")
		return
	if (days > 1 or G.user_fixture_today() != null) and stack.size() > 0 and stack[0].sname != "home":
		# a jump, or landing on match day, always shows Home (the match card, its date and venue) first
		root("home")
	elif stack.size() > 0:
		stack[-1].refresh()
	_update_chrome()
	show_papers()
	if why != "":
		UI.sfx("message", -8.0)
		UI.toast("Stopped: %s" % why, UI.AMBER)
	elif G.unread() > before and s.inbox.size() > 0 and s.inbox[0].id != first_id:
		UI.sfx("message", -8.0)
		UI.toast("New message: %s" % s.inbox[0].title, UI.accent)


func show_papers():
	# the front pages queued by big moves: one at a time, newest story last, "Next story" walks the rest
	var s = G.s
	if s == null or not s.has("papers") or s.papers.is_empty() or sheet_node != null:
		return
	var n = s.papers.pop_front()
	var left = s.papers.size()
	UI.sfx("message", -10.0)
	open_sheet("Front page", func(v):
		var paper = UI.panel(Color("f4efe3"), 14, 22, 18)
		var pv = UI.vb(8)
		var mast = UI.hb(8)
		mast.add_child(UI.lbl_fill(str(n.paper).to_upper(), 30, Color("1c1c1c"), "xbold"))
		mast.add_child(UI.lbl(G.fmt_date(int(n.day), true), 17, Color("555555")))
		pv.add_child(mast)
		var rule = ColorRect.new()
		rule.color = Color("1c1c1c")
		rule.custom_minimum_size = Vector2(0, 3)
		pv.add_child(rule)
		pv.add_child(UI.wrap(str(n.head), 30, Color("111111"), "xbold"))
		var row = UI.hb(14)
		var art = UI.wrap(str(n.body), 19, Color("2a2a2a"))
		art.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(art)
		var pid = int(n.get("pid", -1))
		if pid >= 0 and s.players.has(pid):
			var p = s.players[pid]
			var card = UI.panel(Color("e6dfcf"), 10, 12, 10)
			var cv = UI.vb(4)
			cv.alignment = BoxContainer.ALIGNMENT_CENTER
			if int(n.get("club", -1)) >= 0:
				var bc = CenterContainer.new()
				bc.add_child(UI.badge(s.clubs[int(n.club)], 54))
				cv.add_child(bc)
			for t in [[G.pname(p), 20, "bold"], ["%s · %d" % [W.ROLE_NAMES[p.role], G.age(p)], 16, "body"], ["OVR %d" % W.ovr(p), 26, "xbold"]]:
				var l = UI.lbl(t[0], t[1], Color("222222"), t[2])
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				cv.add_child(l)
			card.add_child(cv)
			card.custom_minimum_size = Vector2(170, 0)
			row.add_child(card)
		pv.add_child(row)
		paper.add_child(pv)
		v.add_child(paper)
		if left > 0:
			v.add_child(UI.btn("Next story (%d more)" % left, func():
				close_sheet()
				show_papers(), "primary", "", 60))
		v.add_child(UI.btn("Close", func():
			s.papers.clear()
			close_sheet(), "ghost", "", 56))
	)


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
		a.append(_row("layout-grid", "Playing XI", "Eleven, batting order, reserves", func(): root("squad", {"tab": 1})))
		a.append(_row("shirt", "Squad", "%d / %d players · %s in the purse" % [c.players.size(), G.SQUAD_MAX, G.money(c.purse)], func(): root("squad", {"tab": 0})))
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
		var nsp = c.get("sponsors", {}).size()
		a.append(_row("handshake", "Sponsors", "%d of 4 deals signed" % nsp, func(): root("club", {"tab": 2})))
		a.append(_row("sparkles", "Club Perks", "Doctor, spa day, scouts and more" if not G.owned("perkpass") else "Perks Pass: no adverts", func():
			close_menu()
			PK.open_sheet()))
		a.append(_row("tags", "Tickets", "%s prices" % G.TICKET_NAMES[int(c.get("ticket", 2))], func(): root("club", {"tab": 3})))
	elif key == "manager":
		a.append(_row("user", "Owner", "%d%% confidence · %s" % [int(s.user.conf), s.user.goal.get("text", "No goal yet")], func(): root("owner")))
		a.append(_row("trophy", "Trophy Cabinet", "%d won" % s.user.trophies.size(), func(): root("history")))
		a.append(_row("star", "Records", "All-time records and the hall of fame", func(): root("records")))
		a.append(_row("briefcase", "Jobs", "%d franchise%s interested" % [s.user.jobs.size(), "" if s.user.jobs.size() == 1 else "s"], func(): root("jobs")))
	elif key == "world":
		a.append(_row("list-ordered", "Points Table", "%s in the %s" % [SN.ordinal(SN.position(c.id)), lg.name], func(): root("table", {"lg": c.lg})))
		a.append(_row("globe", "Other leagues", "%d leagues around the world" % s.leagues.size(), func():
			root("table", {"lg": c.lg})
			UI.main.stack[-1].pick_league()))
		var wcs = G.WC.current()
		a.append(_row("trophy", "World Club Championship", ("Group stage now" if wcs != null and not wcs.done else "October · 16 franchises"), func(): root("wcc")))
		a.append(_row("arrow-left-right", "Trade window", G.TR.status_line(), func(): root("trades")))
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
	var dock_right = dock.global_position.x + dock.size.x
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.offset_left = dock_right
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close_menu())
	root_c.add_child(dim)
	var rows = menu_items(key)
	var two = rows.size() > 6
	var w = 760.0 if two else 400.0
	var p = UI.panel(UI.CARD if UI.light else Color("08120d"), 14, 6, 10, Color(UI.TAB_COLS[key]).darkened(0.1) if UI.light else Color(UI.accent, 0.7))
	p.get_theme_stylebox("panel").set_border_width_all(3)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var tab = dock_tabs.get(key, null)
	var ty = TOP_H
	if tab != null:
		ty = tab.global_position.y
	var v = UI.vb(0)
	var head = UI.hb(10)
	var lab = {"squad": "Squad", "auction": "Players & auction", "season": "Season", "club": "Franchise", "you": "You"}[key]
	head.add_child(UI.lbl(lab.to_upper(), 24, UI.TEXT, "xbold"))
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
	p.position = Vector2(dock_right, ty)
	root_c.add_child(p)
	overlay.add_child(root_c)
	menu_node = root_c
	# open beside its tab: size to the rows, kept on screen
	await get_tree().process_frame
	if not is_instance_valid(p):
		return
	var hgt = min(grid.get_combined_minimum_size().y + 60, size.y - 30)
	sc2.custom_minimum_size = Vector2(0, hgt - 60)
	p.size = Vector2(w, hgt)
	var y = clamp(ty - 10, 12.0, size.y - hgt - 12)
	p.position = Vector2(dock_right - 20, y)
	p.modulate.a = 0.0
	var tw = create_tween().set_parallel(true)
	tw.tween_property(p, "modulate:a", 1.0, 0.12)
	tw.tween_property(p, "position:x", dock_right + 4, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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


func open_drawer(title: String, build: Callable):
	# a panel that slides in from the right edge (filters): full height, the page stays visible beside it
	close_sheet()
	var root_c = Control.new()
	root_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim = ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed:
			close_sheet())
	root_c.add_child(dim)
	var w = min(470.0, size.x * 0.42)
	var bgp = ColorRect.new()          # the drawer's colour runs to the edges of the glass
	bgp.color = UI.BG2
	bgp.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	bgp.offset_left = -w - pad.x
	bgp.mouse_filter = Control.MOUSE_FILTER_STOP
	root_c.add_child(bgp)
	var outer = UI.vb(12)
	var head = UI.hb(8)
	head.add_child(UI.lbl_fill(title.to_upper(), 28, UI.TEXT, "xbold"))
	var x = UI.panel(Color(1, 1, 1, 0.07), 14, 9, 9)
	x.add_child(UI.icon("x", 24, UI.MUTED))
	UI.tap(x, close_sheet, true)
	head.add_child(x)
	outer.add_child(head)
	var v = UI.vb(10)
	var sc = UI.scroll(v)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(sc)
	var m = UI.margin(outer, 22, int(pad.y) + 6, int(pad.x), int(pad.y) + 6)
	m.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	m.offset_left = -w - pad.x
	root_c.add_child(m)
	overlay.add_child(root_c)
	sheet_node = root_c
	build.call(v)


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
	var p = UI.panel(Color("1d2a3a") if UI.light else Color("0b1712"), 12, 24, 12, Color(0, 0, 0, 0) if UI.light else Color(UI.accent, 0.6))
	p.add_child(UI.lbl(text, 22, Color.WHITE if UI.light and color == UI.TEXT else (color.lightened(0.45) if UI.light else color), "semi"))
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
