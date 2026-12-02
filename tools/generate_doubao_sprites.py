from __future__ import annotations

import math
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "art" / "characters" / "doubao"
USER_REF = Path(r"C:\Users\俞波\.gemini\antigravity\brain\47cdf024-e950-41fa-ba94-2072f9a47f15\.user_uploaded\media_1796180758168_743f8dff.jpg")
PORTRAIT_CANVAS = 1024
SPRITE_CANVAS = 512
PORTRAIT_SIZE = 256
SPRITE_SIZE = 80

# Exact palette sampled & harmonized from user reference image (media_1796180758168_743f8dff.jpg)
INK = (54, 34, 24, 255)             # Warm espresso-brown storybook outline
INK_SOFT = (118, 76, 44, 255)       # Soft inner contour

# Iconic sunny Nailong-yellow skin & body
YEL_DEEP = (206, 134, 18)
YEL_SHADE = (234, 170, 26)
YEL_BASE = (254, 210, 56)
YEL_LIGHT = (255, 232, 114)
YEL_HI = (255, 248, 182)

# Plump cream-ivory oval belly patch
BELLY_SHADE = (224, 206, 174)
BELLY_BASE = (246, 234, 208)
BELLY_HI = (255, 250, 238)

# Glossy dark chocolate asymmetrical side-part bob hair
HAIR_DEEP = (46, 29, 18)
HAIR_DARK = (68, 44, 28)
HAIR_BASE = (92, 62, 40)
HAIR_LIGHT = (126, 88, 58)
HAIR_HI = (176, 138, 102)

# Smooth dark-brown gradient dipped hands & feet
PAW_DARK = (74, 52, 36)
PAW_MID = (128, 92, 54)

# Expressive dark espresso eyes, warm coral blush & peach lips
EYE_DARK = (38, 22, 16)
EYE_IRIS = (74, 42, 28)
EYE_GLOW = (132, 82, 52)
BLUSH = (246, 142, 92)
LIP_BASE = (244, 152, 52)
LIP_SHADE = (206, 104, 34)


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
    """Fast ROI-accelerated 1024-space volumetric cel-painter."""

    def __init__(self, size: int) -> None:
        self.size = size
        self.s = size / 1024.0
        self.buf = np.zeros((size, size, 4), dtype=np.uint8)

    def _ipts(self, pts: list[tuple[float, float]]) -> np.ndarray:
        s = self.s
        return np.array([[int(round(x * s)), int(round(y * s))] for x, y in pts], dtype=np.int32)

    def _w(self, w: float) -> int:
        return max(1, int(round(w * self.s)))

    def _bbox(self, ip: np.ndarray, pad: int) -> tuple[int, int, int, int] | None:
        x0 = max(0, int(ip[:, 0].min()) - pad)
        y0 = max(0, int(ip[:, 1].min()) - pad)
        x1 = min(self.size, int(ip[:, 0].max()) + pad + 1)
        y1 = min(self.size, int(ip[:, 1].max()) + pad + 1)
        if x1 <= x0 or y1 <= y0:
            return None
        return (x0, y0, x1, y1)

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

    def fill_poly(
        self,
        pts: list[tuple[float, float]],
        fill: tuple[int, int, int, int],
        outline: tuple[int, int, int, int] | None = None,
        ow: float = 0.0,
    ) -> None:
        ip = self._ipts(pts)
        bb = self._bbox(ip, self._w(ow) + 4)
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

    def soft_shaded(
        self,
        pts: list[tuple[float, float]],
        base: tuple[int, int, int],
        shade: tuple[int, int, int],
        hi: tuple[int, int, int] | None = None,
        outline: tuple[int, int, int, int] | None = INK,
        ow: float = 6.5,
        light_pos: tuple[float, float] = (0.45, 0.28),
        hi_strength: float = 0.45,
        rim_strength: float = 0.55,
        grad_end_col: tuple[int, int, int] | None = None,
        grad_end_pt: tuple[float, float] | None = None,
        grad_radius: float = 90.0,
    ) -> None:
        """Draws a plush 3D-toy-like volumetric shaded shape with optional dipped gradient (for brown hands/feet!)."""
        ip = self._ipts(pts)
        pad = self._w(ow) + 6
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
        bw = max(mx1 - mx0, 1)
        bh = max(my1 - my0, 1)

        # Normalized 2D radial lighting inside bbox (gives plush vinyl 3D roundness matching the reference!)
        gy, gx = np.mgrid[0:lh, 0:lw].astype(np.float32)
        nx = (gx - (mx0 + bw * light_pos[0])) / (bw * 0.62)
        ny = (gy - (my0 + bh * light_pos[1])) / (bh * 0.62)
        dist = np.sqrt(nx * nx + ny * ny)

        shade_t = np.clip((dist - 0.52) / 0.78, 0.0, 1.0) ** 1.35 * rim_strength
        b_c = np.array(base, dtype=np.float32)
        sh_c = np.array(shade, dtype=np.float32)
        rgb = b_c[None, None, :] * (1.0 - shade_t[:, :, None]) + sh_c[None, None, :] * shade_t[:, :, None]

        if hi is not None and hi_strength > 0.0:
            hi_t = np.clip(1.0 - dist / 0.78, 0.0, 1.0) ** 2.2 * hi_strength
            hi_c = np.array(hi, dtype=np.float32)
            rgb = rgb * (1.0 - hi_t[:, :, None]) + hi_c[None, None, :] * hi_t[:, :, None]

        # Optional smooth brown-dipped gradient at extremity (for hands & feet matching reference!)
        if grad_end_col is not None and grad_end_pt is not None:
            px = grad_end_pt[0] * self.s - x0
            py = grad_end_pt[1] * self.s - y0
            rad_px = max(grad_radius * self.s, 4.0)
            pd = np.sqrt((gx - px) ** 2 + (gy - py) ** 2)
            pt = np.clip(1.0 - pd / rad_px, 0.0, 1.0) ** 1.25
            gc = np.array(grad_end_col, dtype=np.float32)
            rgb = rgb * (1.0 - pt[:, :, None]) + gc[None, None, :] * pt[:, :, None]

        layer = np.zeros((lh, lw, 4), dtype=np.uint8)
        layer[:, :, :3] = np.clip(rgb, 0, 255).astype(np.uint8)
        layer[:, :, 3] = mask
        self.composite(layer, x0, y0)
        if outline is not None and ow > 0:
            self.stroke(pts, outline, width=ow, closed=True)

    def blur_ellipse(self, cx: float, cy: float, rx: float, ry: float, color: tuple[int, int, int, int], ksize: int = 27) -> None:
        rad = max(int(max(rx, ry) * self.s) + int(ksize * self.s) + 4, 8)
        icx, icy = int(cx * self.s), int(cy * self.s)
        x0, y0 = max(0, icx - rad), max(0, icy - rad)
        x1, y1 = min(self.size, icx + rad), min(self.size, icy + rad)
        if x1 <= x0 or y1 <= y0:
            return
        layer = np.zeros((y1 - y0, x1 - x0, 4), dtype=np.uint8)
        cv2.ellipse(layer, (icx - x0, icy - y0), (max(int(rx * self.s), 2), max(int(ry * self.s), 2)), 0, 0, 360, color, -1, lineType=cv2.LINE_AA)
        k = max(3, int(round(ksize * self.s)) | 1)
        layer = cv2.GaussianBlur(layer, (k, k), k * 0.32)
        self.composite(layer, x0, y0)

    def to_image(self, outer_px: float = 3.2) -> Image.Image:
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


