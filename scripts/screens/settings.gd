extends "res://scripts/screens/screen.gd"

const MENU = preload("res://scripts/screens/menu.gd")
const PREFS = preload("res://scripts/prefs.gd")
# Settings: sound levels, the soundtrack, skins and a few game options. Opened from the title screen
# and from the in-game Options menu. Everything here is stored in G.settings, not in the career save.

var songs_box: VBoxContainer = null


func build():
	title = "Settings"
	subtitle = "Sound, colours and look"
	chrome = G.active
	if not G.active:
		var h = UI.hb(12)
		var b = UI.panel(Color(1, 1, 1, 0.07), 14, 12, 8)
		b.add_child(UI.icon("chevron-left", 28, UI.TEXT))
		UI.tap(b, func(): UI.main.back(), true)
		h.add_child(b)
		h.add_child(UI.lbl("SETTINGS", 32, UI.TEXT, "xbold"))
		body.add_child(UI.margin(h, 20, 10, 20, 6))
	var row = panes(12, 20)
	_audio(row)
	if not UI.songs().is_empty():
		_soundtrack(row)
	_look(row)
	_backups()
	if not UI.song_changed.is_connected(_fill_songs):
		UI.song_changed.connect(_fill_songs)


func _put(key: String, val):
	G.settings[key] = val
	G.save_settings()


func _head(v: Control, text: String):
	v.add_child(UI.caps(text, 16, UI.accent))


# ---------------------------------------------------------------- sound

func _vol(v: Control, label: String, key: String):
	var h = UI.hb(8)
	h.add_child(UI.lbl(label, 20, UI.TEXT, "semi"))
	h.add_child(UI.sp())
	var cur = int(G.settings.get(key, 70))
	var val = UI.lbl("Off" if cur <= 0 else "%d" % cur, 20, UI.MUTED if cur <= 0 else UI.GOLD, "disp")
	h.add_child(val)
	v.add_child(h)
	var sl = UI.slider(0, 100, cur, 5, func(x):
		G.settings[key] = int(x)
		val.text = "Off" if x <= 0 else "%d" % int(x)
		val.add_theme_color_override("font_color", UI.MUTED if x <= 0 else UI.GOLD)
		UI.apply_volumes()
		if key == "vol_music" and x > 0 and UI.now_playing() < 0:
			UI.music(true), true)
	sl.custom_minimum_size = Vector2(0, 40)
	sl.drag_ended.connect(func(_c):
		G.save_settings()
		if key == "vol_sfx":
			UI.sfx("open", -10.0))
	v.add_child(sl)


var left_v: VBoxContainer
var right_v: VBoxContainer


func _audio(row: Control):
	var pn = pane(300, 2)
	var v = pn[1]
	left_v = v
	row.add_child(pn[0])
	if not UI.songs().is_empty():
		_head(v, "Music")
		v.add_child(UI.seg(["On", "Off"], 0 if G.settings.get("music", true) else 1, func(i):
			_put("music", i == 0)
			UI.music(i == 0)
			refresh(), 20, 7))
		v.add_child(UI.sp(0, 2))
	_head(v, "Volume")
	if not UI.songs().is_empty():
		_vol(v, "Music", "vol_music")
	_vol(v, "Effects", "vol_sfx")
	_vol(v, "Match crowd", "vol_crowd")
	v.add_child(UI.sp(0, 4))
	_head(v, "Play order")
	var sh = 1 if G.settings.get("shuffle", true) else 0
	v.add_child(UI.seg(["In order", "Shuffle"], sh, func(i):
		_put("shuffle", i == 1)
		refresh(), 19, 5))
	v.add_child(UI.sp(0, 4))
	_head(v, "Autosave")
	var asv = 0 if G.settings.get("autosave", true) else 1
	v.add_child(UI.seg(["Every day", "Off"], asv, func(i):
		_put("autosave", i == 0)
		refresh(), 19, 5))
	if asv == 1:
		v.add_child(UI.lbl_fill("Saves when you choose, and every two weeks", 14, UI.DIM))
	v.add_child(UI.sp(0, 4))
	_head(v, "Intro film")
	var it = 0 if G.settings.get("intro", true) else 1
	v.add_child(UI.seg(["Play at start", "Straight to the logo"], it, func(i):
		_put("intro", i == 0)
		refresh(), 19, 5))


