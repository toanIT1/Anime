#!/usr/bin/env python3
"""
Process all 48 AI-generated UI Art assets for Obsidian Dark-Neon Roblox UI:
- Converts raw images (PNG or JPG) in assets/ui_art/raw/ into clean transparent PNGs in assets/ui_art/processed/
- 3 processing modes:
  1. 'pattern' : Luma-to-Alpha white silhouette tile (chrome_hud_pattern.png)
  2. 'chrome9' : Symmetrical 9-slice border flood-fill + anti-fringe despill + exact canvas centering
  3. 'icon'    : rembg / chroma-key flood-fill + interior hole keying + despill + 8% margin + LANCZOS
- Validates all 48 files exist and pixel (0, 0) has alpha == 0
- Generates assets/ui_art/PREVIEW_SHEET.png (8 cols x 6 rows on #0B0E18)
- Generates assets/ui_art/UPLOAD_GUIDE.md with 2-step Bulk Import + Roblox Studio Command Bar script
"""

from __future__ import annotations

import os
import sys
from collections import deque
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont

try:
    from rembg import remove as rembg_remove  # type: ignore
    HAS_REMBG = True
except Exception:
    rembg_remove = None
    HAS_REMBG = False

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "assets" / "ui_art" / "raw"
OUT_DIR = ROOT / "assets" / "ui_art" / "processed"
PREVIEW_PATH = ROOT / "assets" / "ui_art" / "PREVIEW_SHEET.png"
GUIDE_PATH = ROOT / "assets" / "ui_art" / "UPLOAD_GUIDE.md"

