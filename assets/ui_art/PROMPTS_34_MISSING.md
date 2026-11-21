# 34 Prompt Con Thieu — Hai Cach Tao Nhanh (10 Anh Gom Luoi HOAC 34 Anh Le)

Ban co the chon **1 trong 2 cach** duoi day de tao 34 tai nguyen UI AI con thieu:
- **CACH A (Khuyen dung — chi can tao dung 10 anh):** Tao 10 anh sprite-sheet (moi anh gom 3–4 mon cung nen màu `#FF00FF`, `#00FF00`, hoac `#000000`), luu vao thu muc `assets/ui_art/sheets/` (giu nguyen ten file `sheet_00_hud_pattern`, `sheet_01_chrome_sq`, ...) hoac keo tha thang vao khung chat, roi chay `python tools/slice_sheets.py --run-process` de tu dong cat thanh du 34 file va tach nen 48/48.
- **CACH B (Tao le tung anh 1-1):** Copy tung prompt trong 34 muc ben duoi, luu dung ten file `.png` vao thu muc `assets/ui_art/raw/`, roi chay `python tools/process_ui_art.py`.

---

## PHAN A: 10 PROMPT GOM LUOI (GIAM TU 34 -> 10 ANH)

Luu anh tai ve vao `assets/ui_art/sheets/<TenFile>.png` (hoac `.jpg` / `.webp`, script tu nhan dien duoi file).

### 1. `sheet_00_hud_pattern` (`1:1`, Nen `#000000`) -> `chrome_hud_pattern.png`
```text
seamless tileable dark anime UI background texture pattern, subtle scattered stylized sharp anime leaves and tiny arcane diamond sparkles in crisp flat white silhouette on a pure pitch black background #000000, minimal clean vector aesthetic, no text, no letters, no watermark
```

### 2. `sheet_01_chrome_sq` (`1:1`, Luoi `2x2`, Nen `#FF00FF`)
- O Tren-Trai -> `chrome_modal_panel.png`
- O Tren-Phai -> `chrome_inner_card.png`
- O Duoi-Trai -> `chrome_slot_frame.png`
- O Duoi-Phai -> `chrome_flame_close.png`
```text
2x2 sprite sheet grid of 4 separate 2D anime game UI chrome components well separated with wide empty gaps, NO grid lines, NO divider lines, NO labels, NO text, isolated on a completely flat uniform pure bright magenta background #FF00FF, razor-sharp bold black ink outlines, crisp metallic silver-white and dark obsidian cel-shading for 9-slice color tinting, no drop shadow.
Top-left: grand symmetrical square anime RPG modal window frame, deep pitch-obsidian dark interior, ornate sharp-edged bright white double neon border with angled metallic corner accents.
Top-right: symmetrical square dark glossy obsidian sub-panel card frame with subtle recessed bevel and crisp thin white-silver neon outline.
Bottom-left: ornate symmetrical square anime inventory card slot border frame, dark translucent inner recess, sharp glossy white corner brackets and glowing border.
Bottom-right: circular blazing anime spirit flame aura badge with dynamic upward fire wisp crest at top, bright white and silver cel-shaded gradients, NO X letter inside.
```

### 3. `sheet_02_icons_magenta` (`1:1`, Luoi `2x2`, Nen `#FF00FF`)
- O Tren-Trai -> `icon_arrow_left.png`
- O Tren-Phai -> `chrome_toggle_knob.png`
- O Duoi-Trai -> `store_squad_slots.png`
- O Duoi-Phai -> `stat_hp.png`
```text
2x2 sprite sheet grid of 4 separate 2D anime game UI icons well separated with wide empty gaps, NO grid lines, NO divider lines, NO borders, NO text, NO letters, isolated on a completely flat uniform pure bright magenta background #FF00FF, stylized hand-painted top Roblox anime game art, bold crisp black ink outlines, glossy cel-shading, no drop shadow.
Top-left: sharp stylized anime chevron arrow pointing left in glossy bright white and silver with thick black outline.
Top-right: glossy beveled pure white and silver metallic circular toggle switch orb with crisp top reflection.
Bottom-left: heroic anime squad badge showing three stylized blocky anime warrior silhouettes glowing in electric cyan and gold aura.
Bottom-right: glowing emerald green crystalline anime heart-shield health emblem with glossy highlights.
```

