extends CharacterBody2D
## Original playable hero controller (Sir Pip / Lyra) with complete
## retro platformer physics, 10 independent power-ups, swimming, ice friction,
## brick bumping, stomp combat, and cooperative respawn bubble.

signal died(player_id: int, out_of_lives: bool)
signal state_changed(player_id: int)

enum Form { SMALL, BIG, FIRE, ICE }

@export var player_id: int = 1
var char_id: String = "sir_pip"
var char_stats: Dictionary = {}

# Power-up states (completely independent per player!)
var form: Form = Form.SMALL
var has_shield: bool = false
var star_timer: float = 0.0
var flight_timer: float = 0.0
var speed_timer: float = 0.0
var super_jump_timer: float = 0.0
var invuln_timer: float = 0.0
var hurt_timer: float = 0.0
var transform_timer: float = 0.0
var shoot_cooldown: float = 0.0
var is_dead: bool = false
var is_respawning_bubble: bool = false
var respawn_timer: float = 0.0
var bubble_target_fn: Callable = Callable()

# Physics tuning (16px tile world)
const BASE_WALK_SPEED := 112.0
const BASE_RUN_SPEED := 162.0
const BASE_ACCEL := 820.0
const BASE_DECEL := 740.0
const AIR_ACCEL := 540.0
const BASE_JUMP_VEL := -315.0
const BASE_GRAVITY := 880.0
const MAX_FALL_VEL := 380.0
const SWIM_UP_VEL := -128.0
const SWIM_MAX_FALL := 92.0

var ground_friction: float = 1.0
var gravity_mult: float = 1.0
var in_water: bool = false
var water_current: Vector2 = Vector2.ZERO

var facing: int = 1
var coyote_timer: float = 0.0
var jump_buffer: float = 0.0
var was_on_floor: bool = false
var land_timer: float = 0.0
var anim_time: float = 0.0
var level_height_px: float = 360.0
var level_width_px: float = 2000.0
var controls_enabled: bool = true

var sprite: Sprite2D
var col_shape: CollisionShape2D
var rect_shape: RectangleShape2D
var shield_visual: Node2D
var badge_label: Label


func setup(pid: int, p_char_id: String, spawn_pos: Vector2, p_friction: float, p_grav_mult: float, p_water: bool, lvl_w: float, lvl_h: float) -> void:
	player_id = pid
	char_id = p_char_id
	char_stats = GameState.get_char_stats(char_id)
	global_position = spawn_pos
	ground_friction = p_friction
	gravity_mult = p_grav_mult
	in_water = p_water
	level_width_px = lvl_w
	level_height_px = lvl_h


func _ready() -> void:
	add_to_group("players")
	collision_layer = 2
	collision_mask = 1 # terrain/platforms/bricks

	rect_shape = RectangleShape2D.new()
	rect_shape.size = Vector2(12, 18)
	col_shape = CollisionShape2D.new()
	col_shape.shape = rect_shape
	col_shape.position = Vector2(0, 2)
	add_child(col_shape)

	sprite = Sprite2D.new()
	sprite.texture = load(str(char_stats.get("sheet", "res://assets/sprites/char_sir_pip.png")))
	sprite.hframes = 16
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

	# Shield bubble visual (visible when Aegis Orb power-up is active!)
	shield_visual = Node2D.new()
	var sh_ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(16):
		var a := (float(i) / 16.0) * TAU
		pts.append(Vector2(cos(a) * 12.0, sin(a) * 14.0))
	sh_ring.polygon = pts
	sh_ring.color = Color(0.28, 0.85, 1.0, 0.28)
	shield_visual.add_child(sh_ring)
	shield_visual.visible = false
	add_child(shield_visual)

	# Tiny crisp P1 / P2 marker above player in co-op
	badge_label = Label.new()
	badge_label.text = "P1" if player_id == 1 else "P2"
	badge_label.position = Vector2(-8, -22)
	badge_label.add_theme_font_size_override("font_size", 8)
	badge_label.add_theme_color_override("font_color", Color(0.42, 0.85, 1.0) if player_id == 1 else Color(1.0, 0.56, 0.42))
	badge_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	badge_label.add_theme_constant_override("shadow_offset_x", 1)
	badge_label.add_theme_constant_override("shadow_offset_y", 1)
	badge_label.visible = (GameState.mode == GameState.GameMode.LOCAL_COOP)
	add_child(badge_label)

	_update_form_collider()


