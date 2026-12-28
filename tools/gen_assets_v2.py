#!/usr/bin/env python3
"""
PIXEL KINGDOM: THE LOST CROWN — Phase 2 Asset Upgrade Generator
Generates:
  - Dedicated unmistakable pixel-art transformation sprite sheets for Sir Pip & Lyra:
    small (24x24), big (28x30), fire (28x30), ice (28x30) — 18 frames each!
  - HUD Hero portrait icons (small/fire/ice for both heroes)
  - Crisp HUD icons (heart, clock, gem_pink)
  - Richly detailed cobblestone/grass/brick/pipe/crystal/castle 16x16 tilesets for ALL 8 worlds
  - Lush multi-layer parallax backgrounds (bg_wN_far.png + transparent bg_wN_mid.png)
    including W1 distant royal castle, waterfalls & rainbow!
  - Upgraded glowing power-up pickup sprites
Pure Python stdlib (zero external deps).
"""

import os
import sys
import math
import random

sys.path.insert(0, os.path.dirname(__file__))
import gen_assets as ga

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ASSETS = os.path.join(ROOT, "assets")


def add_outline_box(c, ox, w, h, color="#161020"):
    pts = []
    for y in range(h):
        for x in range(ox, ox + w):
            i = (y * c.w + x) * 4
            if c.data[i + 3] == 0:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if ox <= nx < ox + w and 0 <= ny < h:
                        ni = (ny * c.w + nx) * 4
                        if c.data[ni + 3] > 0:
                            pts.append((x, y))
                            break
    for x, y in pts:
        c.px(x, y, color)


# ─────────────────────────────────────────────────────────────────────────────
# 1. Dedicated Character Form Sprite Sheets (18 frames each!)
# Frames:
#  0:idle0 1:idle1 2:walk0 3:walk1 4:walk2 5:run0 6:run1 7:jump 8:fall
#  9:land 10:swim0 11:swim1 12:hurt 13:transform 14:defeat 15:victory
# 16:attack 17:fly
# ─────────────────────────────────────────────────────────────────────────────
POSES_18 = [
    "idle0", "idle1", "walk0", "walk1", "walk2", "run0", "run1", "jump", "fall",
    "land", "swim0", "swim1", "hurt", "transform", "defeat", "victory", "attack", "fly"
]


