"""
Post-process all 13 Google Flow Gojo & Black Flash VFX raw images into
Roblox-ready transparent PNGs and render a verification preview sheet.

Usage:
    python process_textures.py
"""

from __future__ import annotations

from collections import deque
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw

ROOT_DIR = Path(__file__).resolve().parent
RAW_DIR = ROOT_DIR / "raw"
DEFAULT_UPLOADED_DIR = Path(
    r"C:\Users\Windows\.gemini\antigravity\brain\3effb4fe-afba-464c-b8af-3d6bf97b70ad\.user_uploaded"
)
OUT_DIR = ROOT_DIR / "textures"
PREVIEW_SHEET_PATH = ROOT_DIR / "preview_textures_sheet.png"

SUPPORTED_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".bmp"}

# (index, output_filename, source_filename, width, height, crop_mode, process_mode, wrap_frac)
TEXTURE_SPECS: List[Tuple[int, str, str, int, int, str, str, float]] = [
    (1, "Ptc_ShockRingSharp.png", "media_1795530986285_02241fcb.jpg", 512, 512, "square_center", "white_alpha_radial", 0.0),
    (2, "Ptc_SoftGlowOrb.png", "media_1795530986283_c1f9fac3.jpg", 512, 512, "square_center", "white_alpha_radial", 0.0),
    (3, "Ptc_PlasmaOrb.png", "media_1795530986281_e402452c.jpg", 512, 512, "square_center", "white_alpha_radial", 0.0),
    (4, "Ptc_ImpactStar4.png", "media_1795530986278_711c5d27.jpg", 512, 512, "square_center", "white_alpha_radial", 0.0),
    (5, "Ptc_SparkStreak.png", "media_1795530986276_87889aeb.jpg", 512, 512, "square_center", "white_alpha_soft_border", 0.0),
    (6, "Ptc_DarkWispySmoke.png", "media_1795530986276_de407238.jpg", 512, 512, "square_center", "white_alpha_radial", 0.0),
    (7, "Beam_LightningJagged.png", "media_1795530986265_9bf4d2cb.jpg", 1024, 256, "beam_centered", "white_alpha_beam", 0.06),
    (8, "Beam_BlackLightningCore.png", "media_1795530986269_0f1d83f5.jpg", 1024, 256, "beam_centered", "black_core_beam", 0.06),
    (9, "Beam_VoidSmoke.png", "media_1795530986263_48f0f8db.jpg", 1024, 256, "beam_centered_tall", "white_alpha_beam", 0.08),
    (10, "Ground_LinearTrench.png", "media_1795530986258_e94aaaf7.jpg", 1024, 1024, "square_center", "white_alpha_radial", 0.0),
    (11, "FX_SpaceShatter.png", "media_1795530986258_cfe6429a.jpg", 1024, 1024, "square_center", "white_alpha_radial", 0.0),
    (12, "Canon_VoidCosmos.png", "media_1795530986253_72061f5c.jpg", 1024, 512, "full_equirect", "full_color_equirect", 0.08),
    (13, "Canon_BlackHoleHalo.png", "media_1795530986253_fcabff38.jpg", 1024, 1024, "square_center", "black_hole_halo", 0.0),
]


def _smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def _compute_luminance(rgb: np.ndarray) -> np.ndarray:
    lum = 0.2126 * rgb[:, :, 0] + 0.7152 * rgb[:, :, 1] + 0.0722 * rgb[:, :, 2]
    max_ch = np.max(rgb, axis=2)
    return np.maximum(lum, 0.80 * max_ch)


