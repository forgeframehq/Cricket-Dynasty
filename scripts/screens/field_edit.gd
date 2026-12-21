extends "res://scripts/screens/screen.gd"
# The field editor (Sudhi, 2026-12-21): drag nine fielders on the ground, the T20 rules are checked as you go,
# start from a ready-made field, then save it under a name. Saved fields live in the game plan (c.tac.fields) and
# can be picked for a phase, for a bowler or at any over break.
#   args: "id" = custom field to edit ("" = new), "from" = field to start from, "pp" = check powerplay rules,
#         "also" = a match side's game plan that gets the saved field too (editing during a live match)

const FLD = preload("res://scripts/field.gd")
const GROUND = preload("res://scripts/widgets/ground.gd")

var spots: Array = []
var fname := ""
var pp := false
var gr: Control = null
var rules_box: VBoxContainer = null
var started := false


func _tac() -> Dictionary:
	# the club's game plan (squad.gd tac_of, not preloaded: squad.gd preloads this screen)
	var c = G.uc()
	if not c.has("tac"):
		c["tac"] = {"bat": {"pp": -1, "mid": -1, "death": -1, "behind": true}, "bowl": {"pp": [], "mid": [], "death": []}, "field": {"pp": -1, "mid": -1, "death": -1}}
	return c.tac


func build():
	title = "Field editor"
	subtitle = "Drag the fielders"
	if not started:
		started = true
		pp = bool(args.get("pp", false))
		var id = str(args.get("id", ""))
		var f = FLD.custom(_tac(), id) if id != "" else {}
		if not f.is_empty():
			fname = str(f.name)
			spots = f.spots.duplicate(true)
			pp = bool(f.get("pp", pp))
		else:
			fname = ""
			var from = args.get("from", "balanced" if not pp else "ring")
			spots = FLD.spots_of(from, _tac(), false).duplicate(true)
	var h = panes()
	var lp = UI.panel(Color(1, 1, 1, 0.045), 12, 10, 8)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	h.add_child(lp)
	gr = GROUND.new()
	gr.mode = "edit"
	gr.lights = false
	gr.c1 = Color(G.uc().c1)
	gr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gr.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gr.custom_minimum_size = Vector2(300, 260)
	gr.spots_v = spots
	gr.spots_changed.connect(_changed)
	lp.add_child(gr)
	var rp = pane(380, 8)
	h.add_child(rp[0])
	var v = rp[1]
	v.add_child(UI.caps("Name", 14, UI.accent))
	var le = UI.input(fname, "My field", func(t): fname = t)
	le.custom_minimum_size = Vector2(0, 56)
	le.add_theme_font_size_override("font_size", 22)
	v.add_child(le)
	v.add_child(UI.caps("Check the rules for", 14, UI.accent))
	v.add_child(UI.seg(["Powerplay: 2 out", "After it: 5 out"], 0 if pp else 1, func(i):
		pp = i == 0
		_changed(), 15, 6))
	rules_box = UI.vb(3)
	v.add_child(rules_box)
	v.add_child(UI.caps("Start from", 14, UI.accent))
	var fl = HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 6)
	fl.add_theme_constant_override("v_separation", 6)
	for p in FLD.PRESETS:
		var ch = UI.chip(p.name, Color(1, 1, 1, 0.07), UI.TEXT, 15)
		var pid = p.id
		UI.tap(ch, func():
			spots.clear()
			spots.append_array(FLD.preset(pid).spots.duplicate(true))
			_changed(), true)
		fl.add_child(ch)
	v.add_child(fl)
	var editing = str(args.get("id", "")) != "" and not FLD.custom(_tac(), str(args.id)).is_empty()
	v.add_child(UI.btn("Save field" if not editing else "Save changes", _save.bind(false), "gold", "save", 54))
	if editing:
		v.add_child(UI.btn("Save as a new field", _save.bind(true), "secondary", "plus", 46))
		v.add_child(UI.btn("Delete this field", _delete, "danger", "x", 46))
	v.add_child(UI.wrap("Keeper and bowler stay where they are. Fields are set for a right-hander and mirror for a left-hander. A field with too many men out is pulled in automatically in the powerplay.", 14, UI.DIM))
	_changed()


