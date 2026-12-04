"""Idempotent Chinatsu sprite & portrait polish tool.

Reads lossless original Chinatsu assets from git commit 72270a3 and regenerates:
1. Full-presence 212x256 portraits filling 100% vertical height (bot=256) with
   tight balanced horizontal framing so Chinatsu's head and body visually match
   GPT / Claude / Grok / DeepSeek / Doubao inside TitleScreen (168x192),
   CharacterSelectScreen (167x210), and MatchHUD cards.
2. True 12-frame bipedal walking animations (walk_down, walk_side, walk_up)
   with skirt-free leg separation, articulated alternating legs, natural knee
   bend on side view, subtle forward lean & weight shift, and ground-locked
   planted feet (zero rigid vertical pogo-stick hopping).
3. Ground-locked 6-frame breathing idle animations (idle_down/side/up_01..06).
"""

from __future__ import annotations

import io
import math
import os
import subprocess
from typing import Tuple

import numpy as np
from PIL import Image, ImageEnhance, ImageFilter

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT_DIR = os.path.join(REPO_ROOT, "art", "characters", "chinatsu")
SOURCE_COMMIT = "72270a3"


def load_original(filename: str) -> Image.Image:
    """Load untouched original PNG directly from git commit 72270a3."""
    rel = f"art/characters/chinatsu/{filename}"
    raw = subprocess.check_output(
        ["git", "show", f"{SOURCE_COMMIT}:{rel}"],
        cwd=REPO_ROOT,
    )
    return Image.open(io.BytesIO(raw)).convert("RGBA")


def sharpen_rgba(img: Image.Image, radius: float = 0.85, percent: int = 50) -> Image.Image:
    """Sharpen RGB channels gently while preserving clean smooth alpha."""
    r, g, b, a = img.split()
    rgb = Image.merge("RGB", (r, g, b)).filter(
        ImageFilter.UnsharpMask(radius=radius, percent=percent, threshold=2)
    )
    r2, g2, b2 = rgb.split()
    return Image.merge("RGBA", (r2, g2, b2, a))


