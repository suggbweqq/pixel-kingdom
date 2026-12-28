extends CanvasLayer
## True simultaneous multitouch controller for Android + Single-Player ergonomics.
## Tracks each finger index independently so P1 and P2 play on the SAME device
## with zero input conflicts, zero hijacking, and adjustable opacity/scale.

var buttons: Array[Dictionary] = [] # {rect, pid, key, label, color, pressed, scale_pos}
var active_touches: Dictionary = {} # finger_index (int) -> Array[int] (button indices)
var draw_node: Control
var controls_visible: bool = true
var btn_opacity: float = 0.78
var btn_scale: float = 1.0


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


func refresh_settings() -> void:
	btn_opacity = float(SaveSystem.get_setting("touch_opacity", 0.78))
	btn_scale = float(SaveSystem.get_setting("touch_scale", 1.0))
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
		# Left half = Player 1 (Cyan accent), Right half = Player 2 (Coral accent)
		var bs := 64.0 * s
		var by := h - bs - 22.0
		var gap := 10.0 * s
		var p1_col := Color(0.20, 0.65, 1.0)
		var p2_col := Color(0.95, 0.36, 0.38)

		# Player 1 (Left side): [<] [>]   [RUN] [ACT] [JMP]
		var uy := by - bs * 0.86 - 6.0
		_add_btn(Rect2(20.0, by, bs, bs), 1, "left", "<", p1_col)
		_add_btn(Rect2(20.0 + bs + gap, by, bs, bs), 1, "right", ">", p1_col)
		_add_btn(Rect2(20.0 + bs * 2.0 + gap * 2.5, uy, bs * 0.92, bs * 0.78), 1, "run", "RUN", p1_col)
		_add_btn(Rect2(20.0 + bs * 3.0 + gap * 3.2, uy, bs * 0.92, bs * 0.78), 1, "action", "ACT", Color(1.0, 0.72, 0.20))
		_add_btn(Rect2(20.0 + bs * 2.4 + gap * 2.8, by, bs * 1.25, bs), 1, "jump", "JMP", Color(0.26, 0.85, 0.45))

		# Player 2 (Right side): mirrored ergonomic layout!
		var rx := w - 20.0
		_add_btn(Rect2(rx - bs, by, bs, bs), 2, "right", ">", p2_col)
		_add_btn(Rect2(rx - bs * 2.0 - gap, by, bs, bs), 2, "left", "<", p2_col)
		_add_btn(Rect2(rx - bs * 2.92 - gap * 2.5, uy, bs * 0.92, bs * 0.78), 2, "run", "RUN", p2_col)
		_add_btn(Rect2(rx - bs * 3.92 - gap * 3.2, uy, bs * 0.92, bs * 0.78), 2, "action", "ACT", Color(1.0, 0.72, 0.20))
		_add_btn(Rect2(rx - bs * 3.65 - gap * 2.8, by, bs * 1.25, bs), 2, "jump", "JMP", Color(0.26, 0.85, 0.45))
	else:
		# Classic Single-Player ergonomics: D-pad bottom-left, RUN/ACT/JUMP bottom-right
		var bs := 82.0 * s
		var by := h - bs - 28.0
		var gap := 16.0 * s
		var dcol := Color(0.28, 0.68, 1.0)
		_add_btn(Rect2(28.0, by, bs, bs), 1, "left", "<", dcol)
		_add_btn(Rect2(28.0 + bs + gap, by, bs, bs), 1, "right", ">", dcol)

		var rx := w - 28.0
		_add_btn(Rect2(rx - bs * 1.12, by - 4.0, bs * 1.12, bs * 1.05), 1, "jump", "JUMP", Color(0.24, 0.82, 0.42))
		_add_btn(Rect2(rx - bs * 2.24 - gap, by + 6.0, bs * 0.98, bs * 0.90), 1, "action", "ACT", Color(1.0, 0.68, 0.18))
		_add_btn(Rect2(rx - bs * 1.65 - gap * 0.5, by - bs * 0.92, bs * 0.98, bs * 0.76), 1, "run", "RUN", Color(0.40, 0.64, 1.0))

	if draw_node:
		draw_node.queue_redraw()


func _add_btn(rect: Rect2, pid: int, key: String, label: String, color: Color) -> void:
	buttons.append({
		"rect": rect,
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
		# Slight forgiving touch padding (+8px) for fast thumb responsiveness!
		var r: Rect2 = buttons[i]["rect"].grow(8.0)
		if r.has_point(pos):
			hit_list.append(i)
	active_touches[finger] = hit_list
	_recompute_states(prev_list, hit_list)


func _release_touch(finger: int) -> void:
	var prev_list: Array = active_touches.get(finger, [])
	active_touches.erase(finger)
	_recompute_states(prev_list, [])


func _recompute_states(prev_list: Array, new_list: Array) -> void:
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
		var r: Rect2 = b["rect"]
		var pressed: bool = bool(b["pressed"])
		var col: Color = b["color"]
		var a := btn_opacity * (1.0 if pressed else 0.72)
		var fill := Color(col.r, col.g, col.b, a * (0.95 if pressed else 0.55))
		var border := Color(1.0, 0.96, 0.82, minf(1.0, a + 0.18))
		draw_node.draw_rect(r, fill, true)
		draw_node.draw_rect(r, border, false, 3.0 if pressed else 2.0)
		var lbl: String = str(b["label"])
		var fsize := 22 if lbl.length() == 1 else 16
		var tsize := font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var tpos := r.position + (r.size - tsize) * 0.5 + Vector2(0, tsize.y * 0.78)
		draw_node.draw_string(font, tpos, lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(1, 1, 1, minf(1.0, a + 0.25)))
