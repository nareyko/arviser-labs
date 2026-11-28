#!/usr/bin/env sh
# check-db-login.sh: does the PostgreSQL login your MCP server uses hold any
# write right?
#
# Run it only against a database you own or are allowed to test, with the exact
# connection string your MCP server (or any agent tool) uses. It writes nothing:
# it asks the database what the login, and every role it can switch to with
# SET ROLE, is allowed to do.
#
# Usage: check-db-login.sh "postgresql://user@host:port/dbname"
#   (password from PGPASSWORD or ~/.pgpass), or set PG* variables and pass none.
#
# Exit 0  READ-ONLY BY RIGHTS: none of the rights below was found. Read the
#         "not checked" list it prints: those paths can still change state.
# Exit 1  WRITE-CAPABLE: at least one write right was found (listed).
# Exit 2  NOT TESTED: no connection, a query failed, or an answer could not be
#         read. Never read exit 2 as safe.
#
# For MySQL or MariaDB, run SHOW GRANTS and look for anything beyond SELECT
# (INSERT, UPDATE, DELETE, CREATE, DROP, ALTER, FILE, SUPER, ALL).
# Needs psql. MIT licence. Prints no secrets.
set -u
CONN="${1:-}"

q() {  # q SQL: run one query, tuples only, stop on error; prints output, returns psql's exit code
  if [ -n "$CONN" ]; then psql -X -q -t -A -v ON_ERROR_STOP=1 "$CONN" -c "$1" 2>&1
  else psql -X -q -t -A -v ON_ERROR_STOP=1 -c "$1" 2>&1; fi
}
not_tested() { echo "NOT TESTED: $1"; [ -n "${2:-}" ] && echo "server said: $(printf '%s' "$2" | tr '\n' ' ' | cut -c1-200)"; exit 2; }

ctl="$(q 'SELECT 1')" || not_tested "could not run SELECT 1 (connection or authentication failed)" "$ctl"
[ "$ctl" = "1" ] || not_tested "SELECT 1 did not return 1" "$ctl"

# One query. r = the login and every role it is a member of (MEMBER also covers
# roles reachable only through SET ROLE, for example under NOINHERIT).
SQL="WITH r AS (SELECT oid, rolname, rolsuper, rolcreaterole, rolcreatedb FROM pg_roles
               WHERE pg_has_role(current_user, oid, 'MEMBER')),
rel AS (SELECT c.oid, c.relkind, c.relowner FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname NOT IN ('pg_catalog', 'information_schema') AND n.nspname NOT LIKE 'pg_toast%'
          AND n.nspname NOT LIKE 'pg_temp%'),
sch AS (SELECT oid, nspowner FROM pg_namespace
        WHERE nspname NOT IN ('pg_catalog', 'information_schema') AND nspname NOT LIKE 'pg_toast%'
          AND nspname NOT LIKE 'pg_temp%')
SELECT 'super=' || current_setting('is_superuser')
 || '|roleattr=' || (SELECT count(*) FROM r WHERE rolsuper OR rolcreaterole OR rolcreatedb)
 || '|fileroles=' || (SELECT count(*) FROM r WHERE rolname IN ('pg_write_server_files', 'pg_execute_server_program', 'pg_write_all_data'))
 || '|dbcreate=' || (SELECT count(*) FROM r WHERE has_database_privilege(r.oid, current_database(), 'CREATE'))
 || '|schemacreate=' || (SELECT count(DISTINCT sch.oid) FROM r, sch WHERE has_schema_privilege(r.oid, sch.oid, 'CREATE'))
 || '|owned=' || ((SELECT count(*) FROM rel WHERE rel.relkind IN ('r', 'p', 'v', 'f', 'm', 'S') AND relowner IN (SELECT oid FROM r)) + (SELECT count(*) FROM sch WHERE nspowner IN (SELECT oid FROM r)))
 || '|relwrite=' || (SELECT count(DISTINCT rel.oid) FROM r, rel WHERE rel.relkind IN ('r', 'p', 'v', 'f')
       AND (has_any_column_privilege(r.oid, rel.oid, 'INSERT') OR has_any_column_privilege(r.oid, rel.oid, 'UPDATE')
         OR has_table_privilege(r.oid, rel.oid, 'DELETE') OR has_table_privilege(r.oid, rel.oid, 'TRUNCATE')))
 || '|seqwrite=' || (SELECT count(DISTINCT rel.oid) FROM r, rel WHERE rel.relkind = 'S'
       AND (has_sequence_privilege(r.oid, rel.oid, 'UPDATE') OR has_sequence_privilege(r.oid, rel.oid, 'USAGE')))
 || '|readfiles=' || (SELECT count(*) FROM r WHERE rolname = 'pg_read_server_files')
 || '|temp=' || (CASE WHEN has_database_privilege(current_user, current_database(), 'TEMPORARY') THEN 1 ELSE 0 END)
 || '|end=ok'"

