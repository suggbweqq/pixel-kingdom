extends CanvasLayer
## Crisp top retro HUD, Boss HP bar, Pause Menu, Stage Clear, Game Over & Final Victory screens.

signal pause_requested
signal resume_requested
signal restart_requested
signal next_level_requested
signal menu_requested
signal map_requested

var top_bar: PanelContainer
var p1_label: Label
var p2_label: Label
var coins_label: Label
var world_label: Label
var time_label: Label
var gem_label: Label
var boss_panel: PanelContainer
var boss_name_label: Label
var boss_bar: ProgressBar
var overlay_root: Control


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_hud()


func _build_hud() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 8)
	add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	top_bar = PanelContainer.new()
	PixelTheme.style_panel(top_bar, Color(0.06, 0.09, 0.19, 0.82), Color(1.0, 0.85, 0.30, 0.85), 14, 6)
	vbox.add_child(top_bar)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	top_bar.add_child(row)

	p1_label = PixelTheme.make_label("P1 ♥5", 16, Color(0.45, 0.86, 1.0))
	row.add_child(p1_label)

	p2_label = PixelTheme.make_label("P2 ♥5", 16, Color(1.0, 0.56, 0.45))
	p2_label.visible = (GameState.mode == GameState.GameMode.LOCAL_COOP)
	row.add_child(p2_label)

	var sp1 := Control.new()
	sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(sp1)

	coins_label = PixelTheme.make_label("COIN x00", 16, Color(1.0, 0.88, 0.25))
	row.add_child(coins_label)

	gem_label = PixelTheme.make_label("GEM 0/3", 16, Color(0.35, 0.92, 1.0))
	row.add_child(gem_label)

	world_label = PixelTheme.make_label("1-1", 16, PixelTheme.COL_TEXT_CREAM)
	row.add_child(world_label)

	time_label = PixelTheme.make_label("TIME 260", 16, Color(1.0, 0.94, 0.72))
	row.add_child(time_label)

	var pause_btn := Button.new()
	pause_btn.text = "||"
	PixelTheme.style_button(pause_btn, Color(0.20, 0.26, 0.46), PixelTheme.COL_BORDER_GOLD, 16)
	pause_btn.custom_minimum_size = Vector2(46, 32)
	pause_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		pause_requested.emit()
	)
	row.add_child(pause_btn)

	# Boss HP bar (hidden until boss activates!)
	boss_panel = PanelContainer.new()
	PixelTheme.style_panel(boss_panel, Color(0.18, 0.06, 0.10, 0.88), Color(1.0, 0.36, 0.28, 0.95), 14, 6)
	boss_panel.visible = false
	vbox.add_child(boss_panel)

	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	boss_panel.add_child(brow)
	boss_name_label = PixelTheme.make_label("BOSS", 15, Color(1.0, 0.85, 0.35))
	brow.add_child(boss_name_label)
	boss_bar = ProgressBar.new()
	boss_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_bar.custom_minimum_size = Vector2(200, 18)
	boss_bar.show_percentage = false
	var fill_sb := StyleBoxFlat.new()
	fill_sb.bg_color = Color(0.95, 0.24, 0.28)
	fill_sb.set_corner_radius_all(4)
	boss_bar.add_theme_stylebox_override("fill", fill_sb)
	brow.add_child(boss_bar)

	overlay_root = Control.new()
	overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_root.visible = false
	add_child(overlay_root)


func update_stats(p1: Node, p2: Node, time_left: float) -> void:
	var p1_tags := ""
	if p1 and p1.has_method("get_active_timers_summary"):
		var arr: Array[String] = p1.get_active_timers_summary()
		if not arr.is_empty():
			p1_tags = " [" + " ".join(arr) + "]"
	p1_label.text = "P1 ♥%d  %d%s" % [GameState.p1_lives, GameState.p1_score, p1_tags]

	p2_label.visible = (GameState.mode == GameState.GameMode.LOCAL_COOP)
	if p2_label.visible:
		var p2_tags := ""
		if p2 and p2.has_method("get_active_timers_summary"):
			var arr2: Array[String] = p2.get_active_timers_summary()
			if not arr2.is_empty():
				p2_tags = " [" + " ".join(arr2) + "]"
		p2_label.text = "P2 ♥%d  %d%s" % [GameState.p2_lives, GameState.p2_score, p2_tags]

	coins_label.text = "COIN x%02d" % GameState.shared_coins
	var gc := 0
	for g in GameState.level_gems_collected:
		if g:
			gc += 1
	gem_label.text = "GEM %d/3" % gc
	world_label.text = "W%d-%d" % [GameState.current_world, GameState.current_level]
	time_label.text = "TIME %03d" % maxi(0, int(ceil(time_left)))


func set_boss_hp(cur: int, max_v: int, bname: String) -> void:
	boss_panel.visible = (cur > 0)
	boss_name_label.text = "BOSS: " + bname
	boss_bar.max_value = max_v
	boss_bar.value = cur


