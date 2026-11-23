#!/usr/bin/env python3
"""
Generate any missing AI UI Art PNGs in assets/ui_art/raw/ using GEMINI_API_KEY from environment.
Follows exact prompts & chroma-key rules from c_t_ui_dark_neon_anime_100_ai_game_art.md.
"""

from __future__ import annotations

import argparse
import base64
import io
import json
import os
import sys
import time
import urllib.error
import urllib.request
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
from typing import Dict, List, Optional, Tuple

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = ROOT / "assets" / "ui_art" / "raw"

PREFIX_ICON = (
    "2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, "
    "vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, "
    "no text, no letters, no watermark, no drop shadow"
)

PREFIX_CHROME = (
    "2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art "
    "designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, "
    "symmetrical clean edges, no text, no watermark, no drop shadow"
)

BG_GREEN = "isolated on a completely flat uniform pure bright neon green background #00FF00"
BG_MAGENTA = "isolated on a completely flat uniform pure bright magenta background #FF00FF"

# (filename, prompt, aspect_ratio)
ASSET_SPECS: List[Tuple[str, str, str]] = [
    # Group A
    ("hud_store.png", f"{PREFIX_ICON}, glossy anime shopping basket with hot pink to warm gold gradient, crisp black ink lines, bright specular highlights, {BG_GREEN}", "1:1"),
    ("hud_units.png", f"{PREFIX_ICON}, sharp metallic golden 5-pointed anime warrior star emblem with gleaming bevels and bright yellow rim light, {BG_GREEN}", "1:1"),
    ("hud_index.png", f"{PREFIX_ICON}, open mystical anime spellbook glowing with electric cyan and violet arcane light, ornate dark cover, luminous pages with rune symbols, {BG_GREEN}", "1:1"),
    ("hud_achieve.png", f"{PREFIX_ICON}, rolled fiery orange and gold anime parchment quest scroll with a bold glowing exclamation symbol in the center, {BG_GREEN}", "1:1"),
    ("hud_settings.png", f"{PREFIX_ICON}, sleek 8-tooth mechanical anime gear cogwheel in glossy silver and neon emerald green metallic accents, {BG_MAGENTA}", "1:1"),
    ("hud_coin.png", f"{PREFIX_ICON}, shiny beveled golden anime coin with a star-crest emblem in the center, rich metallic gold highlights, {BG_GREEN}", "1:1"),
    ("hud_skill.png", f"{PREFIX_ICON}, blazing fiery orange and bright yellow anime energy shockwave burst icon with sharp jagged aura spikes, {BG_GREEN}", "1:1"),
    ("hud_sprint.png", f"{PREFIX_ICON}, dynamic stylized anime winged lightning speed bolt in glowing white and neon emerald green with wind streaks, {BG_MAGENTA}", "1:1"),
    ("hud_teleport.png", f"{PREFIX_ICON}, glowing dimensional anime teleport vortex orb with swirling electric cyan magic rings and radiant core sparks, {BG_GREEN}", "1:1"),
    ("hud_autoclick.png", f"{PREFIX_ICON}, dynamic stylized anime electric cyan and bright white energy cursor pointer tapping with crisp glowing concentric rapid-tap shockwave rings and kinetic sparks, {BG_MAGENTA}", "1:1"),
    ("nav_inventory.png", f"{PREFIX_ICON}, sleek anime RPG adventurer treasure satchel backpack in obsidian navy and teal glowing accents with golden buckle, {BG_GREEN}", "1:1"),
    ("nav_profile.png", f"{PREFIX_ICON}, royal blue and radiant gold anime hero crest emblem shield with crisp glowing star core, {BG_GREEN}", "1:1"),

    # Group B
    ("frame_hud_store_banner.png", "2D anime game UI wide horizontal rectangular button frame centered with clean margin, deep obsidian dark plum interior with subtle dark botanical texture, double-layer glowing hot pink neon outer border and thin inner neon line, rounded corners, sleek anime RPG style, no text, no letters, isolated on flat pure neon green #00FF00", "16:9"),
    ("frame_hud_square_btn.png", f"{PREFIX_CHROME}, rounded square anime HUD button container, deep dark charcoal interior with subtle geometric shine, bright crisp white double-layer neon border frame ready for color tinting, perfectly symmetrical, {BG_MAGENTA}", "1:1"),
    ("frame_collapse_btn.png", f"{PREFIX_CHROME}, compact beveled rounded square anime toggle button plate, dark obsidian core with bright crisp white glowing border rim, symmetrical, {BG_MAGENTA}", "1:1"),
    ("frame_coin_pill.png", "2D anime game UI wide horizontal pill-shaped currency bar container centered with clean margin, deep obsidian black interior, gleaming metallic gold double border with subtle corner bevel highlights, symmetrical, no text, no icons inside, isolated on flat pure neon green #00FF00", "16:9"),
    ("icon_arrow_left.png", f"{PREFIX_ICON}, sharp stylized anime chevron arrow pointing left in glossy bright white and silver with thick black outline, {BG_MAGENTA}", "1:1"),
    ("icon_arrow_right.png", f"{PREFIX_ICON}, sharp stylized anime chevron arrow pointing right in glossy bright white and silver with thick black outline, {BG_MAGENTA}", "1:1"),
    ("icon_search_glass.png", f"{PREFIX_ICON}, crisp stylized anime magnifying glass icon in glossy cyan-tinted silver glass and metallic handle, {BG_MAGENTA}", "1:1"),

    # Group C
    ("chrome_modal_panel.png", f"{PREFIX_CHROME}, grand anime RPG modal window frame, deep pitch-obsidian dark interior, ornate sharp-edged bright white double neon border with sleek angled metallic corner accents, perfectly symmetrical square for 9-slice scaling, {BG_MAGENTA}", "1:1"),
    ("chrome_inner_card.png", f"{PREFIX_CHROME}, dark glossy obsidian sub-panel card frame with subtle recessed bevel and crisp thin white-silver neon outline, perfectly symmetrical for 9-slice scaling, {BG_MAGENTA}", "1:1"),
    ("chrome_ribbon_banner.png", f"{PREFIX_CHROME}, horizontal sharp asymmetric anime window header nameplate ribbon centered with clean margin, left side features an ornate metallic diamond crest socket, right side tapers into sharp swept anime blade wing tips, bright silver-white cel-shaded fill for color tinting, {BG_MAGENTA}", "16:9"),
    ("chrome_flame_close.png", f"{PREFIX_CHROME}, circular blazing anime spirit flame aura badge with dynamic upward fire wisp crest at top, bright white and silver cel-shaded gradients for color tinting, no X letter inside, no text, {BG_MAGENTA}", "1:1"),
    ("chrome_hud_pattern.png", "seamless tileable dark anime UI background texture pattern, subtle scattered stylized sharp anime leaves and tiny arcane diamond sparkles in crisp flat white silhouette on a pure pitch black background #000000, minimal clean vector aesthetic, no text", "1:1"),
    ("chrome_unit_pedestal.png", "2D anime game UI perspective magic summoning circle pedestal viewed from slight top-down angle, glowing golden-cyan concentric arcane runes and radiant light ring, clean anime vector art, no text, isolated on flat pure neon green #00FF00", "16:9"),
    ("chrome_btn_juicy.png", f"{PREFIX_CHROME}, horizontal glossy beveled 3D anime action button plate centered with clean margin, bright white-to-light-gray vertical gradient face with shiny top highlight arc, darker bottom bevel lip, bold black outline, symmetrical for 9-slice color tinting, {BG_MAGENTA}", "16:9"),
    ("chrome_tab_pill.png", f"{PREFIX_CHROME}, sleek horizontal pill-shaped anime filter tab button centered with clean margin, clean bright white-silver metallic rim and smooth glossy interior ready for color tinting, symmetrical for 9-slice scaling, {BG_MAGENTA}", "16:9"),
    ("chrome_slot_frame.png", f"{PREFIX_CHROME}, ornate square anime inventory and unit card border frame, dark translucent inner recess, sharp glossy white corner brackets and glowing border ready for rarity color tinting, symmetrical, {BG_MAGENTA}", "1:1"),
    ("chrome_toggle_track.png", f"{PREFIX_CHROME}, horizontal rounded capsule toggle switch track groove centered with clean margin, glossy light-gray metallic shell ready for green or dark slate tinting, bold black outline, {BG_MAGENTA}", "16:9"),
    ("chrome_toggle_knob.png", f"{PREFIX_ICON}, glossy beveled pure white and silver metallic circular toggle switch orb with crisp top reflection, {BG_MAGENTA}", "1:1"),
    ("chrome_progress_track.png", f"{PREFIX_CHROME}, sleek wide horizontal dark obsidian metallic progress bar housing container centered with clean margin, crisp silver beveled border, symmetrical for 9-slice, {BG_MAGENTA}", "16:9"),
    ("chrome_progress_fill.png", f"{PREFIX_CHROME}, wide horizontal glowing luminous white-silver energy bar fill strip centered with clean margin, subtle diagonal anime shine streaks ready for neon color tinting, symmetrical for 9-slice, {BG_MAGENTA}", "16:9"),

    # Group D
    ("store_squad_slots.png", f"{PREFIX_ICON}, heroic anime squad badge showing three stylized blocky anime warrior silhouettes glowing in electric cyan and gold aura, {BG_MAGENTA}", "1:1"),
    ("store_remote_summon.png", f"{PREFIX_ICON}, mystical anime gacha summoning sphere capsule split in vibrant neon purple and radiant gold with glowing magic ring, {BG_GREEN}", "1:1"),
    ("store_teleport.png", f"{PREFIX_ICON}, swirling dimensional anime teleportation vortex portal in glowing cyan, electric blue, and white core sparks, {BG_GREEN}", "1:1"),
    ("store_mine_ore.png", f"{PREFIX_ICON}, enchanted gleaming cyan-diamond anime pickaxe crossed with sparkling crimson and golden crystal ore cluster, {BG_GREEN}", "1:1"),
    ("store_potential_reset.png", f"{PREFIX_ICON}, radiant prismatic rainbow-gold anime S-rank star crystal radiating sharp golden light flares, legendary mythic aesthetic, {BG_GREEN}", "1:1"),
    ("store_robux_icon.png", f"{PREFIX_ICON}, sleek glowing hexagonal golden-white premium currency gem emblem in anime game style, {BG_GREEN}", "1:1"),

    # Group E
    ("equip_weapon.png", f"{PREFIX_ICON}, sharp anime energy katana sword angled diagonally with glowing cyan blade edge and ornate gold hilt guard, {BG_GREEN}", "1:1"),
    ("equip_armor.png", f"{PREFIX_ICON}, sleek futuristic anime battle chestplate armor in dark titanium steel with glowing gold and cyan trim, {BG_GREEN}", "1:1"),
    ("equip_boots.png", f"{PREFIX_ICON}, stylized anime winged combat speed boots in dark navy steel with glowing electric cyan trim, {BG_GREEN}", "1:1"),
    ("equip_necklace.png", f"{PREFIX_ICON}, ornate anime magic amulet pendant necklace with a glowing faceted ruby crimson gemstone set in gold frame, {BG_GREEN}", "1:1"),
    ("stat_hp.png", f"{PREFIX_ICON}, glowing emerald green crystalline anime heart-shield health emblem with glossy highlights, {BG_MAGENTA}", "1:1"),
    ("stat_dmg.png", f"{PREFIX_ICON}, fiery crimson-red glowing anime power blade slash attack icon with sharp impact spark, {BG_GREEN}", "1:1"),
    ("stat_spd.png", f"{PREFIX_ICON}, electric cyan-blue glowing anime speed hourglass and wind-wing agility emblem, {BG_GREEN}", "1:1"),
    ("icon_lock_closed.png", f"{PREFIX_ICON}, chunky glossy golden metallic anime padlock closed firmly with specular shine, {BG_GREEN}", "1:1"),
    ("icon_index_locked.png", f"{PREFIX_ICON}, mysterious pitch-dark obsidian blocky anime warrior silhouette surrounded by faint glowing violet mist and a crisp glowing white question mark emblem in the center, {BG_GREEN}", "1:1"),

    # Group F
    ("achieve_online.png", f"{PREFIX_ICON}, ornate golden anime hourglass filled with glowing cyan time sands, {BG_GREEN}", "1:1"),
    ("achieve_kills.png", f"{PREFIX_ICON}, crossed fiery crimson anime blades behind a glowing dark warrior crest, {BG_GREEN}", "1:1"),
    ("achieve_trial.png", f"{PREFIX_ICON}, majestic mystical anime stone sky tower radiating golden lightning aura, {BG_GREEN}", "1:1"),
    ("achieve_eggs.png", f"{PREFIX_ICON}, radiant golden anime dragon gacha egg adorned with glowing orange rune bands, {BG_GREEN}", "1:1"),
    ("achieve_raids.png", f"{PREFIX_ICON}, fierce blazing purple-gold anime boss raid crown with ruby core, {BG_GREEN}", "1:1"),
]

