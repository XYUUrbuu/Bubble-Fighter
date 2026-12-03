"""Generate soft, cozy watercolor-storybook destructible objects (crates + alt crates)
tailored specifically to each of the 6 maps, plus a gentle pastel break animation:

1. Garden Arena (花园竞技场):
   - crate_intact.png      : Creamy woven wicker picnic basket w/ pastel gingham cloth & daisy
   - crate_alt_garden.png  : Fluffy spring meadow daisy bush mound
2. Rose Corridor (蔷薇回廊):
   - crate_rose.png        : Soft pastel blush rose ribbon hatbox w/ cream silk bow & rosebud
   - crate_alt_rose.png    : Fluffy sage & pink rosebud hedge bush w/ tiny pearl blooms
3. Terraced Nursery (阶梯花圃):
   - crate_nursery.png     : Soft celadon-mint wooden seedling planter w/ sprouts & blue blossoms
   - crate_alt_nursery.png : Warm oat-cream wicker flower basket w/ mint leaves & hydrangeas
4. Starleaf Plaza (星叶广场):
   - crate_starleaf.png    : Dreamy pastel lilac starlight cushion gift box w/ moon & gold star
   - crate_alt_starleaf.png: Fluffy lavender star-cloud foliage bush w/ twinkling cream stars
5. New Year Fair (新春庙会):
   - crate_newyear.png     : Soft apricot-coral & cream lunar sweetbox w/ gold cloud clasp & plum bloom
   - crate_alt_newyear.png : Warm golden-bamboo lucky tangerine basket w/ silk ribbon & leaves
6. Christmas Town (圣诞雪镇):
   - crate_christmas.png   : Soft cranberry-rose & cream snow-dusted holiday gift box w/ gold bow
   - crate_alt_christmas.png: Cozy snow-capped frosted pine bush w/ holly berries & tiny gold star
7. Universal Soft Break Animation (64x64):
   - crate_break_01..03.png: Gentle pastel cloud poof, fluttering petals & warm golden sparkles

All intact objects are rendered at 4x supersampling (384x384 -> Lanczos 96x96 RGBA) with soft
theme-harmonized warm cocoa/mauve/plum ink lines and watercolor-like smooth gradients.
"""

from __future__ import annotations

import math
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TILE_DIR = os.path.join(ROOT, "art", "tiles")

SZ = 384  # 4x supersampling for 96x96 output


def new_canvas(sz: int = SZ) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img, "RGBA")


def lerp_col(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(c1[0] + (c2[0] - c1[0]) * t),
        int(c1[1] + (c2[1] - c1[1]) * t),
        int(c1[2] + (c2[2] - c1[2]) * t),
    )


def soft_radial_gradient_mask(
    sz: int,
    mask: Image.Image,
    center: tuple[float, float],
    radius: float,
    col_inner: tuple[int, int, int],
    col_outer: tuple[int, int, int],
) -> Image.Image:
    """Fill a binary/alpha mask with a smooth painterly radial gradient."""
    yy, xx = np.mgrid[0:sz, 0:sz].astype(np.float32)
    dist = np.sqrt((xx - center[0]) ** 2 + (yy - center[1]) ** 2) / max(radius, 1.0)
    t = np.clip(dist, 0.0, 1.0)
    # Smoothstep for creamy watercolor falloff
    t = t * t * (3.0 - 2.0 * t)
    arr = np.zeros((sz, sz, 4), dtype=np.uint8)
    for ch in range(3):
        arr[:, :, ch] = np.clip(col_inner[ch] * (1.0 - t) + col_outer[ch] * t, 0, 255).astype(np.uint8)
    arr[:, :, 3] = np.array(mask, dtype=np.uint8)
    return Image.fromarray(arr, "RGBA")


def soft_vertical_gradient_mask(
    sz: int,
    mask: Image.Image,
    y0: float,
    y1: float,
    col_top: tuple[int, int, int],
    col_bot: tuple[int, int, int],
) -> Image.Image:
    yy = np.arange(sz, dtype=np.float32)[:, None]
    t = np.clip((yy - y0) / max(y1 - y0, 1.0), 0.0, 1.0)
    t = t * t * (3.0 - 2.0 * t)
    arr = np.zeros((sz, sz, 4), dtype=np.uint8)
    for ch in range(3):
        vals = np.clip(col_top[ch] * (1.0 - t) + col_bot[ch] * t, 0, 255).astype(np.uint8)
        arr[:, :, ch] = vals
    arr[:, :, 3] = np.array(mask, dtype=np.uint8)
    return Image.fromarray(arr, "RGBA")


def add_soft_outline(layer: Image.Image, ink_rgb: tuple[int, int, int], thickness: int = 8) -> Image.Image:
    """Create a velvety, uniform storybook outer silhouette outline around a painted shape."""
    alpha = layer.split()[3]
    # Dilate alpha via MaxFilter iteratively for smooth rounded outline
    k = thickness * 2 + 1
    expanded = alpha.filter(ImageFilter.MaxFilter(size=k if k % 2 == 1 else k + 1))
    # Slight blur + threshold-free soft edge for dreamy storybook ink
    expanded = expanded.filter(ImageFilter.GaussianBlur(radius=1.4))
    outline = Image.new("RGBA", layer.size, (ink_rgb[0], ink_rgb[1], ink_rgb[2], 0))
    outline.putalpha(expanded)
    return Image.alpha_composite(outline, layer)


def add_ground_shadow(img: Image.Image, cx: float, cy: float, rx: float, ry: float, tint=(110, 88, 74), alpha=48) -> Image.Image:
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    sd = ImageDraw.Draw(sh, "RGBA")
    sd.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(tint[0], tint[1], tint[2], alpha))
    sh = sh.filter(ImageFilter.GaussianBlur(radius=10))
    return Image.alpha_composite(sh, img)


def draw_soft_flower(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    r: float,
    petal_col: tuple[int, int, int, int],
    center_col: tuple[int, int, int, int],
    ink: tuple[int, int, int, int],
    petals: int = 5,
    outline_w: int = 4,
) -> None:
    for i in range(petals):
        ang = i * (math.tau / petals) - math.pi * 0.5
        px = cx + math.cos(ang) * r * 0.64
        py = cy + math.sin(ang) * r * 0.64
        pr = r * 0.56
        draw.ellipse((px - pr, py - pr, px + pr, py + pr), fill=petal_col, outline=ink, width=outline_w)
    # Soft inner petal fill without internal seams
    for i in range(petals):
        ang = i * (math.tau / petals) - math.pi * 0.5
        px = cx + math.cos(ang) * r * 0.56
        py = cy + math.sin(ang) * r * 0.56
        pr = r * 0.42
        draw.ellipse((px - pr, py - pr, px + pr, py + pr), fill=petal_col)
    cr = r * 0.38
    draw.ellipse((cx - cr, cy - cr, cx + cr, cy + cr), fill=center_col, outline=ink, width=max(2, outline_w - 1))


def draw_soft_rose(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    r: float,
    outer_col: tuple[int, int, int, int],
    mid_col: tuple[int, int, int, int],
    hi_col: tuple[int, int, int, int],
    ink: tuple[int, int, int, int],
) -> None:
    # Cozy rosette with layered pastel petals
    for i in range(5):
        ang = i * (math.tau / 5.0) + 0.3
        px = cx + math.cos(ang) * r * 0.42
        py = cy + math.sin(ang) * r * 0.42
        draw.ellipse((px - r * 0.66, py - r * 0.62, px + r * 0.66, py + r * 0.62), fill=outer_col, outline=ink, width=4)
    draw.ellipse((cx - r * 0.66, cy - r * 0.62, cx + r * 0.66, cy + r * 0.62), fill=mid_col, outline=ink, width=3)
    draw.arc((cx - r * 0.44, cy - r * 0.42, cx + r * 0.44, cy + r * 0.42), 20, 260, fill=ink, width=3)
    draw.ellipse((cx - r * 0.28, cy - r * 0.28, cx + r * 0.24, cy + r * 0.22), fill=hi_col)


