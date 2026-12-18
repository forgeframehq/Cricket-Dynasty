extends "res://scripts/screens/screen.gd"


func build():
	body.add_child(UI.topbar("home"))


static func todo_count() -> int:
	return 0
