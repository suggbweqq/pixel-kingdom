extends Node
## Lightweight pooled pixel particle & floating text helpers (60 FPS Android friendly).

static func create_popup(parent: Node, pos: Vector2, text: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.global_position = pos + Vector2(-24, -14)
	lbl.z_index = 40
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(lbl)

	var tw := parent.create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 26.0, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.72).set_delay(0.18)
	tw.chain().tween_callback(lbl.queue_free)


static func create_burst(parent: Node, pos: Vector2, color: Color, count: int = 8) -> void:
	for i in range(count):
		var px := ColorRect.new()
		px.color = color
		px.size = Vector2(3, 3)
		px.global_position = pos - Vector2(1.5, 1.5)
		px.z_index = 35
		parent.add_child(px)
		var ang := (float(i) / float(maxi(1, count))) * TAU + randf_range(-0.3, 0.3)
		var dist := randf_range(12.0, 30.0)
		var target := px.global_position + Vector2(cos(ang), sin(ang)) * dist
		var tw := parent.create_tween()
		tw.set_parallel(true)
		tw.tween_property(px, "global_position", target, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(px, "modulate:a", 0.0, 0.32)
		tw.chain().tween_callback(px.queue_free)
