# Agent handoff (read this first)

Every agent (Claude, Claude subagents, Codex) starts here and keeps it current. Index:

| File | What it holds |
|---|---|
| `COLLAB.md` | The tasks of the coming version, shared between Claude and Codex, and how it is released |
| `.agent-handoff/snapshot.md` | Current objective, status, active work, next actions, blockers |
| `.agent-handoff/workspace.md` | How to work in this repo: tests, renders, data export, bake, build/install, rules |
| `.agent-handoff/decisions.md` | Decisions the user made, with dates |
| `.agent-handoff/work-log.md` | One entry per finished task or agent switch (newest last) |
| `.agent-handoff/validation.md` | Last test/fps/render results |
| `.agent-handoff/backlog.md` | Approved-but-not-done and waiting-for-approval items |
| `.agent-handoff/risks.md` | Known risks and open questions |

## Protocol
1. Before working: read `snapshot.md`, `decisions.md`, and the part of `backlog.md` you were given.
2. While working: never undo another agent's in-progress files; small surgical edits.
3. When you finish a task (or hand over, or run out of tokens): append an entry to `work-log.md` (date, agent/task, files changed, tests, screenshots, what is left), update `snapshot.md` and `backlog.md` if they changed, and record test/fps results in `validation.md`.
4. Only the coordinating Claude session commits, pushes and publishes, by the release steps in `COLLAB.md` (the user's standing permission of 2026-12-31). Codex and subagents never do.

## Reports
After every finished task, write a report (skill `task-report`, ~/.claude/skills/task-report/SKILL.md): done / checked / not done / 3-5 ideas the user could add; save it to `.agent-handoff/reports/<date>-<slug>.md`.