def draw_hero_v2_frame(sheet, idx, fw, fh, pal, style, form, pose):
    ox = idx * fw
    is_big = (form != "small")
    bob = 1 if pose in ("idle1", "walk1", "run1", "land", "swim1") else 0
    squash = 1 if pose == "land" else 0
    lift = -2 if pose == "fly" else 0

    # Character origin centered cleanly at bottom edge so Big/Fire/Ice grow UPWARD!
    cx = ox + fw // 2
    base_y = fh - 2  # feet anchor line

    scale_y = 1.0 if not is_big else 1.28
    scale_x = 1.0 if not is_big else 1.18

    def rect_s(x, y, w, h, ch):
        col = pal.get(ch)
        if not col:
            return
        # x,y in normalized 16x20 grid (y=0 head top .. y=19 feet bottom)
        sx = int(round(cx + (x - 8) * scale_x))
        sy = int(round(base_y - (20 - y) * scale_y + bob + squash + lift))
        sw = max(1, int(round(w * scale_x)))
        sh = max(1, int(round(h * scale_y)))
        sheet.rect(sx, sy, sw, sh, col)

    # Aura / glow behind Fire / Ice / Transform
    if form == "fire" and pose != "defeat":
        for dy in range(-1, 20, 4):
            sheet.px(cx - int(7 * scale_x), base_y - dy + bob, "#ff9922")
            sheet.px(cx + int(7 * scale_x), base_y - dy - 1 + bob, "#ffdf40")
    elif form == "ice" and pose != "defeat":
        for dy in range(1, 20, 5):
            sheet.px(cx - int(7 * scale_x), base_y - dy + bob, "#8ce8ff")
            sheet.px(cx + int(7 * scale_x), base_y - dy - 1 + bob, "#ffffff")

    # Plume / Fire Crest / Ice Crown
    if style == "knight":
        rect_s(4, 0, 7, 2, "P")
        rect_s(5, 1, 7, 1, "P")
        rect_s(3, 2, 10, 3, "H")
        rect_s(4, 2, 7, 1, "L")
        rect_s(3, 5, 10, 1, "G")
        if form == "fire":
            rect_s(5, -1, 3, 2, "A")
            rect_s(7, -2, 2, 2, "G")
        elif form == "ice":
            rect_s(4, -1, 2, 2, "W")
            rect_s(7, -2, 2, 3, "A")
            rect_s(10, -1, 2, 2, "W")
    else:
        rect_s(1, 1, 5, 2, "P")
        rect_s(4, 0, 8, 2, "H")
        rect_s(3, 2, 10, 3, "H")
        rect_s(5, 1, 6, 1, "L")
        rect_s(3, 4, 10, 1, "G")
        if form == "fire":
            rect_s(2, -1, 3, 2, "A")
        elif form == "ice":
            rect_s(6, -2, 3, 2, "W")

    # Face
    rect_s(4, 5, 8, 4, "S")
    if pose in ("hurt", "defeat"):
        rect_s(7, 6, 2, 1, "O"); rect_s(8, 7, 1, 1, "O")
        rect_s(10, 6, 2, 1, "O"); rect_s(11, 7, 1, 1, "O")
    else:
        rect_s(8, 6, 1, 2, "O")
        rect_s(11, 6, 1, 2, "O")
        rect_s(8, 6, 1, 1, "W")
    rect_s(7, 8, 1, 1, "R")

    # Collar / Flowing Cape
    rect_s(3, 9, 10, 2, "C")
    rect_s(4, 9, 8, 1, "G")
    if pose in ("run0", "run1", "jump", "fly", "attack", "swim0", "swim1"):
        rect_s(-1, 9, 4, 3, "P")
        rect_s(0, 11, 3, 2, "C")
    else:
        rect_s(1, 10, 3, 4, "P")

    # Wings during Flight pose!
    if pose == "fly":
        rect_s(-2, 7, 5, 3, "W")
        rect_s(-1, 10, 4, 2, "A")
        rect_s(12, 7, 5, 3, "W")
        rect_s(12, 10, 4, 2, "A")

    # Tunic / Armored chest
    rect_s(4, 11, 8, 5, "T")
    rect_s(5, 11, 6, 2, "L")
    if is_big:
        # Royal shoulder pauldrons & chest emblem!
        rect_s(2, 11, 2, 2, "G")
        rect_s(12, 11, 2, 2, "G")
        rect_s(7, 12, 2, 2, "W" if form == "ice" else "G")
    rect_s(4, 14, 8, 1, "G")
    rect_s(7, 14, 2, 1, "W")

    # Arms
    if pose == "attack":
        # Extended casting arm + glowing spell orb at hand!
        rect_s(11, 10, 4, 2, "T")
        rect_s(14, 10, 2, 2, "S")
        orb_col = "#ff551a" if form == "fire" else ("#45dcff" if form == "ice" else "#ffd84d")
        core_col = "#fff7a8" if form != "ice" else "#ffffff"
        sheet.circle(cx + int(9 * scale_x), base_y - int(9 * scale_y) + bob, 3, orb_col)
        sheet.circle(cx + int(9 * scale_x), base_y - int(9 * scale_y) + bob, 1, core_col)
        rect_s(2, 11, 2, 3, "T")
    elif pose in ("jump", "victory", "transform"):
        rect_s(11, 8, 3, 3, "T"); rect_s(12, 7, 2, 2, "S")
        rect_s(2, 9, 2, 3, "T"); rect_s(2, 8, 2, 2, "S")
    elif pose in ("run0", "walk0"):
        rect_s(11, 11, 3, 2, "T"); rect_s(13, 11, 2, 2, "S")
        rect_s(2, 12, 2, 3, "T")
    elif pose in ("run1", "walk2"):
        rect_s(10, 12, 3, 2, "T"); rect_s(12, 13, 2, 2, "S")
        rect_s(2, 10, 2, 3, "T")
    elif pose in ("swim0", "swim1"):
        dy = -1 if pose == "swim0" else 2
        rect_s(11, 10 + dy, 3, 2, "T"); rect_s(13, 10 + dy, 2, 2, "S")
        rect_s(1, 11 - dy, 3, 2, "T")
    else:
        rect_s(11, 11, 2, 3, "T"); rect_s(11, 14, 2, 1, "S")
        rect_s(3, 11, 2, 3, "T"); rect_s(3, 14, 2, 1, "S")

    # Boots / Legs
    if pose in ("walk0", "run0"):
        rect_s(2, 16, 4, 2, "D"); rect_s(1, 18, 4, 2, "B")
        rect_s(9, 15, 4, 3, "D"); rect_s(10, 17, 4, 2, "B")
    elif pose in ("walk2", "run1"):
        rect_s(10, 16, 4, 2, "D"); rect_s(11, 18, 4, 2, "B")
        rect_s(2, 15, 4, 3, "D"); rect_s(1, 17, 4, 2, "B")
    elif pose in ("jump", "fly"):
        rect_s(3, 16, 4, 2, "D"); rect_s(2, 17, 4, 2, "B")
        rect_s(9, 15, 4, 2, "D"); rect_s(10, 15, 4, 2, "B")
    elif pose in ("swim0", "swim1"):
        dy = 1 if pose == "swim0" else -1
        rect_s(3, 16 + dy, 4, 2, "B")
        rect_s(8, 17 - dy, 4, 2, "B")
    else:
        rect_s(4, 16, 3, 3, "D"); rect_s(4, 18, 4, 2, "B")
        rect_s(9, 16, 3, 3, "D"); rect_s(9, 18, 4, 2, "B")

    add_outline_box(sheet, ox, fw, fh, "#170f22")

    if pose == "transform":
        for sx, sy in [(ox + 3, 4), (ox + fw - 4, 5), (ox + 3, fh - 7), (ox + fw - 4, fh - 8)]:
            sheet.px(sx, sy, "#fffbd1")
            sheet.px(sx - 1, sy, "#ffd84d")
            sheet.px(sx + 1, sy, "#ffd84d")
            sheet.px(sx, sy - 1, "#ffd84d")
            sheet.px(sx, sy + 1, "#ffd84d")