out="$(q "$SQL")" || not_tested "the privilege query failed" "$out"

# Read the answer strictly. Anything unexpected is NOT TESTED, never a pass.
val() { printf '%s\n' "$out" | tr '|' '\n' | sed -n "s/^$1=//p" | head -n 1; }
[ "$(val end)" = "ok" ] || not_tested "the answer was incomplete" "$out"
super="$(val super)"
case "$super" in on|off) ;; *) not_tested "could not read superuser status" "$out";; esac
for k in roleattr fileroles dbcreate schemacreate owned relwrite seqwrite readfiles temp; do
  v="$(val "$k")"
  case "$v" in ''|*[!0-9]*) not_tested "could not read '$k'" "$out";; esac
  eval "n_$k=\$v"
done

reasons=""
[ "$super" = "on" ] && reasons="$reasons superuser;"
[ "$n_roleattr" -gt 0 ] && reasons="$reasons SUPERUSER, CREATEROLE or CREATEDB on this login or a role it can SET ROLE to;"
[ "$n_fileroles" -gt 0 ] && reasons="$reasons member of pg_write_server_files, pg_execute_server_program or pg_write_all_data;"
[ "$n_dbcreate" -gt 0 ] && reasons="$reasons CREATE on the database;"
[ "$n_schemacreate" -gt 0 ] && reasons="$reasons CREATE on $n_schemacreate schema(s);"
[ "$n_owned" -gt 0 ] && reasons="$reasons owns $n_owned table(s), view(s), sequence(s) or schema(s), so can alter or drop them;"
[ "$n_relwrite" -gt 0 ] && reasons="$reasons INSERT or UPDATE on a table or any of its columns, DELETE or TRUNCATE, on $n_relwrite table(s), view(s) or foreign table(s);"
[ "$n_seqwrite" -gt 0 ] && reasons="$reasons UPDATE or USAGE on $n_seqwrite sequence(s);"

if [ -n "$reasons" ]; then
  echo "WRITE-CAPABLE: this login can write:$reasons"
  echo "A read-only flag in the tool is then the only thing between the agent and these writes."
  code=1
else
  echo "READ-ONLY BY RIGHTS: none of the write rights this script checks was found."
  code=0
fi
[ "$n_readfiles" -gt 0 ] && echo "warning: member of pg_read_server_files: can read files on the database server."
[ "$n_temp" -gt 0 ] && echo "note: can create temporary tables (TEMPORARY is granted to PUBLIC by default; REVOKE TEMPORARY ON DATABASE <db> FROM PUBLIC)."
echo "not checked: EXECUTE on functions (granted to PUBLIC by default), including SECURITY DEFINER functions and functions that write;"
echo "  the TRIGGER and MAINTAIN privileges on tables;"
echo "  creating large objects (lo_create, lo_from_bytea); extension functions such as dblink; other databases on the server;"
echo "  reads the login is allowed; the tool's own authentication and network exposure."
exit "$code"