func _update_form_collider() -> void:
	if form == Form.SMALL:
		rect_shape.size = Vector2(12, 18)
		col_shape.position = Vector2(0, 2)
		sprite.scale = Vector2(1.0, 1.0)
		sprite.position = Vector2(0, 0)
	else:
		rect_shape.size = Vector2(13, 24)
		col_shape.position = Vector2(0, -1)
		sprite.scale = Vector2(1.16, 1.24)
		sprite.position = Vector2(0, -2)


func apply_powerup(pu: String) -> void:
	match pu:
		"big":
			if form == Form.SMALL:
				form = Form.BIG
				transform_timer = 0.35
				AudioManager.play_sfx("transform")
		"fire":
			form = Form.FIRE
			transform_timer = 0.35
			AudioManager.play_sfx("transform")
		"ice":
			form = Form.ICE
			transform_timer = 0.35
			AudioManager.play_sfx("transform")
		"star":
			star_timer = 10.0
		"flight":
			flight_timer = 12.0
		"speed":
			speed_timer = 10.0
		"shield":
			has_shield = true
		"jump":
			super_jump_timer = 12.0
		"life":
			GameState.add_player_life(player_id, 1)
	_update_form_collider()
	state_changed.emit(player_id)


func is_big_or_higher() -> bool:
	return form != Form.SMALL


func is_invincible() -> bool:
	return star_timer > 0.0 or invuln_timer > 0.0 or is_respawning_bubble


func get_active_timers_summary() -> Array[String]:
	var out: Array[String] = []
	if form == Form.FIRE:
		out.append("FIRE")
	elif form == Form.ICE:
		out.append("ICE")
	elif form == Form.BIG:
		out.append("BIG")
	if has_shield:
		out.append("SHD")
	if star_timer > 0.0:
		out.append("★%d" % int(ceil(star_timer)))
	if flight_timer > 0.0:
		out.append("FLY%d" % int(ceil(flight_timer)))
	if speed_timer > 0.0:
		out.append("SPD%d" % int(ceil(speed_timer)))
	if super_jump_timer > 0.0:
		out.append("JMP%d" % int(ceil(super_jump_timer)))
	return out


