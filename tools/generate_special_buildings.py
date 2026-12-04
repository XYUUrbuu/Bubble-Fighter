"""Generate 6 map-exclusive, theme-matched cozy storybook special functional buildings
(64x64 RGBA in-game sprites + 48x48 RGBA UI badges), 4x supersampled (256x256 -> Lanczos):

1. Garden Arena (花园竞技场)       -> Spring Pad (暖阳弹跳蘑菇台): spring_pad_01..03.png + ui_icon_spring.png
2. Rose Corridor (蔷薇回廊)        -> Rose Petal Cannon (蔷薇花瓣炮台): turret_idle/fire.png + ui_icon_turret.png
3. Terraced Nursery (阶梯花圃)     -> Celadon Windmill Gazebo (青瓷清风风车亭): windmill_base/vanes.png + ui_icon_windmill.png
4. Starleaf Plaza (星叶广场)       -> Starleaf Mana Shrine (星叶灵光充能塔): charge_shrine_ready/cooldown.png + ui_icon_shrine.png
5. New Year Fair (新春庙会)        -> Fortune Lucky Gong (福运金锣鼓楼): fortune_gong_ready/ring/cooldown.png + ui_icon_gong.png
6. Christmas Town (圣诞雪镇)       -> Snow Crystal Frost Spire (寒霜雪晶冰塔): frost_totem_ready/cooldown.png + ui_icon_frost.png
"""

from __future__ import annotations

import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GIMMICK_DIR = os.path.join(ROOT, "art", "gimmicks")
UI_DIR = os.path.join(ROOT, "art", "ui")
TILE_DIR = os.path.join(ROOT, "art", "tiles")


def new_canvas(sz: int = 256) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img, "RGBA")


def add_soft_glow(base: Image.Image, cx: float, cy: float, radius: float, color: tuple[int, int, int], alpha: int) -> Image.Image:
    glow = Image.new("RGBA", base.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow, "RGBA")
    gd.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=(color[0], color[1], color[2], alpha))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=radius * 0.36))
    return Image.alpha_composite(glow, base)


