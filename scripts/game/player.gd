extends CharacterBody2D
## Original playable hero controller (Sir Pip / Lyra) — Classic 3-Form Progression (v3.0.0).
## STRICT MANDATORY RULES:
##   SMALL + MUSHROOM ("big")     -> BIG
##   BIG   + FIRE FLOWER ("fire") -> FIRE
##   SMALL + FIRE FLOWER ("fire") -> DOES NOT activate Fire Form! (No skipping progression.)
##   FIRE  + DAMAGE               -> BIG   (NOT Small!)
##   BIG   + DAMAGE               -> SMALL
##   SMALL + DAMAGE               -> LOSE ONE LIFE
##   SHIELD ("shield")            -> Separate temporary defensive bubble (12s, absorbs 1 hit).
##                                   Does NOT change main form or unlock Fire Form!
##   FIREBALL                     -> Only usable in FIRE form, max 2 active per player, 0.38s cooldown.

signal died(player_id: int, out_of_lives: bool)
signal state_changed(player_id: int)

enum Form { SMALL, BIG, FIRE }

@export var player_id: int = 1
var char_id: String = "sir_pip"
var char_stats: Dictionary = {}
var sheet_cache: Dictionary = {}

# Exactly 3 main forms (independent per player!)
var form: Form = Form.SMALL

# Separate temporary Shield power (does NOT change form!)
var shield_timer: float = 0.0
const SHIELD_DURATION := 12.0

# Optional temporary utility timers
var star_timer: float = 0.0
var flight_timer: float = 0.0
var speed_timer: float = 0.0
var super_jump_timer: float = 0.0
var invuln_timer: float = 0.0
var hurt_timer: float = 0.0
var transform_timer: float = 0.0
var attack_anim_timer: float = 0.0
var shoot_cooldown: float = 0.0
var trail_timer: float = 0.0
var is_dead: bool = false
var is_respawning_bubble: bool = false
var respawn_timer: float = 0.0
var bubble_target_fn: Callable = Callable()

# Physics tuning (16px tile world)
const BASE_WALK_SPEED := 114.0
const BASE_RUN_SPEED := 168.0
const BASE_ACCEL := 880.0
const BASE_DECEL := 780.0
const BASE_JUMP_VEL := -322.0
const BASE_GRAVITY := 880.0
const MAX_FALL_VEL := 380.0
const SWIM_UP_VEL := -132.0
const SWIM_MAX_FALL := 92.0
const FIRE_COOLDOWN := 0.38
const MAX_ACTIVE_FIREBALLS := 2

const STAR_MAX := 10.0
const FLIGHT_MAX := 12.0
const SPEED_MAX := 10.0
const JUMP_MAX := 12.0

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
var aura_ring: Polygon2D
var shield_visual: Node2D
var col_shape: CollisionShape2D
var rect_shape: RectangleShape2D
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
	collision_mask = 1

	# Preload the 3 distinct form sprite sheets (Small, Big, Fire)
	for fkey in ["small", "big", "fire"]:
		var path: String = str(char_stats.get("sheet_" + fkey, "res://assets/sprites/char_sir_pip_small.png"))
		if ResourceLoader.exists(path):
			sheet_cache[fkey] = load(path)

	rect_shape = RectangleShape2D.new()
	rect_shape.size = Vector2(12, 18)
	col_shape = CollisionShape2D.new()
	col_shape.shape = rect_shape
	col_shape.position = Vector2(0, 2)
	add_child(col_shape)

	# Subtle glowing power aura ring behind hero
	aura_ring = Polygon2D.new()
	var apts := PackedVector2Array()
	for i in range(16):
		var a := (float(i) / 16.0) * TAU
		apts.append(Vector2(cos(a) * 14.0, sin(a) * 16.0))
	aura_ring.polygon = apts
	aura_ring.visible = false
	add_child(aura_ring)

	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.hframes = 18
	add_child(sprite)

	# Separate temporary Shield bubble visual
	shield_visual = Node2D.new()
	var sh_ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in range(20):
		var a := (float(i) / 20.0) * TAU
		pts.append(Vector2(cos(a) * 15.0, sin(a) * 17.0))
	sh_ring.polygon = pts
	sh_ring.color = Color(0.28, 0.88, 1.0, 0.28)
	shield_visual.add_child(sh_ring)
	var sh_rim := Line2D.new()
	pts.append(pts[0])
	sh_rim.points = pts
	sh_rim.width = 1.8
	sh_rim.default_color = Color(0.76, 0.96, 1.0, 0.92)
	shield_visual.add_child(sh_rim)
	shield_visual.visible = false
	add_child(shield_visual)

	badge_label = Label.new()
	badge_label.text = "P1" if player_id == 1 else "P2"
	badge_label.position = Vector2(-8, -28)
	badge_label.add_theme_font_size_override("font_size", 8)
	badge_label.add_theme_color_override("font_color", Color(0.42, 0.86, 1.0) if player_id == 1 else Color(1.0, 0.56, 0.42))
	badge_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	badge_label.add_theme_constant_override("shadow_offset_x", 1)
	badge_label.add_theme_constant_override("shadow_offset_y", 1)
	badge_label.visible = (GameState.mode == GameState.GameMode.LOCAL_COOP)
	add_child(badge_label)

	# Restore persistent power state across levels from GameState singleton!
	form = GameState.get_player_form(player_id) as Form
	_update_form_visual_and_collider()


