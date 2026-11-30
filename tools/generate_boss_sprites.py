from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = Path(__file__).resolve().parent.parent / "art" / "bosses"
SIZE = 1024
FINAL_SIZE = 256
INK = (54, 34, 26, 255)
INK_COLD = (38, 48, 72, 255)


def radial_glow(base: Image.Image, center: tuple[float, float], radius: float, color: tuple[int, int, int, int]) -> None:
    overlay = Image.new("RGBA", base.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    steps = 18
    cx, cy = center
    r0, g0, b0, a0 = color
    for i in range(steps, 0, -1):
        t = i / steps
        r = radius * t
        a = int(a0 * ((1.0 - t) ** 1.55) / (steps * 0.22))
        a = max(0, min(255, a))
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(r0, g0, b0, a))
    base.alpha_composite(overlay)


def draw_shaded_ellipse(
    img: Image.Image,
    bbox: tuple[float, float, float, float],
    base_col: tuple[int, int, int],
    shade_col: tuple[int, int, int],
    hi_col: tuple[int, int, int],
    outline_col: tuple[int, int, int, int] = INK,
    outline_w: int = 16,
) -> None:
    x0, y0, x1, y1 = bbox
    w = x1 - x0
    h = y1 - y0
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse(bbox, fill=(*shade_col, 255))
    # Main lit body offset toward top-left
    d.ellipse((x0 + w * 0.03, y0 + h * 0.02, x1 - w * 0.09, y1 - h * 0.14), fill=(*base_col, 255))
    # Specular highlight
    d.ellipse((x0 + w * 0.14, y0 + h * 0.10, x0 + w * 0.56, y0 + h * 0.38), fill=(*hi_col, 195))
    # Clip inner shading strictly inside ellipse mask
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).ellipse(bbox, fill=255)
    clipped = Image.new("RGBA", img.size, (0, 0, 0, 0))
    clipped.paste(layer, (0, 0), mask)
    d2 = ImageDraw.Draw(clipped)
    d2.ellipse(bbox, outline=outline_col, width=outline_w)
    img.alpha_composite(clipped)


def draw_rounded_box(
    img: Image.Image,
    bbox: tuple[float, float, float, float],
    radius: float,
    base_col: tuple[int, int, int],
    shade_col: tuple[int, int, int],
    hi_col: tuple[int, int, int],
    outline_col: tuple[int, int, int, int] = INK,
    outline_w: int = 16,
) -> None:
    x0, y0, x1, y1 = bbox
    w = x1 - x0
    h = y1 - y0
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle(bbox, radius=radius, fill=(*shade_col, 255))
    d.rounded_rectangle((x0 + w * 0.02, y0 + h * 0.02, x1 - w * 0.07, y1 - h * 0.13), radius=radius * 0.9, fill=(*base_col, 255))
    d.rounded_rectangle((x0 + w * 0.10, y0 + h * 0.07, x0 + w * 0.72, y0 + h * 0.24), radius=radius * 0.5, fill=(*hi_col, 175))
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(bbox, radius=radius, fill=255)
    clipped = Image.new("RGBA", img.size, (0, 0, 0, 0))
    clipped.paste(layer, (0, 0), mask)
    ImageDraw.Draw(clipped).rounded_rectangle(bbox, radius=radius, outline=outline_col, width=outline_w)
    img.alpha_composite(clipped)