func clear_overlay() -> void:
	for c in overlay_root.get_children():
		c.queue_free()
	overlay_root.visible = false


func _make_modal(title: String, title_col: Color) -> VBoxContainer:
	clear_overlay()
	overlay_root.visible = true

	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.04, 0.10, 0.72)
	overlay_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	PixelTheme.style_panel(panel, PixelTheme.COL_PANEL, PixelTheme.COL_BORDER_GOLD, 28, 22)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(vb)

	var t := PixelTheme.make_label(title, 30, title_col)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(t)
	return vb


func show_pause() -> void:
	var vb := _make_modal("PAUSED", PixelTheme.COL_BORDER_GOLD)
	var b_res := Button.new(); b_res.text = "RESUME"
	PixelTheme.style_button(b_res, PixelTheme.COL_BTN_GREEN)
	b_res.pressed.connect(func(): AudioManager.play_sfx("click"); resume_requested.emit())
	vb.add_child(b_res)

	var b_rst := Button.new(); b_rst.text = "RESTART LEVEL"
	PixelTheme.style_button(b_rst, PixelTheme.COL_BTN_PRIMARY)
	b_rst.pressed.connect(func(): AudioManager.play_sfx("click"); restart_requested.emit())
	vb.add_child(b_rst)

	var b_map := Button.new(); b_map.text = "WORLD MAP"
	PixelTheme.style_button(b_map, PixelTheme.COL_BTN_GOLD)
	b_map.pressed.connect(func(): AudioManager.play_sfx("click"); map_requested.emit())
	vb.add_child(b_map)

	var b_menu := Button.new(); b_menu.text = "MAIN MENU"
	PixelTheme.style_button(b_menu, PixelTheme.COL_BTN_CORAL)
	b_menu.pressed.connect(func(): AudioManager.play_sfx("click"); menu_requested.emit())
	vb.add_child(b_menu)


func show_stage_clear(title_text: String, gems_cnt: int, time_bonus: int, total_score: int, is_final: bool) -> void:
	var vb := _make_modal("CROWN RECLAIMED!" if is_final else "STAGE CLEAR!", Color(1.0, 0.90, 0.30))
	var sub := PixelTheme.make_label(title_text, 18, PixelTheme.COL_TEXT_CREAM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	if is_final:
		var fin := PixelTheme.make_label("You defeated the Cinder King and saved Pixel Kingdom!", 16, Color(0.55, 0.95, 1.0))
		fin.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fin.autowrap_mode = TextServer.AUTOWRAP_WORD
		vb.add_child(fin)

	var info := PixelTheme.make_label("GEMS: %d/3   TIME BONUS: +%d\nSCORE: %d   COINS: %d" % [gems_cnt, time_bonus, total_score, GameState.shared_coins], 18, Color(0.95, 0.92, 0.72))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(info)

	if not is_final:
		var b_next := Button.new(); b_next.text = "NEXT LEVEL"
		PixelTheme.style_button(b_next, PixelTheme.COL_BTN_GREEN)
		b_next.pressed.connect(func(): AudioManager.play_sfx("click"); next_level_requested.emit())
		vb.add_child(b_next)

	var b_map := Button.new(); b_map.text = "WORLD MAP"
	PixelTheme.style_button(b_map, PixelTheme.COL_BTN_PRIMARY)
	b_map.pressed.connect(func(): AudioManager.play_sfx("click"); map_requested.emit())
	vb.add_child(b_map)

	var b_menu := Button.new(); b_menu.text = "MAIN MENU"
	PixelTheme.style_button(b_menu, PixelTheme.COL_BTN_GOLD)
	b_menu.pressed.connect(func(): AudioManager.play_sfx("click"); menu_requested.emit())
	vb.add_child(b_menu)


func show_game_over() -> void:
	var vb := _make_modal("GAME OVER", Color(1.0, 0.36, 0.42))
	var info := PixelTheme.make_label("SCORE: %d   WORLD %d-%d" % [GameState.shared_score, GameState.current_world, GameState.current_level], 18, PixelTheme.COL_TEXT_CREAM)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(info)

	var b_retry := Button.new(); b_retry.text = "RETRY LEVEL"
	PixelTheme.style_button(b_retry, PixelTheme.COL_BTN_GREEN)
	b_retry.pressed.connect(func(): AudioManager.play_sfx("click"); restart_requested.emit())
	vb.add_child(b_retry)

	var b_map := Button.new(); b_map.text = "WORLD MAP"
	PixelTheme.style_button(b_map, PixelTheme.COL_BTN_PRIMARY)
	b_map.pressed.connect(func(): AudioManager.play_sfx("click"); map_requested.emit())
	vb.add_child(b_map)

	var b_menu := Button.new(); b_menu.text = "MAIN MENU"
	PixelTheme.style_button(b_menu, PixelTheme.COL_BTN_CORAL)
	b_menu.pressed.connect(func(): AudioManager.play_sfx("click"); menu_requested.emit())
	vb.add_child(b_menu)
