#!/usr/bin/env python3
"""
Smart Auto-Slicer for batched AI sprite sheets placed in assets/ui_art/sheets/.
Splits each sheet cleanly along empty chroma valleys into individual files in assets/ui_art/raw/,
pads cropped cells with clean chroma border so Border Flood-Fill in process_ui_art.py keys cleanly,
and optionally invokes process_ui_art.py (--run-process).
"""

from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path
from typing import Dict, List, Optional, Tuple

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_SHEETS_DIR = ROOT / "assets" / "ui_art" / "sheets"
DEFAULT_OUT_DIR = ROOT / "assets" / "ui_art" / "raw"
PROCESS_SCRIPT = ROOT / "tools" / "process_ui_art.py"

# Sheet definitions: stem -> (layout, expected_bg, [ordered output filenames])
SHEET_SPECS: Dict[str, Tuple[str, str, List[str]]] = {
    "sheet_00_hud_pattern": (
        "1x1",
        "black",
        ["chrome_hud_pattern.png"],
    ),
    "sheet_01_chrome_sq": (
        "2x2",
        "magenta",
        ["chrome_modal_panel.png", "chrome_inner_card.png", "chrome_slot_frame.png", "chrome_flame_close.png"],
    ),
    "sheet_02_icons_magenta": (
        "2x2",
        "magenta",
        ["icon_arrow_left.png", "chrome_toggle_knob.png", "store_squad_slots.png", "stat_hp.png"],
    ),
    "sheet_03_bars_magenta_a": (
        "3x1",
        "magenta",
        ["chrome_ribbon_banner.png", "chrome_btn_juicy.png", "chrome_tab_pill.png"],
    ),
    "sheet_04_bars_magenta_b": (
        "3x1",
        "magenta",
        ["chrome_toggle_track.png", "chrome_progress_track.png", "chrome_progress_fill.png"],
    ),
    "sheet_05_store_green": (
        "2x2",
        "green",
        ["store_remote_summon.png", "store_teleport.png", "store_mine_ore.png", "store_potential_reset.png"],
    ),
    "sheet_06_equip_green": (
        "2x2",
        "green",
        ["equip_weapon.png", "equip_armor.png", "equip_boots.png", "equip_necklace.png"],
    ),
    "sheet_07_stats_lock_green": (
        "2x2",
        "green",
        ["stat_dmg.png", "stat_spd.png", "icon_lock_closed.png", "icon_index_locked.png"],
    ),
    "sheet_08_achieve_green": (
        "2x2",
        "green",
        ["achieve_online.png", "achieve_kills.png", "achieve_trial.png", "achieve_eggs.png"],
    ),
    "sheet_09_misc_green": (
        "2+1",
        "green",
        ["achieve_raids.png", "store_robux_icon.png", "chrome_unit_pedestal.png"],
    ),
}


def find_sheet_file(sheets_dir: Path, stem: str) -> Optional[Path]:
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        cand = sheets_dir / f"{stem}{ext}"
        if cand.exists():
            return cand
    # Also allow prefix matches like sheet_01_chrome_sq_1234.png
    for p in sorted(sheets_dir.iterdir()) if sheets_dir.exists() else []:
        if p.is_file() and p.stem.startswith(stem) and p.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp"):
            return p
    return None


