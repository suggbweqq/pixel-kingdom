extends CharacterBody2D
## Solid swept-collision projectiles (Fireball, Ice Shard, Enemy/Boss Orb).
## Uses CharacterBody2D.move_and_collide() at 120 Hz physics tick so fast fireballs
## NEVER tunnel through green pipes, walls, floors, or enemies!
##
## Collision Layers (see project.godot):
##   Layer 1 (bit 1)  : Solid Tiles (ground, green pipes, bricks, stone, moving platforms)
##   Layer 2 (bit 2)  : Players
##   Layer 3 (bit 4)  : Enemies & Bosses
##   Layer 4 (bit 8)  : Collectibles
##   Layer 5 (bit 16) : Player Fireballs
##   Layer 6 (bit 32) : Enemy / Boss Projectiles

enum Kind { FIRE, ICE, ENEMY_ORB }

const FIRE_GRAVITY := 680.0
const FIRE_BOUNCE_VEL := -215.0
const MAX_BOUNCES := 5
const MAX_LIFETIME := 3.5

var kind: Kind = Kind.FIRE
var owner_player_id: int = 1
var vel: Vector2 = Vector2.ZERO
var life: float = MAX_LIFETIME
var bounce_count: int = 0
var sprite: Sprite2D
var destroyed: bool = false


func setup(p_kind: Kind, start_pos: Vector2, p_vel: Vector2, p_owner: int = 1) -> void:
	kind = p_kind
	global_position = start_pos
	vel = p_vel
	owner_player_id = p_owner
	if kind == Kind.ENEMY_ORB:
		collision_layer = 32 # Layer 6: Enemy Projectiles
		collision_mask = 1 | 2 # Solid Tiles/Pipes + Players
	else:
		collision_layer = 16 # Layer 5: Player Fireballs
		collision_mask = 1 | 4 # Solid Tiles/Pipes + Enemies/Bosses


func _ready() -> void:
	var shape := CollisionShape2D.new()
	var cs := CircleShape2D.new()
	cs.radius = 4.5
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


func _physics_process(delta: float) -> void:
	if destroyed:
		return

	life -= delta
	if life <= 0.0 or _is_offscreen():
		_destroy(false)
		return

	if kind == Kind.FIRE:
		vel.y = minf(vel.y + FIRE_GRAVITY * delta, 360.0)
		sprite.rotation += delta * 14.0
	elif kind == Kind.ICE:
		sprite.rotation += delta * 6.0
	else:
		sprite.rotation -= delta * 8.0

	# Swept continuous collision check — prevents tunneling through green pipes & walls!
	var col: KinematicCollision2D = move_and_collide(vel * delta)
	if col == null:
		return

	var collider: Object = col.get_collider()
	var normal: Vector2 = col.get_normal()

	if kind == Kind.ENEMY_ORB:
		if collider is Node and (collider as Node).is_in_group("players") and collider.has_method("take_damage"):
			collider.take_damage()
		_destroy(true)
		return

	# Player Fireball / Ice Shard hit an Enemy
	if collider is Node and (collider as Node).is_in_group("enemies") and collider.has_method("hit_by_projectile"):
		collider.hit_by_projectile(kind, owner_player_id)
		_destroy(true)
		return

	# Player Fireball / Ice Shard hit a Boss
	if collider is Node and (collider as Node).is_in_group("boss") and collider.has_method("take_boss_damage"):
		collider.take_boss_damage(1, owner_player_id, kind == Kind.ICE)
		_destroy(true)
		return

	# Solid Tile / Green Pipe / Brick collision
	if kind == Kind.FIRE and normal.y < -0.55 and absf(normal.x) < 0.45:
		# Clean classic ground bounce!
		vel.y = FIRE_BOUNCE_VEL
		bounce_count += 1
		if bounce_count > MAX_BOUNCES:
			_destroy(true)
	else:
		# Hit side of green pipe, wall, or ceiling -> explode immediately!
		_destroy(true)


func _is_offscreen() -> bool:
	var gp: Node = GameState.get_game_root()
	if gp == null:
		return false
	if "level_h_px" in gp and global_position.y > float(gp.level_h_px) + 48.0:
		return true
	if "level_w_px" in gp and (global_position.x < -16.0 or global_position.x > float(gp.level_w_px) + 16.0):
		return true
	var cam: Camera2D = gp.get("camera") as Camera2D
	if cam != null:
		var vp := get_viewport().get_visible_rect().size
		var half_w := (vp.x / maxf(cam.zoom.x, 0.5)) * 0.65 + 48.0
		if absf(global_position.x - cam.get_screen_center_position().x) > half_w:
			return true
	return false


func _destroy(with_puff: bool) -> void:
	if destroyed:
		return
	destroyed = true
	if with_puff:
		var parent: Node = GameState.get_game_root()
		if parent and parent.has_method("spawn_burst"):
			var col := Color(1.0, 0.5, 0.15) if kind == Kind.FIRE else (Color(0.4, 0.9, 1.0) if kind == Kind.ICE else Color(0.8, 0.35, 1.0))
			parent.spawn_burst(global_position, col, 6)
	queue_free()
