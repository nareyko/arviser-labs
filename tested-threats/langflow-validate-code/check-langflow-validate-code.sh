#!/bin/sh
# check-langflow-validate-code.sh: does your own Langflow instance let a
# request with no credentials reach the code-validation endpoint?
#
# Records: CVE-2025-3248 (Langflow before 1.3.0, /api/v1/validate/code with no
# authentication; CISA KEV 2025-05-05), CVE-2026-0770 (validate endpoint,
# langflow <= 1.7.3 per GHSA-g22f-v6f7-2hrh; KEV 2026-07-21) and
# CVE-2026-9198 (auto_login chained with validate/code, IBM Langflow OSS
# 1.0.0 through 1.10.0; KEV 2026-08-04).
#
# Usage: sh check-langflow-validate-code.sh https://langflow.internal.example
#        INSECURE=1 sh check-langflow-validate-code.sh https://...   (self-signed TLS)
#
# What it sends: one POST to /api/v1/validate/code with no credentials and the
# JSON body {} . The body has no "code" field, so it carries no code at all.
# Langflow checks credentials first and the body second:
#   - if it asks for credentials, the answer is 401 or 403;
#   - if it does not, it rejects the empty body with 422 "code: Field required"
#     and stops there. The validator never runs.
# A 422 for the missing field therefore means: a request without credentials
# got past authentication on this endpoint.
#
# It does not test the auto_login route. A token from auto_login also opens
# this endpoint (CVE-2026-9198). Run check-langflow-auto-login.sh as well.
#
# Run it only against an instance you own or are allowed to test.
#
# Exit codes (fail closed: only exit 0 means "not exposed"):
#   0  NOT EXPOSED  Langflow itself refused the request for missing credentials
#   1  EXPOSED      Langflow validated the body of a request with no credentials
#   2  NOT TESTED   no answer, timeout, redirect, 404, 405, 5xx, or an answer
#                   this script cannot attribute to Langflow
#   3  BLOCKED      a 401/403 without Langflow's own message (a proxy or a
#                   gateway). That protects this network path only.
# Version 2, 2026-11-28 (v1 is in lab/). MIT licence.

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
url="$base/api/v1/validate/code"

k=""
[ "${INSECURE:-0}" = "1" ] && k="-k"

# shellcheck disable=SC2086
out="$(curl -sS $k --max-time 20 --connect-timeout 10 -X POST \
        -H "Content-Type: application/json" -H "Accept: application/json" \
        --data '{}' -w '\nHTTPSTATUS:%{http_code}' "$url" 2>&1)"
rc=$?
if [ "$rc" -ne 0 ]; then
  say "NOT TESTED: no HTTP answer from $url (curl exit $rc)"
  exit 2
fi
say "info: sent POST $url with body {} and no credentials"

status="$(printf '%s' "$out" | sed -n 's/^HTTPSTATUS:\([0-9][0-9][0-9]\)$/\1/p' | tail -n 1)"
body="$(printf '%s\n' "$out" | sed '/^HTTPSTATUS:/d' | tr -d '\r\n')"
out=""

# Langflow's own refusals for a request without credentials, from its source
# (services/auth at 1.3.0, 1.5.0, 1.6.0, 1.7.3, 1.13.4). Version 1 also
# accepted "Could not validate credentials", Langflow's message for a bad
# token, which other FastAPI apps use too; a request without credentials
# never gets it, so version 2 dropped it.
langflow_refusal() {
  printf '%s' "$body" | grep -q -e 'An API key must be passed as query or header' \
    -e 'Invalid or missing API key' -e 'LANGFLOW_AUTO_LOGIN requires a valid API key' \
    -e 'No authentication credentials provided'
}

case "$status" in
  422)
    # FastAPI's error for the missing field: {"detail":[{... "loc":["body","code"] ...}]}
    if printf '%s' "$body" | grep -q '"loc"[[:space:]]*:[[:space:]]*\[[[:space:]]*"body"[[:space:]]*,[[:space:]]*"code"[[:space:]]*\]'; then
      say "FAIL: EXPOSED. $url accepted a request with no credentials and checked its body (422, field \"code\" required)"
      say "info: no code was sent; the validator did not run. A request with a code field would reach it"
      say "fix: upgrade to a current release; set LANGFLOW_AUTO_LOGIN=false with LANGFLOW_SUPERUSER_PASSWORD; do not set LANGFLOW_SKIP_AUTH_AUTO_LOGIN=true"
      say "fix: if anyone you do not trust could reach it, treat the host as compromised (CISA KEV lists this endpoint as exploited)"
      exit 1
    fi
    say "NOT TESTED: HTTP 422 without the missing-field error for \"code\". Not an answer this check can attribute to Langflow"
    exit 2
    ;;
  401|403)
    if langflow_refusal; then
      say "PASS: NOT EXPOSED. Langflow refused a request with no credentials (HTTP $status)"
      say "info: this covers requests with no credentials only. Run check-langflow-auto-login.sh too: a token from auto_login opens this endpoint"
      exit 0
    fi
    say "BLOCKED: HTTP $status without Langflow's own message. Something in front refused this path."
    say "This protects only this network path. Run the check again from inside the network."
    exit 3
    ;;
  407|451)
    say "BLOCKED: HTTP $status before Langflow (a gateway or proxy). Run the check again from inside the network."
    exit 3
    ;;
  301|302|303|307|308)
    say "NOT TESTED: HTTP $status redirect. Run the check against the final base URL."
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
