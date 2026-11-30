#!/bin/sh
# Lab only, never for a reader's instance. Follows the chain named in
# CVE-2026-9198 as far as authentication and no further: ask
# /api/v1/auto_login for a token, then send the same empty body {} to
# /api/v1/validate/code with that token. No code is sent; the body has no
# "code" field, so the validator cannot run.
# Prints only: the auto_login status, whether a token came back, and the
# status of the validate request with whether its 422 names body.code.
# The token stays in a shell variable and is discarded.
set -u
base="${1%/}"
a="$(curl -sS --max-time 15 -w '\nHTTPSTATUS:%{http_code}' "$base/api/v1/auto_login" 2>/dev/null)"
ast="$(printf '%s' "$a" | sed -n 's/^HTTPSTATUS:\([0-9]*\)$/\1/p')"
tok="$(printf '%s' "$a" | tr -d '\n' | sed -n 's/.*"access_token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
a=""
if [ -z "$tok" ]; then
  echo "chain: auto_login_status=${ast:-none} token=no validate_status=not-sent"
  exit 0
fi
v="$(curl -sS --max-time 20 -X POST -H "Authorization: Bearer $tok" -H "Content-Type: application/json" \
      --data '{}' -w '\nHTTPSTATUS:%{http_code}' "$base/api/v1/validate/code" 2>/dev/null)"
tok=""
vst="$(printf '%s' "$v" | sed -n 's/^HTTPSTATUS:\([0-9]*\)$/\1/p')"
loc=no
printf '%s' "$v" | tr -d '\n' | grep -q '"loc"[[:space:]]*:[[:space:]]*\[[[:space:]]*"body"[[:space:]]*,[[:space:]]*"code"' && loc=yes
v=""
echo "chain: auto_login_status=$ast token=yes validate_status=${vst:-none} loc_body_code=$loc"
