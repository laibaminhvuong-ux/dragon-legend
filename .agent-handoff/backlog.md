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
- TASK I leftovers: event notice is solo only (co-op saves live on the host). Pins + camera glide done in TASK I2.
- TASK I2 leftovers: the summon card and event card use the same screen slot (never both in play); a declined call does not tell the caller.
- TASK U phase 2: DONE 2026-12-13 (see work-log). Left: no reduced-flash/motion setting exists (the low-HP vignette and boss-bar shake always play); creator/form/style pickers use the theme card look without the paper shader; scenes/play/play.gd colours are 3D world effects, left as they are.

## Queue (user 2026-12-13: "cứ tự động làm đến khi hết việc", wait for token resets and resume)
1. DONE: TASK U2 (3 UI styles + per-style sounds + boss-bar phase break) — running. Then: full suite, commit U2 + TASK I together, back up save, install.
2. DONE: TASK W3 (website ideas 1-3: clean reel + close-ups, countdown, install guide) — running. Then commit; NOT published until the user says.
3. TASK I2 DONE 2026-12-13 (uncommitted, see work-log) (Instant Transfer ideas from reports/2026-12-13-transfer-ideas.md: Ki Mark pins on world map, 0.3 s camera glide, teammate "summon" invite, Time Nexus unlock notice) — start after U2 is committed.
4. TASK L DONE 2026-12-14 (uncommitted, see work-log): lock-on fixes. Not done: the user's exact repro steps are unknown (video frames show the explore key strip, i.e. no lock at those instants).
Stop after this queue; new report ideas are suggestions again (not auto-built).
