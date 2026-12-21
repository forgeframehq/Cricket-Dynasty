extends RefCounted
# dev: keyboard/controller highlight walk on the title screen and into a screen and back (--padtest pc)


func _key(k: int):
	for down in [true, false]:
		var e = InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		Input.parse_input_event(e)


func _name(main) -> String:
	return main.stack[-1].sname if main.stack.size() > 0 else "-"


func _desc(c) -> String:
	if c == null or not is_instance_valid(c):
		return "none"
	var t = ""
	for l in c.find_children("*", "Label", true, false):
		t += l.text + " "
	return "%s [%s] at %s" % [c.get_class(), t.strip_edges().left(40), str(c.get_global_rect().position.round())]


func run(main):
	var tree = main.get_tree()
	for i in 30: await tree.process_frame
	print("screen: ", _name(main))
	_key(KEY_DOWN)
	for i in 3: await tree.process_frame
	print("highlight: ", _desc(PC.cur))
	for k in [KEY_DOWN, KEY_DOWN, KEY_RIGHT, KEY_UP]:
		_key(k)
		for i in 3: await tree.process_frame
		print("after key %d: %s" % [k, _desc(PC.cur)])
	var img = main.get_viewport().get_texture().get_image()
	img.save_png("/tmp/sc/pad_menu.png")
	_key(KEY_ENTER)
	for i in 20: await tree.process_frame
	print("after Enter: screen ", _name(main), " sheet=", main.sheet_node != null)
	main.get_viewport().get_texture().get_image().save_png("/tmp/sc/pad_after.png")
	_key(KEY_ESCAPE)
	for i in 20: await tree.process_frame
	print("after Esc: screen ", _name(main), " sheet=", main.sheet_node != null)
	tree.quit()
