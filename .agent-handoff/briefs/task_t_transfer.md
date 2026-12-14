# TASK T: T key = Instant Transfer travel + Events button on the slot screen (user request 2026-12-13)

Read .agent-handoff/briefs/preface.md, AGENT_HANDOFF.md, AGENTS.md, bottom of COLLABORATION.md first.
User's words (Vietnamese): "instead of travelling with the pilot, turn the T key into instant transmission: it takes you
to a place you like or to the next quest. On the waiting screen add an Events button in a corner that gives full
directions and the latest info of the events."

## Part 1: T = Instant Transfer
- In-game name is **Instant Transfer** (the existing renamed move, id `InstantTransmission`, fx in fx/skill_effect.gd and
  fx/skill_director.gd). NEVER show the canon name in UI. Available to every player from the start (the Yardrat quest
  reward stays as is; the travel pilots stay as an optional way, nothing removed).
- core/controls.gd: `T` becomes a new action `instant_transfer`. `transform` moves to `X` (free key). Update every place
  that shows the key hints (HUD control strip, tutorial panel, pause-menu bindings/rebind list, docs/tests), and keep
  players' saved rebinds working (a saved override for `transform` stays theirs; only the defaults change). Pad: give
  `instant_transfer` a free button if one exists, else leave it keyboard-only and note it.
- Press T: a compact picker (UiKit look, keyboard/mouse/pad navigable, Esc closes, game input blocked while open):
  1. **Next objective** first and preselected (pressing T again or Enter goes there): the same target the HUD
     arrow/quest_direction uses (main story next step, tracked quest, active event waypoint, Rift "Continue story"
     chapter start). Other zone → travel there; same zone → land near the target.
  2. **Places**: the unlocked areas with the same level gates/unlock rules the travel pilot uses (reuse
     RuleStory.travel_options / travel_to; do not duplicate rules), plus named spots in the current area (towns, the
     Adventurers' Guild, landmarks with names, quest NPCs) for in-area jumps.
  3. **Favourites**: a star button on any entry pins it to the top; stored per save (schema-normalized, old saves fine).
- The jump itself: two-finger pose + the existing Instant Transfer fx/sound at departure, short fade/flash, reappear fx at
  the target. Land on a valid standing spot: zone.free_position / ground_at, never inside colliders or under a floor
  (the rules used for the cutscene clipping fix and LandmarkCollision), not inside buildings' walls, not in water.
- Blocked (with a short toast saying why): during a boss fight or mission/Rift wave in progress, during cutscenes and
  dialogue, while knocked down, inside interiors where the pilot also refuses (rules/story.gd line ~220 logic). A short
  cooldown (~3 s). In co-op: cross-zone travel follows the same host rules as the existing travel (members get the
  existing consent/follow behaviour); in-zone jumps are just your own position (network sync like a dash).
- Tests: picker lists objective first; travel uses the same gates as the pilot; landing spot is free/on the ground in a
  few towns/landmarks; blocked states; favourites persist through RuleSchema.normalize; key bindings defaults.

## Part 2: Events button on the slot-select screen (ui/slot_select.gd)
- A button "Events" in the top corner of the slot screen (with a small badge when an event is live or starting within
  7 days). Opens a panel built from the same data/UI as ui/event_map.gd (reuse it; it must work with NO save loaded):
  every event in events.json with its state (live/until, starts in N days, opens after main story), full directions
  (which planet/area, which NPC, how to get there: e.g. "Earth · Amber City · Adventurers' Guild, talk to ...", or the
  quest that unlocks it), description, rewards, and a short "What's new" list per event (add a `news` array to the
  event data in tools/xmas_event.mjs / the Rift event / guild_hall.mjs as appropriate; original text, humanizer pass).
  No Go/Travel buttons there (no save loaded); just the info.
- Test: panel opens with no save, lists every event, shows directions and news.

## Rules
Original text only, no canon names (names table check). No network/telemetry. Do not commit/push. Run
`flock /tmp/dl_test.lock tools/godot_test.sh --check-data` at the end. GPU screenshots (Windows Godot, see preface) to
C:/Users/Public/transfer/: picker open, the jump fx, landing, slot screen with Events button, the Events panel.
Log in .agent-handoff/ (work-log, validation, snapshot, backlog) when done or if you run low on tokens.

## Changes from the user (2026-12-13, override the text above)
1. `transform` stays on **T** exactly as before (no move to X). Instant Transfer is a new action `instant_transfer` on
   the **I** key (KEY_I); hints, tutorial and the bindings list name I.
2. Instant Transfer follows the story: usable only once learned (the Yardrat quest reward: move `InstantTransmission`
   in slot.moves, or item `instantTransmission` in slot.story.items; old saves and co-op that finished it work).
   Before that, pressing I shows a short toast ("You haven't learned Instant Transfer yet.", no spoiler of where) and
   travel stays with the pilots. Tests cover locked/unlocked.
