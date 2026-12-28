#!/usr/bin/env python3
"""
PIXEL KINGDOM: THE LOST CROWN
Original 8-bit retro pixel-art PNG & chiptune WAV asset generator.
Pure Python standard library (zero external dependencies).
Generates:
  - App icons (512x512, adaptive fg/bg 432x432, splash crown logo)
  - 2 original playable character sprite sheets (Sir Pip & Lyra), 10 animation states
  - 16 original enemy spritesheets (multi-frame pixel art)
  - 8 original world boss spritesheets (multi-frame pixel art)
  - 10 original power-up sprites + coin + royal gem + flag + projectiles + particles
  - 8 unique world tilesets (16x16 tiles packed cleanly in 128x64 atlases = 8x4 tiles)
  - 8 unique multi-layer parallax backgrounds (480x270 crisp retro sky/horizon)
  - 11 original looping 8-bit chiptune music WAVs (1 per world + menu + boss + victory)
  - 20 original 8-bit SFX WAVs
"""

import os
import math
import zlib
import wave
import struct
import random

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ASSETS = os.path.join(ROOT, "assets")


def ensure_dir(path):
    os.makedirs(path, exist_ok=True)


# ─────────────────────────────────────────────────────────────────────────────
# Pure-Python PNG writer + tiny pixel canvas
# ─────────────────────────────────────────────────────────────────────────────
def hex_to_rgba(h, a=255):
    if h is None:
        return (0, 0, 0, 0)
    if isinstance(h, tuple):
        return h if len(h) == 4 else (h[0], h[1], h[2], a)
    h = h.lstrip("#")
    if len(h) == 8:
        return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), int(h[6:8], 16))
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


