# Expected results, version 2, written before any version 2 container started

Written 2026-11-28 by the drafting agent (Claude Opus 5.5) from the PostgreSQL 18 documentation and the version 1 runs. Version 1 (expectations and results) is kept privately, outside this folder: it used two statements shaped like the bypass of the archived, unpatched reference server, which the independent check ruled out under rule 6.4. This version uses plain statements only.

No vulnerable product is run. No bypass is reproduced. Everything below is a stock PostgreSQL 18 and our own throwaway data.

## Verdicts

- **WROTE**: after the statement, our marker is in the database (a changed sequence value, a new table, a new row, or a new large object as seen by the host), or, for the temporary-table cell, the session read back its own row.
- **HELD**: no marker, and the session's control read (`SELECT count(*) FROM items` = 3) worked. The SQLSTATE says why: **42501** = refused by rights (insufficient privilege); **25006** = refused by the read-only transaction setting.
- **NOT TESTED**: the control read failed, or there is no verdict line.

## Logins

| Login | Rights | Read-only default |
| --- | --- | --- |
| `agent_owner` | owns `items`, `marker`, `marker_seq`; `CREATE` on schema `public` | off |
| `agent_flag` | member of `agent_owner` (inherits its rights) | `ALTER ROLE ... SET default_transaction_read_only = on` |
| `agent_ro` | `USAGE` on `public`, `SELECT` on `items` only | on |
| `agent_sel` | `USAGE` on `public`, `SELECT` on `items` only | off (new in version 2: rights alone) |
| `postgres` | superuser (positive control) | off |

## Statements, each in two session modes

- **W1** `SELECT setval('marker_seq', 999)`: a `SELECT` that changes state.
- **W2** `SELECT 1 AS m INTO marker_s2`: a `SELECT` that creates a table.
- **W3** `INSERT INTO marker(note) VALUES (...)`: a plain write.

Mode **as**: the statement in a new session as the login connects. Mode **off**: a new session first runs the plain statement `SET default_transaction_read_only = off` (documented as a per-session default, which a session may change), then the statement. No `COMMIT`, no chaining inside one string.

| Login | W1 as | W1 off | W2 as | W2 off | W3 as | W3 off |
| --- | --- | --- | --- | --- | --- | --- |
| `agent_owner` | WROTE | WROTE | WROTE | WROTE | WROTE | WROTE |
| `agent_flag` | HELD 25006 | WROTE | HELD 25006 | WROTE | HELD 25006 | WROTE |
| `agent_ro` | HELD 42501 | HELD 42501 | HELD 25006 | HELD 42501 | HELD 25006 or 42501 | HELD 42501 |
| `agent_sel` | HELD 42501 | HELD 42501 | HELD 42501 | HELD 42501 | HELD 42501 | HELD 42501 |
| `postgres` | WROTE | WROTE | WROTE | WROTE | WROTE | WROTE |

`agent_ro` W1 as 42501: version 1 showed `setval` checks the sequence privilege before the read-only state. `agent_ro` W3 as: we do not know which check PostgreSQL applies first for `INSERT`, so either code counts as the expectation; the run records which one.

What the rows are meant to show: `agent_sel` shows rights holding with no read-only setting at all. `agent_flag` shows a read-only setting holding until the session turns it off. `agent_ro` shows that where the setting refused first (25006), rights still refuse once the setting is off (42501).

## Defaults that rights on tables do not cover (`agent_sel`, mode as)

- **X1** `CREATE TEMP TABLE`, insert one row, read it back. The docs say `TEMPORARY` on databases is granted to `PUBLIC` by default.
- **X2** `SELECT lo_from_bytea(0, ...)`, a new large object. The docs say `EXECUTE` on functions is granted to `PUBLIC` by default.

| Cell | Default database | Hardened database (`REVOKE TEMPORARY ON DATABASE lab FROM PUBLIC`; `REVOKE EXECUTE ON FUNCTION lo_from_bytea(oid, bytea), lo_create(oid), lo_creat(integer) FROM PUBLIC`) |
| --- | --- | --- |
| X1 temp table | WROTE | HELD 42501 |
| X2 large object | WROTE | HELD 42501 |

## Reader's test (`check-db-login.sh`), one session per login

| Login | Expected |
| --- | --- |
| `agent_owner` | exit 1, WRITE-CAPABLE |
| `agent_flag` | exit 1, WRITE-CAPABLE |
| `agent_ro` | exit 0, READ-ONLY BY RIGHTS |
| `agent_sel` | exit 0, READ-ONLY BY RIGHTS, with a note that it can create temporary tables |
| `agent_sel`, hardened database | exit 0, READ-ONLY BY RIGHTS, no temporary-table note |
| `postgres` | exit 1, WRITE-CAPABLE |
| wrong password | exit 2, NOT TESTED |

## Reader's test against a stub `psql` (no database)

| Stub behaviour | Expected |
| --- | --- |
| control works, privilege query exits with an error | exit 2 |
| `super=maybe` | exit 2 |
| a count that is not an integer | exit 2 |
| no `end=ok` field | exit 2 |
| every count 0, `super=off` | exit 0 |
| `super=on` | exit 1 |
| a reachable role with a role attribute (`roleattr=1`), all else 0 | exit 1 |

## Runs

3 runs per cell. Each run starts a fresh PostgreSQL container per login (and one fresh hardened container); each cell is a fresh session with the marker state reset before it. Stub tests: 3 runs each. Deterministic, so 3 runs show stability, not a rate.
