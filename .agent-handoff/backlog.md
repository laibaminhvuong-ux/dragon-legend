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
- TASK T leftovers: Instant Transfer has no gamepad button (all standard buttons taken; needs a pad chord or a radial menu); a co-op network test for the `transfer` command; maybe hide the tutorial panel while the picker is open.