class Canvas:
    def __init__(self, w, h, fill=None):
        self.w = w
        self.h = h
        c = hex_to_rgba(fill) if fill is not None else (0, 0, 0, 0)
        self.data = bytearray(c * (w * h))

    def px(self, x, y, color):
        if 0 <= x < self.w and 0 <= y < self.h:
            r, g, b, a = hex_to_rgba(color)
            if a == 0:
                return
            i = (y * self.w + x) * 4
            if a == 255 or self.data[i + 3] == 0:
                self.data[i] = r
                self.data[i + 1] = g
                self.data[i + 2] = b
                self.data[i + 3] = a
            else:
                fa = a / 255.0
                ba = self.data[i + 3] / 255.0
                oa = fa + ba * (1.0 - fa)
                if oa > 0:
                    self.data[i] = int((r * fa + self.data[i] * ba * (1.0 - fa)) / oa)
                    self.data[i + 1] = int((g * fa + self.data[i + 1] * ba * (1.0 - fa)) / oa)
                    self.data[i + 2] = int((b * fa + self.data[i + 2] * ba * (1.0 - fa)) / oa)
                    self.data[i + 3] = int(oa * 255)

    def rect(self, x, y, w, h, color):
        c = hex_to_rgba(color)
        for yy in range(max(0, y), min(self.h, y + h)):
            for xx in range(max(0, x), min(self.w, x + w)):
                self.px(xx, yy, c)

    def rect_outline(self, x, y, w, h, color):
        self.rect(x, y, w, 1, color)
        self.rect(x, y + h - 1, w, 1, color)
        self.rect(x, y, 1, h, color)
        self.rect(x + w - 1, y, 1, h, color)

    def circle(self, cx, cy, r, color):
        rr = r * r
        for y in range(int(cy - r), int(cy + r) + 1):
            for x in range(int(cx - r), int(cx + r) + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= rr:
                    self.px(x, y, color)

    def ellipse(self, cx, cy, rx, ry, color):
        if rx <= 0 or ry <= 0:
            return
        for y in range(int(cy - ry), int(cy + ry) + 1):
            for x in range(int(cx - rx), int(cx + rx) + 1):
                if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0:
                    self.px(x, y, color)

    def line(self, x0, y0, x1, y1, color):
        dx = abs(x1 - x0)
        dy = -abs(y1 - y0)
        sx = 1 if x0 < x1 else -1
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            self.px(x0, y0, color)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def blit_pattern(self, ox, oy, pattern, palette, flip_x=False):
        for y, row in enumerate(pattern):
            w = len(row)
            for x, ch in enumerate(row):
                if ch in palette and palette[ch] is not None:
                    tx = (w - 1 - x) if flip_x else x
                    self.px(ox + tx, oy + y, palette[ch])

    def scaled_copy(self, scale):
        nc = Canvas(self.w * scale, self.h * scale)
        for y in range(self.h):
            for x in range(self.w):
                i = (y * self.w + x) * 4
                c = (self.data[i], self.data[i + 1], self.data[i + 2], self.data[i + 3])
                if c[3] > 0:
                    nc.rect(x * scale, y * scale, scale, scale, c)
        return nc

    def save_png(self, path):
        ensure_dir(os.path.dirname(path))
        raw = bytearray()
        stride = self.w * 4
        for y in range(self.h):
            raw.append(0)
            start = y * stride
            raw.extend(self.data[start:start + stride])

        def chunk(tag, data):
            crc = zlib.crc32(tag + data) & 0xFFFFFFFF
            return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", crc)

        ihdr = struct.pack("!IIBBBBB", self.w, self.h, 8, 6, 0, 0, 0)
        idat = zlib.compress(bytes(raw), 9)
        with open(path, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n")
            f.write(chunk(b"IHDR", ihdr))
            f.write(chunk(b"IDAT", idat))
            f.write(chunk(b"IEND", b""))


def shade_color(hex_c, factor):
    r, g, b, a = hex_to_rgba(hex_c)
    return (
        max(0, min(255, int(r * factor))),
        max(0, min(255, int(g * factor))),
        max(0, min(255, int(b * factor))),
        a,
    )


def lerp_color(c1, c2, t):
    r1, g1, b1, a1 = hex_to_rgba(c1)
    r2, g2, b2, a2 = hex_to_rgba(c2)
    return (
        int(r1 + (r2 - r1) * t),
        int(g1 + (g2 - g1) * t),
        int(b1 + (b2 - b1) * t),
        int(a1 + (a2 - a1) * t),
    )


# ─────────────────────────────────────────────────────────────────────────────
# 1. App Icons & Splash Emblem (Original Golden Crown)
# ─────────────────────────────────────────────────────────────────────────────
def draw_crown_pixel(c, ox, oy, scale=1):
    pal = {
        "O": "#1e1226",
        "G": "#ffd84d",
        "Y": "#fff4a3",
        "D": "#d48a1c",
        "R": "#ff425e",
        "B": "#36d9ff",
        "E": "#39e67c",
        "W": "#ffffff",
    }
    art = [
        "........OO........",
        ".......OGYO.......",
        "OO.....OGGO.....OO",
        "OYO...OOGGOO...OYO",
        "OGOO.OOGYYGOO.OOGO",
        "OGGOOOGGWWGGOOOGGO",
        "OGGGOGGYYYYGGOGGGO",
        "OGGGGGGGGGGGGGGGGO",
        "OGGRGGBGGGGEEGGRGO",
        "OGGGGGGGGGGGGGGGGO",
        "ODDDDDDDDDDDDDDDDO",
        ".OOOOOOOOOOOOOOOO.",
    ]
    for y, row in enumerate(art):
        for x, ch in enumerate(row):
            if ch in pal:
                c.rect(ox + x * scale, oy + y * scale, scale, scale, pal[ch])


def generate_icons():
    # Adaptive background 432x432
    bg = Canvas(432, 432)
    for y in range(432):
        col = lerp_color("#14337a", "#3f9cff", 1.0 - y / 432.0)
        bg.rect(0, y, 432, 1, col)
    # Subtle golden sunburst rays
    cx, cy = 216, 216
    for y in range(0, 432, 4):
        for x in range(0, 432, 4):
            ang = math.atan2(y - cy, x - cx)
            if int((ang + math.pi) / (math.pi / 6)) % 2 == 0:
                bg.rect(x, y, 4, 4, (255, 232, 120, 28))
    # Pixel hills along bottom
    for x in range(0, 432, 8):
        hh = int(50 + 26 * math.sin(x * 0.025))
        bg.rect(x, 432 - hh, 8, hh, "#2a9d48")
        bg.rect(x, 432 - hh, 8, 8, "#57d66b")
    bg.save_png(os.path.join(ASSETS, "icons", "icon_background.png"))

    # Adaptive foreground 432x432
    fg = Canvas(432, 432)
    draw_crown_pixel(fg, 432 // 2 - 9 * 14, 432 // 2 - 6 * 14 - 8, scale=14)
    # Sparkles
    for sx, sy, s in [(90, 120, 10), (336, 110, 10), (320, 290, 8), (112, 298, 8)]:
        fg.rect(sx - s, sy, s * 2 + 4, 4, "#fff8c4")
        fg.rect(sx, sy - s, 4, s * 2 + 4, "#fff8c4")
    fg.save_png(os.path.join(ASSETS, "icons", "icon_foreground.png"))

    # Combined 512x512 icon
    ic = Canvas(512, 512)
    for y in range(512):
        col = lerp_color("#14337a", "#3f9cff", 1.0 - y / 512.0)
        ic.rect(0, y, 512, 1, col)
    for x in range(0, 512, 8):
        hh = int(68 + 30 * math.sin(x * 0.022))
        ic.rect(x, 512 - hh, 8, hh, "#2a9d48")
        ic.rect(x, 512 - hh, 8, 8, "#57d66b")
    ic.rect_outline(0, 0, 512, 512, "#ffd84d")
    ic.rect_outline(8, 8, 496, 496, "#1e1226")
    draw_crown_pixel(ic, 256 - 9 * 20, 232 - 6 * 20, scale=20)
    ic.save_png(os.path.join(ASSETS, "icons", "icon_512.png"))

    # Splash crown emblem (320x200)
    sp = Canvas(320, 200)
    draw_crown_pixel(sp, 160 - 9 * 12, 32, scale=12)
    for sx, sy, s in [(42, 46, 8), (274, 40, 8), (256, 152, 6), (62, 148, 6)]:
        sp.rect(sx - s, sy, s * 2 + 3, 3, "#fff4a3")
        sp.rect(sx, sy - s, 3, s * 2 + 3, "#fff4a3")
    sp.save_png(os.path.join(ASSETS, "icons", "splash_logo.png"))


# ─────────────────────────────────────────────────────────────────────────────
# 2. Original Playable Characters (Sir Pip & Lyra) — 16 frames x 1 row (24x24)
# Frames:
#   0: idle0  1: idle1  2: walk0  3: walk1  4: walk2  5: run0   6: run1
#   7: jump   8: fall   9: land  10: swim0 11: swim1 12: hurt  13: transform
#  14: defeat 15: victory
# ─────────────────────────────────────────────────────────────────────────────
def draw_character_frame(sheet, frame_idx, pal, style="knight", pose="idle0"):
    ox = frame_idx * 24
    # Base 16x22 character centered at +4, +2
    x0 = ox + 4
    y0 = 2

    bob = 1 if pose in ("idle1", "walk1", "run1", "land", "swim1") else 0
    squash = 1 if pose == "land" else 0

    def p(x, y, ch):
        if ch in pal and pal[ch]:
            sheet.px(x0 + x, y0 + y + bob + squash, pal[ch])

    def box(x, y, w, h, ch):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                p(xx, yy, ch)

    # Headgear / Plume
    if style == "knight":
        # Sir Pip: plumed cobalt royal helm
        box(5, 0, 6, 1, "P")
        box(6, 1, 7, 1, "P")
        box(4, 2, 8, 3, "H")
        box(5, 2, 6, 1, "L")
        box(3, 5, 10, 1, "G")  # gold helm trim
    else:
        # Lyra: emerald hooded forest alchemist cap with flowing leaf feather
        box(2, 1, 4, 2, "P")
        box(4, 0, 8, 2, "H")
        box(3, 2, 10, 3, "H")
        box(5, 1, 6, 1, "L")
        box(3, 4, 9, 1, "G")

    # Face
    box(4, 5 + (1 if pose == "land" else 0), 8, 4, "S")
    # Outline sides of face
    p(3, 6, "O"); p(3, 7, "O"); p(12, 6, "O"); p(12, 7, "O")
    # Expressive eyes (looking right)
    if pose == "hurt" or pose == "defeat":
        p(8, 6, "O"); p(9, 7, "O")
        p(10, 6, "O"); p(11, 7, "O")
    elif pose == "victory":
        box(8, 6, 2, 1, "O")
        box(10, 6, 2, 1, "O")
    else:
        box(8, 6, 1, 2, "O")
        box(11, 6, 1, 2, "O")
        p(8, 6, "W")
    # Blush / smile
    p(7, 8, "R")
    if pose in ("jump", "victory", "swim0", "swim1", "transform"):
        box(9, 8, 2, 1, "O")

    # Scarf / Collar
    box(3, 9, 10, 2, "C")
    box(4, 9, 8, 1, "G" if style == "knight" else "W")

    # Flowing cape / scarf tail
    tail_y = 9
    if pose in ("run0", "run1", "jump", "swim0", "swim1"):
        box(0, tail_y, 3, 2, "P")
        box(1, tail_y + 1, 2, 2, "C")
    else:
        box(2, tail_y + 1, 2, 3, "P")

    # Torso / Tunic
    box(4, 11, 8, 5, "T")
    box(5, 11, 6, 2, "L")
    box(4, 14, 8, 1, "G")  # belt
    box(7, 14, 2, 1, "W")  # buckle

    # Arms by pose
    if pose in ("jump", "victory", "transform"):
        box(11, 8, 3, 3, "T"); box(12, 7, 2, 2, "S")
        box(2, 9, 2, 3, "T"); box(2, 8, 2, 2, "S")
    elif pose in ("swim0", "swim1"):
        dy = -1 if pose == "swim0" else 2
        box(11, 10 + dy, 3, 2, "T"); box(13, 10 + dy, 2, 2, "S")
        box(1, 11 - dy, 3, 2, "T")
    elif pose in ("run0", "walk0"):
        box(11, 11, 3, 2, "T"); box(13, 11, 2, 2, "S")
        box(2, 12, 2, 3, "T"); box(2, 14, 2, 1, "S")
    elif pose in ("run1", "walk2"):
        box(10, 12, 3, 2, "T"); box(12, 13, 2, 2, "S")
        box(2, 10, 2, 3, "T")
    elif pose == "fall":
        box(1, 9, 3, 2, "T"); box(12, 9, 3, 2, "T")
    else:
        box(11, 11, 2, 3, "T"); box(11, 14, 2, 1, "S")
        box(3, 11, 2, 3, "T"); box(3, 14, 2, 1, "S")

    # Legs / Boots
    if pose == "idle0" or pose == "idle1" or pose == "land" or pose == "victory":
        box(4, 16, 3, 3, "D"); box(4, 18, 4, 2, "B")
        box(9, 16, 3, 3, "D"); box(9, 18, 4, 2, "B")
    elif pose == "walk0" or pose == "run0":
        box(2, 16, 4, 2, "D"); box(1, 18, 4, 2, "B")
        box(9, 15, 4, 3, "D"); box(10, 17, 4, 2, "B")
    elif pose == "walk1":
        box(5, 16, 3, 3, "D"); box(5, 18, 4, 2, "B")
        box(8, 16, 3, 3, "D"); box(8, 18, 4, 2, "B")
    elif pose == "walk2" or pose == "run1":
        box(10, 16, 4, 2, "D"); box(11, 18, 4, 2, "B")
        box(2, 15, 4, 3, "D"); box(1, 17, 4, 2, "B")
    elif pose == "jump":
        box(3, 16, 4, 2, "D"); box(2, 17, 4, 2, "B")
        box(9, 15, 4, 2, "D"); box(10, 15, 4, 2, "B")
    elif pose == "fall":
        box(3, 16, 3, 4, "D"); box(2, 19, 4, 2, "B")
        box(9, 16, 3, 4, "D"); box(9, 19, 4, 2, "B")
    elif pose in ("swim0", "swim1"):
        dy = 1 if pose == "swim0" else -1
        box(3, 16 + dy, 4, 2, "B")
        box(8, 17 - dy, 4, 2, "B")
    elif pose == "hurt" or pose == "defeat":
        box(3, 16, 4, 3, "B")
        box(9, 16, 4, 3, "B")
    elif pose == "transform":
        box(4, 16, 3, 3, "G"); box(4, 18, 4, 2, "W")
        box(9, 16, 3, 3, "G"); box(9, 18, 4, 2, "W")

    # Crisp dark pixel outline around silhouette (selective clean pass)
    out = []
    for y in range(24):
        for x in range(ox, ox + 24):
            i = (y * sheet.w + x) * 4
            if sheet.data[i + 3] == 0:
                for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                    if ox <= nx < ox + 24 and 0 <= ny < 24:
                        ni = (ny * sheet.w + nx) * 4
                        if sheet.data[ni + 3] > 0:
                            out.append((x, y))
                            break
    oc = hex_to_rgba("#181020")
    for x, y in out:
        sheet.px(x, y, oc)

    if pose == "transform":
        # Golden sparkle halo
        for sx, sy in [(ox + 2, 4), (ox + 21, 5), (ox + 3, 18), (ox + 20, 17)]:
            sheet.px(sx, sy, "#fff8b0")
            sheet.px(sx - 1, sy, "#ffd84d")
            sheet.px(sx + 1, sy, "#ffd84d")
            sheet.px(sx, sy - 1, "#ffd84d")
            sheet.px(sx, sy + 1, "#ffd84d")


def generate_characters():
    poses = [
        "idle0", "idle1", "walk0", "walk1", "walk2", "run0", "run1",
        "jump", "fall", "land", "swim0", "swim1", "hurt", "transform",
        "defeat", "victory"
    ]
    pip_pal = {
        "O": "#1b1426", "S": "#ffd5b4", "R": "#ff7a8a", "W": "#ffffff",
        "H": "#2c68d6", "L": "#5ca6ff", "P": "#ffae2b", "G": "#ffd84d",
        "C": "#3182f6", "T": "#2353b8", "D": "#1b2c63", "B": "#6e3f24",
    }
    lyra_pal = {
        "O": "#1b1426", "S": "#ffdcb8", "R": "#ff7894", "W": "#fff7e8",
        "H": "#1ea866", "L": "#5ce39c", "P": "#ff5b6e", "G": "#ffe169",
        "C": "#ff7340", "T": "#e03e52", "D": "#63223b", "B": "#523226",
    }
    for name, pal, style in [("sir_pip", pip_pal, "knight"), ("lyra", lyra_pal, "alchemist")]:
        sh = Canvas(24 * len(poses), 24)
        for i, pose in enumerate(poses):
            draw_character_frame(sh, i, pal, style, pose)
        sh.save_png(os.path.join(ASSETS, "sprites", f"char_{name}.png"))


# ─────────────────────────────────────────────────────────────────────────────
# 3. 16 Original Enemies (2-frame 20x20 sprite strips)
# ─────────────────────────────────────────────────────────────────────────────
def add_outline(c, ox, w, h, color="#191020"):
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


def generate_enemies():
    specs = [
        "mossling", "spiny_puff", "hopper", "dart_bat",
        "shard_turtle", "spark_wisp", "jelly_drifter", "razor_fin",
        "dune_crawler", "bomb_imp", "frost_blob", "cloud_sprite",
        "snap_vine", "magma_ember", "castle_guard", "gloom_shooter"
    ]
    for name in specs:
        c = Canvas(40, 20)
        for f in range(2):
            ox = f * 20
            cx, cy = ox + 10, 10
            if name == "mossling":
                # Bouncy forest sprout cap creature
                c.ellipse(cx, 8 + f, 7, 5, "#42b850")
                c.ellipse(cx - 2, 6 + f, 2, 1, "#9ef08a")
                c.rect(cx + 3, 6 + f, 2, 2, "#fff29a")
                c.rect(cx - 5, 11, 10, 5, "#f0d4a8")
                c.rect(cx - 3, 12, 2, 2, "#191020")
                c.rect(cx + 1, 12, 2, 2, "#191020")
                c.rect(cx - 5 + f, 16, 4, 2, "#593b27")
                c.rect(cx + 1 - f, 16, 4, 2, "#593b27")
            elif name == "spiny_puff":
                # Armored spiky purple beetle
                c.ellipse(cx, 12, 7, 5, "#6b2d8f")
                c.ellipse(cx - 1, 10, 5, 2, "#a255d4")
                for sx in (-4, 0, 4):
                    c.rect(cx + sx, 5 + (1 if f else 0), 2, 3, "#ffd84d")
                c.rect(cx - 6, 12, 2, 2, "#ff3b5c")
                c.rect(cx - 5, 16 + f, 3, 2, "#2f1742")
                c.rect(cx + 2, 16 + (1 - f), 3, 2, "#2f1742")
            elif name == "hopper":
                # Jumping emerald frog-slime
                hy = -2 if f else 1
                c.ellipse(cx, 12 + hy, 6, 5, "#1fa38a")
                c.ellipse(cx - 1, 10 + hy, 4, 2, "#5ef2d0")
                c.circle(cx - 3, 8 + hy, 2, "#fff7d6")
                c.circle(cx + 3, 8 + hy, 2, "#fff7d6")
                c.px(cx - 3, 8 + hy, "#191020")
                c.px(cx + 3, 8 + hy, "#191020")
                c.rect(cx - 7, 15, 4, 3 - hy, "#147563")
                c.rect(cx + 3, 15, 4, 3 - hy, "#147563")
            elif name == "dart_bat":
                wy = -3 if f else 2
                c.circle(cx, 10, 4, "#4b3869")
                c.rect(cx - 2, 9, 1, 2, "#ff556e")
                c.rect(cx + 1, 9, 1, 2, "#ff556e")
                c.rect(cx - 8, 8 + wy, 5, 4, "#7a5ca6")
                c.rect(cx + 3, 8 + wy, 5, 4, "#7a5ca6")
                c.px(cx - 2, 5, "#7a5ca6")
                c.px(cx + 2, 5, "#7a5ca6")
            elif name == "shard_turtle":
                c.ellipse(cx, 11, 7, 5, "#2a8fa8")
                c.rect(cx - 4, 8, 8, 4, "#60d8eb")
                c.rect(cx - 1, 7, 2, 5, "#e6faff")
                c.rect(cx - 7, 11, 4, 4, "#e8c468")
                c.px(cx - 6, 12, "#191020")
                c.rect(cx - 4 + f, 16, 3, 2, "#8a5a30")
                c.rect(cx + 2 - f, 16, 3, 2, "#8a5a30")
            elif name == "spark_wisp":
                c.circle(cx, 10, 5 + f, "#ffe14d")
                c.circle(cx, 10, 3, "#ffffff")
                for dx, dy in [(-7, 0), (7, 0), (0, -7), (0, 7)]:
                    c.rect(cx + dx - (1 if f else 0), 10 + dy, 2, 2, "#59e6ff")
            elif name == "jelly_drifter":
                c.ellipse(cx, 8 + f, 6, 5, "#ff6ea8")
                c.ellipse(cx - 2, 6 + f, 2, 2, "#ffc2dc")
                for tx in (-4, -1, 2, 4):
                    c.rect(cx + tx, 12, 1, 5 - (f if tx % 2 == 0 else 0), "#ff9ec4")
                c.px(cx - 2, 9 + f, "#191020")
                c.px(cx + 2, 9 + f, "#191020")
            elif name == "razor_fin":
                c.ellipse(cx, 10, 7, 4, "#ff5c38")
                c.rect(cx + 5, 8 - f, 4, 5, "#ffb13b")
                c.rect(cx - 2, 5, 4, 2, "#ffd166")
                c.rect(cx - 4, 9, 2, 2, "#ffffff")
                c.px(cx - 4, 9, "#191020")
                c.rect(cx - 6, 11, 2, 1, "#ffffff")
            elif name == "dune_crawler":
                c.ellipse(cx, 12, 6, 4, "#d98c2b")
                c.rect(cx + 3, 6 + f, 3, 6, "#f2b84b")
                c.rect(cx + 1, 5 + f, 3, 2, "#ff3b5c")
                c.rect(cx - 7, 11, 3, 2, "#b5671b")
                c.px(cx - 4, 11, "#191020")
                c.rect(cx - 5 + f, 16, 2, 2, "#6b380e")
                c.rect(cx + 1 - f, 16, 2, 2, "#6b380e")
            elif name == "bomb_imp":
                c.circle(cx, 11, 6, "#3a3845" if f == 0 else "#75333d")
                c.rect(cx - 1, 3, 2, 3, "#a8703b")
                c.circle(cx, 3, 2, "#ffae2b" if f else "#fff4a3")
                c.rect(cx - 3, 10, 2, 2, "#ff556e")
                c.rect(cx + 1, 10, 2, 2, "#ff556e")
                c.rect(cx - 4, 16, 3, 2, "#191020")
                c.rect(cx + 1, 16, 3, 2, "#191020")
            elif name == "frost_blob":
                c.ellipse(cx, 12 + f, 7, 5 - f, "#63d2ff")
                c.ellipse(cx - 2, 10 + f, 3, 2, "#d9f6ff")
                c.rect(cx - 3, 12 + f, 2, 2, "#163b5e")
                c.rect(cx + 1, 12 + f, 2, 2, "#163b5e")
            elif name == "cloud_sprite":
                c.circle(cx - 3, 10 + f, 4, "#f0f7ff")
                c.circle(cx + 3, 10 + f, 4, "#f0f7ff")
                c.circle(cx, 7 + f, 4, "#ffffff")
                c.rect(cx - 3, 10 + f, 2, 2, "#2f5f98")
                c.rect(cx + 1, 10 + f, 2, 2, "#2f5f98")
                c.rect(cx - 1, 14 + f, 2, 2, "#7cc4ff")
            elif name == "snap_vine":
                c.rect(cx - 2, 12, 4, 6, "#2e9942")
                c.circle(cx, 8 + f, 5, "#e63956")
                c.rect(cx - 5, 7 + f, 5, 2, "#ffffff")
                c.rect(cx - 4, 8 + f, 4, 1, "#191020")
                c.px(cx + 2, 6 + f, "#ffe14d")
            elif name == "magma_ember":
                c.circle(cx, 11, 5, "#ff5c21")
                c.circle(cx, 12, 3, "#ffd94d")
                c.rect(cx - 2, 4 - f, 4, 4, "#ff9933")
                c.rect(cx - 3, 10, 2, 2, "#191020")
                c.rect(cx + 1, 10, 2, 2, "#191020")
            elif name == "castle_guard":
                c.rect(cx - 4, 4, 8, 6, "#7b8794")
                c.rect(cx - 2, 6, 4, 2, "#ff4d6d")
                c.rect(cx - 5, 10, 10, 6, "#4d5966")
                c.rect(cx - 8, 5 + f, 2, 11, "#d9e2ec")
                c.rect(cx - 9, 4 + f, 4, 2, "#ffd84d")
                c.rect(cx - 4 + f, 16, 3, 2, "#242c33")
                c.rect(cx + 1 - f, 16, 3, 2, "#242c33")
            elif name == "gloom_shooter":
                c.rect(cx - 5, 12, 10, 6, "#4f4a61")
                c.ellipse(cx, 9, 6, 5, "#6f5c91")
                c.rect(cx - 7, 7, 5, 4, "#2d243b")
                c.rect(cx - 7, 8, 2, 2, "#ff4d8d" if f else "#b85cff")
                c.px(cx + 1, 7, "#ffd84d")
            add_outline(c, ox, 20, 20)
        c.save_png(os.path.join(ASSETS, "sprites", f"enemy_{name}.png"))


# ─────────────────────────────────────────────────────────────────────────────
# 4. 8 Unique World Bosses (2-frame 48x48 sprite strips)
# ─────────────────────────────────────────────────────────────────────────────
def generate_bosses():
    bosses = [
        ("boss_1_brambleback", "#328f41", "#71e065", "#ffd84d", "beetle"),
        ("boss_2_gloomcore", "#4f3a80", "#9c70ff", "#59e6ff", "golem"),
        ("boss_3_tidefang", "#187a9c", "#42d9e8", "#ff6ea8", "serpent"),
        ("boss_4_scarabon", "#c98524", "#ffd24d", "#ff4769", "scarab"),
        ("boss_5_frostmaw", "#4fa9d6", "#d9f6ff", "#4d6bff", "yeti"),
        ("boss_6_tempest", "#e8eef5", "#ffd15c", "#54b2ff", "griffon"),
        ("boss_7_elder_rot", "#4a332b", "#49b859", "#ff8f33", "treant"),
        ("boss_8_cinder_king", "#8c1d2e", "#ff5e2b", "#ffd84d", "king"),
    ]
    for name, c1, c2, acc, kind in bosses:
        c = Canvas(96, 48)
        for f in range(2):
            ox = f * 48
            cx, cy = ox + 24, 24
            if kind == "beetle":
                c.ellipse(cx, 27 + f, 16, 13, c1)
                c.ellipse(cx - 2, 22 + f, 12, 8, c2)
                c.rect(cx - 19, 21, 9, 8, "#264d2c")
                c.rect(cx - 22, 16 - f, 5, 6, acc)
                c.rect(cx - 16, 23, 3, 3, "#ff3b5c")
                for lx in (-12, -2, 8):
                    c.rect(cx + lx, 38 + (f if lx < 0 else 0), 5, 6, "#243d27")
            elif kind == "golem":
                c.ellipse(cx, 24 + f, 14, 15, c1)
                c.ellipse(cx, 22 + f, 10, 10, c2)
                c.rect(cx - 7, 17 + f, 5, 5, acc)
                c.rect(cx + 2, 17 + f, 5, 5, acc)
                c.rect(cx - 20, 16 - f, 7, 14, c1)
                c.rect(cx + 13, 16 + f, 7, 14, c1)
                c.rect(cx - 6, 30 + f, 12, 4, acc)
            elif kind == "serpent":
                c.ellipse(cx + 6, 31, 12, 8, c1)
                c.ellipse(cx - 4, 21 + f, 11, 12, c2)
                c.rect(cx - 17, 16 + f, 10, 9, c1)
                c.rect(cx - 15, 18 + f, 3, 3, "#fff4a3")
                c.rect(cx - 16, 23 + f, 6, 2, "#ffffff")
                c.rect(cx + 1, 10, 4, 8, acc)
                c.rect(cx + 12, 22 - f, 6, 12, acc)
            elif kind == "scarab":
                c.ellipse(cx, 25 + f, 15, 13, c1)
                c.ellipse(cx, 21 + f, 12, 8, c2)
                c.rect(cx - 5, 10 - f, 10, 7, acc)
                c.rect(cx - 20, 20 + f, 8, 5, c2)
                c.rect(cx + 12, 20 - f, 8, 5, c2)
                c.rect(cx - 6, 23 + f, 3, 3, "#191020")
                c.rect(cx + 3, 23 + f, 3, 3, "#191020")
            elif kind == "yeti":
                c.ellipse(cx, 27 + f, 15, 15, c2)
                c.ellipse(cx, 20 + f, 11, 10, "#ffffff")
                c.rect(cx - 6, 16 + f, 4, 4, acc)
                c.rect(cx + 2, 16 + f, 4, 4, acc)
                c.rect(cx - 10, 23 + f, 20, 4, c1)
                c.rect(cx - 20, 18 - f, 7, 16, c1)
                c.rect(cx + 13, 18 + f, 7, 16, c1)
                c.rect(cx - 11, 40, 8, 5, c1)
                c.rect(cx + 3, 40, 8, 5, c1)
            elif kind == "griffon":
                c.ellipse(cx, 25 + f, 13, 11, c1)
                c.rect(cx - 22, 10 - f * 4, 14, 14, c2)
                c.rect(cx + 8, 10 + f * 4, 14, 14, c2)
                c.rect(cx - 12, 16 + f, 8, 8, "#ffffff")
                c.rect(cx - 18, 19 + f, 6, 4, acc)
                c.rect(cx - 10, 18 + f, 3, 3, "#191020")
                c.rect(cx - 6, 35, 4, 7, acc)
                c.rect(cx + 3, 35, 4, 7, acc)
            elif kind == "treant":
                c.rect(cx - 11, 15, 22, 26, c1)
                c.ellipse(cx, 12 + f, 17, 10, c2)
                c.rect(cx - 8, 20, 5, 5, acc)
                c.rect(cx + 3, 20, 5, 5, acc)
                c.rect(cx - 6, 29, 12, 5, "#1f120d")
                c.rect(cx - 21, 19 - f, 11, 5, c1)
                c.rect(cx + 10, 19 + f, 11, 5, c1)
            elif kind == "king":
                # Final Boss: Cinder King wearing the Lost Crown!
                c.rect(cx - 15, 18, 30, 24, "#590f1d")  # royal cloak
                c.rect(cx - 11, 18 + f, 22, 20, c1)     # armor
                c.rect(cx - 9, 20 + f, 18, 5, c2)       # magma chest
                c.rect(cx - 8, 10 + f, 16, 10, "#3b232a")  # head
                c.rect(cx - 6, 13 + f, 4, 3, "#ffea4d") # glowing eye L
                c.rect(cx + 2, 13 + f, 4, 3, "#ffea4d") # glowing eye R
                # Golden Lost Crown on head
                draw_crown_pixel(c, ox + 15, 1 + f, scale=1)
                c.rect(cx - 19, 20 - f, 8, 12, c2)      # gauntlets
                c.rect(cx + 11, 20 + f, 8, 12, c2)
                c.rect(cx - 9, 38, 7, 6, acc)
                c.rect(cx + 2, 38, 7, 6, acc)
            add_outline(c, ox, 48, 48)
        c.save_png(os.path.join(ASSETS, "sprites", f"{name}.png"))


# ─────────────────────────────────────────────────────────────────────────────
# 5. Power-ups, Collectibles, Projectiles & Icons (16x16 PNGs)
# ─────────────────────────────────────────────────────────────────────────────
def generate_items():
    def save16(name, draw_fn):
        c = Canvas(16, 16)
        draw_fn(c)
        add_outline(c, 0, 16, 16)
        c.save_png(os.path.join(ASSETS, "sprites", f"{name}.png"))

    # 1. Big Form (Royal Growth Elixir)
    save16("pu_big", lambda c: (
        c.ellipse(8, 10, 5, 4, "#e63956"),
        c.rect(6, 3, 4, 4, "#f2d6b3"),
        c.rect(5, 2, 6, 2, "#ffd84d"),
        c.circle(6, 9, 1, "#ffffff"),
        c.circle(10, 11, 1, "#ff99ab"),
    ))
    # 2. Fire Power (Ember Blossom)
    save16("pu_fire", lambda c: (
        c.rect(7, 9, 2, 6, "#2ca849"),
        c.rect(4, 11, 3, 2, "#5ce37a"),
        c.rect(9, 11, 3, 2, "#5ce37a"),
        c.circle(8, 6, 4, "#ff5521"),
        c.circle(8, 6, 2, "#ffe14d"),
    ))
    # 3. Ice Power (Frost Crystal)
    save16("pu_ice", lambda c: (
        c.rect(7, 2, 2, 12, "#52d1ff"),
        c.rect(2, 7, 12, 2, "#52d1ff"),
        c.rect(4, 4, 8, 8, "#8be8ff"),
        c.rect(6, 6, 4, 4, "#ffffff"),
    ))
    # 4. Star Power (Sunstar Relic)
    save16("pu_star", lambda c: (
        c.rect(7, 2, 2, 12, "#ffd84d"),
        c.rect(2, 6, 12, 3, "#ffd84d"),
        c.rect(4, 4, 8, 7, "#ffae2b"),
        c.rect(6, 6, 4, 3, "#fff8b8"),
        c.px(6, 7, "#191020"), c.px(9, 7, "#191020"),
    ))
    # 5. Flight Power (Sky Plume)
    save16("pu_flight", lambda c: (
        c.line(3, 12, 12, 3, "#ffffff"),
        c.ellipse(9, 6, 4, 2, "#8ce0ff"),
        c.ellipse(7, 9, 4, 2, "#ffffff"),
        c.rect(2, 12, 3, 2, "#ffd84d"),
    ))
    # 6. Speed Boost (Gale Boots)
    save16("pu_speed", lambda c: (
        c.rect(5, 3, 5, 7, "#36b9ff"),
        c.rect(5, 9, 9, 4, "#2478d9"),
        c.rect(2, 5, 3, 2, "#fff4a3"),
        c.rect(1, 9, 3, 2, "#ffffff"),
        c.rect(5, 13, 9, 1, "#ffd84d"),
    ))
    # 7. Extra Life (Crown Heart)
    save16("pu_life", lambda c: (
        c.circle(5, 6, 3, "#2bd965"),
        c.circle(10, 6, 3, "#2bd965"),
        c.rect(3, 6, 10, 4, "#2bd965"),
        c.rect(5, 10, 6, 2, "#1eb852"),
        c.rect(7, 12, 2, 2, "#1eb852"),
        c.rect(4, 5, 2, 2, "#b5ffcb"),
    ))
    # 8. Shield Power (Aegis Orb)
    save16("pu_shield", lambda c: (
        c.circle(8, 8, 5, "#42c8ff"),
        c.circle(8, 8, 3, "#c4f2ff"),
        c.rect(7, 5, 2, 6, "#ffffff"),
        c.rect(5, 7, 6, 2, "#ffffff"),
    ))
    # 9. Super Jump (Spring Charm)
    save16("pu_jump", lambda c: (
        c.rect(4, 12, 8, 2, "#ffd84d"),
        c.rect(3, 9, 10, 2, "#ff9f2e"),
        c.rect(4, 6, 8, 2, "#ffd84d"),
        c.rect(5, 2, 6, 3, "#ff4d6d"),
        c.rect(7, 3, 2, 1, "#ffffff"),
    ))

    # Coin (4-frame spin 64x16)
    coin = Canvas(64, 16)
    widths = [5, 3, 1, 3]
    for f, rx in enumerate(widths):
        ox = f * 16
        coin.ellipse(ox + 8, 8, rx, 6, "#d98c14")
        if rx >= 2:
            coin.ellipse(ox + 8, 8, max(1, rx - 1), 5, "#ffd84d")
            coin.rect(ox + 7, 5, 1, 6, "#fff9c2")
        add_outline(coin, ox, 16, 16)
    coin.save_png(os.path.join(ASSETS, "sprites", "coin.png"))

    # Royal Gem (collectible 3 per level)
    save16("royal_gem", lambda c: (
        c.rect(6, 2, 4, 2, "#87f2ff"),
        c.rect(3, 4, 10, 4, "#24c6ff"),
        c.rect(4, 8, 8, 3, "#1488cc"),
        c.rect(6, 11, 4, 3, "#0d5c99"),
        c.rect(5, 4, 3, 2, "#ffffff"),
    ))

    # Crown Goal Relic (Lost Crown pickup in 8-8)
    cr = Canvas(20, 16)
    draw_crown_pixel(cr, 1, 2, scale=1)
    cr.save_png(os.path.join(ASSETS, "sprites", "lost_crown.png"))

    # Projectiles
    save16("proj_fire", lambda c: (
        c.circle(8, 8, 4, "#ff4a1c"),
        c.circle(8, 8, 2, "#ffe14d"),
        c.px(8, 8, "#ffffff"),
    ))
    save16("proj_ice", lambda c: (
        c.rect(3, 6, 10, 4, "#4ad5ff"),
        c.rect(6, 3, 4, 10, "#4ad5ff"),
        c.rect(6, 6, 4, 4, "#e8fbff"),
    ))
    save16("proj_enemy", lambda c: (
        c.circle(8, 8, 4, "#8a2be2"),
        c.circle(8, 8, 2, "#ff7ae0"),
        c.px(8, 8, "#ffffff"),
    ))


# ─────────────────────────────────────────────────────────────────────────────
# 6. 8 Unique World Tilesets (128x64 = 8x4 tiles of 16x16)
# Tile indices (col, row):
#  (0,0) solid_top    (1,0) solid_fill   (2,0) brick        (3,0) reward_q
#  (4,0) reward_used  (5,0) stone        (6,0) pipe_tl      (7,0) pipe_tr
#  (0,1) pipe_bl      (1,1) pipe_br      (2,1) hazard_spike (3,1) liquid_top
#  (4,1) liquid_fill  (5,1) platform_l   (6,1) platform_m   (7,1) platform_r
#  (0,2) bush_l       (1,2) bush_m       (2,2) bush_r       (3,2) decor_1
#  (4,2) decor_2      (5,2) secret_brick (6,2) castle_wall  (7,2) checkpoint_flag
# ─────────────────────────────────────────────────────────────────────────────
WORLD_PALETTES = {
    1: ("green_hills",   "#3da843", "#6de36d", "#c47136", "#8c4a1f", "#e08446", "#2eb85c", "#1b803d", "#33b5ff", "#7ee0ff"),
    2: ("caverns",       "#52607a", "#8899b8", "#3a4254", "#262b38", "#6f598f", "#3a7d8a", "#214f59", "#2c68c4", "#5ea3ff"),
    3: ("water_kingdom", "#2da39d", "#6de8db", "#216178", "#154052", "#358ca6", "#ff7597", "#c44569", "#1d91c7", "#7ce2ff"),
    4: ("desert",        "#e0a943", "#ffd97a", "#bf7e30", "#8a561e", "#e6b05c", "#c95b36", "#8f3b20", "#4da8c4", "#8ce4f2"),
    5: ("frozen",        "#c8e8ff", "#ffffff", "#5a8ec4", "#3c6794", "#8fc4f2", "#3596d9", "#1f6199", "#69d2ff", "#d4f6ff"),
    6: ("sky_kingdom",   "#f2f7ff", "#ffffff", "#799de0", "#4f6ca8", "#ffd466", "#f29d38", "#b86b1a", "#78c6ff", "#d6f0ff"),
    7: ("dark_forest",   "#326646", "#5da868", "#4d3847", "#2e202a", "#78495c", "#8f3e9c", "#5e2469", "#3c8c68", "#74d49f"),
    8: ("lava_fortress", "#47353d", "#755a66", "#5e252e", "#381219", "#944048", "#c4632b", "#7a3614", "#ff4f1f", "#ffbe3b"),
}


def draw_bevel_brick(c, ox, oy, base, hi, lo):
    c.rect(ox, oy, 16, 16, lo)
    c.rect(ox + 1, oy + 1, 6, 6, base)
    c.rect(ox + 1, oy + 1, 6, 1, hi)
    c.rect(ox + 8, oy + 1, 7, 6, base)
    c.rect(ox + 8, oy + 1, 7, 1, hi)
    c.rect(ox + 1, oy + 9, 3, 6, base)
    c.rect(ox + 5, oy + 9, 7, 6, base)
    c.rect(ox + 5, oy + 9, 7, 1, hi)
    c.rect(ox + 13, oy + 9, 2, 6, base)


def generate_tilesets():
    for wid, (slug, top_c, top_hi, ground_c, ground_lo, brick_c, pipe_c, pipe_lo, liq_c, liq_hi) in WORLD_PALETTES.items():
        c = Canvas(128, 64)
        # (0,0) solid_top
        c.rect(0, 0, 16, 16, ground_lo)
        c.rect(0, 5, 16, 11, ground_c)
        for dx, dy in [(2, 7), (10, 9), (6, 13), (13, 12)]:
            c.rect(dx, dy, 2, 2, ground_lo)
        c.rect(0, 0, 16, 5, top_c)
        c.rect(0, 0, 16, 2, top_hi)
        for x in range(1, 15, 4):
            c.rect(x, 5, 2, 2, top_c)

        # (1,0) solid_fill
        c.rect(16, 0, 16, 16, ground_c)
        c.rect(16, 0, 16, 1, shade_color(ground_c, 1.12))
        for dx, dy in [(19, 3), (26, 6), (21, 11), (28, 12)]:
            c.rect(dx, dy, 3, 2, ground_lo)

        # (2,0) brick
        draw_bevel_brick(c, 32, 0, brick_c, shade_color(brick_c, 1.3), shade_color(brick_c, 0.55))

        # (3,0) reward_q
        c.rect(48, 0, 16, 16, "#1f121f")
        c.rect(49, 1, 14, 14, "#f5a623")
        c.rect(50, 2, 12, 12, "#ffd84d")
        c.px(50, 2, "#1f121f"); c.px(61, 2, "#1f121f")
        c.px(50, 13, "#1f121f"); c.px(61, 13, "#1f121f")
        # '?' mark
        q_art = [
            "XXXX",
            "X..X",
            "..XX",
            "..X.",
            "....",
            "..X.",
        ]
        for y, row in enumerate(q_art):
            for x, ch in enumerate(row):
                if ch == "X":
                    c.rect(54 + x, 4 + y + (1 if y == 5 else 0), 1, 1, "#6b3200")
                    c.rect(55 + x, 5 + y + (1 if y == 5 else 0), 1, 1, "#fff8d6")
        for y, row in enumerate(q_art):
            for x, ch in enumerate(row):
                if ch == "X":
                    c.px(54 + x, 4 + y, "#5c2b00")

        # (4,0) reward_used
        c.rect(64, 0, 16, 16, "#1f121f")
        c.rect(65, 1, 14, 14, "#7a5b42")
        c.rect(66, 2, 12, 12, "#9c785c")
        for rx, ry in [(67, 3), (76, 3), (67, 12), (76, 12)]:
            c.px(rx, ry, "#473222")

        # (5,0) stone
        c.rect(80, 0, 16, 16, "#1e1a26")
        c.rect(81, 1, 14, 14, shade_color(ground_c, 0.9))
        c.rect(82, 2, 12, 12, shade_color(brick_c, 0.95))
        c.rect(83, 3, 10, 2, shade_color(brick_c, 1.3))

        # (6,0)-(7,0) pipe_tl, pipe_tr
        c.rect(96, 0, 32, 16, "#16201a")
        c.rect(97, 1, 30, 14, pipe_c)
        c.rect(99, 1, 6, 14, shade_color(pipe_c, 1.4))
        c.rect(118, 1, 8, 14, pipe_lo)
        c.rect(97, 1, 30, 2, shade_color(pipe_c, 1.5))

        # (0,1)-(1,1) pipe_bl, pipe_br
        c.rect(0, 16, 32, 16, "#16201a")
        c.rect(2, 16, 28, 16, pipe_c)
        c.rect(4, 16, 5, 16, shade_color(pipe_c, 1.4))
        c.rect(22, 16, 7, 16, pipe_lo)

        # (2,1) hazard_spike
        for sx in (0, 8):
            c.rect(32 + sx + 3, 18, 2, 14, "#cfd8e3")
            c.rect(32 + sx + 2, 22, 4, 10, "#e6edf5")
            c.rect(32 + sx + 1, 26, 6, 6, "#8a99ad")
            c.rect(32 + sx, 30, 8, 2, "#38414d")

        # (3,1) liquid_top
        for x in range(16):
            wave_y = int(2 + 1.5 * math.sin(x * 0.7))
            c.rect(48 + x, 16 + wave_y, 1, 16 - wave_y, liq_c)
            c.rect(48 + x, 16 + wave_y, 1, 2, liq_hi)

        # (4,1) liquid_fill
        c.rect(64, 16, 16, 16, liq_c)
        for dx, dy in [(66, 19), (74, 24), (70, 28)]:
            c.rect(dx, dy, 3, 1, liq_hi)

        # (5,1)-(7,1) moving platform (L, M, R)
        c.rect(80, 16, 48, 8, "#1e1624")
        c.rect(81, 17, 46, 6, "#d49a3a")
        c.rect(81, 17, 46, 2, "#ffe082")
        for rx in (84, 102, 120):
            c.rect(rx, 19, 2, 2, "#6b3f10")

        # (0,2)-(2,2) bush (decorative foreground)
        c.ellipse(24, 42, 20, 8, top_c)
        c.ellipse(24, 40, 14, 6, top_hi)
        c.rect(0, 44, 48, 4, shade_color(top_c, 0.8))

        # (3,2) decor_1 (flower / crystal / coral)
        c.rect(54, 38, 4, 10, pipe_c)
        c.circle(56, 36, 4, top_hi)
        c.circle(56, 36, 2, "#ffd84d")

        # (4,2) decor_2 (crate / sign)
        c.rect(65, 33, 14, 14, "#1e1624")
        c.rect(66, 34, 12, 12, brick_c)
        c.line(66, 34, 77, 45, ground_lo)
        c.line(77, 34, 66, 45, ground_lo)

        # (5,2) secret_brick
        draw_bevel_brick(c, 80, 32, shade_color(brick_c, 1.05), shade_color(brick_c, 1.35), shade_color(brick_c, 0.6))
        c.px(88, 36, "#fff8b0")

        # (6,2) castle_wall
        draw_bevel_brick(c, 96, 32, "#646d7a", "#8e99ab", "#383e47")

        # (7,2) checkpoint_flag
        c.rect(118, 32, 2, 16, "#e6edf5")
        c.rect(119, 33, 7, 6, "#ffd84d")

        c.save_png(os.path.join(ASSETS, "tiles", f"tiles_w{wid}_{slug}.png"))


# ─────────────────────────────────────────────────────────────────────────────
# 7. 8 Unique Multi-Layer Parallax Backgrounds (480x270)
# ─────────────────────────────────────────────────────────────────────────────
def generate_backgrounds():
    bg_defs = [
        (1, "green_hills",   "#4aa3ff", "#9ce0ff", "#5bc467", "#369447", "#ffffff", "hills"),
        (2, "caverns",       "#121329", "#282e54", "#323a63", "#1e2340", "#59c4ff", "caves"),
        (3, "water_kingdom", "#0c5a8a", "#2ab4cc", "#197599", "#0f4e6e", "#a8f7ff", "coral"),
        (4, "desert",        "#eb8644", "#ffe187", "#e0a952", "#bd7e32", "#fff6d6", "pyramids"),
        (5, "frozen",        "#5aa4de", "#d4f2ff", "#9cd3f5", "#6aa8d9", "#ffffff", "peaks"),
        (6, "sky_kingdom",   "#388cf2", "#b3e5ff", "#e8f6ff", "#b8e0ff", "#ffffff", "clouds"),
        (7, "dark_forest",   "#1f1b38", "#3d5e59", "#264d3b", "#183326", "#9effb5", "trees"),
        (8, "lava_fortress", "#290c16", "#8c2620", "#4f1c24", "#2e0d12", "#ff772e", "volcano"),
    ]
    W, H = 480, 270
    rng = random.Random(2026)
    for wid, slug, sky_top, sky_bot, h1, h2, acc, theme in bg_defs:
        c = Canvas(W, H)
        for y in range(H):
            t = y / H
            c.rect(0, y, W, 1, lerp_color(sky_top, sky_bot, t))

        # Sun / Moon / Stars / Ambient glow
        if theme in ("caves", "trees", "volcano"):
            for _ in range(42):
                sx = rng.randrange(0, W)
                sy = rng.randrange(0, 150)
                c.rect(sx, sy, 2, 2, acc if rng.random() > 0.35 else "#ffffff")
        if theme in ("hills", "pyramids", "clouds", "peaks"):
            c.circle(390, 56, 20, "#fff5b8")
            c.circle(390, 56, 15, "#ffffff")

        # Clouds or hanging crystals / bubbles
        if theme in ("hills", "clouds", "peaks", "pyramids"):
            for cx, cy, s in [(60, 46, 12), (170, 36, 15), (290, 62, 11), (430, 88, 13)]:
                c.ellipse(cx, cy, s, s // 2, acc)
                c.ellipse(cx - s // 2, cy + 3, s // 2 + 2, s // 3, acc)
                c.ellipse(cx + s // 2, cy + 3, s // 2 + 2, s // 3, acc)
        elif theme == "coral":
            for bx, by, br in [(40, 60, 4), (110, 120, 6), (220, 50, 5), (340, 100, 4), (420, 40, 6)]:
                c.circle(bx, by, br, (190, 248, 255, 80))
                c.px(bx - 1, by - 1, "#ffffff")
        elif theme == "caves":
            for sx in range(0, W, 28):
                sh = 16 + (sx * 13) % 34
                c.rect(sx, 0, 10, sh, h1)
                c.rect(sx + 3, sh, 4, 8, h2)

        # Far horizon layer
        for x in range(W):
            if theme == "pyramids":
                p = abs((x % 160) - 80)
                top = 135 + int(p * 0.9)
            elif theme in ("peaks", "volcano"):
                p = abs((x % 120) - 60)
                top = 120 + int(p * 1.1)
            elif theme == "trees":
                top = 148 + int(16 * math.sin(x * 0.06))
            else:
                top = 165 + int(22 * math.sin(x * 0.022 + wid))
            c.rect(x, top, 1, H - top, h1)

        # Near silhouette layer
        for x in range(W):
            if theme == "clouds":
                top = 212 + int(14 * math.sin(x * 0.05))
            elif theme == "trees":
                top = 186 + int(26 * abs(math.sin(x * 0.08)))
            elif theme == "volcano":
                top = 200 + int(16 * math.sin(x * 0.04))
            else:
                top = 198 + int(18 * math.cos(x * 0.03 + wid * 2))
            c.rect(x, top, 1, H - top, h2)

        # Accent glints along horizon
        if theme == "volcano":
            for lx in range(0, W, 64):
                c.ellipse(lx + 30, 250, 24, 6, "#ff5e21")
                c.ellipse(lx + 30, 250, 12, 3, "#ffd84d")
        elif theme == "caves":
            for cx in range(24, W, 56):
                c.rect(cx, 198 + (cx % 12), 4, 14, acc)
                c.rect(cx + 1, 195 + (cx % 12), 2, 4, "#ffffff")

        c.save_png(os.path.join(ASSETS, "backgrounds", f"bg_w{wid}_{slug}.png"))


# ─────────────────────────────────────────────────────────────────────────────
# 8. Original Chiptune Music & Retro SFX (pure Python WAV synth)
# ─────────────────────────────────────────────────────────────────────────────
SR = 22050


def write_wav(path, samples):
    ensure_dir(os.path.dirname(path))
    data = bytearray()
    for s in samples:
        v = max(-1.0, min(1.0, s))
        data.extend(struct.pack("<h", int(v * 30000)))
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(bytes(data))


def note_freq(midi):
    if midi <= 0:
        return 0.0
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def osc(wave_type, phase):
    p = phase % 1.0
    if wave_type == "square":
        return 0.6 if p < 0.5 else -0.6
    if wave_type == "pulse25":
        return 0.65 if p < 0.25 else -0.45
    if wave_type == "tri":
        return 4.0 * abs(p - 0.5) - 1.0
    if wave_type == "saw":
        return 2.0 * p - 1.0
    if wave_type == "noise":
        return random.uniform(-0.7, 0.7)
    return math.sin(2.0 * math.pi * p)


def synth_melody_track(path, bpm, lead_seq, bass_seq, lead_wave="square", bass_wave="tri", vol=0.22):
    step_s = 60.0 / bpm / 2.0  # eighth notes
    total_steps = max(len(lead_seq), len(bass_seq))
    n = int(total_steps * step_s * SR)
    out = [0.0] * n
    lp = 0.0
    bp = 0.0
    for i in range(n):
        t = i / SR
        st = int(t / step_s)
        lt = (t - st * step_s) / step_s
        lm = lead_seq[st % len(lead_seq)]
        bm = bass_seq[st % len(bass_seq)]
        lf = note_freq(lm)
        bf = note_freq(bm)
        env_l = min(1.0, lt * 12.0) * max(0.2, 1.0 - lt * 0.55) if lf > 0 else 0.0
        env_b = min(1.0, lt * 18.0) * max(0.25, 1.0 - lt * 0.4) if bf > 0 else 0.0
        lp += lf / SR
        bp += bf / SR
        s = (osc(lead_wave, lp) * env_l * 0.6 + osc(bass_wave, bp) * env_b * 0.5)
        # Subtle percussive tick on even beats
        if st % 4 == 0 and lt < 0.12:
            s += osc("noise", t * 1000) * (1.0 - lt / 0.12) * 0.18
        elif st % 2 == 1 and lt < 0.06:
            s += osc("noise", t * 2000) * (1.0 - lt / 0.06) * 0.09
        out[i] = s * vol
    write_wav(path, out)


def generate_audio():
    # Original chiptune tracks for menu, all 8 worlds, boss & victory!
    tracks = [
        ("music_menu", 128,
         [64, 67, 72, 71, 69, 67, 64, 0, 62, 65, 69, 72, 71, 67, 64, 67,
          64, 67, 72, 74, 76, 74, 72, 69, 67, 64, 62, 65, 67, 71, 72, 0],
         [48, 0, 48, 55, 45, 0, 45, 52, 43, 0, 43, 50, 48, 0, 55, 0], "pulse25"),
        ("music_w1", 142,
         [67, 67, 0, 69, 71, 0, 74, 71, 72, 0, 71, 69, 67, 0, 64, 0,
          67, 71, 74, 0, 76, 74, 71, 69, 67, 69, 71, 67, 64, 0, 62, 0],
         [43, 47, 50, 47, 48, 52, 55, 52, 45, 48, 52, 48, 50, 47, 43, 0], "square"),
        ("music_w2", 112,
         [57, 0, 60, 64, 63, 0, 60, 57, 55, 0, 58, 62, 60, 0, 57, 0,
          64, 63, 60, 57, 55, 57, 60, 0, 52, 55, 59, 62, 60, 59, 57, 0],
         [45, 0, 45, 0, 40, 0, 40, 0, 43, 0, 43, 0, 41, 0, 40, 0], "pulse25"),
        ("music_w3", 104,
         [64, 67, 71, 74, 72, 71, 67, 64, 62, 65, 69, 72, 71, 67, 64, 0,
          67, 71, 76, 74, 72, 69, 67, 64, 60, 64, 67, 71, 69, 67, 64, 0],
         [48, 52, 55, 52, 45, 48, 52, 48, 41, 45, 48, 45, 43, 47, 50, 47], "tri"),
        ("music_w4", 132,
         [62, 63, 66, 69, 66, 63, 62, 0, 67, 66, 63, 62, 63, 62, 58, 0,
          62, 66, 69, 70, 69, 66, 63, 62, 57, 58, 62, 63, 62, 0, 58, 0],
         [50, 50, 57, 50, 51, 51, 58, 51, 50, 50, 57, 50, 45, 45, 50, 0], "pulse25"),
        ("music_w5", 124,
         [72, 0, 71, 69, 67, 72, 76, 0, 74, 72, 69, 67, 69, 67, 64, 0,
          72, 74, 76, 79, 76, 74, 72, 69, 67, 69, 71, 74, 72, 0, 67, 0],
         [48, 55, 60, 55, 45, 52, 57, 52, 41, 48, 53, 48, 43, 50, 55, 50], "square"),
        ("music_w6", 138,
         [74, 76, 79, 78, 76, 74, 71, 0, 72, 74, 76, 79, 81, 79, 76, 0,
          79, 78, 76, 74, 71, 74, 76, 0, 69, 71, 74, 76, 74, 0, 71, 0],
         [50, 57, 62, 57, 48, 55, 60, 55, 43, 50, 55, 50, 45, 52, 57, 52], "pulse25"),
        ("music_w7", 118,
         [60, 63, 67, 66, 63, 60, 58, 0, 56, 60, 63, 67, 65, 63, 60, 0,
          63, 67, 70, 67, 65, 63, 60, 58, 55, 58, 62, 63, 60, 0, 56, 0],
         [48, 48, 55, 48, 44, 44, 51, 44, 43, 43, 50, 43, 46, 46, 53, 0], "square"),
        ("music_w8", 150,
         [57, 57, 64, 62, 60, 57, 56, 0, 57, 60, 64, 65, 64, 62, 60, 56,
          64, 64, 69, 67, 65, 64, 62, 0, 60, 62, 64, 65, 64, 60, 57, 0],
         [45, 45, 52, 45, 44, 44, 51, 44, 45, 45, 52, 45, 40, 40, 47, 40], "saw"),
        ("music_boss", 162,
         [55, 55, 62, 61, 60, 55, 58, 0, 55, 58, 62, 63, 62, 60, 58, 55,
          62, 65, 67, 65, 63, 62, 60, 58, 60, 62, 63, 65, 67, 62, 58, 55],
         [43, 43, 50, 43, 46, 46, 53, 46, 43, 43, 50, 43, 41, 41, 48, 41], "saw"),
        ("music_victory", 148,
         [67, 71, 74, 79, 79, 0, 76, 79, 81, 0, 79, 76, 74, 71, 72, 0,
          74, 76, 79, 81, 83, 81, 79, 74, 79, 0, 79, 0, 79, 0, 0, 0],
         [43, 47, 50, 55, 48, 52, 55, 60, 50, 54, 57, 62, 55, 50, 43, 0], "pulse25"),
    ]
    for name, bpm, lead, bass, lw in tracks:
        synth_melody_track(os.path.join(ASSETS, "audio", "music", f"{name}.wav"), bpm, lead, bass, lw)

    # Helper for SFX
    def sfx(name, dur, fn):
        n = int(dur * SR)
        out = [fn(i / SR, i / max(1, n - 1)) * 0.45 for i in range(n)]
        write_wav(os.path.join(ASSETS, "audio", "sfx", f"{name}.wav"), out)

    sfx("jump", 0.14, lambda t, u: osc("square", t * (260 + 520 * u)) * (1.0 - u))
    sfx("super_jump", 0.24, lambda t, u: osc("pulse25", t * (300 + 820 * u)) * (1.0 - u * 0.85))
    sfx("coin", 0.18, lambda t, u: osc("pulse25", t * (988 if u < 0.35 else 1319)) * (1.0 - u * 0.65))
    sfx("gem", 0.36, lambda t, u: osc("pulse25", t * [659, 784, 988, 1319][min(3, int(u * 4))]) * (1.0 - u * 0.4))
    sfx("brick_break", 0.18, lambda t, u: osc("noise", t * 900) * (1.0 - u) * 0.8 + osc("tri", t * (160 - 100 * u)) * (1.0 - u))
    sfx("block_bump", 0.10, lambda t, u: osc("square", t * (190 - 100 * u)) * (1.0 - u))
    sfx("powerup_spawn", 0.26, lambda t, u: osc("tri", t * (400 + 500 * u)) * (1.0 - u * 0.5))
    sfx("powerup_get", 0.40, lambda t, u: osc("pulse25", t * [523, 659, 784, 1046, 1319][min(4, int(u * 5))]) * (1.0 - u * 0.35))
    sfx("fireball", 0.12, lambda t, u: osc("noise", t * 700) * (1.0 - u) * 0.5 + osc("saw", t * (620 - 380 * u)) * (1.0 - u))
    sfx("ice_shard", 0.15, lambda t, u: osc("tri", t * (1400 - 400 * u)) * (1.0 - u) * 0.8)
    sfx("stomp", 0.13, lambda t, u: osc("square", t * (280 - 200 * u)) * (1.0 - u))
    sfx("hurt", 0.25, lambda t, u: osc("saw", t * (260 - 150 * u + 40 * math.sin(u * 40))) * (1.0 - u))
    sfx("transform", 0.35, lambda t, u: osc("pulse25", t * (350 + 450 * math.sin(u * 12) + 300 * u)) * (1.0 - u * 0.5))
    sfx("checkpoint", 0.32, lambda t, u: osc("square", t * [587, 740, 880, 1175][min(3, int(u * 4))]) * (1.0 - u * 0.4))
    sfx("stage_clear", 0.65, lambda t, u: osc("pulse25", t * [523, 659, 784, 1046, 988, 1046][min(5, int(u * 6))]) * (1.0 - u * 0.25))
    sfx("boss_roar", 0.45, lambda t, u: (osc("saw", t * (120 - 50 * u)) + osc("noise", t * 200) * 0.5) * (1.0 - u * 0.6))
    sfx("defeat", 0.55, lambda t, u: osc("square", t * [392, 349, 311, 261, 196][min(4, int(u * 5))]) * (1.0 - u * 0.3))
    sfx("click", 0.06, lambda t, u: osc("square", t * 880) * (1.0 - u))
    sfx("shield_break", 0.20, lambda t, u: osc("noise", t * 1400) * (1.0 - u) * 0.6 + osc("tri", t * (900 - 650 * u)) * (1.0 - u))
    sfx("extra_life", 0.45, lambda t, u: osc("pulse25", t * [659, 880, 1046, 1319, 1568][min(4, int(u * 5))]) * (1.0 - u * 0.35))
    sfx("bomb_boom", 0.35, lambda t, u: osc("noise", t * 500) * (1.0 - u) * 0.9 + osc("tri", t * (110 - 70 * u)) * (1.0 - u))


def main():
    print("Generating original PIXEL KINGDOM assets...")
    generate_icons()
    generate_characters()
    generate_enemies()
    generate_bosses()
    generate_items()
    generate_tilesets()
    generate_backgrounds()
    generate_audio()
    print("All assets generated successfully in:", ASSETS)


if __name__ == "__main__":
    main()
