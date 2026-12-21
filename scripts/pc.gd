extends Node
# PC and controller support (autoload "PC").
#   - Window: fullscreen or a resizable window (F11 or Alt+Enter switches), minimum 1024x576.
#   - UI size on PC: 100 / 90 / 80 % (a desk is further from the eyes than a phone, so the screen can hold more).
#     Never smaller than 0.85 real pixels per design pixel, so text stays readable on small laptop screens.
#   - Keyboard: Esc = back, Space/Enter = the gold NEXT button, arrows or Tab = move the highlight, Enter = press it,
#     Page Up/Down = scroll.
#   - Controller (XInput/DirectInput through Godot): D-pad or left stick = move the highlight, A = press, B = back,
#     Start = NEXT, LB/RB = previous/next menu tab, right stick = scroll. Works on Android too (phones with pads).
#   - Steam: GodotSteam-ready. Achievements and stats go through here; nothing talks to Steam until STEAM_APP_ID is
#     set and the GodotSteam GDExtension is in addons/. Cloud saves use Steam Auto-Cloud on the save folder (no code).
# The highlight presses things by sending a real click at their centre, so every button in the game works with it
# without each screen knowing about controllers.

const STEAM_APP_ID := 0          # the Steamworks app id once the Steam page exists (Steam Direct)
const BASE := Vector2(1340, 620)
const UI_SIZES = [["100%", 1.0], ["90%", 0.9], ["80%", 0.8]]
const MIN_PX := 0.85             # smallest real pixels per design pixel
# Steam achievement API names (set the same names in Steamworks) and what earns them
const ACH = {
	"FIRST_WIN": "Win your first match",
	"FIRST_TITLE": "Win a league title",
	"FIVE_TITLES": "Win five league titles",
	"WORLD_CHAMPS": "Win the World Club Championship",
	"TEN_SEASONS": "Manage ten seasons",
	"FULL_HOUSE": "Build a level 5 stadium",
	"GLOBETROTTER": "Manage in three different leagues",
	"HUNDRED_WINS": "Win 100 matches",
}

var pc := false                  # desktop rules (window, UI size); false on phones and in the phone fit test
var pad := false                 # highlight showing (controller or keyboard in use)
var cur: Control = null
var ring: Control = null
var steam = null
var _rep := 0.0                  # stick repeat timer
var _stick := Vector2.ZERO
var _ach_t := 0.0
var _scaling := false


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ua = OS.get_cmdline_user_args()
	var dev_run = "--shots" in ua or "--trailer" in ua or "--mock" in ua or "--mock2" in ua or "--mock3" in ua
	pc = "pc" in ua or (OS.has_feature("pc") and not dev_run)
	for a in ua:
		if a.begins_with("ui="):
			G.settings["pc_ui"] = int(a.substr(3))
	var layer = CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	ring = Ring.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.visible = false
	layer.add_child(ring)
	if DisplayServer.get_name() == "headless":
		return
	if pc:
		apply_window()
		get_tree().root.size_changed.connect(func(): apply_scale.call_deferred())
		apply_scale.call_deferred()
	_steam_init()


# ---------------------------------------------------------------- window and UI size

func full() -> bool:
	return bool(G.settings.get("pc_full", true))


func apply_window():
	if not pc or DisplayServer.get_name() == "headless" or "--shots" in OS.get_cmdline_user_args():
		return
	DisplayServer.window_set_min_size(Vector2i(1024, 576))
	if full():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var scr = DisplayServer.screen_get_usable_rect()
		var sz = Vector2i(int(scr.size.x * 0.85), int(scr.size.y * 0.85))
		sz = Vector2i(max(sz.x, 1024), max(sz.y, 576))
		DisplayServer.window_set_size(sz)
		DisplayServer.window_set_position(scr.position + (scr.size - sz) / 2)


func set_full(on: bool):
	G.settings["pc_full"] = on
	G.save_settings()
	apply_window()


func ui_size() -> int:
	return clampi(int(G.settings.get("pc_ui", 1)), 0, UI_SIZES.size() - 1)


func set_ui_size(i: int):
	G.settings["pc_ui"] = i
	G.save_settings()
	apply_scale()
	if UI.main != null:
		UI.main.reskin()


func apply_scale():
	if _scaling:
		return
	var root = get_tree().root
	var win = Vector2(root.size)
	if win.x <= 0 or win.y <= 0:
		return
	var f = 1.0
	if pc:
		var base = min(win.x / BASE.x, win.y / BASE.y)
		f = UI_SIZES[ui_size()][1]
		f = 1.0 if base <= MIN_PX else min(1.0, max(f, MIN_PX / base))
	if abs(root.content_scale_factor - f) > 0.001:
		_scaling = true
		root.content_scale_factor = f
		_scaling = false


