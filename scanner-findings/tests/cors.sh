#!/bin/sh
# Test: an API URL must not let an unlisted origin read its responses.
# Usage: cors.sh https://host/api/path [trusted-origin]
# Sends three GET requests: Origin https://evil.example.test, Origin null, and, if given, the
# trusted origin. Header names are matched in any case; values are trimmed of spaces and tabs,
# as browsers do.
# Fail when an unlisted origin (evil or null) gets "*" or its own value back, and when any
# response carries more than one Access-Control-Allow-Origin header or a comma-separated value
# (browsers reject both, so the trusted front end breaks).
# Exit 0 = pass, 1 = fail, 2 = not tested. Needs: POSIX sh, curl, awk, grep, sed, tr, head; exits 2 if one is missing.
url="$1"; trusted="$2"; bad="https://evil.example.test"
[ -n "$url" ] || { echo "usage: $0 url [trusted-origin]"; exit 2; }
for t in curl awk grep sed tr head; do command -v "$t" >/dev/null 2>&1 || { echo "ERROR $t not found, nothing tested"; exit 2; }; done
hdrs() { curl -sk -o /dev/null -D - --max-time 10 -H "Origin: $1" "$url" 2>/dev/null | tr -d '\r'; }
# Prints one line per header with the given (lower-case) name: the trimmed value in brackets.
values() { awk -v want="$1" '{ i = index($0, ":"); if (i == 0) next
  if (tolower(substr($0, 1, i - 1)) != want) next
  v = substr($0, i + 1); gsub(/^[ \t]+|[ \t]+$/, "", v); print "[" v "]" }'; }
rc=0
check() { # origin label
  r=$(hdrs "$1")
  printf '%s\n' "$r" | head -n 1 | grep -q '^HTTP/' || { echo "ERROR $url unreachable or no HTTP response, nothing tested"; exit 2; }
  all=$(printf '%s\n' "$r" | values access-control-allow-origin)
  acac=$(printf '%s\n' "$r" | values access-control-allow-credentials | head -n 1)
  n=$(printf '%s\n' "$all" | grep -c '^\[')
  first=$(printf '%s\n' "$all" | head -n 1)
  if [ "$n" -gt 1 ]; then echo "FAIL $url sends $n Access-Control-Allow-Origin headers to $2 origin $1: $(printf '%s' "$all" | tr '\n' ' ')"; rc=1; return; fi
  case "$first" in *,*) echo "FAIL $url sends a comma-separated Access-Control-Allow-Origin to $2 origin $1: $first"; rc=1; return;; esac
  if [ "$2" = trusted ]; then echo "info $url trusted origin $1 gets Access-Control-Allow-Origin: ${first:-none}"; return; fi
  if [ "$first" = "[*]" ]; then echo "FAIL $url allows any origin (Access-Control-Allow-Origin: [*], credentials: ${acac:-none})"; rc=1
  elif [ "$first" = "[$1]" ]; then echo "FAIL $url echoes unlisted origin $1 (credentials: ${acac:-none})"; rc=1
  else echo "ok   $url unlisted origin $1 gets Access-Control-Allow-Origin: ${first:-none}"; fi
}
check "$bad" unlisted
check null unlisted
[ -n "$trusted" ] && check "$trusted" trusted
exit $rc
