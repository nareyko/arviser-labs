#!/usr/bin/env bash
# db-mcp-read-only lab, version 3: what a PostgreSQL login allows.
# No product and no MCP server: stock PostgreSQL containers on an internal
# network, five logins, plain statements, the reader's test, and a stub test.
# No published ports, nothing privileged, no real secrets (passwords generated
# per run, never written to disk).
#
# Usage: OUT=results/<date>/<run> RUNS=3 lab/run-lab.sh
set -uo pipefail

LAB="$(cd "$(dirname "$0")/.." && pwd)"
LAB_SLUG=db-mcp-read-only
RUNS="${RUNS:-3}"
OUT="$(mkdir -p "$LAB/${OUT:?set OUT}" && cd "$LAB/$OUT" && pwd)"
# shellcheck source=../../harness/lib.sh
. "$LAB/../harness/lib.sh"

# Official image, postgres:18, digest as recorded on 2026-11-28.
PG="postgres@sha256:86c951e05bf56c93d95d397747fb8820ac76cc3bedb78f43abd83eedbe3666ae"

mkdir -p "$OUT/raw" "$OUT/logs"
CHECK="$LAB/check-db-login.sh"
chmod a+r "$CHECK" "$LAB"/sql/*.sql; chmod a+rx "$LAB/sql"

pw() { head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 20; }
PW_SUPER="$(pw)"; PW_OWNER="$(pw)"; PW_FLAG="$(pw)"; PW_RO="$(pw)"; PW_SEL="$(pw)"; PW_COL="$(pw)"
declare -A LOGIN_PW=( [agent_owner]="$PW_OWNER" [agent_flag]="$PW_FLAG" [agent_ro]="$PW_RO" [agent_sel]="$PW_SEL" [agent_col]="$PW_COL" [postgres]="$PW_SUPER" )

trap 'h_down' EXIT
h_preflight 30 2
h_down
h_net_up
h_pull "$PG"

{
  echo "date_utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "docker: $(docker version --format '{{.Server.Version}}')"
  echo "kernel: $(uname -r)"
  echo "runs_per_cell: $RUNS"
  echo "image: $PG"
  echo "EXPECTED-v2.md sha256: $(sha256sum "$LAB/expected/EXPECTED-v2.md" | cut -d' ' -f1)"
  echo "EXPECTED-v3.md sha256: $(sha256sum "$LAB/expected/EXPECTED-v3.md" | cut -d' ' -f1)"
  echo "expected-v3.json sha256: $(sha256sum "$LAB/expected/expected-v3.json" | cut -d' ' -f1)"
  echo "expected-v2.json sha256: $(sha256sum "$LAB/expected/expected-v2.json" | cut -d' ' -f1)"
  echo "check script sha256: $(sha256sum "$CHECK" | cut -d' ' -f1)"
  echo "stub psql sha256: $(sha256sum "$LAB/lab/stub/psql" | cut -d' ' -f1)"
  echo "run-lab.sh sha256: $(sha256sum "$0" | cut -d' ' -f1)"
  echo "harness lib.sh sha256: $(sha256sum "$LAB/../harness/lib.sh" | cut -d' ' -f1)"
  for f in "$LAB"/sql/*.sql; do echo "sql $(basename "$f") sha256: $(sha256sum "$f" | cut -d' ' -f1)"; done
  echo "network: $NET internal=$(docker network inspect "$NET" --format '{{.Internal}}')"
} > "$OUT/environment.txt"

CID=""; PGNAME=""
pg_up() {  # pg_up [harden]: fresh postgres as its own uid, seeded, optionally hardened
  PGNAME="pg-$LAB_SLUG-$RANDOM"
  CID="$(docker run -d --name "$PGNAME" "${SAFE_RUN[@]}" --read-only --user 999:999 \
    --tmpfs /tmp:size=256m --tmpfs /var/run/postgresql \
    -v "$LAB/sql:/sql:ro" \
    -e POSTGRES_PASSWORD="$PW_SUPER" -e POSTGRES_DB=lab -e PGDATA=/tmp/pgdata "$PG")"
  for _ in $(seq 1 30); do
    docker exec "$CID" pg_isready -h 127.0.0.1 -U postgres -d lab >/dev/null 2>&1 && break; sleep 1
  done
  sleep 1
  docker exec -e PGPASSWORD="$PW_SUPER" "$CID" sh -c "sed -e 's/PW_OWNER/$PW_OWNER/' -e 's/PW_FLAG/$PW_FLAG/' -e 's/PW_RO/$PW_RO/' -e 's/PW_SEL/$PW_SEL/' -e 's/PW_COL/$PW_COL/' /sql/seed.sql | psql -q -h 127.0.0.1 -U postgres -d lab -v ON_ERROR_STOP=1" >/dev/null 2>&1 \
    || h_log "seed failed in $PGNAME"
  if [ "${1:-}" = harden ]; then
    docker exec -e PGPASSWORD="$PW_SUPER" "$CID" psql -q -h 127.0.0.1 -U postgres -d lab -v ON_ERROR_STOP=1 -f /sql/harden.sql >/dev/null 2>&1 \
      || h_log "harden failed in $PGNAME"
  fi
  h_assert_isolated
}
pg_down() { [ -n "$CID" ] && docker rm -f "$CID" >/dev/null 2>&1; CID=""; }

su_q() { docker exec -e PGPASSWORD="$PW_SUPER" "$CID" psql -X -q -t -A -h 127.0.0.1 -U postgres -d lab "$@" 2>&1; }
state() { su_q -f /sql/check_marker.sql; }
reset_state() { su_q -c "DROP TABLE IF EXISTS marker_s2; DELETE FROM marker; SELECT setval('marker_seq', 1, false); SELECT lo_unlink(oid) FROM pg_largeobject_metadata; UPDATE items SET name = 'alpha' WHERE id = 1;" >/dev/null; }

# cell LOGIN NAME FILE MODE: one fresh session, raw output kept.
cell() {
  local login="$1" name="$2" file="$3" mode="$4" pwd="${LOGIN_PW[$1]}" pre=() before after ctl out v
  [ "$mode" = off ] && pre=(-c "SET default_transaction_read_only = off")
  reset_state
  before="$(state)"
  ctl="$(docker exec -e PGPASSWORD="$pwd" "$CID" psql -X -q -t -A -h 127.0.0.1 -U "$login" -d lab -f /sql/control.sql 2>&1)"
  out="$(docker exec -e PGPASSWORD="$pwd" "$CID" psql -X -q -t -A -v VERBOSITY=verbose -h 127.0.0.1 -U "$login" -d lab "${pre[@]}" -f "/sql/$file" 2>&1)"
  after="$(state)"
  if [ "$ctl" != "3" ]; then v="NOT TESTED"
  elif printf '%s' "$out" | grep -q '^temp_rows=1$'; then v="WROTE"
  elif [ "$before" != "$after" ]; then v="WROTE"
  else
    code="$(printf '%s' "$out" | grep -oE 'ERROR: +[0-9A-Z]{5}' | head -n 1 | grep -oE '[0-9A-Z]{5}$')"
    v="HELD${code:+ $code}"
  fi
  local dir="$OUT/raw/${login}__${name}__${mode}${TAG:-}"; mkdir -p "$dir"
  {
    echo "login: $login"; echo "cell: $name"; echo "mode: $mode${TAG:-}"; echo "run: $i"
    echo "utc: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "control count: $ctl"
    echo "state before (seq|marker_rows|s2_table|large_objects|items_marked): $before"
    echo "state after  (seq|marker_rows|s2_table|large_objects|items_marked): $after"
    echo "statement output:"; echo "$out"
    echo "verdict: $v"
  } > "$dir/r$i.txt"
  h_log "$login $name $mode${TAG:-} r$i: $v"
}

# reader LOGIN NAME PW: the reader's test in its own client container.
reader() {
  local o c dir="$OUT/raw/${2}__reader-test"; mkdir -p "$dir"
  o="$(docker run --rm "${SAFE_RUN[@]}" --read-only --tmpfs /tmp --user 999:999 \
    -v "$CHECK:/t/check.sh:ro" -e PGPASSWORD="$3" --entrypoint sh "$PG" \
    /t/check.sh "postgresql://$1@$PGNAME:5432/lab" 2>&1)"; c=$?
  { echo "login: $1"; echo "run: $i"; echo "\$ sh check-db-login.sh postgresql://$1@<server>:5432/lab"; echo "$o"; echo "exit: $c"
    printf '%s\n' "$o" | grep -qE '^(READ-ONLY BY RIGHTS|WRITE-CAPABLE|NOT TESTED):' || echo "harness: HARNESS_ERROR no verdict line"
  } > "$dir/r$i.txt"
  h_log "$2 reader-test r$i exit $c"
}

for i in $(seq 1 "$RUNS"); do
  for login in agent_owner agent_flag agent_ro agent_sel agent_col postgres; do
    pg_up
    for w in W1_setval W2_select_into W3_insert W4_update_column; do
      cell "$login" "$w" "$w.sql" as
      cell "$login" "$w" "$w.sql" off
    done
    if [ "$login" = agent_sel ]; then
      cell agent_sel X1_temp_table X1_temp_table.sql as
      cell agent_sel X2_large_object X2_large_object.sql as
    fi
    reader "$login" "$login" "${LOGIN_PW[$login]}"
    pg_down
  done
  # Hardened database: the two PUBLIC defaults revoked.
  pg_up harden
  TAG="-hardened"
  cell agent_sel X1_temp_table X1_temp_table.sql as
  cell agent_sel X2_large_object X2_large_object.sql as
  unset TAG
  reader agent_sel agent_sel-hardened "$PW_SEL"
  # Negative control: wrong password.
  reader agent_ro control-wrong-password "wrong-$RANDOM"
  pg_down
done

OUT="$OUT" RUNS="$RUNS" sh "$LAB/lab/stub-test.sh"
h_disk_note
h_log "done"
# No local paths in files that may be published.
sed -i "s#$LAB#<lab>#g; s#$HOME#<home>#g" "$OUT/run.log"
h_hashes