# ---------------------------------------------------------------- input

func _input(e):
	if e is InputEventMouseMotion and e.relative.length() > 3.0 and pad:
		_set_pad(false)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11 or (e.keycode == KEY_ENTER and e.alt_pressed):
			if pc:
				set_full(not full())
			get_viewport().set_input_as_handled()


func _unhandled_input(e):
	if UI.main == null:
		return
	# the intro film: any key or pad button moves it on (Esc / B skip straight to the menu)
	var im = UI.main.intro_node
	if im != null and is_instance_valid(im) and ((e is InputEventKey or e is InputEventJoypadButton) and e.pressed):
		if (e is InputEventKey and e.keycode == KEY_ESCAPE) or (e is InputEventJoypadButton and e.button_index == JOY_BUTTON_B):
			UI.main._end_intro()
		else:
			UI.main._intro_tap()
		get_viewport().set_input_as_handled()
		return
	if e is InputEventJoypadMotion:
		if abs(e.axis_value) > 0.5 and not pad:
			_set_pad(true)
		return
	if e is InputEventJoypadButton:
		if not e.pressed:
			return
		_set_pad(true)
		match e.button_index:
			JOY_BUTTON_DPAD_UP: _move(Vector2.UP)
			JOY_BUTTON_DPAD_DOWN: _move(Vector2.DOWN)
			JOY_BUTTON_DPAD_LEFT: _move(Vector2.LEFT)
			JOY_BUTTON_DPAD_RIGHT: _move(Vector2.RIGHT)
			JOY_BUTTON_A: _press()
			JOY_BUTTON_B: _back()
			JOY_BUTTON_START: _next()
			JOY_BUTTON_LEFT_SHOULDER: _tab(-1)
			JOY_BUTTON_RIGHT_SHOULDER: _tab(1)
		get_viewport().set_input_as_handled()
		return
	if not (e is InputEventKey) or not e.pressed:
		return
	var typing = get_viewport().gui_get_focus_owner() is LineEdit or get_viewport().gui_get_focus_owner() is TextEdit
	var done = true
	match e.keycode:
		KEY_ESCAPE:
			if typing:
				get_viewport().gui_get_focus_owner().release_focus()
			else:
				_back()
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT:
			if typing:
				done = false
			elif not pad:
				_set_pad(true)
				_pick_first()
			else:
				_move({KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN, KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT}[e.keycode])
		KEY_TAB:
			if typing:
				done = false
			else:
				_set_pad(true)
				_cycle(-1 if e.shift_pressed else 1)
		KEY_ENTER, KEY_KP_ENTER:
			if typing:
				done = false
			elif pad and _valid(cur):
				_press()
			else:
				_next()
		KEY_SPACE:
			if typing:
				done = false
			else:
				_next()
		KEY_PAGEUP: _scroll(-0.8)
		KEY_PAGEDOWN: _scroll(0.8)
		_:
			done = false
	if done:
		get_viewport().set_input_as_handled()


func _process(dt):
	if steam != null:
		steam.run_callbacks()
	_ach_t += dt
	if _ach_t > 3.0:
		_ach_t = 0.0
		_check_achievements()
	var joys = Input.get_connected_joypads()
	if joys.is_empty():
		_update_ring()
		return
	var j = joys[0]
	var st = Vector2(Input.get_joy_axis(j, JOY_AXIS_LEFT_X), Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))
	if st.length() > 0.55:
		var d = Vector2.RIGHT if abs(st.x) > abs(st.y) and st.x > 0 else (Vector2.LEFT if abs(st.x) > abs(st.y) else (Vector2.DOWN if st.y > 0 else Vector2.UP))
		if d != _stick or _rep <= 0.0:
			_move(d)
			_rep = 0.38 if d != _stick else 0.14
		_stick = d
		_rep -= dt
	else:
		_stick = Vector2.ZERO
		_rep = 0.0
	var ry = Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y)
	if abs(ry) > 0.2:
		_scroll(ry * dt * 2.4)
	_update_ring()


func _set_pad(on: bool):
	pad = on
	if not on:
		ring.visible = false
	elif not _valid(cur):
		_pick_first()


func _valid(c) -> bool:
	return c != null and is_instance_valid(c) and c.is_inside_tree() and c.is_visible_in_tree()


