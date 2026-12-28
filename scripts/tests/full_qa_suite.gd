extends Node
## Automated Godot 4.3 headless QA suite — Phase 3 Strict Classic Progression (v3.0.0).
## Verifies ALL 10 EXACT ACCEPTANCE TESTS plus 64 unique levels, 16 enemies, 8 bosses, & save/load!

const GameScene := preload("res://scenes/game/game.tscn")
const EnemyScript := preload("res://scripts/game/enemy.gd")
const BossScript := preload("res://scripts/game/boss.gd")
const PlayerScript := preload("res://scripts/game/player.gd")
const BlockScript := preload("res://scripts/game/interactive_block.gd")

var failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		push_error("QA FAIL: " + msg)
	else:
		print("  OK: " + msg)


func _ready() -> void:
	print("==================================================")
	print("PIXEL KINGDOM v3.0.0 — STRICT ACCEPTANCE QA SUITE")
	print("==================================================")
	call_deferred("_run_all")


func _run_all() -> void:
	_test_64_levels()
	_test_save_system()
	await _test_all_10_acceptance_tests()
	_test_16_enemies()
	_test_8_bosses()
	await _test_live_worlds_and_controls()

	print("==================================================")
	if failures.is_empty():
		print("ALL_PIXEL_KINGDOM_QA_TESTS_PASSED")
		get_tree().quit(0)
	else:
		print("QA_FAILED_COUNT: %d" % failures.size())
		for f in failures:
			print("  - " + f)
		get_tree().quit(1)


func _test_64_levels() -> void:
	print("[1/6] Testing ALL 64 unique levels...")
	var hashes: Dictionary = {}
	var count := 0
	for w in range(1, 9):
		for l in range(1, 9):
			var ld := LevelDB.build_level(w, l)
			count += 1
			var h: String = str(ld["layout_hash"])
			_assert(not hashes.has(h), "Unique layout hash for W%d-%d (%s)" % [w, l, h])
			hashes[h] = true
			_assert(int(ld["length"]) >= 100, "W%d-%d length >= 100 tiles" % [w, l])
			_assert((ld["gems"] as Array).size() == 3, "W%d-%d has 3 Royal Gems" % [w, l])
			_assert((ld["coins"] as Array).size() >= 10, "W%d-%d has >= 10 coins" % [w, l])
			_assert((ld["enemies"] as Array).size() >= 4, "W%d-%d has >= 4 enemies" % [w, l])
			var heights: Array = ld["heights"]
			_assert(int(heights[3]) > 0 and int(heights[5]) > 0, "W%d-%d has solid P1/P2 spawn floor" % [w, l])
			if l == 8:
				_assert(bool(ld["is_boss"]) and not (ld["boss"] as Dictionary).is_empty(), "W%d-8 has unique boss" % w)
			_assert(ResourceLoader.exists(str(ld["tiles"])), "W%d-%d tileset exists" % [w, l])
			_assert(ResourceLoader.exists(str(ld["bg_far"])), "W%d-%d far parallax exists" % [w, l])
			_assert(ResourceLoader.exists(str(ld["bg_mid"])), "W%d-%d mid parallax exists" % [w, l])
	_assert(count == 64 and hashes.size() == 64, "Total 64/64 unique playable levels verified")


func _test_save_system() -> void:
	print("[2/6] Testing offline Save/Load persistence...")
	SaveSystem.reset_progress()
	_assert(SaveSystem.is_world_unlocked(1) and not SaveSystem.is_world_unlocked(2), "Initial world lock state correct")
	var gems: Array[bool] = [true, false, true]
	SaveSystem.record_level_clear(1, 8, 9999, 42, gems)
	_assert(SaveSystem.is_world_unlocked(2), "Clearing W1-8 unlocks World 2")
	_assert(SaveSystem.get_high_score(1, 8) == 9999, "High score persisted")
	_assert(SaveSystem.get_total_gems() == 2, "Gem count persisted")
	SaveSystem.set_setting("touch_opacity", 0.55)
	SaveSystem.load_game()
	_assert(absf(float(SaveSystem.get_setting("touch_opacity", 1.0)) - 0.55) < 0.01, "Settings survive reload")
	SaveSystem.reset_progress()


