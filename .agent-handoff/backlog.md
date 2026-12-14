# Backlog

Approved, to do:
- Re-measure fps on a quiet machine (cel shading + outlines + cloth for everyone); cloth build adds ~0.3 s per new body/outfit combination at world load.

- Guild (TASK G): optional later: an interior zone for the hall; data-driven pin colours on the wall map by live state.

- Rift story leftovers (TASK R): arc-level text lives in TASK C's cutscenes; co-op guests only see Continue story work for the owner (others get a refusal toast).

Waiting for the user's approval:
- Make the named near-copy characters, races and forms more distinct (see risks.md).
- Release 0.0.9 (video, notes, website, GitHub).
- X1 hooks for X2: characters grandpa_frost, frost_king (shown as "The Rime King"), xmas_tamsin/xmas_bram/xmas_pell, xmas_frostfawn (tools/xmas_event.mjs, placeholder looks); placeholder form_looks FrostKingStorm/FrostKingCrystal set with ??= (define your own earlier to override); outfit unlock flags in data events.json xmas.flags (slot.story.flags).
- TASK C follow-ups (not started): GPU check of the Rift and Winter Festival scenes in their own maps; per-scene hand-authored `steps` for the big moments (rift_ending, done:m34_super_hero) beyond the templates; staged scenes in co-op (needs a shared, host-driven timeline).
- TASK T leftovers: Instant Transfer has no gamepad button (user has no pad, skip); maybe hide the tutorial panel while the picker is open.
- TASK I leftovers: Ki Mark pins on the world map (optional, not done); event notice is solo only (co-op saves live on the host); the arrival afterimage is off-screen when the camera snaps to the destination.
- TASK U phase 2 (waits for the user to pick style 1 Arena Edge / 2 Sky Scroll / 3 Neon Ki, shots in C:/Users/Public/ui_styles/): plan
  1. UiKit gets `static var style: UiStyle` (default = the pick; maybe a Settings choice later); `UiKit.theme()` returns `style.theme()`; ACCENT/PANEL/TEXT/MUTED constants become getters reading `style.c` (grep callers of UiKit.ACCENT/ACCENT_DARK/PANEL/PANEL_LIGHT/TEXT/MUTED first); `UiKit.panel_box`/`bar` map to `style.panel(kind)` / a new StyleBar control.
  2. New `ui/theme/style_bar.gd` (Control: value, ghost trail tween ~0.5 s after a hit, low-HP pulse, draws with style.draw_bar / draw_cells) replacing ProgressBar in hud.gd.
  3. Restyle by file: hud.gd (player panel + portrait/form badge + HP/Ki/XP bars, quest tracker card + arrow via quest_direction.gd, toasts, key-hint strip as keycaps from UiKit.key_name, target/boss bar with phase ticks), quest_direction.gd, radar.gd, play_ui.gd (flash colours), pause_menu.gd, rpg_menu.gd, transfer_picker.gd, event_map.gd, event_notice.gd, world_map.gd, rift_board.gd, form_picker.gd, style_picker.gd, tutorial_panel.gd, cutscene_player.gd (subtitle box), slot_select.gd, creator.gd, server_menu.gd, scenes/main.gd + scenes/play/play.gd (inline colours). Panels set `material = style.panel_material(kind)` (only Sky Scroll uses a shader).
  4. Tests: existing UI tests keep passing; test_ui_styles extended to check UiKit uses the chosen style; GPU shots of HUD, pause, RPG menu, world map, transfer picker, slot screen.

## Queue (user 2026-12-13: "cứ tự động làm đến khi hết việc", wait for token resets and resume)
1. TASK U2 (3 UI styles + per-style sounds + boss-bar phase break) — running. Then: full suite, commit U2 + TASK I together, back up save, install.
2. TASK W3 (website ideas 1-3: clean reel + close-ups, countdown, install guide) — running. Then commit; NOT published until the user says.
3. TASK I2 (Instant Transfer ideas from reports/2026-12-13-transfer-ideas.md: Ki Mark pins on world map, 0.3 s camera glide, teammate "summon" invite, Time Nexus unlock notice) — start after U2 is committed.
Stop after this queue; new report ideas are suggestions again (not auto-built).
