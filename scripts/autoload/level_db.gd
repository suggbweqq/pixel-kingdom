extends Node
## Complete 8-World × 8-Level (64 UNIQUE LEVELS) database & deterministic blueprint compiler.
## Every level X-Y produces a unique terrain layout, enemies, blocks, pipes/tunnels,
## moving platforms, secret room, hidden blocks, 3 Royal Gems, checkpoint, and boss arena (on X-8).

const TILE := 16
const WORLD_HEIGHT := 20 # tiles (y=0 top .. y=19 bottom)

const POWERUP_POOL := [
	"big", "fire", "shield"
]

func get_level_powerup_plan(world: int, level: int) -> Array[String]:
	## Deterministic, balanced, level-specific power-up table (NO random spam!).
	## Classic progression: Mushroom ("big") first, Fire Flower ("fire") once Big,
	## optional temporary Shield ("shield") only at designed reward locations.
	if world == 1 and level == 1:
		return ["big", "big", "fire"] # 2 Mushrooms + 1 context-aware Fire Flower (hidden 1-Up separately!)
	if world == 1 and level == 2:
		return ["big", "fire", "shield"] # Progression + 1 deliberately placed Shield reward!
	if level == 8:
		return ["big", "fire", "shield"] # Boss citadel supply blocks!
	if level % 3 == 0:
		return ["big", "fire", "shield"]
	if level % 2 == 0:
		return ["big", "fire"]
	return ["big", "big", "fire"]

