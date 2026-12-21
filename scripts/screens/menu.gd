extends "res://scripts/screens/screen.gd"
# Title screen: the night-stadium painting, continue / new / load.

const TITLE_BG = preload("res://assets/title_bg.jpg")
const LOGO = preload("res://assets/logo.png")
const PREFS = preload("res://scripts/prefs.gd")

var art: TextureRect
var full_bg := []      # the painting and its wash, drawn edge to edge behind the safe-area margins
var song_box: VBoxContainer = null


func build():
	chrome = false
	for n in full_bg:
		if is_instance_valid(n): n.queue_free()
	full_bg = []
	var holder = Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.clip_contents = true
	body.add_child(holder)
	# the night-stadium painting fills the screen; a dark wash on the left keeps the menu readable
	var bg = TextureRect.new()
	bg.texture = TITLE_BG
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.main.bg_layer.add_child(bg)
	var wash = TextureRect.new()
	var gt = GradientTexture2D.new()
	var gd = Gradient.new()
	gd.offsets = PackedFloat32Array([0.0, 0.38, 0.62])
	gd.colors = PackedColorArray([Color(0.02, 0.03, 0.07, 0.92), Color(0.02, 0.03, 0.07, 0.72), Color(0.02, 0.03, 0.07, 0.0)])
	gt.gradient = gd
	gt.width = 256
	gt.height = 4
	wash.texture = gt
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.stretch_mode = TextureRect.STRETCH_SCALE
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.main.bg_layer.add_child(wash)
	full_bg = [bg, wash]
	tree_exiting.connect(func():
		for n in full_bg:
			if is_instance_valid(n): n.queue_free())
	# left column
	var v = UI.vb(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 56
	v.offset_right = 56 + 520
	v.offset_top = 8
	v.offset_bottom = 0
	holder.add_child(v)
	# the logo (Grok art, 2026-12-21), cut out of its background: assets/logo.png
	var lg = TextureRect.new()
	lg.texture = LOGO
	lg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	lg.custom_minimum_size = Vector2(0, 190)
	lg.size_flags_horizontal = Control.SIZE_FILL
	v.add_child(lg)
	var tg = UI.caps("T20 franchise manager", 22, Color(0.85, 0.87, 0.92))
	v.add_child(tg)
	v.add_child(UI.sp())
	var newest = -1
	var newest_t = 0
	for i in 3:
		if G.has_save(i):
			var mt = FileAccess.get_modified_time(G.save_path(i))
			if newest < 0 or mt > newest_t:
				newest = i
				newest_t = mt
	if newest >= 0:
		var meta = G.save_meta(newest)
		var cp = UI.panel(UI.GOLD, 18, 18, 10)
		var h = UI.hb(14)
		h.add_child(UI.badge({"c1": meta.c1, "c2": meta.c2, "short": meta.short, "id": meta.cid, "name": meta.club}, 56))
		var cv = UI.vb(-4)
		cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cv.add_child(UI.lbl("CONTINUE", 32, Color("0a0e17"), "xbold"))
		cv.add_child(UI.lbl_fill("%s · %s · %s" % [meta.club, meta.manager, meta.date], 18, Color(0.04, 0.05, 0.09, 0.75), "semi"))
		h.add_child(cv)
		h.add_child(UI.icon("play", 30, Color("0a0e17")))
		cp.add_child(h)
		var idx = newest
		UI.tap(cp, func(): _continue(idx), true)
		v.add_child(cp)
		v.add_child(UI.sp(0, 10))
	v.add_child(_item("New Career", "plus", "Take charge of a T20 franchise", _new))
	if newest >= 0:
		v.add_child(UI.sp(0, 10))
		v.add_child(_item("Load Career", "save", "Three save slots", _load))
	v.add_child(UI.sp(0, 10))
	v.add_child(_item("Settings", "settings", "Sound, colours, skins", func(): UI.main.open("settings")))
	v.add_child(UI.sp(0, 6))
	v.add_child(UI.lbl("v%s · test build" % ProjectSettings.get_setting("application/config/version", ""), 16, UI.DIM))
	_side(holder)
	if not G.settings.has("lang"):
		_first_launch.call_deferred()


func _side(holder: Control):
	# right side: the language button (so everyone sees the game speaks more than English), Extras and How to play
	var lc = UI.panel(Color(0.02, 0.03, 0.07, 0.78), 22, 16, 8, Color(1, 1, 1, 0.18))
	lc.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	lc.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	lc.offset_right = -28
	lc.offset_top = 22
	var lh = UI.hb(8)
	lh.add_child(UI.icon("globe", 24, Color.WHITE))
	var ln = Label.new()
	ln.text = UI.lang_name()
	ln.add_theme_font_override("font", UI.fonts["semi"])
	ln.add_theme_font_size_override("font_size", 22)
	ln.add_theme_color_override("font_color", Color.WHITE)
	lh.add_child(ln)
	lh.add_child(UI.lbl("·  " + G.cur_code(), 18, Color(1, 1, 1, 0.7), "semi"))
	lc.add_child(lh)
	UI.tap(lc, func(): PREFS.lang_sheet(func(): refresh()), true)
	holder.add_child(lc)
	var col = UI.vb(10)
	col.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN
	col.offset_right = -28
	col.offset_bottom = -18
	col.custom_minimum_size = Vector2(400, 0)
	holder.add_child(col)
	_soundtrack(col)
	col.add_child(_item("Extras", "shopping-cart", "Editor, Wheeler Dealer, looks", func(): UI.main.open("extras")))
	col.add_child(_item("How to play", "book-open", "The game in two minutes", func(): UI.main.open("howto")))


func _first_launch():
	# the very first start: pick a language, then a currency
	G.settings["lang"] = UI.lang
	G.save_settings()
	PREFS.lang_sheet(func():
		PREFS.cur_sheet(func(): refresh()))


func _soundtrack(col: Control):
	# the music picker (Football Dynasty style): what is playing, mute, previous / pause / next, tap any song to play it
	if UI.songs().is_empty():
		return
	var p = UI.panel(Color(0.03, 0.02, 0.07, 0.82), 16, 14, 10, Color(1, 1, 1, 0.12))
	p.size_flags_vertical = Control.SIZE_SHRINK_END
	col.add_child(p)
	song_box = UI.vb(3)
	p.add_child(song_box)
	_fill_songs()
	if not UI.song_changed.is_connected(_fill_songs):
		UI.song_changed.connect(_fill_songs)


func _fill_songs():
	if song_box == null or not is_instance_valid(song_box):
		return
	for c in song_box.get_children():
		song_box.remove_child(c)
		c.queue_free()
	var tr = UI.songs()
	var now = UI.now_playing()
	var muted = not G.settings.get("music", true)
	var h = UI.hb(6)
	var tv = UI.vb(-4)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UI.caps("Music", 15, UI.GOLD))
	tv.add_child(UI.lbl_fill("Muted" if muted else "Paused", 22, UI.TEXT, "disp") if (muted or now < 0) else UI.song_lbl(tr[now].title, 22, UI.TEXT, "disp"))
	h.add_child(tv)
	var btns = [["volume-x" if muted else "volume-2", _mute]]
	if not muted:
		btns += [["chevron-left", func(): UI.music_step(-1)], ["pause" if now >= 0 else "play", _play_pause], ["chevron-right", func(): UI.music_step(1)]]
	for it in btns:
		var b = UI.panel(Color(UI.RED, 0.25) if it[0] == "volume-x" else Color(1, 1, 1, 0.08), 10, 9, 7)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.add_child(UI.icon(it[0], 22, UI.TEXT))
		UI.tap(b, it[1], true)
		h.add_child(b)
	song_box.add_child(h)
	if muted:
		return
	# two columns of songs keep the picker short on a phone
	var g = GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 4)
	g.add_theme_constant_override("v_separation", 2)
	for i in tr.size():
		var playing = i == now
		var r = UI.panel(Color(UI.accent, 0.22) if playing else Color(0, 0, 0, 0), 8, 8, 3)
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rh = UI.hb(6)
		rh.add_child(UI.lbl("%d" % (i + 1), 15, UI.accent if playing else UI.DIM, "disp"))
		var tl = UI.song_lbl(tr[i].title, 16, UI.TEXT if playing else (UI.MUTED if UI.song_on(tr[i].id) else UI.DIM), "semi" if playing else "body")
		UI.fit(tl, 0.7)
		rh.add_child(tl)
		r.add_child(rh)
		var idx = i
		UI.tap(r, func(): UI.music_play(idx), true)
		g.add_child(r)
	song_box.add_child(g)


