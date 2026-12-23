---
name: roblox-ui-implementation
description: Implement Roblox UI in Studio. Use for ScreenGui, HUDs, menus, mobile-safe layouts, UI state controllers, touch controls, buttons, progress bars, shop panels, reward surfaces, and verifying UI through Roblox Studio MCP.
---

# Roblox UI Implementation

## Goal

Build Roblox UI that is readable, responsive, touch-friendly, and connected to real game state without trusting the client for valuable decisions.

## Design Gate (read before building)

Do not improvise complex UI. Before building a **new non-trivial screen or major redesign**, check for an approved design brief:

- `design/DESIGN.md` — global palette, type scale, spacing, and patterns (if present; otherwise follow `src/client/UI/UITheme.luau`, `AnimeTheme.luau`, and `roblox-ui` tokens).
- `design/features/<feature-slug>/design.md` — this surface's layout, states, and mobile/tablet/desktop behavior (`Status: approved`).

If a brief is missing or still `draft` for a major new surface, run `roblox-game-ux` to draft and approve it first — unless the user explicitly provides a spec or requests direct implementation/bugfix on an existing screen. Build every relevant state — default, empty, loading, error, and locked — not just the happy path, and match mobile/tablet/desktop behavior.

## Architecture (Pure Luau + Rojo SSOT)

- **Rojo Filesystem is the Single Source of Truth (SSOT):** Author and edit all UI scripts in local `.luau` files under `src/client/UI/` (reusing `UITheme.luau`, `AnimeTheme.luau`, and `UIComponents.luau`) and sync to Studio. Never leave undocumented Studio-only script edits.
- Keep UI construction and state updates in client-side controllers (`src/client/UI/`).
- Keep reward, purchase, inventory, and currency decisions on the server (`src/server/`).
- Put shared UI constants or formatting helpers in `src/shared/` (`ReplicatedStorage`).
- Use remotes to request actions, not to grant value directly.
- Separate HUD state, menu state, notification state, and input handling when the UI grows.

## Layout Rules

- Design phone-first and follow `roblox-ui` sizing/token rules.
- Use `UIScale`, constraints (`UISizeConstraint`, `UITextSizeConstraint`, `UIAspectRatioConstraint`), and anchors deliberately.
- Keep important buttons away from corners, topbar inset, and system gesture zones.
- Use large tap targets (min 44x44 px) and clear default/hover/pressed/disabled/loading states.
- Avoid text that can overflow in small buttons or compact panels.
- Keep core HUD visible without blocking the playfield.

## Common Surfaces

- HUD: objective, currency, health/energy, progress, next reward.
- Upgrade panel: current value, next value, cost, affordability.
- Shop: optional offers, clear benefit, no first-session pressure.
- Rewards: short celebration, visible delta, next goal.
- Settings: audio, graphics/performance, input preferences.

## Rojo + Studio MCP Verification Workflow

1. Edit UI code on the local Rojo filesystem (`src/client/UI/` and `src/shared/`), following `roblox-ui` tokens and anti-slop rules.
2. Locate synced GUI instances in Studio with `search_game_tree` and inspect properties with `inspect_instance`.
3. Use `execute_luau` only for runtime diagnostics/inspection (never as a replacement for editing Rojo `.luau` source files).
4. Run playtests with `start_stop_play`, simulate interactions via `user_mouse_input` / `user_keyboard_input`, and capture visual proof with `screen_capture`.
5. Check `get_console_output` to confirm zero runtime warnings or errors.

## Verification

Confirm:

- Text fits on mobile-sized screens without clipping or overflow.
- Buttons have obvious affordances and state coverage.
- UI does not block first action.
- Valuable actions are server-validated.
- The built surface matches the design brief (or user spec) across desktop and mobile proportions, including empty/loading/error states.
- No new console errors in Studio Output.

## Next

Cross-check component primitives, spacing/type scales, and visual restraint against `roblox-ui`. If the UI introduced new RemoteEvent actions, audit the server handler under `src/server/` to ensure strict server-side validation.

