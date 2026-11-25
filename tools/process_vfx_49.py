"""
Extract, select, and process all 49 anime VFX textures from `110 anh.zip`
into 1024x1024 straight-RGBA Roblox-ready PNGs (`assets/vfx_canon50/processed/`).

Usage:
    python tools/process_vfx_49.py
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
from pathlib import Path
from typing import Dict, List, Sequence, Tuple
import zipfile

import numpy as np
from PIL import Image, ImageDraw

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_ZIP_PATH = Path(r"C:\Users\Windows\Downloads\110 anh.zip")
DEFAULT_WORK_DIR = PROJECT_ROOT / "assets" / "vfx_canon50"

TARGET_SIZE = 1024

TILEABLE_KEYS = {
    "Beam_KameCorePlasma",
    "FX_MeshEnergyShell",
    "Canon_UltraInstinctHeatAura",
    "Canon_NikaCloudRibbon",
    "Canon_DragonScaleFlame",
    "Canon_BeastSpiralDrill",
    "Canon_SwordOfHopeGlyph",
    "Canon_KaidoBaguaLightning",
    "Canon_SukunaFugaThermobaric",
}


@dataclass(frozen=True)
class TargetSpec:
    index: int
    key: str
    prefixes: Tuple[str, ...]

    @property
    def is_tileable(self) -> bool:
        return self.key in TILEABLE_KEYS


TARGETS: List[TargetSpec] = [
    TargetSpec(1, "Beam_KameCorePlasma", ("Japanese_anime_energy_beam_VFX_",)),
    TargetSpec(2, "Ptc_MuzzleFlareSpikes", ("Anime_muzzle_flash_", "White_anime_muzzle_flash_")),
    TargetSpec(
        3,
        "Ptc_WindPressureRing",
        ("Anime_wind-shear_shockwave_ring_", "Anime_wind_shockwave_sprite_", "Wind_shear_shockwave_ring_"),
    ),
    TargetSpec(4, "FX_MeshEnergyShell", ("Anime_energy_plasma_surface_pattern_", "Anime_plasma_surface_pattern_")),
    TargetSpec(5, "Ptc_AnimeImpactFlash", ("Explosive_white_energy_impact_", "White_energy_impact_burst_")),
    TargetSpec(
        6,
        "Ground_EnergyFissureGlow",
        ("Shattered_earth_energy_fissure_", "Circular_shattered_earth_energy_", "White_energy_fissure_"),
    ),
    TargetSpec(7, "Canon_KienzanSawDisc", ("Spinning_razor_energy_saw_disc_", "Spinning_energy_saw_disc_")),
    TargetSpec(8, "Canon_MafubaSealTalisman", ("Mystic_containment_magic_ring_", "Mystic_sealing_magic_ring_")),
    TargetSpec(9, "Canon_KikohoDiamondSight", ("Diamond_energy_blast_",)),
    TargetSpec(10, "Canon_HakaiDestroyOrb", ("Erasure_energy_sphere_", "Destruction_energy_sphere_")),
    TargetSpec(11, "Canon_UltraInstinctHeatAura", ("Silver_anime_heat_aura_", "Anime_heat_aura_")),
    TargetSpec(12, "Canon_DimensionGlassShatter", ("Glass_shattering_dimensional_", "Glass_shatter_anime_")),
    TargetSpec(13, "Canon_FirePhoenixWings", ("Blazing_phoenix_energy_wings_", "Anime_phoenix_wings_")),
    TargetSpec(14, "Canon_NikaCloudRibbon", ("Japanese_anime_cloud_scarf_", "Anime_cloud_scarf_")),
    TargetSpec(15, "Canon_ConquerorHakiCross", ("Anime_lightning_slash_shockwave_", "Anime_energy_slash_shockwave_")),
    TargetSpec(16, "Canon_DragonScaleFlame", ("Dragon_scale_fire_VFX_", "Japanese_anime_dragon_scale_")),
    TargetSpec(17, "Canon_SanjiBlueFlameKick", ("Blazing_high-speed_kick_vortex_", "Anime_blazing_kick_vortex_")),
    TargetSpec(18, "Canon_RobinFleurBurst", ("Anime_cherry_blossom_swirl_", "Cherry_blossom_swirl_")),
    TargetSpec(19, "Canon_InumakiSnakeFangs", ("Cursed_speech_sonic_emblem_", "Expanding_sonic_soundwave_")),
    TargetSpec(20, "Canon_NobaraRoseThorns", ("Thorny_rose_explosion_",)),
    TargetSpec(21, "Canon_TenShadowsInkPool", ("Swirling_liquid_shadow_ink_pool_", "Ink_pool_VFX_decal_")),
    TargetSpec(22, "Canon_RikaCursedEye", ("Monstrous_glowing_eye_",)),
    TargetSpec(23, "Canon_JacobsLadderHalo", ("Glowing_angelic_magic_circle_", "Anime_sacred_magic_circle_")),
    TargetSpec(24, "Canon_ShrineCleaveGrid", ("Intersecting_slash_cut_grid_", "Katana_slash_grid_")),
    TargetSpec(25, "Canon_PiccoloHellzoneOrbs", ("Energy_targeting_array_", "Targeting_array_energy_")),
    TargetSpec(26, "Canon_GohanSSJ2Sparks", ("Anime_lightning_aura_", "Lightning_aura_VFX_")),
    TargetSpec(27, "Canon_BeastSpiralDrill", ("Japanese_anime_piercing_drill_", "Anime_piercing_drill_beam_")),
    TargetSpec(28, "Canon_TrunksBurningFlare", ("Anime_fireball_VFX_sprite_",)),
    TargetSpec(29, "Canon_SwordOfHopeGlyph", ("Anime_spirit_blade_light_pillar_", "Anime_light_pillar_VFX_")),
    TargetSpec(30, "Canon_VegetaFinalFlashArc", ("Electrical_storm_burst_",)),
    TargetSpec(31, "Canon_GokuKameWaveRing", ("Spiraling_energy_vortex_",)),
    TargetSpec(32, "Canon_BrolyOmegaSphere", ("Plasma_meteor_orb_",)),
    TargetSpec(33, "Canon_VegitoSpiritBlade", ("Energy_spirit_sword_lance_",)),
    TargetSpec(34, "Canon_ZeusThunderClaw", ("Lightning_strike_anime_VFX_", "Anime_thunderbolt_strike_")),
    TargetSpec(35, "Canon_ZoroThreeBladeCross", ("Triple-blade_crescent_slash_", "Anime_triple-blade_crescent_")),
    TargetSpec(36, "Canon_ZoroHellfireDragon", ("Ghostly_dragon_spirit_",)),
    TargetSpec(37, "Canon_GryphonCrestBurst", ("Griffin_raptor_head_slash_", "Griffin_head_and_talon_")),
    TargetSpec(38, "Canon_LuffyRedRocFist", ("Anime_punch_impact_shockwave_", "Anime_punch_shockwave_")),
    TargetSpec(39, "Canon_KaidoBaguaLightning", ("Lightning_streak_VFX_texture_",)),
    TargetSpec(40, "Canon_RogerPirateKingWave", ("Monochrome_sword_shockwave_", "Crescent_sword_shockwave_")),
    TargetSpec(41, "Canon_MakiPlayfulCloudArc", ("Staff_swing_shockwave_",)),
    TargetSpec(42, "Canon_SplitSoulTriangle", ("Triangular_slash_seal_", "Katana_spatial_slash_seal_")),
    TargetSpec(43, "Canon_PandaDrummingWave", ("Concentric_seismic_shockwave_", "Seismic_resonance_shockwave_")),
    TargetSpec(44, "Canon_NobaraResonanceHeart", ("Cursed_nail_energy_resonance_", "Cursed_nail_energy_pulse_")),
    TargetSpec(45, "Canon_MegumiNueClawBolt", ("Shadow_beast_slash_",)),
    TargetSpec(46, "Canon_YujiDivergentImpact", ("Shockwave_impact_rings_", "Shockwave_VFX_sprite_")),
    TargetSpec(47, "Canon_YujiEightfoldStar", ("Star_array_VFX_decal_", "Anime_star_array_VFX_")),
    TargetSpec(48, "Canon_SukunaFugaThermobaric", ("Apocalyptic_fire_pillar_", "Anime_fire_pillar_")),
    TargetSpec(49, "Canon_TojiInvertedSpearStar", ("Monochrome_supersonic_slash_", "Anime_slash_emblem_")),
]


def _smoothstep(edge0: float, edge1: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - edge0) / max(1e-6, edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def extract_zip(zip_path: Path, raw_dir: Path) -> List[Path]:
    raw_dir.mkdir(parents=True, exist_ok=True)
    extracted: List[Path] = []
    with zipfile.ZipFile(zip_path, "r") as zf:
        for member in zf.infolist():
            if member.is_dir():
                continue
            fname = Path(member.filename).name
            dest = raw_dir / fname
            data = zf.read(member.filename)
            if not dest.exists() or dest.stat().st_size != len(data):
                dest.write_bytes(data)
            extracted.append(dest)
    return sorted(extracted)


def score_candidate(path: Path, is_tileable: bool) -> Tuple[int, float, Dict[str, float]]:
    """
    Score candidate image quality cleanly:
    - Priority 1: PNG preferred (1 vs 0)
    - Sharpness (normalized gradient magnitude), contrast (p99 - p05), clean centeredness,
      and byte file size for rich uncompressed/high-bitrate detail.
    """
    is_png = 1 if path.suffix.lower() == ".png" else 0
    file_bytes = float(path.stat().st_size)

    with Image.open(path) as im:
        rgb = np.asarray(im.convert("RGB"), dtype=np.float32) / 255.0

    lum = np.max(rgb, axis=2)
    p05 = float(np.percentile(lum, 5.0))
    p99 = float(np.percentile(lum, 99.0))
    contrast = max(0.0, p99 - p05)

    # Sharpness via 1px difference energy
    dx = np.abs(lum[:, 1:] - lum[:, :-1])
    dy = np.abs(lum[1:, :] - lum[:-1, :])
    sharpness = float(np.mean(dx) + np.mean(dy))

    # Centering & border cleanliness (important for non-tileable sprites)
    h, w = lum.shape
    mask = np.clip(lum - 0.12, 0.0, 1.0)
    mass = float(np.sum(mask))
    if mass > 1e-3:
        yy, xx = np.mgrid[0:h, 0:w]
        cy = float(np.sum(yy * mask) / mass) / max(1.0, h - 1)
        cx = float(np.sum(xx * mask) / mass) / max(1.0, w - 1)
        center_dist = float(np.hypot(cx - 0.5, cy - 0.5))
    else:
        center_dist = 0.5

    border = np.concatenate([lum[:8, :].ravel(), lum[-8:, :].ravel(), lum[:, :8].ravel(), lum[:, -8:].ravel()])
    border_leak = float(np.mean(border > 0.25))

    center_bonus = 0.0 if is_tileable else max(0.0, 1.0 - center_dist * 3.0) * 0.25 - border_leak * 0.60
    bg_clean_bonus = max(0.0, (0.08 - p05) * 2.0) if not is_tileable else 0.0
    size_score = min(1.0, file_bytes / 600_000.0) * 0.22
    quality = contrast * 0.45 + sharpness * 4.5 + size_score + center_bonus + bg_clean_bonus

    return (is_png, quality, {
        "is_png": float(is_png),
        "bytes": file_bytes,
        "contrast": contrast,
        "sharpness": sharpness,
        "center_dist": center_dist,
        "border_leak": border_leak,
        "quality": quality,
    })


def select_best_variant(spec: TargetSpec, raw_files: Sequence[Path]) -> Tuple[Path, List[Path], Dict[str, float]]:
    candidates = [
        p for p in raw_files
        if any(p.name.startswith(prefix) for prefix in spec.prefixes)
    ]
    if not candidates:
        raise FileNotFoundError(f"No raw files matched {spec.key} with prefixes {spec.prefixes}")

    best_path = candidates[0]
    best_key: Tuple[int, float] = (-1, -1e9)
    best_metrics: Dict[str, float] = {}
    for cand in candidates:
        png_rank, qual, metrics = score_candidate(cand, spec.is_tileable)
        rank = (png_rank, qual)
        if rank > best_key:
            best_key = rank
            best_path = cand
            best_metrics = metrics

    return best_path, candidates, best_metrics


_GEMINI_STAR_TEMPLATE: np.ndarray | None = None


def _get_gemini_star_template(raw_dir: Path) -> np.ndarray:
    global _GEMINI_STAR_TEMPLATE
    if _GEMINI_STAR_TEMPLATE is not None:
        return _GEMINI_STAR_TEMPLATE
    ref_path = raw_dir / "Japanese_anime_energy_beam_VFX_e3247e10.jpg"
    with Image.open(ref_path) as im:
        patch = np.asarray(im.convert("RGB"), dtype=np.float32)[892:956, 892:956]
    # Suppress tiny 1..10 JPG background noise outside the 4-point star silhouette
    mask = np.max(patch, axis=2) > 12.0
    # 1px dilation of the silhouette removes JPEG ringing halo around the star
    padded = np.pad(patch, ((1, 1), (1, 1), (0, 0)), mode="edge")
    dilated = np.zeros_like(patch)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            dilated = np.maximum(dilated, padded[1 + dy : 1 + dy + patch.shape[0], 1 + dx : 1 + dx + patch.shape[1]])
    clean_tpl = np.where(mask[:, :, np.newaxis] | (np.max(dilated, axis=2, keepdims=True) > 18.0), dilated * 1.18, 0.0)
    _GEMINI_STAR_TEMPLATE = clean_tpl
    return clean_tpl


def remove_bottom_right_watermark(rgb: np.ndarray, is_tileable: bool, raw_dir: Path, src_is_png: bool) -> np.ndarray:
    """
    Remove bottom-right watermarks cleanly across both .jpg and .png sources:
    - All Gemini .jpgs carry an additive 4-point star (`<=88/255`) centered at ~(923, 923) in [892:956, 892:956].
      Subtracting the dilated template removes the star completely while preserving real bright foreground rays (>115).
    - Non-tileable sprites also fade bottom-right 8%x8% (`[942:, 942:]`) to black to erase `.png` corner badges (#47).
    - Vertical/horizontal band tileables keep their dark outer margins instead of cloning foreground pillars into corners.
    """
    out = rgb.copy()
    h, w, _ = out.shape

    if not src_is_png and h >= 956 and w >= 956:
        tpl = _get_gemini_star_template(raw_dir)
        patch = out[892:956, 892:956]
        lum_patch = np.max(patch, axis=2, keepdims=True)
        # Preserve intense foreground patterns (>125), erase watermark star (`<=100`) cleanly
        star_region = np.max(tpl, axis=2, keepdims=True) > 14.0
        clean_patch = np.where(star_region & (lum_patch <= 105.0), 0.0, np.maximum(0.0, patch - tpl))
        out[892:956, 892:956] = np.where(star_region, clean_patch, patch)

    if not is_tileable or src_is_png:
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


def process_texture(src_path: Path, dst_path: Path, is_tileable: bool, raw_dir: Path) -> Tuple[int, float, int]:
    with Image.open(src_path) as im:
        rgb_img = im.convert("RGB")
        if rgb_img.size != (TARGET_SIZE, TARGET_SIZE):
            rgb_img = rgb_img.resize((TARGET_SIZE, TARGET_SIZE), Image.Resampling.LANCZOS)
        rgb = np.asarray(rgb_img, dtype=np.float32)

    rgb = remove_bottom_right_watermark(
        rgb,
        is_tileable=is_tileable,
        raw_dir=raw_dir,
        src_is_png=(src_path.suffix.lower() == ".png"),
    )

    norm_rgb = np.clip(rgb / 255.0, 0.0, 1.0)
    lum = np.max(norm_rgb, axis=2)

    # Noise floor crush below 0.05 -> alpha 0; smooth crisp ramp for L >= 0.05
    raw_alpha = np.clip((lum - 0.05) / 0.85, 0.0, 1.0) ** 0.90
    alpha = np.where(lum < 0.05, 0.0, raw_alpha)

    if not is_tileable:
        # Soft 2% edge fade so corners and outer pixels are guaranteed alpha=0
        h, w = lum.shape
        margin = max(8, int(round(TARGET_SIZE * 0.02)))
        ys = np.arange(h, dtype=np.float32)
        xs = np.arange(w, dtype=np.float32)
        dy = np.minimum(ys, (h - 1) - ys) / float(margin)
        dx = np.minimum(xs, (w - 1) - xs) / float(margin)
        edge_dist = np.minimum(dy[:, np.newaxis], dx[np.newaxis, :])
        edge_mask = _smoothstep(0.0, 1.0, edge_dist)
        alpha *= edge_mask

    # Crisp pure-white / silver-shaded RGB (225..255) so Roblox tinting never gets dark muddy fringes
    silver_rgb = np.clip(np.round(225.0 + 30.0 * lum), 225, 255).astype(np.uint8)
    alpha_u8 = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)

    rgba = np.empty((TARGET_SIZE, TARGET_SIZE, 4), dtype=np.uint8)
    rgba[:, :, 0] = silver_rgb
    rgba[:, :, 1] = silver_rgb
    rgba[:, :, 2] = silver_rgb
    rgba[:, :, 3] = alpha_u8

    dst_path.parent.mkdir(parents=True, exist_ok=True)
    out_img = Image.fromarray(rgba, mode="RGBA")
    out_img.save(dst_path, format="PNG", optimize=True)

    corners = [int(alpha_u8[0, 0]), int(alpha_u8[0, -1]), int(alpha_u8[-1, 0]), int(alpha_u8[-1, -1])]
    nonzero_frac = float(np.mean(alpha_u8 > 8))
    return max(corners), nonzero_frac, int(alpha_u8.max())


def render_preview_sheet(processed_paths: Sequence[Tuple[TargetSpec, Path]], sheet_path: Path) -> None:
    cols, rows = 7, 7
    cell_w, cell_h = 220, 248
    pad = 12
    img = Image.new("RGB", (cols * cell_w + (cols + 1) * pad, rows * cell_h + (rows + 1) * pad), (18, 20, 28))
    draw = ImageDraw.Draw(img)

    for idx, (spec, p) in enumerate(processed_paths):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (cell_w + pad)
        y0 = pad + r * (cell_h + pad)
        draw.rectangle([x0, y0, x0 + cell_w - 1, y0 + 220 - 1], fill=(10, 12, 18), outline=(55, 65, 90))
        with Image.open(p) as tex:
            thumb = tex.resize((216, 216), Image.Resampling.LANCZOS)
            bg = Image.new("RGB", (216, 216), (12, 14, 22))
            bg.paste(thumb, (0, 0), thumb)
            img.paste(bg, (x0 + 2, y0 + 2))
        tag = "[T]" if spec.is_tileable else "[S]"
        draw.text((x0 + 4, y0 + 224), f"{spec.index:02d} {tag} {spec.key[:25]}", fill=(225, 232, 248))

    sheet_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(sheet_path, format="PNG", optimize=True)


def main() -> int:
    parser = argparse.ArgumentParser(description="Process 49 canon anime VFX textures into Roblox PNGs.")
    parser.add_argument("--zip", type=Path, default=DEFAULT_ZIP_PATH, help="Path to source zip archive")
    parser.add_argument("--work-dir", type=Path, default=DEFAULT_WORK_DIR, help="Output base directory")
    args = parser.parse_args()

    raw_dir = args.work_dir / "raw"
    out_dir = args.work_dir / "processed"
    sheet_path = args.work_dir / "preview_canon49_sheet.png"
    selection_report_path = args.work_dir / "selection_report.json"

    raw_files = extract_zip(args.zip, raw_dir)
    print(f"Extracted {len(raw_files)} files -> {raw_dir}")

    selection_report: List[Dict[str, object]] = []
    processed_list: List[Tuple[TargetSpec, Path]] = []

    for spec in TARGETS:
        best_src, all_cands, metrics = select_best_variant(spec, raw_files)
        dst = out_dir / f"{spec.key}.png"
        max_corner_alpha, fg_frac, max_alpha = process_texture(best_src, dst, is_tileable=spec.is_tileable, raw_dir=raw_dir)

        if not spec.is_tileable and max_corner_alpha != 0:
            raise AssertionError(f"Non-tileable {spec.key} corner alpha != 0: {max_corner_alpha}")
        if max_alpha < 200 or fg_frac < 0.01:
            raise AssertionError(f"{spec.key} looks nearly empty! max_alpha={max_alpha}, fg_frac={fg_frac:.4f}")

        processed_list.append((spec, dst))
        selection_report.append({
            "index": spec.index,
            "key": spec.key,
            "tileable": spec.is_tileable,
            "selected_source": best_src.name,
            "candidate_count": len(all_cands),
            "candidates": [c.name for c in all_cands],
            "metrics": metrics,
            "max_corner_alpha": max_corner_alpha,
            "foreground_fraction": round(fg_frac, 4),
            "max_alpha": max_alpha,
        })
        print(
            f"[{spec.index:02d}/49] {spec.key:<28} <- {best_src.name} "
            f"(cands={len(all_cands)}, tileable={spec.is_tileable}, cornerA={max_corner_alpha}, fg={fg_frac:.2%})"
        )

    render_preview_sheet(processed_list, sheet_path)
    selection_report_path.write_text(json.dumps(selection_report, indent=2), encoding="utf-8")

    # Strict final verification across all 49 output PNGs
    out_pngs = sorted(out_dir.glob("*.png"))
    assert len(out_pngs) == 49, f"Expected 49 PNGs, found {len(out_pngs)}"
    for p in out_pngs:
        with Image.open(p) as im:
            assert im.size == (TARGET_SIZE, TARGET_SIZE), f"{p.name} bad size {im.size}"
            assert im.mode == "RGBA", f"{p.name} bad mode {im.mode}"

    print(f"ALL_49_PROCESSED_OK: {len(out_pngs)} 1024x1024 RGBA PNGs -> {out_dir}")
    print(f"Preview sheet -> {sheet_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
