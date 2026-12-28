extends Control
## World Select (8 Worlds) & Level Select (8 Levels per World = 64 Unique Levels).

var selected_world: int = 1
var level_grid: GridContainer
var world_title_lbl: Label
var world_buttons: Array[Button] = []
var bg_rect: TextureRect
var mode_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	selected_world = clampi(GameState.current_world, 1, 8)
	AudioManager.play_music("music_menu", true)

	bg_rect = TextureRect.new()
	bg_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg_rect.modulate = Color(0.75, 0.78, 0.90)
	add_child(bg_rect)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	margin.add_child(vb)

	# Header bar
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	vb.add_child(hdr)

	var back_btn := Button.new()
	back_btn.text = "< MENU"
	PixelTheme.style_button(back_btn, PixelTheme.COL_BTN_CORAL, PixelTheme.COL_BORDER_GOLD, 16)
	back_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	)
	hdr.add_child(back_btn)

	world_title_lbl = PixelTheme.make_label("WORLD 1: GREEN HILLS", 26, PixelTheme.COL_BORDER_GOLD)
	world_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr.add_child(world_title_lbl)

	mode_btn = Button.new()
	_refresh_mode_btn()
	mode_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.mode = GameState.GameMode.LOCAL_COOP if GameState.mode == GameState.GameMode.SINGLE_PLAYER else GameState.GameMode.SINGLE_PLAYER
		_refresh_mode_btn()
	)
	hdr.add_child(mode_btn)

	# 8 World selector tabs
	var wbar := GridContainer.new()
	wbar.columns = 8
	wbar.add_theme_constant_override("h_separation", 8)
	vb.add_child(wbar)

	for w in range(1, 9):
		var wb := Button.new()
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var unlocked := SaveSystem.is_world_unlocked(w)
		wb.text = "W%d" % w if unlocked else "W%d 🔒" % w
		wb.custom_minimum_size = Vector2(0, 44)
		var wi := w
		wb.pressed.connect(func():
			AudioManager.play_sfx("click")
			selected_world = wi
			_refresh_levels()
		)
		wbar.add_child(wb)
		world_buttons.append(wb)

	# Level grid panel (8 levels per world!)
	var panel := PanelContainer.new()
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	PixelTheme.style_panel(panel, Color(0.08, 0.12, 0.24, 0.88), PixelTheme.COL_BORDER_GOLD, 18, 16)
	vb.add_child(panel)

	level_grid = GridContainer.new()
	level_grid.columns = 4
	level_grid.add_theme_constant_override("h_separation", 14)
	level_grid.add_theme_constant_override("v_separation", 14)
	panel.add_child(level_grid)

	_refresh_levels()


func _refresh_mode_btn() -> void:
	if GameState.mode == GameState.GameMode.LOCAL_COOP:
		mode_btn.text = "MODE: 2P CO-OP"
		PixelTheme.style_button(mode_btn, PixelTheme.COL_BTN_PRIMARY, PixelTheme.COL_BORDER_CYAN, 15)
	else:
		mode_btn.text = "MODE: 1P SOLO"
		PixelTheme.style_button(mode_btn, PixelTheme.COL_BTN_GREEN, PixelTheme.COL_BORDER_GOLD, 15)


func _refresh_levels() -> void:
	var winfo := LevelDB.get_world(selected_world)
	world_title_lbl.text = "WORLD %d: %s" % [selected_world, str(winfo["name"])]
	bg_rect.texture = load(str(winfo["bg"]))

	for i in range(world_buttons.size()):
		var w := i + 1
		var acc: Color = LevelDB.get_world(w)["accent"]
		var is_sel := (w == selected_world)
		var unlocked := SaveSystem.is_world_unlocked(w)
		var bg := acc.darkened(0.18 if is_sel else 0.55) if unlocked else Color(0.18, 0.20, 0.28)
		PixelTheme.style_button(world_buttons[i], bg, PixelTheme.COL_BORDER_GOLD if is_sel else Color(0.7, 0.8, 0.9, 0.6), 16)

	for c in level_grid.get_children():
		c.queue_free()

	var w_acc: Color = winfo["accent"]
	for lvl in range(1, 9):
		var unlocked := SaveSystem.is_level_unlocked(selected_world, lvl)
		var done := SaveSystem.is_level_completed(selected_world, lvl)
		var gems := SaveSystem.get_level_gems(selected_world, lvl)
		var gc := 0
		for g in gems:
			if g:
				gc += 1
		var hs := SaveSystem.get_high_score(selected_world, lvl)
		var is_boss := (lvl == 8)
		var lname := LevelDB.get_level_name(selected_world, lvl)

		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var mark := "★ BOSS" if is_boss else ("✓ CLEAR" if done else ("PLAY" if unlocked else "LOCKED"))
		btn.text = "%d-%d  %s\n%s\nGEM %d/3  |  HI %d" % [selected_world, lvl, mark, lname, gc, hs]
		btn.disabled = not unlocked
		var bg := Color(0.66, 0.16, 0.24) if is_boss else (w_acc.darkened(0.32) if done else w_acc.darkened(0.52))
		PixelTheme.style_button(btn, bg, PixelTheme.COL_BORDER_GOLD if (is_boss or done) else Color(0.85, 0.92, 1.0, 0.7), 15)
		var tw := selected_world
		var tl := lvl
		btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameState.reset_run_for_level(tw, tl, false)
			get_tree().change_scene_to_file("res://scenes/game/game.tscn")
		)
		level_grid.add_child(btn)
