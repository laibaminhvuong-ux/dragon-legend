# TASK I: build the Instant Transfer ideas (user request 2026-12-13: "tiến hành làm các ý tưởng đi")

Read AGENT_HANDOFF.md, .agent-handoff/briefs/preface.md, task_t_transfer.md (what exists: ui/transfer_picker.gd,
rules/story.gd transfer code, network/room.gd `transfer`/`transfer_fav`, slot.loadout.transferFavs) and the report
.agent-handoff/reports/2026-12-13-instant-transfer.md. Keyboard/mouse only: NO gamepad work (user has no pad).
All still gated behind learning Instant Transfer (Yardrat quest). Original names/text only (humanizer pass).

## 1. Jump to a teammate (co-op)
In a co-op room, the picker gets a "Teammates" section listing each other player in the room (name, area, level).
Choosing one lands you next to them (free standing spot beside them; other map → same travel path as the existing
cross-map transfer, same level/unlock gates; refused with a toast if their spot isn't reachable for you, e.g. they are
in a Rift mission or an interior). Runs host-side like the existing `transfer` command. Tests incl. a network test
(tests/network has room helpers) for same-map and refused cases.

## 2. Better Instant Transfer effect
Polish the departure/arrival look (fx/skill_effect.gd InstantTransmission branch and the transfer code): a short
spiralling streak of light, an afterimage silhouette left behind for ~0.4 s that fades, brighter landing burst, a
distinct sound (procedural/existing audio pipeline; no external downloads). Keep it cheap (few draw calls, no new
lights per jump beyond one short-lived), reduced-motion/flash setting respected if the game has one. GPU screenshots.

## 3. Ki Marks (player-placed points)
Up to 3 marks per save: a "Place Ki Mark here" action in the picker (current spot; name it automatically
"<Area> · <nearby landmark>" with a rename option); marks show in their own "Ki Marks" section at the top of the
picker (after Next objective) with delete; a mark on another map travels there. Saved in slot (schema-normalized, old
saves fine). Can't place in interiors or Rift missions. Optional: a small marker on the world map. Tests.

## 4. Event start notice with "Go now"
When an event goes live (Season window opens, checked while playing and on load) show a one-time notice per event per
save: title + one line + buttons "Go now" (uses Instant Transfer to the event start if learned and allowed, else sets
the Event Map waypoint like the Go button) and "Later". Store seen ids in slot. Tests (fake dates via the season
cache/override the tests already use).

## Done
Full suite `flock /tmp/dl_test.lock tools/godot_test.sh --check-data`, GPU screenshots to C:/Users/Public/transfer2/
(teammates section if feasible solo-staged, the new effect departure/arrival, Ki Marks section, the event notice).
Log in .agent-handoff/. Do not commit/push. Never kill the user's game (check tasklist.exe).