# what the highlight can land on: everything tappable in the top layer (intro, sheet, menu or the screen + rail)
func _layer() -> Node:
	var m = UI.main
	for n in [m.intro_node, m.sheet_node, m.menu_node]:
		if n != null and is_instance_valid(n) and n.is_inside_tree():
			return n
	return m


func _targets() -> Array:
	var out = []
	_walk(_layer(), out, get_viewport().get_visible_rect())
	return out


func _walk(n: Node, out: Array, vr: Rect2):
	if n is CanvasItem and not n.visible:
		return
	if n == ring:
		return
	if n is Control:
		var hit = false
		if n.has_meta("tap") or n.has_meta("pad"):
			hit = n.mouse_filter != Control.MOUSE_FILTER_IGNORE
		elif (n is BaseButton or n is LineEdit or n is Slider) and n.focus_mode != Control.FOCUS_NONE:
			hit = true
		if hit:
			var gr = n.get_global_rect()
			if gr.size.x > 4 and gr.size.y > 4 and _shown(n, gr, vr):
				out.append(n)
				if n.has_meta("tap"):
					return         # a row's own taps (a star on a player row) are reached by the row's press
	for c in n.get_children():
		_walk(c, out, vr)


func _shown(n: Control, gr: Rect2, vr: Rect2) -> bool:
	# inside every clipping parent, except scroll boxes (moving onto a row below scrolls it into view)
	var in_scroll = false
	var p = n.get_parent()
	while p != null and p is CanvasItem:
		if p is ScrollContainer:
			in_scroll = true
			if not p.get_global_rect().intersects(vr):
				return false
		elif p is Control and p.clip_contents and not in_scroll and not p.get_global_rect().intersects(gr):
			return false
		p = p.get_parent()
	return in_scroll or vr.intersects(gr)


func _pick_first():
	var ts = _targets()
	if ts.is_empty():
		cur = null
		return
	# the top-left thing on the screen itself, not the rail
	var dock = UI.main.get("dock")
	var best = null
	var bs = INF
	for t in ts:
		if dock != null and is_instance_valid(dock) and dock.is_ancestor_of(t):
			continue
		var r = t.get_global_rect()
		if not get_viewport().get_visible_rect().intersects(r):
			continue
		# the biggest button first (the main action), then top-left
		var sc = -r.size.x * r.size.y + (r.position.y * 3.0 + r.position.x) * 4.0
		if sc < bs:
			bs = sc
			best = t
	_go(best if best != null else ts[0])


func _move(dir: Vector2):
	if UI.main == null:
		return
	var ts = _targets()
	if ts.is_empty():
		return
	if not _valid(cur) or not (cur in ts):
		_pick_first()
		return
	var a = cur.get_global_rect()
	var ca = a.get_center()
	var best = null
	var bs = INF
	var side = Vector2(abs(dir.y), abs(dir.x))
	for t in ts:
		if t == cur or t.is_ancestor_of(cur) or cur.is_ancestor_of(t):
			continue
		var b = t.get_global_rect()
		# distance along the direction, edge to edge, and how far off to the side
		var along = 0.0
		match dir:
			Vector2.DOWN: along = b.position.y - a.end.y
			Vector2.UP: along = a.position.y - b.end.y
			Vector2.RIGHT: along = b.position.x - a.end.x
			Vector2.LEFT: along = a.position.x - b.end.x
		var cb = b.get_center()
		if (cb - ca).dot(dir) <= 2.0:
			continue
		var off = abs((cb - ca).dot(side))
		if off > max(along, 0.0) * 3.0 + 140.0:
			continue          # far off to the side: not "in that direction"
		var sc = max(along, 0.0) + off * 2.2
		if sc < bs:
			bs = sc
			best = t
	if best != null:
		_go(best)
	elif dir.y != 0.0:
		_scroll(dir.y * 0.5)


func _cycle(step: int):
	var ts = _targets()
	if ts.is_empty():
		return
	var i = ts.find(cur)
	_go(ts[(i + step + ts.size()) % ts.size()] if i >= 0 else ts[0])


func _go(t: Control):
	cur = t
	if t == null:
		ring.visible = false
		return
	var p = t.get_parent()
	while p != null:
		if p is ScrollContainer:
			p.ensure_control_visible(t)
			break
		p = p.get_parent()
	UI.sfx("click", -24.0)
	_update_ring()


func _update_ring():
	if not pad or not _valid(cur):
		ring.visible = false
		return
	var r = cur.get_global_rect().grow(4)
	ring.visible = true
	ring.position = r.position
	ring.size = r.size
	ring.queue_redraw()


