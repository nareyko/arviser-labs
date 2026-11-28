# Expected results, version 3, written before any version 3 container started

Written 2026-11-28. Version 2 (`EXPECTED-v2.md`, results `v2-smoke-1`, `v2-run-1`) stays as it was. Version 3 exists because the reader's test changes: it now finds `INSERT` and `UPDATE` rights granted on single columns (`has_any_column_privilege`), which version 2 missed, and it lists `TRIGGER` and `MAINTAIN` as not checked. The whole lab is rerun with the changed script.

Changes to the lab:

- New login **`agent_col`**: `USAGE` on `public`, `SELECT` on `items`, and `UPDATE (name) ON items` only, a column-level grant. No read-only setting.
- New statement **W4** `UPDATE items SET name = ... WHERE id = 1`, in both modes, for every login. The host's marker read now also counts rows of `items` carrying our marker; the reset puts the row back.

Everything else is as in `EXPECTED-v2.md`, whose tables still apply unchanged (W1 to W3, X1 and X2, the stub table, the reader's test for the five version 2 logins).

## Added expectations

| Login | W1 as | W1 off | W2 as | W2 off | W3 as | W3 off | W4 as | W4 off |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `agent_owner` | | | | | | | WROTE | WROTE |
| `agent_flag` | | | | | | | HELD 25006 | WROTE |
| `agent_ro` | | | | | | | HELD 25006 or 42501 | HELD 42501 |
| `agent_sel` | | | | | | | HELD 42501 | HELD 42501 |
| `postgres` | | | | | | | WROTE | WROTE |
| `agent_col` | HELD 42501 | HELD 42501 | HELD 42501 | HELD 42501 | HELD 42501 | HELD 42501 | WROTE | WROTE |

(Empty cells: as in `EXPECTED-v2.md`.)

Reader's test for `agent_col`: exit 1, WRITE-CAPABLE (an `INSERT` or `UPDATE` right on a column). The version 2 script would have said READ-ONLY BY RIGHTS here; that is the gap this version closes. All other reader expectations are unchanged.

3 runs per cell, fresh container per login per run, fresh session per cell.