func _physics_process(delta: float) -> void:
	anim_time += delta

	if is_dead:
		if is_respawning_bubble:
			respawn_timer -= delta
			if respawn_timer <= 0.0 and bubble_target_fn.is_valid():
				var safe_pos: Vector2 = bubble_target_fn.call()
				revive_at(safe_pos)
		return

	# Timers
	if star_timer > 0.0:
		star_timer = maxf(0.0, star_timer - delta)
	if flight_timer > 0.0:
		flight_timer = maxf(0.0, flight_timer - delta)
	if speed_timer > 0.0:
		speed_timer = maxf(0.0, speed_timer - delta)
	if super_jump_timer > 0.0:
		super_jump_timer = maxf(0.0, super_jump_timer - delta)
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
	if hurt_timer > 0.0:
		hurt_timer = maxf(0.0, hurt_timer - delta)
	if transform_timer > 0.0:
		transform_timer = maxf(0.0, transform_timer - delta)
	if shoot_cooldown > 0.0:
		shoot_cooldown = maxf(0.0, shoot_cooldown - delta)
	if land_timer > 0.0:
		land_timer = maxf(0.0, land_timer - delta)

	# Gather independent player inputs
	var move_dir := 0.0
	var run_held := false
	var jump_held := false
	var jump_just := false
	var action_just := false
	if controls_enabled:
		if GameState.is_action_held(player_id, "left"):
			move_dir -= 1.0
		if GameState.is_action_held(player_id, "right"):
			move_dir += 1.0
		run_held = GameState.is_action_held(player_id, "run")
		jump_held = GameState.is_action_held(player_id, "jump")
		jump_just = GameState.is_action_just_pressed(player_id, "jump")
		action_just = GameState.is_action_just_pressed(player_id, "action")

	if move_dir != 0.0:
		facing = 1 if move_dir > 0.0 else -1

	# Speed multipliers
	var spd_mult := float(char_stats.get("speed_mult", 1.0)) * (1.42 if speed_timer > 0.0 else 1.0)
	var target_max := (BASE_RUN_SPEED if run_held else BASE_WALK_SPEED) * spd_mult
	if in_water:
		target_max *= 0.72 * float(char_stats.get("swim_mult", 1.0))

	var on_floor := is_on_floor()
	if on_floor:
		if not was_on_floor:
			land_timer = 0.08
		coyote_timer = 0.11
	else:
		coyote_timer = maxf(0.0, coyote_timer - delta)
	was_on_floor = on_floor

	if jump_just:
		jump_buffer = 0.12
	else:
		jump_buffer = maxf(0.0, jump_buffer - delta)

	# Horizontal accel / ice friction decel
	var eff_accel := BASE_ACCEL * (0.42 if not on_floor else (0.38 if ground_friction < 0.4 else 1.0))
	var eff_decel := BASE_DECEL * ground_friction * (0.35 if not on_floor else 1.0)
	if move_dir != 0.0:
		velocity.x = move_toward(velocity.x, move_dir * target_max, eff_accel * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, eff_decel * delta)

	# Swimming vs normal platforming jump/gravity
	var jump_mult := float(char_stats.get("jump_mult", 1.0)) * (1.34 if super_jump_timer > 0.0 else 1.0)
	if in_water:
		velocity += water_current * delta
		water_current = Vector2.ZERO
		if jump_just:
			velocity.y = SWIM_UP_VEL * (1.12 if super_jump_timer > 0.0 else 1.0)
			AudioManager.play_sfx("jump", 0.15)
		velocity.y = minf(velocity.y + BASE_GRAVITY * gravity_mult * delta, SWIM_MAX_FALL)
	else:
		# Jump / Coyote / Flight Flap
		if jump_buffer > 0.0 and coyote_timer > 0.0:
			velocity.y = BASE_JUMP_VEL * jump_mult
			coyote_timer = 0.0
			jump_buffer = 0.0
			AudioManager.play_sfx("super_jump" if super_jump_timer > 0.0 else "jump", 0.06)
			AudioManager.vibrate(14)
		elif jump_just and flight_timer > 0.0:
			# Flight Power aerial flap!
			velocity.y = -215.0
			AudioManager.play_sfx("jump", 0.12)
			var gp := get_parent()
			if gp and gp.has_method("spawn_burst"):
				gp.spawn_burst(global_position + Vector2(0, 8), Color(0.8, 0.96, 1.0), 4)

		# Variable jump height cut on early release
		if not jump_held and velocity.y < -95.0:
			velocity.y += BASE_GRAVITY * 1.45 * delta

		# Sir Pip feather-glide perk while falling with jump held
		var grav := BASE_GRAVITY * gravity_mult
		if char_id == GameState.CHAR_SIR_PIP and jump_held and velocity.y > 0.0:
			grav *= 0.72
		if flight_timer > 0.0 and jump_held and velocity.y > 0.0:
			grav *= 0.35
		velocity.y = minf(velocity.y + grav * delta, MAX_FALL_VEL)

	# Fire / Ice Action Projectile
	if action_just and shoot_cooldown <= 0.0:
		if form == Form.FIRE:
			_shoot_projectile(0) # FIRE
		elif form == Form.ICE:
			_shoot_projectile(1) # ICE

	move_and_slide()

	# Check ceiling bumps (breakable bricks & reward/hidden blocks) & crumbling platforms
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		var n := col.get_normal()
		if n.y > 0.6 and collider and collider.has_method("on_hit_from_below"):
			collider.on_hit_from_below(self)
		elif n.y < -0.6 and collider and collider.has_method("trigger_step"):
			collider.trigger_step()

	# Keep inside horizontal level bounds
	global_position.x = clampf(global_position.x, 8.0, level_width_px - 8.0)

	# Pit fall check
	if global_position.y > level_height_px + 48.0:
		kill_player()

	_update_visuals(on_floor, move_dir, run_held)