def draw_doubao_eye(
    p: Painter,
    cx: float,
    cy: float,
    rx: float = 52.0,
    ry: float = 46.0,
    is_left: bool = True,
    mode: str = "open",
    ow: float = 7.0,
) -> None:
    """Signature glossy dark-espresso eyes with crisp winged lashes matching the reference photo!"""
    side = -1 if is_left else 1
    if mode == "laugh":
        arc = cubic_bezier(
            (cx - rx * 0.90, cy + ry * 0.14),
            (cx - rx * 0.42, cy - ry * 0.56),
            (cx + rx * 0.42, cy - ry * 0.56),
            (cx + rx * 0.90, cy + ry * 0.14),
            16,
        )
        p.stroke(arc, INK, ow + 6.0)
        p.stroke([arc[-1] if not is_left else arc[0], (cx + side * rx * 1.12, cy - ry * 0.08)], INK, ow + 1.0)
        return

    if mode == "soft_closed":
        arc = cubic_bezier(
            (cx - rx * 0.92, cy - ry * 0.06),
            (cx - rx * 0.40, cy + ry * 0.34),
            (cx + rx * 0.40, cy + ry * 0.34),
            (cx + rx * 0.92, cy - ry * 0.06),
            16,
        )
        p.stroke(arc, INK, ow + 5.0)
        p.stroke([arc[-1] if not is_left else arc[0], (cx + side * rx * 1.12, cy - ry * 0.22)], INK, ow)
        return

    s = p.s
    rad = int(max(rx, ry) * s * 1.45) + 6
    icx, icy = int(cx * s), int(cy * s)
    x0, y0 = max(0, icx - rad), max(0, icy - rad)
    x1, y1 = min(p.size, icx + rad), min(p.size, icy + rad)
    lh, lw = y1 - y0, x1 - x0
    lcx, lcy = icx - x0, icy - y0
    irx, iry = max(int(rx * s), 3), max(int(ry * s), 3)

    layer = np.zeros((lh, lw, 4), dtype=np.uint8)
    # Bright crisp sclera with gentle warm top lid shadow
    cv2.ellipse(layer, (lcx, lcy), (int(irx * 1.04), int(iry * 0.92)), 0, 0, 360, (255, 253, 250, 255), -1, lineType=cv2.LINE_AA)
    cv2.ellipse(layer, (lcx, lcy - int(iry * 0.38)), (int(irx * 1.02), int(iry * 0.52)), 0, 0, 360, (236, 224, 214, 255), -1, lineType=cv2.LINE_AA)
    sclera = np.zeros((lh, lw), dtype=np.uint8)
    cv2.ellipse(sclera, (lcx, lcy), (int(irx * 1.04), int(iry * 0.91)), 0, 0, 360, 255, -1, lineType=cv2.LINE_AA)

    # Big glossy dark espresso-brown round iris (matching the iconic reference eyes!)
    erx, ery = max(int(irx * 0.74), 2), max(int(iry * 0.86), 2)
    ecy = lcy + int(iry * 0.04)
    cv2.ellipse(layer, (lcx, ecy), (erx, ery), 0, 0, 360, (*EYE_DARK, 255), -1, lineType=cv2.LINE_AA)
    cv2.ellipse(layer, (lcx, ecy + int(ery * 0.06)), (int(erx * 0.84), int(ery * 0.84)), 0, 0, 360, (*EYE_IRIS, 255), -1, lineType=cv2.LINE_AA)
    cv2.ellipse(layer, (lcx, ecy + int(ery * 0.38)), (int(erx * 0.64), int(ery * 0.38)), 0, 0, 360, (*EYE_GLOW, 225), -1, lineType=cv2.LINE_AA)
    cv2.ellipse(layer, (lcx, ecy), (int(erx * 0.52), int(ery * 0.54)), 0, 0, 360, (24, 14, 10, 255), -1, lineType=cv2.LINE_AA)

    # Iconic crisp white specular highlights (large top-left & small bottom-right!)
    cv2.circle(layer, (lcx - int(erx * 0.34), ecy - int(ery * 0.32)), max(int(erx * 0.28), 2), (255, 255, 255, 255), -1, lineType=cv2.LINE_AA)
    cv2.circle(layer, (lcx + int(erx * 0.34), ecy + int(ery * 0.34)), max(int(erx * 0.13), 1), (255, 255, 255, 235), -1, lineType=cv2.LINE_AA)

    if mode == "teary":
        cv2.ellipse(layer, (lcx, lcy + int(iry * 0.66)), (int(irx * 0.90), int(iry * 0.38)), 0, 0, 360, (186, 236, 255, 225), -1, lineType=cv2.LINE_AA)
        cv2.circle(layer, (lcx + int(side * irx * 0.36), lcy + int(iry * 0.60)), max(int(irx * 0.17), 2), (255, 255, 255, 240), -1, lineType=cv2.LINE_AA)

    layer[:, :, 3] = np.minimum(layer[:, :, 3], sclera)
    p.composite(layer, x0, y0)

    # Thick arched dark upper lash with crisp upturned outer eyeliner wing (exact reference match!)
    upper = sample_bezier_chain([
        ((cx - rx * 1.08, cy - ry * 0.10), (cx - rx * 0.60, cy - ry * 1.12), (cx + rx * 0.60, cy - ry * 1.12), (cx + rx * 1.08, cy - ry * 0.10)),
        ((cx + rx * 1.08, cy - ry * 0.10), (cx + rx * 0.56, cy - ry * 0.64), (cx - rx * 0.56, cy - ry * 0.64), (cx - rx * 1.08, cy - ry * 0.10)),
    ], 14)
    p.fill_poly(upper, INK)
    wing = [
        (cx + side * rx * 0.90, cy - ry * 0.24),
        (cx + side * rx * 1.32, cy - ry * 0.44),
        (cx + side * rx * 1.04, cy - ry * 0.02),
    ]
    p.fill_poly(wing, INK)
    # Soft warm lower lid curve
    lower = cubic_bezier((cx - rx * 0.56, cy + ry * 0.92), (cx - rx * 0.16, cy + ry * 1.02), (cx + rx * 0.16, cy + ry * 1.02), (cx + rx * 0.56, cy + ry * 0.92), 10)
    p.stroke(lower, (*INK_SOFT[:3], 180), max(ow * 0.42, 2.5))