def _erase_flow_watermark(arr: np.ndarray, mode: str) -> np.ndarray:
    """Cleanly erase bottom-right Google Flow watermark patch (bottom 9% x right 8%)."""
    out = arr.copy()
    h, w, _ = out.shape
    y0 = int(round(h * 0.91))
    x0 = int(round(w * 0.92))
    ph = h - y0
    pw = w - x0

    if mode == "full_color_equirect":
        # Blend clean same-latitude starfield shifted left so deep space & south-pole arc match without a grey blur slab
        pad = 16
        py0 = max(0, y0 - pad)
        px0 = max(0, x0 - pad)
        pw_p = w - px0
        src_x0 = max(0, px0 - pw_p - 260)
        donor = out[py0:h, src_x0 : src_x0 + pw_p].copy()
        my = _smoothstep(float(y0 - pad), float(y0 + 4), np.arange(py0, h, dtype=np.float32))
        mx = _smoothstep(float(x0 - pad), float(x0 + 4), np.arange(px0, w, dtype=np.float32))
        m = (my[:, np.newaxis] * mx[np.newaxis, :])[:, :, np.newaxis]
        out[py0:h, px0:w] = out[py0:h, px0:w] * (1.0 - m) + donor * m
    elif mode == "black_core_beam":
        # Paint bottom-right watermark patch using median corner charcoal color so floodfill matches cleanly
        corner_med = np.median(out[:20, :20], axis=(0, 1))
        out[y0:h, x0:w] = corner_med
    else:
        out[y0:h, x0:w] = 0.0
    return out


