extends Node2D
## Complete gameplay host — Phase 2 Overhaul.
##  - Registers in group "game_controller" (permanently fixes Bug #1!)
##  - Multi-layer ParallaxBackground (far sky/castle/rainbow + mid hills/islands/trees/crystals)
##  - Lightweight ambient world particles (snow, bubbles, embers, pollen, spores, sand!)
##  - Merged horizontal StaticBody2D terrain spans (5x-10x fewer physics bodies for 60 FPS!)
##  - Spawns physical guaranteed power-up pickups + all interactive blocks, enemies & bosses
##  - Syncs live Fire/Ice action button icons on circular TouchControls & HUD portrait/badges

const PlayerScript := preload("res://scripts/game/player.gd")
const EnemyScript := preload("res://scripts/game/enemy.gd")
const BossScript := preload("res://scripts/game/boss.gd")
const BlockScript := preload("res://scripts/game/interactive_block.gd")
const PlatformScript := preload("res://scripts/game/moving_platform.gd")
const PickupScript := preload("res://scripts/game/pickup.gd")
const ProjectileScript := preload("res://scripts/game/projectile.gd")
const HudScript := preload("res://scripts/game/hud.gd")
const TouchScript := preload("res://scripts/game/touch_controls.gd")
const FX := preload("res://scripts/game/world_effects.gd")

const TILE := 16

var level_data: Dictionary = {}
var world_node: Node2D
var entities_node: Node2D
var camera: Camera2D
var hud: CanvasLayer
var touch_ui: CanvasLayer
var parallax_bg: ParallaxBackground
var far_sprite: Sprite2D
var mid_sprite: Sprite2D
var ambient_layer: CanvasLayer
var ambient_particles: Array[Dictionary] = []
var ambient_draw: Control

var player1: CharacterBody2D
var player2: CharacterBody2D
var boss_node: CharacterBody2D

var time_left: float = 260.0
var stage_finished: bool = false
var is_paused: bool = false
var checkpoint_flag: Sprite2D
var checkpoint_activated: bool = false
var level_w_px: float = 2000.0
var level_h_px: float = 320.0
var tiles_tex: Texture2D
var _tex_cache: Dictionary = {}

var liquid_zones: Array[Dictionary] = []
var current_zones: Array[Dictionary] = []
var fire_jet_nodes: Array[Dictionary] = []
var hazard_rects: Array[Rect2] = []


func _get_tex(path: String) -> Texture2D:
	if not _tex_cache.has(path) and ResourceLoader.exists(path):
		_tex_cache[path] = load(path)
	return _tex_cache.get(path, null)


func _ready() -> void:
	add_to_group("game_controller")
	process_mode = Node.PROCESS_MODE_PAUSABLE

	# ── MULTI-LAYER PARALLAX BACKGROUND ──
	parallax_bg = ParallaxBackground.new()
	parallax_bg.layer = -20
	add_child(parallax_bg)

	var far_layer := ParallaxLayer.new()
	far_layer.motion_scale = Vector2(0.18, 0.0)
	far_layer.motion_mirroring = Vector2(1280, 0)
	parallax_bg.add_child(far_layer)
	far_sprite = Sprite2D.new()
	far_sprite.centered = false
	far_sprite.scale = Vector2(1280.0 / 480.0, 720.0 / 270.0)
	far_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	far_layer.add_child(far_sprite)

	var mid_layer := ParallaxLayer.new()
	mid_layer.motion_scale = Vector2(0.42, 0.0)
	mid_layer.motion_mirroring = Vector2(1280, 0)
	parallax_bg.add_child(mid_layer)
	mid_sprite = Sprite2D.new()
	mid_sprite.centered = false
	mid_sprite.scale = Vector2(1280.0 / 480.0, 720.0 / 270.0)
	mid_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mid_layer.add_child(mid_sprite)

	# ── AMBIENT ENVIRONMENTAL PARTICLES (snow, bubbles, embers, spores, pollen) ──
	ambient_layer = CanvasLayer.new()
	ambient_layer.layer = 5
	add_child(ambient_layer)
	ambient_draw = Control.new()
	ambient_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	ambient_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ambient_draw.draw.connect(_on_draw_ambient)
	ambient_layer.add_child(ambient_draw)

	world_node = Node2D.new()
	add_child(world_node)
	entities_node = Node2D.new()
	add_child(entities_node)

	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.5
	camera.zoom = Vector2(2.6, 2.6)
	add_child(camera)

	hud = HudScript.new()
	hud.pause_requested.connect(_toggle_pause)
	hud.resume_requested.connect(_resume_game)
	hud.restart_requested.connect(_restart_level)
	hud.next_level_requested.connect(_go_next_level)
	hud.map_requested.connect(_go_world_map)
	hud.menu_requested.connect(_go_main_menu)
	add_child(hud)

	touch_ui = TouchScript.new()
	add_child(touch_ui)

	load_level(GameState.current_world, GameState.current_level)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if not stage_finished and not is_paused and is_inside_tree():
			_pause_game()


