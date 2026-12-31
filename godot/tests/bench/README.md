# Heavy-fight CPU benchmark

From the repository root (Godot 4.7.2; on a fresh clone, first register classes
with the engine's `--headless --path godot --editor --import --quit`):

```sh
XDG_DATA_HOME=/tmp/dl-u1-user ~/.cache/godot/Godot_v4.7.2-stable_linux.x86_64 \
  --headless --path godot --script res://tests/bench/heavy_fight.gd -- \
  --frames=360 --warmup=120 --trials=3
```

The workload uses seed 731991, seasons off, a fresh level-80 Human on Earth,
66 existing enemies (ten provoked round the player), fixed 1/60 s simulation
steps and a repeatable input sequence. Player resources and the active enemies'
health refill before each step, outside the timed sections. Terrain/props and
landmark collision initialize before warmup. No player save is loaded or written.

Each trial reports mean, p50 and p95 **CPU milliseconds per simulation frame**:

- `rules`: `RuleGame.update`, including movement, combat and collision. Events are
  copied to a recorder here; effects consume them later, outside this timer.
- `fighters`: real `Fighter.update` and root transforms for player + active foes.
- `effects`: event dispatch, three extra beam casters every 30 steps,
  `SkillDirector` state/projectile synchronization and advance, and `FxPool` advance.
  Audio playback is disabled.

Use `--rules-only` to omit presentation and frame waits; `--active=66` for all
Earth trainees active; `--area=amber_city` for town ground; `--quality=low|medium|high`
for presentation tiers. `frames`, `warmup`, `trials`, `active` and `area` are configurable.
The script loads presentation after autoload startup (required for `--script`).

Headless numbers exclude GPU work, automatic AnimationPlayer/SkeletonModifier3D
processing, rendering, scene UI, streaming and audio. They are **not gameplay FPS**.
The same harness can run without `--headless` to submit graphics; explicit timers
still measure only the named CPU calls. Keep machine load and engine consistent;
compare the median of trial means. Concurrent edits to fighters/effects can shift
those timings independently of rules. Presentation is never connected back into
combat results. Every trial prints the exact final rules state/event digest.

## Unchanged-results oracle

`godot/tests/rules/heavy_fight_reference.json` was captured **before editing any
rules**, using `capture_replay.gd`. It contains exact digests for every frame of
four scenarios: sustained crowd, all 66 active, town ground, and a natural fight
without resource refills. Digests cover the save, every entity, projectile,
combat timing/action state and complete ordered event payloads for that frame.
Only the process-specific combat object ID inside event IDs is normalized; event
time and sequence are preserved. No numeric rounding or tolerance is applied.
The exact oracle was captured with Linux Godot 4.7.2; the same-process control
is also useful when checking a different OS or engine build.
Fixture worlds are isolated from the rest of the test suite. The normal test runner discovers
`test_heavy_fight_parity.gd`; runner changes are unnecessary.

Reference capture command (do **not** overwrite the oracle with optimized rules):

```sh
XDG_DATA_HOME=/tmp/dl-u1-user ~/.cache/godot/Godot_v4.7.2-stable_linux.x86_64 \
  --headless --path godot --script res://tests/bench/capture_replay.gd -- \
  --write=res://tests/rules/heavy_fight_reference.json
```

## Same-process control and diagnostic

For a causal rules-only comparison under changing machine load, replace the script
with `res://tests/bench/compare_motion.gd` (no user arguments). It alternates cached
and uncached height queries on two identical games, reversing order each frame,
with three trials of the same 120/360 warmup/measurement schedule. It prints CPU
ms/frame, percentage saved, actual terrain evaluation counts and checks state
and event equality every 60 steps and at the end. Both modes include identical
counting overhead; uncached mode bypasses the cache but retains scope entry/exit.
This is a diagnostic control, not a second archived pre-edit baseline.

`res://tests/bench/profile_noise.gd` reports inclusive, overlapping times for octave
noise, terrain height, ground and movement. Its timer overhead makes it diagnostic
only. It does not edit gameplay scripts or change generated terrain.