# ---------------------------------------------------------------- soundtrack

func _soundtrack(row: Control):
	var pn = pane(0, 2)
	var v = pn[1]
	row.add_child(pn[0])
	songs_box = UI.vb(4)
	v.add_child(songs_box)
	_fill_songs()
	v.add_child(UI.sp(0, 2))
	var h2 = UI.hb(12)
	v.add_child(h2)
	var c1 = UI.vb(4)
	c1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h2.add_child(c1)
	var c2 = UI.vb(4)
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h2.add_child(c2)
	_head(c1, "Match view")
	c1.add_child(UI.seg(["Watch", "Key moments", "Text"], int(G.settings.get("view", 1)), func(i):
		_put("view", i)
		refresh(), 17, 5))
	_head(c1, "3D detail")
	c1.add_child(UI.seg(["Full", "Light"], 1 if G.settings.get("lowgfx", false) else 0, func(i):
		_put("lowgfx", i == 1)
		refresh(), 17, 5))
	_head(c2, "Frame rate")
	c2.add_child(UI.seg(["Auto", "30", "60"], int(G.settings.get("fps", 0)), func(i):
		_put("fps", i)
		UI.apply_perf()
		refresh(), 17, 5))
	_head(c2, "Commentary voice")
	c2.add_child(UI.seg(["On", "Off"], 0 if G.settings.get("voice", true) else 1, func(i):
		_put("voice", i == 0)
		refresh(), 15, 6))
	_head(c2, "Battery saver")
	c2.add_child(UI.seg(["On", "Off"], 0 if G.settings.get("saver", true) else 1, func(i):
		_put("saver", i == 0)
		UI.apply_perf()
		refresh(), 17, 5))
	var errs = G.errlog.snapshot() if G.errlog != null else []
	var dg = UI.hb(8)
	dg.add_child(UI.caps("Diagnostics", 16, UI.accent))
	dg.add_child(UI.lbl_fill("%d fps  ·  %s" % [Engine.get_frames_per_second(), "no errors logged" if errs.is_empty() else "%d errors logged" % G.errlog.total], 17, UI.MUTED if errs.is_empty() else UI.AMBER))
	if not errs.is_empty():
		var b = UI.chip("VIEW", UI.CARD2, UI.TEXT, 16, 64)
		UI.tap(b, _show_errors, true)
		dg.add_child(b)
	# diagnostics sit in the left pane, which has room, so the middle pane needs no scroll
	left_v.add_child(UI.sp(0, 6))
	left_v.add_child(dg)



