from __future__ import annotations

import math
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "art" / "characters" / "doubao"
PORTRAIT_CANVAS = 1024
SPRITE_CANVAS = 512
PORTRAIT_SIZE = 256
SPRITE_SIZE = 80

# Warm anime storybook palette harmonized with GPT / Claude / Grok / DeepSeek
INK = (58, 34, 44, 255)          # Crisp warm cocoa-plum ink
INK_SOFT = (104, 64, 72, 255)    # Delicate interior detail lines
SKIN_BASE = (255, 240, 228)
SKIN_SHADE = (244, 206, 186)
SKIN_HI = (255, 250, 245)
BLUSH = (248, 146, 138)

# Warm honey-caramel chestnut hair (rich anime gradient)
HAIR_DEEP = (96, 54, 38)
HAIR_DARK = (128, 74, 48)
HAIR_BASE = (176, 110, 72)
HAIR_LIGHT = (218, 152, 106)
HAIR_HI = (255, 228, 192)

# Fresh spring mint-jade & cream storybook palette
MINT_DEEP = (34, 118, 86)
MINT_DARK = (52, 154, 116)
MINT_BASE = (92, 204, 158)
MINT_LIGHT = (154, 238, 200)
MINT_PALE = (216, 252, 235)

SPROUT_DARK = (38, 146, 76)
SPROUT_BASE = (78, 212, 120)
SPROUT_HI = (176, 250, 192)

CREAM_SHADE = (224, 216, 204)
CREAM_MID = (244, 238, 228)
CREAM_BASE = (255, 252, 245)
CREAM_HI = (255, 255, 254)

GOLD_DARK = (182, 124, 38)
GOLD_BASE = (248, 198, 78)
GOLD_HI = (255, 242, 178)

SHOE_DARK = (66, 42, 38)
SHOE_BASE = (102, 66, 56)
SHOE_HI = (154, 108, 92)

EYE_RIM = (22, 76, 56)
EYE_TOP = (32, 118, 86)
EYE_MID = (64, 186, 136)
EYE_GLOW = (154, 250, 204)
EYE_PUPIL = (18, 48, 40)


def cubic_bezier(
    p0: tuple[float, float],
    p1: tuple[float, float],
    p2: tuple[float, float],
    p3: tuple[float, float],
    steps: int = 20,
) -> list[tuple[float, float]]:
    pts: list[tuple[float, float]] = []
    for i in range(steps + 1):
        t = i / steps
        mt = 1.0 - t
        x = (mt**3) * p0[0] + 3 * (mt**2) * t * p1[0] + 3 * mt * (t**2) * p2[0] + (t**3) * p3[0]
        y = (mt**3) * p0[1] + 3 * (mt**2) * t * p1[1] + 3 * mt * (t**2) * p2[1] + (t**3) * p3[1]
        pts.append((x, y))
    return pts


def sample_bezier_chain(segments: list[tuple[tuple[float, float], ...]], steps: int = 16) -> list[tuple[float, float]]:
    pts: list[tuple[float, float]] = []
    for idx, seg in enumerate(segments):
        p0, p1, p2, p3 = seg
        seg_pts = cubic_bezier(p0, p1, p2, p3, steps=steps)
        if idx > 0:
            seg_pts = seg_pts[1:]
        pts.extend(seg_pts)
    return pts


def rot_pt(pt: tuple[float, float], center: tuple[float, float], deg: float) -> tuple[float, float]:
    rad = math.radians(deg)
    ca, sa = math.cos(rad), math.sin(rad)
    dx, dy = pt[0] - center[0], pt[1] - center[1]
    return (center[0] + dx * ca - dy * sa, center[1] + dx * sa + dy * ca)


def ellipse_poly(cx: float, cy: float, rx: float, ry: float, deg: float = 0.0, n: int = 38) -> list[tuple[float, float]]:
    rad = math.radians(deg)
    ca, sa = math.cos(rad), math.sin(rad)
    pts: list[tuple[float, float]] = []
    for i in range(n):
        a = (i / n) * math.tau
        lx = math.cos(a) * rx
        ly = math.sin(a) * ry
        pts.append((cx + lx * ca - ly * sa, cy + lx * sa + ly * ca))
    return pts


class Painter:
    """Coordinate-normalized 1024-space painter that renders cleanly at any resolution (1024 or 512)."""

    def __init__(self, size: int) -> None:
        self.size = size
        self.s = size / 1024.0
        self.buf = np.zeros((size, size, 4), dtype=np.uint8)

    def _ipts(self, pts: list[tuple[float, float]]) -> np.ndarray:
        s = self.s
        return np.array([[int(round(x * s)), int(round(y * s))] for x, y in pts], dtype=np.int32)

    def _w(self, w: float) -> int:
        return max(1, int(round(w * self.s)))

    def composite(self, src: np.ndarray, x0: int = 0, y0: int = 0) -> None:
        h, w = src.shape[:2]
        dst = self.buf[y0:y0 + h, x0:x0 + w]
        sa = src[:, :, 3:4].astype(np.float32) * (1.0 / 255.0)
        da = dst[:, :, 3:4].astype(np.float32) * (1.0 / 255.0)
        out_a = sa + da * (1.0 - sa)
        safe_a = np.where(out_a > 1e-5, out_a, 1.0)
        out_rgb = (src[:, :, :3].astype(np.float32) * sa + dst[:, :, :3].astype(np.float32) * da * (1.0 - sa)) / safe_a
        dst[:, :, :3] = np.clip(out_rgb, 0, 255).astype(np.uint8)
        dst[:, :, 3:4] = np.clip(out_a * 255.0, 0, 255).astype(np.uint8)

    def _bbox(self, ip: np.ndarray, pad: int) -> tuple[int, int, int, int] | None:
        x0 = max(0, int(ip[:, 0].min()) - pad)
        y0 = max(0, int(ip[:, 1].min()) - pad)
        x1 = min(self.size, int(ip[:, 0].max()) + pad + 1)
        y1 = min(self.size, int(ip[:, 1].max()) + pad + 1)
        if x1 <= x0 or y1 <= y0:
            return None
        return (x0, y0, x1, y1)

    def fill_poly(
        self,
        pts: list[tuple[float, float]],
        fill: tuple[int, int, int, int],
        outline: tuple[int, int, int, int] | None = None,
        ow: float = 0.0,
    ) -> None:
        ip = self._ipts(pts)
        pad = self._w(ow) + 4
        bb = self._bbox(ip, pad)
        if bb is None:
            return
        x0, y0, x1, y1 = bb
        loc = ip - np.array([x0, y0], dtype=np.int32)
        layer = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.uint8)
        cv2.fillPoly(layer, [loc], fill, lineType=cv2.LINE_AA)
        if outline is not None and ow > 0:
            cv2.polylines(layer, [loc], True, outline, self._w(ow), lineType=cv2.LINE_AA)
        self.composite(layer, x0, y0)

    def stroke(
        self,
        pts: list[tuple[float, float]],
        color: tuple[int, int, int, int],
        width: float = 6.0,
        closed: bool = False,
    ) -> None:
        if len(pts) < 2:
            return
        ip = self._ipts(pts)
        wpx = self._w(width)
        bb = self._bbox(ip, wpx + 4)
        if bb is None:
            return
        x0, y0, x1, y1 = bb
        loc = ip - np.array([x0, y0], dtype=np.int32)
        layer = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.uint8)
        cv2.polylines(layer, [loc], closed, color, wpx, lineType=cv2.LINE_AA)
        self.composite(layer, x0, y0)

    def cel(
        self,
        pts: list[tuple[float, float]],
        base: tuple[int, int, int],
        shade: tuple[int, int, int],
        hi: tuple[int, int, int] | None = None,
        outline: tuple[int, int, int, int] | None = INK,
        ow: float = 7.5,
        shade_off: tuple[float, float] = (0.0, 22.0),
        hi_off: tuple[float, float] = (-14.0, -18.0),
        hi_alpha: int = 135,
        grad: bool = True,
    ) -> None:
        ip = self._ipts(pts)
        pad = max(self._w(ow), int(abs(shade_off[0]) * self.s), int(abs(shade_off[1]) * self.s)) + 6
        bb = self._bbox(ip, pad)
        if bb is None:
            return
        x0, y0, x1, y1 = bb
        lh, lw = y1 - y0, x1 - x0
        loc = ip - np.array([x0, y0], dtype=np.int32)
        mask = np.zeros((lh, lw), dtype=np.uint8)
        cv2.fillPoly(mask, [loc], 255, lineType=cv2.LINE_AA)
        ys, xs = np.where(mask > 0)
        if ys.size == 0:
            return
        my0, my1 = int(ys.min()), int(ys.max())
        mx0, mx1 = int(xs.min()), int(xs.max())
        bh = max(my1 - my0, 1)

        layer = np.zeros((lh, lw, 4), dtype=np.uint8)
        if grad:
            t = np.linspace(0.0, 1.0, bh + 1, dtype=np.float32)[:, None]
            mix = np.clip((t - 0.45) / 0.55, 0.0, 1.0) ** 1.3
            b_c = np.array(base, dtype=np.float32)
            sh_c = np.array(shade, dtype=np.float32)
            row = b_c[None, :] * (1.0 - mix) + sh_c[None, :] * mix
            layer[my0:my1 + 1, mx0:mx1 + 1, :3] = np.clip(row[:, None, :], 0, 255).astype(np.uint8)
        else:
            layer[my0:my1 + 1, mx0:mx1 + 1, :3] = np.array(base, dtype=np.uint8)
        layer[:, :, 3] = mask

        if shade_off != (0.0, 0.0):
            sx, sy = shade_off
            sh_loc = self._ipts([(x - sx, y - sy) for x, y in pts]) - np.array([x0, y0], dtype=np.int32)
            lit = np.zeros((lh, lw), dtype=np.uint8)
            cv2.fillPoly(lit, [sh_loc], 255, lineType=cv2.LINE_AA)
            rim = cv2.subtract(mask, lit)
            rf = (rim.astype(np.float32) * (1.0 / 255.0)) * 0.65
            sh_arr = np.array(shade, dtype=np.float32)
            layer[:, :, :3] = np.clip(
                layer[:, :, :3].astype(np.float32) * (1.0 - rf[:, :, None]) + sh_arr[None, None, :] * rf[:, :, None],
                0,
                255,
            ).astype(np.uint8)

        if hi is not None and hi_alpha > 0:
            hx, hy = hi_off[0] * self.s, hi_off[1] * self.s
            hi_l = np.zeros((lh, lw, 4), dtype=np.uint8)
            cx = int((mx0 + mx1) * 0.5 + hx)
            cy = int(my0 + bh * 0.26 + hy * 0.32)
            rx = max(int((mx1 - mx0) * 0.27), 3)
            ry = max(int(bh * 0.13), 3)
            cv2.ellipse(hi_l, (cx, cy), (rx, ry), -10, 0, 360, (*hi, hi_alpha), -1, lineType=cv2.LINE_AA)
            hi_l[:, :, 3] = np.minimum(hi_l[:, :, 3], mask)
            sa = hi_l[:, :, 3:4].astype(np.float32) * (1.0 / 255.0)
            layer[:, :, :3] = np.clip(
                hi_l[:, :, :3].astype(np.float32) * sa + layer[:, :, :3].astype(np.float32) * (1.0 - sa),
                0,
                255,
            ).astype(np.uint8)

        self.composite(layer, x0, y0)
        if outline is not None and ow > 0:
            self.stroke(pts, outline, width=ow, closed=True)

    def blur_ellipse(self, cx: float, cy: float, rx: float, ry: float, color: tuple[int, int, int, int], ksize: int = 25) -> None:
        layer = np.zeros_like(self.buf)
        cv2.ellipse(layer, (int(cx * self.s), int(cy * self.s)), (max(int(rx * self.s), 2), max(int(ry * self.s), 2)), 0, 0, 360, color, -1, lineType=cv2.LINE_AA)
        k = max(3, int(round(ksize * self.s)) | 1)
        layer = cv2.GaussianBlur(layer, (k, k), k * 0.3)
        self.composite(layer)

    def to_image(self, outer_px: float = 3.5) -> Image.Image:
        arr = self.buf
        if outer_px > 0:
            rad = max(1, int(round(outer_px * self.s)))
            k = rad * 2 + 1
            kernel = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (k, k))
            dil = cv2.dilate(arr[:, :, 3], kernel, iterations=1)
            dil = cv2.GaussianBlur(dil, (3, 3), 0.7)
            dil = np.clip(dil.astype(np.float32) * 1.15, 0, 255).astype(np.uint8)
            bg = np.zeros_like(arr)
            bg[:, :, 0] = INK[0]
            bg[:, :, 1] = INK[1]
            bg[:, :, 2] = INK[2]
            bg[:, :, 3] = dil
            sa = arr[:, :, 3:4].astype(np.float32) * (1.0 / 255.0)
            da = bg[:, :, 3:4].astype(np.float32) * (1.0 / 255.0)
            oa = sa + da * (1.0 - sa)
            safe = np.where(oa > 1e-5, oa, 1.0)
            rgb = (arr[:, :, :3].astype(np.float32) * sa + bg[:, :, :3].astype(np.float32) * da * (1.0 - sa)) / safe
            out = np.zeros_like(arr)
            out[:, :, :3] = np.clip(rgb, 0, 255).astype(np.uint8)
            out[:, :, 3:4] = np.clip(oa * 255.0, 0, 255).astype(np.uint8)
            return Image.fromarray(out, mode="RGBA")
        return Image.fromarray(arr, mode="RGBA")


