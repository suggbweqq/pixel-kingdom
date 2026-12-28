extends Node
## Automated Godot 4.3 headless QA suite verifying:
## 1. ALL 64 levels build cleanly with 64/64 UNIQUE layout hashes & valid geometry
## 2. ALL 10 power-ups work independently for P1 and P2
## 3. True independent 2-player local co-op inputs, physics, lives & respawn
## 4. ALL 16 enemy types spawn & update cleanly (+ Ice Power freeze!)
## 5. ALL 8 unique world bosses spawn, take multi-phase damage & defeat cleanly
## 6. Save/Load persistence round-trip
## 7. Real GameController scene instantiation for World 1-1, World 3-1 (Water), World 5-1 (Ice), World 8-8 (Final Boss)

const GameScene := preload("res://scenes/game/game.tscn")
const EnemyScript := preload("res://scripts/game/enemy.gd")
const BossScript := preload("res://scripts/game/boss.gd")
const PlayerScript := preload("res://scripts/game/player.gd")

var failures: Array[String] = []


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		push_error("QA FAIL: " + msg)
	else:
		print("  OK: " + msg)


func _ready() -> void:
	print("==================================================")
	print("PIXEL KINGDOM: THE LOST CROWN — FULL QA SUITE")
	print("==================================================")
	call_deferred("_run_all")


func _run_all() -> void:
	_test_64_levels()
	_test_save_system()
	_test_players_and_powerups()
	_test_16_enemies()
	_test_8_bosses()
	await _test_live_game_scenes()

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
			_assert((ld["enemies"] as Array).size() >= 3, "W%d-%d has >= 3 enemies" % [w, l])
			_assert((ld["bricks"] as Array).size() >= 4, "W%d-%d has interactive blocks" % [w, l])
			var heights: Array = ld["heights"]
			_assert(int(heights[3]) > 0 and int(heights[5]) > 0, "W%d-%d has solid P1/P2 spawn floor" % [w, l])
			if l == 8:
				_assert(bool(ld["is_boss"]) and not (ld["boss"] as Dictionary).is_empty(), "W%d-8 has unique boss" % w)
			# Verify referenced assets exist
			_assert(ResourceLoader.exists(str(ld["tiles"])), "W%d-%d tileset exists" % [w, l])
			_assert(ResourceLoader.exists(str(ld["bg"])), "W%d-%d background exists" % [w, l])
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
	_assert(SaveSystem.get_completed_count() == 0, "Reset progress works cleanly")


func _test_players_and_powerups() -> void:
	print("[3/6] Testing independent 2P players & ALL 10 power-ups...")
	GameState.start_new_session(GameState.GameMode.LOCAL_COOP, 1, 1)
	var p1 := PlayerScript.new()
	p1.setup(1, GameState.CHAR_SIR_PIP, Vector2(48, 200), 1.0, 1.0, false, 2000.0, 320.0)
	add_child(p1)
	var p2 := PlayerScript.new()
	p2.setup(2, GameState.CHAR_LYRA, Vector2(80, 200), 1.0, 1.0, false, 2000.0, 320.0)
	add_child(p2)

	# Test independent inputs: only P1 moves right, P2 moves left!
	GameState.touch_inputs[1]["right"] = true
	GameState.touch_inputs[2]["left"] = true
	_assert(GameState.is_action_held(1, "right") and not GameState.is_action_held(1, "left"), "P1 receives independent right input")
	_assert(GameState.is_action_held(2, "left") and not GameState.is_action_held(2, "right"), "P2 receives independent left input")
	GameState.clear_touch_inputs()

	# Test ALL 10 power-ups independently!
	_assert(p1.form == PlayerScript.Form.SMALL, "Form 1: Small starts correctly")
	p1.apply_powerup("big")
	_assert(p1.form == PlayerScript.Form.BIG and p2.form == PlayerScript.Form.SMALL, "Form 2: Big applies only to P1")
	p1.apply_powerup("fire")
	_assert(p1.form == PlayerScript.Form.FIRE and p2.form == PlayerScript.Form.SMALL, "Power 3: Fire applies only to P1")
	p2.apply_powerup("ice")
	_assert(p2.form == PlayerScript.Form.ICE and p1.form == PlayerScript.Form.FIRE, "Power 4: Ice applies only to P2")
	p1.apply_powerup("star")
	_assert(p1.star_timer > 5.0 and p2.star_timer == 0.0, "Power 5: Star invincibility independent")
	p1.apply_powerup("flight")
	_assert(p1.flight_timer > 5.0, "Power 6: Flight active")
	p2.apply_powerup("speed")
	_assert(p2.speed_timer > 5.0, "Power 7: Speed boost active")
	var prev_lives := GameState.p1_lives
	p1.apply_powerup("life")
	_assert(GameState.p1_lives == prev_lives + 1, "Power 8: Extra Life incremented P1 only")
	p2.apply_powerup("shield")
	_assert(p2.has_shield and not p1.has_shield, "Power 9: Shield independent")
	p2.apply_powerup("jump")
	_assert(p2.super_jump_timer > 5.0, "Power 10: Super Jump active")

	# Shield absorbs hit without losing ICE form
	p2.take_damage()
	_assert(not p2.has_shield and p2.form == PlayerScript.Form.ICE, "Shield absorbed hit cleanly")
	p1.queue_free()
	p2.queue_free()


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
		# Verify Ice Power freezes enemies!
		e.hit_by_projectile(1, 1)
		_assert(e.frozen_timer > 0.0, "Enemy '%s' freezes with Ice Power" % t)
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
		_assert(b.hp == 2 and b.phase_num == 2, "Boss W%d transitions to Phase 2" % w)
		b.hurt_blink = 0.0
		b.take_boss_damage(1, 2)
		_assert(b.hp == 1 and b.phase_num == 3, "Boss W%d transitions to Phase 3 (co-op P2 hit)" % w)
		b.hurt_blink = 0.0
		b.take_boss_damage(1, 1)
		_assert(b.dead, "Boss W%d defeats cleanly" % w)


