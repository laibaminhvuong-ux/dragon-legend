# TASK U phase 2: apply the 3 UI styles game-wide, selectable in Settings (user decision 2026-12-13)

User picked: ALL THREE styles (Arena Edge, Sky Scroll, Neon Ki), player chooses in Settings; a distinct UI sound set per
style; and the boss-bar idea (bar shakes and a chunk shatters off when the boss enters a new phase).
Read AGENT_HANDOFF.md, preface.md, task_u_ui_styles.md, the phase-2 plan in .agent-handoff/backlog.md, and the
mockups (godot/ui/theme/*, tools_ui_styles.gd; shots C:/Users/Public/ui_styles/). Keyboard/mouse only.

## 1. Style switch
- Setting `uiStyle` (default 1 Arena Edge) in core/settings.gd + a picker in the pause-menu settings AND the slot-screen
  Settings (same pause_menu panel), with a small live preview swatch. Changing it restyles open UI immediately (signal),
  no restart. Save-compatible (settings normalize; unknown value → 1).
- UiKit: `static var style: UiStyle`; UiKit.theme() → style.theme(); ACCENT/PANEL/TEXT/MUTED become style getters
  (grep every caller; keep behaviour). Replace ProgressBar HP/Ki/boss bars with a `ui/theme/style_bar.gd` control:
  damage trail tween (trail holds ~0.35 s then runs down), low-HP pulse + red screen-edge vignette (respect any
  reduced-flash/motion setting), ki cells.
- Restyle every UI file in the backlog list (hud, quest_direction, radar, play_ui, pause_menu, rpg_menu, event_map,
  world_map, rift_board, form_picker, style_picker, tutorial_panel, cutscene_player, slot_select, creator, server_menu,
  inline colours in scenes/main.gd and scenes/play/play.gd). Key-hint strip as keycaps, only relevant keys.
- **Wait** for files the TASK I agent is editing (ui/transfer_picker.gd, the new event notice UI, rules/story.gd,
  network/room.gd, fx/): restyle transfer_picker and the event notice LAST, only after Claude tells you TASK I is
  committed (check `git log` for a commit mentioning "Ki Marks"/"TASK I"; if not there yet, do everything else first).

## 2. Sound per style
Each style gets its own small UI sound set: hover, click/confirm, back/close, open panel, toast, error. Arena Edge:
punchy metallic/whoosh; Sky Scroll: paper rustle, soft wood/brush taps, a small bell; Neon Ki: synthetic blips/
chirps. Generate procedurally (the project has an audio pipeline; check how existing sfx are made, e.g. tools/*.mjs or
godot audio code) or synthesize WAV/OGG locally with a script; no downloads of copyrighted sounds. Hook into UiKit
buttons and panels centrally (not per screen). Respect the UI/SFX volume setting.

## 3. Boss bar phase break
When a boss's phase changes (Breach → Fracture → Collapse): the boss bar shakes ~0.3 s, the segment above the new
threshold cracks and shatters into a few falling shards (UI particles/polygons, cheap), flash in the style's accent,
phase name pops ("Fracture"), a style-specific crack sound. Works in all 3 styles. Test that the phase signal fires once.

## Done
Tests (style switch persists + restyles, every style loads, bar trail logic, boss phase event, sounds mapped per style),
full suite `--check-data` under flock. GPU shots to C:/Users/Public/ui_apply/: for each style the HUD in a fight, pause
menu with the style picker, rpg menu, world map, slot screen; plus a boss phase-break moment. Look at every shot and fix
anything broken/unreadable (also check 1280x720). Log in .agent-handoff/. Do not commit/push.