func _changed():
	if gr == null:
		return
	gr.bad = FLD.bad_spots(spots, pp)
	gr.queue_redraw()
	if rules_box == null or not is_instance_valid(rules_box):
		return
	for c in rules_box.get_children():
		c.queue_free()
	var n = FLD.count(spots)
	var lim = FLD.LIMIT_OUT_PP if pp else FLD.LIMIT_OUT
	for r in [["Outside the circle", n.out, lim], ["On the leg side", n.leg, FLD.LIMIT_LEG], ["Behind square, leg side", n.leg_back, FLD.LIMIT_LEG_BACK]]:
		var ok = r[1] <= r[2]
		var row = UI.hb(8)
		row.add_child(UI.icon("check" if ok else "x", 18, UI.GREEN if ok else UI.RED))
		row.add_child(UI.lbl_fill(r[0], 16, UI.TEXT))
		row.add_child(UI.lbl("%d / %d" % [r[1], r[2]], 16, UI.GREEN if ok else UI.RED, "disp"))
		rules_box.add_child(row)
	rules_box.add_child(UI.lbl_fill("%d catchers close in" % n.close, 15, UI.MUTED))


func _save(as_new: bool):
	if not FLD.problems(spots, pp).is_empty():
		UI.toast(FLD.problems(spots, pp)[0], UI.RED)
		return
	var tac = _tac()
	var lib = FLD.lib(tac)
	var id = str(args.get("id", ""))
	var f = FLD.custom(tac, id) if id != "" and not as_new else {}
	if f.is_empty():
		if lib.size() >= FLD.MAX_CUSTOM:
			UI.toast("Twelve saved fields at most: delete one first", UI.RED)
			return
		f = {"id": FLD.new_id(tac)}
		lib.append(f)
	f["name"] = fname.strip_edges() if fname.strip_edges() != "" else "My field %d" % lib.size()
	f["spots"] = spots.duplicate(true)
	f["pp"] = pp
	args["id"] = f.id
	var also = args.get("also", null)
	if also is Dictionary:
		also["fields"] = lib.duplicate(true)
	if args.get("on_save", null) is Callable:
		args.on_save.call(f.id)
	UI.toast("%s saved" % f.name, UI.GREEN)
	UI.main.back()


func _delete():
	var tac = _tac()
	var id = str(args.get("id", ""))
	UI.confirm("Delete this field?", "Phases and bowlers using it go back to Auto.", "Delete", func():
		FLD.lib(tac).assign(FLD.lib(tac).filter(func(x): return str(x.id) != id))
		for k in tac.get("field", {}):
			if str(tac.field[k]) == id:
				tac.field[k] = -1
		for k in tac.get("per", {}):
			if str(tac.per[k].get("field", "")) == id:
				tac.per[k]["field"] = -1
		var also = args.get("also", null)
		if also is Dictionary:
			also["fields"] = FLD.lib(tac).duplicate(true)
		UI.main.back(), true)


# ---------------------------------------------------------------- the picker used everywhere a field is chosen

static func pick(tac: Dictionary, pp: bool, cur, on_pick: Callable, also = null):
	UI.sheet("Choose a field", func(v):
		var opts = [[-1, "Auto", "Chosen from the match situation"]]
		for p in FLD.PRESETS:
			var note = p.note
			if pp and not p.pp:
				note += "  ·  men come up in the powerplay"
			opts.append([p.id, p.name, note])
		for f in tac.get("fields", []):
			opts.append([f.id, f.name, "Your field  ·  %d out" % FLD.count(f.spots).out])
		for o in opts:
			var on = str(o[0]) == str(cur) or (FLD.is_auto(o[0]) and FLD.is_auto(cur))
			var r = UI.panel(Color(UI.accent, 0.2) if on else Color(1, 1, 1, 0.04), 10, 12, 6, Color(UI.accent, 0.5) if on else Color(0, 0, 0, 0))
			var h = UI.hb(10)
			var tv = UI.vb(-3)
			tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			tv.add_child(UI.lbl_fill(o[1], 19, UI.TEXT, "semi"))
			tv.add_child(UI.lbl_fill(o[2], 14, UI.MUTED))
			h.add_child(tv)
			var val = o[0]
			if str(val).begins_with("c"):
				var ed = UI.chip("EDIT", Color(1, 1, 1, 0.08), UI.TEXT, 13)
				UI.tap(ed, func():
					UI.close_sheet()
					UI.main.open("field_edit", {"id": val, "pp": pp, "also": also}), true)
				h.add_child(ed)
			r.add_child(h)
			UI.tap(r, func():
				UI.close_sheet()
				on_pick.call(val))
			v.add_child(r)
		var start = cur if not FLD.is_auto(cur) else ("ring" if pp else "balanced")
		var after = func(id): on_pick.call(id)
		var make = func():
			UI.close_sheet()
			UI.main.open("field_edit", {"id": "", "pp": pp, "from": start, "also": also, "on_save": after})
		v.add_child(UI.btn("Make a new field", make, "secondary", "plus", 48)))