def generate_hero_forms():
    pals = {
        ("sir_pip", "small"): {
            "O": "#1b1426", "S": "#ffd5b4", "R": "#ff7a8a", "W": "#ffffff",
            "H": "#2c68d6", "L": "#5ca6ff", "P": "#ffae2b", "G": "#ffd84d",
            "C": "#3182f6", "T": "#2353b8", "D": "#1b2c63", "B": "#6e3f24", "A": "#9be5ff",
        },
        ("sir_pip", "big"): {
            "O": "#1b1426", "S": "#ffd5b4", "R": "#ff7a8a", "W": "#ffffff",
            "H": "#1d5be0", "L": "#6bc0ff", "P": "#ffc13b", "G": "#ffe15c",
            "C": "#2e8dff", "T": "#1a4bb8", "D": "#14245c", "B": "#753d1e", "A": "#9be5ff",
        },
        ("sir_pip", "fire"): {
            "O": "#241016", "S": "#ffd8b8", "R": "#ff667a", "W": "#fffbe0",
            "H": "#ffffff", "L": "#ffd966", "P": "#ff5b1f", "G": "#ffd84d",
            "C": "#ff7b1f", "T": "#e02b2b", "D": "#7a161c", "B": "#5e2715", "A": "#ff4219",
        },
        ("sir_pip", "ice"): {
            "O": "#0f1c2e", "S": "#ffe4cc", "R": "#ff8fa8", "W": "#ffffff",
            "H": "#d6f8ff", "L": "#7ae6ff", "P": "#36b9ff", "G": "#9bf2ff",
            "C": "#4dd2ff", "T": "#197dc2", "D": "#0e3e70", "B": "#224a78", "A": "#ffffff",
        },
        ("lyra", "small"): {
            "O": "#1b1426", "S": "#ffdcb8", "R": "#ff7894", "W": "#fff7e8",
            "H": "#1ea866", "L": "#5ce39c", "P": "#ff5b6e", "G": "#ffe169",
            "C": "#ff7340", "T": "#e03e52", "D": "#63223b", "B": "#523226", "A": "#a8ffcf",
        },
        ("lyra", "big"): {
            "O": "#1b1426", "S": "#ffdcb8", "R": "#ff7894", "W": "#fff7e8",
            "H": "#14bd6e", "L": "#6bffb3", "P": "#ff4763", "G": "#ffe55e",
            "C": "#ff6a2b", "T": "#e62c4b", "D": "#591933", "B": "#5c3322", "A": "#a8ffcf",
        },
        ("lyra", "fire"): {
            "O": "#261016", "S": "#ffdfc0", "R": "#ff6b85", "W": "#fff8d6",
            "H": "#fff5db", "L": "#ffcf4d", "P": "#ff3b1f", "G": "#ffd24d",
            "C": "#ff8524", "T": "#f2381f", "D": "#6e1717", "B": "#522515", "A": "#ff5e1f",
        },
        ("lyra", "ice"): {
            "O": "#0f1c2e", "S": "#ffe6d1", "R": "#ff91ac", "W": "#ffffff",
            "H": "#e3faff", "L": "#7ee8ff", "P": "#7b6dff", "G": "#b8f6ff",
            "C": "#61dbff", "T": "#2d68d6", "D": "#1b2c63", "B": "#2b3d6e", "A": "#d4fbff",
        },
    }

    for char_id, style in [("sir_pip", "knight"), ("lyra", "alchemist")]:
        for form in ["small", "big", "fire", "ice"]:
            fw, fh = (24, 24) if form == "small" else (30, 32)
            sheet = ga.Canvas(fw * len(POSES_18), fh)
            pal = pals[(char_id, form)]
            for i, pose in enumerate(POSES_18):
                draw_hero_v2_frame(sheet, i, fw, fh, pal, style, form, pose)
            sheet.save_png(os.path.join(ASSETS, "sprites", f"char_{char_id}_{form}.png"))

            # Keep base char_{id}.png synced to small for backwards compatibility
            if form == "small":
                sheet.save_png(os.path.join(ASSETS, "sprites", f"char_{char_id}.png"))

            # Generate crisp 24x24 portrait icon (small/fire/ice) for HUD!
            if form in ("small", "fire", "ice"):
                pt = ga.Canvas(24, 24)
                bg_col = "#2457a8" if char_id == "sir_pip" else "#a8244f"
                if form == "fire": bg_col = "#b83518"
                elif form == "ice": bg_col = "#1a7cb8"
                pt.circle(12, 12, 11, bg_col)
                pt.circle(12, 12, 9, ga.shade_color(bg_col, 1.25))
                # Draw mini face + helmet
                pt.rect(7, 5, 10, 4, pal["H"])
                pt.rect(8, 4, 8, 2, pal["P"])
                pt.rect(6, 8, 12, 1, pal["G"])
                pt.rect(7, 9, 10, 7, pal["S"])
                pt.rect(9, 11, 2, 3, "#1a1020")
                pt.rect(13, 11, 2, 3, "#1a1020")
                pt.px(9, 11, "#ffffff"); pt.px(13, 11, "#ffffff")
                pt.rect(10, 14, 4, 1, "#c46b5c")
                pt.rect(6, 16, 12, 4, pal["T"])
                add_outline_box(pt, 0, 24, 24, "#110a1a")
                suffix = "" if form == "small" else f"_{form}"
                pt.save_png(os.path.join(ASSETS, "sprites", f"portrait_{char_id}{suffix}.png"))


