extends RefCounted
# Language and currency pickers, shared by the title screen, the first launch and Settings.


static func apply_lang(code: String):
	UI.set_lang(code)
	G.settings["lang"] = code
	G.save_settings()
	if UI.main != null:
		UI.main.layout_direction = Control.LAYOUT_DIRECTION_RTL if UI.rtl() else Control.LAYOUT_DIRECTION_INHERITED
		UI.main.reskin()


static func lang_sheet(done := Callable()):
	UI.sheet("Language", func(v):
		var g = GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 10)
		g.add_theme_constant_override("v_separation", 10)
		for l in UI.LANGS:
			var on = l[0] == UI.lang
			var p = UI.panel(Color(UI.accent, 0.22) if on else Color(1, 1, 1, 0.05), 12, 16, 12, Color(UI.accent, 0.7) if on else UI.LINE)
			p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var h = UI.hb(10)
			h.add_child(UI.icon("globe", 24, UI.accent))
			var nl = Label.new()
			nl.text = l[1]
			var sf = UI.script_font(l[0])
			nl.add_theme_font_override("font", sf if sf != null else UI.fonts["semi"])
			nl.add_theme_font_size_override("font_size", 26)
			nl.add_theme_color_override("font_color", UI.TEXT)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(nl)
			if on:
				h.add_child(UI.icon("check", 22, UI.accent))
			p.add_child(h)
			var code = l[0]
			UI.tap(p, func():
				UI.close_sheet()
				apply_lang(code)
				if done.is_valid():
					done.call(), true)
			g.add_child(p)
		v.add_child(g)
		v.add_child(UI.wrap("Translations are new: player, team and ground names stay in English letters.", 17, UI.DIM)))


static func cur_sheet(done := Callable()):
	UI.sheet("Currency", func(v):
		var g = GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 10)
		g.add_theme_constant_override("v_separation", 8)
		for code in G.CURRENCIES:
			var C = G.CURRENCIES[code]
			var on = code == G.cur_code()
			var p = UI.panel(Color(UI.accent, 0.22) if on else Color(1, 1, 1, 0.05), 12, 14, 9, Color(UI.accent, 0.7) if on else UI.LINE)
			p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var h = UI.hb(10)
			h.add_child(UI.lbl(code, 22, UI.accent, "xbold"))
			h.add_child(UI.lbl_fill(C[2], 19, UI.TEXT, "semi"))
			var old = G.settings.get("cur", "INR")
			G.settings["cur"] = code
			var ex = G.money(1500000)
			G.settings["cur"] = old
			h.add_child(UI.lbl(ex, 17, UI.MUTED))
			p.add_child(h)
			var cc = code
			UI.tap(p, func():
				G.settings["cur"] = cc
				G.save_settings()
				UI.close_sheet()
				if UI.main != null:
					UI.main.reskin()
				if done.is_valid():
					done.call(), true)
			g.add_child(p)
		v.add_child(g))