func _mute():
	# the same switch as Settings > Music
	var on = not G.settings.get("music", true)
	G.settings["music"] = on
	G.save_settings()
	UI.music(on)
	if on and UI.now_playing() < 0:
		UI.music_play(UI.music_i)
	UI.song_changed.emit()


func _play_pause():
	if UI.now_playing() >= 0:
		UI.music_pl.stop()
		UI.song_changed.emit()
	else:
		UI.music_play(UI.music_i)


func _item(text: String, icon_name: String, sub: String, cb: Callable) -> Control:
	# menu cards sit on the night painting in every skin, so they keep dark glass with light text
	var p = UI.panel(Color(0.03, 0.04, 0.09, 0.78), 18, 18, 10, Color(1, 1, 1, 0.14))
	var h = UI.hb(14)
	h.add_child(UI.icon(icon_name, 30, UI.GOLD))
	var cv = UI.vb(-4)
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(UI.lbl(UI.t(text).to_upper(), 28, Color("f4f1ea"), "disp"))
	cv.add_child(UI.lbl(sub, 17, Color(0.78, 0.8, 0.86)))
	h.add_child(cv)
	h.add_child(UI.icon("chevron-right", 24, UI.DIM))
	p.add_child(h)
	UI.tap(p, cb, true)
	return p