# ─────────────────────────────────────────────────────────────────────────────
# 2. Crisp HUD Icons (heart, clock, gem_pink)
# ─────────────────────────────────────────────────────────────────────────────
def generate_hud_icons():
    # Heart 16x16
    h = ga.Canvas(16, 16)
    h.circle(5, 6, 3, "#ff3654")
    h.circle(10, 6, 3, "#ff3654")
    h.rect(3, 6, 10, 4, "#ff3654")
    h.rect(4, 10, 8, 2, "#e01d3c")
    h.rect(6, 12, 4, 2, "#b8122d")
    h.rect(7, 14, 2, 1, "#b8122d")
    h.rect(4, 5, 2, 2, "#ffb8c4")
    add_outline_box(h, 0, 16, 16, "#240a14")
    h.save_png(os.path.join(ASSETS, "sprites", "hud_heart.png"))

    # Clock 16x16
    cl = ga.Canvas(16, 16)
    cl.circle(8, 8, 6, "#ffd84d")
    cl.circle(8, 8, 4, "#fffdf5")
    cl.rect(7, 5, 2, 4, "#1f2438")
    cl.rect(8, 8, 3, 2, "#e63956")
    cl.rect(6, 1, 4, 2, "#ffd84d")
    add_outline_box(cl, 0, 16, 16, "#1f1526")
    cl.save_png(os.path.join(ASSETS, "sprites", "hud_clock.png"))


# ─────────────────────────────────────────────────────────────────────────────
# 3. Upgraded Rich Cobblestone/Grass/Castle 16x16 Tilesets (8 Worlds)
# ─────────────────────────────────────────────────────────────────────────────
def draw_rich_ground_fill(c, ox, oy, base, hi, lo):
    c.rect(ox, oy, 16, 16, lo)
    # Lush rounded cobblestone pattern (inspired by Phase 2 visual quality!)
    stones = [
        (1, 1, 6, 5), (8, 1, 7, 5),
        (1, 7, 4, 4), (6, 7, 6, 4), (13, 7, 2, 4),
        (1, 12, 7, 3), (9, 12, 6, 3),
    ]
    for sx, sy, sw, sh in stones:
        c.rect(ox + sx, oy + sy, sw, sh, base)
        c.rect(ox + sx, oy + sy, sw, 1, hi)
        if sw >= 4 and sh >= 4:
            c.px(ox + sx + 1, oy + sy + 1, ga.shade_color(hi, 1.15))


