"""
Process all 45 World 1 (Dragon Ball) Google Flow VFX textures from
`assets/vfx_detail150/db_raw/<Key>.png` into 1024x1024 straight-RGBA
Roblox-ready PNGs (`assets/vfx_detail150/processed/<Key>.png`).

Usage:
    python tools/process_vfx_db45.py
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image

from process_vfx_49 import TARGET_SIZE, _smoothstep, render_preview_sheet

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_RAW_DIR = PROJECT_ROOT / "assets" / "vfx_detail150" / "db_raw"
DEFAULT_OUT_DIR = PROJECT_ROOT / "assets" / "vfx_detail150" / "processed"
DEFAULT_WORK_DIR = PROJECT_ROOT / "assets" / "vfx_detail150"

DB45_SPECS: List[Tuple[int, str, bool]] = [
    # (index 1..45, target key, is_tileable)
    (1, "Detail_Krillin_TaiyokenSunburst", False),
    (2, "Detail_Krillin_KienzanArcTrail", True),
    (3, "Detail_Krillin_CleanSliceCut", False),
    (4, "Detail_Roshi_MafubaVortexStream", True),
    (5, "Detail_Roshi_ContainmentUrnSigil", False),
    (6, "Detail_Roshi_TurtleAuraSteam", False),
    (7, "Detail_Tien_SquareCraterStamp", False),
    (8, "Detail_Tien_KikohoBlastColumn", True),
    (9, "Detail_Tien_ThirdEyeFlash", False),
    (10, "Detail_Piccolo_FloatingGrenadeOrb", False),
    (11, "Detail_Piccolo_ConvergeLaserWeb", False),
    (12, "Detail_Piccolo_DomeDetonationShell", False),
    (13, "Detail_Gohan_GokuSpiritSilhouette", False),
    (14, "Detail_Gohan_OneHandMuzzleBlast", False),
    (15, "Detail_Gohan_GroundSlideShock", False),
    (16, "Detail_GohanBeast_ForeheadSparkCore", False),
    (17, "Detail_GohanBeast_SonicConeRings", False),
    (18, "Detail_GohanBeast_CrimsonSkyPillar", False),
    (19, "Detail_Trunks_HandSealFlashRing", False),
    (20, "Detail_Trunks_SolarHeatTrail", True),
    (21, "Detail_Trunks_FireDomeCinders", False),
    (22, "Detail_TrunksEvo_HopeBladeSilhouette", False),
    (23, "Detail_TrunksEvo_DualRageAura", True),
    (24, "Detail_TrunksEvo_SkyCleaveTrench", False),
    (25, "Detail_Vegeta_DualPalmLightningBridge", True),
    (26, "Detail_Vegeta_FinalFlashBeamCore", True),
    (27, "Detail_Vegeta_SkyHorizonFlare", False),
    (28, "Detail_VegetaEvo_DestroyerFlameAura", True),
    (29, "Detail_VegetaEvo_ErasureDustVortex", False),
    (30, "Detail_VegetaEvo_VoidCollapseImplosion", False),
    (31, "Detail_Goku_CuppedPalmCoreStar", False),
    (32, "Detail_Goku_BackblastGaleCone", False),
    (33, "Detail_Goku_GroundTrenchScorch", True),
    (34, "Detail_GokuUI_AirPunchShockRing", False),
    (35, "Detail_GokuUI_GalaxyBeamStream", True),
    (36, "Detail_GokuUI_NebulaNovaBurst", False),
    (37, "Detail_Broly_BerserkStompCrater", False),
    (38, "Detail_Broly_MeteorFlareTail", True),
    (39, "Detail_Broly_EmeraldVolcanoPlume", False),
    (40, "Detail_BrolyEvo_MouthRoarAperture", False),
    (41, "Detail_BrolyEvo_PrismaticRiftStream", True),
    (42, "Detail_BrolyEvo_SeaOfFireGround", False),
    (43, "Detail_Vegito_PotaraFusionStar", False),
    (44, "Detail_Vegito_DualHelixFinalStream", True),
    (45, "Detail_Vegito_SpiritSwordPierceWave", False),
]


class _SpecProxy:
    def __init__(self, index: int, key: str, is_tileable: bool) -> None:
        self.index = index
        self.key = key
        self.is_tileable = is_tileable


_GEMINI_STAR_TPL: np.ndarray | None = None
_STAR_Y0, _STAR_Y1 = 815, 892
_STAR_X0, _STAR_X1 = 815, 892


def get_flow_star_template(raw_dir: Path) -> np.ndarray:
    """Extract exact lossless 4-point Gemini watermark star [815:892, 815:892] from an empty-corner sprite."""
    global _GEMINI_STAR_TPL
    if _GEMINI_STAR_TPL is not None:
        return _GEMINI_STAR_TPL
    ref_path = raw_dir / "Detail_Krillin_KienzanArcTrail.png"
    with Image.open(ref_path) as im:
        patch = np.asarray(im.convert("RGB"), dtype=np.float32)[_STAR_Y0:_STAR_Y1, _STAR_X0:_STAR_X1]
    lum = np.max(patch, axis=2)
    mask = lum > 6.0
    padded = np.pad(patch, ((1, 1), (1, 1), (0, 0)), mode="edge")
    dilated = np.zeros_like(patch)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            dilated = np.maximum(dilated, padded[1 + dy : 1 + dy + patch.shape[0], 1 + dx : 1 + dx + patch.shape[1]])
    star = np.where(mask[:, :, np.newaxis] | (np.max(dilated, axis=2, keepdims=True) > 10.0), dilated * 1.12, 0.0)
    _GEMINI_STAR_TPL = star
    return star


def remove_flow_watermark(rgb: np.ndarray, is_tileable: bool, raw_dir: Path) -> np.ndarray:
    """Erase Google Flow's 4-point star at [815:892, 815:892] and fade [942:, 942:] on non-tileables."""
    out = rgb.copy()
    h, w, _ = out.shape

    if h >= _STAR_Y1 and w >= _STAR_X1:
        tpl = get_flow_star_template(raw_dir)
        patch = out[_STAR_Y0:_STAR_Y1, _STAR_X0:_STAR_X1]
        lum_patch = np.max(patch, axis=2, keepdims=True)
        star_region = np.max(tpl, axis=2, keepdims=True) > 8.0
        clean_patch = np.where(star_region & (lum_patch <= 105.0), 0.0, np.maximum(0.0, patch - tpl))
        out[_STAR_Y0:_STAR_Y1, _STAR_X0:_STAR_X1] = np.where(star_region, clean_patch, patch)

    if not is_tileable:
        y_cut = int(round(h * 0.92))
        x_cut = int(round(w * 0.92))
        blend_px = 10
        py0 = max(0, y_cut - blend_px)
        px0 = max(0, x_cut - blend_px)
        wy = _smoothstep(float(y_cut - blend_px), float(y_cut + 2), np.arange(py0, h, dtype=np.float32))
        wx = _smoothstep(float(x_cut - blend_px), float(x_cut + 2), np.arange(px0, w, dtype=np.float32))
        corner_mask = (wy[:, np.newaxis] * wx[np.newaxis, :])[:, :, np.newaxis]
        out[py0:h, px0:w] *= (1.0 - corner_mask)
    return out


