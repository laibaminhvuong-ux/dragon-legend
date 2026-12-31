# The Dragon Legend: instructions for Claude and every subagent

Read `AGENT_HANDOFF.md` and the files it lists in `.agent-handoff/` before doing anything; follow its protocol: when you finish a task, switch agents, or run low on tokens, append to `.agent-handoff/work-log.md` and update `snapshot.md` / `backlog.md` / `validation.md`. Also read `AGENTS.md` and the bottom of `COLLABORATION.md`.

`COLLAB.md` is the one file where Claude shares the work with Codex. The coordinating Claude session keeps it, reviews what Codex finishes there, and when every task of the version is done it commits, installs and publishes with `tools/ship.sh`, as the file describes. The user gave standing permission for that on 2026-12-31. Subagents never commit or publish.
