extends CanvasLayer
## Modern Premium Circular Glossy Multitouch Controls — Phase 3 Overhaul (v3.0.0).
## VISIBLY LARGER buttons, lifted HIGHER UP away from bottom screen edge!
## True simultaneous multitouch via finger event.index tracking for BOTH 1P & Local 2P Co-op.
## Action button clearly lights up with glowing FLAME icon in FIRE form and dims cleanly when locked.

var buttons: Array[Dictionary] = []
var active_touches: Dictionary = {}
var draw_node: Control
var controls_visible: bool = true
var btn_opacity: float = 0.88
var btn_scale: float = 1.0
var p1_action_mode: String = "locked" # "locked" or "fire"
var p2_action_mode: String = "locked"


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_PAUSABLE
	draw_node = Control.new()
	draw_node.set_anchors_preset(Control.PRESET_FULL_RECT)
	draw_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	draw_node.draw.connect(_on_draw_controls)
	add_child(draw_node)
	refresh_settings()
	get_viewport().size_changed.connect(_rebuild_layout)


func set_player_action_modes(m1: String, m2: String) -> void:
	if p1_action_mode != m1 or p2_action_mode != m2:
		p1_action_mode = m1
		p2_action_mode = m2
		if draw_node:
			draw_node.queue_redraw()


func refresh_settings() -> void:
	btn_opacity = float(SaveSystem.get_setting("touch_opacity", 0.88))
	# Prevent shrinking controls too small on smaller phones!
	btn_scale = maxf(0.92, float(SaveSystem.get_setting("touch_scale", 1.0)))
	var is_mobile := OS.has_feature("mobile")
	var show_desk := bool(SaveSystem.get_setting("show_touch_on_desktop", false))
	controls_visible = is_mobile or show_desk or (GameState.mode == GameState.GameMode.LOCAL_COOP)
	visible = controls_visible
	_rebuild_layout()


func _rebuild_layout() -> void:
	buttons.clear()
	active_touches.clear()
	GameState.clear_touch_inputs()

	var vp := get_viewport().get_visible_rect().size
	var w := vp.x
	var h := vp.y
	var s := btn_scale

	if GameState.mode == GameState.GameMode.LOCAL_COOP:
		# LARGER comfortable circular controls, lifted cleanly UP off the bottom edge!
		var r_dir := 44.0 * s   # 88px diameter (up from 68px!)
		var r_act := 40.0 * s   # 80px diameter (up from 60px!)
		var r_jmp := 48.0 * s   # 96px diameter (up from 76px!)
		var by := h - r_jmp - 52.0  # Lifted 52px above bottom boundary!
		var uy := by - r_jmp - r_act - 16.0
		var p1_rim := Color(0.32, 0.78, 1.0)
		var p2_rim := Color(1.0, 0.45, 0.48)

		# Player 1 (Left Half)
		_add_circle(Vector2(68.0 * s, by), r_dir, 1, "left", "", p1_rim)
		_add_circle(Vector2(170.0 * s, by), r_dir, 1, "right", "", p1_rim)
		_add_circle(Vector2(282.0 * s, by), r_jmp, 1, "jump", "JUMP", Color(0.36, 0.88, 0.56))
		_add_circle(Vector2(218.0 * s, uy), r_act, 1, "run", "RUN", p1_rim)
		_add_circle(Vector2(314.0 * s, uy), r_act, 1, "action", "FIRE", Color(1.0, 0.58, 0.18))

		# Player 2 (Right Half — mirrored)
		_add_circle(Vector2(w - 68.0 * s, by), r_dir, 2, "right", "", p2_rim)
		_add_circle(Vector2(w - 170.0 * s, by), r_dir, 2, "left", "", p2_rim)
		_add_circle(Vector2(w - 282.0 * s, by), r_jmp, 2, "jump", "JUMP", Color(0.36, 0.88, 0.56))
		_add_circle(Vector2(w - 218.0 * s, uy), r_act, 2, "run", "RUN", p2_rim)
		_add_circle(Vector2(w - 314.0 * s, uy), r_act, 2, "action", "FIRE", Color(1.0, 0.58, 0.18))
	else:
		# Single Player: SUBSTANTIALLY LARGER circular controls positioned HIGHER UP!
		var r_dir := 56.0 * s   # 112px diameter (up from 88px!)
		var r_run := 48.0 * s   # 96px diameter  (up from 76px!)
		var r_act := 50.0 * s   # 100px diameter (up from 80px!)
		var r_jmp := 60.0 * s   # 120px diameter (up from 96px!)
		var by := h - r_jmp - 54.0  # Lifted 54px cleanly off bottom edge!
		var dcol := Color(0.45, 0.80, 1.0)

		_add_circle(Vector2(92.0 * s, by + 2.0), r_dir, 1, "left", "", dcol)
		_add_circle(Vector2(228.0 * s, by + 2.0), r_dir, 1, "right", "", dcol)

		_add_circle(Vector2(w - 94.0 * s, by), r_jmp, 1, "jump", "JUMP", Color(0.45, 0.90, 1.0))
		_add_circle(Vector2(w - 224.0 * s, by + 6.0), r_act, 1, "action", "FIRE", Color(1.0, 0.58, 0.18))
		_add_circle(Vector2(w - 344.0 * s, by + 10.0), r_run, 1, "run", "RUN", Color(0.55, 0.82, 1.0))

	if draw_node:
		draw_node.queue_redraw()


