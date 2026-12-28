extends Control
## Main Menu with Single Player, Local 2P Co-op, Character Select modal, World Map, and Settings.

var char_modal: Control
var p1_btn: Button
var p2_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	AudioManager.play_music("music_menu", true)

	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.texture = load("res://assets/backgrounds/bg_w1_far.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(bg)

	var mid := TextureRect.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.texture = load("res://assets/backgrounds/bg_w1_mid.png")
	mid.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mid.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mid.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(mid)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.04, 0.09, 0.22, 0.30)
	add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 42)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)

	var root_hb := HBoxContainer.new()
	root_hb.add_theme_constant_override("separation", 36)
	root_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(root_hb)

	# Left column: Crown Emblem + Title + Progress Stats
	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	left_vb.add_theme_constant_override("separation", 10)
	root_hb.add_child(left_vb)

	var logo := TextureRect.new()
	logo.texture = load("res://assets/icons/splash_logo.png")
	logo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	logo.custom_minimum_size = Vector2(260, 150)
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	left_vb.add_child(logo)

	var title := PixelTheme.make_label("PIXEL KINGDOM", 44, PixelTheme.COL_BORDER_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_vb.add_child(title)

	var sub := PixelTheme.make_label("THE LOST CROWN", 22, Color(1, 0.98, 0.92))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_vb.add_child(sub)

	var stats_panel := PanelContainer.new()
	PixelTheme.style_panel(stats_panel, Color(0.08, 0.12, 0.25, 0.85), PixelTheme.COL_BORDER_CYAN, 16, 10)
	left_vb.add_child(stats_panel)

	var stats_lbl := PixelTheme.make_label(
		"LEVELS: %d/64   |   GEMS: %d/192   |   WORLDS: %d/8" % [
			SaveSystem.get_completed_count(),
			SaveSystem.get_total_gems(),
			int(SaveSystem.data.get("unlocked_world", 1))
		],
		15,
		Color(0.85, 0.95, 1.0)
	)
	stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_panel.add_child(stats_lbl)

	# Right column: Working Menu Buttons
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(400, 0)
	right_panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	PixelTheme.style_panel(right_panel, PixelTheme.COL_PANEL, PixelTheme.COL_BORDER_GOLD, 24, 22)
	root_hb.add_child(right_panel)

	var btn_vb := VBoxContainer.new()
	btn_vb.add_theme_constant_override("separation", 12)
	right_panel.add_child(btn_vb)

	var b_sp := Button.new()
	b_sp.text = "PLAY  (SINGLE PLAYER)"
	b_sp.custom_minimum_size = Vector2(0, 52)
	PixelTheme.style_button(b_sp, PixelTheme.COL_BTN_GREEN, Color(1, 0.96, 0.82), 20)
	b_sp.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.start_new_session(GameState.GameMode.SINGLE_PLAYER, int(SaveSystem.data.get("unlocked_world", 1)), 1)
		get_tree().change_scene_to_file("res://scenes/main/world_map.tscn")
	)
	btn_vb.add_child(b_sp)

	var b_coop := Button.new()
	b_coop.text = "LOCAL 2-PLAYER CO-OP"
	b_coop.custom_minimum_size = Vector2(0, 52)
	PixelTheme.style_button(b_coop, PixelTheme.COL_BTN_PRIMARY, PixelTheme.COL_BORDER_CYAN, 20)
	b_coop.pressed.connect(func():
		AudioManager.play_sfx("click")
		GameState.start_new_session(GameState.GameMode.LOCAL_COOP, 1, 1)
		get_tree().change_scene_to_file("res://scenes/main/world_map.tscn")
	)
	btn_vb.add_child(b_coop)

	var b_char := Button.new()
	b_char.text = "CHARACTERS  (%s / %s)" % [GameState.get_char_stats(GameState.p1_char)["name"], GameState.get_char_stats(GameState.p2_char)["name"]]
	b_char.custom_minimum_size = Vector2(0, 46)
	PixelTheme.style_button(b_char, PixelTheme.COL_BTN_GOLD, Color(1, 0.96, 0.82), 18)
	b_char.pressed.connect(func():
		AudioManager.play_sfx("click")
		_open_char_select(b_char)
	)
	btn_vb.add_child(b_char)

	var b_map := Button.new()
	b_map.text = "WORLD MAP  (64 LEVELS)"
	b_map.custom_minimum_size = Vector2(0, 46)
	PixelTheme.style_button(b_map, Color(0.32, 0.36, 0.72), PixelTheme.COL_BORDER_GOLD, 18)
	b_map.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/main/world_map.tscn")
	)
	btn_vb.add_child(b_map)

	var b_set := Button.new()
	b_set.text = "SETTINGS & CONTROLS"
	b_set.custom_minimum_size = Vector2(0, 46)
	PixelTheme.style_button(b_set, Color(0.24, 0.30, 0.44), Color(0.75, 0.85, 1.0), 18)
	b_set.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/main/settings.tscn")
	)
	btn_vb.add_child(b_set)

	var foot := PixelTheme.make_label("100% OFFLINE  •  ARM64  •  8 WORLDS  •  8 BOSSES", 12, PixelTheme.COL_TEXT_DIM)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn_vb.add_child(foot)

	char_modal = Control.new()
	char_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	char_modal.visible = false
	add_child(char_modal)


