extends CanvasLayer
## Modern Glossy Compact Game HUD — Phase 2 Overhaul.
## Matches premium navy-glass & gold pill layout:
##  - Left pill: Hero portrait + xLives + hearts
##  - Center pills: Gold Coin icon + count, Gem icon + count, WORLD W-L, SCORE, Clock + Timer
##  - Right: Sleek glossy blue Pause button
##  - Left edge: Real active power-up icon badges with live shrinking duration bars!
##  - Bottom center (2P Co-op): Compact P1/P2 mini cards with live form portrait & power bar!

signal pause_requested
signal resume_requested
signal restart_requested
signal next_level_requested
signal menu_requested
signal map_requested

var p1_portrait: TextureRect
var p1_lives_lbl: Label
var coins_lbl: Label
var gem_lbl: Label
var world_lbl: Label
var score_lbl: Label
var time_lbl: Label
var boss_panel: PanelContainer
var boss_name_lbl: Label
var boss_bar: ProgressBar
var power_badge_box: VBoxContainer
var coop_strip: HBoxContainer
var p1_mini_port: TextureRect
var p2_mini_port: TextureRect
var p1_mini_bar: ProgressBar
var p2_mini_bar: ProgressBar
var p1_mini_lbl: Label
var p2_mini_lbl: Label
var overlay_root: Control
var _tex_cache: Dictionary = {}
var _last_badge_sig: String = ""


func _ready() -> void:
	layer = 25
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_hud()


func _get_tex(path: String) -> Texture2D:
	if not _tex_cache.has(path) and ResourceLoader.exists(path):
		_tex_cache[path] = load(path)
	return _tex_cache.get(path, null)