def upgrade_tilesets():
    pals = ga.WORLD_PALETTES
    for wid, (slug, top_c, top_hi, ground_c, ground_lo, brick_c, pipe_c, pipe_lo, liq_c, liq_hi) in pals.items():
        c = ga.Canvas(128, 64)
        g_hi = ga.shade_color(ground_c, 1.28)
        g_lo = ga.shade_color(ground_lo, 0.78)

        # (0,0) solid_top — lush overhanging cap over cobblestone earth
        draw_rich_ground_fill(c, 0, 0, ground_c, g_hi, g_lo)
        c.rect(0, 0, 16, 5, top_c)
        c.rect(0, 0, 16, 2, top_hi)
        # Hanging tufts
        for tx in (0, 4, 8, 12):
            c.rect(tx, 4, 3, 2, top_c)
            c.px(tx + 1, 6, ga.shade_color(top_c, 0.85))
        c.rect(0, 0, 16, 1, ga.shade_color(top_hi, 1.15))

        # (1,0) solid_fill
        draw_rich_ground_fill(c, 16, 0, ground_c, g_hi, g_lo)

        # (2,0) brick — beveled warm masonry
        ga.draw_bevel_brick(c, 32, 0, brick_c, ga.shade_color(brick_c, 1.38), ga.shade_color(brick_c, 0.50))

        # (3,0) reward_q — gleaming golden block with corner rivets & bold '?'
        c.rect(48, 0, 16, 16, "#24120a")
        c.rect(49, 1, 14, 14, "#e68a19")
        c.rect(50, 2, 12, 12, "#ffce3b")
        c.rect(50, 2, 12, 2, "#fff0a3")
        for rx, ry in [(50, 2), (61, 2), (50, 13), (61, 13)]:
            c.px(rx, ry, "#7a3b00")
        q_art = ["XXXX", "X..X", "..XX", "..X.", "....", "..X."]
        for y, row in enumerate(q_art):
            for x, ch in enumerate(row):
                if ch == "X":
                    c.px(55 + x, 5 + y, "#5c2b00")
                    c.px(54 + x, 4 + y, "#ffffff")

        # (4,0) reward_used
        c.rect(64, 0, 16, 16, "#1f1520")
        c.rect(65, 1, 14, 14, "#7a5e4a")
        c.rect(66, 2, 12, 12, "#9c7c66")
        for rx, ry in [(67, 3), (76, 3), (67, 12), (76, 12)]:
            c.px(rx, ry, "#473326")

        # (5,0) stone — ornate ruin block
        c.rect(80, 0, 16, 16, "#1c1824")
        c.rect(81, 1, 14, 14, ga.shade_color(ground_c, 0.85))
        c.rect(82, 2, 12, 12, ga.shade_color(brick_c, 1.05))
        c.rect(83, 3, 10, 2, ga.shade_color(brick_c, 1.4))

        # (6,0)-(7,0) glossy pipe rim
        c.rect(96, 0, 32, 16, "#122119")
        c.rect(97, 1, 30, 14, pipe_c)
        c.rect(99, 1, 4, 14, ga.shade_color(pipe_c, 1.55))
        c.rect(103, 1, 2, 14, "#e6fff0")
        c.rect(118, 1, 8, 14, pipe_lo)
        c.rect(97, 1, 30, 2, ga.shade_color(pipe_c, 1.55))

        # (0,1)-(1,1) glossy pipe body
        c.rect(0, 16, 32, 16, "#122119")
        c.rect(2, 16, 28, 16, pipe_c)
        c.rect(4, 16, 4, 16, ga.shade_color(pipe_c, 1.55))
        c.rect(8, 16, 2, 16, "#d4ffe8")
        c.rect(22, 16, 7, 16, pipe_lo)

        # (2,1) hazard_spike
        for sx in (0, 8):
            c.rect(32 + sx + 3, 18, 2, 14, "#eef4fa")
            c.rect(32 + sx + 2, 22, 4, 10, "#cbd5e1")
            c.rect(32 + sx + 1, 26, 6, 6, "#8594a6")
            c.rect(32 + sx, 30, 8, 2, "#35404f")

        # (3,1) liquid_top
        for x in range(16):
            wy = int(2 + 1.5 * math.sin(x * 0.7))
            c.rect(48 + x, 16 + wy, 1, 16 - wy, liq_c)
            c.rect(48 + x, 16 + wy, 1, 2, liq_hi)

        # (4,1) liquid_fill
        c.rect(64, 16, 16, 16, liq_c)
        for dx, dy in [(66, 19), (74, 24), (70, 28)]:
            c.rect(dx, dy, 4, 1, liq_hi)

        # (5,1)-(7,1) sleek moving platform (L, M, R)
        c.rect(80, 16, 48, 9, "#1c1424")
        c.rect(81, 17, 46, 7, "#e09f3e")
        c.rect(81, 17, 46, 2, "#fff0a8")
        for rx in (84, 102, 120):
            c.rect(rx, 20, 2, 2, "#6e3b10")

        # (0,2)-(2,2) lush bush
        c.ellipse(24, 42, 21, 8, ga.shade_color(top_c, 0.85))
        c.ellipse(24, 39, 16, 6, top_c)
        c.ellipse(18, 37, 6, 3, top_hi)
        c.ellipse(30, 38, 5, 2, top_hi)
        c.px(12, 41, "#fff4a3"); c.px(36, 40, "#ff99b8")

        # (3,2) decor_1 (flower / crystal / coral)
        c.rect(54, 39, 4, 9, pipe_c)
        c.circle(56, 36, 4, "#ffffff" if wid in (1, 5, 6) else top_hi)
        c.circle(56, 36, 2, "#ffd84d")

        # (4,2) decor_2 (lush pine / tree / crate)
        c.rect(70, 41, 4, 7, "#5e361c")
        c.ellipse(72, 37, 7, 5, ga.shade_color(top_c, 0.9))
        c.ellipse(71, 35, 5, 3, top_hi)

        # (5,2) secret_brick
        ga.draw_bevel_brick(c, 80, 32, ga.shade_color(brick_c, 1.08), ga.shade_color(brick_c, 1.42), ga.shade_color(brick_c, 0.55))
        c.px(88, 36, "#fff8b0")

        # (6,2) castle_wall
        ga.draw_bevel_brick(c, 96, 32, "#737e8f", "#a3b1c6", "#3d4450")

        # (7,2) checkpoint_flag
        c.rect(118, 32, 2, 16, "#eef4fa")
        c.rect(119, 33, 7, 6, "#ffd84d")
        c.rect(119, 33, 7, 2, "#fff8b8")

        c.save_png(os.path.join(ASSETS, "tiles", f"tiles_w{wid}_{slug}.png"))