func _form_key() -> String:
	match form:
		Form.BIG: return "big"
		Form.FIRE: return "fire"
		_: return "small"


func get_form_name() -> String:
	match form:
		Form.BIG: return "BIG"
		Form.FIRE: return "FIRE"
		_: return "SMALL"


func _update_form_visual_and_collider() -> void:
	var fkey := _form_key()
	if sheet_cache.has(fkey):
		sprite.texture = sheet_cache[fkey]
	sprite.hframes = 18

	# Feet always align cleanly at local y = +11 so growth goes UPWARD (no floor clipping!)
	if form == Form.SMALL:
		rect_shape.size = Vector2(12, 18)
		col_shape.position = Vector2(0, 2)
		sprite.position = Vector2(0, 0)
		aura_ring.position = Vector2(0, 0)
		aura_ring.scale = Vector2(0.95, 0.95)
		shield_visual.position = Vector2(0, 0)
		shield_visual.scale = Vector2(0.92, 0.92)
		badge_label.position = Vector2(-8, -24)
	else:
		rect_shape.size = Vector2(14, 26)
		col_shape.position = Vector2(0, -2)
		sprite.position = Vector2(0, -4)
		aura_ring.position = Vector2(0, -3)
		aura_ring.scale = Vector2(1.18, 1.24)
		shield_visual.position = Vector2(0, -3)
		shield_visual.scale = Vector2(1.16, 1.22)
		badge_label.position = Vector2(-8, -32)


func apply_powerup(pu: String) -> bool:
	## Applies classic strict progression rules. Returns true if a transformation/effect applied.
	var gp: Node = GameState.get_game_root()
	var changed_form := false

	match pu:
		"big": # Mushroom
			if form == Form.SMALL:
				form = Form.BIG
				changed_form = true
			else:
				# Already BIG or FIRE: bonus points, keep current form!
				GameState.add_score(300, player_id)
				if gp and gp.has_method("spawn_popup"):
					gp.spawn_popup(global_position, "+300", Color(1.0, 0.92, 0.35))
		"fire": # Fire Flower — STRICT RULE: Small Form MUST NOT jump directly to Fire Form!
			if form == Form.SMALL:
				GameState.add_score(250, player_id)
				if gp and gp.has_method("spawn_popup"):
					gp.spawn_popup(global_position, "NEED BIG FIRST!", Color(1.0, 0.72, 0.28))
				return false
			if form == Form.BIG:
				form = Form.FIRE
				changed_form = true
			else:
				GameState.add_score(500, player_id)
				if gp and gp.has_method("spawn_popup"):
					gp.spawn_popup(global_position, "+500", Color(1.0, 0.68, 0.25))
		"shield": # Separate temporary defensive Shield (NEVER changes main form!)
			shield_timer = SHIELD_DURATION
			if gp and gp.has_method("spawn_popup"):
				gp.spawn_popup(global_position, "SHIELD 12s!", Color(0.35, 0.92, 1.0))
			if gp and gp.has_method("spawn_burst"):
				gp.spawn_burst(global_position, Color(0.35, 0.92, 1.0), 10)
		"star":
			star_timer = STAR_MAX
		"flight":
			flight_timer = FLIGHT_MAX
		"speed":
			speed_timer = SPEED_MAX
		"jump":
			super_jump_timer = JUMP_MAX
		"life":
			GameState.add_player_life(player_id, 1)

	if changed_form:
		GameState.set_player_form(player_id, int(form))
		transform_timer = 0.42
		AudioManager.play_sfx("transform")
		_play_transform_pop()
		if is_on_floor():
			global_position.y -= 2.0
		if gp and gp.has_method("spawn_burst"):
			var bc := Color(1.0, 0.45, 0.14) if form == Form.FIRE else Color(1.0, 0.88, 0.25)
			gp.spawn_burst(global_position, bc, 14)

	_update_form_visual_and_collider()
	state_changed.emit(player_id)
	return true