### 4. `sheet_03_bars_magenta_a` (`1:1`, `3 hang x 1 cot`, Nen `#FF00FF`)
- Hang Tren -> `chrome_ribbon_banner.png`
- Hang Giua -> `chrome_btn_juicy.png`
- Hang Duoi -> `chrome_tab_pill.png`
```text
3 vertical rows stacked cleanly (1 horizontal UI element per row) well separated with wide empty gaps, NO grid lines, NO divider lines, NO text, NO letters, isolated on a completely flat uniform pure bright magenta background #FF00FF, sleek dark fantasy and crisp metallic silver-white glowing 2D anime UI chrome art for 9-slice color tinting, bold black ink outlines, glossy cel-shading, no drop shadow.
Top row: wide horizontal sharp asymmetric anime window header nameplate ribbon, left side features an ornate metallic diamond crest socket, right side tapers into sharp swept blade wing tips, bright silver-white cel-shaded fill.
Middle row: wide horizontal glossy beveled 3D anime action button plate, bright white-to-light-gray vertical gradient face with shiny top highlight arc, darker bottom bevel lip, symmetrical.
Bottom row: wide sleek horizontal pill-shaped anime filter tab button, clean bright white-silver metallic rim and smooth glossy interior, symmetrical.
```

### 5. `sheet_04_bars_magenta_b` (`1:1`, `3 hang x 1 cot`, Nen `#FF00FF`)
- Hang Tren -> `chrome_toggle_track.png`
- Hang Giua -> `chrome_progress_track.png`
- Hang Duoi -> `chrome_progress_fill.png`
```text
3 vertical rows stacked cleanly (1 wide horizontal UI bar per row) well separated with wide empty gaps, NO grid lines, NO divider lines, NO text, NO letters, isolated on a completely flat uniform pure bright magenta background #FF00FF, sleek obsidian and metallic silver-white 2D anime game UI components for 9-slice color tinting, bold black ink outlines, cel-shaded gloss, no drop shadow.
Top row: horizontal rounded capsule toggle switch track groove, glossy light-gray metallic shell, symmetrical.
Middle row: sleek wide horizontal dark obsidian metallic progress bar housing container with crisp silver beveled border, empty inside, symmetrical.
Bottom row: wide horizontal glowing luminous white-silver energy bar fill strip with subtle diagonal anime shine streaks, symmetrical capsule shape.
```

### 6. `sheet_05_store_green` (`1:1`, Luoi `2x2`, Nen `#00FF00`)
- O Tren-Trai -> `store_remote_summon.png`
- O Tren-Phai -> `store_teleport.png`
- O Duoi-Trai -> `store_mine_ore.png`
- O Duoi-Phai -> `store_potential_reset.png`
```text
2x2 sprite sheet grid of 4 separate 2D anime game store UI icons well separated with wide empty gaps, NO grid lines, NO divider lines, NO borders, NO text, NO letters, isolated on a completely flat uniform pure bright neon green background #00FF00, stylized hand-painted top Roblox anime game art, bold crisp black ink outlines, vibrant glossy cel-shading, no drop shadow.
Top-left: mystical anime gacha summoning sphere capsule split in vibrant neon purple and radiant gold with glowing magic ring.
Top-right: swirling dimensional anime teleportation vortex portal in glowing cyan, electric blue, and white core sparks.
Bottom-left: enchanted gleaming cyan-diamond anime pickaxe crossed with sparkling crimson and golden crystal ore cluster.
Bottom-right: radiant prismatic rainbow-gold anime S-rank star crystal radiating sharp golden light flares, legendary mythic aesthetic, no letters inside.
```

