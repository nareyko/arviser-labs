#!/bin/sh
# check-litellm-public-mcp-hub.sh: does your own LiteLLM proxy list its MCP
# servers to a caller with no credentials?
#
# Record: GHSA-28j3-9x3h-556f (LiteLLM repository advisory, 2026-11-23):
# "Unauthenticated /public/mcp_hub lists every MCP server by default",
# litellm >= 1.81.9, < 1.89.0, patched 1.89.0.
#
# Usage: sh check-litellm-public-mcp-hub.sh https://litellm.internal.example
#        INSECURE=1 sh check-litellm-public-mcp-hub.sh https://...   (self-signed TLS)
#
# Sends one GET to /public/mcp_hub with no credentials. If the answer is an
# empty list, it sends one more GET to /health/liveliness to make sure the
# empty list came from LiteLLM. It prints how many servers were listed and
# which field names the entries carry, never their values.
# Run it only against an instance you own or are allowed to test.
#
# Exit codes (fail closed: only exit 0 means "not exposed"):
#   0  NOT EXPOSED  LiteLLM answered with an empty list, or refused for
#                   missing credentials
#   1  EXPOSED      the answer listed at least one MCP server
#   2  NOT TESTED   no answer, timeout, redirect, 404, 5xx, or an answer this
#                   script cannot attribute to LiteLLM
#   3  BLOCKED      a 401/403 without LiteLLM's own error (a proxy or gateway).
#                   That protects this network path only.
# Version 1, 2026-11-28. MIT licence.

set -u

say() { printf '%s\n' "$*"; }

if ! command -v curl >/dev/null 2>&1; then
  say "NOT TESTED: curl is not installed"; exit 2
fi

base="${1:-}"
case "$base" in
  http://*|https://*) ;;
  *) say "NOT TESTED: give the base URL, for example https://litellm.internal.example"; exit 2 ;;
esac
base="${base%/}"

k=""
[ "${INSECURE:-0}" = "1" ] && k="-k"

get() { # path -> sets body, status, rc
  # shellcheck disable=SC2086
  o="$(curl -sS $k --max-time 15 --connect-timeout 10 -H "Accept: application/json" \
        -w '\nHTTPSTATUS:%{http_code}' "$base$1" 2>&1)"
  rc=$?
  status="$(printf '%s' "$o" | sed -n 's/^HTTPSTATUS:\([0-9][0-9][0-9]\)$/\1/p' | tail -n 1)"
  body="$(printf '%s\n' "$o" | sed '/^HTTPSTATUS:/d' | tr -d '\r\n')"
  o=""
}

url="$base/public/mcp_hub"
get /public/mcp_hub
if [ "$rc" -ne 0 ]; then
  say "NOT TESTED: no HTTP answer from $url (curl exit $rc)"; exit 2
fi
say "info: asked GET $url with no credentials"

case "$status" in
  200)
    compact="$(printf '%s' "$body" | tr -d ' \t')"
    case "$compact" in
      "[]")
        get /health/liveliness
        if [ "$rc" -eq 0 ] && [ "$status" = 200 ] && printf '%s' "$body" | grep -q "I'm alive"; then
          say "PASS: NOT EXPOSED. LiteLLM listed no MCP servers to a caller with no credentials"
          say "info: on 1.81.9 to 1.88.x an empty list can change: from 1.82.0 every new server is listed unless available_on_public_internet is false. Upgrade to 1.89.0 or later"
          exit 0
        fi
        say "NOT TESTED: empty list, but /health/liveliness did not answer like LiteLLM"
        exit 2
        ;;
      "["*)
        n=$(printf '%s' "$compact" | grep -o '"server_id":' | wc -l | tr -d ' ')
        if [ "$n" -gt 0 ]; then
          fields=""
          for f in server_name alias url transport auth_type spec_path mcp_info; do
            printf '%s' "$compact" | grep -q "\"$f\":" && fields="$fields $f"
          done
          compact=""; body=""
          say "FAIL: EXPOSED. $url listed $n MCP server(s) to a caller with no credentials (fields:$fields; values not shown)"
          say "fix: upgrade to 1.89.0 or later; check that litellm_settings.public_mcp_hub_strict_whitelist is not false"
          say "fix: on 1.81.9 to 1.88.x, set available_on_public_internet: false on servers that must stay internal (it also limits access by IP)"
          say "info: on 1.89.0 and later a listed server was published with /v1/mcp/make_public or the legacy setting; check that this was intended"
          exit 1
        fi
        say "NOT TESTED: HTTP 200 list without MCP server entries. This may not be LiteLLM"
        exit 2
        ;;
    esac
    say "NOT TESTED: HTTP 200 that is not a JSON list. This may not be LiteLLM (a catch-all page, another app)"
    exit 2
    ;;
  401|403)
    if printf '%s' "$body" | grep -q -e '"type"[[:space:]]*:[[:space:]]*"auth_error"' -e 'Authentication Error'; then
      say "PASS: NOT EXPOSED. LiteLLM refused the request for missing credentials (HTTP $status)"
      exit 0
    fi
    say "BLOCKED: HTTP $status without LiteLLM's own error. Something in front refused this path."
    say "This protects only this network path. Run the check again from inside the network."
    exit 3
    ;;
  407|451)
    say "BLOCKED: HTTP $status before LiteLLM (a gateway or proxy). Run the check again from inside the network."
    exit 3
    ;;
  301|302|303|307|308)
    say "NOT TESTED: HTTP $status redirect. Run the check against the final base URL."
    exit 2
    ;;
  "")
    say "NOT TESTED: could not read an HTTP status"; exit 2 ;;
  *)
    say "NOT TESTED: HTTP $status from $url. Not an answer this check can attribute to LiteLLM."
    exit 2
    ;;
esac