func _init_ambient_particles(world: int) -> void:
	ambient_particles.clear()
	var cnt := 22
	var col := Color(1.0, 0.98, 0.72, 0.55)
	var vx := -18.0
	var vy := 14.0
	match world:
		1: col = Color(1.0, 0.98, 0.78, 0.52); vx = -14.0; vy = 10.0 # sunlit pollen
		2: col = Color(0.45, 0.90, 1.0, 0.55); vx = 6.0; vy = -8.0 # cave crystal dust
		3: col = Color(0.82, 0.97, 1.0, 0.50); vx = 4.0; vy = -34.0 # rising bubbles
		4: col = Color(1.0, 0.85, 0.45, 0.45); vx = -48.0; vy = 6.0 # desert sand motes
		5: col = Color(1.0, 1.0, 1.0, 0.82); vx = -24.0; vy = 52.0 # falling snowflakes
		6: col = Color(1.0, 1.0, 1.0, 0.52); vx = -68.0; vy = 4.0 # sky wind streaks
		7: col = Color(0.55, 1.0, 0.72, 0.55); vx = 8.0; vy = -12.0 # forest spores
		8: col = Color(1.0, 0.52, 0.14, 0.82); vx = -10.0; vy = -44.0 # rising lava embers
	for _i in range(cnt):
		ambient_particles.append({
			"pos": Vector2(randf() * 1280.0, randf() * 720.0),
			"vel": Vector2(vx * randf_range(0.6, 1.3), vy * randf_range(0.6, 1.4)),
			"size": randf_range(2.5, 5.5),
			"color": col,
		})


func _on_draw_ambient() -> void:
	var w := int(level_data.get("world", 1))
	for pt in ambient_particles:
		var pos: Vector2 = pt["pos"]
		var sz: float = float(pt["size"])
		var col: Color = pt["color"]
		if w == 3:
			ambient_draw.draw_arc(pos, sz, 0, TAU, 10, col, 1.5)
		elif w == 6:
			ambient_draw.draw_line(pos, pos + Vector2(sz * 4.0, 0), col, 1.8)
		else:
			ambient_draw.draw_circle(pos, sz * 0.6, col)


func load_level(world: int, level: int) -> void:
	stage_finished = false
	is_paused = false
	get_tree().paused = false
	checkpoint_activated = GameState.checkpoint_active
	liquid_zones.clear()
	current_zones.clear()
	fire_jet_nodes.clear()
	hazard_rects.clear()
	boss_node = null

	for c in world_node.get_children():
		c.queue_free()
	for c in entities_node.get_children():
		c.queue_free()

	level_data = LevelDB.build_level(world, level)
	time_left = float(level_data["time_limit"])
	level_w_px = float(level_data["length"] * TILE)
	level_h_px = float(level_data["height"] * TILE)
	tiles_tex = _get_tex(str(level_data["tiles"]))
	far_sprite.texture = _get_tex(str(level_data.get("bg_far", level_data["bg"])))
	mid_sprite.texture = _get_tex(str(level_data.get("bg_mid", "")))

	_init_ambient_particles(world)
	AudioManager.play_music(str(level_data["music"]), true)

	_build_terrain()
	_build_props_and_entities()
	_spawn_players()

	camera.limit_left = 0
	camera.limit_top = 0
	camera.limit_right = int(level_w_px)
	camera.limit_bottom = int(level_h_px + 32)
	if player1:
		camera.global_position = player1.global_position + Vector2(60, -20)
	camera.reset_smoothing()
	hud.clear_overlay()
	hud.set_boss_hp(0, 1, "")
	touch_ui.refresh_settings()