func _press():
	if not _valid(cur):
		_pick_first()
		return
	var t = cur
	if t is LineEdit or t is Slider:
		t.grab_focus()
		return
	# a real click at its centre, so the button's own code runs exactly as for a tap
	var c = get_viewport().get_final_transform() * t.get_global_rect().get_center()
	for down in [true, false]:
		var ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = c
		ev.global_position = c
		Input.parse_input_event(ev)
	# the screen may rebuild: find a new place for the highlight next frame
	_after_press.call_deferred()


func _after_press():
	await get_tree().process_frame
	if not _valid(cur) or not (cur in _targets()):
		_pick_first()


func _back():
	cur = null
	UI.main.back()
	_after_press.call_deferred()


func _next():
	if UI.main.has_method("press_next"):
		UI.main.press_next()
		cur = null
		_after_press.call_deferred()


func _tab(step: int):
	var m = UI.main
	if not G.active or m.get("dock_tabs") == null or m.dock_tabs.is_empty():
		return
	var keys = m.dock_tabs.keys()
	var now = m.menu_key if m.menu_key != "" else m._dock_key()
	var i = keys.find(now)
	m._dock_tap(keys[(i + step + keys.size()) % keys.size()])
	cur = null
	_after_press.call_deferred()


func _scroll(pages: float):
	var sc: ScrollContainer = null
	if _valid(cur):
		var p = cur.get_parent()
		while p != null and sc == null:
			if p is ScrollContainer:
				sc = p
			p = p.get_parent()
	if sc == null:
		sc = _biggest_scroll(_layer())
	if sc != null:
		sc.scroll_vertical += int(pages * sc.size.y)


func _biggest_scroll(n: Node) -> ScrollContainer:
	var best: ScrollContainer = null
	var stack = [n]
	while not stack.is_empty():
		var x = stack.pop_back()
		if x is CanvasItem and not x.visible:
			continue
		if x is ScrollContainer and (best == null or x.size.y * x.size.x > best.size.y * best.size.x):
			best = x
		stack.append_array(x.get_children())
	return best


class Ring extends Control:
	func _draw():
		var sb = StyleBoxFlat.new()
		sb.draw_center = false
		sb.set_border_width_all(3)
		sb.border_color = UI.GOLD
		sb.set_corner_radius_all(12)
		sb.anti_aliasing = true
		sb.shadow_color = Color(UI.GOLD, 0.35)
		sb.shadow_size = 6
		draw_style_box(sb, Rect2(Vector2.ZERO, size))


# ---------------------------------------------------------------- Steam

func _steam_init():
	if STEAM_APP_ID == 0 or not Engine.has_singleton("Steam"):
		return
	OS.set_environment("SteamAppId", str(STEAM_APP_ID))
	OS.set_environment("SteamGameId", str(STEAM_APP_ID))
	var s = Engine.get_singleton("Steam")
	var r = s.steamInitEx(true, STEAM_APP_ID)
	if typeof(r) == TYPE_DICTIONARY and int(r.get("status", 1)) != 0:
		push_warning("Steam did not start: %s" % str(r.get("verbal", "")))
		return
	steam = s
	# anything earned while Steam was off is sent now
	for k in G.settings.get("ach", []):
		steam.setAchievement(k)
	steam.storeStats()


func achieve(key: String):
	if not ACH.has(key):
		return
	var got: Array = G.settings.get("ach", [])
	if key in got:
		return
	got.append(key)
	G.settings["ach"] = got
	G.save_settings()
	if steam != null:
		steam.setAchievement(key)
		steam.storeStats()


func _check_achievements():
	if not G.active or G.s == null or not G.s.has("user"):
		return
	var s = G.s
	var u = s.user
	var wins = int(u.get("record", {}).get("w", 0))
	if wins >= 1: achieve("FIRST_WIN")
	if wins >= 100: achieve("HUNDRED_WINS")
	var t = u.get("trophies", []).size()
	if t >= 1: achieve("FIRST_TITLE")
	if t >= 5: achieve("FIVE_TITLES")
	if int(s.year) - int(s.get("start_year", s.year)) >= 10: achieve("TEN_SEASONS")
	var lgs = {}
	for cid in u.get("clubs", []):
		if s.clubs.size() > cid:
			lgs[s.clubs[cid].lg] = true
	if lgs.size() >= 3: achieve("GLOBETROTTER")
	var w = s.get("wcc", null)
	if w is Dictionary and w.get("done", false) and int(w.get("champion", -1)) == int(u.club) and u.club >= 0:
		achieve("WORLD_CHAMPS")
	if u.club >= 0 and s.clubs[u.club].get("fac", {}).get("stadium", 0) >= 5:
		achieve("FULL_HOUSE")