MODELS = [
    "gemini-3.1-flash-image",
    "gemini-2.5-flash-image",
    "gemini-3-pro-image",
]


def call_gemini_image(api_key: str, model: str, prompt: str, aspect_ratio: str, use_image_config: bool) -> bytes:
    url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}"
    gen_cfg: Dict[str, object] = {
        "responseModalities": ["IMAGE"] if use_image_config else ["TEXT", "IMAGE"],
    }
    if use_image_config:
        gen_cfg["imageConfig"] = {"aspectRatio": aspect_ratio}

    body = json.dumps({
        "contents": [{"parts": [{"text": prompt}]}],
        "generationConfig": gen_cfg,
    }).encode("utf-8")

    req = urllib.request.Request(
        url,
        data=body,
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=90) as resp:
        payload = json.loads(resp.read().decode("utf-8"))

    for cand in payload.get("candidates", []):
        content = cand.get("content", {})
        for part in content.get("parts", []):
            inline = part.get("inlineData") or part.get("inline_data")
            if inline and inline.get("data"):
                return base64.b64decode(inline["data"])

    raise RuntimeError(f"No image returned in response from {model}: {str(payload)[:260]}")


def generate_one(api_key: str, filename: str, prompt: str, aspect_ratio: str) -> Tuple[str, str]:
    out_path = RAW_DIR / filename
    last_err = ""
    for model in MODELS:
        use_img_cfg = True
        for attempt in range(4):
            try:
                raw_bytes = call_gemini_image(api_key, model, prompt, aspect_ratio, use_img_cfg)
                with Image.open(io.BytesIO(raw_bytes)) as im:
                    im.save(out_path, "PNG")
                return filename, f"OK ({model})"
            except urllib.error.HTTPError as e:
                err_txt = e.read().decode("utf-8", "ignore")
                last_err = f"HTTP {e.code} ({model}): {err_txt[:220]}"
                if e.code == 400 and use_img_cfg and ("imageConfig" in err_txt or "aspectRatio" in err_txt or "responseModalities" in err_txt):
                    use_img_cfg = False
                    continue
                if e.code in (403, 404):
                    break  # Try next model
                if e.code in (429, 500, 502, 503, 504):
                    if e.code == 429 and ("billing" in err_txt.lower() or "limit: 0" in err_txt.lower()):
                        break
                    time.sleep(2.0 * (attempt + 1))
                    continue
                break
            except Exception as ex:
                last_err = f"ERR ({model}): {ex}"
                time.sleep(1.5 * (attempt + 1))
    raise RuntimeError(last_err or f"Failed all models for {filename}")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", nargs="*", help="Only generate listed filenames")
    parser.add_argument("--force", action="store_true", help="Overwrite existing files in assets/ui_art/raw/")
    parser.add_argument("--workers", type=int, default=4, help="Parallel worker count")
    args = parser.parse_args()

    api_key = os.environ.get("GEMINI_API_KEY", "").strip()
    if not api_key:
        print("ERROR: GEMINI_API_KEY environment variable is not set.", file=sys.stderr)
        return 2

    RAW_DIR.mkdir(parents=True, exist_ok=True)
    only_set = set(args.only) if args.only else None

    targets: List[Tuple[str, str, str]] = []
    skipped = 0
    for fname, prompt, ar in ASSET_SPECS:
        if only_set is not None and fname not in only_set:
            continue
        if (RAW_DIR / fname).exists() and not args.force:
            skipped += 1
            continue
        targets.append((fname, prompt, ar))

    print(f"[generate_missing_art] Total specs={len(ASSET_SPECS)}, skipped_existing={skipped}, to_generate={len(targets)}")
    if not targets:
        return 0

    failures: List[Tuple[str, str]] = []
    with ThreadPoolExecutor(max_workers=max(1, args.workers)) as pool:
        future_map = {
            pool.submit(generate_one, api_key, fname, prompt, ar): fname
            for fname, prompt, ar in targets
        }
        for fut in as_completed(future_map):
            fname = future_map[fut]
            try:
                _, status = fut.result()
                print(f"  [GENERATED] {fname:28s} -> {status}")
            except Exception as ex:
                failures.append((fname, str(ex)))
                print(f"  [FAILED]    {fname:28s} -> {ex}")

    print(f"\nDone: {len(targets) - len(failures)}/{len(targets)} generated, {len(failures)} failed.")
    return 0 if not failures else 1


if __name__ == "__main__":
    sys.exit(main())
