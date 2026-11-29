#!/bin/sh
# check-ollama-api-exposure.sh: does your own Ollama API answer on an address
# other machines can use?
#
# Ollama's local API has no key: "The local API at http://localhost:11434
# does not require authentication" (Ollama docs, api/authentication).
#
# Two answers only:
#   exit 1  OPEN            Ollama answered GET /api/version, with no
#                           credentials, at a non-loopback address or at the
#                           URL you gave
#   exit 2  COULD NOT TELL  anything else. The lines above it say what was seen
# There is no answer that means "closed" or "safe".
#
# Two ways to run it. Run it only against hosts you own or are allowed to test.
#   1. On the Linux host (or inside the container) where Ollama runs:
#        sh check-ollama-api-exposure.sh            (port 11434)
#        sh check-ollama-api-exposure.sh 11500      (another port)
#      Reads the listening sockets from /proc/net/tcp and /proc/net/tcp6 and
#      the host's own addresses from /proc/net/fib_trie, then sends
#      GET /api/version to each non-loopback address Ollama listens on.
#   2. From another machine, or against a reverse proxy URL:
#        sh check-ollama-api-exposure.sh http://10.0.0.5:11434
#      Sends one GET /api/version with no credentials.
#      INSECURE=1 accepts a self-signed certificate.
#
# curl runs with -q (no ~/.curlrc) and --noproxy '*' (no proxy variables).
# It never sends a model name, a prompt, a pull or a delete.
# Version 3, 2026-11-29. MIT licence.

set -u
say() { printf '%s\n' "$*"; }
cnt() { say "COULD NOT TELL: $*"; exit 2; }

command -v curl >/dev/null 2>&1 || cnt "curl is not installed"
k=""
[ "${INSECURE:-0}" = "1" ] && k="-k"

# get URL -> status, body (one line), rc
get() {
  # shellcheck disable=SC2086
  o="$(curl -q --noproxy '*' -sS $k --max-time 10 --connect-timeout 5 -w '\nHTTPSTATUS:%{http_code}' "$1" 2>&1)"
  rc=$?
  status="$(printf '%s\n' "$o" | sed -n 's/^HTTPSTATUS:\([0-9][0-9][0-9]\)$/\1/p' | tail -n 1)"
  body="$(printf '%s\n' "$o" | sed '/^HTTPSTATUS:/d' | tr -d '\r\n')"
}
is_ollama_version() {
  [ "$status" = 200 ] && printf '%s' "$body" | grep -Eq '^\{"version":"[0-9A-Za-z.+_-]*"\}$'
}
version_of() { printf '%s' "$body" | sed 's/^{"version":"\(.*\)"}$/\1/'; }
v4() { # 8 hex chars, little-endian -> dotted quad
  printf '%d.%d.%d.%d' "0x$(printf %s "$1" | cut -c7-8)" "0x$(printf %s "$1" | cut -c5-6)" "0x$(printf %s "$1" | cut -c3-4)" "0x$(printf %s "$1" | cut -c1-2)"
}

arg="${1:-11434}"
case "$arg" in
  http://*|https://*)
    # ---- Mode 2 ----
    base="${arg%/}"
    get "$base/api/version"
    [ "$rc" -eq 0 ] || cnt "no HTTP answer from $base/api/version (curl exit $rc). Seen from this machine only"
    say "info: asked GET $base/api/version with no credentials"
    if is_ollama_version; then
      say "OPEN: Ollama $(version_of) answered at $base with no credentials. Anyone who reaches this URL can use the whole API"
      exit 1
    fi
    case "$status" in
      301|302|303|307|308) cnt "HTTP $status redirect. Run it again against the final URL" ;;
      "") cnt "could not read an HTTP status" ;;
    esac
    cnt "HTTP $status, not an Ollama answer. Seen at this URL only; the Ollama port itself was not asked"
    ;;
esac