def draw_bow(p: Painter, cx: float, cy: float, scale: float = 1.0, deg: float = 0.0, ow: float = 6.5, gold_center: bool = False) -> None:
    def q(dx: float, dy: float) -> tuple[float, float]:
        return rot_pt((cx + dx * scale, cy + dy * scale), (cx, cy), deg)

    # Flowing ribbon tails
    for side in (-1, 1):
        tail = [
            q(side * 6, 8),
            q(side * 54, 72),
            q(side * 36, 98),
            q(side * 22, 80),
            q(side * 12, 94),
            q(side * 2, 18),
        ]
        p.cel(tail, MINT_BASE, MINT_DARK, MINT_PALE, INK, ow, (0, 10), (0, -8), 110)

    # Plump bow loops with soft inner fold
    for side in (-1, 1):
        loop = sample_bezier_chain([
            (q(0, 0), q(side * 26, -38), q(side * 76, -34), q(side * 74, 4)),
            (q(side * 74, 4), q(side * 70, 36), q(side * 26, 36), q(0, 4)),
        ], 14)
        p.cel(loop, MINT_LIGHT, MINT_BASE, MINT_PALE, INK, ow, (0, 12), (-6 * side, -8), 155)
        p.stroke([q(side * 14, 2), q(side * 44, 0)], (*MINT_DEEP, 210), max(ow * 0.45, 3.0))

    # Knot or golden pearl gem
    knot = ellipse_poly(cx, cy + 2 * scale, 18 * scale, 16 * scale, deg, 24)
    if gold_center:
        p.cel(knot, GOLD_BASE, GOLD_DARK, GOLD_HI, INK, ow, (0, 6), (-4, -4), 190)
    else:
        p.cel(knot, MINT_LIGHT, MINT_DARK, CREAM_HI, INK, ow, (0, 6), (-4, -4), 165)


def draw_bun_accessory(p: Painter, cx: float, cy: float, side: int, scale: float = 1.0, ow: float = 6.5) -> None:
    """Frilly cream-lace bun cover wrap + golden bead band + mint silk bow in FRONT of hair crown!"""
    deg = side * 34.0
    def q(dx: float, dy: float) -> tuple[float, float]:
        return rot_pt((cx + dx * scale, cy + dy * scale), (cx, cy), deg)

    # Scalloped cream lace collar hugging the base of the bun (breaks bear-ear silhouette completely!)
    lace_pts: list[tuple[float, float]] = [q(-78, 12)]
    for i in range(5):
        x0 = -78.0 + 31.2 * i
        x1 = x0 + 31.2
        lace_pts.extend(cubic_bezier(q(x0, 10), q(x0 + 4, -22), q(x1 - 4, -22), q(x1, 10), 6)[1:])
    lace_pts.extend(cubic_bezier(q(78, 10), q(44, 34), q(-44, 34), q(-78, 12), 10)[1:])
    p.cel(lace_pts, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 8), (0, -6), 140)

    # Mint silk wrap band across the base of the bun
    band = sample_bezier_chain([
        (q(-74, 8), q(-24, 28), q(24, 28), q(74, 8)),
        (q(74, 8), q(80, 26), q(66, 36), q(56, 38)),
        (q(56, 38), q(18, 52), q(-18, 52), q(-56, 38)),
        (q(-56, 38), q(-66, 36), q(-80, 26), q(-74, 8)),
    ], 10)
    p.cel(band, MINT_BASE, MINT_DARK, MINT_LIGHT, INK, ow, (0, 8), (0, -4), 140)

    # Lush mint silk bow perched right on the outer-front of the bun!
    bx, by = q(side * 28, 22)
    draw_bow(p, bx, by, scale=0.72 * scale, deg=deg + side * 8.0, ow=ow, gold_center=True)


def draw_sprout_crown(p: Painter, cx: float, cy: float, scale: float = 1.0, sway: float = 0.0, ow: float = 7.0) -> None:
    """Signature adorable emerald twin-leaf bean sprout + tiny cream blossom bud on top!"""
    def q(dx: float, dy: float) -> tuple[float, float]:
        return rot_pt((cx + dx * scale, cy + dy * scale), (cx, cy), sway)

    stem = cubic_bezier(q(0, 16), q(-4, -14), q(-2, -40), q(2, -56), 14)
    p.stroke(stem, INK, (ow + 8.0) * scale)
    p.stroke(stem, (*SPROUT_BASE, 255), max(ow - 1.0, 4.0) * scale)

    # Left juicy heart leaf
    l_leaf = sample_bezier_chain([
        (q(0, -52), q(-24, -102), q(-100, -104), q(-112, -62)),
        (q(-112, -62), q(-98, -22), q(-34, -18), q(0, -44)),
    ], 14)
    p.cel(l_leaf, SPROUT_BASE, SPROUT_DARK, SPROUT_HI, INK, ow, (0, 12), (-14, -12), 185)
    p.stroke(cubic_bezier(q(-10, -48), q(-42, -62), q(-70, -66), q(-90, -60), 10), (*SPROUT_DARK, 210), max(ow * 0.45, 3.0))

    # Right jaunty leaf
    r_leaf = sample_bezier_chain([
        (q(2, -52), q(24, -102), q(96, -112), q(106, -70)),
        (q(106, -70), q(94, -30), q(32, -22), q(2, -44)),
    ], 14)
    p.cel(r_leaf, SPROUT_BASE, SPROUT_DARK, SPROUT_HI, INK, ow, (0, 12), (10, -12), 185)
    p.stroke(cubic_bezier(q(10, -48), q(40, -66), q(66, -72), q(84, -68), 10), (*SPROUT_DARK, 210), max(ow * 0.45, 3.0))

    # Tiny glowing golden-cream blossom pearl right between the sprout leaves
    bud = ellipse_poly(q(1, -50)[0], q(1, -50)[1], 14 * scale, 14 * scale, 0, 18)
    p.cel(bud, GOLD_BASE, GOLD_DARK, GOLD_HI, INK, max(ow - 2.0, 4.0), (0, 4), (-3, -3), 200)