func _fill_songs():
	if songs_box == null or not is_instance_valid(songs_box):
		return
	for c in songs_box.get_children():
		songs_box.remove_child(c)
		c.queue_free()
	var tr = UI.songs()
	var now = UI.now_playing()
	var h = UI.hb(8)
	h.add_child(UI.caps("Soundtrack", 16, UI.accent))
	h.add_child(UI.sp())
	h.add_child(UI.caps("Tap a song to play it  ·  tick = in rotation", 14, UI.DIM))
	songs_box.add_child(h)
	if tr.is_empty():
		songs_box.add_child(UI.wrap("No music is installed in this build.", 20, UI.MUTED))
		return
	for i in tr.size():
		var sg = tr[i]
		var on = UI.song_on(sg.id)
		var playing = i == now
		var r = UI.panel(Color(UI.accent, 0.16) if playing else Color(1, 1, 1, 0.035), 10, 10, 5, Color(UI.accent, 0.55) if playing else Color(0, 0, 0, 0))
		var rh = UI.hb(10)
		rh.add_child(UI.icon("pause" if playing else "play", 20, UI.accent if playing else UI.MUTED))
		var nm = UI.lbl_fill(sg.title, 21, UI.TEXT if on or playing else UI.DIM, "semi")
		rh.add_child(nm)
		if playing:
			rh.add_child(UI.caps("Playing", 14, UI.accent))
		rh.add_child(UI.lbl(sg.len, 18, UI.MUTED, "cond"))
		var tk = UI.panel(Color(UI.GREEN, 0.16) if on else Color(1, 1, 1, 0.05), 8, 8, 4)
		tk.add_child(UI.icon("check" if on else "x", 18, UI.GREEN if on else UI.DIM))
		var id = sg.id
		UI.tap(tk, func(): _toggle_song(id), true)
		rh.add_child(tk)
		r.add_child(rh)
		var idx = i
		UI.tap(r, func():
			if idx == UI.now_playing():
				_put("vol_music", G.settings.get("vol_music", 70))
				UI.music_pl.stop()
				UI.song_changed.emit()
			else:
				UI.music_play(idx))
		songs_box.add_child(r)


func _toggle_song(id: String):
	var off: Array = G.settings.get("songs_off", []).duplicate()
	if id in off:
		off.erase(id)
	else:
		if off.size() >= UI.songs().size() - 1:
			UI.toast("Keep at least one song in the rotation", UI.AMBER)
			return
		off.append(id)
	_put("songs_off", off)
	_fill_songs()


# ---------------------------------------------------------------- look and game

func _look(row: Control):
	var pn = pane(330, 2)
	var v = pn[1]
	right_v = v
	row.add_child(pn[0])
	_head(v, "Theme")
	var cur = UI.skin().id
	v.add_child(UI.seg(["Dark", "Light"], 0 if not UI.skin().get("light", false) else 1, func(i):
		_put("skin", "night" if i == 0 else "scorebook")
		UI.main.reskin(), 20, 7))
	v.add_child(UI.sp(0, 2))
	_head(v, "Text size")
	v.add_child(UI.seg(UI.TEXT_SIZES.map(func(x): return x[0]), int(G.settings.get("text", 0)), func(i):
		_put("text", i)
		UI.main.reskin(), 20, 7))
	v.add_child(UI.sp(0, 2))
	if PC.pc:
		_pc(v)
	_head(v, "More looks")
	for k in UI.SKINS:
		var on = k.id == cur
		var r = UI.panel(Color(UI.accent, 0.16) if on else Color(1, 1, 1, 0.035), 10, 10, 5, Color(UI.accent, 0.55) if on else Color(0, 0, 0, 0))
		var h = UI.hb(8)
		for col in [k.bg, k.card2, k.brand]:
			var dot = UI.panel(Color(col), 6, 0, 0, Color(1, 1, 1, 0.18))
			dot.custom_minimum_size = Vector2(18, 18)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(dot)
		h.add_child(UI.lbl(k.name, 20, UI.TEXT, "semi"))
		h.add_child(UI.lbl_fill(k.sub, 16, UI.MUTED))
		if on:
			h.add_child(UI.icon("check", 18, UI.accent))
		r.add_child(h)
		var id = k.id
		UI.tap(r, func():
			_put("skin", id)
			UI.main.reskin())
		v.add_child(r)
	v.add_child(UI.sp(0, 2))
	_head(v, "Accent colour")
	v.add_child(UI.seg(["From skin", "My club's"], 1 if G.settings.get("club_accent", true) else 0, func(i):
		_put("club_accent", i == 1)
		UI.main.reskin(), 19, 5))
	v.add_child(UI.sp(0, 2))
	_head(v, "Language and currency")
	var lr = UI.hb(8)
	var lb = UI.btn("%s" % UI.lang_name(), func(): PREFS.lang_sheet(), "secondary", "globe", 52)
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(lb)
	var cb = UI.btn("%s  %s" % [G.cur_code(), G.money(1500000)], func(): PREFS.cur_sheet(), "secondary", "banknote", 52)
	cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lr.add_child(cb)
	v.add_child(lr)
	v.add_child(UI.sp(0, 2))
	v.add_child(UI.btn("Extras", func(): UI.main.open("extras"), "secondary", "shopping-cart", 52))
	v.add_child(UI.sp(0, 2))
	_head(v, "Match speed")
	v.add_child(UI.seg(["Slow", "Normal", "Fast"], int(G.settings.get("mspeed", 1)), func(i):
		_put("mspeed", i)
		refresh(), 19, 5))
	v.add_child(UI.sp(0, 2))
	_head(v, "Tips")
	var tb = UI.btn("Show the tips again", func():
		_put("tips_seen", [])
		UI.toast("Tips will show again on each screen", UI.GREEN), "ghost", "", 42)
	v.add_child(tb)