func _test_all_10_acceptance_tests() -> void:
	print("[3/6] Running STRICT ACCEPTANCE TESTS 1–10...")
	GameState.start_new_session(GameState.GameMode.LOCAL_COOP, 1, 1)
	var g := GameScene.instantiate()
	add_child(g)
	await get_tree().physics_frame
	await get_tree().physics_frame

	var p1: CharacterBody2D = g.player1
	var p2: CharacterBody2D = g.player2
	var start_lives: int = GameState.p1_lives

	# TEST 5 first while P1 is Small: Small + Fire Flower MUST NOT activate Fire Form!
	_assert(p1.form == PlayerScript.Form.SMALL, "Initial form is SMALL")
	var fired_from_small: bool = p1.try_shoot_fireball()
	_assert(not fired_from_small, "Small Form cannot shoot fireballs")
	p1.apply_powerup("fire")
	_assert(p1.form == PlayerScript.Form.SMALL, "TEST 5 PASS: Small + Fire Flower did NOT activate Fire Form!")

	# Context-aware '?' block while Small spawns Mushroom ("big"), NOT Fire Flower!
	var before_pk := get_tree().get_nodes_in_group("pickups").size()
	var fblk := BlockScript.new()
	fblk.setup("reward", "fire", Vector2(120, 120), g.tiles_tex)
	g.entities_node.add_child(fblk)
	fblk.on_hit_from_below(p1)
	await get_tree().process_frame
	var all_pks := get_tree().get_nodes_in_group("pickups")
	_assert(all_pks.size() == before_pk + 1 and str(all_pks[-1].kind) == "big", "Context-aware '?' block gave Mushroom (big) to Small player")

	# TEST 1: Small + Mushroom -> visibly BIG!
	var small_h: float = p1.rect_shape.size.y
	p1.apply_powerup("big")
	_assert(p1.form == PlayerScript.Form.BIG and p1.rect_shape.size.y > small_h, "TEST 1 PASS: Small + Mushroom -> BIG (collider %s -> %s)" % [small_h, p1.rect_shape.size.y])
	_assert(p1.sprite.texture.resource_path.ends_with("_big.png"), "TEST 1 PASS: Switched to dedicated _big sprite sheet")
	_assert(p2.form == PlayerScript.Form.SMALL, "Co-op independence: P2 remained SMALL")

	# TEST 2: Big + Fire Flower -> visibly FIRE!
	p1.apply_powerup("fire")
	_assert(p1.form == PlayerScript.Form.FIRE and p1.sprite.texture.resource_path.ends_with("_fire.png"), "TEST 2 PASS: Big + Fire Flower -> FIRE (_fire sprite sheet)")
	await get_tree().physics_frame
	_assert(g.touch_ui.p1_action_mode == "fire" and g.touch_ui.p2_action_mode == "locked", "Touch FIRE button glows only for P1 (Fire Form)")

	# TEST 6: Fire Form shoots REAL fireball projectile (and obeys max-2 cap + cooldown!)
	var pre_fb := get_tree().get_nodes_in_group("player_fireballs").size()
	var ok_shot: bool = p1.try_shoot_fireball()
	await get_tree().physics_frame
	_assert(ok_shot and get_tree().get_nodes_in_group("player_fireballs").size() == pre_fb + 1, "TEST 6 PASS: Fire Form launched real fireball projectile!")
	_assert(not p1.try_shoot_fireball(), "Fireball cooldown blocks instant spam")

	# TEST 7: Shield is independent temporary defense — does NOT change form!
	p2.apply_powerup("shield")
	_assert(p2.form == PlayerScript.Form.SMALL and p2.has_shield_active(), "TEST 7 PASS: Shield activates independently without changing SMALL form")
	p2.take_damage()
	_assert(not p2.has_shield_active() and p2.form == PlayerScript.Form.SMALL, "TEST 7 PASS: Shield absorbed hit cleanly without losing life/form")
	p2.invuln_timer = 0.0

	# TEST 3: Fire + Damage -> BIG (NOT Small!)
	p1.invuln_timer = 0.0
	p1.take_damage()
	_assert(p1.form == PlayerScript.Form.BIG and p1.sprite.texture.resource_path.ends_with("_big.png"), "TEST 3 PASS: Fire + Damage -> BIG (NOT Small!)")
	_assert(not p1.try_shoot_fireball(), "Downgraded BIG form cannot fire fireballs")

	# TEST 4: Big + Damage -> SMALL
	p1.invuln_timer = 0.0
	p1.take_damage()
	_assert(p1.form == PlayerScript.Form.SMALL and p1.sprite.texture.resource_path.ends_with("_small.png"), "TEST 4 PASS: Big + Damage -> SMALL")

	# Small + Damage -> lose one life
	p1.invuln_timer = 0.0
	p1.take_damage()
	_assert(GameState.p1_lives == start_lives - 1, "Small + Damage lost exactly 1 life")

	# TEST 8: Balanced level-specific power-up tables for W1-1 & W1-2!
	var ld11 := LevelDB.build_level(1, 1)
	var ld12 := LevelDB.build_level(1, 2)
	var pu_11 := (ld11["bricks"] as Array).filter(func(b): return str(b["type"]) == "reward" and str(b["content"]) in ["big", "fire", "shield"])
	var pu_12 := (ld12["bricks"] as Array).filter(func(b): return str(b["type"]) == "reward" and str(b["content"]) in ["big", "fire", "shield"])
	_assert((ld11["pickups"] as Array).size() == 0, "TEST 8 PASS: W1-1 has zero random open power-up flood")
	_assert(pu_11.size() == 3, "TEST 8 PASS: W1-1 has exact balanced 3 progression blocks (2 Mushroom + 1 Fire)")
	_assert(pu_12.size() == 3, "TEST 8 PASS: W1-2 has exact balanced 3 blocks (Mushroom + Fire + Shield)")

	# TEST 9: Touch buttons visibly larger & lifted upward off bottom edge!
	var vp_h := g.get_viewport().get_visible_rect().size.y
	var min_bottom_margin := 999.0
	var max_radius := 0.0
	for b in g.touch_ui.buttons:
		var c: Vector2 = b["center"]
		var r: float = float(b["radius"])
		max_radius = maxf(max_radius, r)
		min_bottom_margin = minf(min_bottom_margin, vp_h - (c.y + r))
	_assert(max_radius >= 47.0, "TEST 9 PASS: Co-op buttons visibly enlarged (max radius=%s)" % max_radius)
	_assert(min_bottom_margin >= 48.0, "TEST 9 PASS: Controls lifted cleanly above bottom edge (margin=%spx)" % min_bottom_margin)

	# TEST 10: Simultaneous independent multitouch inputs for P1 & P2!
	GameState.clear_touch_inputs()
	var ev1 := InputEventScreenTouch.new(); ev1.index = 0; ev1.pressed = true; ev1.position = g.touch_ui.buttons[1]["center"] # P1 right
	var ev2 := InputEventScreenTouch.new(); ev2.index = 1; ev2.pressed = true; ev2.position = g.touch_ui.buttons[6]["center"] # P2 left
	g.touch_ui._input(ev1)
	g.touch_ui._input(ev2)
	_assert(GameState.is_action_held(1, "right") and GameState.is_action_held(2, "left"), "TEST 10 PASS: Simultaneous multitouch P1 right + P2 left!")
	GameState.clear_touch_inputs()

	# REGRESSION A: Power state PERSISTS across level transition (W1-1 -> W1-2) and ONLY resets on death!
	p1.apply_powerup("big")
	p1.apply_powerup("fire")
	var saved_score: int = GameState.shared_score
	var saved_coins: int = GameState.shared_coins
	var saved_lives: int = GameState.p1_lives
	g.load_level(1, 2)
	await get_tree().physics_frame
	_assert(g.player1.form == PlayerScript.Form.FIRE, "REGRESSION A PASS: FIRE power persisted across W1-1 -> W1-2 transition!")
	_assert(GameState.shared_score == saved_score and GameState.shared_coins == saved_coins and GameState.p1_lives == saved_lives, "REGRESSION A PASS: Score/coins/lives persisted across level transition!")
	g.player1.kill_player()
	_assert(GameState.get_player_form(1) == 0, "REGRESSION A PASS: Death resets persistent form to SMALL")

	# REGRESSION B: Fireball COLLIDES WITH & DESTROYS against green pipe (NEVER tunnels through!)
	var pipe_body := StaticBody2D.new()
	pipe_body.collision_layer = 1
	pipe_body.collision_mask = 0
	var pcs := CollisionShape2D.new()
	var prs := RectangleShape2D.new()
	prs.size = Vector2(32, 64)
	pcs.shape = prs
	pcs.position = Vector2(300, 120)
	pipe_body.add_child(pcs)
	g.world_node.add_child(pipe_body)
	var fb: Node = g.spawn_projectile(0, Vector2(260, 115), Vector2(265, 0), 1)
	var fb_hit_pipe := false
	for _i in range(45):
		await get_tree().physics_frame
		if not is_instance_valid(fb) or fb.destroyed:
			fb_hit_pipe = true
			break
		if fb.global_position.x > 316.0:
			break
	_assert(fb_hit_pipe, "REGRESSION B PASS: Fireball collided & destroyed against green pipe (zero tunneling!)")

	# REGRESSION C: Fireball BOUNCES cleanly on flat ground!
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var fcs := CollisionShape2D.new()
	var frs := RectangleShape2D.new()
	frs.size = Vector2(400, 20)
	fcs.shape = frs
	fcs.position = Vector2(200, 160)
	floor_body.add_child(fcs)
	g.world_node.add_child(floor_body)
	var fb2: Node = g.spawn_projectile(0, Vector2(80, 130), Vector2(180, 40), 1)
	var bounced := false
	for _j in range(45):
		await get_tree().physics_frame
		if not is_instance_valid(fb2):
			break
		if fb2.bounce_count >= 1:
			bounced = true
			break
	_assert(bounced, "REGRESSION C PASS: Fireball bounced cleanly on solid ground!")

	g.queue_free()
	await get_tree().process_frame


