from __future__ import annotations

import math
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "art" / "characters" / "doubao"
REF_DIR = Path(r"C:\Users\俞波\.gemini\antigravity\brain\47cdf024-e950-41fa-ba94-2072f9a47f15\.user_uploaded")
REF_SELECT = REF_DIR / "media_1796185471947_2b15920b.webp"
REF_VICTORY = REF_DIR / "media_1796185471947_53d4914a.webp"
REF_WALK_3X3 = REF_DIR / "media_1796185471947_75c59bed.webp"
REF_IDLE_3V = REF_DIR / "media_1796185471947_fe3ace07.webp"

PORTRAIT_SIZE = 256
SPRITE_SIZE = 80
INK = (54, 30, 22, 255)


def remove_white_bg_clean(
    rgb: np.ndarray,
    neck_y_ratio: float = 0.50,
    remove_interior_white: bool = True,
    min_interior_area: int = 2,
) -> Image.Image:
    """
    Studio-grade white-background removal with:
    1) Border flood-fill for exterior pure/near white (preserves floating sparkles & stars).
    2) Targeted removal of enclosed pure neutral white armpit/hair-gap pockets below neck_y
       (strictly preserves warm ivory belly [252,242,220] & white eye sclera above neck_y!).
    3) 2px anti-aliased boundary white-matte un-blending (zero white halo on dark grass/ice!).
    """
    h, w = rgb.shape[:2]
    r = rgb[:, :, 0].astype(np.int16)
    g = rgb[:, :, 1].astype(np.int16)
    b = rgb[:, :, 2].astype(np.int16)
    maxc = np.maximum(np.maximum(r, g), b)
    minc = np.minimum(np.minimum(r, g), b)
    sat = maxc - minc

    # Candidate exterior background pixels (pure/near-white neutral)
    is_bg_cand = ((minc >= 232) & (sat <= 18)).astype(np.uint8)

    # Flood fill from padded 1px border so exterior background reaches everywhere around character & sparkles
    padded = np.pad(is_bg_cand, 1, mode="constant", constant_values=1)
    ff_mask = np.zeros((h + 4, w + 4), dtype=np.uint8)
    cv2.floodFill(padded, ff_mask, (0, 0), 2)
    ext_bg = (padded[1:-1, 1:-1] == 2)

    # Also remove enclosed pure neutral-white pockets below neck_y (armpit triangles, flying hair loops)
    # Note: warm cream belly has B~220, R-B~32, so minc>=238 & sat<=11 NEVER touches the belly!
    bg_mask = ext_bg.copy()
    if remove_interior_white:
        neck_y = int(h * neck_y_ratio)
        pure_white = ((minc >= 238) & (sat <= 11) & (~ext_bg)).astype(np.uint8)
        if neck_y > 0:
            pure_white[:neck_y, :] = 0
        n_cc, labels, stats, _ = cv2.connectedComponentsWithStats(pure_white)
        for i in range(1, n_cc):
            area = int(stats[i, cv2.CC_STAT_AREA])
            if area >= min_interior_area:
                bg_mask |= (labels == i)

    # Build smooth anti-aliased alpha & decontaminate white fringe on 2px edge band
    alpha = np.where(bg_mask, 0.0, 1.0).astype(np.float32)
    bg_u8 = bg_mask.astype(np.uint8) * 255
    k3 = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (3, 3))
    k5 = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
    edge_ring = (cv2.dilate(bg_u8, k5) > 0) & (~bg_mask)
    inner_ring = (cv2.dilate(bg_u8, k3) > 0) & (~bg_mask)

    rgb_f = rgb.astype(np.float32)
    luma = 0.299 * rgb_f[:, :, 0] + 0.587 * rgb_f[:, :, 1] + 0.114 * rgb_f[:, :, 2]

    # Soft alpha on bright anti-aliased fringe pixels right against white background
    fringe_a = np.clip((252.0 - luma) / 72.0, 0.0, 1.0)
    # Apply stronger softening on immediate 1px ring, milder on 2px ring, only where pixel is pale/washed
    pale = (luma > 185.0) & (sat < 36)
    alpha = np.where(inner_ring & pale, fringe_a, alpha)
    alpha = np.where(edge_ring & (~inner_ring) & (luma > 215.0) & (sat < 22), np.minimum(alpha, fringe_a * 1.15), alpha)
    alpha = np.clip(alpha, 0.0, 1.0)

    # Un-premultiply white matte on semi-transparent fringe pixels so dark outlines stay rich dark espresso!
    out_rgb = rgb_f.copy()
    semi = (alpha > 0.02) & (alpha < 0.995)
    safe_a = np.maximum(alpha, 0.16)
    for c in range(3):
        decont = (rgb_f[:, :, c] - (1.0 - alpha) * 255.0) / safe_a
        out_rgb[:, :, c] = np.where(semi, np.clip(decont, 0.0, 255.0), rgb_f[:, :, c])

    # Clear completely transparent pixels' RGB cleanly
    out_rgba = np.zeros((h, w, 4), dtype=np.uint8)
    out_rgba[:, :, :3] = np.where(alpha[:, :, None] > 0.02, np.clip(out_rgb, 0, 255), 0).astype(np.uint8)
    out_rgba[:, :, 3] = np.clip(alpha * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(out_rgba, mode="RGBA")


def cubic_bezier(p0, p1, p2, p3, steps=20):
    pts = []
    for i in range(steps + 1):
        t = i / steps
        mt = 1.0 - t
        x = mt**3 * p0[0] + 3 * mt**2 * t * p1[0] + 3 * mt * t**2 * p2[0] + t**3 * p3[0]
        y = mt**3 * p0[1] + 3 * mt**2 * t * p1[1] + 3 * mt * t**2 * p2[1] + t**3 * p3[1]
        pts.append((x, y))
    return pts


def _draw_aa_curve_rgba(arr: np.ndarray, pts: list[tuple[float, float]], color: tuple[int, int, int, int], width: int) -> None:
    layer = np.zeros_like(arr)
    ip = np.array([[int(round(x)), int(round(y))] for x, y in pts], dtype=np.int32)
    cv2.polylines(layer, [ip], False, color, width, lineType=cv2.LINE_AA)
    sa = layer[:, :, 3:4].astype(np.float32) / 255.0
    da = arr[:, :, 3:4].astype(np.float32) / 255.0
    oa = sa + da * (1.0 - sa)
    safe = np.where(oa > 1e-5, oa, 1.0)
    arr[:, :, :3] = np.clip((layer[:, :, :3].astype(np.float32) * sa + arr[:, :, :3].astype(np.float32) * da * (1.0 - sa)) / safe, 0, 255).astype(np.uint8)
    arr[:, :, 3:4] = np.clip(oa * 255.0, 0, 255).astype(np.uint8)


def _fill_aa_poly_rgba(arr: np.ndarray, pts: list[tuple[float, float]], fill: tuple[int, int, int, int], outline: tuple[int, int, int, int] | None = None, ow: int = 0) -> None:
    layer = np.zeros_like(arr)
    ip = np.array([[int(round(x)), int(round(y))] for x, y in pts], dtype=np.int32)
    cv2.fillPoly(layer, [ip], fill, lineType=cv2.LINE_AA)
    if outline is not None and ow > 0:
        cv2.polylines(layer, [ip], True, outline, ow, lineType=cv2.LINE_AA)
    sa = layer[:, :, 3:4].astype(np.float32) / 255.0
    da = arr[:, :, 3:4].astype(np.float32) / 255.0
    oa = sa + da * (1.0 - sa)
    safe = np.where(oa > 1e-5, oa, 1.0)
    arr[:, :, :3] = np.clip((layer[:, :, :3].astype(np.float32) * sa + arr[:, :, :3].astype(np.float32) * da * (1.0 - sa)) / safe, 0, 255).astype(np.uint8)
    arr[:, :, 3:4] = np.clip(oa * 255.0, 0, 255).astype(np.uint8)


def _erase_feature_with_skin_plane(
    rgb: np.ndarray,
    box: tuple[int, int, int, int],
    dilate_px: int = 5,
    feather_px: int = 4,
    pad: int = 24,
    clip_poly: list[tuple[int, int]] | None = None,
) -> np.ndarray:
    """
    Replaces every non-skin pixel (dark ink, lashes, brows, sclera, mouth) strictly inside `box`
    (and optionally `clip_poly` to protect diagonal hairlines) with a smooth 2D linear golden-skin
    gradient fitted ONLY to nearby clean yellow skin pixels!
    """
    out = rgb.copy()
    h, w = rgb.shape[:2]
    x0, y0, x1, y1 = box
    sx0, sy0 = max(0, x0 - pad), max(0, y0 - pad)
    sx1, sy1 = min(w, x1 + pad), min(h, y1 + pad)

    sub = rgb[sy0:sy1, sx0:sx1]
    r = sub[:, :, 0].astype(np.int16)
    g = sub[:, :, 1].astype(np.int16)
    b = sub[:, :, 2].astype(np.int16)
    # Clean warm yellow face skin (strictly excludes brown lashes/hair, white sclera, red tongue, blush dashes)
    is_skin = (r >= 224) & (g >= 175) & (b <= 122) & ((r - b) >= 105)

    # Mask of non-skin pixels strictly inside the target box (& optional polygon strictly below hairline)
    bx0, by0 = x0 - sx0, y0 - sy0
    bx1, by1 = x1 - sx0, y1 - sy0
    allowed = np.zeros(sub.shape[:2], dtype=np.uint8)
    if clip_poly is not None:
        pts = np.array([[px - sx0, py - sy0] for px, py in clip_poly], dtype=np.int32)
        cv2.fillPoly(allowed, [pts], 255)
    else:
        allowed[by0:by1, bx0:bx1] = 255

    raw_nonskin = ((~is_skin) & (allowed > 0)).astype(np.uint8) * 255
    target = raw_nonskin.copy()
    if dilate_px > 0:
        k = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (dilate_px * 2 + 1, dilate_px * 2 + 1))
        target = cv2.dilate(target, k)
    if clip_poly is not None:
        target = cv2.bitwise_and(target, allowed)

    # Sample clean skin pixels outside the erased mask inside the padded ring
    sample_mask = is_skin & (target == 0)
    ys, xs = np.where(sample_mask)
    if len(ys) < 12:
        return out

    A = np.column_stack([xs.astype(np.float64), ys.astype(np.float64), np.ones(len(xs), dtype=np.float64)])
    yy, xx = np.mgrid[0 : sub.shape[0], 0 : sub.shape[1]]
    plane = np.empty_like(sub, dtype=np.float32)
    for c in range(3):
        vals = sub[ys, xs, c].astype(np.float64)
        coef, *_ = np.linalg.lstsq(A, vals, rcond=None)
        plane[:, :, c] = np.clip(coef[0] * xx + coef[1] * yy + coef[2], 0, 255)

    if feather_px > 0:
        ksize = feather_px * 2 + 1
        soft = cv2.GaussianBlur(target.astype(np.float32) / 255.0, (ksize, ksize), feather_px * 0.6)
    else:
        soft = target.astype(np.float32) / 255.0
    if clip_poly is not None:
        soft *= (allowed.astype(np.float32) / 255.0)
    # Ensure full opacity inside the unfeathered core of the non-skin pixels
    core = (raw_nonskin > 0).astype(np.float32)
    if dilate_px >= 2:
        k2 = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5))
        core = cv2.dilate(core, k2)
    if clip_poly is not None:
        core *= (allowed.astype(np.float32) / 255.0)
    alpha = np.maximum(soft, core)[:, :, None]

    blended = np.clip(plane * alpha + sub.astype(np.float32) * (1.0 - alpha), 0, 255).astype(np.uint8)
    out[sy0:sy1, sx0:sx1] = blended
    return out


