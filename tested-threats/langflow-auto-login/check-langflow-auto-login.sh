#!/bin/sh
# check-langflow-auto-login.sh: does an unauthenticated request to your own
# Langflow instance get a token from the auto_login endpoint?
#
# Record: GHSA-fjgc-vj2f-77hm / CVE-2026-9103 (Langflow before 1.13.0 in the
# default configuration, and any version with LANGFLOW_AUTO_LOGIN=true).
#
# Usage: sh check-langflow-auto-login.sh https://langflow.internal.example
#        INSECURE=1 sh check-langflow-auto-login.sh https://...   (self-signed TLS)
#
# The route in Langflow's source is GET /api/v1/auto_login (login router,
# no prefix, at v1.10.0 to v1.13.4). The advisory writes
# /api/v1/login/auto_login, which Langflow answers with 404. This script asks
# /api/v1/auto_login first and the advisory's path only if the first is 404.
#
# Sends one GET request without credentials (two if the first gives 404).
# Never prints, stores or reuses a token: if one comes back, the script reports its length and drops it.
# Run it only against an instance you own or are allowed to test.
#
# Exit codes (fail closed: only exit 0 means "not exposed"):
#   0  NOT EXPOSED  Langflow itself answered 403 "auto login is disabled"
#   1  EXPOSED      the answer carried an access token
#   2  NOT TESTED   no answer, timeout, redirect, 404, 5xx, or an answer this
#                   script cannot attribute to Langflow
#   3  BLOCKED      something answered 401/403 without Langflow's own message,
#                   for example a proxy rule or a gateway login. That protects
#                   this network path only; it says nothing about the setting
#                   in Langflow. Run the script again from inside the network.
# Version 5, 2026-11-28 (v5: curl -q, so a local .curlrc cannot change the
# request; v4: informational output lines removed, verdicts unchanged; v3: fix
# lines point to Langflow's upgrade guide; v1 asked only the advisory's path).
# MIT licence.

set -u

say() { printf '%s\n' "$*"; }

if ! command -v curl >/dev/null 2>&1; then
  say "NOT TESTED: curl is not installed"; exit 2
fi

base="${1:-}"
case "$base" in
  http://*|https://*) ;;
  *) say "NOT TESTED: give the base URL, for example https://langflow.internal.example"; exit 2 ;;
esac
base="${base%/}"

k=""
[ "${INSECURE:-0}" = "1" ] && k="-k"

# Headers and body stay in shell variables, never on disk.
ask() { # path -> sets out, rc
  url="$base$1"
  # shellcheck disable=SC2086
  out="$(curl -q -sS $k --max-time 15 --connect-timeout 10 -D - \
          -H "Accept: application/json" \
          -w '\nHTTPSTATUS:%{http_code}' "$url" 2>&1)"
  rc=$?
}
ask /api/v1/auto_login
if [ "$rc" -eq 0 ] && printf '%s' "$out" | grep -q '^HTTPSTATUS:404$'; then
  say "info: $url answered 404, trying the advisory's path"
  ask /api/v1/login/auto_login
fi
if [ "$rc" -ne 0 ]; then
  say "NOT TESTED: no HTTP answer from $url (curl exit $rc)"
  exit 2
fi
say "info: asked $url"

status="$(printf '%s' "$out" | sed -n 's/^HTTPSTATUS:\([0-9][0-9][0-9]\)$/\1/p' | tail -n 1)"
# Response headers: up to the first empty line (CR stripped).
headers="$(printf '%s\n' "$out" | tr -d '\r' | sed '/^$/q')"
# Body: everything after the first empty line, minus the status marker.
body="$(printf '%s\n' "$out" | tr -d '\r' | sed '1,/^$/d' | sed '/^HTTPSTATUS:/d')"
out=""

hval() { # header name -> value of the first matching header, case-insensitive
  printf '%s\n' "$headers" | grep -i "^$1:" | head -n 1 | sed 's/^[^:]*:[[:space:]]*//; s/[[:space:]]*$//'
}
case "$status" in
  200)
    tok="$(printf '%s' "$body" | tr -d '\n' | sed -n 's/.*"access_token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
    body=""
    if [ -n "$tok" ]; then
      n=$(printf '%s' "$tok" | wc -c | tr -d ' ')
      tok=""
      say "FAIL: EXPOSED. $url gave an access token to a request with no credentials ($n characters, not shown, discarded)"
      say "fix: before upgrading or turning auto login off, follow https://docs.langflow.org/api-keys-and-authentication#upgrade-from-auto-login"
      say "fix: do not fix a startup error by setting LANGFLOW_AUTO_LOGIN=true; revoke API keys you did not create and rotate stored provider keys"
      exit 1
    fi
    say "NOT TESTED: HTTP 200 without an access token. This may not be Langflow (a catch-all page, another app)"
    exit 2
    ;;
  403)
    if printf '%s' "$body" | tr -d '\n' | grep -q '"auto_login"[[:space:]]*:[[:space:]]*false'; then
      say "PASS: NOT EXPOSED. Langflow answered 403 with auto_login false"
      exit 0
    fi
    say "BLOCKED: HTTP 403 without Langflow's own message. Something in front refused this path."
    say "This protects only this network path. Run the check again from inside the network, or set LANGFLOW_AUTO_LOGIN=false and upgrade."
    exit 3
    ;;
  401|407|451)
    say "BLOCKED: HTTP $status before Langflow (a gateway or proxy login). The Langflow setting is not shown."
    say "Run the check again from inside the network, behind that gateway."
    exit 3
    ;;
  301|302|303|307|308)
    loc="$(hval Location)"
    say "NOT TESTED: HTTP $status redirect to [$loc]. Run the check against the final base URL."
    exit 2
    ;;
  "")
    say "NOT TESTED: could not read an HTTP status"
    exit 2
    ;;
  *)
    say "NOT TESTED: HTTP $status from $url. Not an answer this check can attribute to Langflow."
    exit 2
    ;;
esac
