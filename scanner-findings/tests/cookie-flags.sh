#!/bin/sh
# Test: every cookie a URL sets over HTTPS must carry Secure and HttpOnly.
# Usage: cookie-flags.sh https://host/path [names allowed without HttpOnly, comma separated]
# Environment: SAMESITE_NONE="name1,name2" lists cookies that must keep SameSite=None (sign-in
# callbacks, embeds). They fail if SameSite is anything else, which catches a proxy rewrite.
# The SameSite value of every cookie is printed. A URL that sets no cookie fails, because then
# the test proved nothing.
# Exit 0 = pass, 1 = fail, 2 = not tested. Needs: POSIX sh, curl, awk, grep, sed, tr, head; exits 2 if one is missing.
url="$1"; js_ok=",$2,"; none_ok=",${SAMESITE_NONE:-},"
[ -n "$url" ] || { echo "usage: $0 url [names]"; exit 2; }
for t in curl awk grep sed tr head; do command -v "$t" >/dev/null 2>&1 || { echo "ERROR $t not found, nothing tested"; exit 2; }; done
resp=$(curl -sk -o /dev/null -D - --max-time 10 "$url" 2>/dev/null) || { echo "ERROR $url unreachable, nothing tested"; exit 2; }
resp=$(printf '%s\n' "$resp" | tr -d '\r')
printf '%s\n' "$resp" | head -n 1 | grep -q '^HTTP/' || { echo "ERROR $url no HTTP response, nothing tested"; exit 2; }
# Header names in any case (HTTP header names are case-insensitive).
cookies=$(printf '%s\n' "$resp" | awk '{ i = index($0, ":"); if (i == 0) next
  if (tolower(substr($0, 1, i - 1)) != "set-cookie") next
  v = substr($0, i + 1); sub(/^[ \t]+/, "", v); print v }')
[ -n "$cookies" ] || { echo "FAIL $url set no cookie, nothing tested"; exit 1; }
printf '%s\n' "$cookies" | { rc=0; while IFS= read -r c; do
  name=${c%%=*}; lc=$(printf '%s' "$c" | tr 'A-Z' 'a-z')
  ss=$(printf '%s' "$lc" | sed -n 's/.*;[[:space:]]*samesite[[:space:]]*=[[:space:]]*\([a-z]*\).*/\1/p'); ss=${ss:-unset}
  miss=""
  printf '%s' "$lc" | grep -Eq ';[[:space:]]*secure[[:space:]]*(;|$)' || miss="$miss Secure"
  case "$js_ok" in *",$name,"*) ;; *) printf '%s' "$lc" | grep -Eq ';[[:space:]]*httponly[[:space:]]*(;|$)' || miss="$miss HttpOnly";; esac
  case "$none_ok" in *",$name,"*) [ "$ss" = "none" ] || miss="$miss SameSite=None(got $ss)";; esac
  if [ -n "$miss" ]; then echo "FAIL $url cookie $name lacks:$miss ($c)"; rc=1; else echo "ok   $url cookie $name samesite=$ss ($c)"; fi
done; exit $rc; }