func _add_tile_sprite(parent: Node2D, tile_x: int, tile_y: int, atlas_x: int, atlas_y: int, z: int = 0) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = tiles_tex
	sp.region_enabled = true
	sp.region_rect = Rect2(atlas_x * 16, atlas_y * 16, 16, 16)
	sp.position = Vector2(tile_x * 16 + 8, tile_y * 16 + 8)
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sp.z_index = z
	parent.add_child(sp)
	return sp


func _add_solid_rect(parent: Node2D, x: float, y: float, w: float, h: float) -> void:
	var sb := StaticBody2D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = Vector2(w, h)
	cs.shape = rs
	cs.position = Vector2(x + w * 0.5, y + h * 0.5)
	sb.add_child(cs)
	parent.add_child(sb)


func _build_terrain() -> void:
	var heights: Array = level_data["heights"]
	var length: int = int(level_data["length"])
	var ceiling_y: int = int(level_data["ceiling_y"])
	var world_h: int = int(level_data["height"])

	# Draw tile sprites + MERGE adjacent equal-height columns into single StaticBody2D spans (5x-10x faster physics!)
	var span_start := -1
	var span_h := -1
	for x in range(length):
		var h: int = int(heights[x])
		if h >= 0:
			_add_tile_sprite(world_node, x, h, 0, 0)
			for yy in range(h + 1, world_h):
				_add_tile_sprite(world_node, x, yy, 1, 0)
			if h == span_h:
				pass
			else:
				if span_start >= 0:
					_add_solid_rect(world_node, span_start * 16.0, span_h * 16.0, (x - span_start) * 16.0, (world_h - span_h) * 16.0)
				span_start = x
				span_h = h
		else:
			if span_start >= 0:
				_add_solid_rect(world_node, span_start * 16.0, span_h * 16.0, (x - span_start) * 16.0, (world_h - span_h) * 16.0)
				span_start = -1
				span_h = -1
		if ceiling_y >= 0:
			for cy in range(0, ceiling_y + 1):
				_add_tile_sprite(world_node, x, cy, 5, 0)

	if span_start >= 0:
		_add_solid_rect(world_node, span_start * 16.0, span_h * 16.0, (length - span_start) * 16.0, (world_h - span_h) * 16.0)
	if ceiling_y >= 0:
		_add_solid_rect(world_node, 0.0, 0.0, length * 16.0, (ceiling_y + 1) * 16.0)

	# Rich decorative world props (bushes, flowers, trees)
	for d in level_data["decors"]:
		var dx: int = int(d["x"])
		var dy: int = int(d["y"])
		match str(d["kind"]):
			"bush":
				_add_tile_sprite(world_node, dx, dy, 0, 2, -2)
				_add_tile_sprite(world_node, dx + 1, dy, 1, 2, -2)
				_add_tile_sprite(world_node, dx + 2, dy, 2, 2, -2)
			"flower":
				_add_tile_sprite(world_node, dx, dy, 3, 2, -1)
			"crate":
				_add_tile_sprite(world_node, dx, dy, 4, 2, -1)

	# Interactive blocks
	for b in level_data["bricks"]:
		var blk := BlockScript.new()
		blk.setup(str(b["type"]), str(b["content"]), Vector2(int(b["x"]) * 16 + 8, int(b["y"]) * 16 + 8), tiles_tex)
		entities_node.add_child(blk)

	# Glossy warp pipes / tunnels
	for p in level_data["pipes"]:
		var px: int = int(p["x"])
		var py: int = int(p["y_top"])
		var ph: int = int(p["height"])
		_add_tile_sprite(world_node, px, py, 6, 0, 1)
		_add_tile_sprite(world_node, px + 1, py, 7, 0, 1)
		for row in range(1, ph):
			_add_tile_sprite(world_node, px, py + row, 0, 1, 1)
			_add_tile_sprite(world_node, px + 1, py + row, 1, 1, 1)
		_add_solid_rect(world_node, px * 16.0, py * 16.0, 32.0, ph * 16.0)
		if bool(p.get("has_plant", false)):
			var vine := EnemyScript.new()
			vine.setup("snap_vine", Vector2(px * 16 + 16, py * 16 - 4))
			entities_node.add_child(vine)
		elif bool(p.get("is_bonus", false)):
			for bi in range(3):
				spawn_pickup("coin", Vector2(px * 16 + 8 + bi * 12, py * 16 - 26))

	# Spikes
	for sp_pos in level_data["spikes"]:
		var sx: int = sp_pos.x
		var sy: int = sp_pos.y
		_add_tile_sprite(world_node, sx, sy, 2, 1, 1)
		hazard_rects.append(Rect2(sx * 16 + 2, sy * 16 + 6, 12, 10))

	# Liquids
	for lq in level_data["liquids"]:
		var lx: int = int(lq["x"])
		var ly: int = int(lq["y_top"])
		var lw: int = int(lq["w"])
		var kind: String = str(lq["kind"])
		var rect_px := Rect2(lx * 16, ly * 16, lw * 16, (world_h - ly) * 16)
		liquid_zones.append({"rect": rect_px, "kind": kind})
		if kind == "lava":
			hazard_rects.append(Rect2(rect_px.position.x, rect_px.position.y + 4, rect_px.size.x, rect_px.size.y))
			for xx in range(lx, mini(length, lx + lw)):
				_add_tile_sprite(world_node, xx, ly, 3, 1, 2)
				for yy in range(ly + 1, world_h):
					_add_tile_sprite(world_node, xx, yy, 4, 1, 2)
		else:
			var tint := ColorRect.new()
			tint.position = rect_px.position
			tint.size = rect_px.size
			tint.color = Color(0.08, 0.56, 0.88, 0.25)
			tint.z_index = 12
			world_node.add_child(tint)

	# Water currents
	for cz in level_data["currents"]:
		var r := Rect2(int(cz["x"]) * 16, int(cz["y"]) * 16, int(cz["w"]) * 16, int(cz["h"]) * 16)
		current_zones.append({"rect": r, "dir": cz["dir"] * 120.0})


