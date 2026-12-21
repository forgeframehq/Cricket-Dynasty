extends Node
# Design system: colours, fonts and widget factories shared by every screen.

const BADGE = preload("res://scripts/widgets/badge.gd")
const BAR = preload("res://scripts/widgets/bar.gd")
const FLAG = preload("res://scripts/widgets/flag.gd")

# The default look is "Scorebook": a clean light ledger. Warm off-white page, white cards with fine rules, navy
# ink, the franchise colour as the accent, ball red for the NEXT button, coloured index tabs down the right edge.
# Settings also offers dark skins (Match Night and others). A skin sets these colours; "light" flips the
# meaning of the translucent white panels the screens use (see tone()).
var BG: Color = Color("f6f3ec")
var BG2: Color = Color("fbf9f4")
var CARD: Color = Color("ffffff")
var CARD2: Color = Color("f1ede3")
var BRAND: Color = Color("1d2a3a")
var MUTED: Color = Color("6b7280")
var DIM: Color = Color("a3a7ae")
var RAIL: Color = Color("2a2f38")
var TOPC: Color = Color("f6f3ec")
var TEXT: Color = Color("1d2a3a")
var LINE: Color = Color(0.11, 0.16, 0.23, 0.12)
var GOLD: Color = Color("b7791f")
var GREEN: Color = Color("2f7d4a")
var RED: Color = Color("c8272d")
var AMBER: Color = Color("c27c0e")
var BLUE: Color = Color("2563eb")
var BALL: Color = Color("c8272d")
var light := true
var slant := false
const SKINS = [
	{"id": "night", "name": "Dark", "sub": "Deep navy, club colours", "bg": "0b1120", "bg2": "0f172a", "card": "141d31", "card2": "1c2740", "brand": "e2b64a", "muted": "94a3b8", "dim": "5b6b82", "rail": "080d19", "top": "0f172a"},
	{"id": "scorebook", "name": "Scorebook", "sub": "Clean light ledger", "light": true, "bg": "f6f3ec", "bg2": "fbf9f4", "card": "ffffff", "card2": "f1ede3", "brand": "1d2a3a", "muted": "6b7280", "dim": "a3a7ae", "rail": "2a2f38", "top": "f6f3ec", "well": "ece7dc"},
	{"id": "ice", "name": "Ice", "sub": "Cool white, navy", "light": true, "bg": "eef2f7", "bg2": "f6f8fb", "card": "ffffff", "card2": "e3e9f1", "brand": "16325c", "muted": "5f6b7c", "dim": "a0a9b6", "rail": "1e2a3d", "top": "eef2f7", "well": "e1e7ef"},
	{"id": "sand", "name": "Sand", "sub": "Warm beige, brown", "light": true, "bg": "f1e9dc", "bg2": "f7f1e7", "card": "fffdf8", "card2": "e8dcc8", "brand": "4a3321", "muted": "77685a", "dim": "b0a492", "rail": "3a2a1c", "top": "f1e9dc", "well": "e6dac6"},
	{"id": "mint", "name": "Pitch", "sub": "Pale green, deep green", "light": true, "bg": "edf4ee", "bg2": "f5f9f5", "card": "ffffff", "card2": "dfeae0", "brand": "1f4d2c", "muted": "5c6e61", "dim": "9fb0a3", "rail": "1b3524", "top": "edf4ee", "well": "dde9de"},
	{"id": "matchnight", "name": "Match Night", "sub": "Dark broadcast, gold", "slant": true, "bg": "07130e", "bg2": "0b1a14", "card": "10211a", "card2": "183128", "brand": "ffc83d", "muted": "93a7a0", "dim": "5a6f67", "rail": "050c09", "top": "0c2219"},
	{"id": "floodlights", "name": "Floodlights", "sub": "Night navy, electric blue", "bg": "060b18", "bg2": "0a1124", "card": "101a33", "card2": "182647", "brand": "38bdf8", "muted": "8b9bbd", "dim": "56658a", "rail": "070d1d", "top": "0e1a36"},
	{"id": "graphite", "name": "Graphite", "sub": "Black, gold", "bg": "0b0b0d", "bg2": "121215", "card": "1a1a1f", "card2": "26262d", "brand": "e9c46a", "muted": "9a9aa6", "dim": "66666f", "rail": "0d0d10", "top": "1c1c22"},
]
const SLANT = 14.0     # how far panels lean on the slanted (Match Night) skin, in pixels
const LINE_COL = [Color("f6ad3c"), Color("4da3ff"), Color("2ee59d"), Color("ff6b81")]
# index tab colours down the right edge (Scorebook)
const TAB_COLS = {"home": "f6c5c0", "squad": "c9e2c3", "auction": "ffe08a", "season": "bfd8f2", "club": "f7d3a8", "you": "e2cdf0"}


func tone(c: Color) -> Color:
	# the screens were drawn for a dark page: a faint white panel means "a card", a faint black one "a well".
	# On a light skin a faint white becomes a white card and a faint black a soft grey.
	if not light:
		return c
	if c.a <= 0.0:
		return c
	if c.r > 0.97 and c.g > 0.97 and c.b > 0.97 and c.a < 0.3:
		return Color(1, 1, 1, 1) if c.a >= 0.035 else Color(TEXT, 0.03)
	if c.r < 0.03 and c.g < 0.03 and c.b < 0.03 and c.a < 0.9:
		return Color(skin().get("well", "ece7dc"))
	return c


func fg(c: Color) -> Color:
	# text colours written for a dark page (white-ish) read as ink on a light one
	if light and c.get_luminance() > 0.9 and c.a > 0.5:
		return Color(TEXT, c.a)
	return c


var accent: Color = Color("1d2a3a")
var fonts: Dictionary = {}
var base_fonts: Dictionary = {}
var icon_src: Dictionary = {}
var icon_cache: Dictionary = {}
var main = null
var players: Dictionary = {}


