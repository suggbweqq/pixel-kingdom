extends Area2D
## Coins, Royal Gems, Lost Crown, and all 9 Collectible Power-ups.

var kind: String = "coin" # "coin", "gem", "crown", "big", "fire", "ice", "star", "flight", "speed", "life", "shield", "jump"
var gem_index: int = 0
var emerge_timer: float = 0.0
var base_y: float = 0.0
var sprite: Sprite2D
var frame_t: float = 0.0
var move_dir: float = 0.0
var vel_y: float = 0.0
var bob_phase: float = 0.0
var collected: bool = false


func setup(p_kind: String, pos: Vector2, emerging: bool = false, p_gem_idx: int = 0) -> void:
	kind = p_kind
	global_position = pos
	base_y = pos.y
	gem_index = p_gem_idx
	bob_phase = randf() * TAU
	if emerging:
		emerge_timer = 0.35
		if kind in ["big", "star", "speed"]:
			move_dir = 42.0


func _ready() -> void:
	add_to_group("pickups")
	collision_layer = 8
	collision_mask = 2 # players

	var shape := CollisionShape2D.new()
	var cs := CircleShape2D.new()
	cs.radius = 10.0 if kind != "coin" else 8.0
	shape.shape = cs
	add_child(shape)

	# Subtle radiant glow ring behind power-ups & gems so they pop off the map!
	if kind != "coin":
		var glow := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in range(12):
			var a := (float(i) / 12.0) * TAU
			pts.append(Vector2(cos(a) * 11.0, sin(a) * 11.0))
		glow.polygon = pts
		match kind:
			"fire": glow.color = Color(1.0, 0.45, 0.12, 0.32)
			"ice": glow.color = Color(0.32, 0.88, 1.0, 0.35)
			"star": glow.color = Color(1.0, 0.92, 0.28, 0.40)
			"life": glow.color = Color(0.28, 1.0, 0.48, 0.32)
			"shield": glow.color = Color(0.32, 0.82, 1.0, 0.36)
			"flight": glow.color = Color(0.85, 0.95, 1.0, 0.35)
			"gem", "crown": glow.color = Color(1.0, 0.88, 0.28, 0.38)
			_: glow.color = Color(1.0, 0.90, 0.55, 0.28)
		add_child(glow)

	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	match kind:
		"coin":
			sprite.texture = load("res://assets/sprites/coin.png")
			sprite.hframes = 4
		"gem":
			sprite.texture = load("res://assets/sprites/royal_gem.png")
		"crown":
			sprite.texture = load("res://assets/sprites/lost_crown.png")
		_:
			var path := "res://assets/sprites/pu_%s.png" % kind
			if ResourceLoader.exists(path):
				sprite.texture = load(path)
			else:
				sprite.texture = load("res://assets/sprites/pu_big.png")
	add_child(sprite)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if collected:
		return
	frame_t += delta
	if kind == "coin":
		sprite.frame = int(frame_t * 8.0) % 4
		position.y = base_y + sin(frame_t * 4.0 + bob_phase) * 2.0
		return

	if emerge_timer > 0.0:
		emerge_timer -= delta
		position.y -= 48.0 * delta
		base_y = position.y
		return

	if kind in ["gem", "crown", "fire", "ice", "flight", "shield", "jump", "life"]:
		position.y = base_y + sin(frame_t * 3.8 + bob_phase) * 3.0
	elif kind in ["big", "star", "speed"]:
		# Gently patrols horizontally and falls onto floors
		vel_y = minf(vel_y + 580.0 * delta, 240.0)
		var space := get_world_2d().direct_space_state
		var floor_hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(0, 9), 1))
		if not floor_hit.is_empty():
			vel_y = -130.0 if kind == "star" else 0.0
			global_position.y = floor_hit["position"].y - 8.0
		else:
			global_position.y += vel_y * delta
		var wall_hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(global_position, global_position + Vector2(signf(move_dir) * 9, 0), 1))
		if not wall_hit.is_empty():
			move_dir = -move_dir
		global_position.x += move_dir * delta


func _on_body_entered(body: Node) -> void:
	if collected or not body.is_in_group("players"):
		return
	collected = true
	var pid: int = int(body.get("player_id")) if "player_id" in body else 1
	var game_root: Node = GameState.get_game_root()

	match kind:
		"coin":
			GameState.add_coins(1, pid)
			AudioManager.play_sfx("coin", 0.06)
			if game_root and game_root.has_method("spawn_burst"):
				game_root.spawn_burst(global_position, Color(1.0, 0.88, 0.25), 5)
		"gem":
			GameState.collect_gem(gem_index, pid)
			AudioManager.play_sfx("gem", 0.02)
			if game_root and game_root.has_method("spawn_popup"):
				game_root.spawn_popup(global_position, "ROYAL GEM!", Color(0.35, 0.92, 1.0))
				game_root.spawn_burst(global_position, Color(0.35, 0.92, 1.0), 12)
		"crown":
			AudioManager.play_sfx("stage_clear", 0.0)
			if game_root and game_root.has_method("on_lost_crown_collected"):
				game_root.on_lost_crown_collected(pid)
		"life":
			GameState.add_player_life(pid, 1)
			AudioManager.play_sfx("extra_life", 0.02)
			if game_root and game_root.has_method("spawn_popup"):
				game_root.spawn_popup(global_position, "+1 LIFE!", Color(0.35, 1.0, 0.45))
		_:
			var applied := true
			if body.has_method("apply_powerup"):
				var res: Variant = body.apply_powerup(kind)
				if typeof(res) == TYPE_BOOL:
					applied = bool(res)
			if applied:
				GameState.add_score(250, pid)
				AudioManager.play_sfx("powerup_get", 0.02)
				if game_root and game_root.has_method("spawn_popup"):
					var label_txt := "MUSHROOM!" if kind == "big" else ("FIRE FLOWER!" if kind == "fire" else kind.to_upper() + "!")
					game_root.spawn_popup(global_position, label_txt, Color(1.0, 0.92, 0.35))
					game_root.spawn_burst(global_position, Color(1.0, 0.92, 0.35), 10)
			else:
				AudioManager.play_sfx("block_bump", 0.04)
	queue_free()
