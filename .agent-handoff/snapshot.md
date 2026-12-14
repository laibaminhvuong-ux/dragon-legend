# Snapshot (2026-12-13, overnight)

Objective: the 0.0.9 update = character visual pass + Christmas event, finished, tested and installed on the user's PC by morning. No push/release.

In progress (subagents, uncommitted):
1. Hair + aura: DONE (see work-log). Suite 460/463, the 3 failures are X1 Christmas tests.
2. Shading/clothes/faces/idles: DONE (see work-log). Tests 451/454 at its run; the 3 failures were the Christmas agent's unfinished work.
3. Creator defaults (original starter look per race) + NPC palettes + silhouettes: DONE (see work-log).
4. X1 Christmas world + gameplay: DONE (see work-log); Earth re-baked; suite 469/469.
5. X2 Christmas character parts: DONE (see work-log; suite 469/469 with --check-data).
Next: full suite, quiet-machine fps on earth_plains/amber_city, commit, back up save, install, report to the user in Vietnamese with images.


## 2026-12-13 09:15 status
All feature work done and tests green (469/469), but a severe fps regression blocks the install (earth_plains 4 fps vs ~41 at HEAD). Perf agent is bisecting and fixing. After it: re-measure, commit, back up save, install, report to the user.

## 2026-12-13 ~10:00
0.0.9 work committed (385b591) and installed on the user's PC. Open: measure fps on an idle GPU (close Roblox first); user to playtest; later: distinctiveness redesign and release (both need the user's go-ahead).

## 2026-12-13 afternoon
0.0.9 (c173303) installed; all 6 local saves hold the Winter Festival items. Now running: TASK G guild hall + event map, TASK R continuous Rift story, TASK C skippable cutscenes (briefs in .agent-handoff/briefs/). Then: full suite, commit, back up save, install, report. No push/release.
- TASK R (continuous Rift story) DONE: see work-log; hooks for TASK C in COLLABORATION.md.
- TASK C (story cutscenes + staged boss scenes) DONE: see work-log; notes in COLLABORATION.md.

- TASK G (guild hall + Event Map): DONE (see work-log); suite 494/494 at its run.
- TASK T (Instant Transfer on I, learned from the Yardrat quest; title-screen Events button + panel): DONE (see work-log); uncommitted.
- TASK W (website audit + "What's next" section): DONE locally, see work-log and reports/2026-12-13-website-audit.md; not committed, not published (needs the user's go-ahead, then tools/publish_site.sh).
- TASK W2 (cinematic hero + motion): committed 485207a. W2b (label-free close-up reel, countdown, install steps): DONE locally, not committed/published.
- TASK U phase 1 (3 UI style mockups): DONE, waiting for the user's pick (C:/Users/Public/ui_styles/style1-3.png vs current.png); phase 2 plan in backlog.md.
- TASK I (teammate jump, new Instant Transfer fx, Ki Marks, event-start notice): DONE (see work-log); uncommitted.
- TASK U2 (3 UI styles selectable in Settings, per-style UI sounds, boss-bar phase break): DONE (see work-log); uncommitted, shares play_ui/main.gd with TASK I.
- TASK I2 (Ki Mark map pins, 0.3 s transfer camera glide, Call teammates, Time Nexus notice, UI polish): DONE (see work-log); uncommitted. Suite 526/526.

## 2026-12-14
- TASK L (lock-on stuck at Snowpeak): DONE (see work-log), uncommitted. Cone lock on camera aim, auto-release (area change, dialogue, cutscene, transfer, calm trainee 6 s), Tab always releases, HUD "Tab Release" + reticle hint, town trainees camp outside the town edge.