func _ready():
	fonts = {
		"body": load("res://assets/fonts/Barlow-Medium.ttf"),
		"semi": load("res://assets/fonts/Barlow-SemiBold.ttf"),
		"bold": load("res://assets/fonts/Barlow-Bold.ttf"),
		"cond": load("res://assets/fonts/BarlowCondensed-SemiBold.ttf"),
		"disp": load("res://assets/fonts/BarlowCondensed-Bold.ttf"),
		"xbold": load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf"),
	}
	# Indian, Pakistani, Bangladeshi and Sri Lankan scripts: the Noto font of the chosen language goes behind every
	# Barlow face (set_lang). Only that one: the tall scripts raise the line height of every label they sit behind.
	base_fonts = fonts.duplicate()
	var f = FileAccess.open("res://data/icons.json", FileAccess.READ)
	if f != null:
		icon_src = JSON.parse_string(f.get_as_text())
		f.close()


signal song_changed

# The soundtrack (Sudhi's Suno songs, paid plan; OGG ~64 kbps). Each entry is [file in assets/music, title, length, language].
const SONGS = [
	["koi_nahi_aayega", "कोई नहीं आएगा", "3:28", "Hindi"],
	["rong_dour", "রং দৌড়", "3:06", "Bengali"],
	["raat_hamari_hai", "رات ہماری ہے", "3:02", "Urdu"],
	["no_saints", "No Saints", "4:52", ""],
	["golden_hour", "Golden Hour", "4:37", ""],
	["fever_dream", "Fever Dream", "4:22", ""],
	["hands_up_tonight", "Hands Up Tonight", "4:04", ""],
	["we_own_the_night", "We Own the Night", "4:40", ""],
]
var music_pl: AudioStreamPlayer = null
var music_i := 0
var song_cache: Array = []
var song_cached := false


func skin() -> Dictionary:
	var id = G.settings.get("skin", "night")
	for k in SKINS:
		if k.id == id:
			return k
	return SKINS[0]


func apply_skin():
	var k = skin()
	BG = Color(k.bg)
	BG2 = Color(k.bg2)
	CARD = Color(k.card)
	CARD2 = Color(k.card2)
	BRAND = Color(k.brand)
	MUTED = Color(k.muted)
	DIM = Color(k.dim)
	RAIL = Color(k.rail)
	TOPC = Color(k.get("top", k.bg2))
	light = k.get("light", false)
	slant = k.get("slant", false)
	if light:
		TEXT = Color("1d2a3a"); LINE = Color(0.11, 0.16, 0.23, 0.12)
		GOLD = Color("b7791f"); GREEN = Color("2f7d4a"); RED = Color("c8272d"); AMBER = Color("c27c0e"); BLUE = Color("2563eb"); BALL = Color("c8272d")
	else:
		TEXT = Color("f3f6fb"); LINE = Color(1, 1, 1, 0.07)
		GOLD = Color("ffc83d"); GREEN = Color("2ee59d"); RED = Color("ff5c72"); AMBER = Color("f6ad3c"); BLUE = Color("4da3ff"); BALL = Color("e5383b")
	# the broadcast skin leans its condensed faces forward
	fonts = base_fonts.duplicate()
	if slant:
		for f in ["cond", "disp", "xbold"]:
			var fv = FontVariation.new()
			fv.base_font = base_fonts[f]
			fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(-0.2, 1), Vector2.ZERO)
			fonts[f] = fv
	apply_accent()


func apply_accent():
	# the accent is the skin's colour, or the club's own colour when that option is on
	accent = BRAND
	if G.settings.get("club_accent", true) and G.active and G.s.has("user"):
		var c = G.uc()
		if c is Dictionary and c.has("c1"):
			accent = team_col(c)


func team_col(c: Dictionary) -> Color:
	# a franchise colour bright enough to fill a tab or a bar on the dark background
	var col = Color(c.c1)
	if col.get_luminance() < 0.16 and c.has("c2") and Color(c.c2).get_luminance() > col.get_luminance():
		col = Color(c.c2)
	if light:
		if col.get_luminance() > 0.55:
			col = col.darkened(0.35)
		return col
	if col.get_luminance() < 0.22:
		col = col.lightened(0.4)
	if col.get_luminance() > 0.85:
		col = col.darkened(0.15)
	return col


var in3d := 0        # how many 3D views are on screen


func apply_perf():
	# Frame rate and idle behaviour, to keep the phone cool. "fps": 0 automatic (60 on menus, 30 while a 3D
	# view is showing), 1 always 30, 2 always 60. Battery saver lets the screen idle when nothing is moving.
	var mode = int(G.settings.get("fps", 0))
	Engine.max_fps = 30 if (mode == 1 or (mode == 0 and in3d > 0)) else 60
	OS.low_processor_usage_mode = bool(G.settings.get("saver", true)) and in3d == 0


func enter3d(on: bool):
	in3d = max(0, in3d + (1 if on else -1))
	apply_perf()


func vol_db(key: String, full_db: float) -> float:
	# sliders run 0-100; the default of 70 sits about 3 dB under full
	var v = float(G.settings.get(key, 70))
	if v <= 0.0:
		return -80.0
	return full_db + linear_to_db(v / 100.0)


func songs() -> Array:
	# every track shipped with the game: the named soundtrack, then any extra track_N.mp3 files
	if song_cached:
		return song_cache
	song_cached = true
	for sg in SONGS:
		var path = "res://assets/music/%s.ogg" % sg[0]
		if ResourceLoader.exists(path):
			song_cache.append({"id": sg[0], "title": sg[1], "len": sg[2], "lang": sg[3], "path": path})
	for i in range(1, 13):
		var p2 = "res://assets/music/track_%d.ogg" % i
		if ResourceLoader.exists(p2):
			song_cache.append({"id": "track_%d" % i, "title": "Track %d" % i, "len": "", "path": p2})
	return song_cache


var _song_fonts := {}


func song_font(kind := "semi") -> Font:
	# song titles keep their own script (Sudhi 2026-12-21: regional songs in their native language). Only these
	# labels get the Devanagari/Bengali/Arabic fallbacks, so the rest of the UI keeps its line heights.
	if _song_fonts.has(kind):
		return _song_fonts[kind]
	var fv = FontVariation.new()
	fv.base_font = fonts[kind]
	var fb = []
	for nm in ["NotoSansDevanagari", "NotoSansBengali", "NotoNaskhArabic"]:
		var path = "res://assets/fonts/noto/%s.ttf" % nm
		if ResourceLoader.exists(path):
			fb.append(load(path))
	fv.fallbacks = fb
	_song_fonts[kind] = fv
	return fv