def draw_soft_leaf(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    angle_deg: float,
    rx: float,
    ry: float,
    fill: tuple[int, int, int, int],
    vein: tuple[int, int, int, int],
    ink: tuple[int, int, int, int],
) -> None:
    rad = math.radians(angle_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    pts = []
    for i in range(18):
        t = (i / 18.0) * math.tau
        px = math.cos(t) * rx
        py = math.sin(t) * ry
        pts.append((cx + px * ca - py * sa, cy + px * sa + py * ca))
    draw.polygon(pts, fill=fill)
    draw.line(pts + [pts[0]], fill=ink, width=4, joint="curve")
    draw.line(
        (cx - rx * 0.58 * ca, cy - rx * 0.58 * sa, cx + rx * 0.58 * ca, cy + rx * 0.58 * sa),
        fill=vein,
        width=3,
    )


def draw_soft_star(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    r_out: float,
    r_in: float,
    fill: tuple[int, int, int, int],
    ink: tuple[int, int, int, int] | None = None,
    pts_n: int = 4,
) -> None:
    pts = []
    for i in range(pts_n * 2):
        ang = i * (math.pi / pts_n) - math.pi * 0.5
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    draw.polygon(pts, fill=fill)
    if ink is not None:
        draw.line(pts + [pts[0]], fill=ink, width=4, joint="curve")


def draw_fluffy_bush_base(
    ink_rgb: tuple[int, int, int],
    col_hi: tuple[int, int, int],
    col_mid: tuple[int, int, int],
    col_lo: tuple[int, int, int],
    puffs: list[tuple[float, float, float, float]],
) -> Image.Image:
    """Build a soft, pillowy watercolor bush mound from overlapping cloud-puffs."""
    mask = Image.new("L", (SZ, SZ), 0)
    md = ImageDraw.Draw(mask)
    for px, py, rx, ry in puffs:
        md.ellipse((px - rx, py - ry, px + rx, py + ry), fill=255)

    # Smooth vertical-radial painterly shading across the whole puff silhouette
    body = soft_radial_gradient_mask(SZ, mask, (168, 128), 210, col_hi, col_lo)
    # Blend in warm midtone lift & soft top rim highlight
    top_hl = Image.new("RGBA", (SZ, SZ), (0, 0, 0, 0))
    td = ImageDraw.Draw(top_hl, "RGBA")
    for px, py, rx, ry in puffs[:5]:
        td.ellipse(
            (px - rx * 0.72, py - ry * 0.80, px + rx * 0.62, py + ry * 0.25),
            fill=(col_hi[0], col_hi[1], col_hi[2], 120),
        )
    top_hl = top_hl.filter(ImageFilter.GaussianBlur(radius=14))
    # Clip top_hl to mask
    hl_a = np.minimum(np.array(top_hl.split()[3]), np.array(mask))
    top_hl.putalpha(Image.fromarray(hl_a, "L"))
    body = Image.alpha_composite(body, top_hl)

    # Soft inner scalloped shadow crescents between lower puffs for pillowy depth
    sc = Image.new("RGBA", (SZ, SZ), (0, 0, 0, 0))
    sd = ImageDraw.Draw(sc, "RGBA")
    for px, py, rx, ry in puffs[2:]:
        sd.arc(
            (px - rx * 0.90, py - ry * 0.85, px + rx * 0.90, py + ry * 0.92),
            18,
            162,
            fill=(ink_rgb[0], ink_rgb[1], ink_rgb[2], 78),
            width=7,
        )
    sc = sc.filter(ImageFilter.GaussianBlur(radius=2.2))
    sc_a = np.minimum(np.array(sc.split()[3]), np.array(mask))
    sc.putalpha(Image.fromarray(sc_a, "L"))
    body = Image.alpha_composite(body, sc)

    # Soft pastel bounce light near bottom rim
    rim = Image.new("RGBA", (SZ, SZ), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rim, "RGBA")
    rd.ellipse((92, 266, 292, 336), fill=(col_mid[0], col_mid[1], col_mid[2], 70))
    rim = rim.filter(ImageFilter.GaussianBlur(radius=12))
    rim_a = np.minimum(np.array(rim.split()[3]), np.array(mask))
    rim.putalpha(Image.fromarray(rim_a, "L"))
    body = Image.alpha_composite(body, rim)

    return add_soft_outline(body, ink_rgb, thickness=5)


def draw_bow(
    draw: ImageDraw.ImageDraw,
    cx: float,
    cy: float,
    scale: float,
    col_main: tuple[int, int, int, int],
    col_hi: tuple[int, int, int, int],
    ink: tuple[int, int, int, int],
) -> None:
    s = scale
    # Soft ribbon tails
    draw.polygon(
        [(cx - 10 * s, cy + 6 * s), (cx - 46 * s, cy + 44 * s), (cx - 24 * s, cy + 50 * s), (cx - 2 * s, cy + 14 * s)],
        fill=col_main,
        outline=ink,
    )
    draw.polygon(
        [(cx + 10 * s, cy + 6 * s), (cx + 46 * s, cy + 44 * s), (cx + 24 * s, cy + 50 * s), (cx + 2 * s, cy + 14 * s)],
        fill=col_main,
        outline=ink,
    )
    # Plump bow loops
    draw.ellipse((cx - 64 * s, cy - 32 * s, cx - 2 * s, cy + 24 * s), fill=col_main, outline=ink, width=6)
    draw.ellipse((cx + 2 * s, cy - 32 * s, cx + 64 * s, cy + 24 * s), fill=col_main, outline=ink, width=6)
    draw.ellipse((cx - 52 * s, cy - 24 * s, cx - 12 * s, cy + 4 * s), fill=col_hi)
    draw.ellipse((cx + 12 * s, cy - 24 * s, cx + 52 * s, cy + 4 * s), fill=col_hi)
    # Inner fold creases
    draw.line((cx - 38 * s, cy - 2 * s, cx - 10 * s, cy + 2 * s), fill=ink, width=4)
    draw.line((cx + 38 * s, cy - 2 * s, cx + 10 * s, cy + 2 * s), fill=ink, width=4)
    # Center knot
    draw.ellipse((cx - 18 * s, cy - 16 * s, cx + 18 * s, cy + 18 * s), fill=col_hi, outline=ink, width=6)


def draw_rounded_box_25d(
    ink_rgb: tuple[int, int, int],
    body_top_col: tuple[int, int, int],
    body_bot_col: tuple[int, int, int],
    lid_hi_col: tuple[int, int, int],
    lid_lo_col: tuple[int, int, int],
    box_rect: tuple[int, int, int, int] = (54, 134, 330, 326),
    lid_rect: tuple[int, int, int, int] = (44, 92, 340, 178),
    corner_r: int = 38,
) -> tuple[Image.Image, Image.Image]:
    """Paint a plush, soft rounded 2.5D storybook box/basket body + lid (before trim/decor)."""
    x0, y0, x1, y1 = box_rect
    lx0, ly0, lx1, ly1 = lid_rect
    ink = (*ink_rgb, 255)

    # Lower body with smooth gradient
    bm = Image.new("L", (SZ, SZ), 0)
    ImageDraw.Draw(bm).rounded_rectangle((x0, y0, x1, y1), radius=corner_r, fill=255)
    body = soft_vertical_gradient_mask(SZ, bm, y0, y1, body_top_col, body_bot_col)
    # Soft side warmth & specular cushion
    bhl = Image.new("RGBA", (SZ, SZ), (0, 0, 0, 0))
    ImageDraw.Draw(bhl, "RGBA").rounded_rectangle((x0 + 18, y0 + 12, x0 + 96, y1 - 24), radius=24, fill=(255, 252, 244, 65))
    bhl = bhl.filter(ImageFilter.GaussianBlur(radius=14))
    bhl.putalpha(Image.fromarray(np.minimum(np.array(bhl.split()[3]), np.array(bm)), "L"))
    body = Image.alpha_composite(body, bhl)

    # Subtle lid cast shadow on upper body
    lsh = Image.new("RGBA", (SZ, SZ), (0, 0, 0, 0))
    ImageDraw.Draw(lsh, "RGBA").rounded_rectangle((x0, ly1 - 10, x1, ly1 + 18), radius=14, fill=(ink_rgb[0], ink_rgb[1], ink_rgb[2], 58))
    lsh = lsh.filter(ImageFilter.GaussianBlur(radius=6))
    lsh.putalpha(Image.fromarray(np.minimum(np.array(lsh.split()[3]), np.array(bm)), "L"))
    body = Image.alpha_composite(body, lsh)
    body = add_soft_outline(body, ink_rgb, thickness=5)

    # Upper rounded lid cushion with soft 2.5D top-plane rim bevel
    lm = Image.new("L", (SZ, SZ), 0)
    ImageDraw.Draw(lm).rounded_rectangle((lx0, ly0, lx1, ly1), radius=34, fill=255)
    lid = soft_radial_gradient_mask(SZ, lm, (164, ly0 + 22), 195, lid_hi_col, lid_lo_col)
    # Soft 2.5D upper cushion facet + creamy specular highlight
    lhl = Image.new("RGBA", (SZ, SZ), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lhl, "RGBA")
    ld.rounded_rectangle((lx0 + 16, ly0 + 8, lx1 - 16, ly0 + (ly1 - ly0) * 0.56), radius=24, fill=(255, 255, 250, 108))
    ld.line((lx0 + 28, ly1 - 14, lx1 - 28, ly1 - 14), fill=(ink_rgb[0], ink_rgb[1], ink_rgb[2], 42), width=4)
    lhl = lhl.filter(ImageFilter.GaussianBlur(radius=6))
    lhl.putalpha(Image.fromarray(np.minimum(np.array(lhl.split()[3]), np.array(lm)), "L"))
    lid = Image.alpha_composite(lid, lhl)
    lid = add_soft_outline(lid, ink_rgb, thickness=5)

    return body, lid


# ==============================================================================
# 1. GARDEN ARENA (花园竞技场): Picnic Wicker Basket + Fluffy Daisy Hedge Bush
# ==============================================================================
def make_garden_picnic_basket() -> Image.Image:
    ink_rgb = (122, 92, 72)
    ink = (*ink_rgb, 255)
    body, lid = draw_rounded_box_25d(
        ink_rgb=ink_rgb,
        body_top_col=(244, 214, 168),
        body_bot_col=(214, 174, 122),
        lid_hi_col=(254, 236, 198),
        lid_lo_col=(234, 198, 146),
        box_rect=(56, 152, 328, 326),
        lid_rect=(44, 104, 340, 178),
        corner_r=44,
    )

    # Soft wicker weave lines on basket body
    w_ov = Image.new("RGBA", (SZ, SZ), (0, 0, 0, 0))
    wd = ImageDraw.Draw(w_ov, "RGBA")
    weave_col = (178, 134, 88, 115)
    hi_weave = (255, 246, 224, 105)
    for row_i, y in enumerate(range(186, 314, 24)):
        wd.line((68, y, 316, y), fill=weave_col, width=4)
        wd.line((68, y - 4, 316, y - 4), fill=hi_weave, width=3)
        off = 18 if row_i % 2 == 0 else 0
        for x in range(84 + off, 306, 38):
            wd.line((x, y - 16, x, y + 6), fill=weave_col, width=4)
    body = Image.alpha_composite(body, w_ov)

    # Soft pastel peach-and-cream gingham picnic napkin draping out from under lid!
    cloth_mask = Image.new("L", (SZ, SZ), 0)
    cd_m = ImageDraw.Draw(cloth_mask)
    cloth_pts = [(118, 162), (266, 162), (278, 226), (242, 246), (192, 232), (142, 246), (106, 226)]
    cd_m.polygon(cloth_pts, fill=255)
    cloth = Image.new("RGBA", (SZ, SZ), (255, 248, 238, 255))
    cd = ImageDraw.Draw(cloth, "RGBA")
    for x in range(100, 290, 24):
        cd.rectangle((x, 155, x + 12, 255), fill=(252, 194, 184, 145))
    for y in range(160, 255, 24):
        cd.rectangle((100, y, 290, y + 12), fill=(252, 184, 174, 120))
    cloth.putalpha(cloth_mask)
    cloth = add_soft_outline(cloth, ink_rgb, thickness=5)

    # Cozy braided wicker arch handle behind/above lid
    handle_layer, hd = new_canvas()
    hd.arc((114, 42, 270, 156), 185, 355, fill=ink, width=26)
    hd.arc((114, 42, 270, 156), 185, 355, fill=(238, 200, 144, 255), width=14)
    hd.arc((118, 46, 266, 152), 198, 342, fill=(255, 238, 200, 220), width=5)

    img = Image.alpha_composite(handle_layer, body)
    img = Image.alpha_composite(img, cloth)
    img = Image.alpha_composite(img, lid)

    # Little leather clasp + blooming daisies & clover tucked on top!
    d = ImageDraw.Draw(img, "RGBA")
    d.rounded_rectangle((176, 148, 208, 186), radius=10, fill=(224, 172, 118, 255), outline=ink, width=5)
    d.ellipse((186, 162, 198, 174), fill=(255, 238, 168, 255), outline=ink, width=3)
    draw_soft_leaf(d, 108, 118, -32, 26, 13, (176, 222, 134, 255), (126, 176, 92, 255), ink)
    draw_soft_leaf(d, 274, 118, 28, 24, 12, (176, 222, 134, 255), (126, 176, 92, 255), ink)
    draw_soft_flower(d, 132, 114, 26, (255, 251, 242, 255), (255, 218, 110, 255), ink, petals=6)
    draw_soft_flower(d, 252, 116, 22, (255, 210, 214, 255), (255, 224, 122, 255), ink, petals=5)

    return add_ground_shadow(img, 192, 326, 132, 28, (112, 92, 72), 50)


def make_garden_daisy_bush() -> Image.Image:
    ink_rgb = (98, 116, 78)
    ink = (*ink_rgb, 255)
    puffs = [
        (192, 138, 92, 76),
        (124, 174, 78, 68),
        (260, 174, 78, 68),
        (192, 206, 102, 76),
        (106, 242, 68, 58),
        (278, 242, 68, 58),
        (164, 268, 76, 56),
        (224, 268, 76, 56),
    ]
    img = draw_fluffy_bush_base(
        ink_rgb=ink_rgb,
        col_hi=(204, 236, 152),
        col_mid=(166, 214, 122),
        col_lo=(128, 182, 98),
        puffs=puffs,
    )
    d = ImageDraw.Draw(img, "RGBA")
    # Cute little leaf accents & creamy spring daisies
    draw_soft_leaf(d, 192, 68, -75, 22, 11, (210, 242, 154, 255), (144, 188, 98, 255), ink)
    draw_soft_leaf(d, 216, 72, -22, 20, 10, (194, 232, 144, 255), (138, 182, 94, 255), ink)
    draw_soft_flower(d, 142, 156, 28, (255, 252, 242, 255), (255, 216, 108, 255), ink, petals=6)
    draw_soft_flower(d, 246, 168, 24, (255, 220, 222, 255), (255, 220, 116, 255), ink, petals=5)
    draw_soft_flower(d, 196, 246, 26, (255, 252, 242, 255), (255, 216, 108, 255), ink, petals=6)
    draw_soft_flower(d, 114, 234, 19, (255, 242, 178, 255), (248, 188, 96, 255), ink, petals=5)
    draw_soft_flower(d, 268, 244, 19, (255, 252, 242, 255), (255, 216, 108, 255), ink, petals=5)
    return add_ground_shadow(img, 192, 326, 138, 28, (88, 104, 68), 46)


# ==============================================================================
# 2. ROSE CORRIDOR (蔷薇回廊): Blush Hatbox + Fluffy Rosebud Bush
# ==============================================================================
def make_rose_hatbox() -> Image.Image:
    ink_rgb = (134, 92, 102)
    ink = (*ink_rgb, 255)
    body, lid = draw_rounded_box_25d(
        ink_rgb=ink_rgb,
        body_top_col=(255, 226, 230),
        body_bot_col=(242, 186, 198),
        lid_hi_col=(255, 242, 244),
        lid_lo_col=(248, 204, 214),
        box_rect=(56, 148, 328, 326),
        lid_rect=(44, 100, 340, 176),
        corner_r=48,
    )
    # Delicate pastel cream vertical pastry stripes on hatbox body
    st = Image.new("RGBA", (SZ, SZ), (0, 0, 0, 0))
    sd = ImageDraw.Draw(st, "RGBA")
    for x in (96, 144, 240, 288):
        sd.rounded_rectangle((x - 10, 176, x + 10, 314), radius=8, fill=(255, 248, 244, 128))
    body = Image.alpha_composite(body, st)

    # Silky champagne-gold vertical ribbon on body
    d_b = ImageDraw.Draw(body, "RGBA")
    d_b.rectangle((170, 166, 214, 322), fill=(252, 226, 168, 255), outline=ink, width=5)
    d_b.rectangle((180, 170, 194, 318), fill=(255, 244, 206, 220))

    # Scalloped lace pearl trim along bottom edge of lid
    d_l = ImageDraw.Draw(lid, "RGBA")
    for x in range(72, 320, 28):
        d_l.ellipse((x - 10, 160, x + 10, 180), fill=(255, 248, 242, 255), outline=ink, width=4)

    img = Image.alpha_composite(body, lid)
    d = ImageDraw.Draw(img, "RGBA")
    draw_bow(d, 192, 102, 1.05, (250, 214, 146, 255), (255, 240, 198, 255), ink)
    draw_soft_leaf(d, 142, 92, -38, 22, 11, (172, 208, 152, 255), (124, 164, 110, 255), ink)
    draw_soft_leaf(d, 242, 92, 38, 22, 11, (172, 208, 152, 255), (124, 164, 110, 255), ink)
    draw_soft_rose(d, 192, 96, 26, (246, 152, 172, 255), (255, 194, 208, 255), (255, 236, 240, 255), ink)
    return add_ground_shadow(img, 192, 328, 132, 26, (124, 86, 96), 44)


def make_rose_bush() -> Image.Image:
    ink_rgb = (112, 94, 96)
    ink = (*ink_rgb, 255)
    puffs = [
        (192, 134, 90, 74),
        (124, 174, 78, 66),
        (260, 174, 78, 66),
        (192, 204, 100, 74),
        (106, 242, 68, 56),
        (278, 242, 68, 56),
        (162, 268, 76, 54),
        (224, 268, 76, 54),
    ]
    img = draw_fluffy_bush_base(
        ink_rgb=ink_rgb,
        col_hi=(200, 224, 176),
        col_mid=(164, 198, 146),
        col_lo=(134, 170, 124),
        puffs=puffs,
    )
    d = ImageDraw.Draw(img, "RGBA")
    # Delicate pearl garland drape across bush
    for i in range(9):
        t = i / 8.0
        px = 104 + t * 176
        py = 192 + math.sin(t * math.pi) * 42
        d.ellipse((px - 7, py - 7, px + 7, py + 7), fill=(255, 248, 240, 255), outline=ink, width=3)
    # Soft blush roses nestled across the mound
    draw_soft_rose(d, 192, 128, 30, (246, 154, 174, 255), (255, 196, 210, 255), (255, 236, 240, 255), ink)
    draw_soft_rose(d, 126, 204, 25, (250, 174, 190, 255), (255, 210, 220, 255), (255, 242, 245, 255), ink)
    draw_soft_rose(d, 258, 202, 25, (246, 154, 174, 255), (255, 196, 210, 255), (255, 236, 240, 255), ink)
    draw_soft_rose(d, 192, 258, 24, (255, 204, 196, 255), (255, 228, 220, 255), (255, 248, 244, 255), ink)
    return add_ground_shadow(img, 192, 326, 138, 28, (112, 88, 94), 44)


# ==============================================================================
# 3. TERRACED NURSERY (阶梯花圃): Mint Ceramic Seedling Box + Hydrangea Basket
# ==============================================================================
def make_nursery_planter() -> Image.Image:
    ink_rgb = (84, 112, 102)
    ink = (*ink_rgb, 255)
    body, rim = draw_rounded_box_25d(
        ink_rgb=ink_rgb,
        body_top_col=(198, 238, 222),
        body_bot_col=(154, 212, 194),
        lid_hi_col=(224, 250, 238),
        lid_lo_col=(178, 228, 212),
        box_rect=(56, 166, 328, 326),
        lid_rect=(46, 134, 338, 190),
        corner_r=36,
    )
    # Soft slatted wood grooves + little ceramic heart badge
    d_b = ImageDraw.Draw(body, "RGBA")
    for y in (224, 274):
        d_b.line((68, y, 316, y), fill=(116, 168, 152, 140), width=4)
        d_b.line((68, y - 4, 316, y - 4), fill=(238, 255, 248, 130), width=3)
    # Cream porcelain label plate on front
    d_b.rounded_rectangle((146, 216, 238, 272), radius=18, fill=(255, 250, 236, 255), outline=ink, width=5)
    draw_soft_leaf(d_b, 180, 246, -32, 15, 8, (164, 218, 138, 255), (110, 166, 98, 255), ink)
    draw_soft_leaf(d_b, 206, 246, 32, 15, 8, (164, 218, 138, 255), (110, 166, 98, 255), ink)

    img = Image.alpha_composite(body, rim)
    d = ImageDraw.Draw(img, "RGBA")
    # Cozy warm soil mound inside rim
    d.ellipse((68, 138, 316, 180), fill=(176, 144, 118, 255), outline=ink, width=4)
    d.ellipse((84, 144, 300, 174), fill=(196, 164, 134, 255))

    # Overflowing lush baby leaves & soft nursery blossoms!
    draw_soft_leaf(d, 108, 148, -54, 34, 16, (164, 220, 148, 255), (112, 168, 104, 255), ink)
    draw_soft_leaf(d, 276, 148, 54, 34, 16, (164, 220, 148, 255), (112, 168, 104, 255), ink)
    draw_soft_leaf(d, 146, 128, -32, 34, 17, (186, 234, 162, 255), (126, 182, 112, 255), ink)
    draw_soft_leaf(d, 238, 128, 32, 34, 17, (186, 234, 162, 255), (126, 182, 112, 255), ink)
    draw_soft_leaf(d, 192, 112, -88, 30, 15, (200, 242, 172, 255), (138, 192, 118, 255), ink)
    draw_soft_flower(d, 132, 122, 27, (186, 226, 255, 255), (255, 234, 146, 255), ink, petals=5)
    draw_soft_flower(d, 252, 124, 26, (255, 250, 234, 255), (255, 222, 126, 255), ink, petals=5)
    draw_soft_flower(d, 192, 96, 30, (198, 234, 255, 255), (255, 236, 146, 255), ink, petals=5)
    draw_soft_flower(d, 164, 150, 20, (255, 244, 192, 255), (248, 194, 110, 255), ink, petals=5)
    draw_soft_flower(d, 222, 152, 20, (206, 244, 228, 255), (255, 234, 146, 255), ink, petals=5)
    return add_ground_shadow(img, 192, 328, 132, 26, (82, 114, 104), 46)


def make_nursery_hydrangea_basket() -> Image.Image:
    ink_rgb = (94, 106, 98)
    ink = (*ink_rgb, 255)
    # Soft sky-blue & mint fluffy hydrangea bush tucked in a creamy shallow oat basket!
    puffs = [
        (192, 124, 88, 72),
        (124, 162, 74, 62),
        (260, 162, 74, 62),
        (192, 182, 98, 66),
    ]
    foliage = draw_fluffy_bush_base(
        ink_rgb=ink_rgb,
        col_hi=(204, 238, 255),
        col_mid=(174, 218, 248),
        col_lo=(146, 196, 234),
        puffs=puffs,
    )
    df = ImageDraw.Draw(foliage, "RGBA")
    # Mint leaves peeking around sides
    draw_soft_leaf(df, 88, 192, -32, 32, 16, (176, 226, 174, 255), (122, 176, 126, 255), ink)
    draw_soft_leaf(df, 296, 192, 32, 32, 16, (176, 226, 174, 255), (122, 176, 126, 255), ink)
    # Hydrangea 4-petal floret clusters
    for fx, fy, fr, fc in [
        (152, 126, 22, (218, 242, 255, 255)),
        (224, 122, 22, (206, 236, 255, 255)),
        (190, 164, 24, (232, 248, 255, 255)),
        (128, 174, 20, (204, 238, 244, 255)),
        (254, 172, 20, (214, 240, 255, 255)),
    ]:
        draw_soft_flower(df, fx, fy, fr, fc, (255, 242, 186, 255), ink, petals=4, outline_w=3)

    # Cozy creamy oat-wicker basket lower half
    basket_mask = Image.new("L", (SZ, SZ), 0)
    ImageDraw.Draw(basket_mask).rounded_rectangle((62, 194, 322, 326), radius=54, fill=255)
    basket = soft_vertical_gradient_mask(SZ, basket_mask, 194, 326, (252, 238, 212), (226, 202, 166))
    db = ImageDraw.Draw(basket, "RGBA")
    for y in (238, 276):
        db.line((76, y, 308, y), fill=(184, 156, 122, 115), width=4)
        db.line((76, y - 4, 308, y - 4), fill=(255, 250, 238, 120), width=3)
    basket = add_soft_outline(basket, ink_rgb, thickness=5)

    # Soft celadon ribbon bow around basket rim
    rim_m = Image.new("L", (SZ, SZ), 0)
    ImageDraw.Draw(rim_m).rounded_rectangle((54, 190, 330, 226), radius=18, fill=255)
    rim = soft_vertical_gradient_mask(SZ, rim_m, 190, 226, (255, 246, 226), (236, 214, 178))
    rim = add_soft_outline(rim, ink_rgb, thickness=5)

    img = Image.alpha_composite(foliage, basket)
    img = Image.alpha_composite(img, rim)
    d = ImageDraw.Draw(img, "RGBA")
    draw_bow(d, 192, 228, 0.72, (166, 224, 208, 255), (210, 246, 236, 255), ink)
    return add_ground_shadow(img, 192, 328, 130, 26, (86, 108, 102), 46)


# ==============================================================================
# 4. STARLEAF PLAZA (星叶广场): Dreamy Lilac Star Box + Star-Cloud Foliage Bush
# ==============================================================================
def make_starleaf_box() -> Image.Image:
    ink_rgb = (106, 94, 134)
    ink = (*ink_rgb, 255)
    body, lid = draw_rounded_box_25d(
        ink_rgb=ink_rgb,
        body_top_col=(224, 214, 252),
        body_bot_col=(186, 174, 232),
        lid_hi_col=(242, 236, 255),
        lid_lo_col=(204, 194, 244),
        box_rect=(56, 146, 328, 326),
        lid_rect=(44, 98, 340, 178),
        corner_r=44,
    )
    # Soft periwinkle-gold scalloped trim & tiny twilight stars on body
    db = ImageDraw.Draw(body, "RGBA")
    # Creamy pearl corner clasps (gentle, soft gold-cream)
    for cx, cy in ((82, 298), (302, 298)):
        db.ellipse((cx - 16, cy - 16, cx + 16, cy + 16), fill=(255, 242, 186, 255), outline=ink, width=4)
    # Soft creamy-gold center ribbon + glowing star charm!
    db.rectangle((170, 168, 214, 322), fill=(255, 240, 182, 255), outline=ink, width=5)
    db.rectangle((180, 172, 194, 318), fill=(255, 250, 220, 230))
    draw_soft_star(db, 114, 232, 14, 6, (255, 248, 214, 235), None, pts_n=4)
    draw_soft_star(db, 272, 238, 13, 5, (255, 248, 214, 235), None, pts_n=4)

    img = Image.alpha_composite(body, lid)
    d = ImageDraw.Draw(img, "RGBA")
    # Soft pastel crescent & star medallion on front clasp
    draw_soft_star(d, 192, 228, 30, 14, (255, 234, 144, 255), ink, pts_n=5)
    draw_soft_star(d, 192, 228, 16, 7, (255, 252, 226, 255), None, pts_n=5)
    # Plush lilac-gold bow on top
    draw_bow(d, 192, 98, 1.0, (255, 234, 152, 255), (255, 250, 214, 255), ink)
    draw_soft_star(d, 104, 116, 15, 6, (255, 246, 192, 255), ink, pts_n=4)
    draw_soft_star(d, 280, 114, 14, 5, (255, 246, 192, 255), ink, pts_n=4)
    return add_ground_shadow(img, 192, 328, 132, 26, (98, 92, 132), 46)


def make_starleaf_cloud_bush() -> Image.Image:
    ink_rgb = (108, 98, 136)
    ink = (*ink_rgb, 255)
    puffs = [
        (192, 126, 86, 70),
        (114, 164, 72, 64),
        (270, 164, 72, 64),
        (152, 214, 84, 68),
        (234, 214, 84, 68),
        (100, 248, 62, 52),
        (284, 248, 62, 52),
        (192, 266, 86, 56),
    ]
    # Dreamy pastel lavender-periwinkle cloud foliage matching decor_starleaf.png!
    img = draw_fluffy_bush_base(
        ink_rgb=ink_rgb,
        col_hi=(242, 228, 255),
        col_mid=(212, 202, 250),
        col_lo=(178, 178, 238),
        puffs=puffs,
    )
    d = ImageDraw.Draw(img, "RGBA")
    # Delicate hanging gold star charms at left & right edges (matching decor_starleaf bonsai!)
    for hx, hy0, hy1 in ((90, 264, 304), (294, 264, 304)):
        d.line((hx, hy0, hx, hy1), fill=(224, 194, 112, 210), width=3)
        draw_soft_star(d, hx, hy1 + 6, 13, 6, (255, 238, 146, 255), ink, pts_n=5)
    # Twinkling butter-gold stars & pale-blue starlight blossoms
    draw_soft_star(d, 192, 132, 28, 13, (255, 238, 152, 255), ink, pts_n=5)
    draw_soft_star(d, 192, 132, 14, 6, (255, 252, 230, 255), None, pts_n=5)
    draw_soft_star(d, 128, 198, 20, 9, (255, 244, 176, 255), ink, pts_n=4)
    draw_soft_star(d, 258, 194, 22, 10, (206, 240, 255, 255), ink, pts_n=4)
    draw_soft_star(d, 194, 246, 20, 9, (255, 242, 166, 255), ink, pts_n=5)
    draw_soft_flower(d, 244, 252, 18, (255, 250, 244, 255), (255, 230, 138, 255), ink, petals=5, outline_w=3)
    draw_soft_flower(d, 142, 256, 17, (218, 242, 255, 255), (255, 234, 148, 255), ink, petals=5, outline_w=3)
    return add_ground_shadow(img, 192, 326, 138, 28, (96, 90, 130), 46)


# ==============================================================================
# 5. NEW YEAR FAIR (新春庙会): Soft Coral Lunar Sweetbox + Lucky Tangerine Basket
# ==============================================================================
def make_newyear_sweetbox() -> Image.Image:
    ink_rgb = (132, 82, 72)
    ink = (*ink_rgb, 255)
    body, lid = draw_rounded_box_25d(
        ink_rgb=ink_rgb,
        body_top_col=(255, 236, 212),
        body_bot_col=(244, 208, 172),
        lid_hi_col=(252, 152, 132),
        lid_lo_col=(234, 114, 98),
        box_rect=(56, 148, 328, 326),
        lid_rect=(44, 98, 340, 178),
        corner_r=44,
    )
    # Soft apricot-gold lattice band + auspicious round coin clasp on ivory lower body
    db = ImageDraw.Draw(body, "RGBA")
    db.rectangle((170, 168, 214, 322), fill=(244, 136, 116, 255), outline=ink, width=5)
    db.rectangle((180, 172, 194, 318), fill=(255, 176, 156, 215))
    # Cute lucky gold medallion in center
    db.ellipse((158, 206, 226, 274), fill=(255, 224, 128, 255), outline=ink, width=5)
    db.ellipse((168, 216, 216, 264), fill=(255, 242, 178, 255))
    db.rounded_rectangle((182, 230, 202, 250), radius=4, fill=(242, 124, 104, 255), outline=ink, width=4)

    img = Image.alpha_composite(body, lid)
    d = ImageDraw.Draw(img, "RGBA")
    # Silky golden bow & soft pink plum blossom sprig on lid
    draw_bow(d, 192, 98, 1.0, (255, 218, 114, 255), (255, 242, 176, 255), ink)
    draw_soft_flower(d, 114, 132, 22, (255, 214, 220, 255), (255, 224, 118, 255), ink, petals=5)
    draw_soft_flower(d, 272, 132, 20, (255, 224, 228, 255), (255, 224, 118, 255), ink, petals=5)
    return add_ground_shadow(img, 192, 328, 132, 26, (132, 84, 72), 46)


def make_newyear_tangerine_basket() -> Image.Image:
    ink_rgb = (128, 88, 66)
    ink = (*ink_rgb, 255)

    # Top pile of plump pastel lucky kumquats/tangerines & soft green leaves!
    fruit_layer, fd = new_canvas()
    draw_soft_leaf(fd, 102, 162, -38, 32, 16, (164, 214, 122, 255), (112, 166, 82, 255), ink)
    draw_soft_leaf(fd, 282, 162, 38, 32, 16, (164, 214, 122, 255), (112, 166, 82, 255), ink)
    draw_soft_leaf(fd, 192, 86, -68, 24, 12, (182, 226, 134, 255), (124, 176, 90, 255), ink)

    tangerines = [
        (134, 168, 52, 46),
        (250, 168, 52, 46),
        (192, 136, 56, 50),
        (192, 184, 58, 48),
    ]
    for tx, ty, rx, ry in tangerines:
        tm = Image.new("L", (SZ, SZ), 0)
        ImageDraw.Draw(tm).ellipse((tx - rx, ty - ry, tx + rx, ty + ry), fill=255)
        t_img = soft_radial_gradient_mask(SZ, tm, (tx - rx * 0.25, ty - ry * 0.30), rx * 1.35, (255, 214, 124), (246, 146, 76))
        td = ImageDraw.Draw(t_img, "RGBA")
        td.ellipse((tx - rx * 0.52, ty - ry * 0.52, tx - rx * 0.12, ty - ry * 0.18), fill=(255, 244, 198, 175))
        t_img = add_soft_outline(t_img, ink_rgb, thickness=5)
        fruit_layer = Image.alpha_composite(fruit_layer, t_img)

    # Cozy warm bamboo woven basket below
    bm = Image.new("L", (SZ, SZ), 0)
    ImageDraw.Draw(bm).rounded_rectangle((60, 188, 324, 326), radius=54, fill=255)
    basket = soft_vertical_gradient_mask(SZ, bm, 188, 326, (252, 224, 168), (222, 182, 124))
    db = ImageDraw.Draw(basket, "RGBA")
    for y in (232, 272):
        db.line((76, y, 308, y), fill=(182, 136, 86, 120), width=4)
        db.line((76, y - 4, 308, y - 4), fill=(255, 246, 216, 125), width=3)
    basket = add_soft_outline(basket, ink_rgb, thickness=5)

    # Rim + festive soft coral silk tie
    rm = Image.new("L", (SZ, SZ), 0)
    ImageDraw.Draw(rm).rounded_rectangle((50, 184, 334, 220), radius=18, fill=255)
    rim = soft_vertical_gradient_mask(SZ, rm, 184, 220, (255, 238, 194), (234, 198, 138))
    rim = add_soft_outline(rim, ink_rgb, thickness=5)

    img = Image.alpha_composite(fruit_layer, basket)
    img = Image.alpha_composite(img, rim)
    d = ImageDraw.Draw(img, "RGBA")
    draw_bow(d, 192, 226, 0.78, (244, 124, 108, 255), (255, 174, 158, 255), ink)
    return add_ground_shadow(img, 192, 328, 132, 26, (128, 86, 66), 46)


# ==============================================================================
# 6. CHRISTMAS TOWN (圣诞雪镇): Snow-Dusted Berry Gift Box + Snowy Pine Bush
# ==============================================================================
def make_christmas_giftbox() -> Image.Image:
    ink_rgb = (114, 88, 92)
    ink = (*ink_rgb, 255)
    body, lid = draw_rounded_box_25d(
        ink_rgb=ink_rgb,
        body_top_col=(246, 156, 162),
        body_bot_col=(222, 118, 128),
        lid_hi_col=(255, 246, 242),
        lid_lo_col=(236, 244, 252),
        box_rect=(56, 148, 328, 326),
        lid_rect=(44, 100, 340, 176),
        corner_r=42,
    )
    # Soft cream snowflake dots & golden-cream gift ribbon on cozy berry box
    db = ImageDraw.Draw(body, "RGBA")
    for sx, sy, sr in ((96, 212, 8), (128, 278, 7), (288, 218, 8), (258, 282, 7), (110, 248, 5), (274, 250, 5)):
        db.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=(255, 250, 246, 185))
    db.rectangle((170, 168, 214, 322), fill=(255, 236, 162, 255), outline=ink, width=5)
    db.rectangle((180, 172, 194, 318), fill=(255, 248, 206, 225))

    # Puffy melted snow-icing scalloped edge across top lid!
    dl = ImageDraw.Draw(lid, "RGBA")
    for x, r in ((80, 22), (124, 26), (170, 24), (218, 26), (264, 24), (306, 20)):
        dl.ellipse((x - r, 154 - r * 0.5, x + r, 166 + r * 0.6), fill=(252, 254, 255, 255))
    # Re-outline snow lid softly
    snow_cap = Image.new("L", (SZ, SZ), 0)
    sd = ImageDraw.Draw(snow_cap)
    sd.rounded_rectangle((46, 100, 338, 168), radius=32, fill=255)
    for x, r in ((80, 22), (124, 26), (170, 24), (218, 26), (264, 24), (306, 20)):
        sd.ellipse((x - r, 146, x + r, 168 + r * 0.5), fill=255)
    snow_lid = soft_vertical_gradient_mask(SZ, snow_cap, 100, 184, (255, 255, 255), (224, 238, 252))
    snow_lid = add_soft_outline(snow_lid, ink_rgb, thickness=5)

    img = Image.alpha_composite(body, snow_lid)
    d = ImageDraw.Draw(img, "RGBA")
    draw_bow(d, 192, 96, 1.02, (255, 226, 134, 255), (255, 246, 196, 255), ink)
    # Cute little holly leaves & berries beside bow
    draw_soft_leaf(d, 136, 114, -26, 22, 11, (146, 202, 154, 255), (100, 154, 112, 255), ink)
    draw_soft_leaf(d, 248, 114, 26, 22, 11, (146, 202, 154, 255), (100, 154, 112, 255), ink)
    for bx, by in ((184, 116), (200, 116), (192, 108)):
        d.ellipse((bx - 8, by - 8, bx + 8, by + 8), fill=(238, 108, 114, 255), outline=ink, width=3)
    return add_ground_shadow(img, 192, 328, 132, 26, (94, 110, 132), 46)