const WORLDS := {
	1: {
		"name": "GREEN HILLS",
		"slug": "green_hills",
		"tiles": "res://assets/tiles/tiles_w1_green_hills.png",
		"bg": "res://assets/backgrounds/bg_w1_green_hills.png",
		"music": "music_w1",
		"friction": 1.0,
		"gravity_mult": 1.0,
		"water_level": false,
		"has_lava": false,
		"boss": "boss_1_brambleback",
		"boss_name": "BRAMBLEBACK",
		"accent": Color(0.32, 0.85, 0.42),
		"enemies": ["mossling", "spiny_puff", "hopper", "snap_vine"],
		"levels": [
			"Sunlit Meadow", "Emerald Steps", "Twin Bridges", "Sprout Hollow",
			"Tunnel Run", "Hilltop Ruins", "Brick Citadel", "Bramble Keep"
		]
	},
	2: {
		"name": "UNDERGROUND CAVERNS",
		"slug": "caverns",
		"tiles": "res://assets/tiles/tiles_w2_caverns.png",
		"bg": "res://assets/backgrounds/bg_w2_caverns.png",
		"music": "music_w2",
		"friction": 1.0,
		"gravity_mult": 1.0,
		"water_level": false,
		"has_lava": false,
		"boss": "boss_2_gloomcore",
		"boss_name": "GLOOMCORE",
		"accent": Color(0.56, 0.50, 0.96),
		"enemies": ["dart_bat", "shard_turtle", "spark_wisp", "mossling"],
		"levels": [
			"Lantern Drop", "Crystal Shaft", "Subterranean Brook", "Minecart Lifts",
			"Echo Vault", "Glint Gallery", "Basalt Descent", "Gloom Chamber"
		]
	},
	3: {
		"name": "WATER KINGDOM",
		"slug": "water_kingdom",
		"tiles": "res://assets/tiles/tiles_w3_water_kingdom.png",
		"bg": "res://assets/backgrounds/bg_w3_water_kingdom.png",
		"music": "music_w3",
		"friction": 0.92,
		"gravity_mult": 0.36,
		"water_level": true,
		"has_lava": false,
		"boss": "boss_3_tidefang",
		"boss_name": "TIDEFANG",
		"accent": Color(0.24, 0.82, 0.94),
		"enemies": ["jelly_drifter", "razor_fin", "shard_turtle", "dart_bat"],
		"levels": [
			"Coral Gate", "Bubble Drift", "Sunken Arch", "Kelp Trench",
			"Tidal Current", "Pearl Sanctum", "Abyssal Reef", "Tidefang Lair"
		]
	},
	4: {
		"name": "DESERT KINGDOM",
		"slug": "desert",
		"tiles": "res://assets/tiles/tiles_w4_desert.png",
		"bg": "res://assets/backgrounds/bg_w4_desert.png",
		"music": "music_w4",
		"friction": 0.90,
		"gravity_mult": 1.0,
		"water_level": false,
		"has_lava": false,
		"boss": "boss_4_scarabon",
		"boss_name": "SCARABON",
		"accent": Color(0.95, 0.72, 0.25),
		"enemies": ["dune_crawler", "hopper", "bomb_imp", "gloom_shooter"],
		"levels": [
			"Amber Dunes", "Sandstone Arch", "Mirage Basin", "Sun Obelisk",
			"Dusty Tombs", "Shifting Sands", "Pharaoh Bridge", "Scarab Vault"
		]
	},
	5: {
		"name": "FROZEN LANDS",
		"slug": "frozen",
		"tiles": "res://assets/tiles/tiles_w5_frozen.png",
		"bg": "res://assets/backgrounds/bg_w5_frozen.png",
		"music": "music_w5",
		"friction": 0.26, # Authentic slippery ice physics!
		"gravity_mult": 1.0,
		"water_level": false,
		"has_lava": false,
		"boss": "boss_5_frostmaw",
		"boss_name": "FROSTMAW",
		"accent": Color(0.65, 0.88, 1.0),
		"enemies": ["frost_blob", "shard_turtle", "dart_bat", "spiny_puff"],
		"levels": [
			"Snowdrift Trail", "Glacier Slide", "Icicle Span", "Frost Cave",
			"Blizzard Ridge", "Crystal Lake", "Aurora Spire", "Frostmaw Peak"
		]
	},
	6: {
		"name": "SKY KINGDOM",
		"slug": "sky_kingdom",
		"tiles": "res://assets/tiles/tiles_w6_sky_kingdom.png",
		"bg": "res://assets/backgrounds/bg_w6_sky_kingdom.png",
		"music": "music_w6",
		"friction": 0.95,
		"gravity_mult": 0.92,
		"water_level": false,
		"has_lava": false,
		"boss": "boss_6_tempest",
		"boss_name": "TEMPEST WING",
		"accent": Color(0.55, 0.80, 1.0),
		"enemies": ["cloud_sprite", "gloom_shooter", "spark_wisp", "hopper"],
		"levels": [
			"Cumulus Docks", "Zephyr Isles", "Cloud Bridges", "Windmill Towers",
			"Rainbow Chasm", "Storm Ramps", "Nimbus Citadel", "Tempest Roost"
		]
	},
	7: {
		"name": "DARK FOREST",
		"slug": "dark_forest",
		"tiles": "res://assets/tiles/tiles_w7_dark_forest.png",
		"bg": "res://assets/backgrounds/bg_w7_dark_forest.png",
		"music": "music_w7",
		"friction": 0.98,
		"gravity_mult": 1.0,
		"water_level": false,
		"has_lava": false,
		"boss": "boss_7_elder_rot",
		"boss_name": "ELDER ROT",
		"accent": Color(0.45, 0.85, 0.56),
		"enemies": ["snap_vine", "spiny_puff", "dart_bat", "mossling"],
		"levels": [
			"Whispering Edge", "Thorn Garden", "Hollow Oaks", "Mossy Marsh",
			"Bramble Maze", "Spore Canopy", "Twilight Shrine", "Elder Grove"
		]
	},
	8: {
		"name": "LAVA FORTRESS",
		"slug": "lava_fortress",
		"tiles": "res://assets/tiles/tiles_w8_lava_fortress.png",
		"bg": "res://assets/backgrounds/bg_w8_lava_fortress.png",
		"music": "music_w8",
		"friction": 1.0,
		"gravity_mult": 1.0,
		"water_level": false,
		"has_lava": true,
		"boss": "boss_8_cinder_king",
		"boss_name": "CINDER KING",
		"accent": Color(1.0, 0.42, 0.24),
		"enemies": ["magma_ember", "bomb_imp", "castle_guard", "gloom_shooter"],
		"levels": [
			"Ember Gate", "Magma River", "Basalt Lifts", "Scorch Hall",
			"Inferno Bridge", "Royal Armory", "Obsidian Ascent", "Throne of Ash"
		]
	}
}