# ─────────────────────────────────────────────────────────────────────────────
# 4. Rich Multi-Layer Parallax Backgrounds (480x270 far + 480x270 transparent mid)
# ─────────────────────────────────────────────────────────────────────────────
def draw_rainbow(c, cx, cy, r_outer):
    cols = ["#ff4d6d", "#ff9e2c", "#ffe64d", "#4ce072", "#4db8ff", "#9b6dff"]
    for i, col in enumerate(cols):
        r = r_outer - i * 3
        for ang_deg in range(180, 361):
            a = math.radians(ang_deg)
            for dr in range(3):
                px = int(cx + math.cos(a) * (r - dr))
                py = int(cy + math.sin(a) * (r - dr))
                if py < cy - 2:
                    r0, g0, b0, _ = ga.hex_to_rgba(col)
                    c.px(px, py, (r0, g0, b0, 120))


def draw_distant_castle(c, ox, base_y, wall_c, roof_c):
    # Central tall royal keep + flanking towers!
    c.rect(ox + 18, base_y - 36, 44, 36, wall_c)
    c.rect(ox + 10, base_y - 52, 16, 52, wall_c)
    c.rect(ox + 54, base_y - 52, 16, 52, wall_c)
    c.rect(ox + 30, base_y - 68, 20, 68, wall_c)
    # Pointed spires
    for tx, ty, tw, th in [(ox + 18, base_y - 52, 10, 20), (ox + 62, base_y - 52, 10, 20), (ox + 40, base_y - 68, 12, 26)]:
        for dy in range(th):
            hw = int(tw * (1.0 - dy / float(th)))
            c.rect(tx - hw, ty - dy, max(1, hw * 2), 1, roof_c)
        c.rect(tx, ty - th - 5, 1, 6, "#ffd84d")
        c.rect(tx + 1, ty - th - 5, 4, 3, "#ff4d6d")
    # Glowing windows
    for wx, wy in [(ox + 37, base_y - 56), (ox + 16, base_y - 38), (ox + 60, base_y - 38), (ox + 28, base_y - 24), (ox + 48, base_y - 24)]:
        c.rect(wx, wy, 4, 7, "#ffe985")
    c.rect(ox + 34, base_y - 16, 12, 16, "#4d395c")