def build_compute_behemoth() -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))

    # 1. Floating golden-cyan holographic rune aura rings behind torso
    radial_glow(img, (512, 540), 430, (255, 198, 72, 165))
    radial_glow(img, (512, 520), 340, (96, 224, 255, 130))
    d = ImageDraw.Draw(img)
    # Orbiting clockwork token halo behind boss
    ring_bbox = (130, 170, 894, 910)
    d.arc(ring_bbox, 195, 345, fill=(255, 206, 86, 240), width=20)
    d.arc((154, 194, 870, 886), 205, 335, fill=(98, 224, 248, 220), width=10)
    # Small orbiting cog/crystal nodes along halo
    for deg in (215, 250, 290, 325):
        ang = math.radians(deg)
        nx = 512 + math.cos(ang) * 382
        ny = 540 + math.sin(ang) * 370
        draw_shaded_ellipse(img, (nx - 34, ny - 34, nx + 34, ny + 34), (255, 210, 78), (206, 136, 36), (255, 248, 200), INK, 11)

    # 2. Sturdy brass thruster base / hover legs
    draw_rounded_box(img, (305, 760, 465, 920), 44, (198, 152, 86), (144, 98, 48), (244, 214, 148), INK, 15)
    draw_rounded_box(img, (559, 760, 719, 920), 44, (198, 152, 86), (144, 98, 48), (244, 214, 148), INK, 15)
    # Thruster glow under boots
    radial_glow(img, (385, 915), 76, (94, 232, 255, 210))
    radial_glow(img, (639, 915), 76, (94, 232, 255, 210))

    # 3. Shoulder pauldrons (warm brass-gold with turquoise crystal insets)
    draw_shaded_ellipse(img, (145, 335, 375, 565), (236, 178, 72), (176, 116, 38), (255, 232, 162), INK, 16)
    draw_shaded_ellipse(img, (649, 335, 879, 565), (236, 178, 72), (176, 116, 38), (255, 232, 162), INK, 16)
    draw_shaded_ellipse(img, (205, 405, 305, 505), (72, 218, 238), (34, 144, 178), (204, 252, 255), INK, 11)
    draw_shaded_ellipse(img, (719, 405, 819, 505), (72, 218, 238), (34, 144, 178), (204, 252, 255), INK, 11)

    # 4. Chunky storybook armored cream-ivory torso
    draw_rounded_box(img, (238, 360, 786, 836), 140, (250, 241, 222), (212, 194, 164), (255, 253, 246), INK, 18)
    # Decorative crimson-brass chest plate collar
    draw_rounded_box(img, (295, 465, 729, 775), 92, (228, 168, 74), (172, 108, 38), (254, 224, 144), INK, 14)

    # 5. Glowing Overloaded Core in chest (cracked coral-amber energy reactor!)
    radial_glow(img, (512, 622), 185, (255, 112, 56, 230))
    draw_shaded_ellipse(img, (384, 496, 640, 748), (64, 46, 58), (38, 26, 36), (118, 92, 108), INK, 14)
    draw_shaded_ellipse(img, (414, 526, 610, 718), (255, 112, 52), (214, 48, 36), (255, 236, 132), INK, 11)
    # Bright inner star core
    d = ImageDraw.Draw(img)
    star_pts = []
    for k in range(8):
        ang = k * math.pi / 4.0
        r = 68 if k % 2 == 0 else 28
        star_pts.append((512 + math.cos(ang) * r, 622 + math.sin(ang) * r))
    d.polygon(star_pts, fill=(255, 248, 196, 255), outline=(255, 180, 62, 255))

    # 6. Lightning antennae on head
    for side in (-1, 1):
        bx = 512 + side * 124
        pts = [
            (bx, 228),
            (bx + side * 46, 128),
            (bx + side * 8, 144),
            (bx + side * 56, 56),
            (bx + side * 90, 96),
            (bx + side * 46, 170),
            (bx + side * 78, 158),
            (bx + side * 24, 248),
        ]
        d.polygon(pts, fill=(255, 206, 62, 255), outline=INK)
        d.line(pts + [pts[0]], fill=INK, width=10)

    # 7. Head dome + dark visor + fierce glowing golden pixel eyes (> < / angry slanted!)
    draw_rounded_box(img, (292, 188, 732, 466), 120, (248, 239, 218), (208, 188, 158), (255, 252, 244), INK, 18)
    # Brass crown crest on forehead
    crest = [(448, 194), (512, 118), (576, 194), (552, 236), (472, 236)]
    d = ImageDraw.Draw(img)
    d.polygon(crest, fill=(238, 174, 58, 255))
    d.line(crest + [crest[0]], fill=INK, width=14)
    draw_shaded_ellipse(img, (486, 166, 538, 218), (255, 86, 62), (186, 36, 36), (255, 214, 186), INK, 9)

    # Sleek dark navy-plum visor screen
    draw_rounded_box(img, (342, 266, 682, 412), 54, (44, 34, 56), (26, 20, 36), (86, 72, 108), INK, 14)
    # Glowing fierce amber-gold slanted eyes + angry brow chevrons
    radial_glow(img, (434, 344), 72, (255, 188, 48, 210))
    radial_glow(img, (590, 344), 72, (255, 188, 48, 210))
    d = ImageDraw.Draw(img)
    # Left angry eye
    d.polygon([(384, 306), (478, 332), (464, 376), (392, 368)], fill=(255, 218, 66, 255))
    d.polygon([(402, 322), (460, 338), (452, 362), (406, 356)], fill=(255, 252, 224, 255))
    # Right angry eye
    d.polygon([(640, 306), (546, 332), (560, 376), (632, 368)], fill=(255, 218, 66, 255))
    d.polygon([(622, 322), (564, 338), (572, 362), (618, 356)], fill=(255, 252, 224, 255))
    # Zig-zag angry digital mouth on visor
    mouth = [(458, 386), (484, 374), (512, 390), (540, 374), (566, 386)]
    d.line(mouth, fill=(255, 118, 72, 255), width=10)

    # 8. Oversized chunky mechanical gauntlet fists (raised menacingly!)
    # Left gauntlet
    draw_rounded_box(img, (72, 515, 286, 755), 68, (244, 232, 206), (196, 174, 142), (255, 250, 238), INK, 17)
    draw_rounded_box(img, (86, 510, 272, 588), 32, (226, 162, 62), (170, 108, 36), (255, 222, 138), INK, 14)
    # Knuckle glow rivets
    for kx in (122, 178, 234):
        draw_shaded_ellipse(img, (kx - 20, 668, kx + 20, 708), (255, 122, 58), (198, 56, 36), (255, 232, 162), INK, 8)
    # Right gauntlet
    draw_rounded_box(img, (738, 515, 952, 755), 68, (244, 232, 206), (196, 174, 142), (255, 250, 238), INK, 17)
    draw_rounded_box(img, (752, 510, 938, 588), 32, (226, 162, 62), (170, 108, 36), (255, 222, 138), INK, 14)
    for kx in (790, 846, 902):
        draw_shaded_ellipse(img, (kx - 20, 668, kx + 20, 708), (255, 122, 58), (198, 56, 36), (255, 232, 162), INK, 8)

    return img.resize((FINAL_SIZE, FINAL_SIZE), Image.Resampling.LANCZOS)