def make_landing_portrait_from_select(select_rgb: np.ndarray) -> Image.Image:
    """
    Creates portrait_title_03 (clean cheerful closed-eye landing blink) directly on top of the
    user's studio-quality select illustration via fitted 2D skin-plane cleanout + studio espresso ink!
    """
    rgb = select_rgb.copy()
    # Strictly inside yellow face (x>=364 preserves left hair bang outline cleanly; y<=413 preserves cheek blush!)
    rgb = _erase_feature_with_skin_plane(rgb, (364, 308, 464, 413), dilate_px=5, feather_px=4)
    rgb = _erase_feature_with_skin_plane(rgb, (544, 306, 680, 410), dilate_px=5, feather_px=4)

    rgba_im = remove_white_bg_clean(rgb, neck_y_ratio=0.50)
    arr = np.array(rgba_im, dtype=np.uint8)

    # Crisp peaceful downward-curved closed eyes (︶ ︶) with clean upturned studio lash flicks
    for cx, cy, side in [(410.0, 368.0, -1), (602.0, 366.0, 1)]:
        arc = cubic_bezier((cx - 44, cy - 6), (cx - 16, cy + 20), (cx + 16, cy + 20), (cx + 44, cy - 6), 22)
        _draw_aa_curve_rgba(arr, arc, INK, 12)
        # Subtle warm upper-lid crease line matching studio style
        crease = cubic_bezier((cx - 24, cy - 22), (cx - 8, cy - 28), (cx + 8, cy - 28), (cx + 24, cy - 22), 14)
        _draw_aa_curve_rgba(arr, crease, (150, 96, 48, 170), 4)
        # Neat upturned outer lash flick
        tip = arc[0] if side == -1 else arc[-1]
        _draw_aa_curve_rgba(arr, [tip, (tip[0] + side * 14, tip[1] - 11)], INK, 9)

    return Image.fromarray(arr, mode="RGBA")