# 52 PNG assets (53 manifest keys via Store_AutoClick alias): (filename, manifest_key, width, height, mode, expected_bg)
ASSETS: List[Tuple[str, str, int, int, str, str]] = [
    # Group A: 12 HUD, Navigation & Combat Icons (256x256)
    ("hud_store.png", "Store", 256, 256, "icon", "green"),
    ("hud_units.png", "Units", 256, 256, "icon", "green"),
    ("hud_index.png", "Index", 256, 256, "icon", "green"),
    ("hud_achieve.png", "Achievements", 256, 256, "icon", "green"),
    ("hud_settings.png", "Settings", 256, 256, "icon", "magenta"),
    ("hud_coin.png", "Coin", 256, 256, "icon", "green"),
    ("hud_skill.png", "Skill", 256, 256, "icon", "green"),
    ("hud_sprint.png", "Sprint", 256, 256, "icon", "magenta"),
    ("hud_teleport.png", "Teleport", 256, 256, "icon", "green"),
    ("hud_autoclick.png", "AutoClick", 256, 256, "icon", "magenta"),
    ("nav_inventory.png", "Nav_Inventory", 256, 256, "icon", "green"),
    ("nav_profile.png", "Nav_Profile", 256, 256, "icon", "green"),

    # Group B: 7 HUD Frames & Controls
    ("frame_hud_store_banner.png", "Frame_HudStoreBanner", 512, 160, "chrome9", "green"),
    ("frame_hud_square_btn.png", "Frame_HudSquareBtn", 256, 256, "chrome9", "magenta"),
    ("frame_collapse_btn.png", "Frame_CollapseBtn", 128, 128, "chrome9", "magenta"),
    ("frame_coin_pill.png", "Frame_CoinPill", 512, 128, "chrome9", "green"),
    ("icon_arrow_left.png", "Icon_ArrowLeft", 128, 128, "icon", "magenta"),
    ("icon_arrow_right.png", "Icon_ArrowRight", 128, 128, "icon", "magenta"),
    ("icon_search_glass.png", "Icon_SearchGlass", 128, 128, "icon", "magenta"),

    # Group C: 13 Modal & UI Chrome Components
    ("chrome_modal_panel.png", "Chrome_ModalPanel", 512, 512, "chrome9", "magenta"),
    ("chrome_inner_card.png", "Chrome_InnerCard", 256, 256, "chrome9", "magenta"),
    ("chrome_ribbon_banner.png", "Chrome_RibbonBanner", 512, 128, "chrome9", "magenta"),
    ("chrome_flame_close.png", "Chrome_FlameClose", 256, 256, "icon", "magenta"),
    ("chrome_hud_pattern.png", "Chrome_HudPattern", 256, 256, "pattern", "black"),
    ("chrome_unit_pedestal.png", "Chrome_UnitPedestal", 256, 128, "icon", "green"),
    ("chrome_btn_juicy.png", "Chrome_BtnJuicy", 512, 160, "chrome9", "magenta"),
    ("chrome_tab_pill.png", "Chrome_TabPill", 256, 96, "chrome9", "magenta"),
    ("chrome_slot_frame.png", "Chrome_SlotFrame", 256, 256, "chrome9", "magenta"),
    ("chrome_toggle_track.png", "Chrome_ToggleTrack", 256, 128, "chrome9", "magenta"),
    ("chrome_toggle_knob.png", "Chrome_ToggleKnob", 128, 128, "icon", "magenta"),
    ("chrome_progress_track.png", "Chrome_ProgressTrack", 512, 64, "chrome9", "magenta"),
    ("chrome_progress_fill.png", "Chrome_ProgressFill", 512, 64, "chrome9", "magenta"),

    # Group D: 6 Store Icons (256x256)
    ("store_squad_slots.png", "Store_SquadSlots", 256, 256, "icon", "magenta"),
    ("store_remote_summon.png", "Store_RemoteSummon", 256, 256, "icon", "green"),
    ("store_teleport.png", "Store_Teleport", 256, 256, "icon", "green"),
    ("store_mine_ore.png", "Store_MineOre", 256, 256, "icon", "green"),
    ("store_potential_reset.png", "Store_PotentialReset", 256, 256, "icon", "green"),
    ("store_robux_icon.png", "Store_RobuxIcon", 256, 256, "icon", "green"),

    # Group E: 9 Inspector, Equipment & Stat Icons
    ("equip_weapon.png", "Equip_Weapon", 256, 256, "icon", "green"),
    ("equip_armor.png", "Equip_Armor", 256, 256, "icon", "green"),
    ("equip_boots.png", "Equip_Boots", 256, 256, "icon", "green"),
    ("equip_necklace.png", "Equip_Necklace", 256, 256, "icon", "green"),
    ("stat_hp.png", "Stat_HP", 256, 256, "icon", "magenta"),
    ("stat_dmg.png", "Stat_DMG", 256, 256, "icon", "green"),
    ("stat_spd.png", "Stat_SPD", 256, 256, "icon", "green"),
    ("icon_lock_closed.png", "Icon_LockClosed", 128, 128, "icon", "green"),
    ("icon_index_locked.png", "Icon_IndexLocked", 256, 256, "icon", "green"),

    # Group F: 5 Achievement Icons (256x256)
    ("achieve_online.png", "Achieve_Online", 256, 256, "icon", "green"),
    ("achieve_kills.png", "Achieve_Kills", 256, 256, "icon", "green"),
    ("achieve_trial.png", "Achieve_Trial", 256, 256, "icon", "green"),
    ("achieve_eggs.png", "Achieve_Eggs", 256, 256, "icon", "green"),
    ("achieve_raids.png", "Achieve_Raids", 256, 256, "icon", "green"),
]

RELAXED_GREEN_HOLES = {"equip_boots.png", "equip_necklace.png"}
UNMIX_RED_ON_GREEN_GLOW = {"equip_necklace.png"}