func song_lbl(text: String, size := 18, color := TEXT, kind := "semi") -> Label:
	# a song title in its own script, shrinking to fit its row like lbl_fill
	var l = Label.new()
	l.text = text
	l.add_theme_font_override("font", song_font(kind))
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return fit(l)


func song_on(id: String) -> bool:
	return not (id in G.settings.get("songs_off", []))


func music_tracks() -> Array:
	return songs()


func music_on() -> bool:
	return G.settings.get("music", true) and float(G.settings.get("vol_music", 70)) > 0.0


func now_playing() -> int:
	# index into songs() of the track playing, or -1
	if music_pl == null or not music_pl.playing or songs().is_empty():
		return -1
	return music_i % songs().size()


func _music_pl() -> AudioStreamPlayer:
	if music_pl == null:
		music_pl = AudioStreamPlayer.new()
		add_child(music_pl)
		music_pl.finished.connect(func(): music_step(1))
	return music_pl


var music_tw: Tween = null
var ducked := false


func _fade_to(db: float, t: float, then := Callable()):
	# glide the music volume; used for every start, stop and the match duck
	if music_pl == null:
		return
	if music_tw != null and music_tw.is_valid():
		music_tw.kill()
	music_tw = create_tween()
	music_tw.tween_property(music_pl, "volume_db", db, t)
	if then.is_valid():
		music_tw.tween_callback(then)


func _start_song(path: String):
	var pl = _music_pl()
	pl.stream = load(path)
	pl.volume_db = -50.0
	pl.stream_paused = false
	pl.play()
	if ducked:
		pl.stream_paused = true
	else:
		_fade_to(vol_db("vol_music", -17.0), 1.6)
	song_changed.emit()


func music_duck(on: bool):
	# matches: the soundtrack fades away at kick-off and returns afterwards
	ducked = on
	if music_pl == null or not music_pl.playing:
		return
	if on:
		_fade_to(-50.0, 1.4, func(): music_pl.stream_paused = true)
	else:
		music_pl.stream_paused = false
		_fade_to(vol_db("vol_music", -17.0), 2.2)


var first_song := true


func _launch_song(tr: Array):
	# each launch opens on a random song (not last launch's opener)
	first_song = false
	var live = []
	for i in tr.size():
		if song_on(tr[i].id):
			live.append(i)
	if live.is_empty():
		return
	var last = str(G.settings.get("last_song", ""))
	var li = -1
	for i in tr.size():
		if tr[i].id == last:
			li = i
	# every launch opens on a random song from the rotation, never the same opener twice running
	randomize()
	var pool = live.filter(func(i): return i != li)
	if pool.is_empty():
		pool = live
	var nxt = pool[randi() % pool.size()]
	music_i = nxt
	G.settings["last_song"] = tr[nxt].id
	G.save_settings()


func intro_song(id: String):
	# the intro film opens on this song (Sudhi: No Saints under the film, flowing on into the menu)
	if not music_on():
		return
	var tr = songs()
	for i in tr.size():
		if tr[i].id == id:
			first_song = false
			music_i = i
			_start_song(tr[i].path)
			return


func music(on: bool):
	var tr = songs()
	if tr.is_empty():
		return
	var pl = _music_pl()
	if on and music_on():
		if not pl.playing:
			if first_song:
				_launch_song(tr)
			music_i = posmod(music_i, tr.size())
			if not song_on(tr[music_i].id):
				music_step(1)
				return
			_start_song(tr[music_i].path)
	elif pl.playing:
		_fade_to(-50.0, 0.8, func():
			pl.stop()
			song_changed.emit())


func music_play(i: int):
	# play one named track now, whether or not it is in the rotation
	var tr = songs()
	if tr.is_empty():
		return
	G.settings["music"] = true
	if float(G.settings.get("vol_music", 70)) <= 0.0:
		G.settings["vol_music"] = 70
	G.save_settings()
	music_i = posmod(i, tr.size())
	_start_song(tr[music_i].path)


func music_step(dir: int):
	# next or previous track in the rotation; shuffle picks any other enabled track
	var tr = songs()
	var live = []
	for i in tr.size():
		if song_on(tr[i].id):
			live.append(i)
	if live.is_empty() or not music_on():
		if music_pl != null:
			music_pl.stop()
		song_changed.emit()
		return
	var cur = posmod(music_i, tr.size())
	var nxt = live[0]
	if G.settings.get("shuffle", true) and live.size() > 1:
		nxt = cur
		while nxt == cur:
			nxt = live[randi() % live.size()]
	else:
		for k in range(1, tr.size() + 1):
			var j = posmod(cur + k * dir, tr.size())
			if j in live:
				nxt = j
				break
	music_i = nxt
	var pl = _music_pl()
	if pl.playing and not ducked:
		_fade_to(-50.0, 0.5, func(): _start_song(tr[nxt].path))
	else:
		_start_song(tr[nxt].path)


func apply_volumes():
	if music_pl != null:
		if not ducked and (music_tw == null or not music_tw.is_running()):
			music_pl.volume_db = vol_db("vol_music", -17.0)
		if not music_on() and music_pl.playing:
			music_pl.stop()
			song_changed.emit()
	if players.has("crowd"):
		players["crowd"].volume_db = vol_db("vol_crowd", -13.0)
		if not G.settings.get("sound", true):
			players["crowd"].stop()


func _stream(nm: String):
	for ext in ["mp3", "wav"]:
		var path = "res://assets/sfx/%s.%s" % [nm, ext]
		if ResourceLoader.exists(path):
			return load(path)
	return null


func sfx(nm: String, db := -6.0):
	if not G.settings.get("sound", true) or nm == "sting_news":
		return
	if nm.begins_with("vo_") and not G.settings.get("voice", true):
		return
	if not players.has(nm):
		var st = _stream(nm)
		if st == null:
			return
		var pl = AudioStreamPlayer.new()
		pl.stream = st
		add_child(pl)
		players[nm] = pl
	var d = vol_db("vol_sfx", db + 3.0)
	if d <= -79.0:
		return
	players[nm].volume_db = d
	players[nm].play()