### 7. `sheet_06_equip_green` (`1:1`, Luoi `2x2`, Nen `#00FF00`)
- O Tren-Trai -> `equip_weapon.png`
- O Tren-Phai -> `equip_armor.png`
- O Duoi-Trai -> `equip_boots.png`
- O Duoi-Phai -> `equip_necklace.png`
```text
2x2 sprite sheet grid of 4 separate 2D anime RPG equipment icons well separated with wide empty gaps, NO grid lines, NO divider lines, NO borders, NO text, NO letters, isolated on a completely flat uniform pure bright neon green background #00FF00, stylized hand-painted top Roblox anime game art, bold crisp black ink outlines, vibrant glossy cel-shading, no drop shadow.
Top-left: sharp anime energy katana sword angled diagonally with glowing cyan blade edge and ornate gold hilt guard.
Top-right: sleek futuristic anime battle chestplate armor in dark titanium steel with glowing gold and cyan trim.
Bottom-left: stylized anime winged combat speed boots in dark navy steel with glowing electric cyan trim.
Bottom-right: ornate anime magic amulet pendant necklace with a glowing faceted ruby crimson gemstone set in gold frame.
```

### 8. `sheet_07_stats_lock_green` (`1:1`, Luoi `2x2`, Nen `#00FF00`)
- O Tren-Trai -> `stat_dmg.png`
- O Tren-Phai -> `stat_spd.png`
- O Duoi-Trai -> `icon_lock_closed.png`
- O Duoi-Phai -> `icon_index_locked.png`
```text
2x2 sprite sheet grid of 4 separate 2D anime game UI icons well separated with wide empty gaps, NO grid lines, NO divider lines, NO borders, NO text, NO watermark, isolated on a completely flat uniform pure bright neon green background #00FF00, stylized hand-painted top Roblox anime game art, bold crisp black ink outlines, vibrant glossy cel-shading, no drop shadow.
Top-left: fiery crimson-red glowing anime power blade slash attack icon with sharp impact spark, no text.
Top-right: electric cyan-blue glowing anime speed hourglass and wind-wing agility emblem, no text.
Bottom-left: chunky glossy golden metallic anime padlock closed firmly with specular shine, no text.
Bottom-right: mysterious pitch-dark obsidian blocky anime warrior silhouette surrounded by faint glowing violet mist and a crisp glowing white question mark emblem in the center.
```

### 9. `sheet_08_achieve_green` (`1:1`, Luoi `2x2`, Nen `#00FF00`)
- O Tren-Trai -> `achieve_online.png`
- O Tren-Phai -> `achieve_kills.png`
- O Duoi-Trai -> `achieve_trial.png`
- O Duoi-Phai -> `achieve_eggs.png`
```text
2x2 sprite sheet grid of 4 separate 2D anime game achievement icons well separated with wide empty gaps, NO grid lines, NO divider lines, NO borders, NO text, NO letters, isolated on a completely flat uniform pure bright neon green background #00FF00, stylized hand-painted top Roblox anime game art, bold crisp black ink outlines, vibrant glossy cel-shading, no drop shadow.
Top-left: ornate golden anime hourglass filled with glowing cyan time sands.
Top-right: crossed fiery crimson anime blades behind a glowing dark warrior crest.
Bottom-left: majestic mystical anime stone sky tower radiating golden lightning aura.
Bottom-right: radiant golden anime dragon gacha egg adorned with glowing orange rune bands.
```

### 10. `sheet_09_misc_green` (`1:1`, `Hang tren 2 o + Hang duoi 1 o rong`, Nen `#00FF00`)
- O Tren-Trai -> `achieve_raids.png`
- O Tren-Phai -> `store_robux_icon.png`
- Hang Duoi (rong) -> `chrome_unit_pedestal.png`
```text
3 separate 2D anime game UI assets arranged cleanly on 2 horizontal rows well separated with wide empty gaps, NO grid lines, NO divider lines, NO borders, NO text, NO letters, isolated on a completely flat uniform pure bright neon green background #00FF00, stylized hand-painted top Roblox anime game art, bold crisp black ink outlines, glossy cel-shading, no drop shadow.
Top-left: fierce blazing purple-gold anime boss raid crown with ruby core.
Top-right: sleek glowing hexagonal golden-white premium currency gem emblem in anime game style.
Bottom row wide centered: 2D anime game UI perspective magic summoning circle pedestal viewed from slight top-down angle, glowing golden-cyan concentric arcane runes and radiant light ring.
```