def convert_luminance_to_rgba(src_path: Path, dst_path: Path, is_tileable: bool, raw_dir: Path) -> Tuple[int, float, int]:
    """Convert pitch-black monochrome PNG to 1024x1024 white/silver straight-RGBA PNG."""
    with Image.open(src_path) as im:
        rgb_img = im.convert("RGB")
        if rgb_img.size != (TARGET_SIZE, TARGET_SIZE):
            rgb_img = rgb_img.resize((TARGET_SIZE, TARGET_SIZE), Image.Resampling.LANCZOS)
        rgb = np.asarray(rgb_img, dtype=np.float32)

    rgb = remove_flow_watermark(rgb, is_tileable=is_tileable, raw_dir=raw_dir)

    norm_rgb = np.clip(rgb / 255.0, 0.0, 1.0)
    lum = np.max(norm_rgb, axis=2)

    raw_alpha = np.clip((lum - 0.05) / 0.85, 0.0, 1.0) ** 0.90
    alpha = np.where(lum < 0.05, 0.0, raw_alpha)

    if not is_tileable:
        h, w = lum.shape
        margin = max(8, int(round(TARGET_SIZE * 0.02)))
        ys = np.arange(h, dtype=np.float32)
        xs = np.arange(w, dtype=np.float32)
        dy = np.minimum(ys, (h - 1) - ys) / float(margin)
        dx = np.minimum(xs, (w - 1) - xs) / float(margin)
        edge_dist = np.minimum(dy[:, np.newaxis], dx[np.newaxis, :])
        alpha *= _smoothstep(0.0, 1.0, edge_dist)

    silver_rgb = np.clip(np.round(225.0 + 30.0 * lum), 225, 255).astype(np.uint8)
    alpha_u8 = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)

    rgba = np.empty((TARGET_SIZE, TARGET_SIZE, 4), dtype=np.uint8)
    rgba[:, :, 0] = silver_rgb
    rgba[:, :, 1] = silver_rgb
    rgba[:, :, 2] = silver_rgb
    rgba[:, :, 3] = alpha_u8

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(rgba, mode="RGBA").save(dst_path, format="PNG", optimize=True)

    corners = [int(alpha_u8[0, 0]), int(alpha_u8[0, -1]), int(alpha_u8[-1, 0]), int(alpha_u8[-1, -1])]
    nonzero_frac = float(np.mean(alpha_u8 > 8))
    return max(corners), nonzero_frac, int(alpha_u8.max())


