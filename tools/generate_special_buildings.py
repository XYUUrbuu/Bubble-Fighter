"""Generate cozy storybook sprites & UI icons for 3 new special interactive buildings:
1. Spring Pad (弹跳蘑菇台): spring_pad_01..03.png (64x64) + ui_icon_spring.png (48x48)
2. Charge Shrine (灵光充能塔): charge_shrine_ready/cooldown.png (64x64) + ui_icon_shrine.png (48x48)
3. Garden Firework Turret (花园烟花炮台): turret_idle/fire.png (64x64) + ui_icon_turret.png (48x48)

Rendered at 4x supersampling with warm ivory masonry, dark cocoa storybook ink (#50382C),
soft cel-shading, and crisp Lanczos downsampling to match existing art/gimmicks/*.png.
"""

from __future__ import annotations

import math
import os
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GIMMICK_DIR = os.path.join(ROOT, "art", "gimmicks")
UI_DIR = os.path.join(ROOT, "art", "ui")

INK = (80, 56, 44, 255)          # Cozy cocoa storybook ink
INK_SOFT = (102, 74, 58, 255)
STONE_LIGHT = (255, 248, 232, 255)
STONE_MID = (242, 227, 200, 255)
STONE_SHADE = (212, 190, 158, 255)
GOLD_LIGHT = (255, 236, 146, 255)
GOLD_MID = (242, 190, 74, 255)
GOLD_DARK = (188, 126, 38, 255)
LEAF_LIGHT = (158, 208, 108, 255)
LEAF_DARK = (108, 158, 76, 255)
BLOSSOM = (248, 156, 152, 255)
BLOSSOM_HI = (255, 214, 204, 255)


def new_canvas(sz: int = 256) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img, "RGBA")


def draw_leaf(draw: ImageDraw.ImageDraw, cx: float, cy: float, angle_deg: float, rx: float, ry: float) -> None:
    rad = math.radians(angle_deg)
    cos_a, sin_a = math.cos(rad), math.sin(rad)
    pts = []
    for i in range(16):
        t = (i / 16.0) * math.tau
        px = math.cos(t) * rx
        py = math.sin(t) * ry
        pts.append((cx + px * cos_a - py * sin_a, cy + px * sin_a + py * cos_a))
    draw.polygon(pts, fill=LEAF_LIGHT, outline=INK)
    # Center vein
    x0, y0 = cx - rx * 0.65 * cos_a, cy - rx * 0.65 * sin_a
    x1, y1 = cx + rx * 0.65 * cos_a, cy + rx * 0.65 * sin_a
    draw.line((x0, y0, x1, y1), fill=LEAF_DARK, width=3)


def draw_flower(draw: ImageDraw.ImageDraw, cx: float, cy: float, r: float) -> None:
    for i in range(5):
        ang = i * (math.tau / 5.0) - math.pi * 0.5
        px = cx + math.cos(ang) * r * 0.68
        py = cy + math.sin(ang) * r * 0.68
        draw.ellipse((px - r * 0.58, py - r * 0.58, px + r * 0.58, py + r * 0.58), fill=BLOSSOM, outline=INK, width=3)
    draw.ellipse((cx - r * 0.44, cy - r * 0.44, cx + r * 0.44, cy + r * 0.44), fill=GOLD_LIGHT, outline=INK, width=2)


def draw_star(draw: ImageDraw.ImageDraw, cx: float, cy: float, r_out: float, r_in: float, fill: tuple[int, int, int, int], outline=None) -> None:
    pts = []
    for i in range(8):
        ang = i * (math.pi / 4.0) - math.pi * 0.5
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    draw.polygon(pts, fill=fill, outline=outline)


def add_soft_glow(base: Image.Image, cx: float, cy: float, radius: float, color: tuple[int, int, int], alpha: int) -> Image.Image:
    glow = Image.new("RGBA", base.size, (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow, "RGBA")
    gd.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=(color[0], color[1], color[2], alpha))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=radius * 0.35))
    return Image.alpha_composite(glow, base)