# ---- Mode 1 ----
case "$arg" in *[!0-9]*|"") cnt "give a port number or a URL starting with http:// or https://" ;; esac
port="$arg"
{ [ "$port" -ge 1 ] && [ "$port" -le 65535 ]; } || cnt "port out of range"
[ -r /proc/net/tcp ] || cnt "/proc/net/tcp is not readable (not Linux?). Run it with a URL from a second machine"
phex="$(printf '%04X' "$port")"

# Listening sockets on the port: "<class> <address>", class loopback, any or other.
listeners="$(
  for f in /proc/net/tcp /proc/net/tcp6; do
    [ -r "$f" ] || continue
    awk -v p="$phex" 'NR > 1 && $4 == "0A" { split($2, a, ":"); if (toupper(a[2]) == p) print toupper(a[1]) }' "$f"
  done | sort -u | while read -r h; do
    case "${#h}" in
      8) ip="$(v4 "$h")"
         case "$ip" in 0.0.0.0) echo "any 0.0.0.0" ;; 127.*) echo "loopback $ip" ;; *) echo "other $ip" ;; esac ;;
      32) case "$h" in
            00000000000000000000000000000000) echo "any [::]" ;;
            00000000000000000000000001000000) echo "loopback [::1]" ;;
            0000000000000000FFFF0000*) ip="$(v4 "$(printf %s "$h" | cut -c25-32)")"
               case "$ip" in 127.*) echo "loopback [::ffff:$ip]" ;; 0.0.0.0) echo "any [::ffff:0.0.0.0]" ;; *) echo "other $ip" ;; esac ;;
            *) echo "other6 ipv6:$h" ;;
          esac ;;
    esac
  done
)"
[ -n "$listeners" ] || {
  get "http://127.0.0.1:$port/api/version"
  if [ "$rc" -eq 0 ] && is_ollama_version; then
    cnt "Ollama answers on 127.0.0.1:$port, but no socket listens on port $port in this network namespace (a port forward, for example Docker's). Run 'docker ps' to see the published address, or run this check inside the container"
  fi
  cnt "nothing listens on TCP port $port here. Give the port Ollama uses (see OLLAMA_HOST)"
}
say "info: listening on port $port: $(printf '%s\n' "$listeners" | awk '{print $2}' | tr '\n' ' ')"

# Non-loopback addresses to ask: specific listeners, plus this host's own
# addresses when a wildcard listener is present.
targets="$(printf '%s\n' "$listeners" | awk '$1 == "other" {print $2}')"
if printf '%s\n' "$listeners" | grep -q '^any '; then
  if [ -r /proc/net/fib_trie ]; then
    own="$(awk '/\|--/ {a=$2} /\/32 host LOCAL/ {print a}' /proc/net/fib_trie | grep -v '^127\.' | sort -u)"
    targets="$targets
$own"
  fi
fi
for t in $targets; do
  get "http://$t:$port/api/version"
  if [ "$rc" -eq 0 ] && is_ollama_version; then
    say "OPEN: Ollama $(version_of) answered at $t:$port, a non-loopback address of this host, with no credentials. Any machine that can route to it can use the whole API; your firewall decides who that is"
    say "info: run inside a container, that address is the container's: other containers on its networks, plus any port Docker publishes for it"
    exit 1
  fi
done

get "http://127.0.0.1:$port/api/version"
if [ "$rc" -eq 0 ] && is_ollama_version; then
  if [ -z "$targets" ]; then
    printf '%s\n' "$listeners" | grep -q '^other6 ' && cnt "Ollama answers on 127.0.0.1:$port; a listener on a specific IPv6 address was not asked. Run the check with a URL against that address"
    cnt "seen: Ollama answers on 127.0.0.1:$port, and no non-loopback listener on port $port in this network namespace. A reverse proxy, a tunnel, a Docker port forward or another port can still reach it; ask from another machine with a URL"
  fi
  cnt "Ollama answers on 127.0.0.1:$port, but did not answer at the non-loopback addresses asked ($(printf '%s ' $targets))"
fi
cnt "something listens on port $port, but no address answered like Ollama"
