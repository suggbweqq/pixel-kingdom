extends Area2D
## Fireball, Ice Shard, and Enemy/Boss Projectiles.

enum Kind { FIRE, ICE, ENEMY_ORB }

var kind: Kind = Kind.FIRE
var owner_player_id: int = 1
var vel: Vector2 = Vector2.ZERO
var life: float = 3.2
var bounce_count: int = 0
var sprite: Sprite2D


func setup(p_kind: Kind, start_pos: Vector2, p_vel: Vector2, p_owner: int = 1) -> void:
	kind = p_kind
	global_position = start_pos
	vel = p_vel
	owner_player_id = p_owner
	if kind == Kind.ENEMY_ORB:
		collision_layer = 32
		collision_mask = 1 | 2 # terrain + players
	else:
		collision_layer = 16
		collision_mask = 1 | 4 # terrain + enemies/boss


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var cs := CircleShape2D.new()
	cs.radius = 5.0
	shape.shape = cs
	add_child(shape)

	sprite = Sprite2D.new()
	match kind:
		Kind.FIRE:
			sprite.texture = load("res://assets/sprites/proj_fire.png")
		Kind.ICE:
			sprite.texture = load("res://assets/sprites/proj_ice.png")
		Kind.ENEMY_ORB:
			sprite.texture = load("res://assets/sprites/proj_enemy.png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		queue_free()
		return

	if kind == Kind.FIRE:
		vel.y += 620.0 * delta
		sprite.rotation += delta * 12.0
	elif kind == Kind.ICE:
		sprite.rotation += delta * 6.0
	else:
		sprite.rotation -= delta * 8.0

	var next_pos := global_position + vel * delta
	# Lightweight tile bounce/wall check for fireballs using raycast
	if kind == Kind.FIRE:
		var space := get_world_2d().direct_space_state
		var q := PhysicsRayQueryParameters2D.create(global_position, next_pos + Vector2(0, 5), 1)
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var n: Vector2 = hit.get("normal", Vector2.UP)
			if n.y < -0.5:
				vel.y = -210.0
				bounce_count += 1
				if bounce_count > 5:
					queue_free()
					return
			else:
				_spawn_puff()
				queue_free()
				return
	global_position = next_pos


func _on_body_entered(body: Node) -> void:
	if kind == Kind.ENEMY_ORB:
		if body.has_method("take_damage") and body.is_in_group("players"):
			body.take_damage()
			_spawn_puff()
			queue_free()
		elif body is StaticBody2D and not body.is_in_group("enemies"):
			_spawn_puff()
			queue_free()
	else:
		if body.is_in_group("enemies") and body.has_method("hit_by_projectile"):
			body.hit_by_projectile(kind, owner_player_id)
			_spawn_puff()
			queue_free()
		elif body.is_in_group("boss") and body.has_method("take_boss_damage"):
			body.take_boss_damage(1, owner_player_id, kind == Kind.ICE)
			_spawn_puff()
			queue_free()
		elif body is StaticBody2D and kind == Kind.ICE:
			_spawn_puff()
			queue_free()


func _on_area_entered(area: Area2D) -> void:
	if kind != Kind.ENEMY_ORB and area.is_in_group("enemies") and area.has_method("hit_by_projectile"):
		area.hit_by_projectile(kind, owner_player_id)
		_spawn_puff()
		queue_free()


func _spawn_puff() -> void:
	var parent: Node = GameState.get_game_root()
	if parent and parent.has_method("spawn_burst"):
		var col := Color(1.0, 0.5, 0.15) if kind == Kind.FIRE else (Color(0.4, 0.9, 1.0) if kind == Kind.ICE else Color(0.8, 0.35, 1.0))
		parent.spawn_burst(global_position, col, 6)