const ARCHETYPES := [
	"classic_run", "stepped_hills", "pipe_garden", "lift_gauntlet",
	"sky_climb", "vault_hunt", "sprint_course", "boss_citadel"
]


func get_world(world: int) -> Dictionary:
	return WORLDS.get(clampi(world, 1, 8), WORLDS[1])


func get_level_name(world: int, level: int) -> String:
	var w := get_world(world)
	var arr: Array = w["levels"]
	return str(arr[clampi(level - 1, 0, arr.size() - 1)])


func _rng_for(world: int, level: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	# Distinct golden-ratio-mixed seed per (world, level)
	rng.seed = (world * 73856093) ^ (level * 19349663) ^ 0x51A7C0DE
	return rng


func build_level(world: int, level: int) -> Dictionary:
	world = clampi(world, 1, 8)
	level = clampi(level, 1, 8)
	var winfo := get_world(world)
	var rng := _rng_for(world, level)
	var is_boss := (level == 8)
	var arch_idx := 7 if is_boss else ((level - 1 + world * 2) % 7)
	var archetype: String = ARCHETYPES[arch_idx]

	# Unique length per level (112..176 tiles; boss levels have focused arena ending)
	var length: int = (108 + world * 4) if is_boss else (112 + world * 6 + level * 4 + rng.randi_range(0, 8))
	var base_floor: int = 15

	# Build terrain height map (-1 means gap/pit!)
	var heights: Array[int] = []
	heights.resize(length)
	for x in range(length):
		heights[x] = base_floor

	var bricks: Array[Dictionary] = []        # {x, y, type:"brick"|"reward"|"hidden"|"stone", content:""}
	var pipes: Array[Dictionary] = []         # {x, y_top, height, has_plant, is_bonus}
	var platforms: Array[Dictionary] = []     # {x, y, w, mode:"h"|"v"|"crumble", range, speed}
	var coins: Array[Vector2i] = []
	var gems: Array[Vector2i] = []
	var enemies: Array[Dictionary] = []       # {type, x, y}
	var spikes: Array[Vector2i] = []
	var liquids: Array[Dictionary] = []       # {x, y_top, w, kind:"water"|"lava"}
	var decors: Array[Dictionary] = []        # {x, y, kind}
	var pickups: Array[Dictionary] = []       # {kind, x, y} physical guaranteed power-ups!
	var fire_jets: Array[Dictionary] = []     # {x, y, period}
	var currents: Array[Dictionary] = []      # {x, y, w, h, dir}
	var ceiling_y: int = -1

	if world == 2:
		ceiling_y = 2 # Underground cavern ceiling!
	elif world == 8:
		ceiling_y = 2 # Fortress ceiling!

	# Safe starting zone: x = 0..11 flat ground
	var boss_arena_start := length - 30 if is_boss else length - 14
	var x := 12

	var enemy_roster: Array = winfo["enemies"]
	var pu_plan: Array[String] = get_level_powerup_plan(world, level)
	# Use pop_front() instead of capturing an int in a lambda (GDScript lambdas capture ints by value!)
	var pu_remaining: Array[String] = pu_plan.duplicate()
	var next_plan_pu := func() -> String:
		if not pu_remaining.is_empty():
			return str(pu_remaining.pop_front())
		return "coin"

	# Generate varied architectural segments strictly tailored by world & level seed!
	var seg_i := 0
	while x < boss_arena_start - 10:
		var seg_type := rng.randi_range(0, 6)
		# Bias segments by archetype so every level plays distinctively
		if archetype == "stepped_hills" and seg_i % 2 == 0:
			seg_type = 1
		elif archetype == "pipe_garden" and seg_i % 2 == 0:
			seg_type = 2
		elif archetype == "lift_gauntlet" and seg_i % 2 == 0:
			seg_type = 3
		elif archetype == "sky_climb" and seg_i % 2 == 0:
			seg_type = 4
		elif archetype == "vault_hunt" and seg_i % 2 == 0:
			seg_type = 5
		elif winfo["water_level"] and seg_type == 3:
			seg_type = 6

		var prev_h := heights[maxi(0, x - 1)]
		if prev_h < 0:
			prev_h = base_floor

		match seg_type:
			0: # Classic brick & reward block corridor
				var seg_w := rng.randi_range(8, 12)
				var h := clampi(prev_h + rng.randi_range(-1, 1), 12, 16)
				for i in range(seg_w):
					if x + i < boss_arena_start:
						heights[x + i] = h
				var by := h - 4
				var pu_slot := rng.randi_range(1, maxi(1, seg_w - 3))
				for i in range(1, seg_w - 2):
					if i == pu_slot:
						bricks.append({"x": x + i, "y": by, "type": "reward", "content": next_plan_pu.call()})
					elif i % 3 == 0:
						bricks.append({"x": x + i, "y": by, "type": "reward", "content": "coin"})
					else:
						bricks.append({"x": x + i, "y": by, "type": "brick", "content": "coin" if i == 2 else ""})
				# Coin arc above blocks
				for i in range(0, mini(5, seg_w - 2)):
					coins.append(Vector2i(x + 1 + i, by - 3 - (1 if i == 2 else 0)))
				enemies.append({"type": enemy_roster[rng.randi_range(0, enemy_roster.size() - 1)], "x": x + seg_w - 3, "y": h - 1})
				if rng.randf() < 0.6:
					decors.append({"x": x + 1, "y": h - 1, "kind": "bush"})
				x += seg_w

			1: # Stepped hills / ruins staircase + jump gap
				var step_w := rng.randi_range(7, 10)
				var base := clampi(prev_h, 13, 16)
				for i in range(step_w):
					var hh := base - mini(i / 2, 3) if i < step_w / 2 else base - mini((step_w - 1 - i) / 2, 2)
					if x + i < boss_arena_start:
						heights[x + i] = clampi(hh, 10, 16)
						if i % 2 == 0:
							coins.append(Vector2i(x + i, heights[x + i] - 2))
				# Hidden bonus block near peak!
				bricks.append({"x": x + step_w / 2, "y": base - 6, "type": "hidden", "content": "life" if seg_i == 2 else "coin"})
				if x + 2 < boss_arena_start and heights[x + 2] > 0:
					enemies.append({"type": enemy_roster[rng.randi_range(0, enemy_roster.size() - 1)], "x": x + 2, "y": heights[x + 2] - 1})
				# Small jumpable gap (2 or 3 tiles)
				var gap := 2 if world <= 3 else rng.randi_range(2, 3)
				if winfo["has_lava"]:
					liquids.append({"x": x + step_w, "y_top": 16, "w": gap + 1, "kind": "lava"})
				elif world == 2 and rng.randf() < 0.6:
					liquids.append({"x": x + step_w, "y_top": 16, "w": gap + 1, "kind": "water"})
				for g in range(gap):
					if x + step_w + g < boss_arena_start:
						heights[x + step_w + g] = -1
				coins.append(Vector2i(x + step_w + 1, base - 4))
				x += step_w + gap

			2: # Emerald/Stone Warp Tunnel pipes + optional Snap Vine
				var seg_w := rng.randi_range(8, 11)
				var h := clampi(prev_h, 13, 16)
				for i in range(seg_w):
					if x + i < boss_arena_start:
						heights[x + i] = h
				var ph := rng.randi_range(2, 3)
				var has_plant := (world >= 2 or level >= 3) and rng.randf() < 0.65
				pipes.append({"x": x + 2, "y_top": h - ph, "height": ph, "has_plant": has_plant, "is_bonus": false})
				if seg_w >= 9:
					var ph2 := rng.randi_range(2, 4)
					pipes.append({"x": x + 6, "y_top": h - ph2, "height": ph2, "has_plant": false, "is_bonus": seg_i == 1})
					coins.append(Vector2i(x + 6, h - ph2 - 2))
					coins.append(Vector2i(x + 7, h - ph2 - 2))
				decors.append({"x": x + 4, "y": h - 1, "kind": "flower"})
				x += seg_w

			3: # Moving Platform / Elevator gauntlet over chasm or liquid
				var gap := rng.randi_range(5, 8)
				var h := clampi(prev_h, 13, 15)
				# Landing ledges
				for i in range(2):
					if x + i < boss_arena_start:
						heights[x + i] = h
				for g in range(gap):
					if x + 2 + g < boss_arena_start:
						heights[x + 2 + g] = -1
				if winfo["has_lava"]:
					liquids.append({"x": x + 2, "y_top": 17, "w": gap, "kind": "lava"})
				elif world == 2:
					liquids.append({"x": x + 2, "y_top": 17, "w": gap, "kind": "water"})
				var mode := "h" if rng.randf() < 0.55 else ("v" if rng.randf() < 0.7 else "crumble")
				platforms.append({
					"x": x + 3,
					"y": h - 1 if mode == "h" else h - 2,
					"w": 3,
					"mode": mode,
					"range": maxi(2, (gap - 2) / 2),
					"speed": 1.1 + world * 0.12
				})
				if gap >= 7:
					platforms.append({
						"x": x + 6,
						"y": h - 2,
						"w": 2,
						"mode": "crumble" if world == 4 else "h",
						"range": 1,
						"speed": 1.3 + world * 0.1
					})
				for ci in range(3):
					coins.append(Vector2i(x + 3 + ci * 2, h - 4))
				if world == 8 and rng.randf() < 0.65:
					fire_jets.append({"x": x + 4, "y": 17, "period": rng.randf_range(2.2, 3.2)})
				x += gap + 2

			4: # High Sky/Upper Bonus Route + Lower Ground Path
				var seg_w := rng.randi_range(9, 12)
				var h := clampi(prev_h, 14, 16)
				for i in range(seg_w):
					if x + i < boss_arena_start:
						heights[x + i] = h
				# Upper stone/brick floating island
				var uy := h - 6
				for i in range(2, seg_w - 2):
					bricks.append({"x": x + i, "y": uy, "type": "stone" if i % 3 == 0 else "brick", "content": ""})
					coins.append(Vector2i(x + i, uy - 2))
				bricks.append({"x": x + seg_w / 2, "y": uy - 3, "type": "reward", "content": next_plan_pu.call()})
				# Stepping stones to reach upper island
				bricks.append({"x": x + 1, "y": h - 3, "type": "brick", "content": ""})
				enemies.append({"type": enemy_roster[rng.randi_range(0, enemy_roster.size() - 1)], "x": x + 4, "y": h - 1})
				if world >= 2:
					enemies.append({"type": enemy_roster[rng.randi_range(0, enemy_roster.size() - 1)], "x": x + 6, "y": uy - 1})
				x += seg_w

			5: # Treasure Alcove / Secret Brick Wall + Spikes
				var seg_w := rng.randi_range(8, 11)
				var h := clampi(prev_h, 13, 16)
				for i in range(seg_w):
					if x + i < boss_arena_start:
						heights[x + i] = h
				# Breakable brick arch housing treasure coins
				for yy in range(h - 3, h):
					bricks.append({"x": x + 3, "y": yy, "type": "secret_brick" if yy == h - 2 else "brick", "content": ""})
				for i in range(4, seg_w - 2):
					coins.append(Vector2i(x + i, h - 2))
				bricks.append({"x": x + seg_w / 2, "y": h - 4, "type": "reward", "content": next_plan_pu.call()})
				if world >= 2 and rng.randf() < 0.7:
					spikes.append(Vector2i(x + seg_w - 2, h - 1))
				decors.append({"x": x + 1, "y": h - 1, "kind": "crate"})
				x += seg_w

			6: # Aquatic / Flowing Current Trench (World 3 & splash levels)
				var seg_w := rng.randi_range(10, 14)
				var h := clampi(prev_h + rng.randi_range(-1, 1), 15, 17)
				for i in range(seg_w):
					if x + i < boss_arena_start:
						heights[x + i] = h
				# Coral pillars
				bricks.append({"x": x + 3, "y": h - 3, "type": "stone", "content": ""})
				bricks.append({"x": x + 3, "y": h - 4, "type": "stone", "content": ""})
				bricks.append({"x": x + 7, "y": h - 5, "type": "reward", "content": next_plan_pu.call()})
				currents.append({"x": x + 1, "y": 5, "w": seg_w - 2, "h": 8, "dir": Vector2(1.0 if seg_i % 2 == 0 else -0.8, -0.2)})
				for i in range(2, seg_w - 2, 2):
					coins.append(Vector2i(x + i, h - 6 + (i % 3)))
				enemies.append({"type": "jelly_drifter" if rng.randf() < 0.5 else "razor_fin", "x": x + seg_w / 2, "y": 9})
				x += seg_w

		seg_i += 1

	# Smooth any remaining gap before checkpoint/boss
	var cp_x := length / 2
	for cx in range(maxi(12, cp_x - 3), mini(boss_arena_start, cp_x + 4)):
		heights[cx] = base_floor

	# Ensure ending zone / boss arena is rock-solid flat ground
	for ex in range(boss_arena_start - 4, length):
		heights[ex] = base_floor

	# Place 3 Royal Gems at distinct, reachable landmarks!
	var gem1_x := clampi(length / 4, 18, boss_arena_start - 20)
	var gem2_x := clampi(length / 2 + 6, gem1_x + 12, boss_arena_start - 14)
	var gem3_x := clampi(boss_arena_start - 8, gem2_x + 8, boss_arena_start - 3)
	for gx in [gem1_x, gem2_x, gem3_x]:
		var gh := heights[gx]
		if gh < 0:
			gh = base_floor
			heights[gx] = gh
			heights[mini(length - 1, gx + 1)] = gh
		gems.append(Vector2i(gx, gh - 5))

	# Goal / Castle Boss setup
	var goal_x := length - 7
	var boss_spec := {}
	if is_boss:
		boss_spec = {
			"id": winfo["boss"],
			"name": winfo["boss_name"],
			"x": length - 11,
			"y": base_floor - 3,
			"hp": 6 + world * 2,
			"world": world,
		}
		# Raised co-op combat ledges inside boss arena!
		bricks.append({"x": boss_arena_start + 5, "y": base_floor - 4, "type": "stone", "content": ""})
		bricks.append({"x": boss_arena_start + 6, "y": base_floor - 4, "type": "stone", "content": ""})
		bricks.append({"x": boss_arena_start + 7, "y": base_floor - 4, "type": "stone", "content": ""})
		bricks.append({"x": boss_arena_start + 17, "y": base_floor - 4, "type": "stone", "content": ""})
		bricks.append({"x": boss_arena_start + 18, "y": base_floor - 4, "type": "stone", "content": ""})
		bricks.append({"x": boss_arena_start + 19, "y": base_floor - 4, "type": "stone", "content": ""})
		# Balanced boss arena supply blocks: 1 Mushroom/Fire Flower (context-aware) + 1 Shield!
		bricks.append({"x": boss_arena_start - 2, "y": base_floor - 4, "type": "reward", "content": "fire"})
		bricks.append({"x": boss_arena_start + 12, "y": base_floor - 6, "type": "reward", "content": "shield"})

	# Guarantee lively enemy pacing (at least 4 + world/2 enemies on solid ground)
	var target_min_enemies := 4 + world / 2
	var tries := 0
	while enemies.size() < target_min_enemies and tries < 60:
		tries += 1
		var ex := rng.randi_range(16, boss_arena_start - 6)
		if heights[ex] > 0:
			enemies.append({
				"type": enemy_roster[rng.randi_range(0, enemy_roster.size() - 1)],
				"x": ex,
				"y": heights[ex] - 1
			})

	# Full-level water fill for World 3 (Water Kingdom)
	if winfo["water_level"]:
		liquids.append({"x": 0, "y_top": 3, "w": length, "kind": "water"})

	# Ensure lively trees, bushes & flowers along solid ground so no map feels empty!
	for dx in range(2, length - 4, 7):
		if heights[dx] > 0 and rng.randf() < 0.72:
			var r := rng.randf()
			var dkind := "crate" if r < 0.35 else ("flower" if r < 0.72 else "bush")
			decors.append({"x": dx, "y": heights[dx] - 1, "kind": dkind})

	# Balanced deterministic level-specific power-up blocks!
	# Never flood W1-1 with random open pickups; ensure every planned item exists in its block!
	var slot_i := 0
	while not pu_remaining.is_empty():
		var item: String = str(pu_remaining.pop_front())
		slot_i += 1
		var bx := clampi(14 + slot_i * 22, 14, boss_arena_start - 8)
		var bh := heights[bx] if heights[bx] > 0 else base_floor
		bricks.append({"x": bx, "y": bh - 4, "type": "reward", "content": item})

	# Compute deterministic layout fingerprint hash so QA verifies 64/64 unique layouts!
	var fp := "%d-%d|%s|%d|" % [world, level, archetype, length]
	for h in heights:
		fp += str(h) + ","
	fp += "|B:%d|P:%d|M:%d|E:%d|C:%d" % [bricks.size(), pipes.size(), platforms.size(), enemies.size(), coins.size()]
	var hash_hex := fp.sha256_text().substr(0, 16)

	return {
		"world": world,
		"level": level,
		"title": "%d-%d: %s" % [world, level, get_level_name(world, level)],
		"world_name": winfo["name"],
		"archetype": archetype,
		"length": length,
		"height": WORLD_HEIGHT,
		"ceiling_y": ceiling_y,
		"heights": heights,
		"bricks": bricks,
		"pipes": pipes,
		"platforms": platforms,
		"coins": coins,
		"gems": gems,
		"enemies": enemies,
		"spikes": spikes,
		"liquids": liquids,
		"decors": decors,
		"pickups": pickups,
		"fire_jets": fire_jets,
		"currents": currents,
		"checkpoint_x": cp_x,
		"checkpoint_y": heights[cp_x] - 1,
		"goal_x": goal_x,
		"goal_y": base_floor - 1,
		"is_boss": is_boss,
		"boss": boss_spec,
		"boss_arena_start": boss_arena_start,
		"time_limit": 240 + world * 20,
		"tiles": winfo["tiles"],
		"bg": winfo["bg"],
		"bg_far": "res://assets/backgrounds/bg_w%d_far.png" % world,
		"bg_mid": "res://assets/backgrounds/bg_w%d_mid.png" % world,
		"music": "music_boss" if is_boss else winfo["music"],
		"friction": winfo["friction"],
		"gravity_mult": winfo["gravity_mult"],
		"water_level": winfo["water_level"],
		"accent": winfo["accent"],
		"spawn_p1": Vector2(3 * TILE, (base_floor - 2) * TILE),
		"spawn_p2": Vector2(5 * TILE, (base_floor - 2) * TILE),
		"layout_hash": hash_hex,
	}