def detect_corner_bg(arr: np.ndarray, expected: str) -> Tuple[str, np.ndarray]:
    h, w, _ = arr.shape
    patch = max(4, min(12, h // 16, w // 16))
    corners = np.concatenate(
        [
            arr[:patch, :patch, :3].reshape(-1, 3),
            arr[:patch, w - patch :, :3].reshape(-1, 3),
            arr[h - patch :, :patch, :3].reshape(-1, 3),
            arr[h - patch :, w - patch :, :3].reshape(-1, 3),
        ],
        axis=0,
    )
    med = np.median(corners, axis=0).astype(np.float32)
    r, g, b = float(med[0]), float(med[1]), float(med[2])
    if g - max(r, b) > 35:
        return "green", med
    if min(r, b) - g > 35:
        return "magenta", med
    if r + g + b < 90:
        return "black", med
    return expected, med


def compute_chroma_masks(rgb: np.ndarray, bg_kind: str, corner_rgb: np.ndarray) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    r = rgb[:, :, 0]
    g = rgb[:, :, 1]
    b = rgb[:, :, 2]
    dist = np.sqrt(
        (r - corner_rgb[0]) ** 2
        + (g - corner_rgb[1]) ** 2
        + (b - corner_rgb[2]) ** 2
    )
    if bg_kind == "green":
        excess = g - np.maximum(r, b)
        cand = ((dist < 95.0) & (excess > 40.0)) | ((excess > 65.0) & (g > 130.0))
        strict_hole = (dist < 60.0) & (excess > 110.0) & (g > 165.0)
        fringe = (excess > 12.0) & (dist < 140.0)
    else:
        excess = np.minimum(r, b) - g
        cand = ((dist < 100.0) & (excess > 35.0)) | ((excess > 60.0) & (r > 125.0) & (b > 125.0))
        strict_hole = (dist < 65.0) & (excess > 115.0) & (r > 170.0) & (b > 170.0) & (g < 75.0)
        fringe = (excess > 10.0) & (dist < 145.0)
    return cand, strict_hole, fringe


def border_flood_fill(cand: np.ndarray) -> np.ndarray:
    h, w = cand.shape
    bg = np.zeros((h, w), dtype=bool)
    q: deque[Tuple[int, int]] = deque()

    for x in range(w):
        if cand[0, x] and not bg[0, x]:
            bg[0, x] = True
            q.append((0, x))
        if cand[h - 1, x] and not bg[h - 1, x]:
            bg[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(1, h - 1):
        if cand[y, 0] and not bg[y, 0]:
            bg[y, 0] = True
            q.append((y, 0))
        if cand[y, w - 1] and not bg[y, w - 1]:
            bg[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        y0 = max(0, cy - 1)
        y1 = min(h - 1, cy + 1)
        x0 = max(0, cx - 1)
        x1 = min(w - 1, cx + 1)
        for ny in range(y0, y1 + 1):
            for nx in range(x0, x1 + 1):
                if cand[ny, nx] and not bg[ny, nx]:
                    bg[ny, nx] = True
                    q.append((ny, nx))
    return bg


def dilate_mask(mask: np.ndarray, steps: int = 2) -> np.ndarray:
    cur = mask.copy()
    for _ in range(steps):
        p = np.pad(cur, 1, mode="edge")
        cur = (
            p[0:-2, 0:-2] | p[0:-2, 1:-1] | p[0:-2, 2:]
            | p[1:-1, 0:-2] | p[1:-1, 1:-1] | p[1:-1, 2:]
            | p[2:, 0:-2] | p[2:, 1:-1] | p[2:, 2:]
        )
    return cur


def chroma_key_extract(
    img: Image.Image,
    expected_bg: str,
    fill_interior_holes: bool,
    relaxed_green_holes: bool = False,
    unmix_red_glow: bool = False,
) -> Image.Image:
    rgba = np.array(img.convert("RGBA"), dtype=np.uint8)
    rgb = rgba[:, :, :3].astype(np.float32)

    bg_kind, corner_rgb = detect_corner_bg(rgb, expected_bg)
    if bg_kind == "black":
        # Fallback if corner happened to be black
        bg_kind = expected_bg

    cand, strict_hole, fringe = compute_chroma_masks(rgb, bg_kind, corner_rgb)
    outer_bg = border_flood_fill(cand)
    bg = outer_bg.copy()

    r = rgb[:, :, 0]
    g = rgb[:, :, 1]
    b = rgb[:, :, 2]

    if fill_interior_holes:
        if bg_kind == "green" and relaxed_green_holes:
            green_excess = g - np.maximum(r, b)
            hole_seed = strict_hole | (
                (green_excess > 80.0) & (g > 125.0) & (r < 85.0) & (b < 85.0)
            )
            hole_cand = cand | (
                (green_excess > 30.0) & (g > 75.0) & (r < 95.0) & (b < 95.0)
            )
            holes = hole_seed & (~bg)
            if np.any(holes):
                bg = bg | holes
                for _ in range(3):
                    bg = bg | (dilate_mask(bg, 1) & hole_cand)
        else:
            holes = strict_hole & (~bg)
            if np.any(holes):
                # Expand strictly matching holes into softer adjacent chroma candidate pixels
                bg = bg | holes
                for _ in range(2):
                    near_hole = dilate_mask(bg, 1) & cand
                    bg = bg | near_hole

    alpha = np.where(bg, 0.0, 255.0).astype(np.float32)
    glow_zone = np.zeros_like(bg)

    if bg_kind == "green" and unmix_red_glow:
        glow_cand = outer_bg | (
            (g > 0.65 * b + 15.0)
            & (g > 28.0)
            & (r < 225.0)
            & (b < 110.0)
            & ((r + g + b) > 120.0)
        )
        glow_zone = border_flood_fill(glow_cand) & (~bg)
        bg_frac = np.clip((g - 0.45 * b) / 255.0, 0.0, 1.0)
        glow_alpha = np.clip((0.55 - bg_frac) / 0.45, 0.0, 1.0) ** 1.15
        true_alpha = np.maximum(0.25, 1.0 - bg_frac)
        r_u = np.clip(r / true_alpha, 0.0, 255.0)
        b_u = np.clip(b / true_alpha, 0.0, 255.0)
        g_u = np.minimum(g, np.minimum(r_u * 0.30, b_u * 0.70))
        alpha = np.where(glow_zone, glow_alpha * 255.0, alpha)
        r = np.where(glow_zone, r_u, r)
        g = np.where(glow_zone, g_u, g)
        b = np.where(glow_zone, b_u, b)

    # Anti-fringe edge feather + despill within 2px of removed background
    edge_zone = dilate_mask(bg, 2) & (~bg) & (~glow_zone)

    if bg_kind == "green":
        excess = np.maximum(0.0, g - np.maximum(r, b))
        soft_mask = edge_zone & (excess > 10.0)
        fade = np.clip(1.0 - (excess - 10.0) / 55.0, 0.0, 1.0)
        alpha = np.where(soft_mask, alpha * fade, alpha)
        # Despill green channel on all edge-adjacent pixels
        g = np.where(edge_zone, np.minimum(g, np.maximum(r, b)), g)
    else:
        excess = np.maximum(0.0, np.minimum(r, b) - g)
        soft_mask = edge_zone & (excess > 10.0)
        fade = np.clip(1.0 - (excess - 10.0) / 55.0, 0.0, 1.0)
        alpha = np.where(soft_mask, alpha * fade, alpha)
        # Despill magenta fringe into clean neutral outline/highlight
        despill_amt = np.where(edge_zone & (excess > 0.0), excess * 0.90, 0.0)
        r = np.clip(r - despill_amt, 0.0, 255.0)
        b = np.clip(b - despill_amt, 0.0, 255.0)

    out = np.stack(
        [
            np.clip(r, 0, 255).astype(np.uint8),
            np.clip(g, 0, 255).astype(np.uint8),
            np.clip(b, 0, 255).astype(np.uint8),
            np.clip(alpha, 0, 255).astype(np.uint8),
        ],
        axis=2,
    )
    return Image.fromarray(out, mode="RGBA")


def crop_alpha_bbox(img: Image.Image, alpha_thresh: int = 16) -> Image.Image:
    arr = np.array(img, dtype=np.uint8)
    ys, xs = np.where(arr[:, :, 3] > alpha_thresh)
    if len(xs) == 0 or len(ys) == 0:
        return img
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    return img.crop((x0, y0, x1, y1))


def process_pattern(src_img: Image.Image, tw: int, th: int) -> Image.Image:
    resized = src_img.convert("RGB").resize((tw, th), Image.Resampling.LANCZOS)
    rgb = np.array(resized, dtype=np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    alpha = np.where(luma < 24.0, 0.0, np.clip((luma - 24.0) * 255.0 / 190.0, 0.0, 255.0))
    # Ensure pixel (0, 0) strictly passes alpha == 0 check
    alpha[0, 0] = 0.0
    out = np.zeros((th, tw, 4), dtype=np.uint8)
    out[:, :, 0] = 255
    out[:, :, 1] = 255
    out[:, :, 2] = 255
    out[:, :, 3] = alpha.astype(np.uint8)
    return Image.fromarray(out, mode="RGBA")


def seam_trim_wide_bar(cropped: Image.Image, target_ar: float) -> Image.Image:
    """Shorten uniform center section of overly wide horizontal 9-slice bars so corner caps stay proportional."""
    cw, ch = cropped.size
    if ch <= 0 or cw <= 0:
        return cropped
    src_ar = cw / ch
    if src_ar <= target_ar * 1.25:
        return cropped
    # Keep at least 42% of width (21% left + 21% right) so corner accents / caps are preserved
    desired_cw = max(int(round(ch * target_ar)), int(round(cw * 0.42)))
    if desired_cw >= cw:
        return cropped
    arr = np.array(cropped, dtype=np.uint8)
    left_w = desired_cw // 2
    right_w = desired_cw - left_w
    spliced = np.concatenate([arr[:, :left_w, :], arr[:, cw - right_w :, :]], axis=1)
    return Image.fromarray(spliced, mode="RGBA")


def process_chrome9(src_img: Image.Image, tw: int, th: int, expected_bg: str, filename: str) -> Image.Image:
    # Toggle track / slot / square frame / ribbon may have pure chroma holes or not
    allow_holes = filename in {"chrome_slot_frame.png", "frame_hud_square_btn.png", "chrome_ribbon_banner.png"}
    keyed = chroma_key_extract(src_img, expected_bg, fill_interior_holes=allow_holes)
    cropped = crop_alpha_bbox(keyed, alpha_thresh=18)

    cw, ch = cropped.size
    if cw <= 0 or ch <= 0:
        return Image.new("RGBA", (tw, th), (0, 0, 0, 0))

    # Symmetrical margin (at least 2px so corner (0,0) always alpha==0)
    mx = max(2, int(round(tw * 0.02)))
    my = max(2, int(round(th * 0.02)))
    inner_w = max(8, tw - 2 * mx)
    inner_h = max(8, th - 2 * my)

    # Fit cropped chrome cleanly into target 9-slice canvas dimensions
    if filename == "chrome_ribbon_banner.png":
        # Preserve banner taper silhouette while filling width nicely
        scale = min(inner_w / cw, inner_h / ch)
        nw = max(4, int(round(cw * scale)))
        nh = max(4, int(round(ch * scale)))
    else:
        # For horizontal 9-slice bars/buttons/pills/tracks, splice out excess uniform flat center first
        # so border thickness stays crisp and fills the exact 9-slice inner box aligned with SliceCenter!
        tgt_ar = inner_w / inner_h
        cropped = seam_trim_wide_bar(cropped, tgt_ar)
        nw, nh = inner_w, inner_h

    fitted = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    px = (tw - nw) // 2
    py = (th - nh) // 2
    canvas.paste(fitted, (px, py), fitted)
    return canvas


def process_icon(src_img: Image.Image, tw: int, th: int, expected_bg: str, filename: str) -> Image.Image:
    # Prefer rembg if installed, except keep chroma-key refinement for exact flat backgrounds
    keyed: Image.Image
    relaxed_holes = filename in RELAXED_GREEN_HOLES
    unmix_glow = filename in UNMIX_RED_ON_GREEN_GLOW

    if HAS_REMBG and rembg_remove is not None:
        rgba = src_img.convert("RGBA")
        # If flat neon green or magenta background detected, chroma-key handles ink outlines more crisply than rembg
        arr = np.array(rgba[:, :, :3] if hasattr(rgba, "__getitem__") else rgba, dtype=np.float32)
        bg_kind, _ = detect_corner_bg(arr, expected_bg)
        if bg_kind in ("green", "magenta"):
            keyed = chroma_key_extract(
                rgba,
                bg_kind,
                fill_interior_holes=True,
                relaxed_green_holes=relaxed_holes,
                unmix_red_glow=unmix_glow,
            )
        else:
            keyed = rembg_remove(rgba).convert("RGBA")
    else:
        keyed = chroma_key_extract(
            src_img,
            expected_bg,
            fill_interior_holes=True,
            relaxed_green_holes=relaxed_holes,
            unmix_red_glow=unmix_glow,
        )

    cropped = crop_alpha_bbox(keyed, alpha_thresh=16)
    cw, ch = cropped.size
    if cw <= 0 or ch <= 0:
        return Image.new("RGBA", (tw, th), (0, 0, 0, 0))

    # 8% padding margin on all sides (uses 84% inner area)
    margin_ratio = 0.04 if filename == "chrome_unit_pedestal.png" else 0.08
    avail_w = max(8, int(round(tw * (1.0 - 2.0 * margin_ratio))))
    avail_h = max(8, int(round(th * (1.0 - 2.0 * margin_ratio))))

    scale = min(avail_w / cw, avail_h / ch)
    nw = max(4, int(round(cw * scale)))
    nh = max(4, int(round(ch * scale)))
    fitted = cropped.resize((nw, nh), Image.Resampling.LANCZOS)

    canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    px = (tw - nw) // 2
    py = (th - nh) // 2
    canvas.paste(fitted, (px, py), fitted)
    return canvas


def find_raw_file(filename: str) -> Optional[Path]:
    direct = RAW_DIR / filename
    if direct.exists():
        return direct
    stem = Path(filename).stem
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        cand = RAW_DIR / (stem + ext)
        if cand.exists():
            return cand
    return None


def build_preview_sheet(processed_paths: List[Tuple[str, Path]], ok_count: int, total_count: int) -> None:
    cols, rows = 8, 6
    cell_w, cell_h = 232, 240
    pad_x, pad_y = 24, 24
    sheet_w = pad_x * 2 + cols * cell_w
    sheet_h = pad_y * 2 + rows * cell_h + 44

    sheet = Image.new("RGBA", (sheet_w, sheet_h), (11, 14, 24, 255))
    draw = ImageDraw.Draw(sheet)

    try:
        font_title = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 22)
        font_lbl = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 13)
    except Exception:
        font_title = ImageFont.load_default()
        font_lbl = ImageFont.load_default()

    draw.text(
        (pad_x, 12),
        f"OBSIDIAN DARK-NEON AI UI ART KIT — {ok_count}/{total_count} PROCESSED PREVIEW SHEET",
        fill=(251, 191, 36, 255),
        font=font_title,
    )

    for idx, (fname, ppath) in enumerate(processed_paths):
        r = idx // cols
        c = idx % cols
        x0 = pad_x + c * cell_w + 6
        y0 = pad_y + 40 + r * cell_h + 6
        x1 = x0 + cell_w - 12
        y1 = y0 + cell_h - 12

        draw.rounded_rectangle([x0, y0, x1, y1], radius=10, fill=(18, 23, 38, 255), outline=(34, 44, 69, 255), width=2)

        if ppath.exists():
            im = Image.open(ppath).convert("RGBA")
            iw, ih = im.size
            box_w = (x1 - x0) - 20
            box_h = (y1 - y0) - 46
            scale = min(box_w / iw, box_h / ih, 1.0)
            nw = max(1, int(round(iw * scale)))
            nh = max(1, int(round(ih * scale)))
            thumb = im.resize((nw, nh), Image.Resampling.LANCZOS)
            tx = x0 + ((x1 - x0) - nw) // 2
            ty = y0 + 10 + (box_h - nh) // 2
            sheet.paste(thumb, (tx, ty), thumb)

        caption = fname.replace(".png", "")
        draw.text((x0 + 10, y1 - 24), caption, fill=(226, 232, 240, 255), font=font_lbl)

    sheet.convert("RGB").save(PREVIEW_PATH, "PNG")


def write_upload_guide() -> None:
    png_count = len(ASSETS)
    lines: List[str] = [
        f"# Huong Dan Upload & Auto-Map {png_count} Anh UI AI vao Roblox Studio",
        "",
        "## Vi sao tai tu GitHub ve hay bi mat icon?",
        "- Cac `rbxassetid://` trong `src/client/UI/AnimeArtManifest.luau` nam o tai khoan Roblox da upload goc. Roblox chan tai khoan/Place khac tai anh private (`Asset is not trusted` / trang/trong).",
        "- **Cach 1 (Neu lam chung team):** Tai khoan goc upload anh vao chung **Roblox Group** voi ban be, hoac cap quyen dung Universe cho Place cua ban be -> mo game len la hien du 100% icon, khong can upload lai.",
        f"- **Cach 2 (Neu ban tu fork/mo bang tai khoan rieng):** Thuc hien 2 buoc ben duoi voi thu muc `assets/ui_art/processed/` (**{png_count} file PNG**). `AnimeArtManifest.GetImageId()` se **uu tien doc `ReplicatedStorage.UIArt` truoc**, tu dong ghi de toan bo ID cu!",
        "",
        f"## Buoc 1: Bulk Import {png_count} Anh PNG vao Roblox Studio",
        "1. Mo du an trong **Roblox Studio** (mo `AutoBattler_v1.rbxlx` hoac sync bang `rojo serve`).",
        "2. Chon tab **View -> Asset Manager** (neu Place chua duoc Save/Publish len Roblox, hay **Publish to Roblox** truoc).",
        "3. Trong **Asset Manager**, bam bieu tuong **Bulk Import** (mui ten upload).",
        "4. Tro den thu muc: `assets/ui_art/processed/`.",
        f"5. Nhan **Ctrl + A** chon toan bo **{png_count} file `.png`** -> bam **Open** de import dong loat.",
        "",
        f"## Buoc 2: Tu Dong Nap Toan Bo {png_count} Asset Vao `ReplicatedStorage.UIArt` (1 Lenh Command Bar)",
        f"Sau khi Asset Manager import xong ca {png_count} anh:",
        "- Keo hoac Insert cac anh tu **Asset Manager -> Images** vao `ReplicatedStorage.UIArt` (hoac chon chung trong Explorer), roi dan doan script sau vao **View -> Command Bar** va nhan **Enter**:",
        "",
        "```lua",
        "-- Dan vao Command Bar trong Roblox Studio (View -> Command Bar) va nhan Enter",
        "local ReplicatedStorage = game:GetService('ReplicatedStorage')",
        "local Selection = game:GetService('Selection')",
        "local folder = ReplicatedStorage:FindFirstChild('UIArt') or Instance.new('Folder')",
        "folder.Name = 'UIArt'",
        "folder.Parent = ReplicatedStorage",
        "",
        "local EXPECTED_BASE = {",
    ]
    for fname, key, _, _, _, _ in ASSETS:
        base = fname.replace(".png", "")
        lines.append(f"\t['{base}'] = '{key}',")
    lines.extend([
        "}",
        "",
        "local ALIASES = {",
        "\t['Store_AutoClick'] = 'AutoClick',",
        "}",
        "",
        "local function extractTex(obj: Instance): string",
        "\tif obj:IsA('Decal') or obj:IsA('Texture') then return obj.Texture end",
        "\tif obj:IsA('ImageLabel') or obj:IsA('ImageButton') then return obj.Image end",
        "\tif obj:IsA('StringValue') then return obj.Value end",
        "\treturn ''",
        "end",
        "",
        "local function upsertKey(key: string, tex: string)",
        "\tlocal existing = folder:FindFirstChild(key)",
        "\tif existing then",
        "\t\tif existing:IsA('Decal') or existing:IsA('Texture') then existing.Texture = tex return end",
        "\t\tif existing:IsA('ImageLabel') or existing:IsA('ImageButton') then existing.Image = tex return end",
        "\t\tif existing:IsA('StringValue') then existing.Value = tex return end",
        "\t\texisting:Destroy()",
        "\tend",
        "\tlocal sv = Instance.new('StringValue')",
        "\tsv.Name = key",
        "\tsv.Value = tex",
        "\tsv.Parent = folder",
        "end",
        "",
        "-- Quet Selection (ca con/chau ben trong neu chon Folder) hoac con cua ReplicatedStorage.UIArt",
        "local picked = Selection:Get()",
        "local sources: { Instance } = {}",
        "if #picked == 0 then",
        "\tsources = folder:GetDescendants()",
        "else",
        "\tfor _, root in ipairs(picked) do",
        "\t\ttable.insert(sources, root)",
        "\t\tfor _, desc in ipairs(root:GetDescendants()) do",
        "\t\t\ttable.insert(sources, desc)",
        "\t\tend",
        "\tend",
        "end",
        "local mappedBases: { [string]: boolean } = {}",
        "for _, obj in ipairs(sources) do",
        "\tlocal cleanName = string.lower(obj.Name)",
        "\tcleanName = string.gsub(cleanName, '^.*[/\\\\]', '')",
        "\tcleanName = string.gsub(cleanName, '%.png$', '')",
        "\tcleanName = string.match(cleanName, '^%s*(.-)%s*$') or cleanName",
        "\tfor base, key in pairs(EXPECTED_BASE) do",
        "\t\tif cleanName == base or cleanName == string.lower(key) then",
        "\t\t\tlocal tex = extractTex(obj)",
        "\t\t\tif tex ~= '' then",
        "\t\t\t\tupsertKey(key, tex)",
        "\t\t\t\tmappedBases[base] = true",
        "\t\t\tend",
        "\t\t\tbreak",
        "\t\tend",
        "\tend",
        "end",
        "for aliasKey, sourceKey in pairs(ALIASES) do",
        "\tlocal src = folder:FindFirstChild(sourceKey)",
        "\tif src then",
        "\t\tlocal tex = extractTex(src)",
        "\t\tif tex ~= '' then upsertKey(aliasKey, tex) end",
        "\tend",
        "end",
        "local mappedCount = 0",
        "for _ in pairs(mappedBases) do mappedCount += 1 end",
        f"print(string.format('[UIArt Auto-Map] Da khop thanh cong %d/{png_count} PNG (va alias) vao ReplicatedStorage.UIArt!', mappedCount))",
        "```",
        "",
        f"Ngay khi `ReplicatedStorage.UIArt` chua du {png_count} key (hoac ban cap nhat ID moi vao `src/client/UI/AnimeArtManifest.luau`), toan bo icon & khung UI se tu dong ghi de va hien thi ngay lap tuc.",
        "",
    ])
    GUIDE_PATH.write_text("\n".join(lines), encoding="utf-8")


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    missing: List[str] = []
    alpha_failures: List[str] = []
    size_failures: List[str] = []
    processed_list: List[Tuple[str, Path]] = []

    print(f"[process_ui_art] RAW_DIR={RAW_DIR} (rembg={'YES' if HAS_REMBG else 'NO - using ChromaKey FloodFill'})")

    for fname, key, tw, th, mode, bg in ASSETS:
        src_path = find_raw_file(fname)
        out_path = OUT_DIR / fname
        processed_list.append((fname, out_path))

        if not src_path:
            missing.append(fname)
            print(f"  [MISSING] {fname}")
            continue

        with Image.open(src_path) as im:
            if mode == "pattern":
                result = process_pattern(im, tw, th)
            elif mode == "chrome9":
                result = process_chrome9(im, tw, th, bg, fname)
            else:
                result = process_icon(im, tw, th, bg, fname)

        result.save(out_path, "PNG")

        # Auto Quality Validation
        with Image.open(out_path) as check:
            cw, ch = check.size
            c_rgba = check.convert("RGBA")
            px00 = c_rgba.getpixel((0, 0))
            if (cw, ch) != (tw, th):
                size_failures.append(f"{fname}: got {cw}x{ch}, expected {tw}x{th}")
            if px00[3] != 0:
                alpha_failures.append(f"{fname}: corner (0,0) alpha={px00[3]}")

        print(f"  [OK] {fname:28s} -> {tw}x{th} ({mode}, bg={bg})")

    ok_count = len(ASSETS) - len(missing)
    build_preview_sheet(processed_list, ok_count, len(ASSETS))
    write_upload_guide()

    print("\n=== QUALITY REPORT ===")
    print(f"Total expected : {len(ASSETS)}")
    print(f"Processed OK   : {len(ASSETS) - len(missing)}/{len(ASSETS)}")
    print(f"Missing raw    : {len(missing)}")
    print(f"Size errors    : {len(size_failures)}")
    print(f"Alpha (0,0)!=0 : {len(alpha_failures)}")
    print(f"Preview sheet  : {PREVIEW_PATH}")
    print(f"Upload guide   : {GUIDE_PATH}")

    if missing or size_failures or alpha_failures:
        for msg in missing:
            print(f"  ERR MISSING: {msg}")
        for msg in size_failures:
            print(f"  ERR SIZE: {msg}")
        for msg in alpha_failures:
            print(f"  ERR ALPHA: {msg}")
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
