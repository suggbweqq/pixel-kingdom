extends Control
## Settings & Mobile Controls Customization Screen (persisted offline via SaveSystem).

var confirm_reset_panel: Control


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = load("res://assets/backgrounds/bg_w2_caverns.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	PixelTheme.style_panel(panel, PixelTheme.COL_PANEL, PixelTheme.COL_BORDER_GOLD, 28, 22)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var t := PixelTheme.make_label("SETTINGS & CONTROLS", 30, PixelTheme.COL_BORDER_GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)

	_add_slider_row(vb, "MUSIC VOLUME", "music_vol", 0.0, 1.0, 0.05, func(_v): AudioManager.apply_volumes())
	_add_slider_row(vb, "SFX VOLUME", "sfx_vol", 0.0, 1.0, 0.05, func(_v): AudioManager.play_sfx("coin"))
	_add_slider_row(vb, "TOUCH OPACITY", "touch_opacity", 0.25, 1.0, 0.05, func(_v): pass)
	_add_slider_row(vb, "TOUCH BUTTON SCALE", "touch_scale", 0.80, 1.25, 0.05, func(_v): pass)

	# Haptics toggle
	var hap := CheckButton.new()
	hap.text = "  HAPTIC VIBRATION (MOBILE)"
	hap.button_pressed = bool(SaveSystem.get_setting("haptics", true))
	hap.add_theme_font_size_override("font_size", 17)
	hap.toggled.connect(func(on): SaveSystem.set_setting("haptics", on); AudioManager.play_sfx("click"))
	vb.add_child(hap)

	# Desktop touch preview toggle
	var dtp := CheckButton.new()
	dtp.text = "  SHOW TOUCH CONTROLS IN 1P DESKTOP"
	dtp.button_pressed = bool(SaveSystem.get_setting("show_touch_on_desktop", false))
	dtp.add_theme_font_size_override("font_size", 17)
	dtp.toggled.connect(func(on): SaveSystem.set_setting("show_touch_on_desktop", on); AudioManager.play_sfx("click"))
	vb.add_child(dtp)

	var ctrl_info := PixelTheme.make_label(
		"PC KEYS  —  P1: A/D Move, W/Space Jump, Shift Run, F/J Act  |  P2: Arrows Move/Jump, Ctrl Run, K// Act",
		13, Color(0.75, 0.90, 1.0)
	)
	ctrl_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ctrl_info.autowrap_mode = TextServer.AUTOWRAP_WORD
	vb.add_child(ctrl_info)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)

	var b_back := Button.new()
	b_back.text = "< BACK TO MENU"
	PixelTheme.style_button(b_back, PixelTheme.COL_BTN_GREEN)
	b_back.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	hb.add_child(b_back)

	var b_rst := Button.new()
	b_rst.text = "RESET SAVE DATA"
	PixelTheme.style_button(b_rst, PixelTheme.COL_BTN_CORAL)
	b_rst.pressed.connect(func():
		AudioManager.play_sfx("click")
		confirm_reset_panel.visible = true
	)
	hb.add_child(b_rst)

	_build_confirm_reset()


func _add_slider_row(parent: VBoxContainer, label_txt: String, key: String, min_v: float, max_v: float, step_v: float, on_change: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)

	var lbl := PixelTheme.make_label(label_txt, 17, PixelTheme.COL_TEXT_CREAM)
	lbl.custom_minimum_size = Vector2(230, 0)
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.value = float(SaveSystem.get_setting(key, (min_v + max_v) * 0.5))
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sl)

	var val_lbl := PixelTheme.make_label("%d%%" % int(round(sl.value * 100.0)), 16, PixelTheme.COL_BORDER_GOLD)
	val_lbl.custom_minimum_size = Vector2(54, 0)
	row.add_child(val_lbl)

	sl.value_changed.connect(func(v):
		val_lbl.text = "%d%%" % int(round(v * 100.0))
		SaveSystem.set_setting(key, v)
		on_change.call(v)
	)


func _build_confirm_reset() -> void:
	confirm_reset_panel = Control.new()
	confirm_reset_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	confirm_reset_panel.visible = false
	add_child(confirm_reset_panel)

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.03, 0.08, 0.78)
	confirm_reset_panel.add_child(dim)

	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	confirm_reset_panel.add_child(cc)

	var p := PanelContainer.new()
	PixelTheme.style_panel(p, PixelTheme.COL_PANEL, Color(1.0, 0.35, 0.42), 26, 20)
	cc.add_child(p)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	p.add_child(vb)

	vb.add_child(PixelTheme.make_label("Erase all unlocked worlds, gems, and scores?", 18, PixelTheme.COL_TEXT_CREAM))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)

	var b_yes := Button.new(); b_yes.text = "YES, ERASE"
	PixelTheme.style_button(b_yes, PixelTheme.COL_BTN_CORAL)
	b_yes.pressed.connect(func():
		SaveSystem.reset_progress()
		AudioManager.play_sfx("hurt")
		confirm_reset_panel.visible = false
	)
	hb.add_child(b_yes)

	var b_no := Button.new(); b_no.text = "CANCEL"
	PixelTheme.style_button(b_no, PixelTheme.COL_BTN_GREEN)
	b_no.pressed.connect(func():
		AudioManager.play_sfx("click")
		confirm_reset_panel.visible = false
	)
	hb.add_child(b_no)