func _open_char_select(owner_btn: Button) -> void:
	for c in char_modal.get_children():
		c.queue_free()
	char_modal.visible = true

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.12, 0.78)
	char_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	char_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(560, 0)
	PixelTheme.style_panel(panel, PixelTheme.COL_PANEL, PixelTheme.COL_BORDER_GOLD, 26, 20)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)

	var t := PixelTheme.make_label("CHOOSE HEROES", 28, PixelTheme.COL_BORDER_GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(hb)

	p1_btn = _make_char_card(1, GameState.p1_char)
	p2_btn = _make_char_card(2, GameState.p2_char)
	hb.add_child(p1_btn)
	hb.add_child(p2_btn)

	var hint := PixelTheme.make_label("Tap P1 or P2 card to swap between SIR PIP and LYRA", 14, PixelTheme.COL_TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)

	var b_done := Button.new()
	b_done.text = "SAVE & CLOSE"
	PixelTheme.style_button(b_done, PixelTheme.COL_BTN_GREEN)
	b_done.pressed.connect(func():
		AudioManager.play_sfx("click")
		SaveSystem.save_game()
		owner_btn.text = "CHARACTERS  (%s / %s)" % [GameState.get_char_stats(GameState.p1_char)["name"], GameState.get_char_stats(GameState.p2_char)["name"]]
		char_modal.visible = false
	)
	vb.add_child(b_done)


func _make_char_card(pid: int, cid: String) -> Button:
	var st := GameState.get_char_stats(cid)
	var b := Button.new()
	b.custom_minimum_size = Vector2(230, 128)
	b.text = "PLAYER %d\n%s\n%s" % [pid, str(st["name"]), str(st["perk"])]
	PixelTheme.style_button(b, (st["accent"] as Color).darkened(0.35), PixelTheme.COL_BORDER_GOLD, 16)
	b.pressed.connect(func():
		AudioManager.play_sfx("click")
		if pid == 1:
			GameState.p1_char = GameState.CHAR_LYRA if GameState.p1_char == GameState.CHAR_SIR_PIP else GameState.CHAR_SIR_PIP
			var ns := GameState.get_char_stats(GameState.p1_char)
			b.text = "PLAYER 1\n%s\n%s" % [str(ns["name"]), str(ns["perk"])]
			PixelTheme.style_button(b, (ns["accent"] as Color).darkened(0.35), PixelTheme.COL_BORDER_GOLD, 16)
		else:
			GameState.p2_char = GameState.CHAR_LYRA if GameState.p2_char == GameState.CHAR_SIR_PIP else GameState.CHAR_SIR_PIP
			var ns2 := GameState.get_char_stats(GameState.p2_char)
			b.text = "PLAYER 2\n%s\n%s" % [str(ns2["name"]), str(ns2["perk"])]
			PixelTheme.style_button(b, (ns2["accent"] as Color).darkened(0.35), PixelTheme.COL_BORDER_GOLD, 16)
	)
	return b
