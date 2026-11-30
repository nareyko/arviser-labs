#!/bin/sh
# Lab only, never for a reader's instance: confirms what an EXPOSED verdict
# means on our own throwaway container. Steps 1 and 2 of the advisory's own
# proof of concept (get a token, call /api/v1/users/whoami), nothing more.
# Prints only: token lifetime in seconds (exp minus the time of the request,
# from the JWT payload) and the is_superuser field of whoami. The token stays
# in a shell variable and is discarded.
set -u
base="${1%/}"
now=$(date +%s)
body="$(curl -sS --max-time 15 "$base/api/v1/auto_login")" || { echo "confirm: no answer"; exit 2; }
tok="$(printf '%s' "$body" | tr -d '\n' | sed -n 's/.*"access_token"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
body=""
[ -n "$tok" ] || { echo "confirm: no token"; exit 2; }
p="$(printf '%s' "$tok" | cut -d. -f2 | tr '_-' '/+')"
case $(( ${#p} % 4 )) in 2) p="$p==";; 3) p="$p=";; esac
payload="$(printf '%s' "$p" | base64 -d 2>/dev/null)"
p=""
exp="$(printf '%s' "$payload" | sed -n 's/.*"exp"[[:space:]]*:[[:space:]]*\([0-9][0-9]*\).*/\1/p')"
typ="$(printf '%s' "$payload" | sed -n 's/.*"type"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')"
payload=""
who="$(curl -sS --max-time 15 -H "Authorization: Bearer $tok" "$base/api/v1/users/whoami")"
tok=""
su="$(printf '%s' "$who" | tr -d '\n' | sed -n 's/.*"is_superuser"[[:space:]]*:[[:space:]]*\(true\|false\).*/\1/p')"
who=""
life=""
[ -n "$exp" ] && life=$(( exp - now ))
echo "confirm: token_type_claim=${typ:-none} lifetime_s=${life:-unknown} whoami_is_superuser=${su:-unknown}"
