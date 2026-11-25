# Obsidian Dark-Neon Anime UI Architecture (100% AI Game Art & 9-Slice Kit)

## 1. Core Law: 100% AI Game Art — ZERO Hand-Drawn `Frame` Art
1. **NO procedural `Frame` icons:** Never build icons (swords, baskets, coins, stars, gears, lightning bolts, scrolls, locks, hourglasses) using rotated `Frame` + `UICorner` parts in Luau.
2. **NO plain `Frame + UIStroke` UI chrome:** All windows, inner cards, slot frames, pill tabs, juicy action buttons, toggle tracks, progress bars, coin pills, and HUD square buttons MUST render through 9-Slice AI Game Art (`AnimeIcons.CreateImage(..., { UseSlice = true })`).
3. **NO fake `rbxassetid://` strings:** Unimported entries in `AnimeArtManifest.Assets` remain `""` (`Id = ""`). Once Bulk Imported into `ReplicatedStorage.UIArt` using `assets/ui_art/UPLOAD_GUIDE.md`, `AnimeArtManifest.GetImageId(key)` auto-resolves every key and filename seamlessly.
4. **Honest Waiting Placeholder:** When an asset ID is not yet imported, `AnimeIcons.CreateImage` displays a clean translucent dark box (`BackgroundTransparency = 0.85`) with a subtle `[artKey]` tag and emits a single deferred summary `warn` on boot.

## 2. 48-Asset AI Pipeline (`tools/process_ui_art.py`)
- **Raw Assets:** `assets/ui_art/raw/*.png` (48 assets across Groups A–F; chroma-key `#00FF00` for non-green icons, `#FF00FF` for green/silver/white chrome, `#000000` for seamless tile `chrome_hud_pattern.png`).
- **Processed Transparent PNGs:** `assets/ui_art/processed/*.png` generated via 3 modes (`pattern` luma-to-alpha, `chrome9` 9-Slice flood-fill + anti-fringe despill + centered canvas, `icon` chroma/rembg + 8% margin + `LANCZOS`).
- **Verification Outputs:** `assets/ui_art/PREVIEW_SHEET.png` (8x6 Obsidian review sheet) and `assets/ui_art/UPLOAD_GUIDE.md` (Studio Bulk Import + 1-paste Command Bar auto-mapper into `ReplicatedStorage.UIArt`).

## 3. Strict 6-Layer Z-Index Stack (`SimulatorUIRoot`)
| Layer | ZIndex | Contents |
| :--- | :--- | :--- |
| `HUDLayer` | `10 – 25` | `LeftHudAnchor` (5 buttons: `Store`, `Units`, `Index`, `Achieve`, `Settings`), `BottomRightActions` (`Skill`, `Sprint`), `ActiveDungeonBar`, `GlobalSummonBanner` |
| `ModalBackdrop` | `35` | Fullscreen dimmer `#04060A` (`BackgroundTransparency = 0.45`), click-to-close |
| `ModalLayer` | `40 – 75` | Single-modal windows (`Units`, `Store`, `Index`, `Achievements`, `Settings`, `Teleport`, `WorldStation`) with `Chrome_ModalPanel`, `Chrome_RibbonBanner`, tiled `Chrome_HudPattern`, and `Chrome_FlameClose` `"X"` |
| `PopupLayer` | `85 – 125` | Sub-popups (`Feed EXP`) & Confirm Dialogs |
| `CurrencyLayer` | `100` | `TopCoinPill` (`Frame_CoinPill` + `Coin` AI icon — Coins ONLY, never occluded) |
| `ToastLayer` | `130+` | Deduplicated Neon Toast pills (`Chrome_TabPill`) |

## 4. Critical Engineering Invariants
- **Anti-Disappear Left HUD:** `CollapseToggleBtn` (`Frame_CollapseBtn` + `Icon_ArrowLeft`/`Icon_ArrowRight`) sits directly on `LeftHudAnchor` (`ClipsDescendants = false`), OUTSIDE `ButtonsSlideContainer`. `ButtonsSlideContainer` uses static `UDim2.fromOffset` coordinates (zero `UIListLayout`/`UIGridLayout`). Collapsing ONLY tweens `ButtonsSlideContainer.Position` between `(0, 32)` and `(-220, 32)`.
- **Zero `□` Missing-Glyph Guarantee:** Strictly ASCII punctuation (`"X"`, `"?"`, `"+"`) and standard Unicode; chevron arrows, magnifying glass, and locks use AI PNGs (`Icon_ArrowLeft`, `Icon_ArrowRight`, `Icon_SearchGlass`, `Icon_LockClosed`, `Icon_IndexLocked`).
- **GPU `ViewportFrame` Virtualization:** `UnitsModalUI` mounts grid 3D R15 portraits only for the visible scroll window (`<= 16` cards + `1` Inspector = `17` max) and clears `Units` / `Index` Viewports on `OnClosed`.

## 5. Module Map (`src/client/UI/`)
- `AnimeArtManifest.luau` — 48 AI Art asset entries (`Id = ""`, `FileName`, `SliceCenter`, `SliceScale`) + `ReplicatedStorage.UIArt` auto-resolver
- `AnimeIcons.luau` — Pure AI Art renderer (`CreateImage`, `SetImageKey`, `DropShadow`, `UseSlice`, `TileSize`, summary pending warning)
- `AnimeTheme.luau` — 100% 9-Slice AI Chrome kit (`CreateModalWindow`, `CreateHudStoreBanner`, `CreateHudSquareButton`, `CreateJuicyButtonHandle`, `CreatePillTab`, `CreateSlotCard`, `CreateInnerCard`, `CreateProgressBar`, `CreateBoxedStatCard`, `CreateToggleSwitch`)
- `UITheme.luau` & `UIComponents.luau` — 6-layer `SimulatorUIRoot`, responsive scaling, retry-safe Profile sync bus, Single-Modal manager, AI Chrome `CreateModalShell` / `CreateGlossyButton` / `ShowConfirmDialog` / `ShowToast`
- `HUDAndSidebarUI.luau` — `TopCoinPill`, collapsible 5-button `LeftHudAnchor`, 2-button `BottomRightActions` (`Skill`, `Sprint`), PC Hotkeys (`F/U/I/J/E/Q/Esc`)
- `UnitsModalUI.luau` — 2 tabs (`Units (curr/150)`, `Equipment (curr/100)`), Search (`Icon_SearchGlass`), `Chrome_SlotFrame` virtualized grid, Inspector w/ `Chrome_UnitPedestal` + 4 AI gear slots + AI EXP bar + 3 stat cards + 5 action buttons
- `StoreModalUI.luau` — 3 tabs (`Gamepasses`, `Boosts & Items`, `Codes`), 4 Store cards + `Store_RobuxIcon`, gold `POTENTIAL RESET` (`Store_PotentialReset`), `CODES` redeem bar
- `IndexModalUI.luau` — 3 World tabs `(X/9)`, `3x3` grid (`Icon_IndexLocked` when locked), AI progress bar `"+15% Total Squad Damage World Bonus"`
- `AchievementsModalUI.luau` — 5 milestone cards w/ `Achieve_*` icons + AI progress bars + reward claim panel
- `SettingsAndTeleportUI.luau` — 6 AI toggle switches (`Chrome_ToggleTrack` + `Chrome_ToggleKnob`) + background `Teleport` modal for world portals
- `WorldStationModalsUI.luau` — Map station modals inheriting AI 9-Slice Chrome from `UIComponents`