def draw_spring_pad(frame: int) -> Image.Image:
    """frame 0 = idle, 1 = compressed/charged, 2 = sprung/extended."""
    img, draw = new_canvas(256)
    cx = 128.0
    if frame == 0:
        cap_y = 112.0
        cap_rx, cap_ry = 86.0, 56.0
        coil_gap = 18.0
        stem_h = 28.0
    elif frame == 1:
        cap_y = 128.0
        cap_rx, cap_ry = 94.0, 48.0
        coil_gap = 10.0
        stem_h = 16.0
    else:
        cap_y = 86.0
        cap_rx, cap_ry = 76.0, 62.0
        coil_gap = 30.0
        stem_h = 46.0

    # 1. Soft ground shadow
    draw.ellipse((24, 166, 232, 238), fill=(72, 52, 38, 62))

    # 2. Carved ivory stone ring pedestal
    draw.ellipse((24, 152, 232, 232), fill=STONE_SHADE, outline=INK, width=7)
    draw.ellipse((28, 142, 228, 220), fill=STONE_MID, outline=INK, width=6)
    draw.ellipse((42, 150, 214, 206), fill=STONE_LIGHT, outline=INK_SOFT, width=4)
    # Stone mortar notch lines
    for deg in (25, 90, 155):
        rad = math.radians(deg)
        x0 = cx + math.cos(rad) * 86
        y0 = 182 + math.sin(rad) * 32
        x1 = cx + math.cos(rad) * 100
        y1 = 188 + math.sin(rad) * 38
        draw.line((x0, y0, x1, y1), fill=INK_SOFT, width=4)

    # Cozy leaves on stone base
    draw_leaf(draw, 44, 198, -28, 20, 10)
    draw_leaf(draw, 212, 198, 28, 20, 10)
    draw_flower(draw, 54, 210, 10)
    draw_flower(draw, 202, 210, 10)

    # 3. Inner recess + Golden brass spring coils
    draw.ellipse((74, 160, 182, 196), fill=(116, 86, 62, 255), outline=INK, width=5)
    base_y = 182.0
    coil_turns = 3 if frame == 2 else 2
    for t in range(coil_turns):
        cy_coil = base_y - (t + 0.6) * (coil_gap * 0.85)
        w_coil = 44.0 - t * 2.0
        draw.ellipse((cx - w_coil, cy_coil - 13, cx + w_coil, cy_coil + 13), fill=None, outline=INK, width=15)
        draw.ellipse((cx - w_coil, cy_coil - 13, cx + w_coil, cy_coil + 13), fill=None, outline=GOLD_MID, width=9)
        draw.arc((cx - w_coil, cy_coil - 13, cx + w_coil, cy_coil + 13), 195, 345, fill=GOLD_LIGHT, width=4)

    # Cute mushroom stem support
    stem_top = cap_y + cap_ry * 0.45
    stem_bot = min(base_y - 4.0, stem_top + stem_h)
    draw.rounded_rectangle((cx - 26, stem_top, cx + 26, stem_bot), radius=12, fill=STONE_LIGHT, outline=INK, width=6)
    draw.rectangle((cx - 18, stem_top + 4, cx - 8, stem_bot - 4), fill=(255, 255, 246, 200))

    # 4. Plump bouncy coral-rose mushroom cushion cap!
    # Underside golden-cream gill rim
    draw.ellipse(
        (cx - cap_rx * 0.94, cap_y + cap_ry * 0.10, cx + cap_rx * 0.94, cap_y + cap_ry * 1.02),
        fill=(248, 224, 178, 255),
        outline=INK,
        width=7,
    )
    # Main dome
    coral_dark = (224, 86, 76, 255)
    coral_mid = (246, 114, 96, 255)
    coral_hi = (255, 162, 134, 255)
    draw.ellipse(
        (cx - cap_rx, cap_y - cap_ry * 0.95, cx + cap_rx, cap_y + cap_ry * 0.80),
        fill=coral_dark,
        outline=INK,
        width=8,
    )
    draw.ellipse(
        (cx - cap_rx * 0.90, cap_y - cap_ry * 0.88, cx + cap_rx * 0.86, cap_y + cap_ry * 0.56),
        fill=coral_mid,
    )
    draw.ellipse(
        (cx - cap_rx * 0.62, cap_y - cap_ry * 0.78, cx + cap_rx * 0.42, cap_y - cap_ry * 0.08),
        fill=coral_hi,
    )

    # Polka dots (cozy cream spots) + crisp upward jump chevron emblem on center!
    spots = [
        (-0.56, -0.18, 17, 13),
        (0.56, -0.16, 17, 13),
        (-0.28, -0.58, 14, 10),
        (0.30, -0.56, 14, 10),
    ]
    for sx, sy, srx, sry in spots:
        px = cx + sx * cap_rx
        py = cap_y + sy * cap_ry
        draw.ellipse((px - srx, py - sry, px + srx, py + sry), fill=STONE_LIGHT, outline=INK_SOFT, width=3)

    # Center golden double-bounce chevron badge
    badge_y = cap_y - cap_ry * 0.10
    draw.ellipse((cx - 28, badge_y - 22, cx + 28, badge_y + 22), fill=GOLD_MID, outline=INK, width=5)
    draw.ellipse((cx - 22, badge_y - 17, cx + 22, badge_y + 15), fill=GOLD_LIGHT)
    # Up chevron arrow
    arr1 = [(cx - 13, badge_y + 4), (cx, badge_y - 9), (cx + 13, badge_y + 4)]
    draw.line(arr1, fill=INK, width=7, joint="curve")
    draw.line(arr1, fill=(255, 252, 240, 255), width=3, joint="curve")
    arr2 = [(cx - 10, badge_y + 13), (cx, badge_y + 2), (cx + 10, badge_y + 13)]
    draw.line(arr2, fill=INK, width=6, joint="curve")
    draw.line(arr2, fill=(255, 252, 240, 255), width=2, joint="curve")

    # Sparkle stars on extended bounce frame
    if frame == 2:
        draw_star(draw, 44, 52, 16, 6, GOLD_LIGHT, INK)
        draw_star(draw, 214, 48, 15, 6, GOLD_LIGHT, INK)
        draw_star(draw, 128, 22, 12, 4, (255, 252, 232, 255), INK_SOFT)
        img = add_soft_glow(img, cx, cap_y, 78, (255, 220, 120), 95)
    elif frame == 1:
        img = add_soft_glow(img, cx, 165, 68, (255, 200, 96), 85)

    return img