def make_christmas_snowy_pine_bush() -> Image.Image:
    ink_rgb = (88, 106, 114)
    ink = (*ink_rgb, 255)
    # Cozy 2-tier mini storybook snowy pine shrub silhouette!
    puffs = [
        (192, 124, 66, 62),
        (142, 174, 62, 54),
        (242, 174, 62, 54),
        (192, 196, 86, 62),
        (106, 246, 68, 54),
        (278, 246, 68, 54),
        (164, 268, 78, 54),
        (222, 268, 78, 54),
    ]
    bush = draw_fluffy_bush_base(
        ink_rgb=ink_rgb,
        col_hi=(174, 222, 196),
        col_mid=(138, 194, 172),
        col_lo=(106, 164, 148),
        puffs=puffs,
    )
    # Two-tier fluffy snow pillows draped gently over upper crown & lower bough shoulders!
    snow_m = Image.new("L", (SZ, SZ), 0)
    smd = ImageDraw.Draw(snow_m)
    for px, py, rx, ry in (
        (192, 110, 62, 42),
        (148, 132, 38, 26),
        (236, 132, 38, 26),
        (184, 140, 34, 22),
        (206, 140, 34, 22),
        # Lower tier snow trim puffs
        (114, 212, 42, 24),
        (270, 212, 42, 24),
    ):
        smd.ellipse((px - rx, py - ry, px + rx, py + ry), fill=255)
    snow = soft_vertical_gradient_mask(SZ, snow_m, 64, 236, (255, 255, 255), (222, 238, 252))
    snow = add_soft_outline(snow, ink_rgb, thickness=4)

    img = Image.alpha_composite(bush, snow)
    d = ImageDraw.Draw(img, "RGBA")
    # Cute warm golden star topper, fairy baubles & holly berries
    draw_soft_star(d, 192, 72, 25, 11, (255, 232, 132, 255), ink, pts_n=5)
    draw_soft_star(d, 192, 72, 12, 5, (255, 252, 224, 255), None, pts_n=5)
    # Soft warm-gold glowing fairy ornaments
    for ox, oy, oc in (
        (158, 186, (255, 228, 138, 255)),
        (226, 186, (255, 228, 138, 255)),
        (192, 236, (255, 236, 166, 255)),
        (124, 258, (204, 238, 255, 255)),
        (260, 258, (204, 238, 255, 255)),
    ):
        d.ellipse((ox - 12, oy - 12, ox + 12, oy + 12), fill=oc, outline=ink, width=3)
        d.ellipse((ox - 6, oy - 7, ox, oy - 1), fill=(255, 255, 250, 210))
    for bx, by in ((152, 242), (164, 248), (222, 242), (234, 248)):
        d.ellipse((bx - 9, by - 9, bx + 9, by + 9), fill=(242, 118, 122, 255), outline=ink, width=3)
        d.ellipse((bx - 4, by - 5, bx, by - 1), fill=(255, 232, 232, 220))
    return add_ground_shadow(img, 192, 328, 136, 26, (94, 116, 136), 46)