def draw_doubao_mascot(p: Painter, cx: float, cy: float, scale: float = 1.0, tilt: float = 0.0, ow: float = 6.0) -> None:
    """Super cute smiling steamed bean-bun mascot charm (小豆包) with blush and leaf."""
    def q(dx: float, dy: float) -> tuple[float, float]:
        return rot_pt((cx + dx * scale, cy + dy * scale), (cx, cy), tilt)

    bun = sample_bezier_chain([
        (q(0, -40), q(32, -40), q(52, -12), q(50, 14)),
        (q(50, 14), q(48, 38), q(24, 44), q(0, 44)),
        (q(0, 44), q(-24, 44), q(-48, 38), q(-50, 14)),
        (q(-50, 14), q(-52, -12), q(-32, -40), q(0, -40)),
    ], 12)
    p.cel(bun, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 10), (-10, -10), 180)
    # Tiny pinched top bun fold
    p.stroke(cubic_bezier(q(-12, -32), q(0, -24), q(10, -28), q(16, -34), 8), (*CREAM_SHADE, 220), max(ow * 0.5, 2.5))
    # Tiny emerald sprout leaf
    leaf = sample_bezier_chain([
        (q(0, -38), q(12, -62), q(34, -58), q(28, -42)),
        (q(28, -42), q(18, -32), q(6, -32), q(0, -38)),
    ], 10)
    p.cel(leaf, SPROUT_BASE, SPROUT_DARK, SPROUT_HI, INK, max(ow - 2.0, 3.5), (0, 4), (0, -4), 160)
    # Kawaii face
    for sx in (-16, 16):
        ex, ey = q(sx, 2)
        p.fill_poly(ellipse_poly(ex, ey, 5.2 * scale, 5.8 * scale, tilt, 14), INK)
        bx, by = q(sx * 1.42, 12)
        p.fill_poly(ellipse_poly(bx, by, 8.5 * scale, 4.5 * scale, tilt, 14), (*BLUSH, 170))
    p.stroke(cubic_bezier(q(-8, 10), q(-4, 18), q(4, 18), q(8, 10), 10), INK, max(ow * 0.65, 3.0))


def draw_anime_eye(
    p: Painter,
    cx: float,
    cy: float,
    rx: float = 52.0,
    ry: float = 47.0,
    is_left: bool = True,
    mode: str = "open",
    ow: float = 7.5,
) -> None:
    side = -1 if is_left else 1
    if mode == "laugh":
        arc = cubic_bezier(
            (cx - rx * 0.90, cy + ry * 0.14),
            (cx - rx * 0.42, cy - ry * 0.58),
            (cx + rx * 0.42, cy - ry * 0.58),
            (cx + rx * 0.90, cy + ry * 0.14),
            18,
        )
        p.stroke(arc, INK, ow + 6.5)
        p.stroke([arc[-1] if not is_left else arc[0], (cx + side * rx * 1.10, cy - ry * 0.08)], INK, ow + 1.0)
        return

    if mode == "soft_closed":
        arc = cubic_bezier(
            (cx - rx * 0.94, cy - ry * 0.08),
            (cx - rx * 0.40, cy + ry * 0.34),
            (cx + rx * 0.40, cy + ry * 0.34),
            (cx + rx * 0.94, cy - ry * 0.08),
            18,
        )
        p.stroke(arc, INK, ow + 5.5)
        p.stroke([arc[-1] if not is_left else arc[0], (cx + side * rx * 1.12, cy - ry * 0.24)], INK, ow)
        return

    h = p.size
    s = p.s
    layer = np.zeros((h, h, 4), dtype=np.uint8)
    icx, icy = int(cx * s), int(cy * s)
    irx, iry = max(int(rx * s), 3), max(int(ry * s), 3)

    # Sclera & soft upper eyelid shadow
    cv2.ellipse(layer, (icx, icy), (int(irx * 1.04), int(iry * 0.94)), 0, 0, 360, (255, 253, 250, 255), -1, lineType=cv2.LINE_AA)
    cv2.ellipse(layer, (icx, icy - int(iry * 0.36)), (int(irx * 1.02), int(iry * 0.54)), 0, 0, 360, (234, 222, 228, 255), -1, lineType=cv2.LINE_AA)
    sclera = np.zeros((h, h), dtype=np.uint8)
    cv2.ellipse(sclera, (icx, icy), (int(irx * 1.04), int(iry * 0.93)), 0, 0, 360, 255, -1, lineType=cv2.LINE_AA)

    # Jewel emerald-jade iris (slightly taller oval nestled inside almond eye)
    erx, ery = max(int(irx * 0.76), 2), max(int(iry * 0.88), 2)
    ecy = icy + int(iry * 0.06)
    cv2.ellipse(layer, (icx, ecy), (erx, ery), 0, 0, 360, (*EYE_RIM, 255), -1, lineType=cv2.LINE_AA)
    cv2.ellipse(layer, (icx, ecy + 1), (int(erx * 0.88), int(ery * 0.88)), 0, 0, 360, (*EYE_MID, 255), -1, lineType=cv2.LINE_AA)
    cv2.ellipse(layer, (icx, ecy - int(ery * 0.28)), (int(erx * 0.86), int(ery * 0.60)), 0, 0, 360, (*EYE_TOP, 255), -1, lineType=cv2.LINE_AA)
    cv2.ellipse(layer, (icx, ecy + int(ery * 0.42)), (int(erx * 0.72), int(ery * 0.44)), 0, 0, 360, (*EYE_GLOW, 255), -1, lineType=cv2.LINE_AA)
    cv2.ellipse(layer, (icx, ecy + 1), (int(erx * 0.42), int(ery * 0.46)), 0, 0, 360, (*EYE_PUPIL, 255), -1, lineType=cv2.LINE_AA)
    # Warm golden-mint lower glint crescent
    cv2.ellipse(layer, (icx, ecy + int(ery * 0.50)), (int(erx * 0.48), int(ery * 0.20)), 0, 0, 360, (238, 255, 224, 235), -1, lineType=cv2.LINE_AA)

    # Crisp twin anime white catchlights!
    cv2.ellipse(layer, (icx - int(erx * 0.36), ecy - int(ery * 0.34)), (max(int(erx * 0.30), 2), max(int(ery * 0.27), 2)), -18, 0, 360, (255, 255, 255, 255), -1, lineType=cv2.LINE_AA)
    cv2.circle(layer, (icx + int(erx * 0.34), ecy + int(ery * 0.30)), max(int(erx * 0.14), 1), (255, 255, 255, 245), -1, lineType=cv2.LINE_AA)

    if mode == "teary":
        cv2.ellipse(layer, (icx, icy + int(iry * 0.66)), (int(irx * 0.90), int(iry * 0.38)), 0, 0, 360, (188, 236, 255, 220), -1, lineType=cv2.LINE_AA)
        cv2.circle(layer, (icx + int(side * irx * 0.38), icy + int(iry * 0.60)), max(int(irx * 0.17), 2), (255, 255, 255, 240), -1, lineType=cv2.LINE_AA)

    layer[:, :, 3] = np.minimum(layer[:, :, 3], sclera)
    p.composite(layer)

    # Expressive tapered arched anime upper lash + winged flick + soft crease
    upper = sample_bezier_chain([
        ((cx - rx * 1.08, cy - ry * 0.10), (cx - rx * 0.60, cy - ry * 1.12), (cx + rx * 0.60, cy - ry * 1.12), (cx + rx * 1.08, cy - ry * 0.10)),
        ((cx + rx * 1.08, cy - ry * 0.10), (cx + rx * 0.56, cy - ry * 0.66), (cx - rx * 0.56, cy - ry * 0.66), (cx - rx * 1.08, cy - ry * 0.10)),
    ], 14)
    p.fill_poly(upper, INK)
    flick = [
        (cx + side * rx * 0.92, cy - ry * 0.24),
        (cx + side * rx * 1.26, cy - ry * 0.44),
        (cx + side * rx * 1.04, cy - ry * 0.02),
    ]
    p.fill_poly(flick, INK)
    # Delicate double-eyelid crease line above eye
    crease = cubic_bezier((cx - rx * 0.64, cy - ry * 1.02), (cx - rx * 0.18, cy - ry * 1.24), (cx + rx * 0.18, cy - ry * 1.24), (cx + rx * 0.64, cy - ry * 1.02), 10)
    p.stroke(crease, (*INK_SOFT[:3], 160), max(ow * 0.38, 2.5))
    # Subtle lower rim
    lower = cubic_bezier((cx - rx * 0.62, cy + ry * 0.90), (cx - rx * 0.18, cy + ry * 1.02), (cx + rx * 0.18, cy + ry * 1.02), (cx + rx * 0.62, cy + ry * 0.90), 10)
    p.stroke(lower, (*INK_SOFT[:3], 200), max(ow * 0.46, 3.0))


def draw_blush(p: Painter, cx: float, cy: float, rx: float = 44.0, ry: float = 19.0, strong: bool = False) -> None:
    p.blur_ellipse(cx, cy, rx, ry, (*BLUSH, 155 if strong else 112), ksize=29)
    col = (232, 112, 112, 195 if strong else 145)
    for k in (-1, 0, 1):
        ox = cx + k * (rx * 0.32)
        p.stroke([(ox + 4, cy - 8), (ox - 5, cy + 8)], col, 3.2)


def draw_fx(p: Painter, mode: str) -> None:
    if mode == "victory":
        stars = [
            (136, 206, 26, MINT_LIGHT), (104, 336, 17, GOLD_BASE), (138, 630, 22, GOLD_BASE), (110, 745, 16, MINT_LIGHT),
            (888, 204, 26, GOLD_BASE), (918, 332, 17, MINT_LIGHT), (886, 615, 22, MINT_LIGHT), (916, 735, 16, GOLD_BASE),
        ]
        for sx, sy, r, col in stars:
            pts = [
                (sx, sy - r), (sx + r * 0.27, sy - r * 0.27),
                (sx + r, sy), (sx + r * 0.27, sy + r * 0.27),
                (sx, sy + r), (sx - r * 0.27, sy + r * 0.27),
                (sx - r, sy), (sx - r * 0.27, sy - r * 0.27),
            ]
            p.fill_poly(pts, (*col, 255), (*MINT_DARK, 220) if col == MINT_LIGHT else (*GOLD_DARK, 220), 3.2)
        for side in (-1, 1):
            cx = 512 + side * 412
            cy = 442
            p.stroke(cubic_bezier((cx, cy - 50), (cx + side * 24, cy - 12), (cx + side * 24, cy + 16), (cx, cy + 48), 12), (*MINT_BASE, 235), 7.5)
            p.stroke(cubic_bezier((cx + side * 24, cy - 34), (cx + side * 42, cy - 4), (cx + side * 42, cy + 12), (cx + side * 24, cy + 34), 12), (*GOLD_BASE, 235), 6.5)
    elif mode == "defeat":
        drop = sample_bezier_chain([
            ((352, 240), (372, 278), (382, 306), (352, 316)),
            ((352, 316), (322, 306), (332, 278), (352, 240)),
        ], 12)
        p.cel(drop, (148, 224, 255), (84, 174, 228), (244, 252, 255), INK, 6.0, (0, 6), (-4, -6), 200)
        sp_pts: list[tuple[float, float]] = []
        for i in range(44):
            t = i / 43.0
            ang = t * math.tau * 2.15 + 0.4
            rad = 6.0 + t * 48.0
            sp_pts.append((868 + math.cos(ang) * rad, 184 + math.sin(ang) * rad))
        p.stroke(sp_pts, (124, 146, 176, 235), 9.0)
        puff = sample_bezier_chain([
            ((864, 496), (892, 466), (944, 474), (942, 506)),
            ((942, 506), (956, 538), (912, 558), (882, 538)),
            ((882, 538), (854, 540), (846, 508), (864, 496)),
        ], 12)
        p.cel(puff, (248, 246, 252), (222, 218, 232), (255, 255, 255), (156, 142, 162, 230), 5.5, (0, 6), (-4, -6), 150)