def draw_charge_shrine(ready: bool) -> Image.Image:
    """Enchanted storybook crystal garden shrine/obelisk."""
    img, draw = new_canvas(256)
    cx = 128.0

    # 1. Soft shadow
    draw.ellipse((32, 174, 224, 238), fill=(68, 52, 40, 62))

    # 2. Tiered carved ivory altar base
    draw.ellipse((32, 164, 224, 230), fill=STONE_SHADE, outline=INK, width=7)
    draw.ellipse((38, 154, 218, 216), fill=STONE_MID, outline=INK, width=6)
    draw.ellipse((54, 160, 202, 204), fill=STONE_LIGHT, outline=INK_SOFT, width=4)

    # Pedestal column with beveled sides
    col_pts = [(74, 186), (86, 126), (170, 126), (182, 186)]
    draw.polygon(col_pts, fill=STONE_MID, outline=INK)
    draw.line(col_pts + [col_pts[0]], fill=INK, width=7, joint="curve")
    # Inner bevel face
    draw.polygon([(92, 182), (98, 134), (158, 134), (164, 182)], fill=STONE_LIGHT)
    # Stone cap bowl holding the crystal energy
    draw.ellipse((68, 112, 188, 146), fill=STONE_SHADE, outline=INK, width=6)
    draw.ellipse((74, 108, 182, 138), fill=STONE_LIGHT, outline=INK, width=5)
    bowl_fill = (118, 240, 232, 255) if ready else (142, 154, 172, 255)
    draw.ellipse((88, 116, 168, 134), fill=bowl_fill, outline=INK_SOFT, width=3)

    # Carved golden rune on pedestal front
    rune_col = GOLD_MID if ready else (154, 156, 166, 255)
    draw_star(draw, cx, 160, 16, 7, rune_col, INK)

    # Cozy ivy leaves & pink blossoms climbing the stone altar
    draw_leaf(draw, 64, 178, -42, 18, 9)
    draw_leaf(draw, 80, 150, -24, 16, 8)
    draw_leaf(draw, 192, 178, 42, 18, 9)
    draw_leaf(draw, 176, 152, 24, 16, 8)
    draw_flower(draw, 68, 196, 10)
    draw_flower(draw, 188, 196, 10)

    # 3. Floating faceted mana crystal (higher & luminous when ready, lower & dimmed on cooldown)
    cry_cy = 68.0 if ready else 86.0
    cry_top = cry_cy - 54.0
    cry_bot = cry_cy + 44.0
    cry_w = 40.0 if ready else 34.0

    if ready:
        # Outer warm golden halo ring
        draw.ellipse((cx - 56, cry_cy - 44, cx + 56, cry_cy + 44), fill=None, outline=(255, 224, 114, 185), width=5)

    outer_pts = [
        (cx, cry_top),
        (cx + cry_w, cry_cy - 6),
        (cx + cry_w * 0.72, cry_cy + 24),
        (cx, cry_bot),
        (cx - cry_w * 0.72, cry_cy + 24),
        (cx - cry_w, cry_cy - 6),
    ]
    if ready:
        c_left = (126, 244, 244, 255)
        c_mid = (218, 255, 250, 255)
        c_right = (56, 194, 214, 255)
        c_bot = (44, 148, 186, 255)
    else:
        c_left = (164, 172, 188, 235)
        c_mid = (196, 202, 216, 235)
        c_right = (124, 134, 154, 235)
        c_bot = (100, 110, 130, 235)

    # Facets
    draw.polygon([(cx, cry_top), (cx - cry_w, cry_cy - 6), (cx - cry_w * 0.25, cry_cy + 4)], fill=c_left)
    draw.polygon([(cx, cry_top), (cx + cry_w, cry_cy - 6), (cx + cry_w * 0.25, cry_cy + 4)], fill=c_right)
    draw.polygon([(cx, cry_top), (cx + cry_w * 0.25, cry_cy + 4), (cx - cry_w * 0.25, cry_cy + 4)], fill=c_mid)
    draw.polygon([(cx - cry_w, cry_cy - 6), (cx - cry_w * 0.72, cry_cy + 24), (cx, cry_bot), (cx - cry_w * 0.25, cry_cy + 4)], fill=c_left)
    draw.polygon([(cx + cry_w, cry_cy - 6), (cx + cry_w * 0.72, cry_cy + 24), (cx, cry_bot), (cx + cry_w * 0.25, cry_cy + 4)], fill=c_bot)
    draw.polygon([(cx - cry_w * 0.25, cry_cy + 4), (cx + cry_w * 0.25, cry_cy + 4), (cx, cry_bot)], fill=c_right)

    # Facet highlight glint
    draw.polygon([(cx - 4, cry_top + 12), (cx - 18, cry_cy - 4), (cx - 6, cry_cy + 2)], fill=(255, 255, 255, 215 if ready else 90))
    # Crisp ink outline around crystal
    draw.line(outer_pts + [outer_pts[0]], fill=INK, width=7, joint="curve")
    draw.line([(cx, cry_top), (cx - cry_w * 0.25, cry_cy + 4), (cx, cry_bot)], fill=INK_SOFT, width=3)
    draw.line([(cx, cry_top), (cx + cry_w * 0.25, cry_cy + 4), (cx, cry_bot)], fill=INK_SOFT, width=3)

    if ready:
        draw_star(draw, 54, 46, 17, 6, GOLD_LIGHT, INK)
        draw_star(draw, 202, 54, 14, 5, (255, 252, 232, 255), INK_SOFT)
        draw_star(draw, 194, 102, 11, 4, GOLD_LIGHT, INK_SOFT)
        img = add_soft_glow(img, cx, cry_cy, 72, (112, 244, 240), 130)
        img = add_soft_glow(img, cx, cry_cy - 8, 46, (255, 234, 138), 95)

    return img


