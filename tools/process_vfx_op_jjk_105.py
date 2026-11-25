"""
Extract, uniquely match, and process all 105 World 2 (One Piece #046-#090) +
World 3 (Jujutsu Kaisen #091-#150) VFX textures from `C:\\Users\\Windows\\Downloads\\fullannh.zip`
into 1024x1024 straight-RGBA Roblox-ready PNGs (`assets/vfx_detail150/processed/<Key>.png`).

Usage:
    python tools/process_vfx_op_jjk_105.py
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

from process_vfx_49 import TARGET_SIZE, _smoothstep, score_candidate

PROJECT_ROOT = Path(__file__).resolve().parent.parent
DEFAULT_ZIP_PATH = Path(r"C:\Users\Windows\Downloads\fullannh.zip")
DEFAULT_RAW_DIR = PROJECT_ROOT / "assets" / "vfx_detail150" / "op_jjk_raw"
DEFAULT_OUT_DIR = PROJECT_ROOT / "assets" / "vfx_detail150" / "processed"
DEFAULT_WORK_DIR = PROJECT_ROOT / "assets" / "vfx_detail150"

TILEABLE_KEYS_105 = {
    "Detail_Chopper_HealingLightPillar",
    "Detail_Sanji_IfritFlameArcRibbon",
    "Detail_Zoro_DashWindStreak",
    "Detail_ZoroEvo_EnmaHellfireAura",
    "Detail_ZoroEvo_DragonTornadoCoil",
    "Detail_Luffy_ArmamentHeatSpiral",
    "Detail_Kaido_PurpleStormAura",
    "Detail_KaidoEvo_SpiralDragonBody",
    "Detail_Roger_AceBladeConquerorFlow",
    "Detail_MakiEvo_SonicGhostAfterimage",
    "Detail_Panda_InternalVibrationRings",
    "Detail_NobaraEvo_SoulLinkVeinBeam",
    "Detail_Nanami_OvertimeTieFlame",
    "Detail_Inumaki_SonicConeWave",
    "Detail_MegumiEvo_ShadowTendrilWhip",
    "Detail_Yuji_DivergentFistAura",
    "Detail_YujiEvo2_BlitzDashLightning",
    "Detail_Yuta_PureLoveBeamCore",
    "Detail_YutaEvo_JacobsLadderPillar",
    "Detail_GojoEvo_SkyAscentWindColumn",
    "Detail_GojoEvo2_InfiniteInfoStreams",
    "Detail_GojoEvo2_StunLightCage",
    "Detail_Toji_ThousandMileChainWhip",
}


@dataclass(frozen=True)
class DetailTargetSpec:
    index: int
    world: str
    key: str
    keywords: Tuple[str, ...]

    @property
    def is_tileable(self) -> bool:
        return self.key in TILEABLE_KEYS_105


TARGETS_105: List[DetailTargetSpec] = [
    # WORLD 2: ONE PIECE (#046-#090)
    DetailTargetSpec(46, "OP", "Detail_Usopp_KabutoSlingSnap", ("slingshot",)),
    DetailTargetSpec(47, "OP", "Detail_Usopp_PhoenixBirdHead", ("firebird",)),
    DetailTargetSpec(48, "OP", "Detail_Usopp_FlameFeatherScatter", ("phoenix_feather",)),
    DetailTargetSpec(49, "OP", "Detail_Chopper_RumbleBallGlow", ("medicine",)),
    DetailTargetSpec(50, "OP", "Detail_Chopper_SakuraVortexFloor", ("sakura_magic", "cherry_blossom_magic")),
    DetailTargetSpec(51, "OP", "Detail_Chopper_HealingLightPillar", ("healing_aura", "healing_effect")),
    DetailTargetSpec(52, "OP", "Detail_Nami_ZeusCloudSilhouette", ("thundercloud",)),
    DetailTargetSpec(53, "OP", "Detail_Nami_ClimaTactWindSwirl", ("hurricane_swirl",)),
    DetailTargetSpec(54, "OP", "Detail_Nami_ElectricGroundGrid", ("lightning_web_vfx_decal",)),
    DetailTargetSpec(55, "OP", "Detail_Sanji_SkyWalkAirRing", ("foot-kick_sonic",)),
    DetailTargetSpec(56, "OP", "Detail_Sanji_IfritFlameArcRibbon", ("fire_kick",)),
    DetailTargetSpec(57, "OP", "Detail_Sanji_BoeufBurstPillar", ("flame_tornado_kick",)),
    DetailTargetSpec(58, "OP", "Detail_Robin_GiantPalmSilhouette", ("giant_anime_hand", "giant_hand_silhouette")),
    DetailTargetSpec(59, "OP", "Detail_Robin_FleurCrossBurst", ("blossom_aura_flash",)),
    DetailTargetSpec(60, "OP", "Detail_Robin_ClapCrushShockwave", ("clapping_shockwave", "shockwave_burst_with_petals")),
    DetailTargetSpec(61, "OP", "Detail_LawEvo_KikokuPunctureBlade", ("glowing_energy_katana",)),
    DetailTargetSpec(62, "OP", "Detail_LawEvo_SurgicalDomeRim", ("surgical_sphere",)),
    DetailTargetSpec(63, "OP", "Detail_LawEvo_InternalShockGeyser", ("subterranean_shockwave",)),
    DetailTargetSpec(64, "OP", "Detail_Zoro_SpinningBladeCyclone", ("katana_vortex", "spinning_katana_vortex")),
    DetailTargetSpec(65, "OP", "Detail_Zoro_DashWindStreak", ("sword_dash", "katana_slash_anime_dash")),
    DetailTargetSpec(66, "OP", "Detail_Zoro_SheatheClickFlash", ("katana_sheath",)),
    DetailTargetSpec(67, "OP", "Detail_ZoroEvo_EnmaHellfireAura", ("hellfire_smoke_aura",)),
    DetailTargetSpec(68, "OP", "Detail_ZoroEvo_DragonTornadoCoil", ("dragon_gale_tornado", "dragon_tornado_slash")),
    DetailTargetSpec(69, "OP", "Detail_ZoroEvo_GroundCleaveScars", ("dragon_slash_earth_scar",)),
    DetailTargetSpec(70, "OP", "Detail_Shanks_HakiPressureFloor", ("conqueror_haki_shockwave", "shockwave_rings_ripple")),
    DetailTargetSpec(71, "OP", "Detail_Shanks_GryphonDrawArc", ("sword_sweep",)),
    DetailTargetSpec(72, "OP", "Detail_Shanks_BlackRedBoltPillar", ("manga_lightning_strike", "lightning_strike_vfx")),
    DetailTargetSpec(73, "OP", "Detail_ShanksEvo_TwinXCrossSlash", ("emperor_sword_slash", "anime_sword_slash")),
    DetailTargetSpec(74, "OP", "Detail_ShanksEvo_EmperorSkySplit", ("sky_splitting", "sky-splitting")),
    DetailTargetSpec(75, "OP", "Detail_ShanksEvo_GryphonTalonImpact", ("raptor_talon",)),
    DetailTargetSpec(76, "OP", "Detail_Luffy_RedRocFistSilhouette", ("giant_blazing_fist", "giant_fist_slamming")),
    DetailTargetSpec(77, "OP", "Detail_Luffy_ArmamentHeatSpiral", ("fire_spiral_vfx",)),
    DetailTargetSpec(78, "OP", "Detail_Luffy_MagmaMushroomPlume", ("fiery_mushroom_cloud", "fiery_anime_explosion")),
    DetailTargetSpec(79, "OP", "Detail_LuffyG5_BajrangFistSilhouette", ("giant_fist_descending",)),
    DetailTargetSpec(80, "OP", "Detail_LuffyG5_DawnSunburstHalo", ("radiating_sun_rays", "summoning_sunris")),
    DetailTargetSpec(81, "OP", "Detail_LuffyG5_DrumsOfLiberationRing", ("rhythmic_shockwave_ring", "concentric_shockwave_ring")),
    DetailTargetSpec(82, "OP", "Detail_Kaido_KanaboSwingArc", ("spiked_club",)),
    DetailTargetSpec(83, "OP", "Detail_Kaido_PurpleStormAura", ("tyrant_thunder_storm",)),
    DetailTargetSpec(84, "OP", "Detail_Kaido_ChainLightningDetonation", ("thunderbolt_detonation", "lightning_pillars_erupting")),
    DetailTargetSpec(85, "OP", "Detail_KaidoEvo_FlameDragonHead", ("dragon_head_lunging",)),
    DetailTargetSpec(86, "OP", "Detail_KaidoEvo_SpiralDragonBody", ("dragon_flame_vortex",)),
    DetailTargetSpec(87, "OP", "Detail_KaidoEvo_MagmaCraterSea", ("volcanic_magma_impact",)),
    DetailTargetSpec(88, "OP", "Detail_Roger_AceBladeConquerorFlow", ("calligraphy_style_flame", "sword_coating")),
    DetailTargetSpec(89, "OP", "Detail_Roger_OceanSplitTwinWave", ("sea_splitting", "sea-splitting")),
    DetailTargetSpec(90, "OP", "Detail_Roger_PirateKingCrownShock", ("shockwave_crown_burst", "monochrome_anime_shockwave_crown")),
    # WORLD 3: JUJUTSU KAISEN (#091-#150)
    DetailTargetSpec(91, "JJK", "Detail_Maki_PlayfulCloudWhip", ("martial_staff",)),
    DetailTargetSpec(92, "JJK", "Detail_Maki_DashFootSkid", ("explosive_sprint_takeoff",)),
    DetailTargetSpec(93, "JJK", "Detail_Maki_OverheadSlamCross", ("staff_crush_impact",)),
    DetailTargetSpec(94, "JJK", "Detail_MakiEvo_SplitSoulBlade", ("katana_blade_slash",)),
    DetailTargetSpec(95, "JJK", "Detail_MakiEvo_SonicGhostAfterimage", ("anime_speed_dash_vfx",)),
    DetailTargetSpec(96, "JJK", "Detail_MakiEvo_SoulShatterBurst", ("soul_shatter_burst",)),
    DetailTargetSpec(97, "JJK", "Detail_Panda_ChestBeatPulse", ("beast_roar_shockwave",)),
    DetailTargetSpec(98, "JJK", "Detail_Panda_GorillaFistImpact", ("gorilla_fist",)),
    DetailTargetSpec(99, "JJK", "Detail_Panda_InternalVibrationRings", ("soundwave_effect_texture", "soundwave_vfx_texture")),
    DetailTargetSpec(100, "JJK", "Detail_Nobara_CursedIronNails", ("glowing_iron_nails", "six_glowing_iron_spikes")),
    DetailTargetSpec(101, "JJK", "Detail_Nobara_FingerSnapSpark", ("finger_snap",)),
    DetailTargetSpec(102, "JJK", "Detail_Nobara_HairpinSpikeEruption", ("spike_eruption_vfx",)),
    DetailTargetSpec(103, "JJK", "Detail_NobaraEvo_StrawDollSigil", ("straw_doll_pierced",)),
    DetailTargetSpec(104, "JJK", "Detail_NobaraEvo_SoulLinkVeinBeam", ("japanese_anime_cursed_beam_vfx",)),
    DetailTargetSpec(105, "JJK", "Detail_NobaraEvo_ThornyBloomFinale", ("rose_soul_explosion", "anime_soul_explosion")),
    DetailTargetSpec(106, "JJK", "Detail_Nanami_OvertimeTieFlame", ("anime_flame_vfx_texture_rising",)),
    DetailTargetSpec(107, "JJK", "Detail_Nanami_WeakpointCrosshair", ("targeting_crosshair", "crosshair_locking")),
    DetailTargetSpec(108, "JJK", "Detail_Nanami_CollapseShatterWave", ("ground_collapse",)),
    DetailTargetSpec(109, "JJK", "Detail_Inumaki_SonicConeWave", ("cursed_speech_sound", "sonic_distortion_wave")),
    DetailTargetSpec(110, "JJK", "Detail_Inumaki_GravityCrushSeal", ("gravity_crush_seal",)),
    DetailTargetSpec(111, "JJK", "Detail_Inumaki_AirFlattenBurst", ("pressure_explosion_vfx", "explosion_vfx_sprite_impact")),
    DetailTargetSpec(112, "JJK", "Detail_Megumi_DivineDogSilhouette", ("shadow_wolf", "shadow-wolf")),
    DetailTargetSpec(113, "JJK", "Detail_Megumi_NueThunderWings", ("thunderbird_shikigami", "lightning_bird_sprite")),
    DetailTargetSpec(114, "JJK", "Detail_Megumi_ShadowInkSplash", ("ink_eruption",)),
    DetailTargetSpec(115, "JJK", "Detail_MegumiEvo_MahoragaWheelHalo", ("dharma_wheel",)),
    DetailTargetSpec(116, "JJK", "Detail_MegumiEvo_ShadowTendrilWhip", ("shadow_tendril", "shadow_tentacle")),
    DetailTargetSpec(117, "JJK", "Detail_MegumiEvo_GardenSpinePillar", ("skeletal_shrine_arch",)),
    DetailTargetSpec(118, "JJK", "Detail_Yuji_DivergentFistAura", ("cursed_energy_trail", "anime_flame_vfx_texture_rising")),
    DetailTargetSpec(119, "JJK", "Detail_Yuji_BlackFlashCrackSpace", ("black_flash_rupture", "spatial_distortion_black")),
    DetailTargetSpec(120, "JJK", "Detail_Yuji_SparksOfBlackWeb", ("anime_lightning_web", "lightning_flash_sprite")),
    DetailTargetSpec(121, "JJK", "Detail_YujiEvo_AwakenedEyeSpiral", ("anime_eye_glint_sprite", "luminous_anime_eyes")),
    DetailTargetSpec(122, "JJK", "Detail_YujiEvo_SoulBoundarySever", ("soul-severing_slash", "anime_slash_vfx")),
    DetailTargetSpec(123, "JJK", "Detail_YujiEvo_BlackFlashSkyPillar", ("black_flash_lightning_pillar", "lightning_pillar_eruption")),
    DetailTargetSpec(124, "JJK", "Detail_YujiEvo2_DomainBarrierFloor", ("domain_boundary_floor", "glowing_domain_barrier")),
    DetailTargetSpec(125, "JJK", "Detail_YujiEvo2_BlitzDashLightning", ("manga_lightning_speed_dash", "speed_dash_lightning")),
    DetailTargetSpec(126, "JJK", "Detail_YujiEvo2_EightfoldSupernova", ("black_flash_supernova",)),
    DetailTargetSpec(127, "JJK", "Detail_Yuta_RikaSpectralClaws", ("spectral_hands",)),
    DetailTargetSpec(128, "JJK", "Detail_Yuta_RingCurseFlash", ("glowing_ring_pact", "glowing_ring_releasing")),
    DetailTargetSpec(129, "JJK", "Detail_Yuta_PureLoveBeamCore", ("anime_energy_beam_firing", "japanese_anime_energy_beam_vfx")),
    DetailTargetSpec(130, "JJK", "Detail_YutaEvo_SwordGraveyardRing", ("katanas_planted",)),
    DetailTargetSpec(131, "JJK", "Detail_YutaEvo_ThinIceBreakerCrack", ("ice_surface",)),
    DetailTargetSpec(132, "JJK", "Detail_YutaEvo_JacobsLadderPillar", ("light_pillar_vfx",)),
    DetailTargetSpec(133, "JJK", "Detail_Gojo_SixEyesGlint", ("anime_eye_glowing_on_black",)),
    DetailTargetSpec(134, "JJK", "Detail_Gojo_BlueRedGravitySwirl", ("gravitational_collision",)),
    DetailTargetSpec(135, "JJK", "Detail_Gojo_HollowPurpleConicWake", ("shockwave_rings_radiating",)),
    DetailTargetSpec(136, "JJK", "Detail_GojoEvo_SkyAscentWindColumn", ("wind_pillar",)),
    DetailTargetSpec(137, "JJK", "Detail_GojoEvo_UnlimitedPurpleSun", ("hollow_purple_sun", "celestial_star_radiating")),
    DetailTargetSpec(138, "JJK", "Detail_GojoEvo_SkyDropImpactCrown", ("energy_dome_beam",)),
    DetailTargetSpec(139, "JJK", "Detail_GojoEvo2_InfiniteInfoStreams", ("light_streams_racing",)),
    DetailTargetSpec(140, "JJK", "Detail_GojoEvo2_VoidBarrierCrack", ("barrier_shattering", "barrier_glass_shattering")),
    DetailTargetSpec(141, "JJK", "Detail_GojoEvo2_StunLightCage", ("cosmic_paralysis", "cosmic_light_vfx")),
    DetailTargetSpec(142, "JJK", "Detail_Sukuna_MalevolentShrineSilhouette", ("demonic_pagoda_temple",)),
    DetailTargetSpec(143, "JJK", "Detail_Sukuna_EnmatenSealFloor", ("demonic_ritual_circle", "cursed_shrine_seal")),
    DetailTargetSpec(144, "JJK", "Detail_Sukuna_InvisibleCleaveArcs", ("crescent_cleave_slashes", "crescent_slashes_swarm")),
    DetailTargetSpec(145, "JJK", "Detail_SukunaEvo_WorldSlashTear", ("spatial_slash",)),
    DetailTargetSpec(146, "JJK", "Detail_SukunaEvo_FugaFlameBowArrow", ("bow_drawing",)),
    DetailTargetSpec(147, "JJK", "Detail_SukunaEvo_ThermobaricRingWave", ("thermobaric_blast_ring",)),
    DetailTargetSpec(148, "JJK", "Detail_Toji_InvertedSpearBlade", ("cursed_dagger_silhouette",)),
    DetailTargetSpec(149, "JJK", "Detail_Toji_ThousandMileChainWhip", ("chain_streaks", "chain_whipping")),
    DetailTargetSpec(150, "JJK", "Detail_Toji_CursedNullifyVacuum", ("vacuum_shockwave_dome", "shockwave_dome_burst")),
]

_STAR_CACHE: Dict[str, Tuple[Tuple[int, int, int, int], np.ndarray, np.ndarray]] = {}


def _load_star_template(raw_dir: Path, ext: str) -> Tuple[Tuple[int, int, int, int], np.ndarray, np.ndarray]:
    if ext in _STAR_CACHE:
        return _STAR_CACHE[ext]
    if ext == ".png":
        box = (815, 892, 815, 892)
        ref = raw_dir / "Anime_eye_glowing_on_black_3167b0b2.png"
        thresh = 6.0
        scale = 1.12
    else:
        box = (892, 956, 892, 956)
        ref = raw_dir / "Anime_cosmic_light_VFX_texture_1063e81b.jpg"
        thresh = 12.0
        scale = 1.18
    with Image.open(ref) as im:
        patch = np.asarray(im.convert("RGB"), dtype=np.float32)[box[0]:box[1], box[2]:box[3]]
    raw_lum = np.max(patch, axis=2)
    mask = raw_lum > thresh
    raw_core_mask = raw_lum > 40.0
    padded = np.pad(patch, ((1, 1), (1, 1), (0, 0)), mode="edge")
    dilated = np.zeros_like(patch)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            dilated = np.maximum(dilated, padded[1 + dy : 1 + dy + patch.shape[0], 1 + dx : 1 + dx + patch.shape[1]])
    tpl = np.where(mask[:, :, np.newaxis] | (np.max(dilated, axis=2, keepdims=True) > (thresh + 6.0)), dilated * scale, 0.0)
    _STAR_CACHE[ext] = (box, tpl, raw_core_mask)
    return box, tpl, raw_core_mask


def _erase_gemini_watermark(rgb: np.ndarray, raw_dir: Path, src_ext: str, is_tileable: bool) -> np.ndarray:
    out = rgb.copy()
    h, w, _ = out.shape
    ext = ".png" if src_ext == ".png" else ".jpg"
    box, tpl, raw_core_mask = _load_star_template(raw_dir, ext)
    y0, y1, x0, x1 = box
    if h >= y1 and w >= x1:
        patch = out[y0:y1, x0:x1]
        tpl_lum = np.max(tpl, axis=2)
        lum_patch = np.max(patch, axis=2)
        # Check undilated star core so thin rays don't dilute detection below threshold
        if np.any(raw_core_mask) and float(np.mean(lum_patch[raw_core_mask])) >= 35.0:
            star_region = (tpl_lum > 10.0)[:, :, np.newaxis]
            lp3 = lum_patch[:, :, np.newaxis]
            clean_patch = np.where(star_region & (lp3 <= 108.0), 0.0, np.maximum(0.0, patch - tpl))
            out[y0:y1, x0:x1] = np.where(star_region, clean_patch, patch)

    br_lum = np.max(out[942:, 942:], axis=2) if (h >= 1024 and w >= 1024) else np.zeros((1, 1))
    has_ai_pill = bool(br_lum.max() <= 135.0 and int(np.sum(br_lum > 40.0)) >= 700)
    if (not is_tileable) or has_ai_pill:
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


def process_one_texture(src_path: Path, dst_path: Path, is_tileable: bool, raw_dir: Path) -> Tuple[int, float, int]:
    with Image.open(src_path) as im:
        rgb_img = im.convert("RGB")
        if rgb_img.size != (TARGET_SIZE, TARGET_SIZE):
            rgb_img = rgb_img.resize((TARGET_SIZE, TARGET_SIZE), Image.Resampling.LANCZOS)
        rgb = np.asarray(rgb_img, dtype=np.float32)

    rgb = _erase_gemini_watermark(rgb, raw_dir=raw_dir, src_ext=src_path.suffix.lower(), is_tileable=is_tileable)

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


def render_grid_sheet(items: Sequence[Tuple[DetailTargetSpec, Path]], sheet_path: Path, cols: int) -> None:
    rows = (len(items) + cols - 1) // cols
    cell_w, cell_h, pad = 210, 236, 10
    sheet = Image.new("RGB", (cols * cell_w + (cols + 1) * pad, rows * cell_h + (rows + 1) * pad), (18, 20, 28))
    draw = ImageDraw.Draw(sheet)
    for idx, (spec, p) in enumerate(items):
        r, c = idx // cols, idx % cols
        x0, y0 = pad + c * (cell_w + pad), pad + r * (cell_h + pad)
        draw.rectangle([x0, y0, x0 + cell_w - 1, y0 + 206], fill=(10, 12, 18), outline=(55, 65, 90))
        with Image.open(p) as tex:
            thumb = tex.resize((206, 206), Image.Resampling.LANCZOS)
            bg = Image.new("RGB", (206, 206), (12, 14, 22))
            bg.paste(thumb, (0, 0), thumb)
            sheet.paste(bg, (x0 + 2, y0 + 2))
        tag = "[T]" if spec.is_tileable else "[S]"
        draw.text((x0 + 4, y0 + 212), f"{spec.index:03d}{tag} {spec.key[7:29]}", fill=(225, 232, 248))
    sheet_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(sheet_path, format="PNG", optimize=True)


def extract_archive(zip_path: Path, raw_dir: Path) -> List[Path]:
    raw_dir.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(zip_path, "r") as zf:
        for member in zf.infolist():
            if member.is_dir():
                continue
            dst = raw_dir / Path(member.filename).name
            data = zf.read(member.filename)
            if not dst.exists() or dst.stat().st_size != len(data):
                dst.write_bytes(data)
    return sorted(p for p in raw_dir.iterdir() if p.is_file())


def main() -> int:
    parser = argparse.ArgumentParser(description="Process all 105 OP+JJK VFX textures to 1024x1024 RGBA PNGs.")
    parser.add_argument("--zip", type=Path, default=DEFAULT_ZIP_PATH)
    parser.add_argument("--raw-dir", type=Path, default=DEFAULT_RAW_DIR)
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR)
    parser.add_argument("--work-dir", type=Path, default=DEFAULT_WORK_DIR)
    args = parser.parse_args()

    assert len(TARGETS_105) == 105, f"Expected 105 targets, got {len(TARGETS_105)}"
    raw_files = extract_archive(args.zip, args.raw_dir)
    print(f"Archive contains {len(raw_files)} files in {args.raw_dir}")

    # Deterministic conflict-free selection: pick top-scoring unused source file per key
    chosen_sources: set[str] = set()
    op_items: List[Tuple[DetailTargetSpec, Path]] = []
    jjk_items: List[Tuple[DetailTargetSpec, Path]] = []
    report: List[Dict[str, object]] = []

    for spec in TARGETS_105:
        cands = [p for p in raw_files if any(kw in p.name.lower() for kw in spec.keywords)]
        if not cands:
            raise FileNotFoundError(f"No source candidate for #{spec.index:03d} {spec.key} ({spec.keywords})")
        ranked = sorted(
            [(score_candidate(p, spec.is_tileable), p) for p in cands],
            key=lambda item: (item[0][0], item[0][1]),
            reverse=True,
        )
        selected = None
        selected_metrics: Dict[str, float] = {}
        for (_, _, metrics), cand_path in ranked:
            if cand_path.name not in chosen_sources:
                selected = cand_path
                selected_metrics = metrics
                break
        if selected is None:
            raise AssertionError(f"All candidates for #{spec.index:03d} {spec.key} already used! cands={[c.name for c in cands]}")
        chosen_sources.add(selected.name)

        dst = args.out_dir / f"{spec.key}.png"
        corner_a, fg_frac, max_a = process_one_texture(selected, dst, is_tileable=spec.is_tileable, raw_dir=args.raw_dir)

        if not spec.is_tileable and corner_a != 0:
            raise AssertionError(f"Non-tileable {spec.key} corner alpha != 0: {corner_a}")
        if max_a < 210 or fg_frac < 0.01:
            raise AssertionError(f"{spec.key} looks nearly empty! max_a={max_a}, fg_frac={fg_frac:.4f}")

        if spec.world == "OP":
            op_items.append((spec, dst))
        else:
            jjk_items.append((spec, dst))

        report.append({
            "index": spec.index,
            "world": spec.world,
            "key": spec.key,
            "tileable": spec.is_tileable,
            "selected_source": selected.name,
            "candidates": [c.name for c in cands],
            "metrics": selected_metrics,
            "max_corner_alpha": corner_a,
            "foreground_fraction": round(fg_frac, 4),
            "max_alpha": max_a,
        })
        print(
            f"[{spec.index:03d}/150] {spec.key:<38} <- {selected.name:<48} "
            f"tile={str(spec.is_tileable):<5} fg={fg_frac:.2%}"
        )

    assert len(chosen_sources) == 105, f"Expected 105 distinct sources, got {len(chosen_sources)}"
    render_grid_sheet(op_items, args.work_dir / "preview_op45_sheet.png", cols=7)
    render_grid_sheet(jjk_items, args.work_dir / "preview_jjk60_sheet.png", cols=8)
    (args.work_dir / "selection_report_op45_jjk60.json").write_text(json.dumps(report, indent=2), encoding="utf-8")

    for _, dst in op_items + jjk_items:
        with Image.open(dst) as im:
            assert im.size == (TARGET_SIZE, TARGET_SIZE) and im.mode == "RGBA"
    print(f"OP45_JJK60_PROCESSED_OK: {len(op_items)} OP + {len(jjk_items)} JJK = 105 -> {args.out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