def draw_wavy_back_hair(p: Painter, cx: float, hy: float, sway: float, ow: float) -> None:
    """Lush, flowing multi-curl anime back hair flaring playfully behind shoulders (matches Claude/DeepSeek!)."""
    pts = sample_bezier_chain([
        ((cx, hy - 208), (cx + 150, hy - 204), (cx + 252, hy - 102), (cx + 266, hy + 28)),
        # Right upper outward curl tip
        ((cx + 266, hy + 28), (cx + 318, hy + 72), (cx + 356, hy + 132), (cx + 364 + sway, hy + 178)),
        ((cx + 364 + sway, hy + 178), (cx + 324 + sway, hy + 184), (cx + 294, hy + 158), (cx + 280, hy + 134)),
        # Right lower fluffy wavy lock
        ((cx + 280, hy + 134), (cx + 332, hy + 206), (cx + 332 + sway, hy + 290), (cx + 268 + sway, hy + 324)),
        ((cx + 268 + sway, hy + 324), (cx + 216, hy + 338), (cx + 178, hy + 306), (cx + 158, hy + 270)),
        # Bottom center wave
        ((cx + 158, hy + 270), (cx + 78, hy + 296), (cx - 78, hy + 296), (cx - 158, hy + 270)),
        # Left lower fluffy wavy lock
        ((cx - 158, hy + 270), (cx - 178, hy + 306), (cx - 216, hy + 338), (cx - 268 + sway, hy + 324)),
        ((cx - 268 + sway, hy + 324), (cx - 332 + sway, hy + 290), (cx - 332, hy + 206), (cx - 280, hy + 134)),
        # Left upper outward curl tip
        ((cx - 280, hy + 134), (cx - 294, hy + 158), (cx - 324 + sway, hy + 184), (cx - 364 + sway, hy + 178)),
        ((cx - 364 + sway, hy + 178), (cx - 356, hy + 132), (cx - 318, hy + 72), (cx - 266, hy + 28)),
        ((cx - 266, hy + 28), (cx - 252, hy - 102), (cx - 150, hy - 204), (cx, hy - 208)),
    ], 14)
    p.cel(pts, HAIR_BASE, HAIR_DEEP, HAIR_LIGHT, INK, ow, (0, 34), (0, -24), 100)
    # Soft curly inner shadow lines in the flared hair waves
    for side in (-1, 1):
        p.stroke(cubic_bezier((cx + side * 224, hy + 96), (cx + side * 276, hy + 168), (cx + side * 288, hy + 244), (cx + side * 252 + sway, hy + 298), 12), (*HAIR_DEEP, 185), max(ow * 0.55, 3.0))
        p.stroke(cubic_bezier((cx + side * 238, hy + 56), (cx + side * 286, hy + 102), (cx + side * 320, hy + 138), (cx + side * 336 + sway, hy + 162), 10), (*HAIR_LIGHT, 175), max(ow * 0.50, 3.0))