func has_shield_active() -> bool:
	return shield_timer > 0.0


func _play_transform_pop() -> void:
	var tw := create_tween()
	sprite.scale = Vector2(1.36, 1.36)
	tw.tween_property(sprite, "scale", Vector2(1.0, 1.0), 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func is_big_or_higher() -> bool:
	return form != Form.SMALL


func is_fire_form() -> bool:
	return form == Form.FIRE


func is_invincible() -> bool:
	return star_timer > 0.0 or invuln_timer > 0.0 or is_respawning_bubble


func get_portrait_path() -> String:
	if form == Form.FIRE:
		return str(char_stats.get("portrait_fire", char_stats.get("portrait", "")))
	return str(char_stats.get("portrait", "res://assets/sprites/portrait_sir_pip.png"))


func get_active_power_badges() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if form == Form.FIRE:
		out.append({"id": "fire", "icon": "res://assets/sprites/pu_fire.png", "label": "FIRE FORM", "ratio": 1.0, "color": Color(1.0, 0.50, 0.14)})
	elif form == Form.BIG:
		out.append({"id": "big", "icon": "res://assets/sprites/pu_big.png", "label": "BIG FORM", "ratio": 1.0, "color": Color(1.0, 0.45, 0.48)})
	if shield_timer > 0.0:
		out.append({"id": "shield", "icon": "res://assets/sprites/pu_shield.png", "label": "SHIELD %ds" % int(ceil(shield_timer)), "ratio": shield_timer / SHIELD_DURATION, "color": Color(0.32, 0.88, 1.0)})
	if star_timer > 0.0:
		out.append({"id": "star", "icon": "res://assets/sprites/pu_star.png", "label": "STAR %ds" % int(ceil(star_timer)), "ratio": star_timer / STAR_MAX, "color": Color(1.0, 0.90, 0.25)})
	if flight_timer > 0.0:
		out.append({"id": "flight", "icon": "res://assets/sprites/pu_flight.png", "label": "FLY %ds" % int(ceil(flight_timer)), "ratio": flight_timer / FLIGHT_MAX, "color": Color(0.75, 0.92, 1.0)})
	if speed_timer > 0.0:
		out.append({"id": "speed", "icon": "res://assets/sprites/pu_speed.png", "label": "SPD %ds" % int(ceil(speed_timer)), "ratio": speed_timer / SPEED_MAX, "color": Color(0.30, 0.72, 1.0)})
	if super_jump_timer > 0.0:
		out.append({"id": "jump", "icon": "res://assets/sprites/pu_jump.png", "label": "JMP %ds" % int(ceil(super_jump_timer)), "ratio": super_jump_timer / JUMP_MAX, "color": Color(1.0, 0.65, 0.25)})
	return out


func get_active_timers_summary() -> Array[String]:
	var out: Array[String] = []
	for b in get_active_power_badges():
		out.append(str(b["label"]))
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

	# Clean expiration of temporary items (restores normal stats automatically!)
	if shield_timer > 0.0: shield_timer = maxf(0.0, shield_timer - delta)
	if star_timer > 0.0: star_timer = maxf(0.0, star_timer - delta)
	if flight_timer > 0.0: flight_timer = maxf(0.0, flight_timer - delta)
	if speed_timer > 0.0: speed_timer = maxf(0.0, speed_timer - delta)
	if super_jump_timer > 0.0: super_jump_timer = maxf(0.0, super_jump_timer - delta)
	if invuln_timer > 0.0: invuln_timer = maxf(0.0, invuln_timer - delta)
	if hurt_timer > 0.0: hurt_timer = maxf(0.0, hurt_timer - delta)
	if transform_timer > 0.0: transform_timer = maxf(0.0, transform_timer - delta)
	if attack_anim_timer > 0.0: attack_anim_timer = maxf(0.0, attack_anim_timer - delta)
	if shoot_cooldown > 0.0: shoot_cooldown = maxf(0.0, shoot_cooldown - delta)
	if land_timer > 0.0: land_timer = maxf(0.0, land_timer - delta)

	var move_dir := 0.0
	var run_held := false
	var jump_held := false
	var jump_just := false
	var action_just := false
	if controls_enabled:
		if GameState.is_action_held(player_id, "left"): move_dir -= 1.0
		if GameState.is_action_held(player_id, "right"): move_dir += 1.0
		run_held = GameState.is_action_held(player_id, "run")
		jump_held = GameState.is_action_held(player_id, "jump")
		jump_just = GameState.is_action_just_pressed(player_id, "jump")
		action_just = GameState.is_action_just_pressed(player_id, "action")

	if move_dir != 0.0:
		facing = 1 if move_dir > 0.0 else -1

	var spd_mult := float(char_stats.get("speed_mult", 1.0)) * (1.40 if speed_timer > 0.0 else 1.0)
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

	var eff_accel := BASE_ACCEL * (0.44 if not on_floor else (0.38 if ground_friction < 0.4 else 1.0))
	var eff_decel := BASE_DECEL * ground_friction * (0.35 if not on_floor else 1.0)
	if move_dir != 0.0:
		velocity.x = move_toward(velocity.x, move_dir * target_max, eff_accel * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, eff_decel * delta)

	var jump_mult := float(char_stats.get("jump_mult", 1.0)) * (1.35 if super_jump_timer > 0.0 else 1.0)
	if in_water:
		velocity += water_current * delta
		water_current = Vector2.ZERO
		if jump_just:
			velocity.y = SWIM_UP_VEL * (1.12 if super_jump_timer > 0.0 else 1.0)
			AudioManager.play_sfx("jump", 0.15)
		velocity.y = minf(velocity.y + BASE_GRAVITY * gravity_mult * delta, SWIM_MAX_FALL)
	else:
		if jump_buffer > 0.0 and coyote_timer > 0.0:
			velocity.y = BASE_JUMP_VEL * jump_mult
			coyote_timer = 0.0
			jump_buffer = 0.0
			AudioManager.play_sfx("super_jump" if super_jump_timer > 0.0 else "jump", 0.06)
			AudioManager.vibrate(14)
		elif jump_just and flight_timer > 0.0:
			velocity.y = -225.0
			AudioManager.play_sfx("jump", 0.12)
			var gp2: Node = GameState.get_game_root()
			if gp2 and gp2.has_method("spawn_burst"):
				gp2.spawn_burst(global_position + Vector2(0, 8), Color(0.82, 0.96, 1.0), 5)

		if not jump_held and velocity.y < -95.0:
			velocity.y += BASE_GRAVITY * 1.45 * delta

		var grav := BASE_GRAVITY * gravity_mult
		if char_id == GameState.CHAR_SIR_PIP and jump_held and velocity.y > 0.0:
			grav *= 0.72
		if flight_timer > 0.0 and jump_held and velocity.y > 0.0:
			grav *= 0.32
		velocity.y = minf(velocity.y + grav * delta, MAX_FALL_VEL)

	# Fireball ONLY works in FIRE form!
	if action_just and form == Form.FIRE and shoot_cooldown <= 0.0:
		try_shoot_fireball()

	move_and_slide()

	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var collider := col.get_collider()
		var n := col.get_normal()
		if n.y > 0.6 and collider and collider.has_method("on_hit_from_below"):
			collider.on_hit_from_below(self)
		elif n.y < -0.6 and collider and collider.has_method("trigger_step"):
			collider.trigger_step()

	global_position.x = clampf(global_position.x, 8.0, level_width_px - 8.0)
	if global_position.y > level_height_px + 48.0:
		kill_player()

	trail_timer -= delta
	if trail_timer <= 0.0:
		var gp3: Node = GameState.get_game_root()
		if gp3 and gp3.has_method("spawn_burst"):
			if star_timer > 0.0:
				trail_timer = 0.14
				gp3.spawn_burst(global_position, Color.from_hsv(fmod(anim_time * 3.0, 1.0), 0.8, 1.0), 3)
			elif speed_timer > 0.0 and absf(velocity.x) > 80.0:
				trail_timer = 0.18
				gp3.spawn_burst(global_position + Vector2(-facing * 6, 8), Color(0.55, 0.88, 1.0), 2)

	_update_visuals(on_floor, move_dir, run_held)


func count_my_fireballs() -> int:
	var n := 0
	for p in get_tree().get_nodes_in_group("player_fireballs"):
		if int(p.get("owner_player_id")) == player_id:
			n += 1
	return n


func try_shoot_fireball() -> bool:
	## Classic fireball attack: ONLY works in FIRE form, max 2 active per player!
	if form != Form.FIRE or shoot_cooldown > 0.0:
		return false
	if count_my_fireballs() >= MAX_ACTIVE_FIREBALLS:
		return false
	var gp: Node = GameState.get_game_root()
	if not gp or not gp.has_method("spawn_projectile"):
		return false
	shoot_cooldown = FIRE_COOLDOWN
	attack_anim_timer = 0.24
	var muzzle := global_position + Vector2(facing * 14, -4)
	var pvel := Vector2(facing * 265.0, -45.0)
	var proj: Node = gp.spawn_projectile(0, muzzle, pvel, player_id)
	if proj:
		proj.add_to_group("player_fireballs")
	AudioManager.play_sfx("fireball", 0.08)
	if gp.has_method("spawn_burst"):
		gp.spawn_burst(muzzle, Color(1.0, 0.58, 0.16), 4)
	return true


func bounce_off_enemy() -> void:
	var hold := GameState.is_action_held(player_id, "jump")
	velocity.y = -290.0 if hold else -215.0


func take_damage() -> void:
	## STRICT CLASSIC DOWNGRADE ORDER:
	##   Active Shield -> consumes Shield, form untouched!
	##   FIRE          -> BIG
	##   BIG           -> SMALL
	##   SMALL         -> LOSE ONE LIFE
	if is_dead or is_invincible():
		return
	if shield_timer > 0.0:
		shield_timer = 0.0
		invuln_timer = 1.4
		AudioManager.play_sfx("shield_break")
		state_changed.emit(player_id)
		var gp: Node = GameState.get_game_root()
		if gp and gp.has_method("spawn_burst"):
			gp.spawn_burst(global_position, Color(0.35, 0.90, 1.0), 12)
		if gp and gp.has_method("spawn_popup"):
			gp.spawn_popup(global_position, "SHIELD BROKEN!", Color(0.45, 0.92, 1.0))
		return

	if form == Form.FIRE:
		form = Form.BIG
		GameState.set_player_form(player_id, int(form))
		invuln_timer = 1.6
		hurt_timer = 0.35
		_update_form_visual_and_collider()
		AudioManager.play_sfx("hurt")
		AudioManager.vibrate(45)
		velocity.y = -180.0
		state_changed.emit(player_id)
		return

	if form == Form.BIG:
		form = Form.SMALL
		GameState.set_player_form(player_id, int(form))
		invuln_timer = 1.6
		hurt_timer = 0.35
		_update_form_visual_and_collider()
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
	form = Form.SMALL
	GameState.set_player_form(player_id, int(Form.SMALL))
	AudioManager.play_sfx("defeat")
	AudioManager.vibrate(80)
	sprite.frame = 14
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
	GameState.set_player_form(player_id, int(Form.SMALL))
	shield_timer = 0.0
	star_timer = 0.0
	flight_timer = 0.0
	speed_timer = 0.0
	super_jump_timer = 0.0
	_update_form_visual_and_collider()
	set_deferred("collision_layer", 2)
	state_changed.emit(player_id)


func _update_visuals(on_floor: bool, move_dir: float, run_held: bool) -> void:
	sprite.flip_h = (facing < 0)
	shield_visual.visible = (shield_timer > 0.0)
	if shield_timer > 0.0:
		# Pulse faster when shield is about to expire (<3s)
		var pulse_spd := 10.0 if shield_timer < 3.0 else 3.5
		shield_visual.modulate.a = 0.65 + 0.35 * sin(anim_time * pulse_spd)
		shield_visual.rotation = sin(anim_time * 3.0) * 0.12

	if star_timer > 0.0:
		aura_ring.visible = true
		var hue := fmod(anim_time * 4.0, 1.0)
		aura_ring.color = Color.from_hsv(hue, 0.8, 1.0, 0.36)
		sprite.modulate = Color.from_hsv(hue, 0.35, 1.0)
	elif form == Form.FIRE:
		aura_ring.visible = true
		aura_ring.color = Color(1.0, 0.45, 0.10, 0.24 + 0.08 * sin(anim_time * 8.0))
		sprite.modulate = Color.WHITE
	elif flight_timer > 0.0:
		aura_ring.visible = true
		aura_ring.color = Color(0.85, 0.96, 1.0, 0.20)
		sprite.modulate = Color.WHITE
	else:
		aura_ring.visible = false
		sprite.modulate = Color.WHITE

	if invuln_timer > 0.0:
		sprite.visible = int(anim_time * 16.0) % 2 == 0
	else:
		sprite.visible = true

	if transform_timer > 0.0:
		sprite.frame = 13
	elif hurt_timer > 0.0:
		sprite.frame = 12
	elif attack_anim_timer > 0.0:
		sprite.frame = 16
	elif flight_timer > 0.0 and not on_floor:
		sprite.frame = 17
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
