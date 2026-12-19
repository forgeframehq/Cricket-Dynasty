extends Control
# A franchise's ground, covering its box at its own shape (never stretched, no filler strips: Sudhi 2026-12-19),
# cropped round the ground in the middle, with an optional caption. Building work shows the next level faintly through hazard
# tape; a finished upgrade can wipe from the old level to the new one.

var tex: Texture2D
var next_tex: Texture2D        # building: the level being built, shown faintly
var from_tex: Texture2D        # upgrade wipe: the level before
var title := ""
var sub := ""
var dim := 0.0                 # 0 = full picture, 1 = black (used behind other UI)
var tint := Color(0, 0, 0, 0)  # a wash over the picture (theme colour) so text on top reads
var fill := false              # true: cover the whole box (backgrounds), false: whole picture shown
var wipe := 1.0                # 0..1 progress of the upgrade wipe
var building := ""             # text on the hazard tape, empty = no building work
var follow: Control = null     # as a screen backdrop: shown only while that screen is
var aspect := 0.0              # > 0: the box keeps this height-to-width shape (so little of the picture is cropped)


func _ready():
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(func():
		if aspect > 0 and absf(custom_minimum_size.y - size.x * aspect) > 2:
			custom_minimum_size.y = size.x * aspect
		queue_redraw())
	set_process(follow != null)


func _process(_d):
	visible = is_instance_valid(follow) and follow.is_visible_in_tree()


func play_upgrade(old: Texture2D):
	from_tex = old
	wipe = 0.0
	var tw = create_tween()
	tw.tween_interval(0.35)
	tw.tween_method(func(v):
		wipe = v
		queue_redraw(), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _rect_for(t: Texture2D, cover: bool) -> Rect2:
	var ts = t.get_size()
	var k = max(size.x / ts.x, size.y / ts.y) if cover else min(size.x / ts.x, size.y / ts.y)
	var s2 = ts * k
	return Rect2((size - s2) * 0.5, s2)


func _draw():
	if tex == null or size.x < 4 or size.y < 4:
		return
	var r = _rect_for(tex, true)
	if from_tex != null and wipe < 1.0:
		draw_texture_rect(from_tex, r, false)
		# the new level sweeps in from the left behind a soft light edge
		var w = r.size.x * wipe
		if w > 1:
			var src = Rect2(Vector2.ZERO, Vector2(tex.get_size().x * wipe, tex.get_size().y))
			draw_texture_rect_region(tex, Rect2(r.position, Vector2(w, r.size.y)), src)
			draw_rect(Rect2(r.position.x + w - 3, r.position.y, 6, r.size.y), Color(1, 0.95, 0.75, 0.7))
	else:
		draw_texture_rect(tex, r, false)
	if building != "" and next_tex != null:
		draw_texture_rect(next_tex, r, false, Color(1, 1, 1, 0.28))
	if dim > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, dim))
	if tint.a > 0:
		draw_rect(Rect2(Vector2.ZERO, size), tint)
	if building != "":
		_tape(size.y * 0.5 - 17, building)
	if title != "":
		var f = UI.fonts["cond"]
		var g = Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0))
		g.set_color(1, Color(0, 0, 0, 0.8))
		var gt = GradientTexture2D.new()
		gt.gradient = g
		gt.fill_from = Vector2(0, 0)
		gt.fill_to = Vector2(0, 1)
		var bh = min(96.0, size.y * 0.45)
		draw_texture_rect(gt, Rect2(0, size.y - bh, size.x, bh), false)
		var fs = int(clamp(size.y * 0.09, 18, 30))
		var tw = f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if tw > size.x - 28:
			fs = max(14, int(fs * (size.x - 28) / tw))
		var y = size.y - (14 + (fs * 0.9 if sub != "" else 0))
		draw_string(f, Vector2(14, y), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, fs, Color.WHITE)
		if sub != "":
			draw_string(UI.fonts["body"], Vector2(14, size.y - 10), sub, HORIZONTAL_ALIGNMENT_LEFT, size.x - 28, max(13, int(fs * 0.6)), Color(1, 1, 1, 0.75))


func _tape(y: float, text: String):
	# a strip of yellow and black hazard tape across the picture with the building note on it
	var h = 34.0
	draw_rect(Rect2(0, y, size.x, h), Color(0.97, 0.78, 0.1))
	var x = -h
	while x < size.x + h:
		draw_colored_polygon(PackedVector2Array([Vector2(x, y + h), Vector2(x + 14, y + h), Vector2(x + 14 + h, y), Vector2(x + h, y)]), Color(0.08, 0.08, 0.08))
		x += 36
	var f = UI.fonts["cond"]
	var fs = 17
	var tw = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var bw = min(tw + 24, size.x - 8)
	draw_rect(Rect2((size.x - bw) * 0.5, y + 4, bw, h - 8), Color(0.97, 0.78, 0.1))
	draw_string(f, Vector2((size.x - bw) * 0.5 + 12, y + h * 0.5 + fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, bw - 24, fs, Color(0.08, 0.08, 0.08))