def main() -> int:
    parser = argparse.ArgumentParser(description="Process 45 World 1 DB VFX PNGs to 1024x1024 RGBA.")
    parser.add_argument("--raw-dir", type=Path, default=DEFAULT_RAW_DIR)
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR)
    parser.add_argument("--work-dir", type=Path, default=DEFAULT_WORK_DIR)
    args = parser.parse_args()

    processed_list: List[Tuple[_SpecProxy, Path]] = []
    report: List[Dict[str, object]] = []

    for idx, key, is_tileable in DB45_SPECS:
        src = args.raw_dir / f"{key}.png"
        if not src.exists():
            raise FileNotFoundError(f"Missing raw texture: {src}")
        dst = args.out_dir / f"{key}.png"
        corner_a, fg_frac, max_a = convert_luminance_to_rgba(src, dst, is_tileable=is_tileable, raw_dir=args.raw_dir)

        if not is_tileable and corner_a != 0:
            raise AssertionError(f"Non-tileable {key} has non-zero corner alpha {corner_a}")
        if max_a < 220 or fg_frac < 0.01:
            raise AssertionError(f"{key} appears empty: max_a={max_a}, fg_frac={fg_frac:.4f}")

        processed_list.append((_SpecProxy(idx, key, is_tileable), dst))
        report.append({
            "index": idx,
            "key": key,
            "tileable": is_tileable,
            "raw": str(src),
            "processed": str(dst),
            "max_corner_alpha": corner_a,
            "foreground_fraction": round(fg_frac, 4),
            "max_alpha": max_a,
        })
        print(f"[{idx:02d}/45] {key:<38} tile={str(is_tileable):<5} cornerA={corner_a} fg={fg_frac:.2%} maxA={max_a}")

    sheet_path = args.work_dir / "preview_db45_sheet.png"
    render_preview_sheet(processed_list, sheet_path)
    (args.work_dir / "processing_report_db45.json").write_text(json.dumps(report, indent=2), encoding="utf-8")

    # Verify all 45 outputs strictly
    for _, dst in processed_list:
        with Image.open(dst) as im:
            assert im.size == (TARGET_SIZE, TARGET_SIZE) and im.mode == "RGBA", f"Invalid output {dst}"
    print(f"DB45_PROCESSED_OK: {len(processed_list)}/45 -> {args.out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