func _add_circle(center: Vector2, radius: float, pid: int, key: String, label: String, color: Color) -> void:
	buttons.append({
		"center": center,
		"radius": radius,
		"rect": Rect2(center - Vector2(radius, radius), Vector2(radius * 2.0, radius * 2.0)),
		"pid": pid,
		"key": key,
		"label": label,
		"color": color,
		"pressed": false,
	})


func _input(event: InputEvent) -> void:
	if not controls_visible:
		return
	if event is InputEventScreenTouch:
		var te: InputEventScreenTouch = event
		if te.pressed:
			_assign_touch(te.index, te.position)
		else:
			_release_touch(te.index)
	elif event is InputEventScreenDrag:
		var de: InputEventScreenDrag = event
		_assign_touch(de.index, de.position)


func _assign_touch(finger: int, pos: Vector2) -> void:
	var prev_list: Array = active_touches.get(finger, [])
	var hit_list: Array = []
	for i in range(buttons.size()):
		var b: Dictionary = buttons[i]
		var c: Vector2 = b["center"]
		var r: float = float(b["radius"]) + 12.0
		if pos.distance_to(c) <= r:
			hit_list.append(i)
	active_touches[finger] = hit_list
	_recompute_states(prev_list, hit_list)


func _release_touch(finger: int) -> void:
	var prev_list: Array = active_touches.get(finger, [])
	active_touches.erase(finger)
	_recompute_states(prev_list, [])


func _recompute_states(_prev_list: Array, _new_list: Array) -> void:
	var held_counts: Array[int] = []
	held_counts.resize(buttons.size())
	for f in active_touches.keys():
		for bi in active_touches[f]:
			if bi >= 0 and bi < held_counts.size():
				held_counts[bi] += 1

	var changed := false
	for i in range(buttons.size()):
		var b: Dictionary = buttons[i]
		var now_p := held_counts[i] > 0
		var was_p := bool(b["pressed"])
		if now_p != was_p:
			b["pressed"] = now_p
			changed = true
			var pid: int = int(b["pid"])
			var key: String = str(b["key"])
			GameState.touch_inputs[pid][key] = now_p
			if now_p and key in ["jump", "action"]:
				GameState.touch_inputs[pid][key + "_just"] = true
				AudioManager.vibrate(10)
	if changed and draw_node:
		draw_node.queue_redraw()


