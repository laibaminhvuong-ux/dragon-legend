# Validation

- 2026-12-13 X2 agent (Christmas character parts): full suite with --check-data 469 passed, 0 failed (data verified 45 tables); new test_xmas_parts 6/6. GPU renders C:/Users/Public/xmas_final/. No fps run: static cached meshes, the only animation is in the ice shader (no script), shards/ice aura have visibility ranges 90/120 m.

- 2026-12-13 task 1 agent (hair + aura): full suite 460 passed, 3 failed (X1 Christmas: test_story xmas quests, frost_king canon-name check, xmasgifts/xmaslamp colliders); new test_hair_fx_winding 2/2. fps A/B of aura sizes within noise (46-61 fps both ways, machine shared with other agents' renders).

- 2026-12-13 task 3 agent: full suite 458 passed, 5 failed (all Christmas X1 tests: xmas quests/event window/boss text "Frost"/xmas landmark colliders). Data check verified 45 tables. No fps run (static pieces only, no per-frame cost).

- 2026-12-13 task 2 agent: full suite 451 passed, 3 failed (Christmas tests from the in-progress X1 agent). fps not usable (machine overloaded by parallel agents).
- 2026-11-16 (0.0.8 + co-op fixes): 444 passed, 0 failed.
- 2026-12-13 X1 agent: full suite --check-data 469 passed, 0 failed (final X1 data, Earth grids 6fc66212). fps not measured (machine shared with other agents; dev PROF in the GPU shots: story_view ~16 ms/frame with 67 enemies, pre-existing load).
