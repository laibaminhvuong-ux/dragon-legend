# Validation

- 2026-12-13 TASK G agent (guild hall + Event Map): full suite --check-data 494 passed, 0 failed (47 tables verified; concurrent R/C work in the tree). New tests test_guild_events 5/5, test_guild_hall 2/2, test_event_map 2/2. Amber City landmarks merge into 58 meshes (test_town limit 60: the hall uses 11 materials). GPU shots C:/Users/Public/guild/ (hall_front, hall_inside, event_map). No fps run (machine shared).

- 2026-12-13 X2 agent (Christmas character parts): full suite with --check-data 469 passed, 0 failed (data verified 45 tables); new test_xmas_parts 6/6. GPU renders C:/Users/Public/xmas_final/. No fps run: static cached meshes, the only animation is in the ice shader (no script), shards/ice aura have visibility ranges 90/120 m.

- 2026-12-13 task 1 agent (hair + aura): full suite 460 passed, 3 failed (X1 Christmas: test_story xmas quests, frost_king canon-name check, xmasgifts/xmaslamp colliders); new test_hair_fx_winding 2/2. fps A/B of aura sizes within noise (46-61 fps both ways, machine shared with other agents' renders).

- 2026-12-13 task 3 agent: full suite 458 passed, 5 failed (all Christmas X1 tests: xmas quests/event window/boss text "Frost"/xmas landmark colliders). Data check verified 45 tables. No fps run (static pieces only, no per-frame cost).

- 2026-12-13 task 2 agent: full suite 451 passed, 3 failed (Christmas tests from the in-progress X1 agent). fps not usable (machine overloaded by parallel agents).
- 2026-11-16 (0.0.8 + co-op fixes): 444 passed, 0 failed.
- 2026-12-13 X1 agent: full suite --check-data 469 passed, 0 failed (final X1 data, Earth grids 6fc66212). fps not measured (machine shared with other agents; dev PROF in the GPU shots: story_view ~16 ms/frame with 67 enemies, pre-existing load).
- 2026-12-13 TASK R agent: full suite --check-data 492 passed, 2 failed (world/test_town amber_city merged meshes and scenes/test_scene_staging ring ledge: concurrent TASK G guild-hall work); all rift/co-op/UI tests green (rift filter 24/24). GPU: C:/Users/Public/rift/results.png (results view with Continue story).
- 2026-12-13 TASK C agent: full suite --check-data 494 passed, 0 failed (incl. test_story_scenes, test_story_cutscenes, test_scene_staging). GPU (shared machine, fps 8-17 not meaningful): C:/Users/Public/cutscenes/ boss_talk, boss_clash, boss_handoff, m01_talk, before_fix_talk, before_fix_clash.
- 2026-12-13 TASK T agent (Instant Transfer on I + title-screen Events): full suite --check-data 503 passed, 0 failed (47 tables verified). New test_instant_transfer 6/6, test_transfer_ui 2/2. GPU shots C:/Users/Public/transfer/ (guild_picker, guild_fx, guild_arrive, guild_land, slot_screen, slot_events). No fps run.
- 2026-12-13 TASK W (website, local playwright 1440x900 + 390x844): bytes desktop 4899 -> 3740 KB, mobile 4281 -> ~2230 KB; third-party origins 2 -> 0; CLS 0; LCP = H1 text (~0.2-0.35 s local); imgs without dims 24 -> 1; console errors 0; duplicate ids 0; broken # anchors 0; canon-name scan of the site text clean (only "Android" the OS). Not checked: real Safari/iOS, live GitHub Pages.
- 2026-12-13 TASK I agent: see work-log for suite result. Filtered runs: transfer 24/24, test_sample 4/4. GPU shots C:/Users/Public/transfer2/ (guild_picker, guild_fx, guild_arrive, guild_land, event_notice), viewed. No fps run (shared GPU).
- 2026-12-13 TASK U agent: full suite --check-data 515 passed, 0 failed (new test_ui_styles 2/2). GPU mock shots C:/Users/Public/ui_styles/ (current, style1-3). No fps run (static mock tool).