def build_snowman_king() -> Image.Image:
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))

    # 1. Frosty royal aura glow behind Snowman King
    radial_glow(img, (512, 560), 430, (132, 218, 255, 175))
    radial_glow(img, (512, 340), 280, (255, 214, 96, 130))

    # 2. Plump giant snowy lower body
    draw_shaded_ellipse(img, (182, 438, 842, 938), (244, 250, 255), (178, 208, 236), (255, 255, 255), INK_COLD, 18)

    # 3. Crystalline icy shoulder pauldrons
    d = ImageDraw.Draw(img)
    left_pauldron = [(140, 500), (245, 396), (344, 466), (310, 588), (168, 594)]
    right_pauldron = [(884, 500), (779, 396), (680, 466), (714, 588), (856, 594)]
    for poly in (left_pauldron, right_pauldron):
        d.polygon(poly, fill=(112, 212, 250, 255))
        d.line(poly + [poly[0]], fill=INK_COLD, width=15)
    # Ice crystal highlights
    d.polygon([(192, 492), (248, 430), (296, 474), (242, 526)], fill=(214, 248, 255, 235))
    d.polygon([(832, 492), (776, 430), (728, 474), (782, 526)], fill=(214, 248, 255, 235))

    # 4. Golden royal coal/gemstone buttons on snow belly
    for by in (632, 742, 842):
        draw_shaded_ellipse(img, (476, by - 32, 548, by + 32), (242, 186, 54), (176, 114, 26), (255, 244, 178), INK_COLD, 11)
        draw_shaded_ellipse(img, (494, by - 14, 530, by + 14), (226, 54, 62), (146, 22, 34), (255, 182, 186), INK_COLD, 6)

    # 5. Festive vibrant crimson & gold royal scarf wrapping neck + fluttering tails
    # Fluttering scarf tails on left/right
    d = ImageDraw.Draw(img)
    tail_l = [(285, 490), (218, 668), (336, 702), (382, 538)]
    d.polygon(tail_l, fill=(216, 46, 52, 255))
    d.line([(240, 616), (348, 648)], fill=(252, 206, 64, 255), width=22)
    d.line(tail_l + [tail_l[0]], fill=INK_COLD, width=14)
    # Main neck scarf wrap
    draw_rounded_box(img, (278, 430, 746, 548), 52, (224, 48, 56), (166, 26, 36), (255, 112, 116), INK_COLD, 16)
    # Gold stripes & royal bell on scarf
    d = ImageDraw.Draw(img)
    for sx in (362, 662):
        d.line([(sx, 444), (sx - 18, 534)], fill=(252, 206, 68, 255), width=20)
    draw_shaded_ellipse(img, (466, 466, 558, 558), (252, 204, 58), (192, 126, 28), (255, 246, 186), INK_COLD, 12)

    # 6. Big expressive Snowman head
    draw_shaded_ellipse(img, (268, 174, 756, 490), (248, 252, 255), (188, 216, 242), (255, 255, 255), INK_COLD, 18)
    # Rosy frosty cheeks
    draw_shaded_ellipse(img, (318, 358, 396, 412), (255, 162, 172), (240, 124, 140), (255, 214, 218), (240, 124, 140, 0), 1)
    draw_shaded_ellipse(img, (628, 358, 706, 412), (255, 162, 172), (240, 124, 140), (255, 214, 218), (240, 124, 140, 0), 1)

    # Glowing angry golden-amber monarch eyes
    radial_glow(img, (418, 326), 62, (255, 176, 44, 220))
    radial_glow(img, (606, 326), 62, (255, 176, 44, 220))
    draw_shaded_ellipse(img, (376, 290, 458, 364), (50, 32, 42), (28, 18, 26), (92, 68, 80), INK_COLD, 10)
    draw_shaded_ellipse(img, (566, 290, 648, 364), (50, 32, 42), (28, 18, 26), (92, 68, 80), INK_COLD, 10)
    draw_shaded_ellipse(img, (394, 306, 442, 350), (255, 198, 42), (232, 104, 24), (255, 252, 214), INK_COLD, 6)
    draw_shaded_ellipse(img, (582, 306, 630, 350), (255, 198, 42), (232, 104, 24), (255, 252, 214), INK_COLD, 6)

    # Thick angry eyebrows!
    d = ImageDraw.Draw(img)
    d.polygon([(354, 268), (476, 304), (464, 336), (344, 298)], fill=(42, 48, 68, 255))
    d.polygon([(670, 268), (548, 304), (560, 336), (680, 298)], fill=(42, 48, 68, 255))

    # Chunky orange storybook carrot nose
    carrot = [(492, 340), (636, 368), (492, 404)]
    d.polygon(carrot, fill=(252, 134, 42, 255))
    d.polygon([(500, 350), (602, 370), (500, 374)], fill=(255, 186, 106, 240))
    d.line(carrot + [carrot[0]], fill=INK, width=13)

    # Fierce jagged charcoal grin
    grin = [(412, 412), (446, 434), (484, 416), (516, 436), (552, 416), (590, 432), (618, 408)]
    d.line(grin, fill=INK_COLD, width=14)

    # 7. Gleaming Golden-Ice Spiked King Crown with glowing rubies!
    crown = [
        (334, 218),
        (312, 82),
        (414, 152),
        (512, 52),
        (610, 152),
        (712, 82),
        (690, 218),
    ]
    d.polygon(crown, fill=(252, 198, 56, 255))
    d.polygon([(354, 206), (344, 118), (420, 168), (512, 84), (604, 168), (680, 118), (670, 206)], fill=(255, 224, 106, 230))
    d.line(crown + [crown[0]], fill=INK, width=16)
    # Crown base velvet band + 3 sparkling gems
    draw_rounded_box(img, (326, 178, 698, 238), 24, (214, 46, 56), (156, 26, 36), (255, 112, 118), INK, 14)
    draw_shaded_ellipse(img, (482, 174, 542, 234), (92, 228, 255), (36, 144, 202), (222, 252, 255), INK, 10)
    draw_shaded_ellipse(img, (376, 184, 424, 230), (255, 212, 74), (192, 126, 26), (255, 248, 204), INK, 9)
    draw_shaded_ellipse(img, (600, 184, 648, 230), (255, 212, 74), (192, 126, 26), (255, 248, 204), INK, 9)

    # 8. Oversized frosty snowball-gauntlet fists raised ready to smash!
    draw_shaded_ellipse(img, (66, 520, 294, 756), (236, 248, 255), (154, 200, 238), (255, 255, 255), INK_COLD, 17)
    draw_shaded_ellipse(img, (730, 520, 958, 756), (236, 248, 255), (154, 200, 238), (255, 255, 255), INK_COLD, 17)
    # Ice brass cuffs on gauntlets
    draw_rounded_box(img, (108, 514, 256, 586), 28, (96, 208, 248), (48, 138, 198), (206, 246, 255), INK_COLD, 13)
    draw_rounded_box(img, (768, 514, 916, 586), 28, (96, 208, 248), (48, 138, 198), (206, 246, 255), INK_COLD, 13)

    return img.resize((FINAL_SIZE, FINAL_SIZE), Image.Resampling.LANCZOS)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    behemoth = build_compute_behemoth()
    behemoth.save(OUT_DIR / "boss_compute_behemoth.png")
    snowman = build_snowman_king()
    snowman.save(OUT_DIR / "boss_snowman_king.png")
    print("Generated boss_compute_behemoth.png and boss_snowman_king.png")


if __name__ == "__main__":
    main()