func _make_pill(bg: Color = Color(0.06, 0.14, 0.30, 0.86), border: Color = Color(0.45, 0.78, 1.0, 0.90), rad: int = 16, px: int = 12, py: int = 5) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	sb.shadow_color = Color(0, 0, 0, 0.42)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _make_icon(path: String, sz: int = 24) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = _get_tex(path)
	tr.custom_minimum_size = Vector2(sz, sz)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return tr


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

	# ── TOP PILL BAR ──
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 10)
	vbox.add_child(top_row)

	# P1 Hero Portrait + Lives pill
	var life_pill := _make_pill(Color(0.06, 0.14, 0.30, 0.88), Color(0.45, 0.80, 1.0), 18, 10, 4)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 6)
	life_pill.add_child(lrow)
	p1_portrait = _make_icon("res://assets/sprites/portrait_sir_pip.png", 28)
	lrow.add_child(p1_portrait)
	lrow.add_child(_make_icon("res://assets/sprites/hud_heart.png", 18))
	p1_lives_lbl = PixelTheme.make_label("x5", 16, Color(1.0, 0.96, 0.90))
	lrow.add_child(p1_lives_lbl)
	top_row.add_child(life_pill)

	# Coins & Gems pill
	var col_pill := _make_pill(Color(0.06, 0.14, 0.30, 0.88), Color(1.0, 0.84, 0.32), 18, 12, 4)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 8)
	col_pill.add_child(crow)
	crow.add_child(_make_icon("res://assets/sprites/coin.png", 20))
	coins_lbl = PixelTheme.make_label("x00", 16, Color(1.0, 0.90, 0.32))
	crow.add_child(coins_lbl)
	crow.add_child(_make_icon("res://assets/sprites/royal_gem.png", 20))
	gem_lbl = PixelTheme.make_label("0/3", 16, Color(0.42, 0.92, 1.0))
	crow.add_child(gem_lbl)
	top_row.add_child(col_pill)

	var sp1 := Control.new(); sp1.size_flags_horizontal = Control.SIZE_EXPAND_FILL; top_row.add_child(sp1)

	# World pill
	var w_pill := _make_pill(Color(0.08, 0.16, 0.36, 0.90), Color(0.55, 0.82, 1.0), 16, 14, 4)
	world_lbl = PixelTheme.make_label("WORLD 1-1", 15, Color(1.0, 0.98, 0.90))
	w_pill.add_child(world_lbl)
	top_row.add_child(w_pill)

	# Score pill
	var s_pill := _make_pill(Color(0.08, 0.16, 0.36, 0.90), Color(1.0, 0.84, 0.32), 16, 14, 4)
	score_lbl = PixelTheme.make_label("SCORE 0000000", 15, Color(1.0, 0.94, 0.72))
	s_pill.add_child(score_lbl)
	top_row.add_child(s_pill)

	# Timer pill
	var t_pill := _make_pill(Color(0.06, 0.14, 0.30, 0.88), Color(0.55, 0.82, 1.0), 18, 12, 4)
	var trow := HBoxContainer.new()
	trow.add_theme_constant_override("separation", 6)
	t_pill.add_child(trow)
	trow.add_child(_make_icon("res://assets/sprites/hud_clock.png", 20))
	time_lbl = PixelTheme.make_label("260", 16, Color(1.0, 0.96, 0.82))
	trow.add_child(time_lbl)
	top_row.add_child(t_pill)

	# Glossy blue circular Pause button
	var pause_btn := Button.new()
	pause_btn.text = "||"
	pause_btn.custom_minimum_size = Vector2(44, 42)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.14, 0.42, 0.88, 0.94)
	psb.border_color = Color(0.76, 0.92, 1.0)
	psb.set_border_width_all(2)
	psb.set_corner_radius_all(22)
	psb.shadow_color = Color(0, 0, 0, 0.45)
	psb.shadow_size = 4
	pause_btn.add_theme_stylebox_override("normal", psb)
	pause_btn.add_theme_stylebox_override("hover", psb)
	pause_btn.add_theme_stylebox_override("pressed", psb)
	pause_btn.add_theme_color_override("font_color", Color.WHITE)
	pause_btn.add_theme_font_size_override("font_size", 16)
	pause_btn.focus_mode = Control.FOCUS_NONE
	pause_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		pause_requested.emit()
	)
	top_row.add_child(pause_btn)

	# ── BOSS HP BAR ──
	boss_panel = _make_pill(Color(0.24, 0.05, 0.10, 0.90), Color(1.0, 0.36, 0.28), 14, 14, 6)
	boss_panel.visible = false
	vbox.add_child(boss_panel)
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", 12)
	boss_panel.add_child(brow)
	boss_name_lbl = PixelTheme.make_label("BOSS", 15, Color(1.0, 0.86, 0.35))
	brow.add_child(boss_name_lbl)
	boss_bar = ProgressBar.new()
	boss_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	boss_bar.custom_minimum_size = Vector2(200, 16)
	boss_bar.show_percentage = false
	var f_sb := StyleBoxFlat.new()
	f_sb.bg_color = Color(0.96, 0.24, 0.28)
	f_sb.set_corner_radius_all(6)
	boss_bar.add_theme_stylebox_override("fill", f_sb)
	brow.add_child(boss_bar)

	# ── LEFT-EDGE ACTIVE POWER-UP BADGES ──
	power_badge_box = VBoxContainer.new()
	power_badge_box.position = Vector2(14, 66)
	power_badge_box.add_theme_constant_override("separation", 6)
	add_child(power_badge_box)

	# ── BOTTOM-CENTER 2P CO-OP MINI PORTRAIT STRIP ──
	var bcenter := CenterContainer.new()
	bcenter.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bcenter.offset_top = -76
	bcenter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bcenter)

	var c_pill := _make_pill(Color(0.06, 0.12, 0.26, 0.82), Color(0.50, 0.78, 1.0, 0.85), 14, 10, 6)
	coop_strip = HBoxContainer.new()
	coop_strip.add_theme_constant_override("separation", 16)
	c_pill.add_child(coop_strip)

	# P1 card
	var p1_vb := VBoxContainer.new(); p1_vb.add_theme_constant_override("separation", 2)
	var p1_hr := HBoxContainer.new(); p1_hr.add_theme_constant_override("separation", 4)
	p1_mini_port = _make_icon("res://assets/sprites/portrait_sir_pip.png", 24)
	p1_hr.add_child(p1_mini_port)
	p1_mini_lbl = PixelTheme.make_label("P1 ♥5", 13, Color(0.45, 0.88, 1.0))
	p1_hr.add_child(p1_mini_lbl)
	p1_vb.add_child(p1_hr)
	p1_mini_bar = _make_mini_bar(Color(0.28, 0.76, 1.0))
	p1_vb.add_child(p1_mini_bar)
	coop_strip.add_child(p1_vb)

	# P2 card
	var p2_vb := VBoxContainer.new(); p2_vb.add_theme_constant_override("separation", 2)
	var p2_hr := HBoxContainer.new(); p2_hr.add_theme_constant_override("separation", 4)
	p2_mini_port = _make_icon("res://assets/sprites/portrait_lyra.png", 24)
	p2_hr.add_child(p2_mini_port)
	p2_mini_lbl = PixelTheme.make_label("P2 ♥5", 13, Color(1.0, 0.56, 0.45))
	p2_hr.add_child(p2_mini_lbl)
	p2_vb.add_child(p2_hr)
	p2_mini_bar = _make_mini_bar(Color(1.0, 0.45, 0.42))
	p2_vb.add_child(p2_mini_bar)
	coop_strip.add_child(p2_vb)

	c_pill.visible = (GameState.mode == GameState.GameMode.LOCAL_COOP)
	bcenter.add_child(c_pill)

	overlay_root = Control.new()
	overlay_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_root.visible = false
	add_child(overlay_root)


