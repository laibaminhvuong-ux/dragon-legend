# TASK I2: Instant Transfer ideas round 2 + small UI polish (auto queue, user approved 2026-12-13)

Read AGENT_HANDOFF.md, preface.md, task_i_transfer_ideas.md, task_u2_ui_apply.md (UI now uses UiKit styles: build
every new UI with UiKit/UiStyle so it follows the 3 styles and their sounds), reports/2026-12-13-transfer-ideas.md.
Keyboard/mouse only. Original text (humanizer). All Instant Transfer features stay gated behind learning it.

1. Ki Mark pins on the world map (N): each mark shows as a small style-coloured pin with its name on hover; clicking a
   pin asks "Transfer here?" and uses the same transfer path (same blocks/cooldown). Marks on other maps show on that
   map's view. Test.
2. Camera glide: on an in-map transfer the camera glides 0.3 s from the departure to the arrival (ease in/out, no
   clipping through terrain: keep above ground_at + margin), so the afterimage and landing are visible; cross-map
   transfers keep the current cut. Respect cutscene/camera locks.
3. Teammate summon (co-op): a "Call teammates" row in the picker sends an invite; each teammate gets a small UiKit
   notice "<name> is calling you · Go / Not now" (expires after 20 s); Go = the existing teammate jump to the caller.
   Host-side via room commands like `transfer`; refused states as before. Network test.
4. Time Nexus unlock notice: when Rift Patrol unlocks (main story finished), a one-time notice like the event notice
   ("The Time Nexus is open · Go now / Later"); Go now = transfer/waypoint to the Time Nexus entry as the Event Map does.
5. Polish seen in U2 screenshots: the boss phase toast "Gyran — Fracture!" overlaps the tutorial card at top centre
   (C:/Users/Public/ui_apply/s1_boss.png): give phase toasts a slot that never overlaps (or merge with the big phase
   pop); the RPG-menu error plays the error sound then the toast sound on top (play only one); Neon Ki HP text overflows
   its bar at 5-digit values (s3_pause.png): fit/shrink.

Done: full suite `--check-data` under flock, GPU shots in each relevant style to C:/Users/Public/transfer3/, log in
.agent-handoff/. Do not commit/push. Never kill the user's game (tasklist.exe).