def draw_doubao_front(
    pose: str = "select",
    walk_phase: float = 0.0,
    idle_phase: float = 0.0,
    for_sprite: bool = False,
) -> Image.Image:
    p = Painter(SPRITE_CANVAS if for_sprite else PORTRAIT_CANVAS)
    ow = 9.5 if for_sprite else 7.2

    bob_y = 0.0
    sprout_sway = 0.0
    l_leg_y = 0.0
    r_leg_y = 0.0
    l_arm_ang = 0.0
    r_arm_ang = 0.0
    skirt_sway = 0.0
    hair_sway = 0.0

    if pose == "idle":
        s = math.sin(idle_phase * math.tau)
        bob_y = s * 9.0
        sprout_sway = s * 7.5
        hair_sway = s * 8.0
    elif pose == "walk":
        s = math.sin(walk_phase * math.tau)
        bob_y = -abs(s) * 20.0 + 8.0
        l_leg_y = max(0.0, s) * 34.0
        r_leg_y = max(0.0, -s) * 34.0
        l_arm_ang = -s * 24.0
        r_arm_ang = s * 24.0
        sprout_sway = s * 14.0
        skirt_sway = s * 15.0
        hair_sway = s * 14.0
    elif pose == "landing":
        bob_y = 20.0
        sprout_sway = -6.0
    elif pose == "victory":
        bob_y = -14.0
        sprout_sway = 9.0
    elif pose == "defeat":
        bob_y = 46.0
        sprout_sway = -14.0

    cx = 512.0
    hy = 370.0 + bob_y
    body_top = hy + 148.0

    # LAYER 1: Wavy flowing back hair (behind torso & arms!)
    draw_wavy_back_hair(p, cx, hy, hair_sway, ow)

    # LAYER 2: Twin Buns positioned behind crown (their lace collars & mint bows will be painted IN FRONT!)
    for side in (-1, 1):
        bx = cx + side * 208.0
        by = hy - 142.0
        p.cel(ellipse_poly(bx, by, 102.0, 96.0, side * 16.0, 32), HAIR_BASE, HAIR_DARK, HAIR_HI, INK, ow, (0, 22), (-14 * side, -22), 155)
        swirl = cubic_bezier((bx - side * 34, by - 22), (bx, by - 44), (bx + side * 40, by - 14), (bx + side * 22, by + 24), 12)
        p.stroke(swirl, (*HAIR_DARK, 175), max(ow * 0.55, 3.0))

    # LAYER 3: Emerald Twin-Leaf Sprout Crown!
    draw_sprout_crown(p, cx, hy - 196.0, scale=1.06, sway=sprout_sway, ow=ow)

    # LAYER 4: Standing Legs & Mary Jane Shoes (drawn before dress for standing/walk; defeat feet drawn AFTER dress!)
    if pose != "defeat":
        for side, lift in [(-1, l_leg_y), (1, r_leg_y)]:
            lx = cx + side * 62.0
            ly = 856.0 - lift + bob_y * 0.45
            sock = sample_bezier_chain([
                ((lx - 26, ly - 56), (lx + 26, ly - 56), (lx + 28, ly + 8), (lx + 24, ly + 22)),
                ((lx + 24, ly + 22), (lx, ly + 28), (lx - 24, ly + 22), (lx - 26, ly - 56)),
            ], 8)
            p.cel(sock, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 8), (-4, -6), 120)
            shoe = ellipse_poly(lx + side * 8, ly + 42, 46.0, 34.0, side * -8.0, 26)
            p.cel(shoe, SHOE_BASE, SHOE_DARK, SHOE_HI, INK, ow, (0, 10), (-8, -8), 140)
            p.cel(ellipse_poly(lx + side * 8, ly + 27, 13.0, 7.5, 0, 16), MINT_LIGHT, MINT_DARK, CREAM_HI, INK, max(ow - 3.5, 3.0), (0, 2), (0, -2), 150)

    # LAYER 5: Layered Storybook Dress (drawn IN FRONT of back hair!)
    dress_y = body_top + 10.0
    skirt_w = 246.0 if pose == "defeat" else 232.0
    skirt_b = dress_y + (292.0 if pose == "defeat" else 318.0)

    # 5a) Scalloped cream lace petticoat hem peeking underneath
    frill: list[tuple[float, float]] = [(cx - skirt_w * 0.90 + skirt_sway, skirt_b - 28)]
    for i in range(9):
        xa = (cx - skirt_w * 0.92) + (skirt_w * 1.84) * (i / 9) + skirt_sway
        xb = (cx - skirt_w * 0.92) + (skirt_w * 1.84) * ((i + 1) / 9) + skirt_sway
        frill.extend(cubic_bezier((xa, skirt_b - 6), (xa + 5, skirt_b + 30), (xb - 5, skirt_b + 30), (xb, skirt_b - 6), 7)[1:])
    frill.append((cx + skirt_w * 0.90 + skirt_sway, skirt_b - 30))
    p.cel(frill, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 10), (0, -6), 140)

    # 5b) Main flared mint-jade skirt (cinched waist -> billowing pleated bell shape!)
    skirt = sample_bezier_chain([
        ((cx - 74, dress_y + 104), (cx - 168 + skirt_sway * 0.5, dress_y + 150), (cx - skirt_w * 0.98 + skirt_sway, dress_y + 228), (cx - skirt_w + skirt_sway, skirt_b - 20)),
        ((cx - skirt_w + skirt_sway, skirt_b - 20), (cx - skirt_w * 0.50 + skirt_sway, skirt_b + 18), (cx + skirt_w * 0.50 + skirt_sway, skirt_b + 18), (cx + skirt_w + skirt_sway, skirt_b - 20)),
        ((cx + skirt_w + skirt_sway, skirt_b - 20), (cx + skirt_w * 0.98 + skirt_sway, dress_y + 228), (cx + 168 + skirt_sway * 0.5, dress_y + 150), (cx + 74, dress_y + 104)),
        ((cx + 74, dress_y + 104), (cx + 24, dress_y + 96), (cx - 24, dress_y + 96), (cx - 74, dress_y + 104)),
    ], 16)
    p.cel(skirt, MINT_BASE, MINT_DEEP, MINT_LIGHT, INK, ow, (0, 26), (-18, -16), 145)
    # Soft pleated skirt fold lines
    for fx in (-142, -78, 78, 142):
        p.stroke(cubic_bezier((cx + fx * 0.42, dress_y + 124), (cx + fx * 0.78 + skirt_sway * 0.5, dress_y + 206), (cx + fx + skirt_sway, skirt_b - 48), (cx + fx * 1.06 + skirt_sway, skirt_b - 14), 10), (*MINT_DEEP, 165), max(ow * 0.48, 3.0))

    # 5c) Scalloped cream storybook apron layered over the mint skirt!
    apron: list[tuple[float, float]] = [(cx - 66, dress_y + 112)]
    apron.extend(cubic_bezier((cx - 66, dress_y + 112), (cx - 148 + skirt_sway * 0.6, dress_y + 162), (cx - 148 + skirt_sway, skirt_b - 62), (cx - 118 + skirt_sway, skirt_b - 34), 12)[1:])
    # 5 scalloped lace curves along apron bottom
    for i in range(5):
        t0, t1 = i / 5.0, (i + 1) / 5.0
        xa = (cx - 118 + skirt_sway) + 236 * t0
        xb = (cx - 118 + skirt_sway) + 236 * t1
        ya = (skirt_b - 34) + math.sin(t0 * math.pi) * 20
        yb = (skirt_b - 34) + math.sin(t1 * math.pi) * 20
        ym = max(ya, yb) + 22
        apron.extend(cubic_bezier((xa, ya), (xa + 8, ym), (xb - 8, ym), (xb, yb), 6)[1:])
    apron.extend(cubic_bezier((cx + 118 + skirt_sway, skirt_b - 34), (cx + 148 + skirt_sway, skirt_b - 62), (cx + 148 + skirt_sway * 0.6, dress_y + 162), (cx + 66, dress_y + 112), 12)[1:])
    p.cel(apron, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, max(ow - 1.2, 4.5), (0, 14), (-10, -10), 145)
    # Delicate mint stitch curve inside apron
    p.stroke(cubic_bezier((cx - 102 + skirt_sway, skirt_b - 42), (cx - 38 + skirt_sway, skirt_b - 16), (cx + 38 + skirt_sway, skirt_b - 16), (cx + 102 + skirt_sway, skirt_b - 42), 14), (*MINT_BASE, 220), max(ow * 0.45, 3.0))

    # 5d) Fitted upper bodice (mint sides + pleated cream center bib + golden bean buttons + ruffled shoulder wings!)
    bodice = sample_bezier_chain([
        ((cx - 82, dress_y + 16), (cx - 88, dress_y + 62), (cx - 78, dress_y + 108), (cx, dress_y + 114)),
        ((cx, dress_y + 114), (cx + 78, dress_y + 108), (cx + 88, dress_y + 62), (cx + 82, dress_y + 16)),
        ((cx + 82, dress_y + 16), (cx + 34, dress_y - 2), (cx - 34, dress_y - 2), (cx - 82, dress_y + 16)),
    ], 10)
    p.cel(bodice, MINT_BASE, MINT_DARK, MINT_LIGHT, INK, ow, (0, 10), (-8, -8), 140)
    # Ruffled cream shoulder frills (gives ultra-cute maid/storybook silhouette!)
    for side in (-1, 1):
        wing = sample_bezier_chain([
            ((cx + side * 60, dress_y + 8), (cx + side * 108, dress_y - 2), (cx + side * 124, dress_y + 38), (cx + side * 98, dress_y + 68)),
            ((cx + side * 98, dress_y + 68), (cx + side * 82, dress_y + 92), (cx + side * 66, dress_y + 80), (cx + side * 60, dress_y + 8)),
        ], 10)
        p.cel(wing, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, max(ow - 1.5, 4.5), (0, 6), (0, -4), 140)

    bib = sample_bezier_chain([
        ((cx - 48, dress_y + 18), (cx - 50, dress_y + 66), (cx - 44, dress_y + 106), (cx, dress_y + 110)),
        ((cx, dress_y + 110), (cx + 44, dress_y + 106), (cx + 50, dress_y + 66), (cx + 48, dress_y + 18)),
        ((cx + 48, dress_y + 18), (cx + 16, dress_y + 10), (cx - 16, dress_y + 10), (cx - 48, dress_y + 18)),
    ], 10)
    p.cel(bib, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, max(ow - 1.5, 4.5), (0, 8), (-4, -6), 145)
    for by_off in (54, 84):
        p.cel(ellipse_poly(cx, dress_y + by_off, 12, 9.5, 0, 18), GOLD_BASE, GOLD_DARK, GOLD_HI, INK, max(ow - 3.5, 3.0), (0, 3), (-2, -2), 190)

    # Peter Pan cream collar & mint neck bow
    for side in (-1, 1):
        col_p = sample_bezier_chain([
            ((cx, dress_y + 18), (cx + side * 44, dress_y - 4), (cx + side * 90, dress_y + 18), (cx + side * 68, dress_y + 50)),
            ((cx + side * 68, dress_y + 50), (cx + side * 38, dress_y + 58), (cx + side * 14, dress_y + 38), (cx, dress_y + 18)),
        ], 10)
        p.cel(col_p, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, max(ow - 1.5, 4.5), (0, 6), (0, -4), 135)
    draw_bow(p, cx, dress_y + 30, scale=0.44, deg=0.0, ow=max(ow - 2.5, 4.0), gold_center=True)

    # Waist mint sash + adorable dangling 小豆包 mascot charm!
    sash = sample_bezier_chain([
        ((cx - 80, dress_y + 98), (cx, dress_y + 114), (cx + 80, dress_y + 98), (cx + 84, dress_y + 122)),
        ((cx + 84, dress_y + 122), (cx, dress_y + 138), (cx - 84, dress_y + 122), (cx - 80, dress_y + 98)),
    ], 10)
    p.cel(sash, MINT_LIGHT, MINT_DARK, MINT_PALE, INK, max(ow - 1.8, 4.5), (0, 6), (0, -4), 145)

    # LAYER 6: VISIBLE PUFFY ARMS & EXPRESSIVE HANDS (IN FRONT OF BACK HAIR & DRESS SIDES!)
    if pose == "victory":
        # Both arms joyfully raised high in a super energetic cheer!
        for side in (-1, 1):
            sx, sy = cx + side * 86.0, body_top + 42.0
            hx, hy_h = cx + side * 276.0, body_top - 64.0
            sleeve = sample_bezier_chain([
                ((sx, sy - 20), (sx + side * 88, sy - 64), (hx - side * 14, hy_h - 32), (hx - side * 26, hy_h + 18)),
                ((hx - side * 26, hy_h + 18), (hx - side * 52, hy_h + 56), (sx + side * 42, sy + 64), (sx, sy + 28)),
            ], 12)
            p.cel(sleeve, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 12), (-8, -10), 150)
            p.cel(ellipse_poly(hx - side * 28, hy_h + 6, 22, 34, side * -38, 22), MINT_LIGHT, MINT_BASE, CREAM_HI, INK, max(ow - 1.5, 4.5), (0, 6), (0, -4), 145)
            p.cel(ellipse_poly(hx + side * 10, hy_h - 16, 36, 33, side * -18, 24), SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 8), (-6, -8), 140)
    elif pose == "select":
        # Left arm gracefully pinching ruffled skirt hem, right arm raised waving warmly!
        l_sl = sample_bezier_chain([
            ((cx - 82, body_top + 32), (cx - 196, body_top + 66), (cx - 236, body_top + 150), (cx - 210, body_top + 186)),
            ((cx - 210, body_top + 186), (cx - 168, body_top + 200), (cx - 126, body_top + 132), (cx - 82, body_top + 82)),
        ], 12)
        p.cel(l_sl, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 12), (-8, -8), 145)
        p.cel(ellipse_poly(cx - 196, body_top + 178, 30, 18, 24, 20), MINT_LIGHT, MINT_BASE, CREAM_HI, INK, max(ow - 2.0, 4.0), (0, 4), (0, -4), 140)
        p.cel(ellipse_poly(cx - 210, body_top + 198, 27, 25, -14, 22), SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 6), (-4, -6), 130)

        # Right arm raised out clearly waving (hand drawn after cheek-lock so all 5 fingers shine!)
        r_sl = sample_bezier_chain([
            ((cx + 82, body_top + 30), (cx + 196, body_top + 14), (cx + 266, body_top - 16), (cx + 286, body_top - 58)),
            ((cx + 286, body_top - 58), (cx + 318, body_top - 28), (cx + 272, body_top + 88), (cx + 86, body_top + 80)),
        ], 12)
        p.cel(r_sl, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 12), (0, -8), 145)
        p.cel(ellipse_poly(cx + 284, body_top - 44, 32, 18, 28, 20), MINT_LIGHT, MINT_BASE, CREAM_HI, INK, max(ow - 2.0, 4.0), (0, 4), (0, -4), 140)
    elif pose == "defeat":
        # Left arm resting gently on her skirt, right arm raised wiping her eye!
        l_sl = sample_bezier_chain([
            ((cx - 82, body_top + 34), (cx - 190, body_top + 88), (cx - 170, body_top + 186), (cx - 118, body_top + 202)),
            ((cx - 118, body_top + 202), (cx - 80, body_top + 182), (cx - 100, body_top + 114), (cx - 76, body_top + 80)),
        ], 12)
        p.cel(l_sl, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 12), (-6, -8), 140)
        p.cel(ellipse_poly(cx - 102, body_top + 206, 28, 24, 14, 20), SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 6), (-4, -6), 125)

        r_sl = sample_bezier_chain([
            ((cx + 82, body_top + 34), (cx + 204, body_top + 52), (cx + 210, body_top - 16), (cx + 152, body_top - 52)),
            ((cx + 152, body_top - 52), (cx + 126, body_top - 22), (cx + 156, body_top + 66), (cx + 82, body_top + 84)),
        ], 12)
        p.cel(r_sl, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 12), (0, -8), 140)

        # Cute sitting outstretched shoes IN FRONT OF skirt!
        for fx, fy, ang in [(cx + 38, 868, -26), (cx + 182, 858, -16)]:
            p.cel(ellipse_poly(fx - 22, fy - 34, 40, 52, ang, 22), CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 8), (-6, -8), 125)
            p.cel(ellipse_poly(fx + 8, fy + 6, 58, 44, ang, 24), SHOE_BASE, SHOE_DARK, SHOE_HI, INK, ow, (0, 10), (-8, -8), 125)
            p.fill_poly(ellipse_poly(fx + 16, fy + 10, 38, 26, ang, 20), (*SHOE_DARK, 255))
    else:
        # 'landing' | 'idle' | 'walk': puffed sleeves swinging cleanly outside dress!
        for side, ang in [(-1, l_arm_ang), (1, r_arm_ang)]:
            ax0, ay0 = cx + side * 80.0, body_top + 30.0
            out_m = rot_pt((cx + side * 194.0, body_top + 84.0), (ax0, ay0), ang)
            hand_b = rot_pt((cx + side * 188.0, body_top + 164.0), (ax0, ay0), ang)
            in_m = rot_pt((cx + side * 124.0, body_top + 132.0), (ax0, ay0), ang)
            sl = sample_bezier_chain([
                ((ax0, ay0), out_m, hand_b, (hand_b[0] - side * 26, hand_b[1] + 10)),
                ((hand_b[0] - side * 26, hand_b[1] + 10), in_m, (ax0, ay0 + 52), (ax0, ay0)),
            ], 10)
            p.cel(sl, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 10), (-6, -8), 140)
            p.cel(ellipse_poly(hand_b[0] - side * 6, hand_b[1] + 14, 24, 22, ang, 18), SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 6), (-4, -4), 120)

    # Floating / hip 小豆包 mascot charm (visible cleanly on portraits!)
    if not for_sprite:
        if pose == "select":
            # Adorable mini 小豆包 companion charm dangling right beside her hip ribbon!
            draw_doubao_mascot(p, cx + 138, dress_y + 178, scale=0.88, tilt=12.0, ow=5.8)
        elif pose == "victory":
            draw_doubao_mascot(p, cx + 136, dress_y + 172, scale=0.84, tilt=18.0, ow=5.8)
        elif pose == "landing":
            draw_doubao_mascot(p, cx + 136, dress_y + 178, scale=0.84, tilt=8.0, ow=5.8)
        else:
            draw_doubao_mascot(p, cx - 224, dress_y + 266, scale=0.86, tilt=-18.0, ow=5.8)

    # LAYER 7: Chibi Face + Soft Ears + Sparkling Emerald Jewel Eyes!
    for side in (-1, 1):
        p.cel(ellipse_poly(cx + side * 194, hy + 42, 26, 34, side * 14, 20), SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 6), (0, -4), 100)
    face = sample_bezier_chain([
        ((cx, hy - 154), (cx + 150, hy - 154), (cx + 216, hy - 42), (cx + 196, hy + 60)),
        ((cx + 196, hy + 60), (cx + 174, hy + 142), (cx + 72, hy + 168), (cx, hy + 168)),
        ((cx, hy + 168), (cx - 72, hy + 168), (cx - 174, hy + 142), (cx - 196, hy + 60)),
        ((cx - 196, hy + 60), (cx - 216, hy - 42), (cx - 150, hy - 154), (cx, hy - 154)),
    ], 16)
    p.cel(face, SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 14), (-16, -24), 95, grad=False)
    p.blur_ellipse(cx, hy - 48, 162, 54, (*SKIN_SHADE, 125), ksize=25)

    eye_mode = "open"
    if pose == "victory":
        eye_mode = "laugh"
    elif pose == "landing":
        eye_mode = "soft_closed"
    elif pose == "defeat":
        eye_mode = "teary"

    draw_blush(p, cx - 122, hy + 88, rx=44, ry=19, strong=(pose in ("victory", "defeat")))
    draw_blush(p, cx + 122, hy + 88, rx=44, ry=19, strong=(pose in ("victory", "defeat")))
    draw_anime_eye(p, cx - 94, hy + 34, rx=50, ry=47, is_left=True, mode=eye_mode, ow=ow)
    draw_anime_eye(p, cx + 94, hy + 34, rx=50, ry=47, is_left=False, mode=eye_mode, ow=ow)

    for side in (-1, 1):
        if pose == "defeat":
            brow = cubic_bezier((cx + side * 46, hy - 52), (cx + side * 78, hy - 38), (cx + side * 112, hy - 26), (cx + side * 136, hy - 22), 10)
        else:
            brow = cubic_bezier((cx + side * 56, hy - 42), (cx + side * 86, hy - 54), (cx + side * 118, hy - 50), (cx + side * 140, hy - 36), 10)
        p.stroke(brow, (*HAIR_DARK, 235), max(ow * 0.55, 3.2))

    # Cute dainty chibi mouth
    my = hy + 112.0
    if pose in ("select", "landing"):
        mouth = sample_bezier_chain([
            ((cx - 28, my - 4), (cx - 10, my - 8), (cx + 10, my - 8), (cx + 28, my - 4)),
            ((cx + 28, my - 4), (cx + 24, my + 28), (cx - 24, my + 28), (cx - 28, my - 4)),
        ], 10)
        p.cel(mouth, (238, 120, 124), (186, 72, 82), (254, 174, 170), INK, max(ow - 3.2, 3.2), (0, -6), (0, 12), 175, grad=False)
    elif pose == "victory":
        p.stroke(cubic_bezier((cx - 32, my - 2), (cx - 12, my + 22), (cx + 12, my + 22), (cx + 32, my - 2), 12), INK, max(ow - 1.5, 4.5))
    elif pose == "defeat":
        p.stroke(cubic_bezier((cx - 22, my + 14), (cx - 8, my - 2), (cx + 8, my - 2), (cx + 22, my + 14), 10), INK, max(ow - 2.0, 4.0))
    else:
        p.stroke(cubic_bezier((cx - 22, my - 2), (cx - 8, my + 16), (cx + 8, my + 16), (cx + 22, my - 2), 10), INK, max(ow - 2.2, 4.0))

    # LAYER 8: Pointed Wispy Anime Front Bangs & Curving Cheek Locks!
    bangs = sample_bezier_chain([
        ((cx, hy - 210), (cx + 146, hy - 208), (cx + 244, hy - 114), (cx + 238, hy + 26)),
        # Right cheek-hugging curved lock with dainty tip
        ((cx + 238, hy + 26), (cx + 252, hy + 130), (cx + 224, hy + 202), (cx + 184, hy + 242)),
        ((cx + 184, hy + 242), (cx + 168, hy + 190), (cx + 188, hy + 112), (cx + 174, hy + 14)),
        # Wispy tapered anime bangs dipping gracefully right over upper eyelashes!
        ((cx + 174, hy + 14), (cx + 152, hy - 34), (cx + 130, hy - 48), (cx + 114, hy + 12)),
        ((cx + 114, hy + 12), (cx + 96, hy - 38), (cx + 82, hy - 58), (cx + 62, hy + 6)),
        ((cx + 62, hy + 6), (cx + 42, hy - 44), (cx + 30, hy - 64), (cx + 12, hy + 26)),
        ((cx + 12, hy + 26), (cx - 6, hy + 34), (cx - 20, hy + 16), (cx - 34, hy - 26)),
        ((cx - 34, hy - 26), (cx - 56, hy - 62), (cx - 72, hy - 44), (cx - 86, hy + 14)),
        ((cx - 86, hy + 14), (cx - 108, hy - 46), (cx - 128, hy - 42), (cx - 146, hy + 10)),
        ((cx - 146, hy + 10), (cx - 160, hy - 28), (cx - 168, hy - 16), (cx - 174, hy + 14)),
        # Left cheek-hugging curved lock
        ((cx - 174, hy + 14), (cx - 188, hy + 112), (cx - 168, hy + 190), (cx - 184, hy + 242)),
        ((cx - 184, hy + 242), (cx - 224, hy + 202), (cx - 252, hy + 130), (cx - 238, hy + 26)),
        ((cx - 238, hy + 26), (cx - 244, hy - 114), (cx - 146, hy - 208), (cx, hy - 210)),
    ], 12)
    p.cel(bangs, HAIR_BASE, HAIR_DARK, HAIR_LIGHT, INK, ow, (0, 26), (0, -40), 115)

    # Glossy anime hair angel-ring sheen + tiny sparkling star glints (matching Claude!)
    for sx, sy, rx, ry, ang in [
        (cx - 116, hy - 104, 46, 15, -26),
        (cx - 30, hy - 126, 44, 15, -6),
        (cx + 58, hy - 122, 46, 15, 14),
        (cx + 134, hy - 94, 34, 13, 30),
    ]:
        p.fill_poly(ellipse_poly(sx, sy, rx, ry, ang, 20), (*HAIR_HI, 220))
    for target in [(cx - 122, hy - 46), (cx - 58, hy - 34), (cx + 14, hy - 16), (cx + 82, hy - 38), (cx + 130, hy - 48)]:
        p.stroke(cubic_bezier((cx, hy - 198), ((cx + target[0]) * 0.5, hy - 138), (target[0], hy - 86), target, 10), (*HAIR_DARK, 175), max(ow * 0.45, 2.8))

    # LAYER 9: LACE BUN COVERS & MINT SILK RIBBON BOWS IN FRONT OF CROWN (Instant authentic twin-bun anime look!)
    for side in (-1, 1):
        draw_bun_accessory(p, cx + side * 168.0, hy - 112.0, side, scale=0.92, ow=max(ow - 1.2, 4.5))

    # LAYER 9.5: Foreground expressive hands (waving palm in select & tear-wiping fist in defeat — 100% crisp in front of hair!)
    if pose == "select":
        wx, wy = cx + 306, body_top - 78
        for fang, flen in [(-56, 36), (-22, 44), (10, 44), (38, 36), (-94, 28)]:
            fx = wx + math.sin(math.radians(fang)) * flen
            fy = wy - math.cos(math.radians(fang)) * flen
            p.cel(ellipse_poly((wx + fx) * 0.5, (wy + fy) * 0.5, 9.0, 17.5, fang, 14), SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, max(ow - 2.6, 3.5), (0, 4), (0, -4), 110)
        p.cel(ellipse_poly(wx, wy, 30, 28, 12, 22), SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 6), (-4, -6), 130)
    elif pose == "defeat":
        p.cel(ellipse_poly(cx + 132, body_top - 54, 30, 27, -18, 20), SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 6), (-4, -6), 130)

    # LAYER 10: Celebration / defeat comic FX
    if pose in ("victory", "defeat"):
        draw_fx(p, pose)

    return p.to_image(outer_px=4.5 if for_sprite else 3.2)