def draw_leaf(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    angle_deg: float,
    rx: float,
    ry: float,
    fill=(164, 214, 122, 255),
    vein=(114, 166, 84, 255),
    ink=(96, 70, 56, 255),
) -> None:
    rad = math.radians(angle_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    pts = []
    for i in range(16):
        t = (i / 16.0) * math.tau
        px = math.cos(t) * rx
        py = math.sin(t) * ry
        pts.append((cx + px * ca - py * sa, cy + px * sa + py * ca))
    draw.polygon(pts, fill=fill)
    draw.line(pts + [pts[0]], fill=ink, width=4, joint="curve")
    draw.line((cx - rx * 0.60 * ca, cy - rx * 0.60 * sa, cx + rx * 0.60 * ca, cy + rx * 0.60 * sa), fill=vein, width=3)


def draw_flower(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    r: float,
    petal=(252, 182, 186, 255),
    center=(255, 232, 140, 255),
    ink=(96, 70, 56, 255),
    petals: int = 5,
) -> None:
    for i in range(petals):
        ang = i * (math.tau / petals) - math.pi * 0.5
        px = cx + math.cos(ang) * r * 0.65
        py = cy + math.sin(ang) * r * 0.65
        draw.ellipse((px - r * 0.56, py - r * 0.56, px + r * 0.56, py + r * 0.56), fill=petal, outline=ink, width=3)
    draw.ellipse((cx - r * 0.42, cy - r * 0.42, cx + r * 0.42, cy + r * 0.42), fill=center, outline=ink, width=2)


def draw_star(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    r_out: float,
    r_in: float,
    fill: tuple[int, int, int, int],
    outline=None,
    pts_n: int = 4,
) -> None:
    pts = []
    for i in range(pts_n * 2):
        ang = i * (math.pi / pts_n) - math.pi * 0.5
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    draw.polygon(pts, fill=fill)
    if outline is not None:
        draw.line(pts + [pts[0]], fill=outline, width=3, joint="curve")


# ==============================================================================
# 1. GARDEN ARENA: Spring Pad (暖阳弹跳蘑菇台) - Soft meadow ivory + coral mushroom
# ==============================================================================
def draw_garden_spring_pad(frame: int) -> Image.Image:
    img, draw = new_canvas(256)
    ink = (104, 76, 60, 255)
    ink_soft = (128, 96, 78, 255)
    stone_hi = (255, 249, 236, 255)
    stone_mid = (244, 230, 206, 255)
    stone_lo = (218, 198, 168, 255)
    gold_hi = (255, 240, 158, 255)
    gold_mid = (244, 196, 86, 255)

    cx = 128.0
    if frame == 0:
        cap_y, cap_rx, cap_ry, coil_gap, stem_h = 112.0, 86.0, 56.0, 18.0, 28.0
    elif frame == 1:
        cap_y, cap_rx, cap_ry, coil_gap, stem_h = 128.0, 94.0, 48.0, 10.0, 16.0
    else:
        cap_y, cap_rx, cap_ry, coil_gap, stem_h = 86.0, 76.0, 62.0, 30.0, 46.0

    draw.ellipse((24, 168, 232, 236), fill=(86, 68, 52, 52))
    draw.ellipse((24, 154, 232, 230), fill=stone_lo, outline=ink, width=6)
    draw.ellipse((28, 144, 228, 218), fill=stone_mid, outline=ink, width=5)
    draw.ellipse((42, 152, 214, 204), fill=stone_hi, outline=ink_soft, width=3)

    draw_leaf(draw, 44, 198, -28, 20, 10, ink=ink)
    draw_leaf(draw, 212, 198, 28, 20, 10, ink=ink)
    draw_flower(draw, 54, 210, 10, (255, 251, 242, 255), (255, 216, 108, 255), ink)
    draw_flower(draw, 202, 210, 10, (255, 212, 216, 255), (255, 216, 108, 255), ink)

    draw.ellipse((74, 160, 182, 196), fill=(134, 102, 78, 255), outline=ink, width=5)
    base_y = 182.0
    coil_turns = 3 if frame == 2 else 2
    for t in range(coil_turns):
        cy_coil = base_y - (t + 0.6) * (coil_gap * 0.85)
        w_coil = 44.0 - t * 2.0
        draw.ellipse((cx - w_coil, cy_coil - 13, cx + w_coil, cy_coil + 13), outline=ink, width=13)
        draw.ellipse((cx - w_coil, cy_coil - 13, cx + w_coil, cy_coil + 13), outline=gold_mid, width=8)
        draw.arc((cx - w_coil, cy_coil - 13, cx + w_coil, cy_coil + 13), 195, 345, fill=gold_hi, width=4)

    stem_top = cap_y + cap_ry * 0.45
    stem_bot = min(base_y - 4.0, stem_top + stem_h)
    draw.rounded_rectangle((cx - 25, stem_top, cx + 25, stem_bot), radius=12, fill=stone_hi, outline=ink, width=5)

    draw.ellipse((cx - cap_rx * 0.94, cap_y + cap_ry * 0.10, cx + cap_rx * 0.94, cap_y + cap_ry * 1.02), fill=(250, 230, 190, 255), outline=ink, width=6)
    draw.ellipse((cx - cap_rx, cap_y - cap_ry * 0.95, cx + cap_rx, cap_y + cap_ry * 0.80), fill=(234, 108, 98, 255), outline=ink, width=7)
    draw.ellipse((cx - cap_rx * 0.90, cap_y - cap_ry * 0.88, cx + cap_rx * 0.86, cap_y + cap_ry * 0.56), fill=(250, 134, 118, 255))
    draw.ellipse((cx - cap_rx * 0.62, cap_y - cap_ry * 0.78, cx + cap_rx * 0.42, cap_y - cap_ry * 0.08), fill=(255, 178, 156, 255))

    for sx, sy, srx, sry in [(-0.56, -0.18, 17, 13), (0.56, -0.16, 17, 13), (-0.28, -0.58, 14, 10), (0.30, -0.56, 14, 10)]:
        px, py = cx + sx * cap_rx, cap_y + sy * cap_ry
        draw.ellipse((px - srx, py - sry, px + srx, py + sry), fill=stone_hi, outline=ink_soft, width=3)

    badge_y = cap_y - cap_ry * 0.10
    draw.ellipse((cx - 28, badge_y - 22, cx + 28, badge_y + 22), fill=gold_mid, outline=ink, width=5)
    draw.ellipse((cx - 22, badge_y - 17, cx + 22, badge_y + 15), fill=gold_hi)
    arr1 = [(cx - 13, badge_y + 4), (cx, badge_y - 9), (cx + 13, badge_y + 4)]
    draw.line(arr1, fill=ink, width=7, joint="curve")
    draw.line(arr1, fill=(255, 252, 242, 255), width=3, joint="curve")
    arr2 = [(cx - 10, badge_y + 13), (cx, badge_y + 2), (cx + 10, badge_y + 13)]
    draw.line(arr2, fill=ink, width=6, joint="curve")
    draw.line(arr2, fill=(255, 252, 242, 255), width=2, joint="curve")

    if frame == 2:
        draw_star(draw, 44, 52, 16, 6, gold_hi, ink)
        draw_star(draw, 214, 48, 15, 6, gold_hi, ink)
        img = add_soft_glow(img, cx, cap_y, 76, (255, 224, 130), 95)
    elif frame == 1:
        img = add_soft_glow(img, cx, 165, 66, (255, 206, 108), 80)
    return img


# ==============================================================================
# 2. ROSE CORRIDOR: Rose Petal Cannon (蔷薇花瓣炮台) - Blush porcelain & rose-gold!
# ==============================================================================
def draw_rose_cannon(firing: bool, ui_badge: bool = False) -> Image.Image:
    img, draw = new_canvas(256)
    ink = (122, 82, 92, 255)
    ink_soft = (150, 108, 118, 255)
    porc_hi = (255, 246, 246, 255)
    porc_mid = (248, 226, 230, 255)
    porc_lo = (226, 194, 202, 255)
    rgold_hi = (255, 234, 196, 255)
    rgold_mid = (240, 188, 138, 255)
    rgold_lo = (206, 146, 104, 255)
    rose_mid = (244, 138, 162, 255)
    rose_hi = (255, 192, 206, 255)
    leaf_c = (168, 206, 148, 255)
    leaf_v = (120, 162, 108, 255)
    cx, cy = 128.0, 128.0

    if not ui_badge:
        draw.ellipse((28, 36, 228, 236), fill=(116, 82, 92, 48))
        draw.ellipse((28, 28, 228, 228), fill=porc_lo, outline=ink, width=6)
        draw.ellipse((36, 36, 220, 220), fill=porc_mid, outline=ink, width=4)
        draw.ellipse((54, 54, 202, 202), fill=porc_hi, outline=ink_soft, width=3)
        # Pearl & gold rim beads matching Rose Corridor's pearl garlands!
        for i in range(8):
            ang = i * (math.tau / 8.0) + math.pi / 8.0
            rx, ry = cx + math.cos(ang) * 82, cy + math.sin(ang) * 82
            col = (255, 250, 246, 255) if i % 2 == 0 else rgold_hi
            draw.ellipse((rx - 8, ry - 8, rx + 8, ry + 8), fill=col, outline=ink, width=3)
        # Soft sage rose leaves + tiny pink rosebuds framing the turntable
        draw_leaf(draw, 44, 54, -135, 18, 9, leaf_c, leaf_v, ink)
        draw_leaf(draw, 44, 202, 135, 18, 9, leaf_c, leaf_v, ink)
        draw_flower(draw, 50, 74, 11, rose_hi, (255, 232, 148, 255), ink)
        draw_flower(draw, 50, 182, 11, rose_hi, (255, 232, 148, 255), ink)

        recoil = -12.0 if firing else 0.0
        # Dusty-rose velvet carriage rails
        draw.rounded_rectangle((62 + recoil, 68, 142 + recoil, 92), radius=10, fill=(214, 146, 160, 255), outline=ink, width=5)
        draw.rounded_rectangle((62 + recoil, 164, 142 + recoil, 188), radius=10, fill=(214, 146, 160, 255), outline=ink, width=5)
        draw.rounded_rectangle((68 + recoil, 73, 134 + recoil, 81), radius=5, fill=rose_hi)
        draw.rounded_rectangle((68 + recoil, 169, 134 + recoil, 177), radius=5, fill=rose_hi)

        # Rose-gold champagne cannon barrel pointing RIGHT
        bx0 = 70.0 + recoil
        bx1 = 204.0 + recoil
        draw.ellipse((bx0 - 22, 84, bx0 + 36, 172), fill=rgold_lo, outline=ink, width=6)
        bpts = [(bx0 + 6, 86), (bx1 - 12, 96), (bx1 - 12, 160), (bx0 + 6, 170)]
        draw.polygon(bpts, fill=rgold_mid)
        # Blush rose decorative satin sash band
        draw.polygon([(bx0 + 50, 90), (bx0 + 88, 93), (bx0 + 88, 163), (bx0 + 50, 166)], fill=rose_mid)
        draw.polygon([(bx0 + 50, 96), (bx0 + 88, 98), (bx0 + 88, 118), (bx0 + 50, 118)], fill=rose_hi)
        # Soft champagne specular
        draw.polygon([(bx0 + 8, 94), (bx1 - 16, 102), (bx1 - 16, 120), (bx0 + 8, 116)], fill=(255, 246, 224, 215))
        draw.polygon([(bx0 + 8, 148), (bx1 - 16, 144), (bx1 - 16, 159), (bx0 + 8, 168)], fill=(186, 126, 94, 175))
        draw.line(bpts + [bpts[0]], fill=ink, width=6, joint="curve")

        # Flared champagne-gold floral muzzle collar
        draw.rounded_rectangle((bx1 - 24, 86, bx1 + 8, 170), radius=11, fill=rgold_mid, outline=ink, width=6)
        draw.rounded_rectangle((bx1 - 17, 94, bx1 - 2, 124), radius=5, fill=rgold_hi)
        draw.ellipse((bx1 - 4, 98, bx1 + 12, 158), fill=(104, 62, 74, 255), outline=ink, width=4)

        # Rose-quartz blossom jewel button on breech
        gem_col = (255, 238, 156, 255) if firing else (252, 126, 156, 255)
        draw.ellipse((bx0 + 4, 108, bx0 + 42, 148), fill=gem_col, outline=ink, width=5)
        draw.ellipse((bx0 + 11, 114, bx0 + 25, 128), fill=(255, 248, 246, 235))

        if firing:
            mx, my = bx1 + 18, 128.0
            draw_star(draw, mx, my, 40, 17, (255, 134, 168, 245), ink)
            draw_star(draw, mx - 2, my, 26, 11, (255, 226, 132, 255), None)
            draw.ellipse((mx - 13, my - 13, mx + 13, my + 13), fill=(255, 252, 244, 255))
            img = add_soft_glow(img, mx, my, 56, (255, 168, 198), 140)
        return img

    # UI Icon: adorable 3/4 blush rose-gold petal cannon!
    draw.ellipse((26, 164, 230, 232), fill=porc_mid, outline=ink, width=7)
    draw.ellipse((42, 170, 214, 216), fill=porc_hi, outline=ink_soft, width=4)
    barrel_layer, bd = new_canvas(256)
    bd.ellipse((54, 84, 124, 174), fill=rgold_lo, outline=ink, width=7)
    bpts = [(86, 86), (196, 94), (196, 164), (86, 172)]
    bd.polygon(bpts, fill=rgold_mid)
    bd.polygon([(124, 89), (160, 92), (160, 166), (124, 169)], fill=rose_mid)
    bd.polygon([(90, 96), (192, 102), (192, 122), (90, 118)], fill=rgold_hi)
    bd.line(bpts + [bpts[0]], fill=ink, width=7, joint="curve")
    bd.rounded_rectangle((184, 84, 218, 174), radius=12, fill=rgold_mid, outline=ink, width=7)
    bd.ellipse((202, 96, 224, 162), fill=(104, 62, 74, 255), outline=ink, width=5)
    barrel_rot = barrel_layer.rotate(26, resample=Image.Resampling.BICUBIC, center=(128, 134))
    img = Image.alpha_composite(img, barrel_rot)
    draw = ImageDraw.Draw(img, "RGBA")
    draw.ellipse((68, 138, 152, 222), fill=rose_mid, outline=ink, width=7)
    draw.ellipse((84, 154, 136, 206), fill=rose_hi, outline=ink, width=5)
    draw.ellipse((100, 170, 120, 190), fill=rgold_hi, outline=ink, width=4)
    draw_star(draw, 212, 72, 26, 10, (255, 228, 148, 255), ink)
    draw_flower(draw, 54, 194, 16, rose_hi, (255, 234, 148, 255), ink)
    return img


# ==============================================================================
# 3. TERRACED NURSERY: Celadon Windmill Gazebo (青瓷清风风车亭)
# ==============================================================================
def draw_nursery_windmill_base() -> Image.Image:
    """Soft celadon-mint & ivory garden stone base for the rotating windmill vanes."""
    img, draw = new_canvas(256)
    ink = (76, 104, 96, 255)
    ink_soft = (104, 136, 126, 255)
    cel_hi = (232, 252, 244, 255)
    cel_mid = (188, 234, 218, 255)
    cel_lo = (146, 202, 186, 255)
    sky_hi = (206, 238, 255, 255)
    cream = (255, 250, 238, 255)

    draw.ellipse((28, 36, 228, 236), fill=(72, 104, 94, 48))
    # Octagonal soft celadon stone platform
    draw.ellipse((30, 30, 226, 226), fill=cel_lo, outline=ink, width=6)
    draw.ellipse((40, 40, 216, 216), fill=cel_mid, outline=ink, width=4)
    draw.ellipse((58, 58, 198, 198), fill=cream, outline=ink_soft, width=3)
    # Concentric breeze ring groove
    draw.ellipse((74, 74, 182, 182), fill=cel_hi, outline=ink_soft, width=3)
    # 4 corner mint leaves & pale sky-blue blossoms
    for ang in (45, 135, 225, 315):
        rad = math.radians(ang)
        lx, ly = 128 + math.cos(rad) * 86, 128 + math.sin(rad) * 86
        draw_leaf(draw, lx, ly, ang + 90, 17, 9, (172, 226, 168, 255), (118, 174, 120, 255), ink)
    for ang in (0, 90, 180, 270):
        rad = math.radians(ang)
        fx, fy = 128 + math.cos(rad) * 80, 128 + math.sin(rad) * 80
        draw_flower(draw, fx, fy, 11, sky_hi, (255, 236, 148, 255), ink)
    # Center ivory wooden spindle collar
    draw.ellipse((104, 104, 152, 152), fill=(242, 220, 182, 255), outline=ink, width=5)
    return img


def draw_nursery_windmill_vanes() -> Image.Image:
    """4-blade soft mint-and-sky pinwheel windmill rotor (rotates smoothly in Board!)."""
    img, draw = new_canvas(256)
    ink = (76, 104, 96, 255)
    cx, cy = 128.0, 128.0
    blade_colors = [
        ((186, 240, 220, 255), (226, 252, 242, 255)),  # Mint
        ((194, 230, 255, 255), (232, 246, 255, 255)),  # Sky blue
        ((186, 240, 220, 255), (226, 252, 242, 255)),
        ((194, 230, 255, 255), (232, 246, 255, 255)),
    ]
    for i in range(4):
        ang = i * (math.pi * 0.5)
        ca, sa = math.cos(ang), math.sin(ang)
        pa, pb = -sa, ca  # perpendicular
        # Wooden spar arm
        x1, y1 = cx + ca * 102, cy + sa * 102
        draw.line((cx, cy, x1, y1), fill=ink, width=10)
        draw.line((cx, cy, x1, y1), fill=(236, 206, 160, 255), width=5)
        # Curved puffy storybook cloth sail attached to one side of the spar!
        c_main, c_hi = blade_colors[i]
        sail_pts = [
            (cx + ca * 24 + pa * 4, cy + sa * 24 + pb * 4),
            (cx + ca * 98 + pa * 4, cy + sa * 98 + pb * 4),
            (cx + ca * 94 + pa * 44, cy + sa * 94 + pb * 44),
            (cx + ca * 56 + pa * 50, cy + sa * 56 + pb * 50),
            (cx + ca * 26 + pa * 32, cy + sa * 26 + pb * 32),
        ]
        draw.polygon(sail_pts, fill=c_main)
        # Inner cream-pastel highlight stripe on sail
        hl_pts = [
            (cx + ca * 34 + pa * 10, cy + sa * 34 + pb * 10),
            (cx + ca * 88 + pa * 10, cy + sa * 88 + pb * 10),
            (cx + ca * 84 + pa * 26, cy + sa * 84 + pb * 26),
            (cx + ca * 36 + pa * 22, cy + sa * 36 + pb * 22),
        ]
        draw.polygon(hl_pts, fill=c_hi)
        # Sail lattice rib line
        draw.line(
            (cx + ca * 62 + pa * 4, cy + sa * 62 + pb * 4, cx + ca * 60 + pa * 48, cy + sa * 60 + pb * 48),
            fill=(116, 154, 146, 165),
            width=3,
        )
        draw.line(sail_pts + [sail_pts[0]], fill=ink, width=5, joint="curve")

    # Warm golden flower pinwheel hub in center
    draw.ellipse((cx - 24, cy - 24, cx + 24, cy + 24), fill=(246, 204, 108, 255), outline=ink, width=6)
    draw.ellipse((cx - 15, cy - 15, cx + 15, cy + 15), fill=(255, 242, 178, 255), outline=ink, width=3)
    draw.ellipse((cx - 6, cy - 6, cx + 6, cy + 6), fill=(255, 254, 240, 255))
    return img


# ==============================================================================
# 4. STARLEAF PLAZA: Starleaf Mana Shrine (星叶灵光充能塔) - Lilac-gold moonstone!
# ==============================================================================
def draw_starleaf_shrine(ready: bool) -> Image.Image:
    img, draw = new_canvas(256)
    ink = (96, 84, 124, 255)
    ink_soft = (126, 114, 156, 255)
    stone_hi = (250, 246, 255, 255)
    stone_mid = (232, 224, 248, 255)
    stone_lo = (198, 188, 228, 255)
    gold_hi = (255, 242, 164, 255)
    gold_mid = (246, 204, 104, 255)
    cx = 128.0

    draw.ellipse((32, 174, 224, 236), fill=(88, 82, 120, 52))
    draw.ellipse((32, 164, 224, 228), fill=stone_lo, outline=ink, width=6)
    draw.ellipse((38, 154, 218, 214), fill=stone_mid, outline=ink, width=5)
    draw.ellipse((54, 160, 202, 202), fill=stone_hi, outline=ink_soft, width=3)

    col_pts = [(74, 186), (86, 126), (170, 126), (182, 186)]
    draw.polygon(col_pts, fill=stone_mid)
    draw.polygon([(92, 182), (98, 134), (158, 134), (164, 182)], fill=stone_hi)
    draw.line(col_pts + [col_pts[0]], fill=ink, width=6, joint="curve")

    draw.ellipse((68, 112, 188, 146), fill=stone_lo, outline=ink, width=5)
    draw.ellipse((74, 108, 182, 138), fill=stone_hi, outline=ink, width=4)
    bowl_fill = (164, 240, 252, 255) if ready else (172, 176, 198, 255)
    draw.ellipse((88, 116, 168, 134), fill=bowl_fill, outline=ink_soft, width=3)

    # Golden star rune on pedestal front
    rune_col = gold_mid if ready else (166, 164, 188, 255)
    draw_star(draw, cx, 160, 18, 8, rune_col, ink, pts_n=5)

    # Pastel lilac star-leaves & blossoms matching Starleaf Plaza bonsai!
    l_fill = (212, 194, 252, 255)
    l_vein = (166, 148, 218, 255)
    draw_leaf(draw, 64, 178, -42, 18, 9, l_fill, l_vein, ink)
    draw_leaf(draw, 192, 178, 42, 18, 9, l_fill, l_vein, ink)
    draw_flower(draw, 68, 196, 10, (232, 220, 255, 255), gold_hi, ink)
    draw_flower(draw, 188, 196, 10, (206, 238, 255, 255), gold_hi, ink)

    cry_cy = 68.0 if ready else 86.0
    cry_top, cry_bot, cry_w = cry_cy - 54.0, cry_cy + 44.0, (40.0 if ready else 34.0)
    if ready:
        draw.ellipse((cx - 56, cry_cy - 44, cx + 56, cry_cy + 44), outline=(255, 232, 138, 190), width=5)

    outer_pts = [
        (cx, cry_top), (cx + cry_w, cry_cy - 6), (cx + cry_w * 0.72, cry_cy + 24),
        (cx, cry_bot), (cx - cry_w * 0.72, cry_cy + 24), (cx - cry_w, cry_cy - 6),
    ]
    if ready:
        c_left, c_mid, c_right, c_bot = (170, 236, 255, 255), (242, 248, 255, 255), (144, 176, 246, 255), (126, 138, 224, 255)
    else:
        c_left, c_mid, c_right, c_bot = (176, 180, 202, 235), (206, 210, 226, 235), (140, 144, 170, 235), (118, 122, 148, 235)

    draw.polygon([(cx, cry_top), (cx - cry_w, cry_cy - 6), (cx - cry_w * 0.25, cry_cy + 4)], fill=c_left)
    draw.polygon([(cx, cry_top), (cx + cry_w, cry_cy - 6), (cx + cry_w * 0.25, cry_cy + 4)], fill=c_right)
    draw.polygon([(cx, cry_top), (cx + cry_w * 0.25, cry_cy + 4), (cx - cry_w * 0.25, cry_cy + 4)], fill=c_mid)
    draw.polygon([(cx - cry_w, cry_cy - 6), (cx - cry_w * 0.72, cry_cy + 24), (cx, cry_bot), (cx - cry_w * 0.25, cry_cy + 4)], fill=c_left)
    draw.polygon([(cx + cry_w, cry_cy - 6), (cx + cry_w * 0.72, cry_cy + 24), (cx, cry_bot), (cx + cry_w * 0.25, cry_cy + 4)], fill=c_bot)
    draw.polygon([(cx - cry_w * 0.25, cry_cy + 4), (cx + cry_w * 0.25, cry_cy + 4), (cx, cry_bot)], fill=c_right)
    draw.polygon([(cx - 4, cry_top + 12), (cx - 18, cry_cy - 4), (cx - 6, cry_cy + 2)], fill=(255, 255, 255, 220 if ready else 90))
    draw.line(outer_pts + [outer_pts[0]], fill=ink, width=6, joint="curve")
    draw.line([(cx, cry_top), (cx - cry_w * 0.25, cry_cy + 4), (cx, cry_bot)], fill=ink_soft, width=3)
    draw.line([(cx, cry_top), (cx + cry_w * 0.25, cry_cy + 4), (cx, cry_bot)], fill=ink_soft, width=3)

    if ready:
        draw_star(draw, 54, 46, 17, 7, gold_hi, ink, pts_n=5)
        draw_star(draw, 202, 54, 15, 6, (255, 252, 232, 255), ink_soft, pts_n=4)
        draw_star(draw, 194, 102, 11, 4, gold_hi, ink_soft, pts_n=4)
        img = add_soft_glow(img, cx, cry_cy, 72, (164, 224, 255), 130)
        img = add_soft_glow(img, cx, cry_cy - 6, 46, (255, 236, 154), 95)
    return img


# ==============================================================================
# 5. NEW YEAR FAIR: Fortune Lucky Gong (福运金锣鼓楼) - Vermilion-gold arch & gong!
# ==============================================================================
def draw_newyear_gong(state: str) -> Image.Image:
    """state in ('ready', 'ring', 'cooldown')."""
    img, draw = new_canvas(256)
    ink = (118, 66, 54, 255)
    ink_soft = (146, 88, 72, 255)
    red_hi = (252, 134, 112, 255)
    red_mid = (232, 88, 74, 255)
    red_lo = (190, 62, 54, 255)
    gold_hi = (255, 242, 160, 255)
    gold_mid = (246, 196, 80, 255)
    gold_lo = (206, 146, 46, 255)
    cream = (255, 244, 222, 255)
    cx = 128.0

    # Soft shadow + stepped warm ivory stone base
    draw.ellipse((26, 184, 230, 238), fill=(116, 70, 56, 52))
    draw.rounded_rectangle((36, 194, 220, 226), radius=14, fill=(238, 214, 180, 255), outline=ink, width=6)
    draw.rounded_rectangle((46, 186, 210, 212), radius=11, fill=cream, outline=ink, width=5)

    # Twin vermilion lacquered wooden pillars
    draw.rounded_rectangle((56, 76, 78, 202), radius=8, fill=red_mid, outline=ink, width=6)
    draw.rounded_rectangle((178, 76, 200, 202), radius=8, fill=red_mid, outline=ink, width=6)
    draw.rectangle((61, 84, 67, 194), fill=red_hi)
    draw.rectangle((183, 84, 189, 194), fill=red_hi)

    # Curved festive tiled pavilion crossbar roof!
    roof_pts = [
        (24, 72), (56, 44), (128, 34), (200, 44), (232, 72),
        (216, 86), (192, 78), (64, 78), (40, 86),
    ]
    draw.polygon(roof_pts, fill=red_mid)
    # Warm curved roof ridge highlight & golden finial orb
    draw.polygon([(46, 62), (128, 42), (210, 62), (196, 72), (60, 72)], fill=red_hi)
    draw.line(roof_pts + [roof_pts[0]], fill=ink, width=6, joint="curve")
    # Roof golden trim line & top pearl finial
    draw.line((44, 76, 212, 76), fill=gold_mid, width=6)
    draw.ellipse((cx - 14, 22, cx + 14, 48), fill=gold_mid, outline=ink, width=5)
    draw.ellipse((cx - 7, 27, cx + 3, 37), fill=gold_hi)

    # Twin hanging red silk lucky tassels on eaves
    for tx in (44, 212):
        draw.line((tx, 84, tx, 114), fill=gold_mid, width=5)
        draw.ellipse((tx - 8, 92, tx + 8, 106), fill=gold_mid, outline=ink, width=3)
        draw.polygon([(tx - 10, 134), (tx, 104), (tx + 10, 134)], fill=red_mid, outline=ink)

    # Suspended cords holding the golden gong!
    draw.line((96, 78, 104, 108), fill=gold_mid, width=6)
    draw.line((160, 78, 152, 108), fill=gold_mid, width=6)

    # Hammered Lucky Golden Gong disc!
    gong_cy = 144.0
    gong_r = 46.0 if state != "ring" else 50.0
    if state == "cooldown":
        g_out, g_mid, g_boss, g_hi = (164, 146, 130, 255), (188, 172, 154, 255), (150, 134, 118, 255), (214, 202, 186, 200)
    else:
        g_out, g_mid, g_boss, g_hi = gold_lo, gold_mid, (255, 220, 102, 255), gold_hi

    if state == "ring":
        # Golden acoustic shockwave rings!
        draw.ellipse((cx - 76, gong_cy - 76, cx + 76, gong_cy + 76), outline=(255, 224, 112, 220), width=6)
        draw.ellipse((cx - 62, gong_cy - 62, cx + 62, gong_cy + 62), outline=(255, 138, 102, 200), width=5)

    draw.ellipse((cx - gong_r, gong_cy - gong_r, cx + gong_r, gong_cy + gong_r), fill=g_out, outline=ink, width=6)
    draw.ellipse((cx - gong_r * 0.84, gong_cy - gong_r * 0.84, cx + gong_r * 0.84, gong_cy + gong_r * 0.84), fill=g_mid, outline=ink_soft, width=3)
    # Raised center boss + crescent specular
    br = gong_r * 0.44
    draw.ellipse((cx - br, gong_cy - br, cx + br, gong_cy + br), fill=g_boss, outline=ink, width=4)
    draw.ellipse((cx - br * 0.58, gong_cy - br * 0.62, cx + br * 0.14, gong_cy - br * 0.04), fill=g_hi)

    # Cute pink plum blossoms framing bottom pillars
    draw_flower(draw, 54, 198, 12, (255, 204, 214, 255), gold_hi, ink)
    draw_flower(draw, 202, 198, 12, (255, 204, 214, 255), gold_hi, ink)

    if state == "ready":
        draw_star(draw, 84, 104, 12, 5, gold_hi, ink_soft)
        draw_star(draw, 174, 110, 11, 4, gold_hi, ink_soft)
        img = add_soft_glow(img, cx, gong_cy, 62, (255, 216, 112), 95)
    elif state == "ring":
        draw_star(draw, 54, 116, 17, 7, gold_hi, ink)
        draw_star(draw, 202, 116, 17, 7, gold_hi, ink)
        img = add_soft_glow(img, cx, gong_cy, 82, (255, 192, 92), 145)
    return img


# ==============================================================================
# 6. CHRISTMAS TOWN: Snow Crystal Frost Spire (寒霜雪晶冰塔)
# ==============================================================================
def draw_christmas_frost_totem(ready: bool) -> Image.Image:
    img, draw = new_canvas(256)
    ink = (76, 94, 114, 255)
    ink_soft = (106, 126, 148, 255)
    snow_hi = (255, 255, 255, 255)
    snow_mid = (232, 244, 255, 255)
    snow_lo = (198, 222, 246, 255)
    pine_mid = (138, 192, 166, 255)
    pine_vein = (96, 148, 124, 255)
    berry = (238, 108, 114, 255)
    cx = 128.0

    # Soft winter snowdrift pedestal
    draw.ellipse((28, 174, 228, 236), fill=(76, 98, 122, 52))
    draw.ellipse((28, 162, 228, 228), fill=snow_lo, outline=ink, width=6)
    draw.ellipse((36, 152, 220, 214), fill=snow_mid, outline=ink, width=5)
    draw.ellipse((54, 158, 202, 200), fill=snow_hi, outline=ink_soft, width=3)

    # Cozy frosted wood & snow stone lantern base
    draw.rounded_rectangle((78, 124, 178, 190), radius=18, fill=(196, 156, 128, 255), outline=ink, width=6)
    draw.rounded_rectangle((90, 134, 166, 182), radius=12, fill=(224, 188, 156, 255))
    # Fluffy snow cap ledge around mid-lantern
    for px, py, rx, ry in ((90, 128, 24, 14), (128, 124, 34, 16), (166, 128, 24, 14)):
        draw.ellipse((px - rx, py - ry, px + rx, py + ry), fill=snow_hi, outline=ink, width=5)
    for px, py, rx, ry in ((92, 127, 20, 11), (128, 124, 30, 12), (164, 127, 20, 11)):
        draw.ellipse((px - rx, py - ry, px + rx, py + ry), fill=snow_hi)

    # Festive holly leaves & bright berry cluster on front!
    draw_leaf(draw, 98, 164, -26, 24, 12, pine_mid, pine_vein, ink)
    draw_leaf(draw, 158, 164, 26, 24, 12, pine_mid, pine_vein, ink)
    for bx, by in ((119, 162), (137, 162), (128, 152)):
        draw.ellipse((bx - 9, by - 9, bx + 9, by + 9), fill=berry, outline=ink, width=3)
        draw.ellipse((bx - 4, by - 5, bx, by - 1), fill=(255, 232, 232, 220))

    # Floating glowing 6-pointed Glacier Snowflake Crystal Spire!
    scy = 66.0 if ready else 82.0
    sr = 46.0 if ready else 36.0
    if ready:
        c_core, c_edge, c_hi = (162, 234, 255, 255), (104, 196, 244, 255), (242, 252, 255, 255)
        draw.ellipse((cx - 56, scy - 48, cx + 56, scy + 48), outline=(172, 236, 255, 195), width=5)
    else:
        c_core, c_edge, c_hi = (176, 192, 210, 235), (136, 152, 174, 235), (212, 224, 238, 180)

    # 6 crystalline snowflake prongs
    for i in range(6):
        ang = i * (math.tau / 6.0) - math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        pa, pb = -sa, ca
        tip = (cx + ca * sr, scy + sa * sr)
        left_p = (cx + ca * (sr * 0.44) + pa * (sr * 0.24), scy + sa * (sr * 0.44) + pb * (sr * 0.24))
        right_p = (cx + ca * (sr * 0.44) - pa * (sr * 0.24), scy + sa * (sr * 0.44) - pb * (sr * 0.24))
        draw.polygon([(cx, scy), left_p, tip, right_p], fill=c_edge if i % 2 else c_core)
        draw.line([(cx, scy), left_p, tip, right_p, (cx, scy)], fill=ink, width=4, joint="curve")
    # Center glowing ice hexagon gem
    hex_pts = [(cx + math.cos(i * math.tau / 6.0) * (sr * 0.36), scy + math.sin(i * math.tau / 6.0) * (sr * 0.36)) for i in range(6)]
    draw.polygon(hex_pts, fill=c_hi)
    draw.line(hex_pts + [hex_pts[0]], fill=ink, width=4, joint="curve")

    if ready:
        draw_star(draw, 54, 48, 15, 6, (255, 252, 240, 255), ink_soft)
        draw_star(draw, 204, 54, 14, 5, (192, 242, 255, 255), ink_soft)
        img = add_soft_glow(img, cx, scy, 70, (148, 226, 255), 140)
    return img


def save_resized(img: Image.Image, path: str, size: int, trim_for_icon: bool = False) -> Image.Image:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    src = img
    if trim_for_icon:
        bbox = src.getbbox()
        if bbox:
            cropped = src.crop(bbox)
            side = max(cropped.width, cropped.height)
            pad = max(8, int(side * 0.06))
            sq = Image.new("RGBA", (side + pad * 2, side + pad * 2), (0, 0, 0, 0))
            sq.alpha_composite(cropped, ((sq.width - cropped.width) // 2, (sq.height - cropped.height) // 2))
            src = sq
    out = src.resize((size, size), Image.Resampling.LANCZOS)
    out.save(path, "PNG")
    print(f"Saved {os.path.relpath(path, ROOT)} ({size}x{size})")
    return out


def main() -> None:
    # 1. Garden Arena -> Spring Pad
    sp1 = draw_garden_spring_pad(0)
    sp2 = draw_garden_spring_pad(1)
    sp3 = draw_garden_spring_pad(2)
    save_resized(sp1, os.path.join(GIMMICK_DIR, "spring_pad_01.png"), 64)
    save_resized(sp2, os.path.join(GIMMICK_DIR, "spring_pad_02.png"), 64)
    save_resized(sp3, os.path.join(GIMMICK_DIR, "spring_pad_03.png"), 64)
    save_resized(sp1, os.path.join(UI_DIR, "ui_icon_spring.png"), 48, trim_for_icon=True)

    # 2. Rose Corridor -> Rose Petal Cannon
    t_idle = draw_rose_cannon(False, ui_badge=False)
    t_fire = draw_rose_cannon(True, ui_badge=False)
    t_ui = draw_rose_cannon(False, ui_badge=True)
    save_resized(t_idle, os.path.join(GIMMICK_DIR, "turret_idle.png"), 64)
    save_resized(t_fire, os.path.join(GIMMICK_DIR, "turret_fire.png"), 64)
    save_resized(t_ui, os.path.join(UI_DIR, "ui_icon_turret.png"), 48, trim_for_icon=True)

    # 3. Terraced Nursery -> Celadon Windmill Gazebo
    wm_base = draw_nursery_windmill_base()
    wm_vanes = draw_nursery_windmill_vanes()
    wm_combo = Image.alpha_composite(wm_base, wm_vanes.rotate(22, resample=Image.Resampling.BICUBIC))
    save_resized(wm_base, os.path.join(GIMMICK_DIR, "windmill_base.png"), 64)
    save_resized(wm_vanes, os.path.join(GIMMICK_DIR, "windmill_vanes.png"), 64)
    save_resized(wm_combo, os.path.join(UI_DIR, "ui_icon_windmill.png"), 48, trim_for_icon=True)

    # 4. Starleaf Plaza -> Starleaf Mana Shrine
    sh_ready = draw_starleaf_shrine(True)
    sh_cd = draw_starleaf_shrine(False)
    save_resized(sh_ready, os.path.join(GIMMICK_DIR, "charge_shrine_ready.png"), 64)
    save_resized(sh_cd, os.path.join(GIMMICK_DIR, "charge_shrine_cooldown.png"), 64)
    save_resized(sh_ready, os.path.join(UI_DIR, "ui_icon_shrine.png"), 48, trim_for_icon=True)

    # 5. New Year Fair -> Fortune Lucky Gong
    g_ready = draw_newyear_gong("ready")
    g_ring = draw_newyear_gong("ring")
    g_cd = draw_newyear_gong("cooldown")
    save_resized(g_ready, os.path.join(GIMMICK_DIR, "fortune_gong_ready.png"), 64)
    save_resized(g_ring, os.path.join(GIMMICK_DIR, "fortune_gong_ring.png"), 64)
    save_resized(g_cd, os.path.join(GIMMICK_DIR, "fortune_gong_cooldown.png"), 64)
    save_resized(g_ready, os.path.join(UI_DIR, "ui_icon_gong.png"), 48, trim_for_icon=True)

    # 6. Christmas Town -> Snow Crystal Frost Spire
    f_ready = draw_christmas_frost_totem(True)
    f_cd = draw_christmas_frost_totem(False)
    save_resized(f_ready, os.path.join(GIMMICK_DIR, "frost_totem_ready.png"), 64)
    save_resized(f_cd, os.path.join(GIMMICK_DIR, "frost_totem_cooldown.png"), 64)
    save_resized(f_ready, os.path.join(UI_DIR, "ui_icon_frost.png"), 48, trim_for_icon=True)

    # Build 6-Map Theme Harmony QA Sheet: each map's [border, crate, NEW BUILDING, UI icon] on its REAL tinted floor!
    grass = Image.open(os.path.join(TILE_DIR, "tile_grass_01.png")).convert("RGBA").resize((96, 96), Image.Resampling.LANCZOS)
    stone = Image.open(os.path.join(TILE_DIR, "tile_stone_01.png")).convert("RGBA").resize((96, 96), Image.Resampling.LANCZOS)

    def tint(im: Image.Image, mul: tuple[float, float, float]) -> Image.Image:
        arr = np.array(im, dtype=np.float32)
        for c in range(3):
            arr[:, :, c] = np.clip(arr[:, :, c] * mul[c], 0, 255)
        return Image.fromarray(arr.astype(np.uint8), "RGBA")

    rows = [
        ("garden", "wall_border.png", "crate_intact.png", sp1, sp3, "ui_icon_spring.png", "grass", (1.0, 1.0, 0.97)),
        ("rose", "wall_border_rose.png", "crate_rose.png", t_idle, t_fire, "ui_icon_turret.png", "stone", (1.0, 0.955, 0.955)),
        ("nursery", "wall_border_nursery.png", "crate_nursery.png", wm_combo, wm_vanes, "ui_icon_windmill.png", "stone", (0.985, 0.995, 0.955)),
        ("starleaf", "wall_border_starleaf.png", "crate_starleaf.png", sh_ready, sh_cd, "ui_icon_shrine.png", "grass", (0.975, 0.990, 0.985)),
        ("newyear", "wall_border_newyear.png", "crate_newyear.png", g_ready, g_ring, "ui_icon_gong.png", "stone", (1.0, 0.955, 0.905)),
        ("christmas", "wall_border_christmas.png", "crate_christmas.png", f_ready, f_cd, "ui_icon_frost.png", "stone", (0.935, 0.968, 1.0)),
    ]
    cell = 96
    qa = Image.new("RGBA", (5 * cell * 2 + 24, 3 * cell), (248, 245, 236, 255))
    for i, (tid, b_f, c_f, b_main, b_alt, ui_f, fset, ftint) in enumerate(rows):
        bx = (i % 2) * (5 * cell + 24)
        by = (i // 2) * cell
        bg = tint(grass if fset == "grass" else stone, ftint)
        items = [
            Image.open(os.path.join(TILE_DIR, b_f)).convert("RGBA").resize((cell, cell), Image.Resampling.LANCZOS),
            Image.open(os.path.join(TILE_DIR, c_f)).convert("RGBA").resize((cell, cell), Image.Resampling.LANCZOS),
            b_main.resize((cell, cell), Image.Resampling.LANCZOS),
            b_alt.resize((cell, cell), Image.Resampling.LANCZOS),
            Image.open(os.path.join(UI_DIR, ui_f)).convert("RGBA").resize((68, 68), Image.Resampling.LANCZOS),
        ]
        for ci, sp in enumerate(items):
            qa.alpha_composite(bg, (bx + ci * cell, by))
            ox = bx + ci * cell + (cell - sp.width) // 2
            oy = by + (cell - sp.height) // 2
            qa.alpha_composite(sp, (ox, oy))
    qa_path = os.path.join(ROOT, "_tmp_6buildings_qa.png")
    qa.save(qa_path, "PNG")
    print(f"Saved QA sheet: {qa_path}")


if __name__ == "__main__":
    main()