func ambience(on: bool):
	if not players.has("crowd"):
		var st = _stream("crowd")
		if st == null:
			return
		if st is AudioStreamMP3:
			st.loop = true
		elif st is AudioStreamWAV:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_begin = 0
			st.loop_end = int(st.get_length() * st.mix_rate)
		var pl = AudioStreamPlayer.new()
		pl.stream = st
		add_child(pl)
		players["crowd"] = pl
	players["crowd"].volume_db = vol_db("vol_crowd", -13.0)
	if on and G.settings.get("sound", true) and float(G.settings.get("vol_crowd", 70)) > 0.0:
		if not players["crowd"].playing:
			players["crowd"].play()
	else:
		players["crowd"].stop()


func set_accent_from(_c: Dictionary):
	# kept for callers; the accent follows the skin (or the club, if that option is on)
	apply_accent()


func on_color(c: Color) -> Color:
	return Color("0a0e17") if c.get_luminance() > 0.45 else Color.WHITE


# ---------------------------------------------------------------- basic nodes

# ---------------------------------------------------------------- languages (Sudhi, 2026-12-19: South Asia first)
# English text is the key. data/lang/<code>.json maps it (any case) to the translation. A key with %s / %d in it is a
# template: "Age %d" -> "आयु {1}" also translates "Age 42". Names of players, teams and grounds are never in the files.
const LANGS = [["en", "English"], ["hi", "हिन्दी"], ["ur", "اردو"], ["bn", "বাংলা"], ["ta", "தமிழ்"], ["si", "සිංහල"]]
var lang := "en"
var tr_exact := {}
var tr_tpl := {}     # first two letters of the template -> [[RegEx, translation], ...]
var tr_pct := 0      # how much of the game the current language covers (shown in Settings)


func lang_name(code := "") -> String:
	var c = lang if code == "" else code
	for l in LANGS:
		if l[0] == c:
			return l[1]
	return "English"


func rtl() -> bool:
	return lang == "ur"


const SCRIPT_FONT = {"hi": "NotoSansDevanagari", "bn": "NotoSansBengali", "ta": "NotoSansTamil", "si": "NotoSansSinhala", "ur": "NotoNaskhArabic"}


func script_font(code: String) -> Font:
	return load("res://assets/fonts/noto/%s.ttf" % SCRIPT_FONT[code]) if SCRIPT_FONT.has(code) else null


func set_lang(code: String):
	lang = code
	var sf = script_font(code)
	for k in fonts:
		fonts[k].fallbacks = [sf] if sf != null else []
	tr_exact = {}
	tr_tpl = {}
	tr_pct = 100
	if code == "en":
		return
	var f = FileAccess.open("res://data/lang/%s.json" % code, FileAccess.READ)
	if f == null:
		tr_pct = 0
		return
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return
	tr_pct = int(d.get("_coverage", 100))
	var fmt = RegEx.new()
	fmt.compile("%[-+0-9.]*[sdf]")
	for k in d:
		if k.begins_with("_") or str(d[k]) == "":
			continue
		var kl = k.to_lower().replace("%%", "%")   # "%d%% faster" shows as "20% faster"
		if fmt.search(kl) == null:
			tr_exact[kl] = d[k]
			continue
		var lit = kl.substr(0, fmt.search(kl).get_start())
		if lit.strip_edges().length() < 2:
			continue
		var parts = fmt.sub(kl, "\u0001", true).split("\u0001")
		var rx = "^"
		for i in parts.size():
			rx += _rx_escape(parts[i])
			if i < parts.size() - 1:
				rx += "(.+?)"
		rx += "$"
		var re = RegEx.new()
		if re.compile(rx) != OK:
			continue
		var key = lit.substr(0, 2)
		if not tr_tpl.has(key):
			tr_tpl[key] = []
		tr_tpl[key].append([re, d[k]])


func _rx_escape(x: String) -> String:
	var out = ""
	for ch in x:
		out += ("\\" + ch) if ch in ".^$*+?()[]{}|\\/" else ch
	return out


func t(text: String) -> String:
	if lang == "en" or text.length() < 2:
		return text
	var k = text.to_lower()
	if tr_exact.has(k):
		return tr_exact[k]
	var b = tr_tpl.get(k.substr(0, 2), [])
	for e in b:
		var m = e[0].search(k)
		if m != null:
			var out = str(e[1])
			for i in range(1, m.get_group_count() + 1):
				out = out.replace("{%d}" % i, text.substr(m.get_start(i), m.get_end(i) - m.get_start(i)))
			return out
	return text


const TEXT_SIZES = [["Normal", 1.0], ["Large", 1.12], ["Extra large", 1.25]]
const MIN_FONT = 16     # the smallest text anywhere, before the player's text size: it has to read on a phone at arm's length


var ts_cap := 9.0      # set by the screen being built (the live match HUD stops at Large)


func ts() -> float:
	# the player's text size (Settings > Text size)
	return min(ts_cap, float(TEXT_SIZES[clampi(int(G.settings.get("text", 0)), 0, TEXT_SIZES.size() - 1)][1]))


func fs(size) -> int:
	# a font size for this phone: the floor first, then the player's text size
	return int(round(max(float(size), MIN_FONT) * ts()))


func lbl(text, size := 24, color := TEXT, font := "body") -> Label:
	var l = Label.new()
	l.text = t(str(text))
	l.add_theme_font_override("font", fonts[font])
	l.add_theme_font_size_override("font_size", fs(size))
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func lbl_fill(text, size := 24, color := TEXT, font := "body") -> Label:
	# label that takes the remaining row width; a long text first shrinks (down to 72%), only then gets an ellipsis
	var l = lbl(text, size, color, font)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return fit(l)


func cshort(name: String) -> String:
	# a franchise name for tight rows: "Manchester Super Titans" -> "Manchester Titans", "Rajasthan Maharajas" -> "Maharajas"
	var w = name.split(" ", false)
	if w.size() >= 3:
		return w[0] + " " + w[-1]
	return w[-1] if w.size() == 2 else name


