# TASK U (phase 1): 3 UI style mockups for the user to choose (user request 2026-12-13)

User: the basic in-game UI (health bars, menus) looks ugly. Phase 1 = mockups only; phase 2 (after the user picks)
applies the chosen style to the whole UI. Read AGENT_HANDOFF.md, .agent-handoff/briefs/preface.md first.

## Skills (read SKILL.md + references in ~/.claude/skills/)
hud-system, godot-ui, game-ui-ux (installed for this), example-skills:frontend-design (aesthetic direction),
humanizer for any text. Keyboard/mouse only (no gamepad).

## Do NOT edit existing UI files now
Another agent is editing ui/transfer_picker.gd, rules/story.gd, network/room.gd, fx. Build the mockups as NEW files only:
- `godot/ui/theme/` (new): a small style module per option (colours, fonts, StyleBoxes, shaders), each a self-contained
  `UiStyle` resource/script that phase 2 can plug into UiKit.
- `godot/tools_ui_styles.gd/.tscn` (dev tool): renders over a real game background (e.g. load Amber City like the other
  tools, or a captured screenshot) a full mock frame per style: player HUD (portrait/form icon, HP + Ki + PL, damage
  ghost trail mid-animation, ki segments, low-HP state), boss bar (name + 3 phase ticks), quest tracker card with
  direction arrow, bottom key-hint strip as keycap icons (only a few relevant keys), one menu (the Instant Transfer
  picker look or the pause menu) open with hover state, a toast. `-- --style=N --shot=C:/...` writes a PNG.

## The 3 styles (original, no franchise logos/fonts/look copies)
1. "Arena Edge": deep navy + amber/orange, slanted parallelogram bars and angled panel corners, thin gold rim, subtle
   gradient + glow. Fighting-game energy.
2. "Sky Scroll": warm parchment/ink-wash cards with brush-stroke bars, red seal accents, calm adventure-RPG feel.
3. "Neon Ki": dark glass panels, cyan/violet neon edges, glowing segmented bars, sci-fi sleek.
Fonts: only free fonts with an open licence (SIL OFL) already in the project or added with their licence file; check
`godot/` for existing fonts first. No network fetches at runtime; any font download now must be from the official
source (e.g. Google Fonts GitHub) and recorded with its licence.

## Deliver
GPU screenshots (Windows Godot, preface recipe) 1600x900: C:/Users/Public/ui_styles/style1.png, style2.png, style3.png,
plus one current-UI shot (current.png) for comparison. Keep perf in mind (StyleBoxFlat/texture, few shaders).
Tests: the style modules load and every style defines the same keys. Full suite under flock must pass.
Log in .agent-handoff/ (work-log, snapshot, backlog: phase 2 plan with the list of UI files to restyle). Do not commit/push.