def make_defeat_portrait_from_select(select_rgb: np.ndarray) -> Image.Image:
    """
    Creates portrait_defeat (adorable teary pouty expression + blue sweatdrop + dizzy spiral + sigh puff)
    directly on top of the user's studio-quality select illustration with zero smudge!
    """
    rgb = select_rgb.copy()
    # 1) Cleanly erase happy mouth (x=456..556) and happy brows via hairline-safe polygons (zero corner notch!)
    rgb = _erase_feature_with_skin_plane(rgb, (456, 434, 558, 492), dilate_px=5, feather_px=4)
    rgb = _erase_feature_with_skin_plane(
        rgb,
        (372, 260, 464, 304),
        dilate_px=4,
        feather_px=3,
        clip_poly=[(376, 290), (404, 264), (464, 260), (464, 304), (372, 304)],
    )
    rgb = _erase_feature_with_skin_plane(
        rgb,
        (536, 258, 646, 304),
        dilate_px=4,
        feather_px=3,
        clip_poly=[(536, 258), (608, 262), (640, 288), (646, 304), (536, 304)],
    )

    rgba_im = remove_white_bg_clean(rgb, neck_y_ratio=0.50)
    arr = np.array(rgba_im, dtype=np.uint8)

    # 2) Worried tilted eyebrows matching exact studio thickness
    _draw_aa_curve_rgba(arr, cubic_bezier((372, 304), (398, 294), (426, 282), (450, 272), 16), INK, 11)
    _draw_aa_curve_rgba(arr, cubic_bezier((548, 272), (574, 282), (602, 294), (628, 304), 16), INK, 11)

    # 3) Shimmering translucent icy-blue anime tear pools symmetrically centered on both eyes + cute teardrops!
    for cx, cy, side in [(410, 396, -1), (602, 394, 1)]:
        t_layer = np.zeros_like(arr)
        cv2.ellipse(t_layer, (cx, cy), (42, 15), 0, 0, 360, (172, 232, 255, 224), -1, lineType=cv2.LINE_AA)
        cv2.ellipse(t_layer, (cx + side * 14, cy + 1), (13, 6), 0, 0, 360, (255, 255, 255, 240), -1, lineType=cv2.LINE_AA)
        # Cute small tear bead spilling on outer lower corner
        cv2.circle(t_layer, (cx + side * 34, cy + 18), 10, (160, 224, 255, 230), -1, lineType=cv2.LINE_AA)
        cv2.circle(t_layer, (cx + side * 32, cy + 15), 3, (255, 255, 255, 250), -1, lineType=cv2.LINE_AA)
        sa = t_layer[:, :, 3:4].astype(np.float32) / 255.0
        da = arr[:, :, 3:4].astype(np.float32) / 255.0
        oa = sa + da * (1.0 - sa)
        safe = np.where(oa > 1e-5, oa, 1.0)
        arr[:, :, :3] = np.clip((t_layer[:, :, :3].astype(np.float32) * sa + arr[:, :, :3].astype(np.float32) * da * (1.0 - sa)) / safe, 0, 255).astype(np.uint8)
        arr[:, :, 3:4] = np.clip(oa * 255.0, 0, 255).astype(np.uint8)

    # 4) Cute small pouty quivering frown centered cleanly at x=506
    _draw_aa_curve_rgba(arr, cubic_bezier((474, 466), (492, 444), (520, 444), (538, 466), 16), INK, 10)

    # 5) Storybook comic defeat accents matching deepseek/portrait_defeat.png (blue sweatdrop + dizzy spiral!)
    drop = cubic_bezier((344, 198), (366, 238), (376, 266), (344, 276), 14) + cubic_bezier((344, 276), (312, 266), (322, 238), (344, 198), 14)[1:]
    _fill_aa_poly_rgba(arr, drop, (132, 214, 252, 255), INK, 7)
    cv2.circle(arr, (336, 246), 6, (245, 252, 255, 240), -1, lineType=cv2.LINE_AA)

    sp_pts = []
    for i in range(48):
        t = i / 47.0
        ang = t * math.tau * 2.15 + 0.4
        rad = 6.0 + t * 44.0
        sp_pts.append((830 + math.cos(ang) * rad, 200 + math.sin(ang) * rad))
    _draw_aa_curve_rgba(arr, sp_pts, (124, 146, 178, 240), 10)

    return Image.fromarray(arr, mode="RGBA")