func _build_props_and_entities() -> void:
	for mp in level_data["platforms"]:
		var plat := PlatformScript.new()
		plat.setup(Vector2(int(mp["x"]) * 16, int(mp["y"]) * 16), int(mp["w"]), str(mp["mode"]), int(mp["range"]), float(mp["speed"]), tiles_tex)
		entities_node.add_child(plat)

	for fj in level_data["fire_jets"]:
		var fx: float = int(fj["x"]) * 16.0
		var fy: float = int(fj["y"]) * 16.0
		var cr := ColorRect.new()
		cr.position = Vector2(fx, fy - 72.0)
		cr.size = Vector2(10, 72.0)
		cr.color = Color(1.0, 0.45, 0.12, 0.85)
		cr.z_index = 6
		world_node.add_child(cr)
		fire_jet_nodes.append({"rect": Rect2(fx, fy - 72.0, 10, 72.0), "sprite": cr, "period": float(fj["period"]), "t": randf() * 2.0})

	for cpos in level_data["coins"]:
		spawn_pickup("coin", Vector2(cpos.x * 16 + 8, cpos.y * 16 + 8))

	# Guaranteed physical glowing power-ups right inside the level!
	for pk in level_data.get("pickups", []):
		spawn_pickup(str(pk["kind"]), Vector2(int(pk["x"]) * 16 + 8, int(pk["y"]) * 16 + 8), false)

	var gems: Array = level_data["gems"]
	for i in range(gems.size()):
		if not GameState.level_gems_collected[i]:
			var gp: Vector2i = gems[i]
			spawn_pickup("gem", Vector2(gp.x * 16 + 8, gp.y * 16 + 8), false, i)

	for e in level_data["enemies"]:
		var en := EnemyScript.new()
		en.setup(str(e["type"]), Vector2(int(e["x"]) * 16 + 8, int(e["y"]) * 16 + 8))
		entities_node.add_child(en)

	if not bool(level_data["is_boss"]):
		var cpx := int(level_data["checkpoint_x"])
		var cpy := int(level_data["checkpoint_y"])
		checkpoint_flag = _add_tile_sprite(world_node, cpx, cpy, 7, 2, 2)
		checkpoint_flag.scale = Vector2(1.4, 1.8)
		checkpoint_flag.modulate = Color(0.35, 1.0, 0.55) if checkpoint_activated else Color.WHITE

	var gx := int(level_data["goal_x"])
	var gy := int(level_data["goal_y"])
	if bool(level_data["is_boss"]):
		var bspec: Dictionary = level_data["boss"]
		var a_left := float(level_data["boss_arena_start"]) * 16.0
		var a_right := level_w_px - 16.0
		boss_node = BossScript.new()
		boss_node.setup(bspec, a_left, a_right)
		boss_node.hp_changed.connect(hud.set_boss_hp)
		boss_node.defeated.connect(_on_boss_defeated)
		entities_node.add_child(boss_node)
		for cy in range(gy - 4, gy + 1):
			for cx in range(gx + 2, gx + 5):
				_add_tile_sprite(world_node, cx, cy, 6, 2, -1)
	else:
		var pole := ColorRect.new()
		pole.position = Vector2(gx * 16 + 6, (gy - 5) * 16)
		pole.size = Vector2(4, 96)
		pole.color = Color(0.95, 0.92, 0.85)
		pole.z_index = 2
		world_node.add_child(pole)
		var ball := ColorRect.new()
		ball.position = Vector2(gx * 16 + 4, (gy - 5) * 16 - 5)
		ball.size = Vector2(8, 8)
		ball.color = Color(1.0, 0.86, 0.25)
		ball.z_index = 3
		world_node.add_child(ball)
		var flag := ColorRect.new()
		flag.position = Vector2(gx * 16 + 10, (gy - 5) * 16 + 2)
		flag.size = Vector2(22, 14)
		flag.color = Color(1.0, 0.84, 0.22)
		flag.z_index = 3
		world_node.add_child(flag)
		for cy in range(gy - 3, gy + 1):
			for cx in range(gx + 2, mini(int(level_data["length"]), gx + 6)):
				_add_tile_sprite(world_node, cx, cy, 6, 2, -1)