def reframe_portrait(
    img: Image.Image,
    canvas_w: int = 212,
    canvas_h: int = 256,
    target_h: int = 256,
    bot_y: int = 256,
) -> Image.Image:
    """Crop wasted padding and upscale cleanly to match peer visual presence."""
    bb = img.getbbox()
    if bb is None:
        return img.copy()
    cropped = img.crop(bb)
    cw, ch = cropped.size
    scale = min(target_h / float(ch), (canvas_w - 4) / float(cw))
    nw = max(1, int(round(cw * scale)))
    nh = max(1, int(round(ch * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    resized = sharpen_rgba(resized, radius=0.8, percent=45)

    canvas = Image.new("RGBA", (canvas_w, canvas_h), (0, 0, 0, 0))
    px = int(round((canvas_w - nw) * 0.5))
    py = max(0, bot_y - nh)
    canvas.alpha_composite(resized, (px, py))
    return canvas


def paste_rotated_part(
    canvas: Image.Image,
    part: Image.Image,
    pivot_src: Tuple[float, float],
    pivot_dst: Tuple[float, float],
    angle_deg: float,
    scale_x: float = 1.0,
    scale_y: float = 1.0,
) -> None:
    """Composite a 4x supersampled part rotated & scaled around a precise pivot."""
    pw, ph = part.size
    work = part
    sx, sy = pivot_src
    if abs(scale_x - 1.0) > 1e-4 or abs(scale_y - 1.0) > 1e-4:
        nw = max(1, int(round(pw * scale_x)))
        nh = max(1, int(round(ph * scale_y)))
        work = work.resize((nw, nh), Image.Resampling.BICUBIC)
        sx *= nw / float(pw)
        sy *= nh / float(ph)
        pw, ph = nw, nh

    max_r = int(math.ceil(math.hypot(max(sx, pw - sx), max(sy, ph - sy)))) + 8
    sq = max_r * 2
    centered = Image.new("RGBA", (sq, sq), (0, 0, 0, 0))
    ox = int(round(max_r - sx))
    oy = int(round(max_r - sy))
    centered.alpha_composite(work, (ox, oy))

    if abs(angle_deg) > 1e-3:
        rotated = centered.rotate(-angle_deg, resample=Image.Resampling.BICUBIC, expand=False)
    else:
        rotated = centered

    dx = int(round(pivot_dst[0] - max_r))
    dy = int(round(pivot_dst[1] - max_r))
    canvas.alpha_composite(rotated, (dx, dy))


def darken_rgba(img: Image.Image, factor: float = 0.80) -> Image.Image:
    """Slightly shade back leg for crisp 3D depth separation."""
    r, g, b, a = img.split()
    rgb = Image.merge("RGB", (r, g, b))
    rgb = ImageEnhance.Brightness(rgb).enhance(factor)
    arr = np.array(rgb, dtype=np.float32)
    arr[:, :, 0] *= 0.96
    arr[:, :, 1] *= 0.97
    arr[:, :, 2] *= 1.03
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    r2, g2, b2 = Image.fromarray(arr, mode="RGB").split()
    return Image.merge("RGBA", (r2, g2, b2, a))


def finalize_sprite_4x(
    canvas_4x: Image.Image,
    target_bot: int = 79,
    enlarge: float = 1.035,
) -> Image.Image:
    """Ground-clamp 320x320 supersampled sprite, gently enlarge to match peer height, and downsample to 80x80."""
    bb = canvas_4x.getbbox()
    if bb is None:
        return Image.new("RGBA", (80, 80), (0, 0, 0, 0))

    work = canvas_4x
    if abs(enlarge - 1.0) > 1e-4:
        # Scale around bottom-center (160, bb[3]) keeping feet crisp
        nw = int(round(320 * enlarge))
        nh = int(round(320 * enlarge))
        scaled = canvas_4x.resize((nw, nh), Image.Resampling.LANCZOS)
        # Re-center horizontally on 320x320 canvas
        sbb = scaled.getbbox()
        if sbb is not None:
            scx = (sbb[0] + sbb[2]) * 0.5
            ox = int(round(160.0 - scx))
            desired_bot_4x = target_bot * 4
            oy = desired_bot_4x - sbb[3]
            if sbb[1] + oy < 4:
                oy = 4 - sbb[1]
            work = Image.new("RGBA", (320, 320), (0, 0, 0, 0))
            work.alpha_composite(scaled, (ox, oy))
            out = work.resize((80, 80), Image.Resampling.LANCZOS)
            return sharpen_rgba(out, radius=0.65, percent=36)

    desired_bot_4x = target_bot * 4
    shift_y = desired_bot_4x - bb[3]
    if bb[1] + shift_y < 4:
        shift_y = 4 - bb[1]
    shifted = Image.new("RGBA", canvas_4x.size, (0, 0, 0, 0))
    shifted.alpha_composite(canvas_4x, (0, shift_y))
    out = shifted.resize((80, 80), Image.Resampling.LANCZOS)
    return sharpen_rgba(out, radius=0.65, percent=36)


def mask_region(
    img_4x: Image.Image,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    strip_dark_skirt_above: int = -1,
) -> Image.Image:
    """Return pixels in [x0, x1) x [y0, y1), optionally excluding dark ruffled skirt pixels."""
    arr = np.array(img_4x, dtype=np.uint8)
    h, w = arr.shape[:2]
    mask = np.zeros((h, w), dtype=bool)
    mask[max(0, y0):min(h, y1), max(0, x0):min(w, x1)] = True
    if strip_dark_skirt_above > 0:
        yy = np.arange(h)[:, None]
        is_dark = (arr[:, :, 0] < 92) & (arr[:, :, 1] < 88) & (arr[:, :, 2] < 92)
        mask &= ~((yy < strip_dark_skirt_above) & is_dark)
    out = np.zeros_like(arr)
    out[mask] = arr[mask]
    return Image.fromarray(out, mode="RGBA")


def build_walk_side(base_80: Image.Image) -> list[Image.Image]:
    """Generate 12-frame true bipedal scissor-stepping side walk."""
    base_4x = base_80.resize((320, 320), Image.Resampling.LANCZOS)

    hip_x, hip_y = 154.0, 208.0
    knee_x, knee_y = 154.0, 256.0
    leg_len_upper = knee_y - hip_y

    upper_body = mask_region(base_4x, 0, 0, 320, 215)
    # Strip dark ruffled skirt edge from thigh so zero black crumbs rotate outside skirt!
    thigh_front = mask_region(base_4x, 128, 202, 184, 260, strip_dark_skirt_above=218)
    shin_front = mask_region(base_4x, 124, 252, 192, 320)
    thigh_back = darken_rgba(thigh_front, 0.78)
    shin_back = darken_rgba(shin_front, 0.78)

    def draw_articulated_leg(
        canvas: Image.Image,
        thigh: Image.Image,
        shin: Image.Image,
        hip_dst: Tuple[float, float],
        hip_deg: float,
        knee_deg: float,
    ) -> None:
        rad = math.radians(hip_deg)
        kx = hip_dst[0] - math.sin(rad) * leg_len_upper
        ky = hip_dst[1] + math.cos(rad) * leg_len_upper
        paste_rotated_part(canvas, shin, (knee_x, knee_y), (kx, ky), hip_deg + knee_deg)
        paste_rotated_part(canvas, thigh, (hip_x, hip_y), hip_dst, hip_deg)

    frames: list[Image.Image] = []
    for i in range(12):
        theta = (2.0 * math.pi * i) / 12.0
        canvas = Image.new("RGBA", (320, 320), (0, 0, 0, 0))

        # Clean textbook chibi walk cycle:
        # Negative angle = swings FORWARD (right); Positive angle = swings BACKWARD (left)
        hip_f = -22.0 * math.sin(theta)
        # Knee bends gently behind ONLY during recovery swing (cos > 0), straightens on forward stride!
        knee_f = 18.0 * max(0.0, math.cos(theta))

        phi_b = theta + math.pi
        hip_b = -22.0 * math.sin(phi_b)
        knee_b = 18.0 * max(0.0, math.cos(phi_b))

        bob_4x = -3.5 * (1.0 - abs(math.sin(theta)))
        lean_deg = 2.0 + 1.2 * math.cos(2.0 * theta)
        hip_dst_back = (hip_x - 3.0, hip_y + bob_4x)
        hip_dst_front = (hip_x + 2.0, hip_y + bob_4x)

        draw_articulated_leg(canvas, thigh_back, shin_back, hip_dst_back, hip_b, knee_b)
        draw_articulated_leg(canvas, thigh_front, shin_front, hip_dst_front, hip_f, knee_f)
        paste_rotated_part(
            canvas,
            upper_body,
            (hip_x, hip_y),
            (hip_x, hip_y + bob_4x),
            lean_deg,
        )

        # Keep lowest shoe firmly anchored on y=79 (player.gd supplies subtle game bounce)
        frames.append(finalize_sprite_4x(canvas, target_bot=79))
    return frames


def build_walk_front_or_back(base_80: Image.Image) -> list[Image.Image]:
    """Generate 12-frame alternating left/right leg stepping walk for front/back views."""
    base_4x = base_80.resize((320, 320), Image.Resampling.LANCZOS)

    split_x = 158
    skirt_y = 212
    hip_y = 208.0
    hip_l_x = 132.0
    hip_r_x = 184.0
    torso_cx = 158.0

    upper_body = mask_region(base_4x, 0, 0, 320, skirt_y + 2)
    # Strip dark skirt hem pixels from leg masks so zero black crumbs detach!
    leg_left = mask_region(base_4x, 102, skirt_y - 6, split_x, 320, strip_dark_skirt_above=218)
    leg_right = mask_region(base_4x, split_x, skirt_y - 6, 214, 320, strip_dark_skirt_above=218)

    frames: list[Image.Image] = []
    for i in range(12):
        theta = (2.0 * math.pi * i) / 12.0
        canvas = Image.new("RGBA", (320, 320), (0, 0, 0, 0))

        lift_l = max(0.0, math.sin(theta))
        lift_r = max(0.0, -math.sin(theta))

        sway_x = 4.0 * math.sin(theta)
        tilt_deg = -2.4 * math.sin(theta)
        bob_y = -3.0 * (1.0 - abs(math.sin(theta)))

        # Crisp, bouncy 4.0px step lift (16px in 4x) with subtle perspective foreshortening
        ly_off = -16.0 * lift_l
        lx_off = -2.5 * lift_l + sway_x * 0.30
        l_scale_y = 1.0 - 0.11 * lift_l
        l_rot = 4.5 * lift_l

        ry_off = -16.0 * lift_r
        rx_off = 2.5 * lift_r + sway_x * 0.30
        r_scale_y = 1.0 - 0.11 * lift_r
        r_rot = -4.5 * lift_r

        l_img = darken_rgba(leg_left, 0.94) if lift_l > 0.25 else leg_left
        r_img = darken_rgba(leg_right, 0.94) if lift_r > 0.25 else leg_right

        paste_rotated_part(
            canvas,
            l_img,
            (hip_l_x, hip_y),
            (hip_l_x + lx_off, hip_y + ly_off + bob_y * 0.3),
            l_rot,
            scale_x=1.0,
            scale_y=l_scale_y,
        )
        paste_rotated_part(
            canvas,
            r_img,
            (hip_r_x, hip_y),
            (hip_r_x + rx_off, hip_y + ry_off + bob_y * 0.3),
            r_rot,
            scale_x=1.0,
            scale_y=r_scale_y,
        )
        paste_rotated_part(
            canvas,
            upper_body,
            (torso_cx, hip_y),
            (torso_cx + sway_x, hip_y + bob_y),
            tilt_deg,
        )

        frames.append(finalize_sprite_4x(canvas, target_bot=79))
    return frames


def build_idle_breath(base_80: Image.Image) -> list[Image.Image]:
    """Generate 6-frame grounded gentle breathing idle (feet never jitter!)."""
    base_4x = base_80.resize((320, 320), Image.Resampling.LANCZOS)
    skirt_y = 212
    hip_y = 208.0
    cx = 158.0

    upper_body = mask_region(base_4x, 0, 0, 320, skirt_y + 2)
    legs = mask_region(base_4x, 0, skirt_y - 4, 320, 320, strip_dark_skirt_above=216)

    frames: list[Image.Image] = []
    for i in range(6):
        theta = (2.0 * math.pi * i) / 6.0
        breath = 0.5 - 0.5 * math.cos(theta)
        canvas = Image.new("RGBA", (320, 320), (0, 0, 0, 0))
        canvas.alpha_composite(legs, (0, 0))
        paste_rotated_part(
            canvas,
            upper_body,
            (cx, hip_y),
            (cx, hip_y - 1.8 * breath),
            0.5 * math.sin(theta),
            scale_x=1.0 + 0.012 * breath,
            scale_y=1.0 + 0.020 * breath,
        )
        frames.append(finalize_sprite_4x(canvas, target_bot=79))
    return frames


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)

    # 1. Reframe all 6 portraits to 212x256 full-height so Chinatsu visually matches
    #    GPT / Claude / Grok / DeepSeek / Doubao inside 168x192 Title & 167x210 Select boxes!
    portrait_specs = [
        ("portrait_select.png", 212, 256, 256, 256),
        ("portrait_title_01.png", 212, 256, 256, 256),
        ("portrait_title_02.png", 216, 256, 256, 256),
        ("portrait_title_03.png", 212, 256, 256, 256),
        ("portrait_victory.png", 212, 256, 256, 256),
        ("portrait_defeat.png", 216, 256, 254, 256),
    ]
    for fn, cw, ch, th, bot in portrait_specs:
        src = load_original(fn)
        fixed = reframe_portrait(src, canvas_w=cw, canvas_h=ch, target_h=th, bot_y=bot)
        fixed.save(os.path.join(OUT_DIR, fn))
        bb = fixed.getbbox()
        print(f"PORTRAIT {fn:22s} size={fixed.size} bbox={bb} wh=({bb[2]-bb[0]},{bb[3]-bb[1]})")

    # 2. Rebuild grounded idle + articulated 12-frame walk sequences
    idle_down_base = load_original("idle_down.png")
    idle_side_base = load_original("idle_side.png")
    idle_up_base = load_original("idle_up.png")

    for name, base, walk_fn in [
        ("down", idle_down_base, build_walk_front_or_back),
        ("side", idle_side_base, build_walk_side),
        ("up", idle_up_base, build_walk_front_or_back),
    ]:
        base_4x = base.resize((320, 320), Image.Resampling.LANCZOS)
        finalize_sprite_4x(base_4x, target_bot=79).save(os.path.join(OUT_DIR, f"idle_{name}.png"))

        idle_frames = build_idle_breath(base)
        for idx, fr in enumerate(idle_frames, start=1):
            fr.save(os.path.join(OUT_DIR, f"idle_{name}_{idx:02d}.png"))

        walk_frames = walk_fn(base)
        for idx, fr in enumerate(walk_frames, start=1):
            fr.save(os.path.join(OUT_DIR, f"walk_{name}_{idx:02d}.png"))

        print(f"ANIM {name}: 6 idle + 12 walk frames generated")


if __name__ == "__main__":
    main()