# ==============================================================================
# 7. UNIVERSAL SOFT PASTEL POOF & PETAL BREAK ANIMATION (64x64)
# ==============================================================================
def make_soft_break_frame(stage: int) -> Image.Image:
    """stage 0 = plush pop puff, 1 = expanding petals & sparkles, 2 = fading stardust."""
    sz = 256
    img, d = new_canvas(sz)
    ink = (128, 102, 92, 185)
    cx, cy = 128.0, 128.0

    if stage == 0:
        # Organic 7-puff creamy pastel marshmallow burst cloud
        clouds = [
            (128, 128, 52, (255, 252, 244, 235)),
            (86, 110, 34, (255, 242, 236, 225)),
            (168, 104, 36, (255, 246, 226, 225)),
            (124, 82, 32, (255, 250, 238, 225)),
            (84, 152, 30, (238, 250, 238, 225)),
            (172, 154, 32, (246, 238, 252, 225)),
            (132, 172, 28, (255, 246, 234, 225)),
        ]
        for px, py, r, col in clouds:
            d.ellipse((px - r, py - r, px + r, py + r), fill=col, outline=ink, width=4)
        for px, py, r, col in clouds:
            d.ellipse((px - r * 0.88, py - r * 0.88, px + r * 0.88, py + r * 0.88), fill=col)
        draw_soft_star(d, 128, 128, 26, 10, (255, 234, 148, 255), ink, pts_n=4)
        draw_soft_star(d, 90, 92, 13, 5, (255, 244, 184, 240), None, pts_n=4)
        draw_soft_star(d, 168, 162, 12, 5, (255, 244, 184, 240), None, pts_n=4)
    elif stage == 1:
        # Drifting pastel petals, soft puff rings & twinkling stars
        ring_puffs = [
            (62, 74, 24, (255, 248, 236, 200)),
            (194, 70, 22, (255, 232, 236, 200)),
            (54, 178, 22, (230, 248, 236, 200)),
            (198, 180, 24, (242, 234, 255, 200)),
            (128, 48, 18, (255, 246, 214, 200)),
            (128, 206, 18, (255, 242, 234, 200)),
        ]
        for px, py, r, col in ring_puffs:
            d.ellipse((px - r, py - r, px + r, py + r), fill=col, outline=(136, 112, 102, 130), width=3)
        draw_soft_star(d, 92, 112, 18, 7, (255, 236, 146, 240), ink, pts_n=4)
        draw_soft_star(d, 166, 138, 16, 6, (255, 244, 178, 240), ink, pts_n=4)
        draw_soft_leaf(d, 152, 82, 35, 16, 8, (186, 232, 164, 235), (132, 182, 116, 210), ink)
        draw_soft_leaf(d, 102, 172, -32, 15, 8, (255, 208, 216, 235), (236, 164, 178, 210), ink)
    else:
        # Tiny fading sparkles & soft cotton wisps
        for px, py, r, col in (
            (52, 66, 12, (255, 246, 224, 145)),
            (204, 62, 11, (255, 230, 236, 140)),
            (46, 186, 11, (226, 246, 236, 135)),
            (206, 190, 12, (238, 230, 255, 140)),
            (128, 42, 10, (255, 244, 206, 130)),
            (132, 212, 10, (255, 238, 230, 130)),
        ):
            d.ellipse((px - r, py - r, px + r, py + r), fill=col)
        draw_soft_star(d, 82, 96, 11, 4, (255, 238, 156, 165), None, pts_n=4)
        draw_soft_star(d, 176, 158, 10, 4, (255, 242, 172, 155), None, pts_n=4)
        draw_soft_star(d, 164, 88, 8, 3, (255, 250, 224, 145), None, pts_n=4)

    img = img.filter(ImageFilter.GaussianBlur(radius=0.6))
    return img.resize((64, 64), Image.Resampling.LANCZOS)


