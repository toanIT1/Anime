"""
Batch post-processor for the 30 curated Google Flow VFX textures into Roblox-ready
transparent PNGs (`assets/vfx_full/textures/`) and a 6x5 verification preview sheet.

Usage:
    python process_all_textures.py
    python process_all_textures.py --raw-dir path/to/raw --out-dir path/to/textures
"""

from __future__ import annotations

import argparse
from collections import deque
from dataclasses import dataclass
from pathlib import Path
import re
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw

ROOT_DIR = Path(__file__).resolve().parent
DEFAULT_RAW_DIR = ROOT_DIR / "raw"
DEFAULT_OUT_DIR = ROOT_DIR / "textures"
DEFAULT_PREVIEW_PATH = ROOT_DIR / "preview_all_textures_sheet.png"

SUPPORTED_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".bmp"}


@dataclass(frozen=True)
class TextureSlotSpec:
    index: int
    filename: str
    width: int
    height: int
    crop_mode: str
    alpha_mode: str
    wrap_x: float
    wrap_y: float


CURATED_30_SPECS: List[TextureSlotSpec] = [
    # 1-6: Horizontal Beams (1024x256)
    TextureSlotSpec(1, "Beam_EnergyFlow.png", 1024, 256, "beam_horizontal_fit", "white_alpha_beam", 0.08, 0.0),
    TextureSlotSpec(2, "Beam_EnergySpiral.png", 1024, 256, "beam_horizontal_fit", "white_alpha_beam", 0.08, 0.0),
    TextureSlotSpec(3, "Beam_SlashRibbon.png", 1024, 256, "beam_horizontal_fit", "white_alpha_soft_border", 0.0, 0.0),
    TextureSlotSpec(4, "Beam_AnimeFlame.png", 1024, 256, "beam_horizontal_fit", "white_alpha_beam", 0.08, 0.0),
    TextureSlotSpec(5, "Beam_ChainLink.png", 1024, 256, "beam_horizontal_fit", "white_alpha_beam", 0.06, 0.0),
    TextureSlotSpec(6, "Beam_GalaxyStream.png", 1024, 256, "beam_horizontal_fit", "white_alpha_beam", 0.08, 0.0),
    # 7-20: Particle Sprites & Special Black-Core Cutouts (512x512)
    TextureSlotSpec(7, "Ptc_ShockRingDust.png", 512, 512, "square_pad_if_wide", "white_alpha_radial", 0.0, 0.0),
    TextureSlotSpec(8, "Ptc_ImpactStarBurst.png", 512, 512, "square_pad_content", "white_alpha_radial", 0.0, 0.0),
    TextureSlotSpec(9, "Ptc_CrescentSlash2D.png", 512, 512, "square_center", "white_alpha_soft_border", 0.0, 0.0),
    TextureSlotSpec(10, "Ptc_SpeedLines.png", 512, 512, "square_center", "white_alpha_soft_border", 0.0, 0.0),
    TextureSlotSpec(11, "Ptc_HakiWaveRing.png", 512, 512, "square_pad_if_wide", "white_alpha_radial", 0.0, 0.0),
    TextureSlotSpec(12, "Ptc_AnimeSmokeCloud.png", 512, 512, "square_center", "white_alpha_soft_border", 0.0, 0.0),
    TextureSlotSpec(13, "Ptc_AnimeFireTongue.png", 512, 512, "square_center", "white_alpha_soft_border", 0.0, 0.0),
    TextureSlotSpec(14, "Ptc_CursedAuraFlame.png", 512, 512, "square_center", "white_alpha_soft_border", 0.0, 0.0),
    TextureSlotSpec(15, "Ptc_StormCloud.png", 512, 512, "square_pad_content", "white_alpha_soft_border", 0.0, 0.0),
    TextureSlotSpec(16, "Ptc_SparkleStar.png", 512, 512, "square_center", "white_alpha_radial", 0.0, 0.0),
    TextureSlotSpec(17, "Ptc_DebrisRock2D.png", 512, 512, "square_center", "white_alpha_soft_border", 0.0, 0.0),
    TextureSlotSpec(18, "Ptc_ElectricArc.png", 512, 512, "square_center", "white_alpha_radial", 0.0, 0.0),
    TextureSlotSpec(19, "Ptc_BlackFlashBolt.png", 512, 512, "square_pad_content", "black_core_cutout", 0.0, 0.0),
    TextureSlotSpec(20, "Ptc_EclipseCore.png", 512, 512, "square_center", "eclipse_cutout", 0.0, 0.0),
    # 21-23: Sakuras, Scissor Line, 7:3 Ratio Ruler
    TextureSlotSpec(21, "Canon_SakuraPetal.png", 512, 512, "square_center", "white_alpha_soft_border", 0.0, 0.0),
    TextureSlotSpec(22, "Canon_ScissorCutLine.png", 1024, 256, "beam_horizontal_fit", "white_alpha_vfeather", 0.0, 0.0),
    TextureSlotSpec(23, "Canon_Ratio73Ruler.png", 1024, 256, "beam_horizontal_fit", "white_alpha_soft_border", 0.0, 0.0),
    # 24-28: Ground / Domain / Seal 1024x1024
    TextureSlotSpec(24, "Canon_MagicCircleRune.png", 1024, 1024, "square_center", "white_alpha_radial", 0.0, 0.0),
    TextureSlotSpec(25, "Canon_RoomHexGrid.png", 1024, 1024, "square_hex_periodic", "white_alpha_tile_2d", 0.03, 0.03),
    TextureSlotSpec(26, "Canon_BloodWaterRipple.png", 1024, 1024, "square_pad_if_wide", "white_alpha_radial", 0.0, 0.0),
    TextureSlotSpec(27, "Ground_CraterCrack.png", 1024, 1024, "square_center", "white_alpha_radial", 0.0, 0.0),
    TextureSlotSpec(28, "Ground_ScorchMark.png", 1024, 1024, "square_center", "white_alpha_radial", 0.0, 0.0),
    # 29-30: UI Reticle & Vertical Flow Column
    TextureSlotSpec(29, "UI_TargetLockRing.png", 512, 512, "square_center", "white_alpha_radial", 0.0, 0.0),
    TextureSlotSpec(30, "FX_AuraVerticalFlow.png", 512, 1024, "vertical_column_1x2", "white_alpha_vertical_flow", 0.0, 0.08),
]