func _spawn_players() -> void:
	var sp1: Vector2 = GameState.checkpoint_pos if checkpoint_activated and GameState.checkpoint_pos != Vector2.ZERO else level_data["spawn_p1"]
	var fric := float(level_data["friction"])
	var gmult := float(level_data["gravity_mult"])
	var is_w := bool(level_data["water_level"])

	player1 = PlayerScript.new()
	player1.setup(1, GameState.p1_char, sp1, fric, gmult, is_w, level_w_px, level_h_px)
	player1.died.connect(_on_player_died)
	player1.state_changed.connect(func(_pid): _sync_touch_action_modes())
	entities_node.add_child(player1)

	if GameState.mode == GameState.GameMode.LOCAL_COOP:
		player2 = PlayerScript.new()
		player2.setup(2, GameState.p2_char, sp1 + Vector2(22, 0), fric, gmult, is_w, level_w_px, level_h_px)
		player2.died.connect(_on_player_died)
		player2.state_changed.connect(func(_pid): _sync_touch_action_modes())
		entities_node.add_child(player2)
	else:
		player2 = null
	_sync_touch_action_modes()


func _physics_process(delta: float) -> void:
	if stage_finished or is_paused:
		return

	if Input.is_action_just_pressed("ui_pause"):
		_toggle_pause()
		return

	# Update ambient environmental particles
	for pt in ambient_particles:
		var pos: Vector2 = pt["pos"] + (pt["vel"] as Vector2) * delta
		if pos.x < -12: pos.x = 1292
		elif pos.x > 1292: pos.x = -12
		if pos.y < -12: pos.y = 732
		elif pos.y > 732: pos.y = -12
		pt["pos"] = pos
	ambient_draw.queue_redraw()

	time_left = maxf(0.0, time_left - delta)
	if time_left <= 0.0:
		if player1 and not player1.is_dead: player1.kill_player()
		if player2 and not player2.is_dead: player2.kill_player()

	for fj in fire_jet_nodes:
		fj["t"] = float(fj["t"]) + delta
		var on := fmod(float(fj["t"]), float(fj["period"])) < float(fj["period"]) * 0.45
		var sp: ColorRect = fj["sprite"]
		sp.visible = on
		if on:
			var jr: Rect2 = fj["rect"]
			for p in [player1, player2]:
				if p and not p.is_dead and jr.has_point(p.global_position):
					p.take_damage()

	var goal_x_px := float(level_data["goal_x"]) * 16.0
	var cp_x_px := float(level_data["checkpoint_x"]) * 16.0
	for p in [player1, player2]:
		if p == null or p.is_dead:
			continue
		if not bool(level_data["water_level"]):
			var now_w := false
			for lq in liquid_zones:
				if str(lq["kind"]) == "water" and (lq["rect"] as Rect2).has_point(p.global_position):
					now_w = true
					break
			p.in_water = now_w
		for cz in current_zones:
			if (cz["rect"] as Rect2).has_point(p.global_position):
				p.water_current = cz["dir"]
		for hr in hazard_rects:
			if hr.has_point(p.global_position + Vector2(0, 6)):
				p.take_damage()

		if not bool(level_data["is_boss"]) and not checkpoint_activated and p.global_position.x >= cp_x_px:
			checkpoint_activated = true
			GameState.checkpoint_active = true
			GameState.checkpoint_pos = Vector2(cp_x_px, float(level_data["checkpoint_y"]) * 16.0 - 12.0)
			AudioManager.play_sfx("checkpoint")
			if checkpoint_flag:
				checkpoint_flag.modulate = Color(0.35, 1.0, 0.55)
			spawn_popup(p.global_position, "CHECKPOINT!", Color(0.35, 1.0, 0.55))

		if not bool(level_data["is_boss"]) and p.global_position.x >= goal_x_px:
			_trigger_stage_clear(false)
			return

	# Sync circular FIRE button glow state strictly with FIRE form!
	_sync_touch_action_modes()

	_update_camera(delta)
	hud.update_stats(player1, player2, time_left)


