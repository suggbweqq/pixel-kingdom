extends Node
## Global run state for PIXEL KINGDOM: THE LOST CROWN.

signal coins_changed(total: int)
signal score_changed(total: int)

enum GameMode { SINGLE_PLAYER, LOCAL_COOP }

const CHAR_SIR_PIP := "sir_pip"
const CHAR_LYRA := "lyra"

var mode: GameMode = GameMode.SINGLE_PLAYER
var p1_char: String = CHAR_SIR_PIP
var p2_char: String = CHAR_LYRA

var current_world: int = 1
var current_level: int = 1

var shared_coins: int = 0
var shared_score: int = 0
var p1_lives: int = 5
var p2_lives: int = 5
var p1_score: int = 0
var p2_score: int = 0
# Persistent character forms across levels (0=SMALL, 1=BIG, 2=FIRE).
# ONLY resets to 0 (SMALL) on player death or starting a brand new session!
var p1_form: int = 0
var p2_form: int = 0
var level_gems_collected: Array[bool] = [false, false, false]
var checkpoint_pos: Vector2 = Vector2.ZERO
var checkpoint_active: bool = false

# Live touch input state written by TouchControls (true multitouch indices)
var touch_inputs: Dictionary = {
	1: {"left": false, "right": false, "jump": false, "jump_just": false, "run": false, "action": false, "action_just": false},
	2: {"left": false, "right": false, "jump": false, "jump_just": false, "run": false, "action": false, "action_just": false},
}

var last_result: Dictionary = {}


func reset_run_for_level(world: int, level: int, keep_checkpoint: bool = false) -> void:
	current_world = clampi(world, 1, 8)
	current_level = clampi(level, 1, 8)
	if not keep_checkpoint:
		checkpoint_active = false
		checkpoint_pos = Vector2.ZERO
		level_gems_collected = [false, false, false]
	clear_touch_inputs()


func start_new_session(new_mode: GameMode, world: int, level: int) -> void:
	mode = new_mode
	shared_coins = 0
	shared_score = 0
	p1_score = 0
	p2_score = 0
	p1_lives = 5
	p2_lives = 5
	p1_form = 0
	p2_form = 0
	reset_run_for_level(world, level, false)


func get_player_form(pid: int) -> int:
	return p2_form if pid == 2 else p1_form


func set_player_form(pid: int, new_form: int) -> void:
	var clamped := clampi(new_form, 0, 2)
	if pid == 2:
		p2_form = clamped
	else:
		p1_form = clamped


func add_coins(amount: int, player_id: int = 1) -> void:
	shared_coins += amount
	add_score(amount * 50, player_id)
	if shared_coins >= 100:
		shared_coins -= 100
		if player_id == 2 and mode == GameMode.LOCAL_COOP:
			p2_lives += 1
		else:
			p1_lives += 1
		AudioManager.play_sfx("extra_life")
	coins_changed.emit(shared_coins)


func add_score(points: int, player_id: int = 1) -> void:
	shared_score += points
	if player_id == 2:
		p2_score += points
	else:
		p1_score += points
	score_changed.emit(shared_score)


func collect_gem(gem_idx: int, player_id: int = 1) -> void:
	if gem_idx >= 0 and gem_idx < 3:
		level_gems_collected[gem_idx] = true
		add_score(500, player_id)


func clear_touch_inputs() -> void:
	for pid in [1, 2]:
		for k in ["left", "right", "jump", "jump_just", "run", "action", "action_just"]:
			touch_inputs[pid][k] = false


func consume_touch_just_pressed(pid: int, key: String) -> bool:
	var jkey := key + "_just"
	if touch_inputs.has(pid) and touch_inputs[pid].get(jkey, false):
		touch_inputs[pid][jkey] = false
		return true
	return false


func is_action_held(pid: int, key: String) -> bool:
	var act := "p%d_%s" % [pid, key]
	var kb := Input.is_action_pressed(act)
	var tc := bool(touch_inputs.get(pid, {}).get(key, false))
	return kb or tc


func is_action_just_pressed(pid: int, key: String) -> bool:
	var act := "p%d_%s" % [pid, key]
	var kb := Input.is_action_just_pressed(act)
	var tc := consume_touch_just_pressed(pid, key)
	return kb or tc


func get_player_lives(pid: int) -> int:
	return p1_lives if pid == 1 else p2_lives


func set_player_lives(pid: int, val: int) -> void:
	if pid == 1:
		p1_lives = maxi(0, val)
	else:
		p2_lives = maxi(0, val)


func add_player_life(pid: int, delta: int = 1) -> void:
	set_player_lives(pid, get_player_lives(pid) + delta)


func next_level_coords() -> Vector2i:
	if current_level < 8:
		return Vector2i(current_world, current_level + 1)
	if current_world < 8:
		return Vector2i(current_world + 1, 1)
	return Vector2i(0, 0) # Game completed!


func get_char_stats(char_id: String) -> Dictionary:
	if char_id == CHAR_LYRA:
		return {
			"name": "LYRA",
			"title": "Forest Alchemist",
			"sheet": "res://assets/sprites/char_lyra_small.png",
			"sheet_small": "res://assets/sprites/char_lyra_small.png",
			"sheet_big": "res://assets/sprites/char_lyra_big.png",
			"sheet_fire": "res://assets/sprites/char_lyra_fire.png",
			"sheet_ice": "res://assets/sprites/char_lyra_ice.png",
			"portrait": "res://assets/sprites/portrait_lyra.png",
			"portrait_fire": "res://assets/sprites/portrait_lyra_fire.png",
			"portrait_ice": "res://assets/sprites/portrait_lyra_ice.png",
			"speed_mult": 1.0,
			"jump_mult": 1.06,
			"swim_mult": 1.15,
			"accent": Color(0.95, 0.35, 0.42),
			"perk": "Agile Jump & Swift Swim"
		}
	return {
		"name": "SIR PIP",
		"title": "Royal Squire",
		"sheet": "res://assets/sprites/char_sir_pip_small.png",
		"sheet_small": "res://assets/sprites/char_sir_pip_small.png",
		"sheet_big": "res://assets/sprites/char_sir_pip_big.png",
		"sheet_fire": "res://assets/sprites/char_sir_pip_fire.png",
		"sheet_ice": "res://assets/sprites/char_sir_pip_ice.png",
		"portrait": "res://assets/sprites/portrait_sir_pip.png",
		"portrait_fire": "res://assets/sprites/portrait_sir_pip_fire.png",
		"portrait_ice": "res://assets/sprites/portrait_sir_pip_ice.png",
		"speed_mult": 1.06,
		"jump_mult": 1.0,
		"swim_mult": 1.0,
		"accent": Color(0.24, 0.62, 1.0),
		"perk": "Fast Sprint & Feather Glide"
	}


func get_game_root() -> Node:
	## Always resolves the active GameController node (fixes entities_node parent bug!).
	var tree := get_tree()
	if tree == null:
		return null
	return tree.get_first_node_in_group("game_controller")