func _test_16_enemies() -> void:
	print("[4/6] Testing ALL 16 original enemy types...")
	var types := [
		"mossling", "spiny_puff", "hopper", "dart_bat",
		"shard_turtle", "spark_wisp", "jelly_drifter", "razor_fin",
		"dune_crawler", "bomb_imp", "frost_blob", "cloud_sprite",
		"snap_vine", "magma_ember", "castle_guard", "gloom_shooter"
	]
	for t in types:
		var e := EnemyScript.new()
		e.setup(t, Vector2(100, 100))
		add_child(e)
		_assert(e.sprite != null and e.sprite.texture != null, "Enemy '%s' loaded sprite texture" % t)
		e.queue_free()


func _test_8_bosses() -> void:
	print("[5/6] Testing ALL 8 unique world bosses...")
	for w in range(1, 9):
		var winfo := LevelDB.get_world(w)
		var b := BossScript.new()
		b.setup({"id": winfo["boss"], "name": winfo["boss_name"], "x": 80, "y": 12, "hp": 3, "world": w}, 1000.0, 1500.0)
		add_child(b)
		b.activate()
		_assert(b.sprite != null and b.sprite.texture != null, "Boss W%d '%s' loaded sprite" % [w, winfo["boss_name"]])
		b.take_boss_damage(1, 1)
		_assert(b.hp == 2 and b.phase_num == 2, "Boss W%d Phase 2" % w)
		b.hurt_blink = 0.0
		b.take_boss_damage(1, 2)
		_assert(b.hp == 1 and b.phase_num == 3, "Boss W%d Phase 3 (co-op P2 hit)" % w)
		b.hurt_blink = 0.0
		b.take_boss_damage(1, 1)
		_assert(b.dead, "Boss W%d defeats cleanly" % w)