def draw_fx(p: Painter, mode: str) -> None:
    if mode == "victory":
        stars = [
            (156, 206, 26, YEL_LIGHT), (118, 344, 18, (255, 194, 72)), (152, 620, 22, (255, 194, 72)), (120, 740, 16, YEL_LIGHT),
            (868, 204, 26, (255, 194, 72)), (906, 338, 18, YEL_LIGHT), (874, 608, 22, YEL_LIGHT), (904, 730, 16, (255, 194, 72)),
        ]
        for sx, sy, r, col in stars:
            pts = [
                (sx, sy - r), (sx + r * 0.28, sy - r * 0.28),
                (sx + r, sy), (sx + r * 0.28, sy + r * 0.28),
                (sx, sy + r), (sx - r * 0.28, sy + r * 0.28),
                (sx - r, sy), (sx - r * 0.28, sy - r * 0.28),
            ]
            p.fill_poly(pts, (*col, 255), (*YEL_DEEP, 220), 3.5)
        for side in (-1, 1):
            cx = 512 + side * 392
            cy = 446
            p.stroke(cubic_bezier((cx, cy - 48), (cx + side * 24, cy - 12), (cx + side * 24, cy + 16), (cx, cy + 46), 12), (*YEL_SHADE, 235), 7.5)
            p.stroke(cubic_bezier((cx + side * 22, cy - 32), (cx + side * 40, cy - 4), (cx + side * 40, cy + 12), (cx + side * 22, cy + 32), 12), (*BLUSH, 235), 6.5)
    elif mode == "defeat":
        drop = sample_bezier_chain([
            ((368, 232), (388, 270), (398, 298), (368, 308)),
            ((368, 308), (338, 298), (348, 270), (368, 232)),
        ], 12)
        p.soft_shaded(drop, (148, 224, 255), (84, 174, 228), (244, 252, 255), INK, 5.5)
        sp_pts: list[tuple[float, float]] = []
        for i in range(44):
            t = i / 43.0
            ang = t * math.tau * 2.15 + 0.4
            rad = 6.0 + t * 48.0
            sp_pts.append((854 + math.cos(ang) * rad, 196 + math.sin(ang) * rad))
        p.stroke(sp_pts, (124, 146, 176, 235), 9.0)
        puff = sample_bezier_chain([
            ((848, 496), (876, 466), (928, 474), (926, 506)),
            ((926, 506), (940, 538), (896, 558), (866, 538)),
            ((866, 538), (838, 540), (830, 508), (848, 496)),
        ], 12)
        p.soft_shaded(puff, (248, 246, 252), (222, 218, 232), (255, 255, 255), (156, 142, 162, 230), 5.5)