SPEC_BY_INDEX: Dict[int, TextureSlotSpec] = {s.index: s for s in CURATED_30_SPECS}
SPEC_BY_STEM: Dict[str, TextureSlotSpec] = {Path(s.filename).stem.lower(): s for s in CURATED_30_SPECS}


def _smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(1e-6, edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _compute_luminance(rgb: np.ndarray) -> np.ndarray:
    lum = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
    max_ch = np.max(rgb, axis=2)
    return np.maximum(lum, 0.80 * max_ch)


def erase_flow_watermark(rgb: np.ndarray, filename: str) -> np.ndarray:
    """
    Erase bottom-right corner Google Flow watermark (`✦` sits around x>=0.908, y>=0.835)
    plus the bottom 10% x right 9% corner patch BEFORE cropping/padding.
    For Canon_RoomHexGrid, seamlessly patch from a lattice-aligned adjacent hex tile.
    """
    out = rgb.copy()
    h, w, _ = out.shape
    y_star = int(round(h * 0.835))
    x_star = int(round(w * (0.890 if filename == "Ptc_SpeedLines.png" else 0.908)))

    if filename == "Canon_RoomHexGrid.png":
        pad = 12
        py0 = max(0, y_star - pad)
        px0 = max(0, x_star - pad)
        pw_p = w - px0
        # Shift by integer multiple of 65px lattice period so patched hex lines align cleanly
        shift_x = max(130, ((pw_p + 64) // 65) * 65)
        src_x0 = max(0, px0 - shift_x)
        donor = out[py0:h, src_x0 : src_x0 + pw_p].copy()
        my = _smoothstep(float(y_star - pad), float(y_star + 4), np.arange(py0, h, dtype=np.float32))
        mx = _smoothstep(float(x_star - pad), float(x_star + 4), np.arange(px0, w, dtype=np.float32))
        m = (my[:, np.newaxis] * mx[np.newaxis, :])[:, :, np.newaxis]
        out[py0:h, px0:w] = out[py0:h, px0:w] * (1.0 - m) + donor * m
    else:
        out[y_star:h, x_star:w] = 0.0
    return out


def _detect_content_bbox(rgb: np.ndarray, thresh: float = 18.0) -> Optional[Tuple[int, int, int, int]]:
    h, w, _ = rgb.shape
    tl = np.median(rgb[: min(20, h), : min(20, w)], axis=(0, 1))
    dist = np.max(np.abs(rgb - tl), axis=2)
    ys, xs = np.where(dist > thresh)
    if len(xs) == 0:
        return None
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def _pad_to_square_centered(rgb: np.ndarray, x0: int, y0: int, x1: int, y1: int, margin_frac: float = 0.08) -> np.ndarray:
    """Extract content bbox [x0..x1, y0..y1] + margin, then pad shorter axis symmetrically with pure black (#000000)."""
    h, w, _ = rgb.shape
    cw = max(1, x1 - x0 + 1)
    ch = max(1, y1 - y0 + 1)
    mx = int(round(cw * margin_frac))
    my = int(round(ch * margin_frac))
    sx0 = max(0, x0 - mx)
    sy0 = max(0, y0 - my)
    sx1 = min(w, x1 + 1 + mx)
    sy1 = min(h, y1 + 1 + my)
    patch = rgb[sy0:sy1, sx0:sx1]
    ph, pw, _ = patch.shape
    side = max(ph, pw)
    canvas = np.zeros((side, side, 3), dtype=np.float32)
    ox = (side - pw) // 2
    oy = (side - ph) // 2
    canvas[oy : oy + ph, ox : ox + pw] = patch
    return canvas


def _crop_and_resize(rgb: np.ndarray, spec: TextureSlotSpec) -> np.ndarray:
    h, w, _ = rgb.shape
    mode = spec.crop_mode

    if mode == "square_center":
        side = min(h, w)
        x0 = (w - side) // 2
        y0 = (h - side) // 2
        cropped = rgb[y0 : y0 + side, x0 : x0 + side]

    elif mode == "square_hex_periodic":
        # Align crop to exact integer multiples of the hex grid lattice period (715x728 centered in 1376x768)
        crop_w = min(w, 715)
        crop_h = min(h, 728)
        x0 = (w - crop_w) // 2
        y0 = (h - crop_h) // 2
        cropped = rgb[y0 : y0 + crop_h, x0 : x0 + crop_w]

    elif mode == "square_pad_content":
        bbox = _detect_content_bbox(rgb, thresh=18.0)
        if bbox is not None:
            cropped = _pad_to_square_centered(rgb, *bbox, margin_frac=0.07)
        else:
            cropped = _pad_to_square_centered(rgb, 0, 0, w - 1, h - 1, margin_frac=0.0)

    elif mode == "square_pad_if_wide":
        bbox = _detect_content_bbox(rgb, thresh=18.0)
        side_def = min(h, w)
        if bbox is not None:
            bx0, by0, bx1, by1 = bbox
            bw = bx1 - bx0 + 1
            bh = by1 - by0 + 1
            # If sprite spikes/teeth/ripples span wider than center square, pad to fit cleanly without clipping
            if bw > side_def * 0.96 or bh > side_def * 0.96:
                cropped = _pad_to_square_centered(rgb, bx0, by0, bx1, by1, margin_frac=0.05)
            else:
                x0 = (w - side_def) // 2
                y0 = (h - side_def) // 2
                cropped = rgb[y0 : y0 + side_def, x0 : x0 + side_def]
        else:
            x0 = (w - side_def) // 2
            y0 = (h - side_def) // 2
            cropped = rgb[y0 : y0 + side_def, x0 : x0 + side_def]

    elif mode == "beam_horizontal_fit":
        # Preserve full horizontal span; compute vertical signal extent so tall waves/scissors/star NEVER clip
        target_ratio_h = int(round(w * (spec.height / spec.width)))
        bg = np.median(rgb[: min(20, h), : min(20, w)], axis=(0, 1))
        sig = np.max(np.abs(rgb - bg), axis=2) > 20.0
        ys = np.where(sig.any(axis=1))[0]
        if len(ys) > 0:
            y_min = max(0, int(ys.min()) - 14)
            y_max = min(h, int(ys.max()) + 15)
            span_h = y_max - y_min
            if span_h < target_ratio_h:
                cy = (y_min + y_max) // 2
                y0 = max(0, min(h - target_ratio_h, cy - target_ratio_h // 2))
                y1 = y0 + target_ratio_h
            else:
                # Tall ribbon: use actual vertical bounds (with tiny black pad top/bottom) so crest never clips
                y0, y1 = y_min, y_max
        else:
            cy = h // 2
            y0 = max(0, cy - target_ratio_h // 2)
            y1 = min(h, y0 + target_ratio_h)
        cropped = rgb[y0:y1, 0:w]

    elif mode == "vertical_column_1x2":
        # Crop exact 1:2 vertical center aura column from 16:9 canvas for 512x1024 output
        col_w = min(w, int(round(h * (spec.width / spec.height))))
        x0 = (w - col_w) // 2
        cropped = rgb[0:h, x0 : x0 + col_w]

    else:
        raise ValueError(f"Unknown crop_mode: {mode}")

    pil_crop = Image.fromarray(np.clip(np.round(cropped), 0, 255).astype(np.uint8), mode="RGB")
    resized = pil_crop.resize((spec.width, spec.height), Image.Resampling.LANCZOS)
    return np.asarray(resized, dtype=np.float32)


def _radial_feather_mask(h: int, w: int, start_r: float = 0.85) -> np.ndarray:
    y = (np.arange(h, dtype=np.float32) + 0.5) / (h * 0.5) - 1.0
    x = (np.arange(w, dtype=np.float32) + 0.5) / (w * 0.5) - 1.0
    yy, xx = np.meshgrid(y, x, indexing="ij")
    return 1.0 - _smoothstep(start_r, 1.0, np.sqrt(xx * xx + yy * yy))


def _soft_border_feather_mask(h: int, w: int, start_v: float = 0.90) -> np.ndarray:
    y = np.abs((np.arange(h, dtype=np.float32) + 0.5) / (h * 0.5) - 1.0)
    x = np.abs((np.arange(w, dtype=np.float32) + 0.5) / (w * 0.5) - 1.0)
    yy, xx = np.meshgrid(y, x, indexing="ij")
    return 1.0 - _smoothstep(start_v, 1.0, np.maximum(xx, yy))


def _vertical_feather_mask(h: int, start_v: float = 0.78) -> np.ndarray:
    ny = np.abs((np.arange(h, dtype=np.float32) + 0.5) / (h * 0.5) - 1.0)
    return (1.0 - _smoothstep(start_v, 1.0, ny))[:, np.newaxis]


def _horizontal_feather_mask(w: int, start_h: float = 0.80) -> np.ndarray:
    nx = np.abs((np.arange(w, dtype=np.float32) + 0.5) / (w * 0.5) - 1.0)
    return (1.0 - _smoothstep(start_h, 1.0, nx))[np.newaxis, :]


def _wrap_horizontal_seamless(arr: np.ndarray, frac: float) -> np.ndarray:
    if frac <= 0.0:
        return arr
    out = arr.copy()
    w = arr.shape[1]
    band = max(4, min(w // 3, int(round(w * frac))))
    u = np.linspace(1.0, 0.0, band, dtype=np.float32)
    t_left = (0.5 * (u * u * (3.0 - 2.0 * u)))[np.newaxis, :, np.newaxis]
    t_right = t_left[:, ::-1, :]

    left_b = arr[:, :band]
    right_m = arr[:, -band:][:, ::-1]
    right_b = arr[:, -band:]
    left_m = arr[:, :band][:, ::-1]
    out[:, :band] = left_b * (1.0 - t_left) + right_m * t_left
    out[:, -band:] = right_b * (1.0 - t_right) + left_m * t_right
    return out


def _wrap_vertical_seamless(arr: np.ndarray, frac: float) -> np.ndarray:
    if frac <= 0.0:
        return arr
    out = arr.copy()
    h = arr.shape[0]
    band = max(4, min(h // 3, int(round(h * frac))))
    u = np.linspace(1.0, 0.0, band, dtype=np.float32)
    t_top = (0.5 * (u * u * (3.0 - 2.0 * u)))[:, np.newaxis, np.newaxis]
    t_bot = t_top[::-1, :, :]

    top_b = arr[:band, :]
    bot_m = arr[-band:, :][::-1, :]
    bot_b = arr[-band:, :]
    top_m = arr[:band, :][::-1, :]
    out[:band, :] = top_b * (1.0 - t_top) + bot_m * t_top
    out[-band:, :] = bot_b * (1.0 - t_bot) + top_m * t_bot
    return out


def _dilate_binary(mask: np.ndarray, iters: int = 1) -> np.ndarray:
    cur = mask
    for _ in range(iters):
        padded = np.pad(cur, 1, mode="edge")
        nxt = cur.copy()
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                nxt |= padded[1 + dy : 1 + dy + cur.shape[0], 1 + dx : 1 + dx + cur.shape[1]]
        cur = nxt
    return cur


def _floodfill_all_edges(passable: np.ndarray) -> np.ndarray:
    h, w = passable.shape
    visited = np.zeros((h, w), dtype=bool)
    q: deque[Tuple[int, int]] = deque()

    def push(y: int, x: int) -> None:
        if passable[y, x] and not visited[y, x]:
            visited[y, x] = True
            q.append((y, x))

    for x in range(w):
        push(0, x)
        push(h - 1, x)
    for y in range(h):
        push(y, 0)
        push(y, w - 1)

    while q:
        cy, cx = q.popleft()
        if cy > 0:
            push(cy - 1, cx)
        if cy + 1 < h:
            push(cy + 1, cx)
        if cx > 0:
            push(cy, cx - 1)
        if cx + 1 < w:
            push(cy, cx + 1)
    return visited


def _smooth_2px_edge_alpha(inside_mask: np.ndarray) -> np.ndarray:
    cur = inside_mask.astype(np.float32)
    for _ in range(2):
        padded = np.pad(cur, 1, mode="edge")
        acc = np.zeros_like(cur)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                acc += padded[1 + dy : 1 + dy + cur.shape[0], 1 + dx : 1 + dx + cur.shape[1]]
        cur = acc / 9.0
    return np.where(inside_mask, 1.0, np.clip(cur * 1.12, 0.0, 0.92) * (cur > 0.03))


def _white_alpha_from_rgb(rgb: np.ndarray, mask: np.ndarray | None, bg_floor: float = 14.0) -> Image.Image:
    h, w, _ = rgb.shape
    lum = _compute_luminance(rgb)
    # Subtract slight dark gray veil if raw background was non-zero charcoal (e.g. CursedAuraFlame TL~12)
    tl_floor = float(np.median(rgb[: min(16, h), : min(16, w)]))
    effective_floor = max(bg_floor, tl_floor + 4.0) if tl_floor < 22.0 else bg_floor
    alpha = np.where(lum <= effective_floor, 0.0, (lum - effective_floor) / max(1.0, 255.0 - effective_floor))
    if mask is not None:
        alpha *= mask
    rgba = np.full((h, w, 4), 255, dtype=np.uint8)
    rgba[:, :, 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def process_single_texture(src_path: Path, out_path: Path, spec: TextureSlotSpec) -> Image.Image:
    raw_rgb = np.asarray(Image.open(src_path).convert("RGB"), dtype=np.float32)
    clean_rgb = erase_flow_watermark(raw_rgb, spec.filename)
    rgb = _crop_and_resize(clean_rgb, spec)
    h, w, _ = rgb.shape
    am = spec.alpha_mode

    if am == "white_alpha_beam":
        rgb = _wrap_horizontal_seamless(rgb, spec.wrap_x)
        result = _white_alpha_from_rgb(rgb, _vertical_feather_mask(h, start_v=0.78))

    elif am == "white_alpha_vfeather":
        result = _white_alpha_from_rgb(rgb, _vertical_feather_mask(h, start_v=0.78))

    elif am == "white_alpha_radial":
        mask = _radial_feather_mask(h, w, start_r=0.84) * _soft_border_feather_mask(h, w, start_v=0.91)
        result = _white_alpha_from_rgb(rgb, mask)

    elif am == "white_alpha_soft_border":
        mask = _soft_border_feather_mask(h, w, start_v=0.88)
        result = _white_alpha_from_rgb(rgb, mask)

    elif am == "white_alpha_vertical_flow":
        rgb = _wrap_vertical_seamless(rgb, spec.wrap_y)
        mask = _horizontal_feather_mask(w, start_h=0.80)
        result = _white_alpha_from_rgb(rgb, mask)

    elif am == "white_alpha_tile_2d":
        rgb = _wrap_horizontal_seamless(rgb, spec.wrap_x)
        rgb = _wrap_vertical_seamless(rgb, spec.wrap_y)
        result = _white_alpha_from_rgb(rgb, None)

    elif am == "black_core_cutout":
        # Flood-fill outer background + crimson glowing bolt edges + enclosed pitch-black inner cores opaque
        lum = _compute_luminance(rgb)
        corners = np.concatenate(
            [
                rgb[:16, :16].reshape(-1, 3),
                rgb[:16, -16:].reshape(-1, 3),
                rgb[-16:, :16].reshape(-1, 3),
            ],
            axis=0,
        )
        bg_col = np.median(corners, axis=0)
        color_dist = np.linalg.norm(rgb - bg_col, axis=2)

        # Keep outer background passable, but keep dark pockets enclosed inside glowing crimson rims locked opaque!
        passable_bg = (color_dist < 18.0) & (lum < 18.0)
        rim_sealed = _dilate_binary(~passable_bg, iters=1)
        outside_bg = _floodfill_all_edges(~rim_sealed)
        outside_bg = outside_bg | (passable_bg & _dilate_binary(outside_bg, iters=1))

        inside_mask = ~outside_bg
        alpha = _smooth_2px_edge_alpha(inside_mask)
        alpha = np.where(inside_mask, 1.0, alpha)
        alpha *= _soft_border_feather_mask(h, w, start_v=0.92)

        out_rgb = rgb.copy()
        inner_black = inside_mask & (lum < 28.0)
        out_rgb[inner_black] = np.clip(out_rgb[inner_black], 0.0, 5.0)

        rgba = np.zeros((h, w, 4), dtype=np.uint8)
        rgba[:, :, :3] = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
        rgba[:, :, 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
        result = Image.fromarray(rgba, mode="RGBA")

    elif am == "eclipse_cutout":
        # Flood-fill exterior outside the white ring transparent; keep white jagged ring + enclosed black orb (#030206) opaque!
        lum = _compute_luminance(rgb)
        barrier_sealed = _dilate_binary(lum >= 24.0, iters=1)
        enclosed_inside = ~_floodfill_all_edges(~barrier_sealed)

        y_grid = (np.arange(h, dtype=np.float32) + 0.5) / (h * 0.5) - 1.0
        x_grid = (np.arange(w, dtype=np.float32) + 0.5) / (w * 0.5) - 1.0
        yy, xx = np.meshgrid(y_grid, x_grid, indexing="ij")
        r = np.sqrt(xx * xx + yy * yy)

        inner_orb = enclosed_inside & (r < 0.59) & (lum < 32.0)
        ring_alpha = np.where(lum < 14.0, 0.0, np.clip((lum - 14.0) / 145.0, 0.0, 1.0))
        alpha = np.where(inner_orb, 1.0, ring_alpha)
        alpha *= _radial_feather_mask(h, w, start_r=0.88)

        out_rgb = np.full((h, w, 3), 255.0, dtype=np.float32)
        out_rgb[inner_orb, 0] = 3.0
        out_rgb[inner_orb, 1] = 2.0
        out_rgb[inner_orb, 2] = 6.0

        rgba = np.zeros((h, w, 4), dtype=np.uint8)
        rgba[:, :, :3] = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
        rgba[:, :, 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
        result = Image.fromarray(rgba, mode="RGBA")

    else:
        raise ValueError(f"Unsupported alpha_mode: {am}")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    result.save(out_path, format="PNG")
    return result


def resolve_raw_inputs(raw_dir: Path) -> List[Tuple[TextureSlotSpec, Path]]:
    if not raw_dir.exists():
        return []

    raw_files = sorted(
        [p for p in raw_dir.iterdir() if p.is_file() and p.suffix.lower() in SUPPORTED_EXTS],
        key=lambda p: p.name.lower(),
    )
    resolved: Dict[int, Path] = {}

    for p in raw_files:
        stem = p.stem
        stem_low = stem.lower()

        if stem_low in SPEC_BY_STEM and SPEC_BY_STEM[stem_low].index not in resolved:
            resolved[SPEC_BY_STEM[stem_low].index] = p
            continue

        m = re.match(r"^0*([1-9]|[12][0-9]|30)(?:[_\-\s]+(.+))?$", stem)
        if m:
            idx = int(m.group(1))
            if idx not in resolved:
                resolved[idx] = p
                continue

        # Fallback: match trailing stem name inside numbered filename
        for known_stem, spec in SPEC_BY_STEM.items():
            if known_stem in stem_low and spec.index not in resolved:
                resolved[spec.index] = p
                break

    return [(SPEC_BY_INDEX[i], resolved[i]) for i in sorted(resolved.keys())]


def make_checkerboard(w: int, h: int, tile: int = 14) -> Image.Image:
    yy, xx = np.meshgrid(np.arange(h) // tile, np.arange(w) // tile, indexing="ij")
    dark = ((xx + yy) % 2) == 0
    bg = np.empty((h, w, 3), dtype=np.uint8)
    bg[dark] = (30, 34, 44)
    bg[~dark] = (46, 52, 66)
    return Image.fromarray(bg, mode="RGB")


def render_contact_sheet(
    processed_by_index: Dict[int, Tuple[Image.Image, TextureSlotSpec]],
    preview_path: Path,
) -> None:
    """Render a 6x5 dark-checkerboard verification contact sheet + sample tinted previews."""
    cols, rows = 6, 5
    cell_w, cell_h = 340, 290
    pad = 16
    header_h = 56
    swatch_strip_h = 220
    sheet_w = pad + cols * (cell_w + pad)
    sheet_h = header_h + pad + rows * (cell_h + pad) + swatch_strip_h + pad

    sheet = Image.new("RGB", (sheet_w, sheet_h), (11, 15, 25))
    draw = ImageDraw.Draw(sheet)
    draw.text(
        (pad, 18),
        "Anime Multiverse Squad — 30 Processed Transparent VFX Textures (6x5 Checkerboard + Tinted Sample Swatches)",
        fill=(241, 245, 249),
    )

    for slot_i in range(1, 31):
        r, c = (slot_i - 1) // cols, (slot_i - 1) % cols
        x0 = pad + c * (cell_w + pad)
        y0 = header_h + pad + r * (cell_h + pad)
        spec = SPEC_BY_INDEX[slot_i]

        draw.rectangle([x0, y0, x0 + cell_w, y0 + cell_h], fill=(18, 24, 38), outline=(56, 68, 92))
        draw.text((x0 + 8, y0 + 8), f"#{slot_i:02d} {spec.filename}", fill=(248, 250, 252))
        draw.text((x0 + 8, y0 + cell_h - 22), f"{spec.width}x{spec.height} | {spec.alpha_mode}", fill=(148, 163, 184))

        entry = processed_by_index.get(slot_i)
        if not entry:
            chk = make_checkerboard(cell_w - 24, cell_h - 68)
            sheet.paste(chk, (x0 + 12, y0 + 34))
            draw.text((x0 + 86, y0 + cell_h // 2 - 6), "[MISSING RAW INPUT]", fill=(248, 113, 113))
            continue

        tex, _ = entry
        box_w, box_h = cell_w - 24, cell_h - 68
        scale = min(box_w / tex.width, box_h / tex.height)
        dw, dh = max(1, int(tex.width * scale)), max(1, int(tex.height * scale))
        disp = tex.resize((dw, dh), Image.Resampling.LANCZOS)

        checker = make_checkerboard(dw, dh)
        checker.paste(disp, (0, 0), disp)
        px = x0 + (cell_w - dw) // 2
        py = y0 + 34 + (box_h - dh) // 2
        sheet.paste(checker, (px, py))

    # Bottom verification strip: 6 sample Roblox Color-tinted previews on dark checkerboard
    strip_y = header_h + pad + rows * (cell_h + pad) + 4
    swatches = [
        (1, "Kamehameha Cyan #00D2FF", (0, 210, 255)),
        (4, "Kamino Fire #FF6B1A", (255, 107, 26)),
        (11, "Conqueror Haki #E11D48", (225, 29, 72)),
        (14, "Sukuna Cursed #C084FC", (192, 132, 252)),
        (24, "Rune Seal Gold #FACC15", (250, 204, 21)),
        (25, "Law ROOM Cyan #38BDF8", (56, 189, 248)),
    ]
    for s_idx, (slot_i, label, tint) in enumerate(swatches):
        x0 = pad + s_idx * (cell_w + pad)
        y0 = strip_y
        draw.rectangle([x0, y0, x0 + cell_w, y0 + swatch_strip_h - 12], fill=(22, 28, 44), outline=(88, 108, 148))
        draw.text((x0 + 8, y0 + 8), f"Tint Test: {label}", fill=(248, 250, 252))
        entry = processed_by_index.get(slot_i)
        if entry:
            tex, _ = entry
            bw, bh = cell_w - 24, swatch_strip_h - 54
            sc = min(bw / tex.width, bh / tex.height)
            dw, dh = max(1, int(tex.width * sc)), max(1, int(tex.height * sc))
            resized = tex.resize((dw, dh), Image.Resampling.LANCZOS)
            arr = np.asarray(resized, dtype=np.float32)
            arr[:, :, 0] *= tint[0] / 255.0
            arr[:, :, 1] *= tint[1] / 255.0
            arr[:, :, 2] *= tint[2] / 255.0
            tinted = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA")
            chk = make_checkerboard(dw, dh)
            chk.paste(tinted, (0, 0), tinted)
            sheet.paste(chk, (x0 + (cell_w - dw) // 2, y0 + 34 + (bh - dh) // 2))

    preview_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(preview_path, format="PNG")


def run_batch(raw_dir: Path, out_dir: Path, preview_path: Path) -> Dict[int, Tuple[Image.Image, TextureSlotSpec]]:
    out_dir.mkdir(parents=True, exist_ok=True)
    assignments = resolve_raw_inputs(raw_dir)
    processed: Dict[int, Tuple[Image.Image, TextureSlotSpec]] = {}

    for spec, src_path in assignments:
        out_path = out_dir / spec.filename
        img = process_single_texture(src_path, out_path, spec)
        processed[spec.index] = (img, spec)
        arr = np.asarray(img)
        edge_a = int(max(arr[0, :, 3].max(), arr[-1, :, 3].max(), arr[:, 0, 3].max(), arr[:, -1, 3].max()))
        print(f"[OK] #{spec.index:02d} {spec.filename:26s} {img.size} mode={spec.alpha_mode:25s} edge_max_alpha={edge_a}")

    render_contact_sheet(processed, preview_path)
    print(f"[OK] Saved 6x5 preview sheet -> {preview_path} ({len(processed)}/30 processed)")
    return processed


def main() -> None:
    parser = argparse.ArgumentParser(description="Batch process 30 curated raw VFX textures into Roblox-ready RGBA PNGs.")
    parser.add_argument("--raw-dir", type=Path, default=DEFAULT_RAW_DIR, help="Input directory containing curated 1..30 raw textures")
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR, help="Output directory for 30 transparent PNGs")
    parser.add_argument("--preview", type=Path, default=DEFAULT_PREVIEW_PATH, help="Output path for 6x5 verification sheet")
    args = parser.parse_args()
    run_batch(args.raw_dir, args.out_dir, args.preview)


if __name__ == "__main__":
    main()