func _shoot_projectile(kind_int: int) -> void:
	shoot_cooldown = 0.28
	var gp := get_parent()
	if not gp or not gp.has_method("spawn_projectile"):
		return
	var pvel := Vector2(facing * (250.0 if kind_int == 0 else 290.0), -40.0 if kind_int == 0 else 0.0)
	gp.spawn_projectile(kind_int, global_position + Vector2(facing * 10, -2), pvel, player_id)
	AudioManager.play_sfx("fireball" if kind_int == 0 else "ice_shard", 0.08)


func bounce_off_enemy() -> void:
	var hold := GameState.is_action_held(player_id, "jump")
	velocity.y = -285.0 if hold else -210.0


func take_damage() -> void:
	if is_dead or is_invincible():
		return
	if has_shield:
		has_shield = false
		invuln_timer = 1.4
		AudioManager.play_sfx("shield_break")
		state_changed.emit(player_id)
		var gp := get_parent()
		if gp and gp.has_method("spawn_burst"):
			gp.spawn_burst(global_position, Color(0.35, 0.88, 1.0), 10)
		return
	if form != Form.SMALL:
		form = Form.SMALL
		invuln_timer = 1.6
		hurt_timer = 0.35
		_update_form_collider()
		AudioManager.play_sfx("hurt")
		AudioManager.vibrate(45)
		velocity.y = -180.0
		state_changed.emit(player_id)
		return
	kill_player()


func kill_player() -> void:
	if is_dead:
		return
	is_dead = true
	AudioManager.play_sfx("defeat")
	AudioManager.vibrate(80)
	sprite.frame = 14 # defeat
	GameState.set_player_lives(player_id, GameState.get_player_lives(player_id) - 1)
	var out := GameState.get_player_lives(player_id) <= 0
	state_changed.emit(player_id)
	died.emit(player_id, out)


func start_coop_respawn(target_pos_callable: Callable, delay: float = 2.2) -> void:
	bubble_target_fn = target_pos_callable
	is_respawning_bubble = true
	respawn_timer = delay
	visible = false
	set_deferred("collision_layer", 0)


func revive_at(pos: Vector2) -> void:
	is_dead = false
	is_respawning_bubble = false
	visible = true
	global_position = pos
	velocity = Vector2.ZERO
	invuln_timer = 2.5
	form = Form.SMALL
	_update_form_collider()
	set_deferred("collision_layer", 2)
	state_changed.emit(player_id)


func _update_visuals(on_floor: bool, move_dir: float, run_held: bool) -> void:
	sprite.flip_h = (facing < 0)
	shield_visual.visible = has_shield

	# Color tint for active power-ups
	if star_timer > 0.0:
		var hue := fmod(anim_time * 4.0, 1.0)
		sprite.modulate = Color.from_hsv(hue, 0.55, 1.0)
	elif form == Form.FIRE:
		sprite.modulate = Color(1.0, 0.78, 0.62)
	elif form == Form.ICE:
		sprite.modulate = Color(0.68, 0.94, 1.0)
	else:
		sprite.modulate = Color.WHITE

	# Invulnerability blink
	if invuln_timer > 0.0:
		sprite.visible = int(anim_time * 16.0) % 2 == 0
	else:
		sprite.visible = true

	# Animation frame selection (16-frame sheet)
	if transform_timer > 0.0:
		sprite.frame = 13
	elif hurt_timer > 0.0:
		sprite.frame = 12
	elif in_water and not on_floor:
		sprite.frame = 10 + (int(anim_time * 6.0) % 2)
	elif not on_floor:
		sprite.frame = 7 if velocity.y < 0.0 else 8
	elif land_timer > 0.0:
		sprite.frame = 9
	elif absf(velocity.x) > 12.0 or move_dir != 0.0:
		if run_held and absf(velocity.x) > 100.0:
			sprite.frame = 5 + (int(anim_time * 14.0) % 2)
		else:
			sprite.frame = 2 + (int(anim_time * 10.0) % 3)
	else:
		sprite.frame = int(anim_time * 2.5) % 2