func _new():
	for i in 3:
		if not G.has_save(i):
			UI.main.open("new_career", {"slot": i})
			return
	var build_sheet = func(v):
		v.add_child(UI.wrap("All three slots are in use. Pick one to replace.", 21, UI.MUTED))
		for i in 3:
			var meta = G.save_meta(i)
			var idx = i
			v.add_child(_slot_row(i, meta, func():
				UI.close_sheet()
				UI.main.open("new_career", {"slot": idx}), false))
	UI.sheet("New career", build_sheet)


func _load():
	var build_sheet = func(v):
		for i in 3:
			if not G.has_save(i):
				continue
			var idx = i
			v.add_child(_slot_row(i, G.save_meta(i), func():
				UI.close_sheet()
				_continue(idx), true))
	UI.sheet("Load career", build_sheet)


func _slot_row(i: int, meta: Dictionary, cb: Callable, can_delete: bool) -> Control:
	var c = UI.panel(UI.CARD, 16, 16, 10, UI.LINE)
	var h = UI.hb(14)
	h.add_child(UI.badge({"c1": meta.c1, "c2": meta.c2, "short": meta.short, "id": meta.cid, "name": meta.club}, 52))
	var cv = UI.vb(-3)
	cv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cv.add_child(UI.caps("Career %d" % (i + 1), 17, UI.GOLD))
	cv.add_child(UI.lbl_fill(meta.club, 26, UI.TEXT, "disp"))
	cv.add_child(UI.lbl_fill("%s · %s" % [meta.manager, meta.date], 18, UI.MUTED))
	h.add_child(cv)
	if G.backups(i).size() > 0:
		var bk = UI.chip("BACKUPS", Color(1, 1, 1, 0.06), UI.TEXT, 15)
		UI.tap(bk, func(): backups_sheet(i), true)
		h.add_child(bk)
	if can_delete:
		var del = UI.panel(Color(1, 1, 1, 0.06), 12, 10, 10)
		del.add_child(UI.icon("x", 22, UI.MUTED))
		UI.tap(del, func(): UI.confirm("Delete career %d?" % (i + 1), "This permanently deletes the save for %s." % meta.club, "Delete save", func():
			G.delete_save(i)
			refresh(), true), true)
		h.add_child(del)
	c.add_child(h)
	UI.tap(c, cb)
	return c


func _continue(i: int):
	if G.load_game(i):
		UI.main.root("home")
	elif G.load_err == "old":
		UI.confirm("Older test build", "This career was started in an earlier test build and can't be loaded in this one. Delete it and start a new career?", "Delete it", func():
			G.delete_save(i)
			refresh(), true)
	elif G.backups(i).size() > 0:
		UI.toast("That save could not be read. Pick a backup to restore.", UI.RED)
		backups_sheet(i)
	else:
		UI.toast("Could not load the save file", UI.RED)


static func backups_sheet(i: int, after := Callable()):
	# the weekly backups of one career: tap one to put it back as the career's save
	var build = func(v):
		v.add_child(UI.wrap("A copy is made every week of game time; the newest %d are kept. Restoring replaces the career's current save." % G.BK_KEEP, 16, UI.MUTED))
		for b in G.backups(i):
			var md = b.meta
			var r = UI.panel(UI.CARD, 12, 14, 8, UI.LINE)
			var h = UI.hb(10)
			h.add_child(UI.icon("save", 22, UI.accent))
			var tv = UI.vb(-3)
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tv.add_child(UI.lbl_fill("%s · %s" % [md.get("date", "Day %d" % b.day), md.get("club", "")], 19, UI.TEXT, "semi"))
			tv.add_child(UI.lbl_fill("%s · saved %s" % [md.get("season", ""), str(md.get("made", "")).replace("T", " ").substr(0, 16)], 15, UI.DIM))
			h.add_child(tv)
			h.add_child(UI.chip("RESTORE", UI.accent, UI.on_color(UI.accent), 15))
			r.add_child(h)
			var base = b.base
			UI.tap(r, func(): UI.confirm("Restore this backup?", "Career %d goes back to %s. Anything played since is lost." % [i + 1, md.get("date", "")], "Restore", func():
				if G.restore(base, i) and G.load_game(i):
					UI.toast("Backup restored", UI.GREEN)
					UI.main.root("home")
				else:
					UI.toast("That backup could not be restored", UI.RED), true))
			v.add_child(r)
	UI.sheet("Backups · career %d" % (i + 1), build)


func _process(_d):
	# the painting shows only while the title screen itself is showing
	var on = is_visible_in_tree()
	for n in full_bg:
		if is_instance_valid(n) and n.visible != on:
			n.visible = on
