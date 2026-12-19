extends Control
# Rain in the chase: the broadcast "DLS target" graphic. Tap to carry on; closes itself after a few seconds.

signal finished

var t := 0.0


func setup(team: String, to: int, target: int, score: Array, at_balls: int, first: int) -> Control:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim = ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.08, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var cc = CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cc)
	var p = UI.panel(Color("0b1830"), 18, 34, 22, Color("2f6fd6"))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(560, 0)
	cc.add_child(p)
	var v = UI.vb(8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	var hd = UI.hb(10)
	hd.add_child(UI.icon("cloud-rain", 30, Color("8ec5ff")))
	hd.add_child(UI.lbl("RAIN  ·  DLS METHOD", 22, Color("8ec5ff"), "xbold"))
	v.add_child(hd)
	v.add_child(UI.wrap("Play stopped at %d-%d after %d.%d overs. The match is cut to %d overs a side." % [score[0], score[1], at_balls / 6, at_balls % 6, to], 18, UI.TEXT))
	var big = UI.hb(14)
	var bl = UI.vb(0)
	bl.add_child(UI.lbl("REVISED TARGET", 15, UI.MUTED, "xbold"))
	bl.add_child(UI.lbl(str(target), 64, UI.GOLD, "disp"))
	big.add_child(bl)
	var br = UI.vb(0)
	br.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	br.alignment = BoxContainer.ALIGNMENT_CENTER
	br.add_child(UI.lbl("%s need %d more" % [team, max(0, target - score[0])], 20, UI.TEXT, "semi"))
	br.add_child(UI.lbl("from %d balls" % (to * 6 - at_balls), 20, UI.TEXT, "semi"))
	br.add_child(UI.lbl("First innings: %d" % first, 15, UI.MUTED))
	big.add_child(br)
	v.add_child(big)
	v.add_child(UI.lbl("Tap to carry on", 14, UI.DIM))
	return self


func _process(delta):
	t += delta
	if t > 8.0:
		_close()


func _gui_input(e):
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
		_close()


func _close():
	if not is_queued_for_deletion():
		set_process(false)
		finished.emit()
		queue_free()