---

## PHAN B: TOAN BO 34 PROMPT LE RIENG BIET (LUU VAO `assets/ui_art/raw/`)

### 1. `icon_arrow_left.png` (`128x128`, Ty le `1:1`, Nen `#FF00FF`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, sharp stylized anime chevron arrow pointing left in glossy bright white and silver with thick black outline, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 2. `chrome_modal_panel.png` (`512x512`, Ty le `1:1`, Nen `#FF00FF`)
```text
2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, symmetrical clean edges, no text, no watermark, no drop shadow, grand anime RPG modal window frame, deep pitch-obsidian dark interior, ornate sharp-edged bright white double neon border with sleek angled metallic corner accents, perfectly symmetrical square for 9-slice scaling, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 3. `chrome_inner_card.png` (`256x256`, Ty le `1:1`, Nen `#FF00FF`)
```text
2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, symmetrical clean edges, no text, no watermark, no drop shadow, dark glossy obsidian sub-panel card frame with subtle recessed bevel and crisp thin white-silver neon outline, perfectly symmetrical for 9-slice scaling, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 4. `chrome_ribbon_banner.png` (`512x128`, Ty le `16:9`, Nen `#FF00FF`)
```text
2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, clean edges, no text, no watermark, no drop shadow, horizontal sharp asymmetric anime window header nameplate ribbon, left side features an ornate metallic diamond crest socket, right side tapers into sharp swept anime blade wing tips, bright silver-white cel-shaded fill for color tinting, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 5. `chrome_flame_close.png` (`256x256`, Ty le `1:1`, Nen `#FF00FF`)
```text
2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, symmetrical clean edges, no text, no watermark, no drop shadow, circular blazing anime spirit flame aura badge with dynamic upward fire wisp crest at top, bright white and silver cel-shaded gradients for color tinting, no X letter inside, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 6. `chrome_hud_pattern.png` (`256x256`, Ty le `1:1`, Nen `#000000`)
```text
seamless tileable dark anime UI background texture pattern, subtle scattered stylized sharp anime leaves and tiny arcane diamond sparkles in crisp flat white silhouette on a pure pitch black background #000000, minimal clean vector aesthetic
```

### 7. `chrome_unit_pedestal.png` (`256x128`, Ty le `16:9`, Nen `#00FF00`)
```text
2D anime game UI perspective magic summoning circle pedestal viewed from slight top-down angle, glowing golden-cyan concentric arcane runes and radiant light ring, clean anime vector art, no text, isolated on flat pure neon green #00FF00
```

