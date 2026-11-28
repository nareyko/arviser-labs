#!/usr/bin/env sh
# Runs check-db-login.sh against a stub psql (no database). MIT licence.
# Usage: OUT=<run folder> RUNS=3 sh lab/stub-test.sh
set -u
LAB="$(cd "$(dirname "$0")/.." && pwd)"
for mode in query_error super_maybe count_not_integer no_end all_zero super_on reachable_roleattr; do
  d="$OUT/raw/stub__$mode"; mkdir -p "$d"
  i=1
  while [ "$i" -le "${RUNS:-3}" ]; do
    o="$(env -i PATH="$LAB/lab/stub:/usr/bin:/bin" STUB_MODE="$mode" sh "$LAB/check-db-login.sh" 2>&1)"; c=$?
    { echo "stub: $mode"; echo "run: $i"; echo "$o"; echo "exit: $c"; } > "$d/r$i.txt"
    i=$((i + 1))
  done
done