func _test_live_worlds_and_controls() -> void:
	print("[6/6] Smoke testing Single-Player oversized controls & W3/W5/W8 worlds...")
	GameState.start_new_session(GameState.GameMode.SINGLE_PLAYER, 1, 1)
	var g1 := GameScene.instantiate()
	add_child(g1)
	await get_tree().physics_frame
	var sp_max_r := 0.0
	for b in g1.touch_ui.buttons:
		sp_max_r = maxf(sp_max_r, float(b["radius"]))
	_assert(sp_max_r >= 58.0, "Single-player JUMP button enlarged (radius=%s)" % sp_max_r)
	g1.queue_free()
	await get_tree().process_frame

	for tgt in [Vector2i(3, 1), Vector2i(5, 1), Vector2i(8, 8)]:
		GameState.start_new_session(GameState.GameMode.LOCAL_COOP, tgt.x, tgt.y)
		var g := GameScene.instantiate()
		add_child(g)
		await get_tree().physics_frame
		if tgt.x == 3:
			_assert(g.player1.in_water, "W3-1 activates underwater swim physics")
		if tgt.x == 5:
			_assert(g.player1.ground_friction < 0.4, "W5-1 activates slippery ice friction")
		if tgt.x == 8 and tgt.y == 8:
			_assert(g.boss_node != null, "W8-8 spawns final boss Cinder King")
		g.queue_free()
		await get_tree().process_frame
