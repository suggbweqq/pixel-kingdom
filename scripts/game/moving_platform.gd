extends AnimatableBody2D
## Stable moving platforms, elevators, and crumbling bridges.

var mode: String = "h" # "h", "v", "crumble"
var tile_width: int = 3
var move_range: float = 40.0
var speed: float = 1.2
var start_pos: Vector2 = Vector2.ZERO
var phase: float = 0.0
var crumbling: bool = false
var crumble_timer: float = 0.0
var respawn_timer: float = 0.0
var visual_root: Node2D
var col_shape: CollisionShape2D


func setup(p_pos: Vector2, p_w: int, p_mode: String, p_range_tiles: int, p_speed: float, tiles_tex: Texture2D) -> void:
	global_position = p_pos
	start_pos = p_pos
	tile_width = maxi(2, p_w)
	mode = p_mode
	move_range = float(p_range_tiles * 16)
	speed = p_speed
	sync_to_physics = true

	visual_root = Node2D.new()
	add_child(visual_root)

	var total_px := float(tile_width * 16)
	for i in range(tile_width):
		var sp := Sprite2D.new()
		sp.texture = tiles_tex
		sp.region_enabled = true
		var rx := 80 if i == 0 else (112 if i == tile_width - 1 else 96)
		sp.region_rect = Rect2(rx, 16, 16, 8)
		sp.position = Vector2(-total_px * 0.5 + i * 16.0 + 8.0, 4.0)
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if mode == "crumble":
			sp.modulate = Color(1.0, 0.85, 0.65)
		visual_root.add_child(sp)

	col_shape = CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(total_px, 8.0)
	col_shape.shape = rs
	col_shape.position = Vector2(0, 4.0)
	add_child(col_shape)

	collision_layer = 1
	collision_mask = 0


func trigger_step() -> void:
	if mode == "crumble" and not crumbling and respawn_timer <= 0.0:
		crumbling = true
		crumble_timer = 0.55


func _physics_process(delta: float) -> void:
	if mode == "h":
		phase += delta * speed
		global_position.x = start_pos.x + sin(phase) * move_range
	elif mode == "v":
		phase += delta * speed
		global_position.y = start_pos.y + sin(phase) * move_range
	elif mode == "crumble":
		if respawn_timer > 0.0:
			respawn_timer -= delta
			if respawn_timer <= 0.0:
				visible = true
				col_shape.disabled = false
				global_position = start_pos
				visual_root.position = Vector2.ZERO
		elif crumbling:
			crumble_timer -= delta
			visual_root.position.x = sin(crumble_timer * 45.0) * 2.0
			if crumble_timer <= 0.0:
				crumbling = false
				visible = false
				col_shape.disabled = true
				respawn_timer = 3.0