def fit_portrait(im: Image.Image, out_path: Path, margin: float = 0.025, squash: tuple[float, float] = (1.0, 1.0)) -> None:
    arr = np.array(im, dtype=np.uint8)
    ys, xs = np.where(arr[:, :, 3] > 14)
    crop = im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    cw, ch = crop.size
    usable = int(round(PORTRAIT_SIZE * (1.0 - margin * 2.0)))
    sc = min(usable / cw, usable / ch)
    nw = max(1, int(round(cw * sc * squash[0])))
    nh = max(1, int(round(ch * sc * squash[1])))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (PORTRAIT_SIZE, PORTRAIT_SIZE), (0, 0, 0, 0))
    px = (PORTRAIT_SIZE - nw) // 2
    py = PORTRAIT_SIZE - nh - int(round(PORTRAIT_SIZE * margin))
    out.paste(resized, (px, max(0, py)), resized)
    out.save(out_path)


def place_sprite_on_80(
    im: Image.Image,
    target_h: float = 74.0,
    foot_y: float = 77.0,
    scale_xy: tuple[float, float] = (1.0, 1.0),
    offset_xy: tuple[float, float] = (0.0, 0.0),
) -> Image.Image:
    """Normalizes any extracted character sprite to exact 80x80 with feet anchored at foot_y."""
    arr = np.array(im, dtype=np.uint8)
    ys, xs = np.where(arr[:, :, 3] > 16)
    crop = im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    cw, ch = crop.size
    sc = min(target_h / ch, 74.0 / cw)
    nw = max(1, int(round(cw * sc * scale_xy[0])))
    nh = max(1, int(round(ch * sc * scale_xy[1])))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (SPRITE_SIZE, SPRITE_SIZE), (0, 0, 0, 0))
    px = int(round((SPRITE_SIZE - nw) * 0.5 + offset_xy[0]))
    py = int(round(foot_y - nh + offset_xy[1]))
    # Guard top edge so head never clips off 80x80
    py = max(0, min(SPRITE_SIZE - nh, py))
    px = max(0, min(SPRITE_SIZE - nw, px))
    out.paste(resized, (px, py), resized)
    return out