func _on_draw_controls() -> void:
	var font: Font = ThemeDB.fallback_font
	for b in buttons:
		var c: Vector2 = b["center"]
		var base_r: float = float(b["radius"])
		var pressed: bool = bool(b["pressed"])
		var r := base_r * (0.91 if pressed else 1.0)
		var rim_col: Color = b["color"]
		var pid: int = int(b["pid"])
		var key: String = str(b["key"])
		var act_mode := p1_action_mode if pid == 1 else p2_action_mode
		var is_locked_fire := (key == "action" and act_mode != "fire")
		var a := btn_opacity * (0.45 if is_locked_fire else 1.0)

		# Soft drop shadow + subtle ambient blue outer glow
		draw_node.draw_circle(c + Vector2(0, 6), r + 3.0, Color(0.02, 0.04, 0.10, a * 0.48))
		draw_node.draw_circle(c, r + (9.0 if pressed else 4.0), Color(rim_col.r, rim_col.g, rim_col.b, a * (0.42 if pressed else 0.16)))

		# Translucent dark-blue frosted glass interior
		var fill := Color(0.08, 0.18, 0.36, a * (0.88 if pressed else 0.68))
		draw_node.draw_circle(c, r, fill)

		# Top glossy specular highlight crescent
		draw_node.draw_arc(c, r - 4.0, PI * 1.12, PI * 1.88, 28, Color(1.0, 1.0, 1.0, a * 0.42), 3.5, true)

		if key == "action" and act_mode == "fire":
			rim_col = Color(1.0, 0.56, 0.14)
			draw_node.draw_circle(c, r * 0.64, Color(1.0, 0.40, 0.08, a * 0.32))

		# Double bevel glossy rim
		draw_node.draw_arc(c, r, 0.0, TAU, 40, Color(0.03, 0.07, 0.16, a * 0.90), 4.0, true)
		draw_node.draw_arc(c, r - 2.0, 0.0, TAU, 40, Color(rim_col.r, rim_col.g, rim_col.b, a * 0.98), 3.0, true)

		var ic := Color(1.0, 1.0, 1.0, minf(1.0, a + 0.15))
		match key:
			"left":
				var pts := PackedVector2Array([c + Vector2(-r * 0.34, 0), c + Vector2(r * 0.24, -r * 0.36), c + Vector2(r * 0.24, r * 0.36)])
				draw_node.draw_colored_polygon(pts, ic)
			"right":
				var pts := PackedVector2Array([c + Vector2(r * 0.34, 0), c + Vector2(-r * 0.24, -r * 0.36), c + Vector2(-r * 0.24, r * 0.36)])
				draw_node.draw_colored_polygon(pts, ic)
			"jump":
				var ay := c + Vector2(0, -r * 0.15)
				var head := PackedVector2Array([ay + Vector2(0, -r * 0.34), ay + Vector2(-r * 0.28, -r * 0.02), ay + Vector2(r * 0.28, -r * 0.02)])
				draw_node.draw_colored_polygon(head, ic)
				draw_node.draw_rect(Rect2(ay + Vector2(-r * 0.11, -r * 0.04), Vector2(r * 0.22, r * 0.28)), ic)
				_draw_centered_text(font, c + Vector2(0, r * 0.54), "JUMP", int(maxf(12, r * 0.26)), ic)
			"run":
				var ry := c + Vector2(0, -r * 0.14)
				for dx in [-r * 0.19, r * 0.04]:
					var ch := PackedVector2Array([ry + Vector2(dx, -r * 0.22), ry + Vector2(dx + r * 0.19, 0), ry + Vector2(dx, r * 0.22)])
					draw_node.draw_polyline(ch, ic, 3.6, true)
				_draw_centered_text(font, c + Vector2(0, r * 0.54), "RUN", int(maxf(12, r * 0.26)), ic)
			"action":
				var fy := c + Vector2(0, -r * 0.15)
				if act_mode == "fire":
					var f_out := PackedVector2Array([fy + Vector2(0, -r * 0.38), fy + Vector2(r * 0.26, r * 0.04), fy + Vector2(0, r * 0.26), fy + Vector2(-r * 0.26, r * 0.04)])
					draw_node.draw_colored_polygon(f_out, Color(1.0, 0.42, 0.08, 0.98))
					var f_in := PackedVector2Array([fy + Vector2(0, -r * 0.18), fy + Vector2(r * 0.13, r * 0.06), fy + Vector2(0, r * 0.16), fy + Vector2(-r * 0.13, r * 0.06)])
					draw_node.draw_colored_polygon(f_in, Color(1.0, 0.92, 0.35, 0.98))
				else:
					var f_dim := PackedVector2Array([fy + Vector2(0, -r * 0.30), fy + Vector2(r * 0.20, r * 0.04), fy + Vector2(0, r * 0.20), fy + Vector2(-r * 0.20, r * 0.04)])
					draw_node.draw_colored_polygon(f_dim, Color(0.65, 0.72, 0.85, 0.55))
				_draw_centered_text(font, c + Vector2(0, r * 0.54), "FIRE", int(maxf(12, r * 0.26)), ic)


func _draw_centered_text(font: Font, center: Vector2, text: String, size: int, color: Color) -> void:
	var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, size)
	draw_node.draw_string(font, Vector2(center.x - ts.x * 0.5, center.y + ts.y * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