def save_png(img: Image.Image, filename: str, out_sz: int = 96) -> Image.Image:
    path = os.path.join(TILE_DIR, filename)
    out = img.resize((out_sz, out_sz), Image.Resampling.LANCZOS) if img.width != out_sz else img
    out.save(path, "PNG")
    print(f"Saved art/tiles/{filename} ({out.width}x{out.height})")
    return out


def build_theme_qa_sheet(generated: dict[str, Image.Image]) -> None:
    """Composite all 6 map themes' new crate + crate_alt onto their REAL tinted map floor
    right next to their real border wall & decor prop so visual harmony is 100% verifiable!"""
    themes = [
        ("garden", "crate_intact.png", "crate_alt_garden.png", "grass", (1.0, 1.0, 0.97)),
        ("rose", "crate_rose.png", "crate_alt_rose.png", "stone", (1.0, 0.955, 0.955)),
        ("nursery", "crate_nursery.png", "crate_alt_nursery.png", "stone", (0.985, 0.995, 0.955)),
        ("starleaf", "crate_starleaf.png", "crate_alt_starleaf.png", "grass", (0.975, 0.990, 0.985)),
        ("newyear", "crate_newyear.png", "crate_alt_newyear.png", "stone", (1.0, 0.955, 0.905)),
        ("christmas", "crate_christmas.png", "crate_alt_christmas.png", "stone", (0.935, 0.968, 1.0)),
    ]
    cell = 96
    cols = 4  # [border, crate, crate_alt, decor]
    w = cols * cell * 2 + 24
    h = 3 * cell + 96
    qa = Image.new("RGBA", (w, h), (248, 245, 236, 255))

    grass_a = Image.open(os.path.join(TILE_DIR, "tile_grass_01.png")).convert("RGBA").resize((cell, cell), Image.Resampling.LANCZOS)
    grass_b = Image.open(os.path.join(TILE_DIR, "tile_grass_02.png")).convert("RGBA").resize((cell, cell), Image.Resampling.LANCZOS)
    stone_a = Image.open(os.path.join(TILE_DIR, "tile_stone_01.png")).convert("RGBA").resize((cell, cell), Image.Resampling.LANCZOS)
    stone_b = Image.open(os.path.join(TILE_DIR, "tile_stone_02.png")).convert("RGBA").resize((cell, cell), Image.Resampling.LANCZOS)

    def tint_tile(im: Image.Image, rgb_mul: tuple[float, float, float]) -> Image.Image:
        arr = np.array(im, dtype=np.float32)
        arr[:, :, 0] = np.clip(arr[:, :, 0] * rgb_mul[0], 0, 255)
        arr[:, :, 1] = np.clip(arr[:, :, 1] * rgb_mul[1], 0, 255)
        arr[:, :, 2] = np.clip(arr[:, :, 2] * rgb_mul[2], 0, 255)
        return Image.fromarray(arr.astype(np.uint8), "RGBA")

    for idx, (tid, c1_name, c2_name, fset, ftint) in enumerate(themes):
        block_col = idx % 2
        block_row = idx // 2
        ox = block_col * (cols * cell + 24)
        oy = block_row * cell
        fa = tint_tile(grass_a if fset == "grass" else stone_a, ftint)
        fb = tint_tile(grass_b if fset == "grass" else stone_b, ftint)

        border_path = os.path.join(TILE_DIR, "wall_border.png" if tid == "garden" else f"wall_border_{tid}.png")
        decor_path = os.path.join(TILE_DIR, f"decor_{tid}.png")
        sprites = [
            Image.open(border_path).convert("RGBA").resize((cell, cell), Image.Resampling.LANCZOS),
            generated[c1_name],
            generated[c2_name],
            Image.open(decor_path).convert("RGBA").resize((cell, cell), Image.Resampling.LANCZOS),
        ]
        for ci, sp in enumerate(sprites):
            tile_bg = fa if (ci + block_row) % 2 == 0 else fb
            qa.alpha_composite(tile_bg, (ox + ci * cell, oy))
            qa.alpha_composite(sp, (ox + ci * cell, oy))

    # Bottom row: break frames on meadow green
    by = 3 * cell
    for bi in range(3):
        qa.alpha_composite(grass_a, (bi * cell, by))
        brk = generated[f"crate_break_0{bi + 1}.png"].resize((cell, cell), Image.Resampling.LANCZOS)
        qa.alpha_composite(brk, (bi * cell, by))

    out_path = os.path.join(ROOT, "_tmp_soft_crates_qa.png")
    qa.save(out_path, "PNG")
    print(f"Saved QA sheet: {out_path}")


