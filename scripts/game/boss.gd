extends CharacterBody2D
## All 8 unique multi-phase World Bosses with cooperative combat,
## telegraphed attacks, boss HP bar signals, and defeat finale.

signal hp_changed(current: int, maximum: int, boss_name: String)
signal defeated(boss_pos: Vector2, world_num: int)

var boss_id: String = "boss_1_brambleback"
var boss_name: String = "BRAMBLEBACK"
var world_num: int = 1
var max_hp: int = 8
var hp: int = 8
var arena_left: float = 0.0
var arena_right: float = 0.0
var base_y: float = 0.0

var activated: bool = false
var dead: bool = false
var anim_t: float = 0.0
var action_timer: float = 1.6
var hurt_blink: float = 0.0
var facing: int = -1
var attack_cycle: int = 0
var phase_num: int = 1

var sprite: Sprite2D
var hitbox: Area2D


func setup(spec: Dictionary, p_arena_left: float, p_arena_right: float) -> void:
	boss_id = str(spec.get("id", "boss_1_brambleback"))
	boss_name = str(spec.get("name", "BOSS"))
	world_num = int(spec.get("world", 1))
	max_hp = int(spec.get("hp", 8))
	hp = max_hp
	arena_left = p_arena_left + 18.0
	arena_right = p_arena_right - 18.0
	global_position = Vector2(float(spec.get("x", 90)) * 16.0, float(spec.get("y", 12)) * 16.0)
	base_y = global_position.y


func _ready() -> void:
	add_to_group("boss")
	collision_layer = 4
	collision_mask = 1

	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(36, 38)
	cs.shape = rs
	add_child(cs)

	sprite = Sprite2D.new()
	var path := "res://assets/sprites/%s.png" % boss_id
	sprite.texture = load(path if ResourceLoader.exists(path) else "res://assets/sprites/boss_1_brambleback.png")
	sprite.hframes = 2
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

	hitbox = Area2D.new()
	hitbox.collision_layer = 4
	hitbox.collision_mask = 2
	var hc := CollisionShape2D.new()
	var hs := RectangleShape2D.new()
	hs.size = Vector2(38, 40)
	hc.shape = hs
	hitbox.add_child(hc)
	hitbox.body_entered.connect(_on_player_contact)
	add_child(hitbox)


func activate() -> void:
	if activated or dead:
		return
	activated = true
	AudioManager.play_sfx("boss_roar")
	hp_changed.emit(hp, max_hp, boss_name)


func _physics_process(delta: float) -> void:
	if dead:
		return
	anim_t += delta
	sprite.frame = int(anim_t * (6.0 if phase_num >= 2 else 3.8)) % 2
	sprite.flip_h = (facing > 0)

	if hurt_blink > 0.0:
		hurt_blink -= delta
		sprite.modulate = Color(1.0, 0.35, 0.35) if int(hurt_blink * 20.0) % 2 == 0 else Color.WHITE
	else:
		sprite.modulate = Color(1.0, 0.72, 0.72) if phase_num >= 3 else (Color(1.0, 0.88, 0.82) if phase_num == 2 else Color.WHITE)

	if not activated:
		# Wait until either player enters the arena
		for p in get_tree().get_nodes_in_group("players"):
			if not p.is_dead and p.global_position.x > arena_left - 48.0:
				activate()
				break
		return

	var flying_boss := (world_num in [2, 3, 6])
	if not flying_boss:
		velocity.y = minf(velocity.y + 720.0 * delta, 320.0)
	else:
		global_position.y = lerpf(global_position.y, base_y - 26.0 + sin(anim_t * 2.4) * 28.0, delta * 3.0)

	action_timer -= delta
	if action_timer <= 0.0:
		_do_boss_attack(flying_boss)
		var base_cd := 1.85 - float(phase_num - 1) * 0.32
		action_timer = maxf(0.85, base_cd)

	move_and_slide()
	global_position.x = clampf(global_position.x, arena_left, arena_right)
	if global_position.x <= arena_left + 2.0:
		facing = 1
	elif global_position.x >= arena_right - 2.0:
		facing = -1


func _do_boss_attack(flying: bool) -> void:
	attack_cycle += 1
	var target_x := arena_left + (arena_right - arena_left) * 0.5
	var players := get_tree().get_nodes_in_group("players")
	if not players.is_empty():
		var alive_p := players.filter(func(pl): return not pl.is_dead)
		if not alive_p.is_empty():
			var chosen = alive_p[attack_cycle % alive_p.size()]
			target_x = chosen.global_position.x
	facing = 1 if target_x > global_position.x else -1

	var spd := 75.0 + world_num * 8.0 + phase_num * 18.0
	if attack_cycle % 3 == 0:
		# Volley attack (radial orbs for Phase 2+/Cinder King!)
		var gp: Node = GameState.get_game_root()
		if gp and gp.has_method("spawn_projectile"):
			var count := 1 if phase_num == 1 else (2 if phase_num == 2 else 3)
			for i in range(count):
				var vy := -40.0 + float(i) * 45.0
				gp.spawn_projectile(2, global_position + Vector2(facing * 18, 0), Vector2(facing * (120.0 + world_num * 8.0), vy), 0)
			if world_num == 8:
				gp.spawn_projectile(2, global_position + Vector2(-facing * 18, -6), Vector2(-facing * 130.0, -30.0), 0)
		velocity.x = -facing * 30.0
	elif attack_cycle % 2 == 0 and not flying:
		# Leap slam!
		velocity.x = facing * spd
		velocity.y = -245.0 - phase_num * 20.0
	else:
		# Charge rush
		velocity.x = facing * (spd * 1.25)


func _on_player_contact(body: Node) -> void:
	if dead or not body.is_in_group("players"):
		return
	var pid: int = int(body.get("player_id")) if "player_id" in body else 1
	if body.star_timer > 0.0:
		take_boss_damage(1, pid, false)
		body.bounce_off_enemy()
		return
	var stomp: bool = body.velocity.y > 0.0 and body.global_position.y < global_position.y - 12.0
	if stomp:
		body.bounce_off_enemy()
		take_boss_damage(1, pid, false)
	elif body.has_method("take_damage"):
		body.take_damage()


func take_boss_damage(amount: int, attacker_pid: int, is_ice: bool = false) -> void:
	if dead or hurt_blink > 0.0:
		return
	hp = maxi(0, hp - amount)
	hurt_blink = 0.45
	GameState.add_score(250, attacker_pid)
	AudioManager.play_sfx("ice_shard" if is_ice else "stomp")
	hp_changed.emit(hp, max_hp, boss_name)

	var ratio := float(hp) / float(maxi(1, max_hp))
	if ratio <= 0.34:
		phase_num = 3
	elif ratio <= 0.67:
		phase_num = 2

	var gp: Node = GameState.get_game_root()
	if gp and gp.has_method("spawn_burst"):
		gp.spawn_burst(global_position, Color(1.0, 0.85, 0.25), 10)

	if hp <= 0:
		_die_finale(attacker_pid)


func _die_finale(killer_pid: int) -> void:
	dead = true
	AudioManager.play_sfx("bomb_boom")
	AudioManager.play_sfx("stage_clear")
	GameState.add_score(2000, killer_pid)
	var gp: Node = GameState.get_game_root()
	if gp and gp.has_method("spawn_burst"):
		gp.spawn_burst(global_position, Color(1.0, 0.72, 0.2), 20)
		gp.spawn_popup(global_position, boss_name + " DEFEATED!", Color(1.0, 0.92, 0.35))
	defeated.emit(global_position, world_num)
	queue_free()