def build_idle_6(base_im: Image.Image, prefix: str) -> None:
    """6-frame silky breathing idle anchored strictly at feet (zero foot sliding)."""
    place_sprite_on_80(base_im, target_h=74.0, foot_y=77.0).save(OUT_DIR / f"{prefix}.png")
    for i in range(6):
        s = math.sin((i / 6.0) * math.tau)
        sx = 1.0 - 0.022 * s
        sy = 1.0 + 0.028 * s
        place_sprite_on_80(base_im, target_h=74.0, foot_y=77.0, scale_xy=(sx, sy)).save(OUT_DIR / f"{prefix}_{i+1:02d}.png")


def build_walk_12(keys: list[Image.Image], idle_im: Image.Image, prefix: str, side_view: bool = False) -> None:
    """
    12-frame silky walk cycle built directly from the user's 3 real drawn walk frames (keys[0..2])
    + real drawn idle frame, with subtle stride height bob & squash-stretch!
    """
    f0, f1, f2 = keys[0], keys[1], keys[2]
    if side_view:
        # Row 3 side walk has 3 distinct progressive right-facing stride poses -> smooth 12-frame loop!
        seq = [
            (f0, 0.0, (1.00, 1.00)),
            (f0, -1.2, (0.98, 1.02)),
            (f1, -2.0, (0.97, 1.03)),
            (f1, -1.0, (1.00, 1.00)),
            (f2, 0.0, (1.02, 0.98)),
            (f2, -0.8, (1.00, 1.00)),
            (f1, -1.8, (0.98, 1.02)),
            (f1, -1.0, (1.00, 1.00)),
            (f0, 0.0, (1.02, 0.98)),
            (f0, -1.0, (0.99, 1.01)),
            (f1, -1.6, (0.98, 1.02)),
            (f2, -0.6, (1.00, 1.00)),
        ]
    else:
        # Down & Up walks: f0 = left stride, f1/idle = passing neutral, f2 = right stride!
        mid = f1
        seq = [
            (idle_im, 0.0, (1.02, 0.98)),
            (f0, -1.4, (0.99, 1.01)),
            (f0, -2.2, (0.98, 1.02)),
            (f0, -1.2, (1.00, 1.00)),
            (mid, -0.4, (1.01, 0.99)),
            (idle_im, 0.0, (1.02, 0.98)),
            (idle_im, 0.0, (1.02, 0.98)),
            (f2, -1.4, (0.99, 1.01)),
            (f2, -2.2, (0.98, 1.02)),
            (f2, -1.2, (1.00, 1.00)),
            (mid, -0.4, (1.01, 0.99)),
            (idle_im, 0.0, (1.02, 0.98)),
        ]
    for i, (frame_im, dy, sxy) in enumerate(seq):
        place_sprite_on_80(frame_im, target_h=74.0, foot_y=77.0, scale_xy=sxy, offset_xy=(0.0, dy)).save(
            OUT_DIR / f"{prefix}_{i+1:02d}.png"
        )


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    print("1) Processing high-res studio portraits (select / victory / landing / defeat)...")
    sel_rgb = np.array(Image.open(REF_SELECT).convert("RGB"))
    vic_rgb = np.array(Image.open(REF_VICTORY).convert("RGB"))

    p_select = remove_white_bg_clean(sel_rgb, neck_y_ratio=0.50, remove_interior_white=True)
    # Victory portrait has closed eyes (no white sclera), so neck_y_ratio=0.0 cleanly clears flying-hair pockets too!
    p_victory = remove_white_bg_clean(vic_rgb, neck_y_ratio=0.0, remove_interior_white=True)
    p_landing = make_landing_portrait_from_select(sel_rgb)
    p_defeat = make_defeat_portrait_from_select(sel_rgb)

    fit_portrait(p_select, OUT_DIR / "portrait_select.png")
    fit_portrait(p_select, OUT_DIR / "portrait_title_01.png")
    fit_portrait(p_victory, OUT_DIR / "portrait_victory.png")
    fit_portrait(p_victory, OUT_DIR / "portrait_title_02.png")
    fit_portrait(p_landing, OUT_DIR / "portrait_title_03.png", squash=(1.03, 0.97))
    fit_portrait(p_defeat, OUT_DIR / "portrait_defeat.png")

    print("2) Slicing 3-view idle turnaround & 3x3 walk spritesheet...")
    idle_rgb = np.array(Image.open(REF_IDLE_3V).convert("RGB"))
    idle_down_raw = remove_white_bg_clean(idle_rgb[40:555, 25:345], neck_y_ratio=0.50, remove_interior_white=True)
    idle_up_raw = remove_white_bg_clean(idle_rgb[40:555, 365:685], neck_y_ratio=0.50, remove_interior_white=True)
    # Right-most view in idle_3v faces LEFT -> flip horizontally so it faces RIGHT matching walk_side & Godot!
    idle_side_raw = remove_white_bg_clean(idle_rgb[40:555, 695:1015], neck_y_ratio=0.50, remove_interior_white=True).transpose(
        Image.Transpose.FLIP_LEFT_RIGHT
    )

    walk_rgb = np.array(Image.open(REF_WALK_3X3).convert("RGB"))
    row_ranges = [(17, 209), (209, 391), (392, 570)]
    col_ranges = [(198, 345), (442, 582), (684, 835)]

    walk_rows: list[list[Image.Image]] = []
    for r_i, (ry0, ry1) in enumerate(row_ranges):
        row_ims: list[Image.Image] = []
        for cx0, cx1 in col_ranges:
            cell = remove_white_bg_clean(walk_rgb[ry0:ry1, cx0:cx1], neck_y_ratio=0.50, remove_interior_white=True)
            row_ims.append(cell)
        walk_rows.append(row_ims)

    # Row 0 = Down (Front), Row 1 = Up (Back), Row 2 = Side (Right)
    build_idle_6(idle_down_raw, "idle_down")
    build_idle_6(idle_up_raw, "idle_up")
    build_idle_6(idle_side_raw, "idle_side")

    build_walk_12(walk_rows[0], idle_down_raw, "walk_down", side_view=False)
    build_walk_12(walk_rows[1], idle_up_raw, "walk_up", side_view=False)
    build_walk_12(walk_rows[2], idle_side_raw, "walk_side", side_view=True)

    # Build visual QA audit sheet on BOTH light cream AND dark slate background (to catch ANY white halo!)
    sheet = Image.new("RGBA", (1280, 680), (246, 243, 234, 255))
    # Dark checkband across entire bottom half to prove ZERO white halo or enclosed white pockets!
    dark_band = Image.new("RGBA", (1240, 396), (46, 68, 56, 255))
    sheet.alpha_composite(dark_band, (20, 268))

    chars_dir = OUT_DIR.parent
    for idx, cid in enumerate(["gpt", "claude", "grok", "deepseek", "doubao"]):
        im = Image.open(chars_dir / cid / "portrait_select.png").resize((220, 220), Image.Resampling.LANCZOS)
        sheet.alpha_composite(im, (28 + idx * 246, 24))
    for idx, fn in enumerate(["portrait_victory.png", "portrait_title_03.png", "portrait_defeat.png"]):
        im = Image.open(OUT_DIR / fn).resize((216, 216), Image.Resampling.LANCZOS)
        sheet.alpha_composite(im, (28 + idx * 228, 286))
    # Show all 3 idle & 3 walk directions on dark grass band to verify zero white halo + consistent scale!
    spr_list = [
        ("idle_down_01.png", 740, 355), ("idle_side_01.png", 905, 355), ("idle_up_01.png", 1070, 355),
        ("walk_down_03.png", 740, 505), ("walk_side_03.png", 905, 505), ("walk_up_03.png", 1070, 505),
    ]
    for fn, sx, sy in spr_list:
        im = Image.open(OUT_DIR / fn).resize((132, 132), Image.Resampling.NEAREST)
        sheet.alpha_composite(im, (sx, sy))

    out_qa = Path(r"C:\Users\俞波\.gemini\antigravity\brain\47cdf024-e950-41fa-ba94-2072f9a47f15\scratch\doubao_studio_qa.png")
    sheet.save(out_qa)
    print(f"Done! Saved {len(list(OUT_DIR.glob('*.png')))} studio PNGs and QA sheet {out_qa}")


if __name__ == "__main__":
    main()
