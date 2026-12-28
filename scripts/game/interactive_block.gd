extends StaticBody2D
## Breakable bricks, Reward '?' blocks, Hidden bonus blocks, and Secret blocks.

var block_type: String = "brick" # "brick", "reward", "hidden", "stone", "secret_brick"
var content: String = ""         # "", "coin", or power-up key ("big", "fire", ...)
var used: bool = false
var sprite: Sprite2D
var tiles_tex: Texture2D
var base_pos: Vector2 = Vector2.ZERO
var bouncing: bool = false


func setup(p_type: String, p_content: String, pos: Vector2, p_tiles_tex: Texture2D) -> void:
	block_type = p_type
	content = p_content
	global_position = pos
	base_pos = pos
	tiles_tex = p_tiles_tex


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0

	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(16, 16)
	cs.shape = rs
	add_child(cs)

	sprite = Sprite2D.new()
	sprite.texture = tiles_tex
	sprite.region_enabled = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_apply_region()
	add_child(sprite)

	if block_type == "hidden":
		sprite.visible = false


func _apply_region() -> void:
	if used:
		sprite.region_rect = Rect2(64, 0, 16, 16) # reward_used
		sprite.visible = true
		return
	match block_type:
		"brick": sprite.region_rect = Rect2(32, 0, 16, 16)
		"reward": sprite.region_rect = Rect2(48, 0, 16, 16)
		"hidden": sprite.region_rect = Rect2(48, 0, 16, 16)
		"stone": sprite.region_rect = Rect2(80, 0, 16, 16)
		"secret_brick": sprite.region_rect = Rect2(80, 32, 16, 16)


func on_hit_from_below(player: Node) -> void:
	if bouncing or block_type == "stone":
		return
	var pid: int = int(player.get("player_id")) if "player_id" in player else 1
	var gp: Node = GameState.get_game_root()

	if block_type == "brick" or block_type == "secret_brick":
		if content == "coin" and not used:
			used = true
			_apply_region()
			_bounce()
			GameState.add_coins(1, pid)
			AudioManager.play_sfx("coin")
			if gp and gp.has_method("spawn_popup"):
				gp.spawn_popup(global_position + Vector2(0, -14), "+1 COIN", Color(1.0, 0.88, 0.25))
		elif player.has_method("is_big_or_higher") and player.is_big_or_higher():
			# Shatter brick in Big / Fire / Ice form!
			AudioManager.play_sfx("brick_break")
			GameState.add_score(50, pid)
			if gp and gp.has_method("spawn_burst"):
				gp.spawn_burst(global_position, Color(0.85, 0.56, 0.30), 8)
			queue_free()
		else:
			_bounce()
			AudioManager.play_sfx("block_bump")
		return

	# Reward or Hidden block
	if used:
		AudioManager.play_sfx("block_bump")
		return
	used = true
	_apply_region()
	_bounce()
	if content == "" or content == "coin":
		GameState.add_coins(1, pid)
		AudioManager.play_sfx("coin")
		if gp and gp.has_method("spawn_popup"):
			gp.spawn_popup(global_position + Vector2(0, -16), "+1 COIN", Color(1.0, 0.88, 0.25))
		if gp and gp.has_method("spawn_burst"):
			gp.spawn_burst(global_position + Vector2(0, -12), Color(1.0, 0.9, 0.3), 5)
	else:
		# Classic sequential progression rule:
		# A 'fire' block spawns a Mushroom ("big") when hit by a Small Form player,
		# and spawns a Fire Flower ("fire") when hit by a Big or Fire Form player!
		var spawn_item := content
		if content == "fire" and player.has_method("is_big_or_higher") and not player.is_big_or_higher():
			spawn_item = "big"
		AudioManager.play_sfx("powerup_spawn")
		if gp and gp.has_method("spawn_pickup"):
			gp.spawn_pickup(spawn_item, global_position + Vector2(0, -18), true)


func _bounce() -> void:
	bouncing = true
	var tw := create_tween()
	tw.tween_property(self, "position:y", base_pos.y - 5.0, 0.06)
	tw.tween_property(self, "position:y", base_pos.y, 0.08)
	tw.tween_callback(func(): bouncing = false)
