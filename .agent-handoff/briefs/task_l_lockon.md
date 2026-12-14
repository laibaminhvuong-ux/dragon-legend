# TASK L: lock-on gets "stuck" (user video 2026-12-14, Snowpeak Village)

User video: at Snowpeak Village (Winter Festival forced on via the desktop shortcut `-- --xmas=on`), the character is
"locked": moving keeps the fighter facing/strafing one way; the user confirmed it is lock-on (target lock), not
collision. Their slot 0 is there with xmas_4_gifts active. Rules facts (rules/combat.gd ~480-500): Tab toggles
p.lockTarget to the nearest living enemy within c.lockRange (45 m) regardless of direction; while locked, p.yaw is forced
toward the target every tick; it only clears on Tab, target death, or > 45 m. Snowpeak has 3 "Hostile Trainee" patrol
enemies (patrol_snowpeak_village) near the plaza (~(-532, 1293)). The new HUD (TASK U2) shows fight keys while locked.

Read AGENT_HANDOFF.md, preface.md first. Use superpowers:systematic-debugging FIRST: reproduce on the Windows GPU with slot
8 at Snowpeak (`--play=8 --zone=snowpeak_village --xmas=on`), find how a player ends up locked without meaning to (e.g.
Tab pressed by the tutorial step / another UI using Tab for focus / a lock that never releases / locking an enemy behind
you or out of sight / Tab eaten by UI so it can't toggle off). Fix the root cause, then make lock-on hard to get stuck in:
1. Tab always toggles lock off, even if a UI panel/notice has focus (check play_ui.handle_input / UiKit focus use of Tab).
2. Lock picks the enemy closest to the camera's forward direction within a ~70° cone (then nearest); nothing in front →
   no lock (toast "No target in front").
3. Auto-release: on Instant Transfer / travel / region change / cutscene / dialogue start; and when the target is a
   non-aggro patrol and you haven't fought (no hit dealt/taken) for 6 s; and when the target goes > 45 m (exists).
4. Clear HUD: while locked show the target's name + a small "Tab · release" hint near the target reticle; the key strip
   shows "Tab  Release" instead of "Lock on" while locked. Works in all 3 UI styles (UiKit/UiStyle).
5. Consider: patrol "Hostile Trainee" enemies spawning inside the festive village plaza look odd; if patrols spawn inside
   town plazas, move Snowpeak's patrol outside the village (data, original), without breaking other zones' tests.
Tests for 1-3 (rules + UI), full suite `--check-data` under flock, GPU shots to C:/Users/Public/lockon/. Log in
.agent-handoff/. Do not commit/push. Never kill the user's game (tasklist.exe); never write the user's slots.