func fit(l: Label, least := 0.72, short := "") -> Label:
	# shrink the font so the whole text fits the label's width; but first the short form (e.g. "T. Marumani") if one
	# is given; an ellipsis only as a last resort. Calling it again on the same label (lbl_fill already fits) only
	# updates the settings.
	l.set_meta("fit_least", least)
	l.set_meta("fit_short", short)
	l.set_meta("fit_w", -1.0)
	if l.has_meta("fit_on"):
		return l
	l.set_meta("fit_on", true)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var base = l.get_theme_font_size("font_size")
	l.set_meta("fit_base", base)
	var full = l.text
	var f = func():
		if not is_instance_valid(l) or l.size.x < 4:
			return
		# only when the width really changed: a new font size changes the height, which fires resized again
		if absf(float(l.get_meta("fit_w", -1.0)) - l.size.x) < 0.5:
			return
		l.set_meta("fit_w", l.size.x)
		var b = int(l.get_meta("fit_base", base))
		var lst = float(l.get_meta("fit_least", 0.72))
		var sh = str(l.get_meta("fit_short", ""))
		var fn = l.get_theme_font("font")
		var w = fn.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, b).x
		var want = b
		var txt = full
		var room = l.size.x - 2.0
		if w > room:
			# a little smaller keeps the full text; much smaller reads worse than the short form at full size
			var near = max(14, int(b * 0.88))
			if sh != "" and fn.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, near).x > room:
				txt = sh
				w = fn.get_string_size(sh, HORIZONTAL_ALIGNMENT_LEFT, -1, b).x
			want = b if w <= room else max(max(14, int(b * lst)), int(b * room / w))
		if l.text != txt:
			l.text = txt
		if l.get_theme_font_size("font_size") != want:
			l.add_theme_font_size_override("font_size", want)
	l.resized.connect(f)
	return l