def draw_turret(firing: bool, ui_badge: bool = False) -> Image.Image:
    """Cozy storybook brass & oak garden firework cannon turret.
    Gameplay sprite points RIGHT (0 rad) so Board rotates it cleanly to any cardinal direction!
    UI badge is angled 3/4 cozy isometric for MapSelectScreen icon.
    """
    img, draw = new_canvas(256)
    cx, cy = 128.0, 128.0

    if not ui_badge:
        # 1. Soft round shadow
        draw.ellipse((28, 36, 228, 236), fill=(68, 50, 38, 56))
        # 2. Carved ivory circular stone turntable base
        draw.ellipse((28, 28, 228, 228), fill=STONE_SHADE, outline=INK, width=7)
        draw.ellipse((36, 36, 220, 220), fill=STONE_MID, outline=INK, width=5)
        draw.ellipse((54, 54, 202, 202), fill=STONE_LIGHT, outline=INK_SOFT, width=4)
        # Brass gear rivets around rim
        for i in range(8):
            ang = i * (math.tau / 8.0) + math.pi / 8.0
            rx = cx + math.cos(ang) * 82
            ry = cy + math.sin(ang) * 82
            draw.ellipse((rx - 8, ry - 8, rx + 8, ry + 8), fill=GOLD_MID, outline=INK, width=3)
        # Cute corner foliage peeking from under pedestal
        draw_leaf(draw, 44, 54, -135, 18, 9)
        draw_leaf(draw, 44, 202, 135, 18, 9)
        draw_flower(draw, 48, 128, 11)

        # 3. Oak wooden carriage cheeks
        recoil = -12.0 if firing else 0.0
        oak_mid = (176, 112, 68, 255)
        oak_hi = (212, 146, 94, 255)
        draw.rounded_rectangle((62 + recoil, 68, 140 + recoil, 92), radius=10, fill=oak_mid, outline=INK, width=6)
        draw.rounded_rectangle((62 + recoil, 164, 140 + recoil, 188), radius=10, fill=oak_mid, outline=INK, width=6)
        draw.rounded_rectangle((68 + recoil, 73, 132 + recoil, 82), radius=5, fill=oak_hi)
        draw.rounded_rectangle((68 + recoil, 169, 132 + recoil, 178), radius=5, fill=oak_hi)

        # 4. Plump burnished brass & crimson-striped firework cannon barrel (pointing RIGHT!)
        bx0 = 70.0 + recoil
        bx1 = 204.0 + recoil
        # Rear rounded breech dome
        draw.ellipse((bx0 - 24, 84, bx0 + 38, 172), fill=(214, 146, 54, 255), outline=INK, width=7)
        # Tapered barrel body
        barrel_pts = [(bx0 + 6, 86), (bx1 - 12, 96), (bx1 - 12, 160), (bx0 + 6, 170)]
        draw.polygon(barrel_pts, fill=(232, 168, 66, 255))
        # Crimson decorative firework band around mid-barrel
        draw.polygon([(bx0 + 54, 90), (bx0 + 90, 93), (bx0 + 90, 163), (bx0 + 54, 166)], fill=(224, 78, 66, 255))
        draw.polygon([(bx0 + 54, 96), (bx0 + 90, 98), (bx0 + 90, 116), (bx0 + 54, 116)], fill=(252, 128, 108, 255))
        # Top warm specular band along barrel
        draw.polygon([(bx0 + 8, 94), (bx1 - 16, 102), (bx1 - 16, 120), (bx0 + 8, 116)], fill=(255, 228, 140, 210))
        # Bottom shading
        draw.polygon([(bx0 + 8, 148), (bx1 - 16, 144), (bx1 - 16, 159), (bx0 + 8, 168)], fill=(178, 114, 36, 200))
        # Crisp outline
        draw.line(barrel_pts + [barrel_pts[0]], fill=INK, width=7, joint="curve")

        # Flared golden muzzle collar
        draw.rounded_rectangle((bx1 - 24, 86, bx1 + 8, 170), radius=11, fill=GOLD_MID, outline=INK, width=7)
        draw.rounded_rectangle((bx1 - 17, 94, bx1 - 2, 122), radius=5, fill=GOLD_LIGHT)
        # Dark hollow bore opening on right edge
        draw.ellipse((bx1 - 4, 98, bx1 + 12, 158), fill=(66, 44, 36, 255), outline=INK, width=4)

        # Glowing trigger crystal / fuse button on breech top
        gem_col = (255, 232, 112, 255) if firing else (252, 104, 76, 255)
        draw.ellipse((bx0 + 4, 108, bx0 + 44, 148), fill=gem_col, outline=INK, width=5)
        draw.ellipse((bx0 + 12, 114, bx0 + 26, 128), fill=(255, 250, 224, 235))

        if firing:
            # Starburst muzzle blast!
            mx, my = bx1 + 18, 128.0
            draw_star(draw, mx, my, 42, 18, (255, 118, 54, 245), INK)
            draw_star(draw, mx - 2, my, 28, 11, (255, 214, 86, 255), None)
            draw.ellipse((mx - 14, my - 14, mx + 14, my + 14), fill=(255, 254, 236, 255))
            img = add_soft_glow(img, mx, my, 58, (255, 168, 64), 145)
        return img

    # UI Badge version: super cute side-3/4 miniature cannon icon on stone mount!
    draw.ellipse((26, 162, 230, 232), fill=STONE_MID, outline=INK, width=8)
    draw.ellipse((42, 168, 214, 216), fill=STONE_LIGHT, outline=INK_SOFT, width=4)
    # Tilted barrel pointing upper-right
    barrel_layer = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    bd = ImageDraw.Draw(barrel_layer, "RGBA")
    bd.ellipse((54, 84, 124, 174), fill=(214, 146, 54, 255), outline=INK, width=8)
    bpts = [(86, 86), (196, 94), (196, 164), (86, 172)]
    bd.polygon(bpts, fill=GOLD_MID)
    bd.polygon([(126, 89), (160, 92), (160, 166), (126, 169)], fill=(228, 82, 68, 255))
    bd.polygon([(90, 96), (192, 102), (192, 122), (90, 118)], fill=GOLD_LIGHT)
    bd.line(bpts + [bpts[0]], fill=INK, width=8, joint="curve")
    bd.rounded_rectangle((184, 84, 218, 174), radius=12, fill=GOLD_MID, outline=INK, width=8)
    bd.ellipse((202, 96, 224, 162), fill=(72, 46, 36, 255), outline=INK, width=5)
    barrel_rot = barrel_layer.rotate(26, resample=Image.Resampling.BICUBIC, center=(128, 134))
    img = Image.alpha_composite(img, barrel_rot)
    draw = ImageDraw.Draw(img, "RGBA")
    # Cute spoked wooden wheel in front
    draw.ellipse((68, 138, 152, 222), fill=(184, 118, 70, 255), outline=INK, width=8)
    draw.ellipse((84, 154, 136, 206), fill=(226, 168, 108, 255), outline=INK, width=5)
    draw.ellipse((100, 170, 120, 190), fill=GOLD_LIGHT, outline=INK, width=4)
    # Spark burst at tip
    draw_star(draw, 212, 74, 26, 10, (255, 222, 92, 255), INK)
    draw_star(draw, 212, 74, 14, 5, (255, 252, 232, 255), None)
    return img