def draw_doubao_side(walk_phase: float = 0.0, idle_phase: float = 0.0, is_walk: bool = False) -> Image.Image:
    """Right-facing side profile natively rendered at 512px (6.4x supersampling for 80x80 sprites)."""
    p = Painter(SPRITE_CANVAS)
    ow = 9.5

    if is_walk:
        s = math.sin(walk_phase * math.tau)
        bob_y = -abs(s) * 20.0 + 8.0
        leg_swing = s * 36.0
        arm_swing = -s * 30.0
        sprout_sway = s * 14.0
        skirt_tilt = s * 16.0
    else:
        s = math.sin(idle_phase * math.tau)
        bob_y = s * 9.0
        leg_swing = 0.0
        arm_swing = s * 4.0
        sprout_sway = s * 8.0
        skirt_tilt = 0.0

    cx = 508.0
    hy = 370.0 + bob_y
    body_top = hy + 148.0

    # Far bun peeking behind
    p.cel(ellipse_poly(cx - 108, hy - 156, 78, 74, -12, 24), HAIR_DARK, HAIR_DEEP, HAIR_BASE, INK, ow, (0, 12), (-8, -10), 100)

    # Back leg
    bx = cx - 18.0 - leg_swing * 1.4
    by = 858.0 - max(0.0, -leg_swing) * 0.55 + bob_y * 0.45
    p.cel(ellipse_poly(bx, by - 22, 24, 42, -leg_swing * 0.6, 20), CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 6), (0, -4), 100)
    p.cel(ellipse_poly(bx + 18, by + 30, 48, 32, -leg_swing * 0.4, 22), SHOE_DARK, SHOE_DARK, SHOE_BASE, INK, ow, (0, 8), (0, -6), 100)

    # Back flowing wavy hair
    back_hair = sample_bezier_chain([
        ((cx - 94, hy - 140), (cx - 246, hy - 22), (cx - 304, hy + 148), (cx - 240, hy + 258)),
        ((cx - 240, hy + 258), (cx - 148, hy + 292), (cx - 72, hy + 236), (cx - 24, hy + 150)),
        ((cx - 24, hy + 150), (cx - 40, hy - 10), (cx - 40, hy - 120), (cx - 94, hy - 140)),
    ], 14)
    p.cel(back_hair, HAIR_BASE, HAIR_DEEP, HAIR_LIGHT, INK, ow, (0, 24), (-16, -16), 110)

    # Front leg
    fx = cx + 18.0 + leg_swing * 1.4
    fy = 858.0 - max(0.0, leg_swing) * 0.55 + bob_y * 0.45
    p.cel(ellipse_poly(fx, fy - 22, 24, 42, leg_swing * 0.6, 20), CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 6), (0, -4), 110)
    p.cel(ellipse_poly(fx + 20, fy + 30, 50, 32, leg_swing * 0.4, 22), SHOE_BASE, SHOE_DARK, SHOE_HI, INK, ow, (0, 8), (0, -6), 130)

    # Layered side dress & petticoat & apron + back waist bow
    dress_y = body_top + 10.0
    skirt_b = dress_y + 314.0
    p.cel(ellipse_poly(cx - 4 + skirt_tilt * 0.5, skirt_b - 6, 174, 34, 0, 26), CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 8), (0, -6), 130)
    dress = sample_bezier_chain([
        ((cx - 72, dress_y + 16), (cx - 146, dress_y + 138), (cx - 188 + skirt_tilt, skirt_b - 48), (cx - 178 + skirt_tilt, skirt_b - 18)),
        ((cx - 178 + skirt_tilt, skirt_b - 18), (cx - 32 + skirt_tilt, skirt_b + 16), (cx + 96 + skirt_tilt, skirt_b + 12), (cx + 168 + skirt_tilt, skirt_b - 22)),
        ((cx + 168 + skirt_tilt, skirt_b - 22), (cx + 150, dress_y + 146), (cx + 88, dress_y + 68), (cx + 68, dress_y + 14)),
        ((cx + 68, dress_y + 14), (cx, dress_y - 4), (cx - 32, dress_y - 4), (cx - 72, dress_y + 16)),
    ], 14)
    p.cel(dress, MINT_BASE, MINT_DEEP, MINT_LIGHT, INK, ow, (0, 22), (16, -14), 145)
    apron = sample_bezier_chain([
        ((cx + 42, dress_y + 114), (cx + 128 + skirt_tilt * 0.6, dress_y + 178), (cx + 148 + skirt_tilt, skirt_b - 34), (cx + 102 + skirt_tilt, skirt_b - 12)),
        ((cx + 102 + skirt_tilt, skirt_b - 12), (cx + 38 + skirt_tilt, skirt_b + 2), (cx + 18, dress_y + 190), (cx + 42, dress_y + 114)),
    ], 10)
    p.cel(apron, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, max(ow - 1.5, 5.5), (0, 12), (6, -8), 140)
    draw_bow(p, cx - 104, dress_y + 134, scale=0.68, deg=-18.0, ow=max(ow - 2.0, 5.5), gold_center=True)

    # Swinging near puffy arm
    fa_b = (cx + 6, body_top + 42)
    fa_t = rot_pt((cx + 14, body_top + 184), fa_b, arm_swing)
    p.cel(ellipse_poly((fa_b[0] + fa_t[0]) * 0.5, (fa_b[1] + fa_t[1]) * 0.5, 42, 72, arm_swing, 22), CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 10), (4, -8), 140)
    p.cel(ellipse_poly(fa_t[0] + 4, fa_t[1] + 10, 23, 21, 0, 18), SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 6), (0, -4), 120)

    # Sprout crown
    draw_sprout_crown(p, cx + 10, hy - 196.0, scale=1.06, sway=sprout_sway, ow=ow)

    # Profile face
    face = sample_bezier_chain([
        ((cx - 32, hy - 142), (cx + 126, hy - 140), (cx + 198, hy - 48), (cx + 196, hy + 28)),
        ((cx + 196, hy + 28), (cx + 214, hy + 56), (cx + 194, hy + 86), (cx + 178, hy + 112)),
        ((cx + 178, hy + 112), (cx + 148, hy + 162), (cx + 42, hy + 168), (cx - 42, hy + 150)),
        ((cx - 42, hy + 150), (cx - 128, hy + 122), (cx - 122, hy - 134), (cx - 32, hy - 142)),
    ], 14)
    p.cel(face, SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 14), (16, -20), 95, grad=False)
    draw_blush(p, cx + 126, hy + 88, rx=34, ry=18)
    draw_anime_eye(p, cx + 132, hy + 30, rx=38, ry=46, is_left=False, mode="open", ow=ow)
    p.stroke(cubic_bezier((cx + 144, hy + 110), (cx + 166, hy + 118), (cx + 182, hy + 110), (cx + 188, hy + 100), 8), INK, max(ow - 3.0, 4.5))

    # Side hair crown + wavy side curl + prominent bun with lace & bow in front!
    hair = sample_bezier_chain([
        ((cx - 8, hy - 206), (cx + 148, hy - 196), (cx + 228, hy - 86), (cx + 204, hy + 12)),
        ((cx + 204, hy + 12), (cx + 174, hy - 42), (cx + 134, hy - 50), (cx + 100, hy + 18)),
        ((cx + 100, hy + 18), (cx + 82, hy + 106), (cx + 62, hy + 182), (cx + 16, hy + 222)),
        ((cx + 16, hy + 222), (cx - 64, hy + 252), (cx - 178, hy + 226), (cx - 216, hy + 114)),
        ((cx - 216, hy + 114), (cx - 242, hy - 54), (cx - 144, hy - 208), (cx - 8, hy - 206)),
    ], 14)
    p.cel(hair, HAIR_BASE, HAIR_DARK, HAIR_LIGHT, INK, ow, (0, 24), (10, -34), 120)
    for sx, sy, rx, ry, ang in [(cx - 32, hy - 120, 56, 16, -12), (cx + 66, hy - 114, 48, 15, 22)]:
        p.fill_poly(ellipse_poly(sx, sy, rx, ry, ang, 18), (*HAIR_HI, 215))

    # Prominent near twin bun + lace cover & mint silk bow!
    p.cel(ellipse_poly(cx - 148, hy - 120, 96, 92, -16, 26), HAIR_BASE, HAIR_DARK, HAIR_HI, INK, ow, (0, 20), (-12, -20), 150)
    draw_bun_accessory(p, cx - 108, hy - 94, -1, scale=0.86, ow=max(ow - 1.5, 5.5))

    return p.to_image(outer_px=4.5)


