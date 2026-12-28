extends CharacterBody2D
## All 16 original enemy types with distinct AI, Ice Power freeze state,
## stomp/shell physics, explosive Bomb Imp, and aquatic/flying behaviors.

var enemy_type: String = "mossling"
var speed: float = 36.0
var facing: int = -1
var base_pos: Vector2 = Vector2.ZERO
var phase: float = 0.0
var anim_t: float = 0.0
var jump_timer: float = 1.6
var shoot_timer: float = 2.4
var frozen_timer: float = 0.0
var in_shell: bool = false
var shell_sliding: bool = false
var bomb_fuse: float = -1.0
var dead: bool = false
var gravity_on: bool = true
var stomp_immune: bool = false

var sprite: Sprite2D
var hitbox: Area2D
var col_shape: CollisionShape2D


func setup(p_type: String, spawn_pos: Vector2) -> void:
	enemy_type = p_type
	global_position = spawn_pos
	base_pos = spawn_pos
	phase = randf() * TAU

	match enemy_type:
		"mossling": speed = 34.0
		"spiny_puff": speed = 32.0; stomp_immune = true
		"hopper": speed = 28.0; jump_timer = 1.4
		"dart_bat": speed = 52.0; gravity_on = false
		"shard_turtle": speed = 30.0
		"spark_wisp": speed = 44.0; gravity_on = false; stomp_immune = true
		"jelly_drifter": speed = 26.0; gravity_on = false
		"razor_fin": speed = 58.0; gravity_on = false
		"dune_crawler": speed = 42.0; stomp_immune = true
		"bomb_imp": speed = 36.0
		"frost_blob": speed = 46.0
		"cloud_sprite": speed = 48.0; gravity_on = false
		"snap_vine": speed = 0.0; gravity_on = false; stomp_immune = true
		"magma_ember": speed = 0.0; gravity_on = false; stomp_immune = true
		"castle_guard": speed = 38.0; stomp_immune = true
		"gloom_shooter": speed = 0.0; gravity_on = false


func _ready() -> void:
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1 # terrain

	col_shape = CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(14, 14)
	col_shape.shape = rs
	add_child(col_shape)

	sprite = Sprite2D.new()
	var path := "res://assets/sprites/enemy_%s.png" % enemy_type
	sprite.texture = load(path if ResourceLoader.exists(path) else "res://assets/sprites/enemy_mossling.png")
	sprite.hframes = 2
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

	hitbox = Area2D.new()
	hitbox.collision_layer = 4
	hitbox.collision_mask = 2 # players
	var hc := CollisionShape2D.new()
	var hs := RectangleShape2D.new()
	hs.size = Vector2(16, 16)
	hc.shape = hs
	hitbox.add_child(hc)
	hitbox.body_entered.connect(_on_player_contact)
	add_child(hitbox)


func _physics_process(delta: float) -> void:
	if dead:
		return
	anim_t += delta
	phase += delta

	# Frozen by Ice Power!
	if frozen_timer > 0.0:
		frozen_timer -= delta
		sprite.modulate = Color(0.55, 0.90, 1.0)
		velocity = Vector2.ZERO
		if frozen_timer <= 0.0:
			sprite.modulate = Color.WHITE
		return

	sprite.frame = int(anim_t * (8.0 if shell_sliding else 5.0)) % 2
	sprite.flip_h = (facing > 0)

	# Explosive fuse countdown for Bomb Imp
	if bomb_fuse > 0.0:
		bomb_fuse -= delta
		sprite.modulate = Color(1.0, 0.35, 0.35) if int(bomb_fuse * 14.0) % 2 == 0 else Color.WHITE
		if bomb_fuse <= 0.0:
			_detonate()
			return

	match enemy_type:
		"dart_bat", "spark_wisp", "cloud_sprite":
			velocity.x = facing * speed
			global_position.y = base_pos.y + sin(phase * 3.0) * 18.0
			if absf(global_position.x - base_pos.x) > 76.0:
				facing = -facing
			move_and_slide()
			if is_on_wall():
				facing = -facing
		"jelly_drifter":
			global_position.y = base_pos.y + sin(phase * 2.1) * 24.0
			global_position.x = base_pos.x + cos(phase * 1.1) * 14.0
		"razor_fin":
			velocity.x = facing * speed
			global_position.y = base_pos.y + sin(phase * 2.5) * 6.0
			if absf(global_position.x - base_pos.x) > 84.0:
				facing = -facing
			move_and_slide()
			if is_on_wall():
				facing = -facing
		"snap_vine":
			# Emerges rhythmically from pipe/soil
			global_position.y = base_pos.y + (sin(phase * 1.9) * 0.5 + 0.5) * 18.0 - 12.0
		"magma_ember":
			global_position.y = base_pos.y - absf(sin(phase * 2.4)) * 46.0
		"gloom_shooter":
			shoot_timer -= delta
			if shoot_timer <= 0.0:
				shoot_timer = 2.6
				var gp: Node = GameState.get_game_root()
				if gp and gp.has_method("spawn_projectile"):
					gp.spawn_projectile(2, global_position + Vector2(-8, 0), Vector2(-110, 0), 0)
		_:
			# Ground walkers, hoppers, turtles, guards
			if gravity_on:
				velocity.y = minf(velocity.y + 720.0 * delta, 280.0)
			if in_shell and not shell_sliding:
				velocity.x = 0.0
			else:
				velocity.x = facing * (135.0 if shell_sliding else speed)

			if enemy_type == "hopper" and is_on_floor():
				jump_timer -= delta
				if jump_timer <= 0.0:
					jump_timer = 1.65
					velocity.y = -210.0

			move_and_slide()
			if is_on_wall():
				facing = -facing