def _crop_and_resize(arr: np.ndarray, out_w: int, out_h: int, crop_mode: str, target_mode: str) -> np.ndarray:
    h, w, _ = arr.shape
    if crop_mode == "square_center":
        side = min(h, w)
        x0 = (w - side) // 2
        y0 = (h - side) // 2
        cropped = arr[y0 : y0 + side, x0 : x0 + side]
    elif crop_mode == "beam_centered":
        # Crop centered 4:1 horizontal strip around bolt/energy center
        target_h = max(out_h, int(round(w * (out_h / out_w))))
        # Estimate vertical centroid of luminous signal
        bg = np.median(arr[:20, :20], axis=(0, 1))
        signal = np.linalg.norm(arr - bg, axis=2)
        row_sums = signal.sum(axis=1)
        cy = int(round(np.sum(np.arange(h) * row_sums) / max(1e-5, float(row_sums.sum()))))
        cy = max(target_h // 2, min(h - target_h // 2, cy))
        y0 = max(0, cy - target_h // 2)
        y1 = min(h, y0 + target_h)
        if y1 - y0 < target_h:
            y0 = max(0, h - target_h)
            y1 = h
        cropped = arr[y0:y1, 0:w]
    elif crop_mode == "beam_centered_tall":
        # Preserve tall billowing vortex curls cleanly before 1024x256 resize
        bg = np.median(arr[:20, :20], axis=(0, 1))
        signal = np.linalg.norm(arr - bg, axis=2)
        ys = np.where(signal.max(axis=1) > 20)[0]
        if len(ys) > 0:
            y0 = max(0, int(ys.min()) - 14)
            y1 = min(h, int(ys.max()) + 14)
        else:
            y0, y1 = 0, h
        cropped = arr[y0:y1, 0:w]
    elif crop_mode == "full_equirect":
        cropped = arr
    else:
        raise ValueError(f"Unknown crop_mode: {crop_mode}")

    pil_crop = Image.fromarray(np.clip(np.round(cropped), 0, 255).astype(np.uint8), mode="RGB")
    resized = pil_crop.resize((out_w, out_h), Image.Resampling.LANCZOS)
    _ = target_mode
    return np.asarray(resized, dtype=np.float32)


def _radial_feather_mask(h: int, w: int, start_r: float = 0.86) -> np.ndarray:
    y = (np.arange(h, dtype=np.float32) + 0.5) / (h * 0.5) - 1.0
    x = (np.arange(w, dtype=np.float32) + 0.5) / (w * 0.5) - 1.0
    yy, xx = np.meshgrid(y, x, indexing="ij")
    r = np.sqrt(xx * xx + yy * yy)
    return 1.0 - _smoothstep(start_r, 1.0, r)


def _soft_border_feather_mask(h: int, w: int, start_v: float = 0.88) -> np.ndarray:
    y = np.abs((np.arange(h, dtype=np.float32) + 0.5) / (h * 0.5) - 1.0)
    x = np.abs((np.arange(w, dtype=np.float32) + 0.5) / (w * 0.5) - 1.0)
    yy, xx = np.meshgrid(y, x, indexing="ij")
    edge_d = np.maximum(xx, yy)
    return 1.0 - _smoothstep(start_v, 1.0, edge_d)


def _vertical_beam_feather_mask(h: int, start_v: float = 0.78) -> np.ndarray:
    ny = np.abs((np.arange(h, dtype=np.float32) + 0.5) / (h * 0.5) - 1.0)
    mask_1d = 1.0 - _smoothstep(start_v, 1.0, ny)
    return mask_1d[:, np.newaxis]


def _wrap_horizontal_seamless(arr: np.ndarray, frac: float) -> np.ndarray:
    """C1-continuous horizontal wrap blend: exact match at x=0/W-1 with zero interior step."""
    if frac <= 0.0:
        return arr
    out = arr.copy()
    w = arr.shape[1]
    band = max(4, min(w // 3, int(round(w * frac))))
    u = np.linspace(1.0, 0.0, band, dtype=np.float32)
    t_left = 0.5 * (u * u * (3.0 - 2.0 * u))
    if arr.ndim == 3:
        t_left = t_left[np.newaxis, :, np.newaxis]
        t_right = t_left[:, ::-1, :]
    else:
        t_left = t_left[np.newaxis, :]
        t_right = t_left[:, ::-1]
    left_band = arr[:, :band]
    right_mirrored = arr[:, -band:][:, ::-1]
    right_band = arr[:, -band:]
    left_mirrored = arr[:, :band][:, ::-1]
    out[:, :band] = left_band * (1.0 - t_left) + right_mirrored * t_left
    out[:, -band:] = right_band * (1.0 - t_right) + left_mirrored * t_right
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


def _floodfill_exterior(passable: np.ndarray, all_four_edges: bool) -> np.ndarray:
    """BFS exterior floodfill across passable pixels starting from outer boundaries."""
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
    if all_four_edges:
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


def _smooth_binary_edge_alpha(inside_mask: np.ndarray, pixels: int = 2) -> np.ndarray:
    """Produce smooth 2px anti-aliased falloff around the inside/outside boundary."""
    alpha = inside_mask.astype(np.float32)
    cur = inside_mask.astype(np.float32)
    for _ in range(pixels):
        padded = np.pad(cur, 1, mode="edge")
        acc = np.zeros_like(cur)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                acc += padded[1 + dy : 1 + dy + cur.shape[0], 1 + dx : 1 + dx + cur.shape[1]]
        cur = acc / 9.0
    # Keep solid 1.0 inside opaque region, smooth softened falloff on outer 2px fringe
    return np.where(inside_mask, 1.0, cur * 0.92) * (alpha * 0.25 + 0.75 * (cur > 0.02))


def process_single_texture(
    src_path: Path,
    out_path: Path,
    w: int,
    h: int,
    crop_mode: str,
    mode: str,
    wrap_frac: float,
) -> Image.Image:
    raw_rgb = np.asarray(Image.open(src_path).convert("RGB"), dtype=np.float32)
    clean_rgb = _erase_flow_watermark(raw_rgb, mode)
    rgb = _crop_and_resize(clean_rgb, w, h, crop_mode, mode)

    if mode == "white_alpha_radial":
        lum = _compute_luminance(rgb)
        alpha = np.where(lum < 14.0, 0.0, (lum - 14.0) / (255.0 - 14.0))
        alpha *= _radial_feather_mask(h, w, start_r=0.86)
        rgba = np.full((h, w, 4), 255, dtype=np.uint8)
        rgba[:, :, 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
        result = Image.fromarray(rgba, mode="RGBA")

    elif mode == "white_alpha_soft_border":
        lum = _compute_luminance(rgb)
        alpha = np.where(lum < 14.0, 0.0, (lum - 14.0) / (255.0 - 14.0))
        alpha *= _soft_border_feather_mask(h, w, start_v=0.88)
        rgba = np.full((h, w, 4), 255, dtype=np.uint8)
        rgba[:, :, 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
        result = Image.fromarray(rgba, mode="RGBA")

    elif mode == "white_alpha_beam":
        rgb_wrap = _wrap_horizontal_seamless(rgb, frac=wrap_frac)
        lum = _compute_luminance(rgb_wrap)
        alpha = np.where(lum < 14.0, 0.0, (lum - 14.0) / (255.0 - 14.0))
        alpha *= _vertical_beam_feather_mask(h, start_v=0.78)
        rgba = np.full((h, w, 4), 255, dtype=np.uint8)
        rgba[:, :, 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
        result = Image.fromarray(rgba, mode="RGBA")

    elif mode == "black_core_beam":
        rgb_wrap = _wrap_horizontal_seamless(rgb, frac=wrap_frac)
        # Estimate corner charcoal color from top/bottom corner strips (~[24, 18, 18])
        corner_samples = np.concatenate(
            [
                rgb_wrap[:14, :40].reshape(-1, 3),
                rgb_wrap[:14, -40:].reshape(-1, 3),
                rgb_wrap[-14:, :40].reshape(-1, 3),
                rgb_wrap[-14:, -40:].reshape(-1, 3),
            ],
            axis=0,
        )
        bg_color = np.median(corner_samples, axis=0)
        color_dist = np.linalg.norm(rgb_wrap - bg_color, axis=2)

        # Flood-fill from top (y=0) & bottom (y=H-1) across pixels close to charcoal background (dist < 24)
        # Small 1px closing on non-bg prevents tiny pinholes in rim from leaking floodfill into inner core
        passable_bg = color_dist < 24.0
        # Seal 1px cracks in the crimson-white boundary before floodfill
        rim_sealed = _dilate_binary(~passable_bg, iters=1)
        outside_bg = _floodfill_exterior(~rim_sealed, all_four_edges=False)
        # Re-expand outer soft edge into charcoal region cleanly
        outside_bg = outside_bg | (passable_bg & _dilate_binary(outside_bg, iters=2))

        # Distance falloff across boundary for smooth 2-pixel anti-aliased edge
        inside_mask = ~outside_bg
        aa_alpha = inside_mask.astype(np.float32)
        blur1 = _smooth_binary_edge_alpha(inside_mask, pixels=2)
        aa_alpha = np.where(inside_mask, 1.0, blur1)

        # Subtle luminance falloff on soft crimson outer aura pixels while keeping enclosed inner core at 255
        lum = _compute_luminance(rgb_wrap)
        inner_pitch_core = inside_mask & (lum < 26.0)
        vert_fade = _vertical_beam_feather_mask(h, start_v=0.80)
        final_alpha = np.where(inner_pitch_core | (color_dist >= 28.0), 1.0, aa_alpha) * vert_fade

        # Deepen inner core slightly to crisp pitch black so non-additive Black Flash pops
        out_rgb = rgb_wrap.copy()
        out_rgb[inner_pitch_core] = np.clip(out_rgb[inner_pitch_core], 0.0, 6.0)

        rgba = np.zeros((h, w, 4), dtype=np.uint8)
        rgba[:, :, :3] = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
        rgba[:, :, 3] = np.clip(np.round(final_alpha * 255.0), 0, 255).astype(np.uint8)
        result = Image.fromarray(rgba, mode="RGBA")

    elif mode == "full_color_equirect":
        rgb_wrap = _wrap_horizontal_seamless(rgb, frac=wrap_frac)
        rgba = np.zeros((h, w, 4), dtype=np.uint8)
        rgba[:, :, :3] = np.clip(np.round(rgb_wrap), 0, 255).astype(np.uint8)
        rgba[:, :, 3] = 255
        result = Image.fromarray(rgba, mode="RGBA")

    elif mode == "black_hole_halo":
        lum = _compute_luminance(rgb)
        # Flood-fill outside pure-black pixels from 4 outer edges/corners (lum < 12)
        barrier_sealed = _dilate_binary(lum >= 12.0, iters=1)
        outside_bg = _floodfill_exterior(~barrier_sealed, all_four_edges=True)

        y = (np.arange(h, dtype=np.float32) + 0.5) / (h * 0.5) - 1.0
        x = (np.arange(w, dtype=np.float32) + 0.5) / (w * 0.5) - 1.0
        yy, xx = np.meshgrid(y, x, indexing="ij")
        r = np.sqrt(xx * xx + yy * yy)

        interior_orb = (~outside_bg) & (r < 0.42) & (lum < 26.0)
        halo_alpha = np.where(lum < 10.0, 0.0, np.clip((lum - 10.0) / 170.0, 0.0, 1.0))
        alpha = np.where(interior_orb, 1.0, np.where(outside_bg, 0.0, halo_alpha))
        alpha *= _radial_feather_mask(h, w, start_r=0.86)

        out_rgb = rgb.copy()
        out_rgb[interior_orb] = 0.0

        rgba = np.zeros((h, w, 4), dtype=np.uint8)
        rgba[:, :, :3] = np.clip(np.round(out_rgb), 0, 255).astype(np.uint8)
        rgba[:, :, 3] = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
        result = Image.fromarray(rgba, mode="RGBA")

    else:
        raise ValueError(f"Unsupported mode: {mode}")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    result.save(out_path, format="PNG")
    return result


def resolve_source_path(idx: int, target_name: str, exact_src_name: str) -> Optional[Path]:
    # 1. Exact source file in .user_uploaded folder
    if DEFAULT_UPLOADED_DIR.exists():
        cand = DEFAULT_UPLOADED_DIR / exact_src_name
        if cand.exists():
            return cand
    # 2. Fallback lookup in local raw/ folder
    if RAW_DIR.exists():
        stem_target = Path(target_name).stem.lower()
        accepted_stems = {stem_target, str(idx), f"{idx:02d}", f"{idx}_{stem_target}", Path(exact_src_name).stem.lower()}
        for p in RAW_DIR.iterdir():
            if p.is_file() and p.suffix.lower() in SUPPORTED_EXTS and p.stem.lower() in accepted_stems:
                return p
    return None


def make_checkerboard(w: int, h: int, tile: int = 16) -> Image.Image:
    yy, xx = np.meshgrid(np.arange(h) // tile, np.arange(w) // tile, indexing="ij")
    dark = ((xx + yy) % 2) == 0
    bg = np.empty((h, w, 3), dtype=np.uint8)
    bg[dark] = (32, 36, 46)
    bg[~dark] = (46, 52, 66)
    return Image.fromarray(bg, mode="RGB")


def render_contact_sheet(processed: Dict[str, Image.Image]) -> None:
    """Render 13 processed PNGs over dark grey checkerboard + 3 tinted swatches."""
    cols = 4
    rows = 4  # 13 textures in slots 0..12, plus 3 sample color swatches (Blue/Red/Purple) in slots 13..15!
    cell_w, cell_h = 440, 340
    pad = 18
    header_h = 60
    sheet_w = pad + cols * (cell_w + pad)
    sheet_h = header_h + pad + rows * (cell_h + pad)

    sheet = Image.new("RGB", (sheet_w, sheet_h), (12, 15, 22))
    draw = ImageDraw.Draw(sheet)
    draw.text((pad, 18), "Gojo & Black Flash VFX Pack — 13 Processed Transparent PNGs + Tint Verification", fill=(236, 242, 250))

    for i, (idx, fname, _, tw, th, _, mode, _) in enumerate(TEXTURE_SPECS):
        r, c = i // cols, i % cols
        x0 = pad + c * (cell_w + pad)
        y0 = header_h + pad + r * (cell_h + pad)
        draw.rectangle([x0, y0, x0 + cell_w, y0 + cell_h], fill=(22, 26, 36), outline=(62, 74, 98))
        draw.text((x0 + 10, y0 + 8), f"#{idx:02d} {fname} ({tw}x{th})", fill=(248, 250, 252))
        draw.text((x0 + 10, y0 + cell_h - 24), f"Mode: {mode}", fill=(148, 163, 184))

        if fname not in processed:
            draw.text((x0 + 130, y0 + 160), "[MISSING SOURCE]", fill=(248, 113, 113))
            continue

        tex = processed[fname]
        box_w, box_h = cell_w - 24, cell_h - 70
        scale = min(box_w / tex.width, box_h / tex.height)
        dw, dh = max(1, int(tex.width * scale)), max(1, int(tex.height * scale))
        disp = tex.resize((dw, dh), Image.Resampling.LANCZOS)

        checker = make_checkerboard(dw, dh)
        checker.paste(disp, (0, 0), disp)
        px = x0 + (cell_w - dw) // 2
        py = y0 + 34 + (box_h - dh) // 2
        sheet.paste(checker, (px, py))

    # Fill slots 13, 14, 15 cleanly with 3 tinted White-Alpha sample previews (Blue, Red, Purple)
    swatches = [
        ("Tint Test: Lapse Blue #0066FF", "Ptc_ShockRingSharp.png", "Ptc_PlasmaOrb.png", (0, 102, 255)),
        ("Tint Test: Reversal Red #EF4444", "Ptc_ImpactStar4.png", "Ptc_SoftGlowOrb.png", (239, 68, 68)),
        ("Tint Test: Hollow Purple #9333EA", "Beam_VoidSmoke.png", "FX_SpaceShatter.png", (147, 51, 234)),
    ]
    for s_idx, (title, tex_a, tex_b, rgb_tint) in enumerate(swatches):
        slot = 13 + s_idx
        r, c = slot // cols, slot % cols
        x0 = pad + c * (cell_w + pad)
        y0 = header_h + pad + r * (cell_h + pad)
        draw.rectangle([x0, y0, x0 + cell_w, y0 + cell_h], fill=(22, 26, 36), outline=(88, 102, 138))
        draw.text((x0 + 10, y0 + 8), title, fill=(248, 250, 252))

        half_w = (cell_w - 36) // 2
        sub_h = cell_h - 68
        for sub_i, tex_name in enumerate((tex_a, tex_b)):
            if tex_name not in processed:
                continue
            src_img = processed[tex_name]
            sc = min(half_w / src_img.width, sub_h / src_img.height)
            dw, dh = max(1, int(src_img.width * sc)), max(1, int(src_img.height * sc))
            resized = src_img.resize((dw, dh), Image.Resampling.LANCZOS)
            arr = np.asarray(resized, dtype=np.float32)
            arr[:, :, 0] *= rgb_tint[0] / 255.0
            arr[:, :, 1] *= rgb_tint[1] / 255.0
            arr[:, :, 2] *= rgb_tint[2] / 255.0
            tinted = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), mode="RGBA")
            chk = make_checkerboard(dw, dh)
            chk.paste(tinted, (0, 0), tinted)
            sx = x0 + 12 + sub_i * (half_w + 12) + (half_w - dw) // 2
            sy = y0 + 38 + (sub_h - dh) // 2
            sheet.paste(chk, (sx, sy))
            draw.text((x0 + 12 + sub_i * (half_w + 12), y0 + cell_h - 24), tex_name.replace(".png", ""), fill=(165, 180, 202))

    sheet.save(PREVIEW_SHEET_PATH, format="PNG")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    processed: Dict[str, Image.Image] = {}
    missing: List[str] = []

    for idx, fname, exact_src, w, h, crop_mode, mode, wrap_frac in TEXTURE_SPECS:
        src = resolve_source_path(idx, fname, exact_src)
        if src is None:
            missing.append(f"#{idx:02d} {fname} ({exact_src})")
            continue
        out_path = OUT_DIR / fname
        img = process_single_texture(src, out_path, w, h, crop_mode, mode, wrap_frac)
        processed[fname] = img
        arr = np.asarray(img)
        edge_max_a = int(max(arr[0, :, 3].max(), arr[-1, :, 3].max(), arr[:, 0, 3].max(), arr[:, -1, 3].max()))
        print(f"[OK] #{idx:02d} {fname:28s} {img.size} mode={mode:22s} edge_max_alpha={edge_max_a}")

    render_contact_sheet(processed)
    print(f"[OK] Saved contact sheet -> {PREVIEW_SHEET_PATH}")

    if missing:
        print("\n[WARN] Missing sources:")
        for m in missing:
            print(f"  - {m}")


if __name__ == "__main__":
    main()