def compute_fg_mask_and_corner(rgb: np.ndarray, expected_bg: str) -> Tuple[np.ndarray, Tuple[int, int, int]]:
    h, w, _ = rgb.shape
    patch = max(4, min(12, h // 16, w // 16))
    corners = np.concatenate(
        [
            rgb[:patch, :patch, :3].reshape(-1, 3),
            rgb[:patch, w - patch :, :3].reshape(-1, 3),
            rgb[h - patch :, :patch, :3].reshape(-1, 3),
            rgb[h - patch :, w - patch :, :3].reshape(-1, 3),
        ],
        axis=0,
    )
    med = np.median(corners, axis=0)
    corner_rgb = (int(round(med[0])), int(round(med[1])), int(round(med[2])))

    r = rgb[:, :, 0].astype(np.float32)
    g = rgb[:, :, 1].astype(np.float32)
    b = rgb[:, :, 2].astype(np.float32)
    dist = np.sqrt((r - med[0]) ** 2 + (g - med[1]) ** 2 + (b - med[2]) ** 2)

    if expected_bg == "green":
        excess = g - np.maximum(r, b)
        is_bg = ((dist < 90.0) & (excess > 40.0)) | ((excess > 70.0) & (g > 135.0))
    elif expected_bg == "magenta":
        excess = np.minimum(r, b) - g
        is_bg = ((dist < 95.0) & (excess > 35.0)) | ((excess > 65.0) & (r > 130.0) & (b > 130.0))
    else:
        luma = 0.299 * r + 0.587 * g + 0.114 * b
        is_bg = luma < 24.0

    return ~is_bg, corner_rgb


def find_best_valley_split(density: np.ndarray, lo_frac: float, hi_frac: float) -> int:
    length = len(density)
    lo = max(1, int(round(length * lo_frac)))
    hi = min(length - 1, int(round(length * hi_frac)))
    if hi <= lo:
        return length // 2

    window = density[lo:hi]
    min_val = int(window.min())

    # If there's an empty gap (or minimal valley), pick the midpoint of the widest contiguous minimum run
    is_min = window <= (min_val + max(1, int(0.01 * max(1, density.max()))))
    best_start, best_len = 0, 0
    cur_start, cur_len = 0, 0
    for idx, flag in enumerate(is_min):
        if flag:
            if cur_len == 0:
                cur_start = idx
            cur_len += 1
            if cur_len > best_len:
                best_start, best_len = cur_start, cur_len
        else:
            cur_len = 0

    if best_len > 0:
        return lo + best_start + best_len // 2
    return lo + int(np.argmin(window))


def trim_and_pad_cell(
    cell_rgb: np.ndarray,
    cell_fg: np.ndarray,
    pad_color: Tuple[int, int, int],
    pad_px: int = 16,
) -> Image.Image:
    ys, xs = np.where(cell_fg)
    if len(xs) > 0 and len(ys) > 0:
        h, w = cell_fg.shape
        x0 = max(0, int(xs.min()) - 4)
        x1 = min(w, int(xs.max()) + 5)
        y0 = max(0, int(ys.min()) - 4)
        y1 = min(h, int(ys.max()) + 5)
        cropped = Image.fromarray(cell_rgb[y0:y1, x0:x1], mode="RGB")
    else:
        cropped = Image.fromarray(cell_rgb, mode="RGB")

    cw, ch = cropped.size
    canvas = Image.new("RGB", (cw + pad_px * 2, ch + pad_px * 2), pad_color)
    canvas.paste(cropped, (pad_px, pad_px))
    return canvas


def remove_corner_watermark(rgb: np.ndarray, expected_bg: str, layout: str) -> np.ndarray:
    """Clean tiny isolated 4-point Gemini sparkle watermark from extreme bottom-right corner."""
    from collections import deque

    out = rgb.copy()
    h, w, _ = out.shape
    fg_mask, corner_rgb = compute_fg_mask_and_corner(out, expected_bg)

    if expected_bg == "black":
        # Check last 6.5% x 6.5% box for small corner sparkle component
        x0 = max(0, w - int(round(0.065 * w)))
        y0 = max(0, h - int(round(0.065 * h)))
        sub_fg = fg_mask[y0:h, x0:w]
        sh, sw = sub_fg.shape
        visited = np.zeros_like(sub_fg, dtype=bool)
        for sy in range(sh):
            for sx in range(sw):
                if sub_fg[sy, sx] and not visited[sy, sx]:
                    comp = []
                    q = deque([(sy, sx)])
                    visited[sy, sx] = True
                    touches_inner = False
                    while q:
                        cy, cx = q.popleft()
                        comp.append((cy, cx))
                        if cy == 0 or cx == 0:
                            touches_inner = True
                        for ny in range(max(0, cy - 1), min(sh, cy + 2)):
                            for nx in range(max(0, cx - 1), min(sw, cx + 2)):
                                if sub_fg[ny, nx] and not visited[ny, nx]:
                                    visited[ny, nx] = True
                                    q.append((ny, nx))
                    # Erase watermark or small isolated corner sparkle without touching clipped leaf edges
                    if not touches_inner or len(comp) < 0.002 * w * h:
                        for cy, cx in comp:
                            out[y0 + cy, x0 + cx] = (0, 0, 0)
        return out

    # For chroma backgrounds (magenta / green):
    # 1) Remove any isolated connected foreground component completely inside bottom-right 10% x 10%
    x0 = max(0, int(round(0.88 * w)))
    y0 = max(0, int(round(0.88 * h)))
    sub_fg = fg_mask[y0:h, x0:w]
    sh, sw = sub_fg.shape
    visited = np.zeros_like(sub_fg, dtype=bool)
    for sy in range(sh):
        for sx in range(sw):
            if sub_fg[sy, sx] and not visited[sy, sx]:
                comp = []
                q = deque([(sy, sx)])
                visited[sy, sx] = True
                touches_inner_edge = False
                while q:
                    cy, cx = q.popleft()
                    comp.append((cy, cx))
                    if cy == 0 or cx == 0:
                        touches_inner_edge = True
                    for ny in range(max(0, cy - 1), min(sh, cy + 2)):
                        for nx in range(max(0, cx - 1), min(sw, cx + 2)):
                            if sub_fg[ny, nx] and not visited[ny, nx]:
                                visited[ny, nx] = True
                                q.append((ny, nx))
                if not touches_inner_edge:
                    for cy, cx in comp:
                        out[y0 + cy, x0 + cx] = corner_rgb

    # 2) For wide 3x1 bars where corner star sits near bottom-right bar curve, clean only pale-tint star pixels in extreme corner
    if layout == "3x1":
        wx0 = max(0, w - int(round(0.055 * w)))
        wy0 = max(0, h - int(round(0.095 * h)))
        patch = out[wy0:h, wx0:w].astype(np.float32)
        pr, pg, pb = patch[:, :, 0], patch[:, :, 1], patch[:, :, 2]
        # Watermark star is light pink/white (high brightness), whereas bar ink outline is dark (low luma)
        is_light_star = (pr > 180) & (pb > 180) & (pg > 140)
        out[wy0:h, wx0:w][is_light_star] = corner_rgb

    return out


def slice_one_sheet(
    sheet_path: Path,
    layout: str,
    expected_bg: str,
    targets: List[str],
    out_dir: Path,
) -> List[Path]:
    with Image.open(sheet_path) as im:
        rgb = np.array(im.convert("RGB"), dtype=np.uint8)

    rgb = remove_corner_watermark(rgb, expected_bg, layout)

    h, w, _ = rgb.shape
    if layout == "1x1":
        out_path = out_dir / targets[0]
        Image.fromarray(rgb, mode="RGB").save(out_path, "PNG")
        return [out_path]

    fg_mask, pad_color = compute_fg_mask_and_corner(rgb, expected_bg)
    saved: List[Path] = []

    if layout == "2x2":
        split_y = find_best_valley_split(fg_mask.sum(axis=1), 0.35, 0.65)
        top_fg = fg_mask[:split_y, :]
        bot_fg = fg_mask[split_y:, :]
        split_x_top = find_best_valley_split(top_fg.sum(axis=0), 0.35, 0.65)
        split_x_bot = find_best_valley_split(bot_fg.sum(axis=0), 0.35, 0.65)

        boxes = [
            (0, 0, split_x_top, split_y),
            (split_x_top, 0, w, split_y),
            (0, split_y, split_x_bot, h),
            (split_x_bot, split_y, w, h),
        ]
    elif layout == "3x1":
        row_density = fg_mask.sum(axis=1)
        split_y1 = find_best_valley_split(row_density, 0.22, 0.44)
        split_y2 = find_best_valley_split(row_density, 0.56, 0.78)
        if split_y2 <= split_y1 + 8:
            split_y1, split_y2 = h // 3, (2 * h) // 3
        boxes = [
            (0, 0, w, split_y1),
            (0, split_y1, w, split_y2),
            (0, split_y2, w, h),
        ]
    elif layout == "2+1":
        split_y = find_best_valley_split(fg_mask.sum(axis=1), 0.38, 0.64)
        split_x_top = find_best_valley_split(fg_mask[:split_y, :].sum(axis=0), 0.35, 0.65)
        boxes = [
            (0, 0, split_x_top, split_y),
            (split_x_top, 0, w, split_y),
            (0, split_y, w, h),
        ]
    else:
        raise ValueError(f"Unsupported layout: {layout}")

    for fname, (x0, y0, x1, y1) in zip(targets, boxes):
        cell_rgb = rgb[y0:y1, x0:x1]
        cell_fg = fg_mask[y0:y1, x0:x1]
        cell_img = trim_and_pad_cell(cell_rgb, cell_fg, pad_color, pad_px=16)
        if fname == "chrome_tab_pill.png":
            # Keep symmetrical pill spotless when watermark slightly kisses bottom-right rim
            cw_c, ch_c = cell_img.size
            mid = cw_c // 2
            arr_c = np.array(cell_img, dtype=np.uint8)
            left_slice = arr_c[:, :mid, :]
            right_len = cw_c - mid
            mirrored_right = np.fliplr(left_slice)[:, :right_len, :]
            arr_c[:, mid:, :] = mirrored_right
            cell_img = Image.fromarray(arr_c, mode="RGB")
        out_path = out_dir / fname
        cell_img.save(out_path, "PNG")
        saved.append(out_path)

    return saved


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Auto-slice batched AI sprite sheets (sheet_00..sheet_09) from assets/ui_art/sheets/ into assets/ui_art/raw/."
    )
    parser.add_argument("--sheets-dir", type=Path, default=DEFAULT_SHEETS_DIR, help="Directory holding sheet_00..sheet_09 images")
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR, help="Output directory for sliced raw PNGs")
    parser.add_argument("--run-process", action="store_true", help="Automatically run tools/process_ui_art.py after slicing")
    args = parser.parse_args()

    args.out_dir.mkdir(parents=True, exist_ok=True)
    found_sheets = 0
    total_sliced = 0

    for stem, (layout, expected_bg, targets) in SHEET_SPECS.items():
        path = find_sheet_file(args.sheets_dir, stem)
        if not path:
            print(f"  [WAITING] {stem} ({layout}, {len(targets)} items)")
            continue
        found_sheets += 1
        out_paths = slice_one_sheet(path, layout, expected_bg, targets, args.out_dir)
        total_sliced += len(out_paths)
        names = ", ".join(p.name for p in out_paths)
        print(f"  [SLICED]  {path.name} -> {len(out_paths)} files ({names})")

    print(f"\n[slice_sheets] Sheets found: {found_sheets}/{len(SHEET_SPECS)}, assets sliced: {total_sliced}/34")

    if args.run_process:
        if PROCESS_SCRIPT.exists():
            print("[slice_sheets] Running tools/process_ui_art.py ...")
            return subprocess.call([sys.executable, str(PROCESS_SCRIPT)])
        print(f"WARNING: {PROCESS_SCRIPT} not found.", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
