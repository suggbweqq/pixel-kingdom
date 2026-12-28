# PIXEL KINGDOM: THE LOST CROWN

Complete 2D retro 8-bit pixel-art platformer built with **Godot 4.3** featuring **64 unique levels**, **8 themed worlds**, **2 original playable characters**, **10 functional power-ups**, **16 original enemies**, **8 multi-phase world bosses**, **100% offline play**, and **true same-device local 2-player cooperative multiplayer**.

## Features

- **2 Original Playable Heroes**:
  - **Sir Pip** (Royal Squire) — Faster sprint & feather-glide edge.
  - **Lyra** (Forest Alchemist) — Higher agile jump & swift swimming.
- **8 Original Worlds × 8 Unique Levels (64 Total)**:
  1. **Green Hills** — Boss: *Brambleback*
  2. **Underground Caverns** — Boss: *Gloomcore*
  3. **Water Kingdom** (full underwater swimming + currents) — Boss: *Tidefang*
  4. **Desert Kingdom** (crumbling sand lifts) — Boss: *Scarabon*
  5. **Frozen Lands** (slippery ice physics) — Boss: *Frostmaw*
  6. **Sky Kingdom** (high floating islands) — Boss: *Tempest Wing*
  7. **Dark Forest** (snap vines & secret alcoves) — Boss: *Elder Rot*
  8. **Lava Fortress** (magma pools & fire jets) — Final Boss: *Cinder King*
- **10 Functional Power-Ups** (independent for P1 & P2):
  Small Form, Big Form (breaks bricks!), Fire Power, Ice Power (freezes enemies!), Star Power (invincibility), Flight Power (aerial flap), Speed Boost, Extra Life, Shield Power (Aegis Orb), Super Jump.
- **True Same-Device Local 2P Co-op**:
  Independent `InputEventScreenTouch` finger-index tracking for Player 1 (left side) and Player 2 (right side), independent power-ups & lives, shared coins & progression, cooperative respawn bubble, and dynamic-zoom Camera2D keeping both players visible.
- **Offline Save System**:
  Saves unlocked worlds, completed levels, high scores, Royal Gems, character picks, audio & touch control settings to `user://pixel_kingdom_save.json`.
- **Minimal Permissions**:
  Offline only (`INTERNET` disabled). Only optional `VIBRATE` for haptic button feedback.

## Controls

- **Android Touchscreen (1P)**: D-pad bottom-left; RUN, ACT, JUMP bottom-right.
- **Android Touchscreen (Local 2P Co-op)**: Player 1 controls on left half (blue accent); Player 2 controls on right half (coral accent). Adjustable opacity and scale in **Settings**.
- **PC Keyboard Testing**:
  - Player 1: `A`/`D` Move, `W`/`Space` Jump, `Shift` Run, `F`/`J` Action
  - Player 2: `Left`/`Right` Move, `Up`/`Enter` Jump, `Ctrl` Run, `K`/`/` Action
  - Pause: `P` or `Esc`

## Installing the APK

1. Download `PIXEL_KINGDOM_release.apk` (or `PIXEL_KINGDOM_debug.apk`) from `build/` or GitHub Actions Artifacts.
2. On your Android device (ARM64-v8a, Android 12+ / `minSdk 31`, `targetSdk 34`), tap the APK and allow "Install unknown apps" when prompted.
3. Launch **Pixel Kingdom** — plays 100% offline with zero login or internet required.

## Building from Source

```bash
# 1. Regenerate all original pixel-art PNGs & chiptune WAVs (optional; already committed)
python3 tools/gen_assets.py

# 2. Validate assets & offline manifest
python3 tools/validate_project.py

# 3. Run full headless Godot 4.3 QA Suite
godot4 --headless --path . res://scenes/tests/full_qa_suite.tscn

# 4. Build Debug + Signed Release ARM64-v8a APKs
./tools/build_apk.sh
```

## QA & Honest Testing Notes

- All 64 levels, 10 power-ups, 16 enemies, 8 bosses, 2P input independence, and save/load persistence are verified automatically in **Godot 4.3 headless CI** (`scenes/tests/full_qa_suite.tscn`).
- APKs target **Android 12 (`minSdk 31`) through Android 14 (`targetSdk 34`)**, ARM64-v8a. Physical installation/runtime testing on Android 12/13/14/15/16/17 devices has **not** been performed inside CI and should be verified on target hardware.