def draw_doubao_front(
    pose: str = "select",
    walk_phase: float = 0.0,
    idle_phase: float = 0.0,
    for_sprite: bool = False,
) -> Image.Image:
    """
    Renders the exact iconic yellow-body side-part bob Doubao (黄豆包) from the user's reference image!
    """
    p = Painter(SPRITE_CANVAS if for_sprite else PORTRAIT_CANVAS)
    ow = 9.0 if for_sprite else 6.8

    bob_y = 0.0
    l_leg_y = 0.0
    r_leg_y = 0.0
    l_arm_ang = 0.0
    r_arm_ang = 0.0
    hair_sway = 0.0

    if pose == "idle":
        s = math.sin(idle_phase * math.tau)
        bob_y = s * 9.0
        hair_sway = s * 5.0
    elif pose == "walk":
        s = math.sin(walk_phase * math.tau)
        bob_y = -abs(s) * 20.0 + 8.0
        l_leg_y = max(0.0, s) * 34.0
        r_leg_y = max(0.0, -s) * 34.0
        l_arm_ang = -s * 26.0
        r_arm_ang = s * 26.0
        hair_sway = s * 10.0
    elif pose == "landing":
        bob_y = 20.0
    elif pose == "victory":
        bob_y = -14.0
    elif pose == "defeat":
        bob_y = 48.0

    cx = 512.0
    hy = 312.0 + bob_y
    body_top = hy + 196.0

    # LAYER 1: Dark-brown bob back silhouette behind neck/shoulders (clean straight bob hem!)
    bob_back = sample_bezier_chain([
        ((cx - 216, hy - 110), (cx - 256, hy + 14), (cx - 252 + hair_sway, hy + 116), (cx - 238 + hair_sway, hy + 174)),
        ((cx - 238 + hair_sway, hy + 174), (cx - 110, hy + 188), (cx + 110, hy + 182), (cx + 196 + hair_sway, hy + 168)),
        ((cx + 196 + hair_sway, hy + 168), (cx + 216, hy + 98), (cx + 220, hy - 22), (cx + 190, hy - 122)),
        ((cx + 190, hy - 122), (cx + 96, hy - 266), (cx - 118, hy - 266), (cx - 216, hy - 110)),
    ], 16)
    p.soft_shaded(bob_back, HAIR_DARK, HAIR_DEEP, HAIR_BASE, INK, ow, (0.45, 0.22), 0.25, 0.55)

    # LAYER 2: Plump sunny-yellow legs with brown-dipped little feet (drawn before torso when standing/walking)
    if pose != "defeat":
        for side, lift in [(-1, l_leg_y), (1, r_leg_y)]:
            lx = cx + side * 74.0
            ly = 864.0 - lift + bob_y * 0.45
            leg = sample_bezier_chain([
                ((lx - 44, ly - 134), (lx + 44, ly - 134), (lx + 46, ly + 8), (lx + 44, ly + 46)),
                ((lx + 44, ly + 46), (lx + 38, ly + 78), (lx - 34, ly + 78), (lx - 42, ly + 46)),
                ((lx - 42, ly + 46), (lx - 46, ly + 8), (lx - 44, ly - 92), (lx - 44, ly - 134)),
            ], 12)
            p.soft_shaded(
                leg, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow,
                light_pos=(0.45, 0.25), hi_strength=0.35, rim_strength=0.52,
                grad_end_col=PAW_DARK, grad_end_pt=(lx, ly + 76), grad_radius=62.0,
            )

    # LAYER 3: Distinct Slender Yellow Neck + Iconic Pear-Shaped Yellow Torso + Big Cream Oval Belly!
    neck = sample_bezier_chain([
        ((cx - 44, body_top - 48), (cx + 44, body_top - 48), (cx + 50, body_top + 16), (cx + 68, body_top + 42)),
        ((cx + 68, body_top + 42), (cx, body_top + 64), (cx - 68, body_top + 42), (cx - 50, body_top + 16)),
        ((cx - 50, body_top + 16), (cx - 46, body_top - 12), (cx - 44, body_top - 32), (cx - 44, body_top - 48)),
    ], 10)
    p.soft_shaded(neck, YEL_BASE, YEL_DEEP, YEL_LIGHT, INK, ow, (0.48, 0.72), 0.20, 0.65)

    torso_b = body_top + (308.0 if pose == "defeat" else 334.0)
    torso = sample_bezier_chain([
        ((cx - 88, body_top + 26), (cx - 146, body_top + 96), (cx - 188, body_top + 206), (cx - 166, torso_b - 52)),
        ((cx - 166, torso_b - 52), (cx - 142, torso_b + 14), (cx - 64, torso_b + 20), (cx, torso_b + 12)),
        ((cx, torso_b + 12), (cx + 64, torso_b + 20), (cx + 142, torso_b + 14), (cx + 166, torso_b - 52)),
        ((cx + 166, torso_b - 52), (cx + 188, body_top + 206), (cx + 146, body_top + 96), (cx + 88, body_top + 26)),
        ((cx + 88, body_top + 26), (cx + 42, body_top + 8), (cx - 42, body_top + 8), (cx - 88, body_top + 26)),
    ], 16)
    p.soft_shaded(torso, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.48, 0.28), 0.44, 0.54)

    # Iconic Big Soft Cream-Ivory Oval Belly Patch (positioned nicely on upper/mid tummy!)
    belly_y = body_top + 174.0
    belly = sample_bezier_chain([
        ((cx, belly_y - 98), (cx + 98, belly_y - 98), (cx + 144, belly_y - 10), (cx + 132, belly_y + 48)),
        ((cx + 132, belly_y + 48), (cx + 122, belly_y + 98), (cx + 56, belly_y + 110), (cx, belly_y + 110)),
        ((cx, belly_y + 110), (cx - 56, belly_y + 110), (cx - 122, belly_y + 98), (cx - 132, belly_y + 48)),
        ((cx - 132, belly_y + 48), (cx - 144, belly_y - 10), (cx - 98, belly_y - 98), (cx, belly_y - 98)),
    ], 14)
    p.soft_shaded(belly, BELLY_BASE, BELLY_SHADE, BELLY_HI, (*YEL_SHADE, 145), max(ow * 0.40, 2.5), (0.48, 0.30), 0.54, 0.46)

    # LAYER 4: Iconic Arms with Smooth Chocolate-Brown Dipped Hands!
    if pose in ("select", "landing"):
        # SIGNATURE SASSY HANDS-IN-POCKETS POSE (sharp cute elbows out < >, hands tucked neatly into hips!)
        for side in (-1, 1):
            sh_x, sh_y = cx + side * 88.0, body_top + 42.0
            el_x, el_y = cx + side * 268.0, body_top + 162.0
            hd_x, hd_y = cx + side * 158.0, body_top + 272.0
            arm = sample_bezier_chain([
                ((sh_x, sh_y - 14), (sh_x + side * 98, sh_y + 16), (el_x + side * 26, el_y - 42), (el_x + side * 12, el_y + 18)),
                ((el_x + side * 12, el_y + 18), (el_x - side * 8, el_y + 70), (hd_x + side * 46, hd_y + 38), (hd_x + side * 4, hd_y + 24)),
                ((hd_x + side * 4, hd_y + 24), (hd_x - side * 22, hd_y + 4), (hd_x - side * 14, hd_y - 32), (hd_x + side * 16, hd_y - 32)),
                ((hd_x + side * 16, hd_y - 32), (el_x - side * 56, el_y + 20), (el_x - side * 56, el_y - 8), (sh_x + side * 12, sh_y + 44)),
                ((sh_x + side * 12, sh_y + 44), (sh_x - side * 10, sh_y + 16), (sh_x - side * 8, sh_y - 6), (sh_x, sh_y - 14)),
            ], 14)
            p.soft_shaded(
                arm, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow,
                light_pos=(0.45, 0.25), hi_strength=0.38, rim_strength=0.52,
                grad_end_col=PAW_DARK, grad_end_pt=(hd_x + side * 4, hd_y + 6), grad_radius=78.0,
            )
            pk = cubic_bezier((hd_x - side * 24, hd_y - 30), (hd_x - side * 12, hd_y + 2), (hd_x - side * 4, hd_y + 22), (hd_x + side * 6, hd_y + 32), 10)
            p.stroke(pk, (*YEL_DEEP, 210), max(ow * 0.55, 3.2))
    elif pose == "victory":
        # Joyful cheering raised yellow arms with chocolate-brown dipped hands!
        for side in (-1, 1):
            sh_x, sh_y = cx + side * 96.0, body_top + 60.0
            hd_x, hd_y = cx + side * 270.0, body_top - 42.0
            arm = sample_bezier_chain([
                ((sh_x, sh_y - 18), (sh_x + side * 88, sh_y - 54), (hd_x - side * 20, hd_y - 38), (hd_x + side * 12, hd_y - 14)),
                ((hd_x + side * 12, hd_y - 14), (hd_x + side * 32, hd_y + 18), (hd_x + side * 4, hd_y + 52), (hd_x - side * 26, hd_y + 40)),
                ((hd_x - side * 26, hd_y + 40), (sh_x + side * 74, sh_y + 64), (sh_x + side * 16, sh_y + 68), (sh_x, sh_y + 34)),
                ((sh_x, sh_y + 34), (sh_x - side * 8, sh_y + 8), (sh_x - side * 8, sh_y - 8), (sh_x, sh_y - 18)),
            ], 14)
            p.soft_shaded(
                arm, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow,
                light_pos=(0.5, 0.3), hi_strength=0.40, rim_strength=0.52,
                grad_end_col=PAW_DARK, grad_end_pt=(hd_x + side * 4, hd_y + 6), grad_radius=76.0,
            )
    elif pose == "defeat":
        # Left arm resting down sadly, right arm raised wiping her cheek; sitting brown-dipped feet in front!
        l_arm = sample_bezier_chain([
            ((cx - 98, body_top + 56), (cx - 196, body_top + 116), (cx - 198, body_top + 220), (cx - 150, body_top + 242)),
            ((cx - 150, body_top + 242), (cx - 110, body_top + 240), (cx - 116, body_top + 178), (cx - 92, body_top + 116)),
            ((cx - 92, body_top + 116), (cx - 94, body_top + 82), (cx - 96, body_top + 66), (cx - 98, body_top + 56)),
        ], 12)
        p.soft_shaded(l_arm, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.45, 0.3), 0.35, 0.52, PAW_DARK, (cx - 148, body_top + 236), 68.0)

        r_arm = sample_bezier_chain([
            ((cx + 98, body_top + 56), (cx + 214, body_top + 82), (cx + 224, body_top + 4), (cx + 158, body_top - 36)),
            ((cx + 158, body_top - 36), (cx + 124, body_top - 10), (cx + 162, body_top + 78), (cx + 92, body_top + 108)),
            ((cx + 92, body_top + 108), (cx + 94, body_top + 80), (cx + 96, body_top + 66), (cx + 98, body_top + 56)),
        ], 12)
        p.soft_shaded(r_arm, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.45, 0.3), 0.35, 0.52, PAW_DARK, (cx + 148, body_top - 36), 66.0)

        # Outstretched plump yellow sitting legs with brown-dipped feet in front!
        for fx, fy, ang in [(cx + 26, 868, -22), (cx + 174, 858, -14)]:
            foot = ellipse_poly(fx, fy, 64, 48, ang, 24)
            p.soft_shaded(foot, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.4, 0.3), 0.35, 0.52, PAW_DARK, (fx + 14, fy + 8), 64.0)
    else:
        # 'idle' | 'walk': cute yellow arms with brown-dipped hands swinging cleanly at sides!
        for side, ang in [(-1, l_arm_ang), (1, r_arm_ang)]:
            ax0, ay0 = cx + side * 102.0, body_top + 58.0
            tip = rot_pt((cx + side * 196.0, body_top + 214.0), (ax0, ay0), ang)
            mid_o = rot_pt((cx + side * 204.0, body_top + 124.0), (ax0, ay0), ang)
            mid_i = rot_pt((cx + side * 136.0, body_top + 162.0), (ax0, ay0), ang)
            arm = sample_bezier_chain([
                ((ax0, ay0 - 10), mid_o, (tip[0] + side * 18, tip[1] - 12), (tip[0], tip[1] + 20)),
                ((tip[0], tip[1] + 20), (tip[0] - side * 26, tip[1] + 18), mid_i, (ax0, ay0 + 44)),
                ((ax0, ay0 + 44), (ax0 - side * 6, ay0 + 18), (ax0 - side * 6, ay0 + 2), (ax0, ay0 - 10)),
            ], 12)
            p.soft_shaded(
                arm, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow,
                light_pos=(0.45, 0.28), hi_strength=0.35, rim_strength=0.52,
                grad_end_col=PAW_DARK, grad_end_pt=tip, grad_radius=72.0,
            )

    # LAYER 5: Iconic Prominent Round Right Yellow Ear + Plush Round Sunny-Yellow Face!
    r_ear = ellipse_poly(cx + 206.0, hy + 52.0, 52.0, 48.0, 10.0, 26)
    p.soft_shaded(r_ear, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.55, 0.35), 0.46, 0.50)

    face = sample_bezier_chain([
        ((cx + 8, hy - 154), (cx + 148, hy - 148), (cx + 210, hy - 36), (cx + 194, hy + 62)),
        ((cx + 194, hy + 62), (cx + 174, hy + 144), (cx + 76, hy + 174), (cx, hy + 174)),
        ((cx, hy + 174), (cx - 76, hy + 174), (cx - 174, hy + 144), (cx - 194, hy + 62)),
        ((cx - 194, hy + 62), (cx - 210, hy - 36), (cx - 140, hy - 148), (cx + 8, hy - 154)),
    ], 18)
    p.soft_shaded(face, YEL_BASE, YEL_SHADE, YEL_HI, INK, ow, (0.48, 0.28), 0.56, 0.56)

    p.blur_ellipse(cx - 112, hy + 80, 52, 32, (*BLUSH, 150 if pose in ("victory", "defeat") else 118), ksize=35)
    p.blur_ellipse(cx + 112, hy + 80, 52, 32, (*BLUSH, 150 if pose in ("victory", "defeat") else 118), ksize=35)

    # LAYER 6: Expressive Dark Espresso Eyes, Neat Arched Brows & Warm Peach Smile!
    eye_mode = "open"
    if pose == "victory":
        eye_mode = "laugh"
    elif pose == "landing":
        eye_mode = "soft_closed"
    elif pose == "defeat":
        eye_mode = "teary"

    draw_doubao_eye(p, cx - 88, hy + 24, rx=50, ry=46, is_left=True, mode=eye_mode, ow=ow)
    draw_doubao_eye(p, cx + 88, hy + 24, rx=50, ry=46, is_left=False, mode=eye_mode, ow=ow)

    for side in (-1, 1):
        if pose == "defeat":
            brow = cubic_bezier((cx + side * 44, hy - 56), (cx + side * 78, hy - 42), (cx + side * 112, hy - 30), (cx + side * 136, hy - 24), 10)
        else:
            brow = cubic_bezier((cx + side * 44, hy - 48), (cx + side * 78, hy - 62), (cx + side * 114, hy - 58), (cx + side * 142, hy - 40), 10)
        p.stroke(brow, (*HAIR_DEEP, 245), max(ow * 1.45, 9.5))

    my = hy + 108.0
    if pose == "select":
        lip = sample_bezier_chain([
            ((cx - 42, my - 2), (cx - 14, my - 10), (cx + 14, my - 10), (cx + 42, my - 2)),
            ((cx + 42, my - 2), (cx + 22, my + 24), (cx - 22, my + 24), (cx - 42, my - 2)),
        ], 10)
        p.soft_shaded(lip, LIP_BASE, LIP_SHADE, YEL_LIGHT, (*LIP_SHADE, 200), max(ow * 0.35, 2.2), (0.5, 0.3), 0.3, 0.5)
        p.stroke(cubic_bezier((cx - 38, my), (cx - 12, my + 8), (cx + 12, my + 8), (cx + 38, my), 10), (*LIP_SHADE, 225), max(ow * 0.42, 2.8))
    elif pose in ("victory", "landing"):
        mouth = sample_bezier_chain([
            ((cx - 34, my - 4), (cx - 10, my - 8), (cx + 10, my - 8), (cx + 34, my - 4)),
            ((cx + 34, my - 4), (cx + 28, my + 32), (cx - 28, my + 32), (cx - 34, my - 4)),
        ], 10)
        p.soft_shaded(mouth, (238, 120, 108), (186, 72, 68), (254, 174, 160), INK, max(ow - 2.8, 3.2), (0.5, 0.7), 0.35, 0.5)
    elif pose == "defeat":
        p.stroke(cubic_bezier((cx - 24, my + 14), (cx - 8, my - 4), (cx + 8, my - 4), (cx + 24, my + 14), 10), INK, max(ow - 1.5, 4.2))
    else:
        p.stroke(cubic_bezier((cx - 26, my - 2), (cx - 10, my + 14), (cx + 10, my + 14), (cx + 26, my - 2), 10), (*LIP_SHADE, 240), max(ow * 0.65, 4.2))

    # LAYER 7: ICONIC VOLUMINOUS ASYMMETRICAL SIDE-PARTED DARK-CHOCOLATE BOB HAIR (teardrop inverted-V forehead!)
    # 7a) Right tucked hair sweep (curls neatly over upper-right temple & tucks right behind the round yellow ear!)
    hair_right = sample_bezier_chain([
        ((cx + 56, hy - 256), (cx + 168, hy - 236), (cx + 236, hy - 124), (cx + 220, hy + 6)),
        ((cx + 220, hy + 6), (cx + 206, hy + 24), (cx + 190, hy + 16), (cx + 184, hy - 14)),
        ((cx + 184, hy - 14), (cx + 158, hy - 86), (cx + 100, hy - 134), (cx + 38, hy - 154)),
        ((cx + 38, hy - 154), (cx + 42, hy - 204), (cx + 48, hy - 240), (cx + 56, hy - 256)),
    ], 14)
    p.soft_shaded(hair_right, HAIR_BASE, HAIR_DEEP, HAIR_HI, INK, ow, (0.55, 0.30), 0.48, 0.62)

    # 7b) Left iconic voluminous sweeping side-part bob (high plush crown -> sweeping diagonally down across forehead!)
    hair_left = sample_bezier_chain([
        ((cx + 58, hy - 256), (cx - 16, hy - 290), (cx - 158, hy - 254), (cx - 224, hy - 126)),
        ((cx - 224, hy - 126), (cx - 264, hy - 32), (cx - 264 + hair_sway, hy + 88), (cx - 250 + hair_sway, hy + 178)),
        # Crisp flat-cut curved bob hem on viewer's left
        ((cx - 250 + hair_sway, hy + 178), (cx - 208 + hair_sway, hy + 194), (cx - 164 + hair_sway, hy + 192), (cx - 148 + hair_sway, hy + 178)),
        # Inner sweeping forehead curve creating the EXACT signature diagonal forehead of the reference photo!
        ((cx - 148 + hair_sway, hy + 178), (cx - 170, hy + 102), (cx - 178, hy + 4), (cx - 142, hy - 74)),
        ((cx - 142, hy - 74), (cx - 96, hy - 142), (cx - 16, hy - 160), (cx + 40, hy - 154)),
        ((cx + 40, hy - 154), (cx + 54, hy - 196), (cx + 62, hy - 234), (cx + 58, hy - 256)),
    ], 16)
    p.soft_shaded(hair_left, HAIR_BASE, HAIR_DEEP, HAIR_HI, INK, ow, (0.34, 0.28), 0.52, 0.65)

    # Soft glossy 3D sheen along left bob sweep & right temple
    shine_l = cubic_bezier((cx - 120, hy - 198), (cx - 194, hy - 110), (cx - 220, hy + 2), (cx - 208 + hair_sway * 0.5, hy + 116), 16)
    p.stroke(shine_l, (*HAIR_HI, 118), max(ow * 2.3, 15.0))
    shine_r = cubic_bezier((cx + 100, hy - 200), (cx + 162, hy - 160), (cx + 196, hy - 98), (cx + 202, hy - 30), 12)
    p.stroke(shine_r, (*HAIR_HI, 112), max(ow * 1.6, 10.5))
    p.stroke(cubic_bezier((cx + 40, hy - 154), (cx + 48, hy - 196), (cx + 56, hy - 234), (cx + 60, hy - 258), 8), (*HAIR_DEEP, 225), max(ow * 0.65, 4.0))

    # Foreground brown-dipped wiping hand on defeat so it reads cleanly in front of cheek!
    if pose == "defeat":
        hand_d = ellipse_poly(cx + 132, body_top - 42, 32, 28, -18, 20)
        p.soft_shaded(hand_d, PAW_MID, PAW_DARK, YEL_SHADE, INK, ow, (0.35, 0.35), 0.25, 0.55)

    if pose in ("victory", "defeat"):
        draw_fx(p, pose)

    return p.to_image(outer_px=4.5 if for_sprite else 3.2)