def main() -> None:
    generated: dict[str, Image.Image] = {}
    generated["crate_intact.png"] = save_png(make_garden_picnic_basket(), "crate_intact.png", 96)
    generated["crate_alt_garden.png"] = save_png(make_garden_daisy_bush(), "crate_alt_garden.png", 96)
    generated["crate_rose.png"] = save_png(make_rose_hatbox(), "crate_rose.png", 96)
    generated["crate_alt_rose.png"] = save_png(make_rose_bush(), "crate_alt_rose.png", 96)
    generated["crate_nursery.png"] = save_png(make_nursery_planter(), "crate_nursery.png", 96)
    generated["crate_alt_nursery.png"] = save_png(make_nursery_hydrangea_basket(), "crate_alt_nursery.png", 96)
    generated["crate_starleaf.png"] = save_png(make_starleaf_box(), "crate_starleaf.png", 96)
    generated["crate_alt_starleaf.png"] = save_png(make_starleaf_cloud_bush(), "crate_alt_starleaf.png", 96)
    generated["crate_newyear.png"] = save_png(make_newyear_sweetbox(), "crate_newyear.png", 96)
    generated["crate_alt_newyear.png"] = save_png(make_newyear_tangerine_basket(), "crate_alt_newyear.png", 96)
    generated["crate_christmas.png"] = save_png(make_christmas_giftbox(), "crate_christmas.png", 96)
    generated["crate_alt_christmas.png"] = save_png(make_christmas_snowy_pine_bush(), "crate_alt_christmas.png", 96)

    for i in range(3):
        name = f"crate_break_0{i + 1}.png"
        generated[name] = save_png(make_soft_break_frame(i), name, 64)

    build_theme_qa_sheet(generated)


if __name__ == "__main__":
    main()
