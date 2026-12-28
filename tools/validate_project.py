#!/usr/bin/env python3
"""Static integrity validator for PIXEL KINGDOM: THE LOST CROWN."""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
errors = []


def check_file(rel):
    p = os.path.join(ROOT, rel)
    if not os.path.isfile(p) or os.path.getsize(p) == 0:
        errors.append(f"Missing or empty file: {rel}")


# Required core files
for rel in [
    "project.godot",
    "export_presets.cfg",
    "assets/icons/icon_512.png",
    "assets/icons/icon_foreground.png",
    "assets/icons/icon_background.png",
    "assets/icons/splash_logo.png",
    "assets/sprites/char_sir_pip.png",
    "assets/sprites/char_lyra.png",
    "assets/sprites/coin.png",
    "assets/sprites/royal_gem.png",
    "assets/sprites/lost_crown.png",
    "assets/sprites/proj_fire.png",
    "assets/sprites/proj_ice.png",
    "assets/sprites/proj_enemy.png",
]:
    check_file(rel)

for hero in ["sir_pip", "lyra"]:
    for form in ["small", "big", "fire", "ice"]:
        check_file(f"assets/sprites/char_{hero}_{form}.png")
    for pfx in ["", "_fire", "_ice"]:
        check_file(f"assets/sprites/portrait_{hero}{pfx}.png")

check_file("assets/sprites/hud_heart.png")
check_file("assets/sprites/hud_clock.png")

for wid in range(1, 9):
    check_file(f"assets/backgrounds/bg_w{wid}_far.png")
    check_file(f"assets/backgrounds/bg_w{wid}_mid.png")

for pu in ["big", "fire", "ice", "star", "flight", "speed", "life", "shield", "jump"]:
    check_file(f"assets/sprites/pu_{pu}.png")

for en in [
    "mossling", "spiny_puff", "hopper", "dart_bat",
    "shard_turtle", "spark_wisp", "jelly_drifter", "razor_fin",
    "dune_crawler", "bomb_imp", "frost_blob", "cloud_sprite",
    "snap_vine", "magma_ember", "castle_guard", "gloom_shooter",
]:
    check_file(f"assets/sprites/enemy_{en}.png")

for boss in [
    "boss_1_brambleback", "boss_2_gloomcore", "boss_3_tidefang", "boss_4_scarabon",
    "boss_5_frostmaw", "boss_6_tempest", "boss_7_elder_rot", "boss_8_cinder_king",
]:
    check_file(f"assets/sprites/{boss}.png")

world_slugs = [
    (1, "green_hills"), (2, "caverns"), (3, "water_kingdom"), (4, "desert"),
    (5, "frozen"), (6, "sky_kingdom"), (7, "dark_forest"), (8, "lava_fortress"),
]
for wid, slug in world_slugs:
    check_file(f"assets/tiles/tiles_w{wid}_{slug}.png")
    check_file(f"assets/backgrounds/bg_w{wid}_{slug}.png")
    check_file(f"assets/audio/music/music_w{wid}.wav")

for m in ["music_menu", "music_boss", "music_victory"]:
    check_file(f"assets/audio/music/{m}.wav")

for s in [
    "jump", "super_jump", "coin", "gem", "brick_break", "block_bump",
    "powerup_spawn", "powerup_get", "fireball", "ice_shard", "stomp", "hurt",
    "transform", "checkpoint", "stage_clear", "boss_roar", "defeat", "click",
    "shield_break", "extra_life", "bomb_boom",
]:
    check_file(f"assets/audio/sfx/{s}.wav")

# Verify all res:// references inside .gd/.tscn/.godot/.cfg exist
res_re = re.compile(r'res://([A-Za-z0-9_./\-]+)')
for dirpath, dirnames, filenames in os.walk(ROOT):
    dirnames[:] = [d for d in dirnames if d not in (".git", "build", ".godot", "android")]
    for fn in filenames:
        if not fn.endswith((".gd", ".tscn", ".godot", ".cfg")):
            continue
        fp = os.path.join(dirpath, fn)
        txt = open(fp, "r", encoding="utf-8", errors="ignore").read()
        for m in res_re.findall(txt):
            if "%" in m or m.endswith(("_", "_w")):
                continue
            target = os.path.join(ROOT, m)
            if not os.path.exists(target):
                errors.append(f"Broken res:// reference in {os.path.relpath(fp, ROOT)}: res://{m}")

# Ensure permissions stay offline (internet=false)
ep = open(os.path.join(ROOT, "export_presets.cfg"), "r", encoding="utf-8").read()
if "permissions/internet=false" not in ep:
    errors.append("export_presets.cfg must set permissions/internet=false for offline game")
if "architectures/arm64-v8a=true" not in ep:
    errors.append("export_presets.cfg must enable architectures/arm64-v8a=true")

if errors:
    print("VALIDATION FAILED:")
    for e in errors:
        print("  -", e)
    sys.exit(1)

print("STATIC VALIDATION PASSED: All sprites, tiles, backgrounds, music, SFX, and references verified!")