def draw_doubao_side(walk_phase: float = 0.0, idle_phase: float = 0.0, is_walk: bool = False) -> Image.Image:
    """Right-facing side profile of yellow-body side-part bob Doubao at 512px (6.4x supersampling)."""
    p = Painter(SPRITE_CANVAS)
    ow = 9.0

    if is_walk:
        s = math.sin(walk_phase * math.tau)
        bob_y = -abs(s) * 20.0 + 8.0
        leg_swing = s * 36.0
        arm_swing = -s * 32.0
    else:
        s = math.sin(idle_phase * math.tau)
        bob_y = s * 9.0
        leg_swing = 0.0
        arm_swing = s * 4.0

    cx = 504.0
    hy = 342.0 + bob_y
    body_top = hy + 158.0

    # Back leg
    bx = cx - 16.0 - leg_swing * 1.45
    by = 856.0 - max(0.0, -leg_swing) * 0.55 + bob_y * 0.45
    b_leg = ellipse_poly(bx, by - 12, 42, 84, -leg_swing * 0.55, 22)
    p.soft_shaded(b_leg, YEL_SHADE, YEL_DEEP, YEL_BASE, INK, ow, (0.5, 0.25), 0.25, 0.55, PAW_DARK, (bx + 6, by + 58), 64.0)

    # Back arm swinging opposite
    ba_b = (cx + 10, body_top + 60)
    ba_t = rot_pt((cx + 14, body_top + 210), ba_b, -arm_swing)
    b_arm = ellipse_poly((ba_b[0] + ba_t[0]) * 0.5, (ba_b[1] + ba_t[1]) * 0.5, 34, 78, -arm_swing, 20)
    p.soft_shaded(b_arm, YEL_SHADE, YEL_DEEP, YEL_BASE, INK, ow, (0.5, 0.25), 0.22, 0.55, PAW_DARK, ba_t, 64.0)

    # Front leg
    fx = cx + 16.0 + leg_swing * 1.45
    fy = 856.0 - max(0.0, leg_swing) * 0.55 + bob_y * 0.45
    f_leg = ellipse_poly(fx, fy - 12, 44, 84, leg_swing * 0.55, 22)
    p.soft_shaded(f_leg, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.5, 0.25), 0.38, 0.52, PAW_DARK, (fx + 10, fy + 58), 64.0)

    # Plump side torso + prominent forward-curving cream belly!
    torso = sample_bezier_chain([
        ((cx - 88, body_top + 24), (cx - 142, body_top + 132), (cx - 134, body_top + 278), (cx - 72, body_top + 344)),
        ((cx - 72, body_top + 344), (cx + 22, body_top + 366), (cx + 124, body_top + 340), (cx + 152, body_top + 266)),
        ((cx + 152, body_top + 266), (cx + 178, body_top + 186), (cx + 136, body_top + 88), (cx + 76, body_top + 26)),
        ((cx + 76, body_top + 26), (cx + 16, body_top - 4), (cx - 42, body_top - 4), (cx - 88, body_top + 24)),
    ], 14)
    p.soft_shaded(torso, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.6, 0.3), 0.42, 0.55)

    # Forward cream belly patch visible in profile!
    s_belly = ellipse_poly(cx + 84, body_top + 206, 74, 102, 8.0, 26)
    p.soft_shaded(s_belly, BELLY_BASE, BELLY_SHADE, BELLY_HI, (*YEL_SHADE, 150), max(ow * 0.42, 2.5), (0.55, 0.32), 0.48, 0.48)

    # Near swinging yellow arm with brown-dipped hand!
    fa_b = (cx - 4, body_top + 64)
    fa_t = rot_pt((cx + 4, body_top + 216), fa_b, arm_swing)
    f_arm = ellipse_poly((fa_b[0] + fa_t[0]) * 0.5, (fa_b[1] + fa_t[1]) * 0.5, 38, 82, arm_swing, 22)
    p.soft_shaded(f_arm, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.5, 0.28), 0.38, 0.52, PAW_DARK, fa_t, 68.0)

    # Side-profile round yellow head facing RIGHT!
    face = sample_bezier_chain([
        ((cx - 32, hy - 148), (cx + 130, hy - 142), (cx + 202, hy - 48), (cx + 198, hy + 28)),
        ((cx + 198, hy + 28), (cx + 216, hy + 56), (cx + 196, hy + 88), (cx + 178, hy + 114)),
        ((cx + 178, hy + 114), (cx + 148, hy + 168), (cx + 38, hy + 176), (cx - 46, hy + 156)),
        ((cx - 46, hy + 156), (cx - 134, hy + 128), (cx - 126, hy - 136), (cx - 32, hy - 148)),
    ], 14)
    p.soft_shaded(face, YEL_BASE, YEL_SHADE, YEL_HI, INK, ow, (0.62, 0.30), 0.54, 0.55)
    p.blur_ellipse(cx + 124, hy + 84, 38, 22, (*BLUSH, 128), ksize=25)
    draw_doubao_eye(p, cx + 132, hy + 26, rx=38, ry=44, is_left=False, mode="open", ow=ow)
    p.stroke(cubic_bezier((cx + 104, hy - 44), (cx + 138, hy - 54), (cx + 168, hy - 46), (cx + 186, hy - 34), 8), (*HAIR_DEEP, 245), max(ow * 1.35, 9.0))
    p.stroke(cubic_bezier((cx + 142, hy + 112), (cx + 166, hy + 118), (cx + 182, hy + 110), (cx + 188, hy + 100), 8), (*LIP_SHADE, 235), max(ow * 0.6, 4.0))

    # Glossy dark-brown bob side cap curving neatly behind her tucked round yellow ear!
    hair_side = sample_bezier_chain([
        ((cx - 14, hy - 224), (cx + 142, hy - 216), (cx + 216, hy - 118), (cx + 184, hy - 40)),
        ((cx + 184, hy - 40), (cx + 130, hy - 86), (cx + 68, hy - 74), (cx + 26, hy + 8)),
        ((cx + 26, hy + 8), (cx + 10, hy + 96), (cx + 2, hy + 162), (cx - 16, hy + 190)),
        # Straight bob hem at neck
        ((cx - 16, hy + 190), (cx - 102, hy + 204), (cx - 186, hy + 192), (cx - 216, hy + 164)),
        ((cx - 216, hy + 164), (cx - 246, hy + 42), (cx - 208, hy - 160), (cx - 14, hy - 224)),
    ], 14)
    p.soft_shaded(hair_side, HAIR_BASE, HAIR_DEEP, HAIR_HI, INK, ow, (0.42, 0.28), 0.48, 0.62)
    p.stroke(cubic_bezier((cx - 94, hy - 152), (cx - 152, hy - 56), (cx - 168, hy + 52), (cx - 150, hy + 144), 12), (*HAIR_HI, 110), max(ow * 1.9, 13.0))

    # Tucked cute round yellow ear peeking cleanly out of the bob!
    p.soft_shaded(ellipse_poly(cx + 18, hy + 48, 34, 38, 8.0, 22), YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.55, 0.35), 0.42, 0.50)

    return p.to_image(outer_px=4.5)