def draw_doubao_back(walk_phase: float = 0.0, idle_phase: float = 0.0, is_walk: bool = False) -> Image.Image:
    """Back-facing (walk_up / idle_up) natively rendered at 512px (6.4x supersampling)."""
    p = Painter(SPRITE_CANVAS)
    ow = 9.5

    if is_walk:
        s = math.sin(walk_phase * math.tau)
        bob_y = -abs(s) * 20.0 + 8.0
        l_lift = max(0.0, s) * 34.0
        r_lift = max(0.0, -s) * 34.0
        l_arm = -s * 22.0
        r_arm = s * 22.0
        sprout_sway = s * 14.0
        skirt_sway = s * 15.0
        hair_sway = s * 14.0
    else:
        s = math.sin(idle_phase * math.tau)
        bob_y = s * 9.0
        l_lift = 0.0
        r_lift = 0.0
        l_arm = 0.0
        r_arm = 0.0
        sprout_sway = s * 7.5
        skirt_sway = 0.0
        hair_sway = s * 7.0

    cx = 512.0
    hy = 370.0 + bob_y
    body_top = hy + 148.0

    # Legs
    for side, lift in [(-1, l_lift), (1, r_lift)]:
        lx = cx + side * 62.0
        ly = 856.0 - lift + bob_y * 0.45
        p.cel(ellipse_poly(lx, ly - 16, 25, 38, 0, 18), CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 8), (0, -4), 110)
        p.cel(ellipse_poly(lx + side * 4, ly + 40, 44, 34, side * -6, 22), SHOE_BASE, SHOE_DARK, SHOE_HI, INK, ow, (0, 10), (0, -8), 120)

    # Swinging puffed sleeves
    for side, ang in [(-1, l_arm), (1, r_arm)]:
        ax0, ay0 = cx + side * 82.0, body_top + 30.0
        tip = rot_pt((cx + side * 176.0, body_top + 160.0), (ax0, ay0), ang)
        p.cel(ellipse_poly((ax0 + tip[0]) * 0.5, (ay0 + tip[1]) * 0.5, 42, 70, side * 18 + ang, 20), CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 12), (0, -8), 135)
        p.cel(ellipse_poly(tip[0], tip[1] + 10, 22, 20, 0, 16), SKIN_BASE, SKIN_SHADE, SKIN_HI, INK, ow, (0, 6), (0, -4), 100)

    # Back petticoat + flared mint dress + big waist bow!
    dress_y = body_top + 10.0
    skirt_w = 232.0
    skirt_b = dress_y + 318.0
    frill: list[tuple[float, float]] = [(cx - skirt_w * 0.90 + skirt_sway, skirt_b - 28)]
    for i in range(9):
        xa = (cx - skirt_w * 0.92) + (skirt_w * 1.84) * (i / 9) + skirt_sway
        xb = (cx - skirt_w * 0.92) + (skirt_w * 1.84) * ((i + 1) / 9) + skirt_sway
        frill.extend(cubic_bezier((xa, skirt_b - 6), (xa + 5, skirt_b + 30), (xb - 5, skirt_b + 30), (xb, skirt_b - 6), 6)[1:])
    frill.append((cx + skirt_w * 0.90 + skirt_sway, skirt_b - 30))
    p.cel(frill, CREAM_BASE, CREAM_SHADE, CREAM_HI, INK, ow, (0, 10), (0, -6), 135)

    dress = sample_bezier_chain([
        ((cx - 84, dress_y + 14), (cx - 118, dress_y + 114), (cx - skirt_w * 0.96 + skirt_sway, dress_y + 216), (cx - skirt_w + skirt_sway, skirt_b - 20)),
        ((cx - skirt_w + skirt_sway, skirt_b - 20), (cx - skirt_w * 0.48 + skirt_sway, skirt_b + 16), (cx + skirt_w * 0.48 + skirt_sway, skirt_b + 16), (cx + skirt_w + skirt_sway, skirt_b - 20)),
        ((cx + skirt_w + skirt_sway, skirt_b - 20), (cx + skirt_w * 0.96 + skirt_sway, dress_y + 216), (cx + 118, dress_y + 114), (cx + 84, dress_y + 14)),
        ((cx + 84, dress_y + 14), (cx + 34, dress_y - 4), (cx - 34, dress_y - 4), (cx - 84, dress_y + 14)),
    ], 14)
    p.cel(dress, MINT_BASE, MINT_DEEP, MINT_LIGHT, INK, ow, (0, 26), (0, -14), 140)
    draw_bow(p, cx + skirt_sway * 0.35, dress_y + 132, scale=1.08, deg=0.0, ow=max(ow - 1.5, 5.5), gold_center=True)

    # Twin buns + emerald sprout
    for side in (-1, 1):
        p.cel(ellipse_poly(cx + side * 208, hy - 140, 102, 96, side * 16, 26), HAIR_BASE, HAIR_DARK, HAIR_HI, INK, ow, (0, 22), (-14 * side, -22), 150)
    draw_sprout_crown(p, cx, hy - 196.0, scale=1.06, sway=sprout_sway, ow=ow)

    # Lush wavy back hair dome with flared wavy tips
    draw_wavy_back_hair(p, cx, hy, hair_sway, ow)
    for sx, sy, rx, ry, ang in [
        (cx - 104, hy - 86, 48, 16, -20),
        (cx, hy - 108, 62, 16, 0),
        (cx + 104, hy - 86, 48, 16, 20),
    ]:
        p.fill_poly(ellipse_poly(sx, sy, rx, ry, ang, 18), (*HAIR_HI, 210))
    for ox in (-112, -46, 46, 112):
        p.stroke(cubic_bezier((cx + ox * 0.25, hy - 186), (cx + ox * 0.78, hy - 56), (cx + ox * 1.08, hy + 84), (cx + ox * 0.92 + hair_sway * 0.5, hy + 216), 12), (*HAIR_DARK, 175), max(ow * 0.48, 3.0))

    # Front lace & mint silk bows on both twin buns visible from behind!
    for side in (-1, 1):
        draw_bun_accessory(p, cx + side * 168.0, hy - 110.0, side, scale=0.92, ow=max(ow - 1.5, 5.5))

    return p.to_image(outer_px=4.5)


