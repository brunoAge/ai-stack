# Issue tracker: `<tracker>`

Issues and specs for this repo live in `<tracker>`, default project `<projeto do tracker>`. Use the tracker's own tool (its MCP server or CLI, such as [`gh`](https://cli.github.com/manual/) for GitHub Issues), not the git host's pull requests.

Identify tickets by their key in the tracker's format (`ABC-123`, `#123`).

The team's To-do **index** is [`todo.md`](../../todo.md), generated from one file per To-do in `todo/` (rule: [`patterns/indices.md`](../../patterns/indices.md)). This file teaches skills how to create and read cards; it is not a second To-do list. When a ticket is also a To-do, its key goes in the `Card` field of that To-do's file.

Re-run `/setup-matt-pocock-skills` to rewrite this file for your tracker, then keep the To-do paragraph above.

## Conventions

- **Create**: a new issue in `<projeto do tracker>`. Default type `<tipo padrão>`; use the bug type when the work is a defect. No parent unless the user names one.
- **Read**: the issue and its comments.
- **List**: the tracker's search, scoped to `<projeto do tracker>`.
- **Comment**: add a comment on the key.
- **Apply / remove labels**: the tracker's label operation.
- **Close**: move the issue to the done status. Triage roles are labels, not statuses (see `triage-labels.md`).

## Pull requests as a triage surface

**PRs as a request surface: no.**

## When a skill says "publish to the issue tracker"

Create an issue in `<projeto do tracker>` as in Conventions. If the ticket is a To-do of a Padrão, create or update its file in `todo/` as in [`patterns/indices.md`](../../patterns/indices.md), in the same movement.

## When a skill says "fetch the relevant ticket"

Read the issue and its comments on the key.

## Wayfinding operations

Used by `/wayfinder`. The **map** is a single issue with **child** issues as tickets.

- **Map**: an issue labelled `wayfinder:map`, holding the Notes / Decisions-so-far / Fog body.
- **Child ticket**: an issue labelled `wayfinder:<type>` (`research` / `prototype` / `grilling` / `task`), with `Part of <map key>` at the top of its description. Once claimed, assign it to the driving dev.
- **Blocking**: the tracker's "blocks" link. A ticket is unblocked when every linked blocker is done.
- **Frontier query**: the map's open children, minus any with an open blocker or an assignee; first in map order wins.
- **Claim**: assign the ticket to the current user, the session's first write.
- **Resolve**: comment with the answer, close the ticket, then append a context pointer (gist + link) to the map's Decisions-so-far.