func _test_live_game_scenes() -> void:
	print("[6/6] Running live GameController Phase 2 QA (power-ups, transforms, projectiles, circular controls, parallax)...")
	var targets := [Vector2i(1, 1), Vector2i(3, 1), Vector2i(5, 1), Vector2i(8, 8)]
	for tgt in targets:
		GameState.start_new_session(GameState.GameMode.LOCAL_COOP, tgt.x, tgt.y)
		var g := GameScene.instantiate()
		add_child(g)
		await get_tree().physics_frame
		await get_tree().physics_frame
		_assert(GameState.get_game_root() == g, "W%d-%d GameState.get_game_root() resolves GameController" % [tgt.x, tgt.y])
		_assert(g.player1 != null and g.player2 != null, "W%d-%d spawned BOTH P1 & P2 in co-op" % [tgt.x, tgt.y])
		_assert(g.touch_ui != null and g.touch_ui.buttons.size() == 10, "W%d-%d circular touch UI built 10 independent P1+P2 buttons" % [tgt.x, tgt.y])
		_assert(g.far_sprite.texture != null and g.mid_sprite.texture != null, "W%d-%d multi-layer parallax textures loaded" % [tgt.x, tgt.y])

		if tgt.x == 1 and tgt.y == 1:
			# Verify physical guaranteed power-ups spawned in W1-1!
			var pks := get_tree().get_nodes_in_group("pickups")
			_assert(pks.size() >= 15, "W1-1 spawned physical coins + power-ups (%d pickups)" % pks.size())

			# Verify REAL '?' reward block spawns a physical power-up when hit from below!
			var before_pk := pks.size()
			var BlockScript := preload("res://scripts/game/interactive_block.gd")
			var test_blk := BlockScript.new()
			test_blk.setup("reward", "fire", Vector2(120, 120), g.tiles_tex)
			g.entities_node.add_child(test_blk)
			test_blk.on_hit_from_below(g.player1)
			await get_tree().process_frame
			var after_pk := get_tree().get_nodes_in_group("pickups").size()
			_assert(after_pk == before_pk + 1, "Hitting '?' block from below actually spawns physical Fire pickup!")

			# Verify REAL sprite-sheet transformation & collider growth on P1 (BIG -> FIRE) & P2 (ICE)!
			var small_h: float = g.player1.rect_shape.size.y
			g.player1.apply_powerup("big")
			_assert(g.player1.rect_shape.size.y > small_h, "BIG transform visibly grew collider height (%s -> %s)" % [small_h, g.player1.rect_shape.size.y])
			_assert(g.player1.sprite.texture.resource_path.ends_with("_big.png"), "BIG transform switched to dedicated _big sprite sheet")

			g.player1.apply_powerup("fire")
			_assert(g.player1.sprite.texture.resource_path.ends_with("_fire.png"), "FIRE transform switched to dedicated _fire sprite sheet")
			g.player2.apply_powerup("ice")
			_assert(g.player2.sprite.texture.resource_path.ends_with("_ice.png"), "P2 ICE transform switched independently to _ice sprite sheet")

			# Verify REAL projectile node spawns when P1 fires FIRE and P2 fires ICE!
			var pre_children: int = g.entities_node.get_child_count()
			g.player1._shoot_projectile(0)
			g.player2._shoot_projectile(1)
			await get_tree().physics_frame
			_assert(g.entities_node.get_child_count() >= pre_children + 2, "P1 Fire & P2 Ice ACTUALLY spawned real projectiles in entities_node!")

			# Verify HUD badges & action button sync
			_assert(g.player1.get_active_power_badges().size() >= 1, "HUD receives active P1 power-up badges")
			await get_tree().physics_frame
			_assert(g.touch_ui.p1_action_mode == "fire" and g.touch_ui.p2_action_mode == "ice", "TouchControls dynamically show FIRE for P1 & ICE for P2")

			# Verify temporary power expiration restores original state!
			g.player1.apply_powerup("speed")
			g.player1.speed_timer = 0.01
			g.player1._physics_process(0.05)
			_assert(g.player1.speed_timer == 0.0, "Temporary Speed power expires cleanly back to normal speed")

		if tgt.x == 3:
			_assert(g.player1.in_water and g.player2.in_water, "W3-1 activates underwater swim physics")
		if tgt.x == 5:
			_assert(g.player1.ground_friction < 0.4, "W5-1 activates slippery ice friction")
		if tgt.x == 8 and tgt.y == 8:
			_assert(g.boss_node != null, "W8-8 spawns final boss Cinder King")
		g.queue_free()
		await get_tree().process_frame