def fit_and_save(img: Image.Image, out_path: Path, target_size: int, margin: float = 0.025) -> None:
    arr = np.array(img, dtype=np.uint8)
    ys, xs = np.where(arr[:, :, 3] > 10)
    if ys.size == 0:
        img.resize((target_size, target_size), Image.Resampling.LANCZOS).save(out_path)
        return
    crop = img.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    cw, ch = crop.size
    usable = int(round(target_size * (1.0 - margin * 2.0)))
    sc = min(usable / cw, usable / ch)
    nw, nh = max(1, int(round(cw * sc))), max(1, int(round(ch * sc)))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
    out = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    out.paste(resized, ((target_size - nw) // 2, max(0, target_size - nh - int(round(target_size * margin)))), resized)
    out.save(out_path)


def fit_sprite_fixed(img: Image.Image, out_path: Path) -> None:
    s = img.width / 1024.0
    box = (int(round(42 * s)), int(round(16 * s)), int(round(982 * s)), int(round(956 * s)))
    img.crop(box).resize((SPRITE_SIZE, SPRITE_SIZE), Image.Resampling.LANCZOS).save(out_path)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    print("Rendering Doubao v2 256x256 portraits...")
    p_select = draw_doubao_front(pose="select", for_sprite=False)
    p_victory = draw_doubao_front(pose="victory", for_sprite=False)
    p_landing = draw_doubao_front(pose="landing", for_sprite=False)
    p_defeat = draw_doubao_front(pose="defeat", for_sprite=False)

    fit_and_save(p_select, OUT_DIR / "portrait_select.png", PORTRAIT_SIZE)
    fit_and_save(p_select, OUT_DIR / "portrait_title_01.png", PORTRAIT_SIZE)
    fit_and_save(p_victory, OUT_DIR / "portrait_victory.png", PORTRAIT_SIZE)
    fit_and_save(p_victory, OUT_DIR / "portrait_title_02.png", PORTRAIT_SIZE)
    fit_and_save(p_landing, OUT_DIR / "portrait_title_03.png", PORTRAIT_SIZE)
    fit_and_save(p_defeat, OUT_DIR / "portrait_defeat.png", PORTRAIT_SIZE)

    print("Rendering Doubao v2 80x80 6-frame idle + 12-frame walk animations (3 directions)...")
    fit_sprite_fixed(draw_doubao_front(pose="idle", idle_phase=0.0, for_sprite=True), OUT_DIR / "idle_down.png")
    fit_sprite_fixed(draw_doubao_side(idle_phase=0.0, is_walk=False), OUT_DIR / "idle_side.png")
    fit_sprite_fixed(draw_doubao_back(idle_phase=0.0, is_walk=False), OUT_DIR / "idle_up.png")

    for i in range(6):
        ph = i / 6.0
        fit_sprite_fixed(draw_doubao_front(pose="idle", idle_phase=ph, for_sprite=True), OUT_DIR / f"idle_down_{i+1:02d}.png")
        fit_sprite_fixed(draw_doubao_side(idle_phase=ph, is_walk=False), OUT_DIR / f"idle_side_{i+1:02d}.png")
        fit_sprite_fixed(draw_doubao_back(idle_phase=ph, is_walk=False), OUT_DIR / f"idle_up_{i+1:02d}.png")

    for i in range(12):
        ph = i / 12.0
        fit_sprite_fixed(draw_doubao_front(pose="walk", walk_phase=ph, for_sprite=True), OUT_DIR / f"walk_down_{i+1:02d}.png")
        fit_sprite_fixed(draw_doubao_side(walk_phase=ph, is_walk=True), OUT_DIR / f"walk_side_{i+1:02d}.png")
        fit_sprite_fixed(draw_doubao_back(walk_phase=ph, is_walk=True), OUT_DIR / f"walk_up_{i+1:02d}.png")

    # Save side-by-side review sheet comparing all 5 characters!
    sheet = Image.new("RGBA", (1280, 620), (248, 245, 236, 255))
    chars_dir = OUT_DIR.parent
    for idx, cid in enumerate(["gpt", "claude", "grok", "deepseek", "doubao"]):
        im = Image.open(chars_dir / cid / "portrait_select.png").resize((220, 220), Image.Resampling.LANCZOS)
        sheet.alpha_composite(im, (28 + idx * 246, 24))
    for idx, fn in enumerate(["portrait_victory.png", "portrait_title_03.png", "portrait_defeat.png"]):
        im = Image.open(OUT_DIR / fn).resize((220, 220), Image.Resampling.LANCZOS)
        sheet.alpha_composite(im, (28 + idx * 246, 278))
    for idx, fn in enumerate(["walk_down_03.png", "walk_side_03.png", "walk_up_03.png"]):
        im = Image.open(OUT_DIR / fn).resize((140, 140), Image.Resampling.NEAREST)
        sheet.alpha_composite(im, (790 + idx * 156, 320))
    preview_out = Path(r"C:\Users\俞波\.gemini\antigravity\brain\47cdf024-e950-41fa-ba94-2072f9a47f15\scratch\doubao_art_review_v2.png")
    sheet.save(preview_out)
    print(f"Done! Saved {len(list(OUT_DIR.glob('*.png')))} PNGs and review sheet {preview_out}")


if __name__ == "__main__":
    main()