def save_resized(img: Image.Image, path: str, size: int, trim_for_icon: bool = False) -> None:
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


def main() -> None:
    # 1. Spring Pad (弹跳蘑菇台)
    sp1 = draw_spring_pad(0)
    sp2 = draw_spring_pad(1)
    sp3 = draw_spring_pad(2)
    save_resized(sp1, os.path.join(GIMMICK_DIR, "spring_pad_01.png"), 64)
    save_resized(sp2, os.path.join(GIMMICK_DIR, "spring_pad_02.png"), 64)
    save_resized(sp3, os.path.join(GIMMICK_DIR, "spring_pad_03.png"), 64)
    save_resized(sp1, os.path.join(UI_DIR, "ui_icon_spring.png"), 48, trim_for_icon=True)

    # 2. Charge Shrine (灵光充能塔)
    sh_ready = draw_charge_shrine(True)
    sh_cd = draw_charge_shrine(False)
    save_resized(sh_ready, os.path.join(GIMMICK_DIR, "charge_shrine_ready.png"), 64)
    save_resized(sh_cd, os.path.join(GIMMICK_DIR, "charge_shrine_cooldown.png"), 64)
    save_resized(sh_ready, os.path.join(UI_DIR, "ui_icon_shrine.png"), 48, trim_for_icon=True)

    # 3. Garden Firework Turret (花园烟花炮台)
    t_idle = draw_turret(False, ui_badge=False)
    t_fire = draw_turret(True, ui_badge=False)
    t_ui = draw_turret(False, ui_badge=True)
    save_resized(t_idle, os.path.join(GIMMICK_DIR, "turret_idle.png"), 64)
    save_resized(t_fire, os.path.join(GIMMICK_DIR, "turret_fire.png"), 64)
    save_resized(t_ui, os.path.join(UI_DIR, "ui_icon_turret.png"), 48, trim_for_icon=True)

    # Build dual-background QA contact sheet (cream garden & rich meadow green)
    items = [
        ("portal_ref", Image.open(os.path.join(GIMMICK_DIR, "portal_01.png")).convert("RGBA")),
        ("spring_01", Image.open(os.path.join(GIMMICK_DIR, "spring_pad_01.png")).convert("RGBA")),
        ("spring_02", Image.open(os.path.join(GIMMICK_DIR, "spring_pad_02.png")).convert("RGBA")),
        ("spring_03", Image.open(os.path.join(GIMMICK_DIR, "spring_pad_03.png")).convert("RGBA")),
        ("shrine_ready", Image.open(os.path.join(GIMMICK_DIR, "charge_shrine_ready.png")).convert("RGBA")),
        ("shrine_cd", Image.open(os.path.join(GIMMICK_DIR, "charge_shrine_cooldown.png")).convert("RGBA")),
        ("turret_idle", Image.open(os.path.join(GIMMICK_DIR, "turret_idle.png")).convert("RGBA")),
        ("turret_fire", Image.open(os.path.join(GIMMICK_DIR, "turret_fire.png")).convert("RGBA")),
        ("ui_spring", Image.open(os.path.join(UI_DIR, "ui_icon_spring.png")).convert("RGBA")),
        ("ui_shrine", Image.open(os.path.join(UI_DIR, "ui_icon_shrine.png")).convert("RGBA")),
        ("ui_turret", Image.open(os.path.join(UI_DIR, "ui_icon_turret.png")).convert("RGBA")),
    ]
    cell = 112
    w = cell * len(items)
    h = cell * 2
    qa = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    qdraw = ImageDraw.Draw(qa)
    # Row 0: cozy warm garden grass tile bg; Row 1: dark slate contrast bg
    qdraw.rectangle((0, 0, w, cell), fill=(176, 212, 134, 255))
    qdraw.rectangle((0, cell, w, h), fill=(52, 62, 58, 255))
    for i, (label, im) in enumerate(items):
        # Upscale 1.5x nearest-neighbor/bilinear preview so crisp details pop
        sz = 84 if im.width == 64 else 68
        preview = im.resize((sz, sz), Image.Resampling.LANCZOS)
        ox = i * cell + (cell - sz) // 2
        oy0 = (cell - sz) // 2
        oy1 = cell + (cell - sz) // 2
        qa.alpha_composite(preview, (ox, oy0))
        qa.alpha_composite(preview, (ox, oy1))
    qa_path = os.path.join(ROOT, "_tmp_special_buildings_qa.png")
    qa.save(qa_path, "PNG")
    print(f"Saved QA sheet: {qa_path}")


if __name__ == "__main__":
    main()