func _make_mini_bar(col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(72, 6)
	pb.show_percentage = false
	pb.max_value = 100.0
	pb.value = 100.0
	var fs := StyleBoxFlat.new(); fs.bg_color = col; fs.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("fill", fs)
	return pb


func update_stats(p1: Node, p2: Node, time_left: float) -> void:
	if p1 and p1.has_method("get_portrait_path"):
		p1_portrait.texture = _get_tex(p1.get_portrait_path())
		p1_mini_port.texture = p1_portrait.texture
	var form_tag := ""
	if p1 and p1.has_method("get_form_name"):
		form_tag = " " + str(p1.get_form_name())
	p1_lives_lbl.text = "x%d%s" % [GameState.p1_lives, form_tag]
	coins_lbl.text = "x%02d" % GameState.shared_coins

	var gc := 0
	for g in GameState.level_gems_collected:
		if g: gc += 1
	gem_lbl.text = "%d/3" % gc
	world_lbl.text = "WORLD %d-%d" % [GameState.current_world, GameState.current_level]
	score_lbl.text = "SCORE %07d" % GameState.shared_score
	time_lbl.text = "%03d" % maxi(0, int(ceil(time_left)))

	# Rebuild compact left-edge active power-up icon badges cleanly when changed!
	if p1 and p1.has_method("get_active_power_badges"):
		var badges: Array[Dictionary] = p1.get_active_power_badges()
		var sig := ""
		for b in badges:
			sig += str(b["id"]) + str(b["label"]) + ","
		if sig != _last_badge_sig:
			_last_badge_sig = sig
			for c in power_badge_box.get_children():
				c.queue_free()
			for b in badges:
				var bp := _make_pill(Color(0.06, 0.14, 0.30, 0.84), b["color"], 12, 8, 4)
				var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 6)
				bp.add_child(hb)
				hb.add_child(_make_icon(str(b["icon"]), 22))
				var rvb := VBoxContainer.new(); rvb.add_theme_constant_override("separation", 1)
				rvb.add_child(PixelTheme.make_label(str(b["label"]), 12, Color.WHITE))
				var bar := _make_mini_bar(b["color"])
				bar.custom_minimum_size = Vector2(44, 4)
				bar.value = float(b["ratio"]) * 100.0
				rvb.add_child(bar)
				hb.add_child(rvb)
				power_badge_box.add_child(bp)

	# 2P Co-op mini card updates
	if coop_strip.get_parent():
		coop_strip.get_parent().visible = (GameState.mode == GameState.GameMode.LOCAL_COOP)
	if GameState.mode == GameState.GameMode.LOCAL_COOP:
		p1_mini_lbl.text = "P1 ♥%d" % GameState.p1_lives
		p2_mini_lbl.text = "P2 ♥%d" % GameState.p2_lives
		p1_mini_bar.value = 100.0 if (p1 and not p1.is_dead) else 0.0
		p2_mini_bar.value = 100.0 if (p2 and not p2.is_dead) else 0.0
		if p2 and p2.has_method("get_portrait_path"):
			p2_mini_port.texture = _get_tex(p2.get_portrait_path())


func set_boss_hp(cur: int, max_v: int, bname: String) -> void:
	boss_panel.visible = (cur > 0)
	boss_name_lbl.text = "BOSS: " + bname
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
	dim.color = Color(0.03, 0.06, 0.14, 0.72)
	overlay_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(450, 0)
	PixelTheme.style_panel(panel, Color(0.08, 0.15, 0.30, 0.96), PixelTheme.COL_BORDER_GOLD, 28, 22)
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