func _pc(v: Control):
	# PC only: window mode, how much the screen holds, and the keys
	_head(v, "Window")
	v.add_child(UI.seg(["Full screen", "Window"], 0 if PC.full() else 1, func(i):
		PC.set_full(i == 0)
		refresh(), 20, 7))
	v.add_child(UI.sp(0, 2))
	_head(v, "Screen size")
	v.add_child(UI.seg(PC.UI_SIZES.map(func(x): return x[0]), PC.ui_size(), func(i):
		PC.set_ui_size(i), 20, 7))
	v.add_child(UI.sp(0, 2))
	v.add_child(UI.btn("Keys and controller", func(): _keys(), "secondary", "layout-grid", 48))
	v.add_child(UI.sp(0, 2))


func _keys():
	UI.sheet("Keys and controller", func(v):
		for r in [["Esc", "Back"], ["Space or Enter", "NEXT (the gold button)"], ["Arrows or Tab", "Move the highlight"],
				["Enter", "Press the highlighted button"], ["Page Up / Down", "Scroll"], ["F11 or Alt+Enter", "Full screen or window"],
				["Controller", "D-pad or left stick moves, A presses, B goes back"], ["", "Start = NEXT, LB / RB = menu tabs, right stick scrolls"]]:
			var h = UI.hb(12)
			var k = UI.lbl(r[0], 18, UI.accent, "xbold")
			k.custom_minimum_size = Vector2(190, 0)
			h.add_child(k)
			h.add_child(UI.lbl_fill(r[1], 18, UI.TEXT))
			v.add_child(h))


func _show_errors():
	UI.sheet("Error log", func(v):
		var errs = G.errlog.snapshot()
		errs.reverse()
		for k in min(12, errs.size()):
			v.add_child(UI.wrap(errs[k], 15, UI.MUTED))
		v.add_child(UI.wrap("The full list is saved on the phone as errors.log in the game's data folder.", 15, UI.DIM))
		v.add_child(UI.btn("Clear the log", func():
			G.errlog.clear()
			UI.close_sheet()
			refresh(), "ghost", "", 56)))
	G.errlog.save()


func _backups():
	if right_v == null or not (G.active and G.s != null):
		return
	right_v.add_child(UI.sp(0, 4))
	_head(right_v, "Save backups")
	var bl = G.backups(G.slot)
	right_v.add_child(UI.lbl_fill("%d kept · newest %s" % [bl.size(), bl[0].meta.get("date", "-") if bl.size() > 0 else "none yet"], 16, UI.MUTED))
	var bh = UI.hb(8)
	var b1 = UI.btn("Back up now", func():
		G.save_game()
		if G.backup():
			UI.toast("Backup made", UI.GREEN)
		refresh(), "secondary", "save", 42)
	b1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(b1)
	var b2 = UI.btn("Restore", func(): MENU.backups_sheet(G.slot), "ghost", "", 42)
	b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bh.add_child(b2)
	right_v.add_child(bh)
