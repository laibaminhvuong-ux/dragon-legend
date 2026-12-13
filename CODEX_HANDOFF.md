# Codex handoff (kept current by Claude; read this first)

> The live state now lives in `AGENT_HANDOFF.md` and `.agent-handoff/` (snapshot, decisions, work log, backlog). Read those first; this file keeps the paste-into-Codex prompt.

**Prompt to paste into Codex:**

> You are taking over "The Dragon Legend" (Godot 4.7.2, ~/dragon-ball/godot) from Claude, who ran out of tokens. Read `/home/laptop_usd/dragon-ball/AGENT_HANDOFF.md` and `.agent-handoff/` (snapshot, decisions, backlog, work log), then `AGENTS.md`, and continue from the snapshot's next actions. Do not publish, push, tag or make videos unless the user says. Finish with all tests passing, commit only your own files, and update the "Where Claude stopped" section as you go.

## Standing rules (from the user)
- Version 0.0.8 is in progress. **Publishing, pushing, GitHub release/workflow, website update, intro video and release notes are ON HOLD until the user says.** The user wants to check the update first.
- Never show canon character names in game UI/data (renamed display names only).
- The user's maxed save fighters must never ship. Before installing a build: `tasklist.exe | grep -i "the dragon legend"` (installer closes a running game), and back up `%APPDATA%\DragonLegend\profile.json` to `profile.before-<tag>-<time>.json`.
- The game must never take files/data from a player's machine: no HTTP/telemetry/exec; a co-op Join sends the fighter slot to the host only after explicit consent.
- Since 2026-11-13 Claude owned rules, data, tests, characters, world, UI, builds; Codex only steps in when Claude is out of tokens. Reference images in `art/reference/` are private (git-ignored), never copied into the game.
- Subagent workflow the user likes: Claude is "the brain" (plans, reviews, commits, installs); subagents (opus, medium, background) do the work and never commit/push.

## How to work
- Tests: `tools/godot_test.sh --check-data` (data parity + ~385 tests, 4-10 min). Wrap in `flock /tmp/dl_test.lock ...`. Data: edit `tools/godot_additions.mjs` / `tools/origins.mjs`, then `node tools/export_godot_data.mjs` (never hand-edit `godot/data/*.json`).
- GPU checks (Windows Godot): `/mnt/c/Godot/Godot_v4.7.2-stable_win64_console.exe --path "$(wslpath -w ~/dragon-ball/godot)" res://scenes/main.tscn -- --play=8 --zone=<id> --noui=1 --walk=2 --shot=C:/Users/Public/x.png --frames=400` (slot 8 only) or `res://scenes/world_preview.tscn -- --zone=<id> --focus=<landmark idx> --shot=...`. After timeouts: `taskkill.exe /F /IM Godot_v4.7.2-stable_win64_console.exe`.
- Planet terrain grids are baked in `godot/world/baked/` (keyed by a hash of the zone definition): any zone-data change makes that planet's grid stale (slow load, Earth ~25-30 min). Rebake all: `~/.cache/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path godot -s res://tools_bake_planets.gd` (about 1 h), then delete stale files (keep only keys of the current zones).
- Build + install: `cd godot && ~/.cache/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --export-release "Windows Desktop" "../build/windows/The Dragon Legend.exe"` then copy to `/mnt/c/Users/LAPTOP USD/AppData/Local/Programs/The Dragon Legend/The Dragon Legend.exe`.

## State at last update (2026-11-13)
- Last commit includes the building-by-building audit (30+ fixes), stand-on surfaces (`RuleZone.add_surface/surface_top/ground_at(x,z,reach_y)`, `world/landmark_collision.gd`), King Kae road painted on terrain, planets re-baked, 385 tests passing; that build is installed on the user's PC.
- Four subagents were launched on the leftovers (see below). Their results are NOT yet integrated unless a later commit says so.

## Where Claude stopped (updated 2026-12-13 ~01:40 ET)
0.0.8 is released. Since then (uncommitted unless a later commit says so):
- Christmas 0.0.9 previews (approved as previews only, NOT built yet): godot/tools_xmas_preview.gd/.tscn, renders in C:/Users/Public/xmas/. The real build needs: Santa hat, coat, gift sack, staff, elder face, Frost King parts (crown, horns, wings, crystal plates, ice aura) + 2 form looks + boss phases, fir tree/gift/snowman/lamp builders, snow on the hills around Snowpeak (Earth rebake), gift pickup item + gift-hunt quest.
- Character audit: godot/tools_charaudit.gd, renders C:/Users/Public/charaudit/.
- The user (asleep, wants it done by morning, "wait for token resets and continue") approved implementing the audit's recommendations NOW, including an ORIGINAL starter outfit/hair/palette for the character creator (no more hero gi as the default). Three subagents were launched:
  1. hair cap fix (Geo.cap winding) + hair strand shapes + aura rework (fx/);
  2. cel shading + outline LOD for everyone (+ settings toggle), real clothes/boots, face expressions + elder age, relaxed NPC idles;
  3. original creator defaults per race, NPC palette/material pass, NPC silhouettes.
- APPROVED 2026-12-13: build the Christmas update now. A 4th agent (X1) builds the world + gameplay part (event window Dec 15-Jan 6, tree/gift/snowman/lamp builders, Snowpeak snow + Earth rebake, gift pickup + 25-gift hunt, Grandpa Frost quest chain, Frost King boss phases). After the 3 visual agents finish, launch X2 for the Christmas character parts (Santa hat, coat, sack, staff, Grandpa Frost look with the new elder age, 5 winter outfits mapped to unlock flags santa_gi/cozy_sweater/winter_cloak/ribbon_vest/snowflake_robe, Frost King looks + form looks FrostKingStorm/FrostKingCrystal, ice aura style).
- NOT approved yet (user: 'later'): redesigning the named near-copy characters / races / forms, publishing/releasing.
Next steps: wait for the three reports (resume any stopped on a rate limit), run `flock /tmp/dl_test.lock tools/godot_test.sh --check-data` until 0 failures, measure in-game fps on earth_plains/amber_city (must not drop badly), commit own files, back up the save, check tasklist, export + install, report to the user in Vietnamese with before/after images. Do NOT push or release unless the user says.
