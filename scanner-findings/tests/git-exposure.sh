#!/bin/sh
# Test: the web root must not serve a Git repository.
# Usage: git-exposure.sh https://host[/prefix]
# Fetches six files every non-empty repository has or usually has, plus a random path under
# /.git/:
#   HEAD         "ref: refs/..." or a 40-character hash
#   config       a [core] section
#   index        the binary magic "DIRC" at offset 0
#   logs/HEAD    a line that starts with two 40-character hashes
#   packed-refs  a line "<40 hex> refs/..."
#   description  the default "Unnamed repository" text
# A catch-all server answers all of them with the same 200 body as the random path; only then
# is a hit called a false positive. Any file that differs from the random body and has its
# repository content is a FAIL, so a block that covers only some paths (for example HEAD and
# config, which scanners request) still fails.
# Exit 0 = pass, 1 = fail (repository readable), 2 = not tested.
# Needs: POSIX sh, curl, dd, cmp, grep, tr; exits 2 if one is missing.
base="${1%/}"
[ -n "$base" ] || { echo "usage: $0 https://host[/prefix]"; exit 2; }
for t in curl dd cmp grep tr; do command -v "$t" >/dev/null 2>&1 || { echo "ERROR $t not found, nothing tested"; exit 2; }; done
tmp="${TMPDIR:-/tmp}/git-exposure.$$"
mkdir "$tmp" || { echo "ERROR cannot create $tmp, nothing tested"; exit 2; }
trap 'rm -rf "$tmp"' EXIT
get() { # path file -> prints status code (000 on no answer)
  c=$(curl -sk --max-time 10 -o "$2" -w '%{http_code}' "$base$1" 2>/dev/null) || c=000
  [ -f "$2" ] || : > "$2"
  echo "$c"
}
rand="/.git/no-such-file-$$"
rcode=$(get "$rand" "$tmp/random")
[ "$rcode" = "000" ] && { echo "ERROR $base unreachable, nothing tested"; exit 2; }
fail=0; differs=0; summary=""
for p in HEAD config index logs/HEAD packed-refs description; do
  f="$tmp/$(echo "$p" | tr '/' '_')"
  code=$(get "/.git/$p" "$f")
  summary="$summary $p=$code"
  [ "$code" = "000" ] && { echo "ERROR $base/.git/$p no answer, nothing tested"; exit 2; }
  if [ "$code" = "$rcode" ] && cmp -s "$f" "$tmp/random"; then continue; fi
  differs=1
  [ "$code" = "200" ] || continue
  hit=""
  tr -d '\r' < "$f" > "$f.txt"   # text checks ignore CR, so CRLF files are read the same way
  case $p in
    HEAD)        grep -Eq '^(ref: refs/|[0-9a-f]{40}$)' "$f.txt" && hit="ref or hash";;
    config)      grep -q '^\[core\]' "$f.txt" && hit="[core] section";;
    index)       [ "$(dd if="$f" bs=4 count=1 2>/dev/null)" = "DIRC" ] && hit="DIRC index";;
    logs/HEAD)   grep -Eq '^[0-9a-f]{40} [0-9a-f]{40} ' "$f.txt" && hit="reflog lines";;
    packed-refs) grep -Eq '^[0-9a-f]{40} refs/' "$f.txt" && hit="packed refs";;
    description) grep -q '^Unnamed repository' "$f.txt" && hit="default description";;
  esac
  if [ -n "$hit" ]; then
    echo "FAIL $base serves .git/$p ($hit)"; fail=1
    [ "$p" = config ] && grep -Eq 'url[[:space:]]*=[[:space:]]*https?://[^/@]+:[^/@]+@' "$f.txt" && echo "FAIL $base .git/config holds a remote URL with a credential"
  fi
done
echo "info random=$rcode$summary"
if [ $fail -eq 0 ]; then
  if [ $differs -eq 0 ] && [ "$rcode" = "200" ]; then echo "ok   $base catch-all: every /.git/ path returns the same 200 body"
  else echo "ok   $base no repository content in the six /.git/ files"; fi
fi
exit $fail
