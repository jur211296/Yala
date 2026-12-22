# Tickets

Rules and schema of `tickets/`. Folder name **is** `status`. Filename **is** `id` + `.md` (English kebab-case). Ids assigned by Claude since 2026-08-29.

## Schema

```yaml
---
id: <slug>                          # = filename without .md
status: backlog|in-progress|qa|done|blocked|discarded
priority: <one of the six below>    # only if the source had it
area: (if present on the source)
created: (if present on the source)
updated: 2026-08-26
source: YalaWiki/<origin path>
---
# Title
<original body>
```

Rules:

- `status` equals the parent folder. Moving the file and editing `status` is the same act.
- `priority` takes exactly one of six rungs, from most to least urgent:

  | value | what it means |
  |---|---|
  | `critical` | production emergency or a broken ship, right now. Reserved — it is not used "just in case". |
  | `very-high` | blocks publishing the current version: data at risk, or the user gets trapped with no way out. |
  | `high` | important. Includes the device-QA Jürgen has to run, as long as no open code path is a dead end. |
  | `medium` | a clear improvement, not urgent. |
  | `low` | nice-to-have. |
  | `very-low` | polish, far-off tooling, housekeeping docs. |

- Omit `priority` when the source did not have a real value. Do not invent it.
- Closed write-ups (bugs `closed`/`fixed`, backlog `done`/`cancelled`) are **not** copied.
- Last line of a migrated body: `migrated from YalaWiki <path> @ 1934e8ad`.
- Do not invent PASS or close a ticket.
- QA fields (optional, set by `/qa`): `qa-status` · `qa-date` · `qa-notes` (one line, no quotes, no accents).
  `qa-status` values: `passed` (seen on screen) · `needs-testing` · `not-replicable` (closed without a visual
  PASS because there is no reasonable script in the simulator or on a device — owner override, 2026-09-16) ·
  `absorbed` (its whole check lives in another open ticket, named in `qa-notes`).

Source repo for absorption: `jur211296/YalaWiki` @ `1934e8ad`. This environment could not read that repo (GitHub App sees only `jur211296/Yala`). Bodies are **not** invented. Paths below are the owner map.

## Index

The index is **generated**, not written: `docs/TICKETS-INDEX.md`, built from `tickets/<status>/<id>.md` by
`python3 scripts/indice_tickets.py --apply`. It is in `.gitignore` and regenerates itself when a session opens,
in `/gate`, and after every pull, merge, checkout or rebase (since 2026-12-04). **Do not add rows anywhere:**
creating, moving or deleting the ticket file is the whole act. Until 2026-12-04 the index lived here and every
PR edited the same lines, so any two PRs conflicted on GitHub.