func _sync_touch_action_modes() -> void:
	if touch_ui == null:
		return
	var m1 := "fire" if (player1 and player1.form == PlayerScript.Form.FIRE) else "locked"
	var m2 := "fire" if (player2 and player2.form == PlayerScript.Form.FIRE) else "locked"
	touch_ui.set_player_action_modes(m1, m2)


func _update_camera(delta: float) -> void:
	var alive: Array[Node2D] = []
	if player1 and not player1.is_dead: alive.append(player1)
	if player2 and not player2.is_dead: alive.append(player2)
	if alive.is_empty():
		return

	if alive.size() == 1:
		camera.global_position = alive[0].global_position + Vector2(40, -18)
		camera.zoom = camera.zoom.lerp(Vector2(2.6, 2.6), delta * 4.5)
	else:
		var p_a := alive[0].global_position
		var p_b := alive[1].global_position
		var mid := (p_a + p_b) * 0.5 + Vector2(0, -18)
		var dist_x := absf(p_a.x - p_b.x) + 120.0
		var dist_y := absf(p_a.y - p_b.y) + 96.0
		var vp := get_viewport_rect().size
		var zx := vp.x / maxf(dist_x, 380.0)
		var zy := vp.y / maxf(dist_y, 240.0)
		var target_z := clampf(minf(zx, zy), 1.35, 2.6)
		camera.global_position = mid
		camera.zoom = camera.zoom.lerp(Vector2(target_z, target_z), delta * 5.0)