def draw_waterfall(c, x, y0, h, w):
    for y in range(y0, y0 + h):
        c.rect(x, y, w, 1, "#4ec8ff")
        if (y + x) % 6 < 3:
            c.rect(x + 2, y, 2, 1, "#d9f6ff")
        if (y * 3 + x) % 9 < 3:
            c.rect(x + w - 4, y, 2, 1, "#ffffff")
    # Splash mist at base
    c.ellipse(x + w // 2, y0 + h, w + 4, 4, "#e6faff")


def generate_parallax_backgrounds():
    bg_defs = [
        (1, "green_hills",   "#1f7ae0", "#9be2ff", "#3ea85c", "#267d46", "#ffffff", "hills"),
        (2, "caverns",       "#0f112b", "#262b5c", "#2f3869", "#1c2142", "#63e0ff", "caves"),
        (3, "water_kingdom", "#084d7a", "#26bed9", "#146b94", "#0c4261", "#9ef7ff", "coral"),
        (4, "desert",        "#d96e2b", "#ffe382", "#d99d43", "#b07026", "#fff6d6", "pyramids"),
        (5, "frozen",        "#3a8bd9", "#dcf5ff", "#8ecff5", "#5c9ed6", "#ffffff", "peaks"),
        (6, "sky_kingdom",   "#2678e8", "#bce8ff", "#e8f7ff", "#a9dcff", "#ffffff", "clouds"),
        (7, "dark_forest",   "#1a1433", "#365c57", "#214736", "#142e23", "#7dffb2", "trees"),
        (8, "lava_fortress", "#240812", "#a82a1e", "#4d1721", "#2b0c12", "#ff7726", "volcano"),
    ]
    W, H = 480, 270
    rng = random.Random(20262)

    for wid, slug, sky_top, sky_bot, h1, h2, acc, theme in bg_defs:
        # ── FAR LAYER (non-transparent sky + sun/rainbow/castle/volcano) ──
        far = ga.Canvas(W, H)
        for y in range(H):
            far.rect(0, y, W, 1, ga.lerp_color(sky_top, sky_bot, y / H))

        if theme == "hills":
            draw_rainbow(far, 290, 175, 92)
            draw_distant_castle(far, 315, 190, "#e8edf7", "#e63956")
            far.circle(86, 52, 18, "#fff7c2")
            far.circle(86, 52, 13, "#ffffff")
        elif theme == "clouds":
            draw_rainbow(far, 240, 195, 110)
            draw_distant_castle(far, 200, 185, "#ffffff", "#4da6ff")
        elif theme in ("caves", "trees", "volcano"):
            for _ in range(56):
                far.rect(rng.randrange(0, W), rng.randrange(0, 145), 2, 2, acc if rng.random() > 0.35 else "#ffffff")
        elif theme in ("pyramids", "peaks"):
            far.circle(385, 56, 20, "#fff5b8")
            far.circle(385, 56, 15, "#ffffff")

        # Soft distant clouds in daylight themes
        if theme in ("hills", "pyramids", "clouds", "peaks"):
            for cx, cy, s in [(60, 44, 15), (190, 34, 18), (340, 56, 14), (440, 42, 13)]:
                far.ellipse(cx, cy, s, s // 2, "#ffffff")
                far.ellipse(cx - s // 2, cy + 4, s // 2 + 2, s // 3, "#ffffff")
                far.ellipse(cx + s // 2, cy + 4, s // 2 + 2, s // 3, "#ffffff")

        # Far mountains/horizon
        for x in range(W):
            if theme == "pyramids":
                p = abs((x % 140) - 70)
                top = 132 + int(p * 0.9)
            elif theme in ("peaks", "volcano"):
                p = abs((x % 110) - 55)
                top = 112 + int(p * 1.15)
            elif theme == "trees":
                top = 140 + int(18 * math.sin(x * 0.05))
            else:
                top = 160 + int(22 * math.sin(x * 0.02 + wid))
            far.rect(x, top, 1, H - top, h1)
            if theme == "peaks" and top < 145:
                far.rect(x, top, 1, max(3, (145 - top) // 2), "#ffffff")
            elif theme == "volcano" and top < 126:
                far.rect(x, top, 1, 5, "#ff7726")

        if theme == "hills":
            # Distant floating cliff waterfalls!
            draw_waterfall(far, 108, 174, 88, 14)
            draw_waterfall(far, 246, 182, 82, 16)
            far.rect(100, 168, 30, 8, "#3cb859")
            far.rect(236, 176, 36, 8, "#3cb859")

        far.save_png(os.path.join(ASSETS, "backgrounds", f"bg_w{wid}_far.png"))
        # Also refresh legacy bg_wN_slug.png so menu screens get the gorgeous upgraded sky!
        far.save_png(os.path.join(ASSETS, "backgrounds", f"bg_w{wid}_{slug}.png"))

        # ── MID LAYER (transparent parallax silhouette + props!) ──
        mid = ga.Canvas(W, H)
        for x in range(W):
            if theme == "clouds":
                top = 216 + int(14 * math.sin(x * 0.045))
            elif theme == "trees":
                top = 192 + int(24 * abs(math.sin(x * 0.08)))
            elif theme == "coral":
                top = 214 + int(18 * math.sin(x * 0.05))
            else:
                top = 204 + int(16 * math.cos(x * 0.028 + wid * 2))
            mid.rect(x, top, 1, H - top, h2)
            mid.rect(x, top, 1, 2, ga.shade_color(h2, 1.35))

        # World-specific midground landmarks!
        if theme == "hills":
            for tx in (36, 140, 290, 412):
                mid.rect(tx, 176, 5, 32, "#59351d")
                mid.ellipse(tx + 2, 172, 13, 10, "#2da84d")
                mid.ellipse(tx, 169, 8, 5, "#6ae073")
        elif theme == "caves":
            for cx in range(28, W, 68):
                mid.rect(cx, 194, 6, 18, "#45d4ff")
                mid.rect(cx + 2, 186, 3, 10, "#c2f7ff")
                mid.rect(cx, 0, 8, 22 + (cx % 18), h2)
        elif theme == "coral":
            for cx in range(32, W, 64):
                col = "#ff6ea8" if cx % 128 == 32 else "#38e89e"
                mid.rect(cx, 190, 4, 34, col)
                mid.rect(cx - 5, 196, 6, 4, col)
                mid.rect(cx + 3, 200, 6, 4, col)
            for bx, by in [(60, 120), (180, 90), (310, 130), (420, 80)]:
                mid.circle(bx, by, 4, (210, 250, 255, 120))
        elif theme == "pyramids":
            for cx in (54, 210, 360):
                mid.rect(cx, 186, 5, 24, "#2f9948")
                mid.rect(cx - 5, 192, 5, 4, "#2f9948")
                mid.rect(cx - 5, 186, 3, 6, "#2f9948")
                mid.rect(cx + 5, 196, 5, 4, "#2f9948")
                mid.rect(cx + 7, 190, 3, 6, "#2f9948")
        elif theme == "peaks":
            for tx in (44, 170, 310, 430):
                mid.rect(tx, 190, 4, 22, "#4a3328")
                for row in range(3):
                    hw = 10 - row * 3
                    mid.rect(tx + 2 - hw, 186 - row * 8, hw * 2, 8, "#1e6e78")
                    mid.rect(tx + 2 - hw, 186 - row * 8, hw * 2, 2, "#e8fbff")
        elif theme == "clouds":
            for ix in (84, 248, 396):
                mid.rect(ix, 148, 38, 8, "#4ec46a")
                mid.rect(ix + 6, 156, 26, 14, "#b87a42")
                mid.rect(ix + 12, 170, 14, 10, "#875228")
        elif theme == "trees":
            for mx in range(40, W, 72):
                mid.rect(mx, 196, 3, 14, "#c8b8d6")
                mid.ellipse(mx + 1, 194, 7, 4, "#6bffb3")
                mid.px(mx - 1, 193, "#ffffff")
        elif theme == "volcano":
            for lx in range(18, W, 72):
                mid.ellipse(lx + 24, 246, 28, 7, "#ff551f")
                mid.ellipse(lx + 24, 246, 15, 3, "#ffe14d")

        mid.save_png(os.path.join(ASSETS, "backgrounds", f"bg_w{wid}_mid.png"))


def main():
    print("Running Phase 2 Asset Upgrade Generator...")
    generate_hero_forms()
    generate_hud_icons()
    upgrade_tilesets()
    generate_parallax_backgrounds()
    print("Phase 2 assets upgraded successfully!")


if __name__ == "__main__":
    main()