func _on_player_contact(body: Node) -> void:
	if dead or not body.is_in_group("players"):
		return
	var pid: int = int(body.get("player_id")) if "player_id" in body else 1
	# Star power instant KO!
	if body.star_timer > 0.0:
		die(pid, 300)
		return
	# Frozen enemy is safe to bump/shatter!
	if frozen_timer > 0.0:
		die(pid, 200)
		return
	# Shell kick
	if in_shell and not shell_sliding:
		shell_sliding = true
		facing = 1 if body.global_position.x < global_position.x else -1
		body.bounce_off_enemy()
		AudioManager.play_sfx("stomp")
		return
	# Check clean stomp from above
	var player_falling: bool = body.velocity.y > 0.0 and body.global_position.y < global_position.y - 4.0
	if player_falling and not stomp_immune:
		body.bounce_off_enemy()
		if enemy_type == "shard_turtle" and not in_shell:
			in_shell = true
			shell_sliding = false
			sprite.scale = Vector2(1.0, 0.72)
			AudioManager.play_sfx("stomp")
			GameState.add_score(100, pid)
			return
		if enemy_type == "bomb_imp" and bomb_fuse < 0.0:
			bomb_fuse = 0.9
			AudioManager.play_sfx("stomp")
			return
		die(pid, 150)
	else:
		if body.has_method("take_damage"):
			body.take_damage()


func hit_by_projectile(proj_kind: int, owner_pid: int) -> void:
	if dead:
		return
	if proj_kind == 1: # ICE shard freezes!
		frozen_timer = 5.0
		AudioManager.play_sfx("ice_shard")
		GameState.add_score(100, owner_pid)
		return
	# Fireball defeats enemy (and triggers Bomb Imp explosion)
	if enemy_type == "bomb_imp":
		_detonate()
	else:
		die(owner_pid, 200)


func _detonate() -> void:
	if dead:
		return
	AudioManager.play_sfx("bomb_boom")
	var gp: Node = GameState.get_game_root()
	if gp and gp.has_method("spawn_burst"):
		gp.spawn_burst(global_position, Color(1.0, 0.52, 0.15), 14)
	# Damage nearby players within blast radius
	for p in get_tree().get_nodes_in_group("players"):
		if p.global_position.distance_to(global_position) < 42.0 and p.has_method("take_damage"):
			p.take_damage()
	dead = true
	queue_free()


func die(killer_pid: int = 1, points: int = 150) -> void:
	if dead:
		return
	dead = true
	GameState.add_score(points, killer_pid)
	AudioManager.play_sfx("stomp")
	var gp: Node = GameState.get_game_root()
	if gp and gp.has_method("spawn_burst"):
		gp.spawn_burst(global_position, Color(1.0, 0.9, 0.45), 8)
		gp.spawn_popup(global_position, "+%d" % points, Color(1.0, 0.95, 0.55))
	queue_free()