func _on_player_died(pid: int, out_of_lives: bool) -> void:
	if GameState.mode == GameState.GameMode.SINGLE_PLAYER:
		if out_of_lives:
			stage_finished = true
			hud.show_game_over()
		else:
			await get_tree().create_timer(1.2).timeout
			if is_inside_tree():
				GameState.reset_run_for_level(GameState.current_world, GameState.current_level, checkpoint_activated)
				load_level(GameState.current_world, GameState.current_level)
	else:
		var other := player2 if pid == 1 else player1
		var fallen := player1 if pid == 1 else player2
		if not out_of_lives and other and not other.is_dead:
			fallen.start_coop_respawn(func(): return other.global_position + Vector2(0, -24), 2.2)
			spawn_popup(other.global_position, "P%d RESPAWNING..." % pid, Color(1.0, 0.9, 0.35))
		elif (player1 == null or player1.is_dead) and (player2 == null or player2.is_dead):
			if GameState.p1_lives <= 0 and GameState.p2_lives <= 0:
				stage_finished = true
				hud.show_game_over()
			else:
				await get_tree().create_timer(1.2).timeout
				if is_inside_tree():
					if GameState.p1_lives <= 0: GameState.p1_lives = 1
					if GameState.p2_lives <= 0: GameState.p2_lives = 1
					load_level(GameState.current_world, GameState.current_level)


func _on_boss_defeated(bpos: Vector2, world_num: int) -> void:
	hud.set_boss_hp(0, 1, "")
	if world_num == 8:
		spawn_pickup("crown", bpos + Vector2(0, -16))
		spawn_popup(bpos + Vector2(0, -34), "CLAIM THE LOST CROWN!", Color(1.0, 0.92, 0.30))
	else:
		await get_tree().create_timer(1.3).timeout
		if is_inside_tree():
			_trigger_stage_clear(false)


func on_lost_crown_collected(pid: int) -> void:
	GameState.add_score(5000, pid)
	_trigger_stage_clear(true)


func _trigger_stage_clear(is_final: bool) -> void:
	if stage_finished:
		return
	stage_finished = true
	if player1: player1.controls_enabled = false
	if player2: player2.controls_enabled = false
	var time_bonus := int(time_left) * 10
	GameState.add_score(time_bonus, 1)
	AudioManager.play_music("music_victory", false)
	AudioManager.play_sfx("stage_clear")

	SaveSystem.record_level_clear(
		GameState.current_world,
		GameState.current_level,
		GameState.shared_score,
		GameState.shared_coins,
		GameState.level_gems_collected
	)
	var gc := 0
	for g in GameState.level_gems_collected:
		if g: gc += 1
	hud.show_stage_clear(str(level_data["title"]), gc, time_bonus, GameState.shared_score, is_final)


func spawn_pickup(kind: String, pos: Vector2, emerging: bool = false, gem_idx: int = 0) -> Node:
	var pk := PickupScript.new()
	pk.setup(kind, pos, emerging, gem_idx)
	entities_node.add_child(pk)
	return pk


func spawn_projectile(kind_int: int, pos: Vector2, vel: Vector2, owner_pid: int) -> Node:
	var pr := ProjectileScript.new()
	pr.setup(kind_int as ProjectileScript.Kind, pos, vel, owner_pid)
	entities_node.add_child(pr)
	return pr


func spawn_popup(pos: Vector2, text: String, col: Color) -> void:
	FX.create_popup(entities_node, pos, text, col)


func spawn_burst(pos: Vector2, col: Color, count: int = 8) -> void:
	FX.create_burst(entities_node, pos, col, count)


func _toggle_pause() -> void:
	if stage_finished:
		return
	if is_paused: _resume_game()
	else: _pause_game()


func _pause_game() -> void:
	is_paused = true
	get_tree().paused = true
	hud.show_pause()


func _resume_game() -> void:
	is_paused = false
	get_tree().paused = false
	hud.clear_overlay()


func _restart_level() -> void:
	get_tree().paused = false
	GameState.reset_run_for_level(GameState.current_world, GameState.current_level, false)
	load_level(GameState.current_world, GameState.current_level)


func _go_next_level() -> void:
	get_tree().paused = false
	var nxt := GameState.next_level_coords()
	if nxt == Vector2i.ZERO:
		get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
	else:
		GameState.reset_run_for_level(nxt.x, nxt.y, false)
		load_level(nxt.x, nxt.y)


func _go_world_map() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main/world_map.tscn")


func _go_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main/main_menu.tscn")