### 8. `chrome_btn_juicy.png` (`512x160`, Ty le `16:9`, Nen `#FF00FF`)
```text
2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, symmetrical clean edges, no text, no watermark, no drop shadow, horizontal glossy beveled 3D anime action button plate, bright white-to-light-gray vertical gradient face with shiny top highlight arc, darker bottom bevel lip, bold black outline, symmetrical for 9-slice color tinting, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 9. `chrome_tab_pill.png` (`256x96`, Ty le `16:9`, Nen `#FF00FF`)
```text
2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, symmetrical clean edges, no text, no watermark, no drop shadow, sleek horizontal pill-shaped anime filter tab button, clean bright white-silver metallic rim and smooth glossy interior ready for color tinting, symmetrical for 9-slice scaling, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 10. `chrome_slot_frame.png` (`256x256`, Ty le `1:1`, Nen `#FF00FF`)
```text
2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, symmetrical clean edges, no text, no watermark, no drop shadow, ornate square anime inventory and unit card border frame, dark translucent inner recess, sharp glossy white corner brackets and glowing border ready for rarity color tinting, symmetrical, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 11. `chrome_toggle_track.png` (`256x128`, Ty le `16:9`, Nen `#FF00FF`)
```text
2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, symmetrical clean edges, no text, no watermark, no drop shadow, horizontal rounded capsule toggle switch track groove, glossy light-gray metallic shell ready for green or dark slate tinting, bold black outline, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 12. `chrome_toggle_knob.png` (`128x128`, Ty le `1:1`, Nen `#FF00FF`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, glossy beveled pure white and silver metallic circular toggle switch orb with crisp top reflection, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 13. `chrome_progress_track.png` (`512x64`, Ty le `16:9`, Nen `#FF00FF`)
```text
2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, symmetrical clean edges, no text, no watermark, no drop shadow, sleek horizontal dark obsidian metallic progress bar housing container with crisp silver beveled border, symmetrical for 9-slice, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 14. `chrome_progress_fill.png` (`512x64`, Ty le `16:9`, Nen `#FF00FF`)
```text
2D anime game UI interface component, sleek obsidian dark fantasy and crisp metallic silver-white glowing frame art designed for 9-slice color tinting in game engine, razor-sharp bold black ink outlines, high-contrast cel-shading, symmetrical clean edges, no text, no watermark, no drop shadow, glowing luminous white-silver energy bar fill strip with subtle diagonal anime shine streaks ready for neon color tinting, symmetrical for 9-slice, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 15. `store_squad_slots.png` (`256x256`, Ty le `1:1`, Nen `#FF00FF`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, heroic anime squad badge showing three stylized blocky anime warrior silhouettes glowing in electric cyan and gold aura, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 16. `store_remote_summon.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, mystical anime gacha summoning sphere capsule split in vibrant neon purple and radiant gold with glowing magic ring, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 17. `store_teleport.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, swirling dimensional anime teleportation vortex portal in glowing cyan, electric blue, and white core sparks, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 18. `store_mine_ore.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, enchanted gleaming cyan-diamond anime pickaxe crossed with sparkling crimson and golden crystal ore cluster, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 19. `store_potential_reset.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, radiant prismatic rainbow-gold anime S-rank star crystal radiating sharp golden light flares, legendary mythic aesthetic, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 20. `store_robux_icon.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, sleek glowing hexagonal golden-white premium currency gem emblem in anime game style, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 21. `equip_weapon.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, sharp anime energy katana sword angled diagonally with glowing cyan blade edge and ornate gold hilt guard, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 22. `equip_armor.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, sleek futuristic anime battle chestplate armor in dark titanium steel with glowing gold and cyan trim, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 23. `equip_boots.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, stylized anime winged combat speed boots in dark navy steel with glowing electric cyan trim, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 24. `equip_necklace.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, ornate anime magic amulet pendant necklace with a glowing faceted ruby crimson gemstone set in gold frame, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 25. `stat_hp.png` (`256x256`, Ty le `1:1`, Nen `#FF00FF`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, glowing emerald green crystalline anime heart-shield health emblem with glossy highlights, isolated on a completely flat uniform pure bright magenta background #FF00FF
```

### 26. `stat_dmg.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, fiery crimson-red glowing anime power blade slash attack icon with sharp impact spark, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 27. `stat_spd.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, electric cyan-blue glowing anime speed hourglass and wind-wing agility emblem, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 28. `icon_lock_closed.png` (`128x128`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, chunky glossy golden metallic anime padlock closed firmly with specular shine, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 29. `icon_index_locked.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, mysterious pitch-dark obsidian blocky anime warrior silhouette surrounded by faint glowing violet mist and a crisp glowing white question mark emblem in the center, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 30. `achieve_online.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, ornate golden anime hourglass filled with glowing cyan time sands, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 31. `achieve_kills.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, crossed fiery crimson anime blades behind a glowing dark warrior crest, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 32. `achieve_trial.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, majestic mystical anime stone sky tower radiating golden lightning aura, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 33. `achieve_eggs.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, radiant golden anime dragon gacha egg adorned with glowing orange rune bands, isolated on a completely flat uniform pure bright neon green background #00FF00
```

### 34. `achieve_raids.png` (`256x256`, Ty le `1:1`, Nen `#00FF00`)
```text
2D anime game UI icon illustration, stylized hand-painted game art, bold crisp black ink outlines, vibrant glossy cel-shading, high contrast, top Roblox anime game aesthetic, centered with clean 12% padding margin, no text, no letters, no watermark, no drop shadow, fierce blazing purple-gold anime boss raid crown with ruby core, isolated on a completely flat uniform pure bright neon green background #00FF00
```