def draw_doubao_back(walk_phase: float = 0.0, idle_phase: float = 0.0, is_walk: bool = False) -> Image.Image:
    """Back-facing (walk_up / idle_up) yellow Doubao with sleek dark-brown bob at 512px."""
    p = Painter(SPRITE_CANVAS)
    ow = 9.0

    if is_walk:
        s = math.sin(walk_phase * math.tau)
        bob_y = -abs(s) * 20.0 + 8.0
        l_lift = max(0.0, s) * 34.0
        r_lift = max(0.0, -s) * 34.0
        l_arm = -s * 24.0
        r_arm = s * 24.0
        hair_sway = s * 10.0
    else:
        s = math.sin(idle_phase * math.tau)
        bob_y = s * 9.0
        l_lift = 0.0
        r_lift = 0.0
        l_arm = 0.0
        r_arm = 0.0
        hair_sway = s * 5.0

    cx = 512.0
    hy = 342.0 + bob_y
    body_top = hy + 158.0

    # Alternating yellow legs with brown-dipped feet
    for side, lift in [(-1, l_lift), (1, r_lift)]:
        lx = cx + side * 72.0
        ly = 856.0 - lift + bob_y * 0.45
        leg = sample_bezier_chain([
            ((lx - 42, ly - 108), (lx + 42, ly - 108), (lx + 46, ly + 4), (lx + 44, ly + 42)),
            ((lx + 44, ly + 42), (lx + 38, ly + 74), (lx - 34, ly + 74), (lx - 42, ly + 42)),
            ((lx - 42, ly + 42), (lx - 44, ly + 4), (lx - 42, ly - 76), (lx - 42, ly - 108)),
        ], 10)
        p.soft_shaded(leg, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.5, 0.25), 0.35, 0.52, PAW_DARK, (lx, ly + 72), 62.0)

    # Swinging arms
    for side, ang in [(-1, l_arm), (1, r_arm)]:
        ax0, ay0 = cx + side * 102.0, body_top + 58.0
        tip = rot_pt((cx + side * 194.0, body_top + 214.0), (ax0, ay0), ang)
        arm = ellipse_poly((ax0 + tip[0]) * 0.5, (ay0 + tip[1]) * 0.5, 36, 80, side * 16 + ang, 20)
        p.soft_shaded(arm, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.5, 0.28), 0.35, 0.52, PAW_DARK, tip, 68.0)

    # Plump yellow back torso
    torso_b = body_top + 348.0
    torso = sample_bezier_chain([
        ((cx - 98, body_top + 40), (cx - 154, body_top + 114), (cx - 194, body_top + 220), (cx - 176, torso_b - 58)),
        ((cx - 176, torso_b - 58), (cx - 154, torso_b + 12), (cx - 68, torso_b + 20), (cx, torso_b + 12)),
        ((cx, torso_b + 12), (cx + 68, torso_b + 20), (cx + 154, torso_b + 12), (cx + 176, torso_b - 58)),
        ((cx + 176, torso_b - 58), (cx + 194, body_top + 220), (cx + 154, body_top + 114), (cx + 98, body_top + 40)),
        ((cx + 98, body_top + 40), (cx + 44, body_top + 18), (cx - 44, body_top + 18), (cx - 98, body_top + 40)),
    ], 14)
    p.soft_shaded(torso, YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.5, 0.3), 0.40, 0.55)

    # Left ear peeking slightly from behind (mirror of front right ear!)
    p.soft_shaded(ellipse_poly(cx - 196.0, hy + 46.0, 42.0, 44.0, -12.0, 22), YEL_BASE, YEL_SHADE, YEL_LIGHT, INK, ow, (0.45, 0.35), 0.40, 0.50)

    # Sleek glossy dark-chocolate bob back dome with crisp straight bottom cut!
    bob = sample_bezier_chain([
        ((cx, hy - 224), (cx + 156, hy - 222), (cx + 248, hy - 102), (cx + 244 + hair_sway, hy + 68)),
        ((cx + 244 + hair_sway, hy + 68), (cx + 242 + hair_sway, hy + 148), (cx + 226 + hair_sway, hy + 188), (cx + 196 + hair_sway, hy + 194)),
        ((cx + 196 + hair_sway, hy + 194), (cx + 76, hy + 208), (cx - 76, hy + 208), (cx - 196 + hair_sway, hy + 194)),
        ((cx - 196 + hair_sway, hy + 194), (cx - 226 + hair_sway, hy + 188), (cx - 242 + hair_sway, hy + 148), (cx - 244 + hair_sway, hy + 68)),
        ((cx - 244 + hair_sway, hy + 68), (cx - 248, hy - 102), (cx - 156, hy - 222), (cx, hy - 224)),
    ], 16)
    p.soft_shaded(bob, HAIR_BASE, HAIR_DEEP, HAIR_HI, INK, ow, (0.48, 0.26), 0.48, 0.62)
    # Sleek glossy back-hair light arc
    for sx, sy, rx, ry, ang in [(cx - 98, hy - 90, 52, 16, -20), (cx, hy - 110, 68, 16, 0), (cx + 98, hy - 90, 52, 16, 20)]:
        p.fill_poly(ellipse_poly(sx, sy, rx, ry, ang, 18), (*HAIR_HI, 130))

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
    print("Rendering iconic Yellow Doubao (黄豆包) 256x256 portraits...")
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

    print("Rendering iconic Yellow Doubao (黄豆包) 80x80 6-frame idle + 12-frame walk animations (3 directions)...")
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

    # Build side-by-side comparison sheet: User Reference + 4 Existing Chars + New Yellow Doubao!
    sheet = Image.new("RGBA", (1280, 620), (248, 245, 236, 255))
    chars_dir = OUT_DIR.parent
    if USER_REF.exists():
        ref_im = Image.open(USER_REF).convert("RGBA").resize((200, 200), Image.Resampling.LANCZOS)
        sheet.alpha_composite(ref_im, (24, 34))
    for idx, cid in enumerate(["gpt", "claude", "grok", "deepseek", "doubao"]):
        im = Image.open(chars_dir / cid / "portrait_select.png").resize((196, 196), Image.Resampling.LANCZOS)
        sheet.alpha_composite(im, (244 + idx * 204, 36))
    for idx, fn in enumerate(["portrait_victory.png", "portrait_title_03.png", "portrait_defeat.png"]):
        im = Image.open(OUT_DIR / fn).resize((220, 220), Image.Resampling.LANCZOS)
        sheet.alpha_composite(im, (28 + idx * 246, 278))
    for idx, fn in enumerate(["walk_down_03.png", "walk_side_03.png", "walk_up_03.png"]):
        im = Image.open(OUT_DIR / fn).resize((140, 140), Image.Resampling.NEAREST)
        sheet.alpha_composite(im, (790 + idx * 156, 320))
    preview_out = Path(r"C:\Users\俞波\.gemini\antigravity\brain\47cdf024-e950-41fa-ba94-2072f9a47f15\scratch\doubao_yellow_review.png")
    sheet.save(preview_out)
    print(f"Done! Saved {len(list(OUT_DIR.glob('*.png')))} PNGs and review sheet {preview_out}")


if __name__ == "__main__":
    main()
