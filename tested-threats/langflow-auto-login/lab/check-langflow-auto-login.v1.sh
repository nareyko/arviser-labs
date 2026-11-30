#!/bin/sh
# check-langflow-auto-login.sh: does an unauthenticated request to your own
# Langflow instance get a token from /api/v1/login/auto_login?
#
# Record: GHSA-fjgc-vj2f-77hm / CVE-2026-9103 (Langflow before 1.13.0 in the
# default configuration, and any version with LANGFLOW_AUTO_LOGIN=true).
#
# Usage: sh check-langflow-auto-login.sh https://langflow.internal.example
#        INSECURE=1 sh check-langflow-auto-login.sh https://...   (self-signed TLS)
#
# Sends ONE GET request without credentials. Never prints, stores or reuses a
# token: if one comes back, the script reports its length and drops it.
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
# Version 1, 2026-11-26. MIT licence.
# Edited 2026-11-28 for publication: informational lines that no verdict uses
# were removed. The verdict logic is as it ran in run 1; the sha256 in
# run-1/environment.txt is of the file before this edit.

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
url="$base/api/v1/login/auto_login"

k=""
[ "${INSECURE:-0}" = "1" ] && k="-k"

# One request. Headers and body stay in shell variables, never on disk.
# shellcheck disable=SC2086
out="$(curl -sS $k --max-time 15 --connect-timeout 10 -D - \
        -H "Accept: application/json" \
        -w '\nHTTPSTATUS:%{http_code}' "$url" 2>&1)"
rc=$?
if [ "$rc" -ne 0 ]; then
  say "NOT TESTED: no HTTP answer from $url (curl exit $rc)"
  exit 2
fi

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
      say "fix: upgrade to 1.13.0 or later and do not set LANGFLOW_AUTO_LOGIN=true on a shared or reachable instance"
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