func wrap(text, size := 24, color := TEXT, font := "body") -> Label:
	var l = lbl(text, size, color, font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func caps(text, size := 20, color := MUTED) -> Label:
	var l = lbl(t(str(text)).to_upper(), size, color, "cond")
	l.add_theme_constant_override("outline_size", 0)
	return l


func vb(sep := 12) -> VBoxContainer:
	var b = VBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func hb(sep := 12) -> HBoxContainer:
	var b = HBoxContainer.new()
	b.add_theme_constant_override("separation", sep)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.alignment = BoxContainer.ALIGNMENT_BEGIN
	return b


func sp(w := 0, h := 0) -> Control:
	var c = Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if w == 0 and h == 0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		c.custom_minimum_size = Vector2(w, h)
	return c


func sbox(color: Color, radius := 22, border := Color(0, 0, 0, 0), bw := 1) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = tone(color)
	sb.set_corner_radius_all(radius if (radius <= 7 or not slant) else 4)
	if light and radius > 7:
		sb.set_corner_radius_all(min(radius, 12))
	sb.corner_detail = 10
	sb.anti_aliasing = true
	if light and color.r > 0.97 and color.g > 0.97 and color.b > 0.97 and color.a >= 0.035 and color.a < 0.3 and border.a <= 0:
		border = LINE
	if border.a > 0:
		sb.border_color = border if not light or border.get_luminance() < 0.9 else LINE
		sb.set_border_width_all(bw)
	return sb


func panel(color: Color, radius := 22, pad_h := 22, pad_v := 20, border := Color(0, 0, 0, 0)) -> PanelContainer:
	var p = PanelContainer.new()
	var sb = sbox(color, radius, border)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if radius > 7:
		p.resized.connect(func(): lean(p))
	return p


func lean(p: Control, px := -1.0):
	# keep a panel's slant a fixed number of pixels whatever its height (StyleBoxFlat.skew scales with height)
	if not slant or p.has_meta("upright") or p.size.y <= 0:
		return
	var sb = p.get_theme_stylebox("panel")
	if sb is StyleBoxFlat:
		var w = px if px >= 0 else min(SLANT, p.size.y * 0.32)
		sb.skew = Vector2(w / p.size.y, 0)


func upright(p: Control) -> Control:
	# a panel that must stay square (rows inside a list, full-screen backgrounds)
	p.set_meta("upright", true)
	var sb = p.get_theme_stylebox("panel")
	if sb is StyleBoxFlat:
		sb.skew = Vector2.ZERO
	return p


func card(pad_h := 22, pad_v := 20) -> PanelContainer:
	return panel(Color(1, 1, 1, 0.05), 24, pad_h, pad_v)


func margin(node: Control, l := 24, t := 0, r := 24, b := 0) -> MarginContainer:
	var m = MarginContainer.new()
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_top", t)
	m.add_theme_constant_override("margin_bottom", b)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(node)
	return m


func center(node: Control) -> CenterContainer:
	var c = CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(node)
	return c


func scroll(inner: Control) -> ScrollContainer:
	var s = ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(inner)
	return s


func tap(c: Control, cb: Callable, stop := false):
	c.set_meta("tap", true)
	c.mouse_filter = Control.MOUSE_FILTER_STOP if stop else Control.MOUSE_FILTER_PASS
	c.set_meta("tp", null)
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(func(e):
		if stop and e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			wheel_up(c, e)
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				c.set_meta("tp", e.global_position)
				c.modulate = Color(1, 1, 1, 0.65)
			else:
				var st = c.get_meta("tp") if c.has_meta("tp") else null
				c.set_meta("tp", null)
				c.modulate = Color.WHITE
				if st != null and st.distance_to(e.global_position) < 22:
					sfx("click", -16.0)
					cb.call())
	c.mouse_exited.connect(func(): c.modulate = Color.WHITE)
	# a mouse on a PC: a light lift under the pointer
	c.mouse_entered.connect(func():
		if PC.pc and not (c.has_meta("tp") and c.get_meta("tp") != null):
			c.modulate = Color(1.12, 1.12, 1.12))


func wheel_up(c: Control, e: InputEventMouseButton):
	# a button that stops the mouse still lets the wheel scroll the list it sits in
	var p = c.get_parent()
	while p != null:
		if p is ScrollContainer:
			var step = 90.0 * max(e.factor, 1.0)
			if p.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				p.scroll_vertical += int(step if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -step)
			else:
				p.scroll_horizontal += int(step if e.button_index == MOUSE_BUTTON_WHEEL_DOWN else -step)
			return
		p = p.get_parent()


# Sudhi's gold icon set (assets/icons, ChatGPT): used where an icon stands on its own (rail, menu rows); small
# inline icons stay the tinted line set
const GOLD_ICON = {"mail": "inbox", "house": "home", "user": "manager", "globe": "world", "search": "search", "settings": "settings",
	"shirt": "shirt", "graduation-cap": "youth", "layout-grid": "tactics", "dumbbell": "growth", "stethoscope": "medical",
	"file-text": "contract", "scroll-text": "contract", "repeat": "transfer", "arrow-left-right": "transfer", "calendar-days": "calendar",
	"calendar": "calendar", "layers": "clipboard", "clipboard-list": "clipboard", "wallet": "coins", "users": "chat", "megaphone": "mic",
	"chart-bar": "chart", "shield": "badge", "trophy": "trophy", "award": "trophy", "crown": "star", "sparkles": "star", "binoculars": "binoculars",
	"briefcase": "briefcase", "building": "stadium", "landmark": "board", "handshake": "handshake", "trending-up": "growth", "flag": "flag",
	"list-ordered": "table", "list": "table", "save": "save", "play": "play", "target": "star", "swords": "flag", "tags": "coins", "hammer": "handshake",
	"book-open": "news", "clock": "stopwatch", "info": "bell", "circle-question-mark": "bell"}


func gicon(nm: String, size := 28, color := TEXT) -> TextureRect:
	# the gold version when there is one (shown as drawn, dimmed a little when color is dim), else the line icon
	var g = GOLD_ICON.get(nm, "")
	var path = "res://assets/icons/%s.png" % g
	if g == "" or not ResourceLoader.exists(path):
		return icon(nm, size, color)
	var t = TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.modulate = Color(1, 1, 1, clampf(color.a, 0.35, 1.0) * (0.62 if color.get_luminance() < 0.42 else 1.0))
	return t


func icon_tex(nm: String) -> Texture2D:
	if not icon_cache.has(nm) and icon_src.has(nm):
		var img = Image.new()
		if img.load_svg_from_string(icon_src[nm], 3.0) == OK:
			icon_cache[nm] = ImageTexture.create_from_image(img)
	return icon_cache.get(nm, null)


func icon(nm: String, size := 28, color := TEXT) -> TextureRect:
	var t = TextureRect.new()
	t.texture = icon_tex(nm)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


# ---------------------------------------------------------------- composite widgets

func btn(text: String, cb: Callable, kind := "primary", icon_name := "", height := 66) -> PanelContainer:
	var bg = accent
	var fg = on_color(accent)
	var border = Color(0, 0, 0, 0)
	if kind == "secondary":
		bg = CARD2
		fg = TEXT
		border = Color(1, 1, 1, 0.1)
	elif kind == "ghost":
		bg = Color(1, 1, 1, 0.04)
		fg = MUTED
	elif kind == "danger":
		bg = Color(RED, 0.16)
		fg = RED
		border = Color(RED, 0.4)
	elif kind == "gold":
		bg = GOLD
		fg = Color("1a1003")
	var p = panel(bg, 20, 22, 0, border)
	p.custom_minimum_size = Vector2(0, height)
	var h = hb(10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	if icon_name != "":
		h.add_child(icon(icon_name, 30, fg))
	var l = lbl(t(text).to_upper(), 30 if height >= 80 else 24, fg, "disp")
	h.add_child(l)
	p.add_child(h)
	tap(p, cb, true)
	return p


func chip(text: String, bg: Color, fg: Color, size := 20, minw := 0) -> PanelContainer:
	var p = panel(bg, 10, 10, 3)
	var l = lbl(text, size, fg, "disp")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	if minw > 0:
		p.custom_minimum_size = Vector2(minw, 0)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


func ovr_color(v: int) -> Color:
	if v >= 85: return GOLD
	if v >= 78: return GREEN
	if v >= 70: return Color("b6e354")
	if v >= 62: return AMBER
	return Color("f08a5d")


func ovr(v: int, size := 26) -> PanelContainer:
	var c = ovr_color(v)
	var p = chip(str(v), Color(c, 0.16), c, size, int(size * 2.1))
	p.get_theme_stylebox("panel").border_color = Color(c, 0.45)
	p.get_theme_stylebox("panel").set_border_width_all(1)
	return p


func badge(c: Dictionary, size := 64) -> Control:
	var b = BADGE.new()
	b.setup(c, size)
	return b


var _emb := {}


func emblem(t: Texture2D, size := 28.0) -> Control:
	var r = TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func with_emblem(t: Texture2D, node: Control, size := 26.0, sep := 8) -> Control:
	# node with the emblem in front of it (or just node when there is no emblem)
	if t == null:
		return node
	var h = hb(sep)
	h.add_child(emblem(t, size))
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(node)
	return h


func trophy(_title: String, h := 96.0) -> Control:
	return icon("trophy", int(h * 0.6), GOLD)


func flag(nat: String, w := 34.0) -> Control:
	var f = FLAG.new()
	f.setup(nat, w)
	return f


func bar(frac: float, color: Color, h := 8, bg := Color(1, 1, 1, 0.08)) -> Control:
	var b = BAR.new()
	if light and bg == Color(1, 1, 1, 0.08):
		bg = Color(TEXT, 0.1)
	b.frac = clamp(frac, 0.0, 1.0)
	b.color = color
	b.bg = bg
	b.custom_minimum_size = Vector2(40, h)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func cond_color(v: float) -> Color:
	if v >= 80: return GREEN
	if v >= 60: return AMBER
	return RED


func seg(options: Array, sel: int, cb: Callable, size := 22, vpad := 9) -> PanelContainer:
	var p = panel(Color(1, 1, 1, 0.05), 16 if vpad >= 9 else 10, 5 if vpad >= 9 else 3, 5 if vpad >= 9 else 3)
	var h = hb(4)
	for i in options.size():
		var on = i == sel
		var it = panel(accent if on else Color(0, 0, 0, 0), 12 if vpad >= 9 else 8, 8 if vpad >= 9 else 4, vpad)
		it.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var l = lbl(str(options[i]).to_upper(), size, on_color(accent) if on else MUTED, "disp")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		it.add_child(l)
		var idx = i
		tap(it, func(): cb.call(idx), true)
		h.add_child(it)
	p.add_child(h)
	return p


func section(text: String, right := "") -> HBoxContainer:
	var h = hb(8)
	h.set_meta("glue", true)
	h.add_child(lbl(text.to_upper(), 18, GOLD, "xbold"))
	h.add_child(sp())
	if right != "":
		h.add_child(lbl(right.to_upper(), 16, MUTED, "xbold"))
	return h


func stat_tile(label: String, value: String, color := TEXT) -> PanelContainer:
	var p = panel(Color(1, 1, 1, 0.04), 16, 14, 12)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v = vb(0)
	var a = lbl(value, 34, color, "disp")
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var b = caps(label, 17, MUTED)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(a)
	v.add_child(b)
	p.add_child(v)
	return p


func kv(k: String, v: String, vc := TEXT, size := 23) -> HBoxContainer:
	# key on the left shrinks to fit; the value keeps its size on the right
	var h = hb(8)
	var kl = lbl(k, size, MUTED)
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fit(kl, 0.65)
	h.add_child(kl)
	var vl = lbl(v, size, vc, "semi")
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(vl)
	return h


func divider() -> ColorRect:
	var r = ColorRect.new()
	r.color = LINE
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func form_dots(form: Array, size := 14) -> HBoxContainer:
	var h = hb(5)
	for r in form:
		var c = GREEN if r == "W" else (RED if r == "L" else DIM)
		var d = upright(panel(c, size / 2, 0, 0))
		d.custom_minimum_size = Vector2(size, size)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(d)
	return h


func trow(cells: Array, widths: Array, opt := {}) -> PanelContainer:
	# compact table row. cells: strings or Controls; widths: px, 0 = stretch, negative = right-aligned px
	var head = opt.get("head", false)
	var hi = opt.get("hi", false)
	var r = panel(Color(accent, 0.16) if hi else Color(1, 1, 1, 0.0 if head else (0.045 if opt.get("alt", false) else 0.02)), 5, 8, opt.get("pad", 4))
	var h = hb(opt.get("sep", 6))
	var size = opt.get("size", 20)
	for i in cells.size():
		var c = cells[i]
		var w = widths[i] if i < widths.size() else 0
		var node: Control
		if c is Control:
			node = c
		else:
			var col = opt.get("cols", {}).get(i, MUTED if head else TEXT)
			var l = lbl(str(c), size - 4 if head else size, col, "semi" if head or (hi and i == opt.get("bold", -1)) else "body")
			l.clip_text = true
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			if w < 0:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			node = l
		if w == 0:
			node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			node.custom_minimum_size = Vector2(abs(w), node.custom_minimum_size.y)
		h.add_child(node)
	r.add_child(h)
	if opt.has("tap"):
		tap(r, opt.tap)
	return r


func topbar(title: String, back := true, right: Control = null) -> Control:
	if main != null and main.uses_chrome():
		main.set_title(title, "", right)
		var z = Control.new()
		z.mouse_filter = Control.MOUSE_FILTER_IGNORE
		z.custom_minimum_size = Vector2(0, 4)
		return z
	# a compact header bar (Sudhi 2026-12-19: big title rows made the game look small)
	var h = hb(12)
	h.custom_minimum_size = Vector2(0, 56)
	if back:
		var b = panel(Color(1, 1, 1, 0.06), 14, 10, 8)
		b.add_child(icon("chevron-left", 30, TEXT))
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tap(b, func(): main.back(), true)
		h.add_child(b)
	var l = lbl_fill(title.to_upper(), 32, TEXT, "xbold")
	# too long: shrink, then drop the part after the dot ("Trade window · open until 24 Apr" -> "Trade window")
	var parts = title.split("  ·  ")
	fit(l, 0.6, parts[0].to_upper() if parts.size() > 1 else "")
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	if right != null:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(right)
	return margin(h, 6, 2, 6, 4)


func toast(text: String, color := TEXT):
	if main != null:
		main.toast(text, color)


func sheet(title: String, build: Callable):
	if main != null:
		main.open_sheet(title, build)


func close_sheet():
	if main != null:
		main.close_sheet()


func confirm(title: String, text: String, yes: String, cb: Callable, danger := false, no := Callable()):
	# no: called when the player backs out, e.g. to reopen the list they were choosing from
	var on_yes = func():
		close_sheet()
		cb.call()
	var on_no = func():
		close_sheet()
		if no.is_valid():
			no.call()
	var build = func(v):
		v.add_child(self.wrap(text, 24, MUTED))   # bare wrap() inside a lambda resolves to the built-in maths function
		v.add_child(sp(0, 8))
		v.add_child(btn(yes, on_yes, "danger" if danger else "primary"))
		v.add_child(btn("Go back" if no.is_valid() else "Cancel", on_no, "ghost", "", 68))
	sheet(title, build)


func stars(rep: float, size := 22) -> HBoxContainer:
	var n = int(round(clamp((rep - 50.0) / 7.0, 0.5, 5.0)))
	var h = hb(2)
	for i in 5:
		h.add_child(icon("star-f", size, GOLD if i < n else Color(1, 1, 1, 0.12)))
	return h


func half_stars(v: float, size := 16, col := Color(-1, 0, 0)) -> HBoxContainer:
	# 0.5-5 stars with halves: a half star is a full star clipped to its left half
	if col.r < 0:
		col = GOLD
	var h = hb(1)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in 5:
		var f = clamp(v - i, 0.0, 1.0)
		var cell = Control.new()
		cell.custom_minimum_size = Vector2(size, size)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg = icon("star-f", size, Color(1, 1, 1, 0.12))
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(bg)
		if f > 0.0:
			var clip = Control.new()
			clip.clip_contents = true
			clip.size = Vector2(size * (0.5 if f < 1.0 else 1.0), size)
			clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var fg = icon("star-f", size, col)
			fg.mouse_filter = Control.MOUSE_FILTER_IGNORE
			fg.size = Vector2(size, size)
			clip.add_child(fg)
			cell.add_child(clip)
		h.add_child(cell)
	return h


func input(text: String, placeholder: String, cb: Callable) -> LineEdit:
	var le = LineEdit.new()
	le.text = text
	le.placeholder_text = placeholder
	le.max_length = 24
	le.custom_minimum_size = Vector2(0, 80)
	le.add_theme_font_override("font", fonts["semi"])
	le.add_theme_font_size_override("font_size", 28)
	le.add_theme_color_override("font_color", TEXT)
	le.add_theme_color_override("font_placeholder_color", DIM)
	le.add_theme_color_override("caret_color", accent)
	var sb = sbox(Color(1, 1, 1, 0.05), 18, Color(1, 1, 1, 0.1))
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	le.add_theme_stylebox_override("normal", sb)
	var sf = sbox(Color(1, 1, 1, 0.07), 18, Color(accent, 0.7), 2)
	sf.content_margin_left = 22
	sf.content_margin_right = 22
	le.add_theme_stylebox_override("focus", sf)
	le.text_changed.connect(cb)
	return le


func slider(minv: float, maxv: float, value: float, step: float, cb: Callable, small := false) -> HSlider:
	var sl = HSlider.new()
	sl.min_value = minv
	sl.max_value = maxv
	sl.step = step
	sl.value = value
	sl.custom_minimum_size = Vector2(0, 64)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var track = sbox(Color(1, 1, 1, 0.1), 6)
	track.content_margin_top = 6
	track.content_margin_bottom = 6
	sl.add_theme_stylebox_override("slider", track)
	var fill = sbox(accent, 6)
	sl.add_theme_stylebox_override("grabber_area", fill)
	sl.add_theme_stylebox_override("grabber_area_highlight", fill)
	if not icon_cache.has("_grab"):
		var img = Image.create(56, 56, false, Image.FORMAT_RGBA8)
		for y in 56:
			for x in 56:
				var d = Vector2(x - 27.5, y - 27.5).length()
				var a = clamp(26.0 - d, 0.0, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, a))
		icon_cache["_grab"] = ImageTexture.create_from_image(img)
	if small and not icon_cache.has("_grab_s"):
		# a smaller handle for dense forms, where plus and minus buttons do the fine work
		var im2 = Image.create(38, 38, false, Image.FORMAT_RGBA8)
		for y in 38:
			for x in 38:
				var d2 = Vector2(x - 18.5, y - 18.5).length()
				im2.set_pixel(x, y, Color(1, 1, 1, clamp(17.5 - d2, 0.0, 1.0)))
		icon_cache["_grab_s"] = ImageTexture.create_from_image(im2)
	var gk = "_grab_s" if small else "_grab"
	sl.add_theme_icon_override("grabber", icon_cache[gk])
	sl.add_theme_icon_override("grabber_highlight", icon_cache[gk])
	sl.value_changed.connect(cb)
	return sl


func clubbar(right: Control = null) -> Control:
	var c = G.uc()
	if main != null and main.uses_chrome():
		main.set_title(c.name, "%s · %s" % [G.s.user.name, G.s.leagues[c.lg].name], right)
		var z = Control.new()
		z.mouse_filter = Control.MOUSE_FILTER_IGNORE
		z.custom_minimum_size = Vector2(0, 4)
		return z
	var h = hb(16)
	h.add_child(badge(c, 76))
	var v = vb(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(lbl_fill(c.name.to_upper(), 38, TEXT, "xbold"))
	v.add_child(lbl_fill("%s · %s" % [G.s.user.name, G.s.leagues[c.lg].name], 22, MUTED))
	h.add_child(v)
	if right != null:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(right)
	return margin(h, 24, 8, 24, 12)


func dropdown(items: Array, sel: int, cb: Callable, size := 19, title := "Choose", h := 48) -> PanelContainer:
	# our own drop-down: tap opens a sheet list where a drag only scrolls and a clean tap picks (Godot's OptionButton
	# picked the row under the finger as soon as a drag started on Android). The current index is meta "sel".
	var p = panel(Color(1, 1, 1, 0.06), 10, 14, 4, LINE)
	p.custom_minimum_size = Vector2(0, h)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sel = clampi(sel, 0, max(0, items.size() - 1))
	p.set_meta("sel", sel)
	var row = hb(8)
	var l = lbl(str(items[sel]) if not items.is_empty() else "", size, TEXT, "semi")
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(l)
	row.add_child(icon("chevron-down", 20, MUTED))
	p.add_child(row)
	var open = func():
		var cur = int(p.get_meta("sel"))
		var longest = 0
		for it in items:
			longest = max(longest, str(it).length())
		var cols = 1 if longest > 14 else (3 if longest > 6 else 5)
		var build = func(v: VBoxContainer):
			var g = GridContainer.new()
			g.columns = cols
			g.add_theme_constant_override("h_separation", 8)
			g.add_theme_constant_override("v_separation", 8)
			var mine: Control = null
			for i in items.size():
				var on = i == cur
				var c = panel(accent if on else Color(1, 1, 1, 0.06), 10, 14, 10)
				c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var t = lbl(str(items[i]), 22, on_color(accent) if on else TEXT, "semi")
				t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if cols > 1 else HORIZONTAL_ALIGNMENT_LEFT
				t.clip_text = true
				t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				c.add_child(t)
				var k = i
				tap(c, func():
					p.set_meta("sel", k)
					l.text = str(items[k])
					close_sheet()
					cb.call(k))
				g.add_child(c)
				if on:
					mine = c
			v.add_child(g)
			if mine != null:
				# open with the current choice in view
				var sc = func():
					var s = v.get_parent()
					while s != null and not s is ScrollContainer:
						s = s.get_parent()
					if s != null and is_instance_valid(mine):
						s.ensure_control_visible(mine)
				sc.call_deferred()
				get_tree().create_timer(0.05).timeout.connect(sc)
		sheet(title, build)
	tap(p, open, true)
	return p
