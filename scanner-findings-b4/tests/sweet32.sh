#!/bin/sh
# sweet32.sh host:port [sni|-]
#
# Does this TLS port choose a 3DES cipher suite (SWEET32, CVE-2016-2183)?
# It offers ONLY 3DES suites, once each with TLS 1.2, TLS 1.1 and TLS 1.0, and reads what came back.
#
# Two answers only (owner's rule of 29 November 2026; there is no exit 0):
#   exit 1  FINDING          the server chose a 3DES suite: the "New, ..." line and the
#                            SSL-Session block name the same 3DES suite (a server that then
#                            aborts, for example for a missing client certificate, is still
#                            reported).
#   exit 2  COULD NOT TELL   everything else, with the reason per protocol version: the server
#                            refused the version or every 3DES suite, no answer within the time
#                            limit, no TCP connection, not a TLS port, a truncated or unreadable
#                            answer, a client that cannot offer 3DES or the version, a missing tool,
#                            bad arguments.
#
# Environment:
#   OPENSSL    OpenSSL binary to use (default: openssl). OpenSSL 1.1.0 and later default builds
#              cannot offer 3DES; the test then answers COULD NOT TELL before connecting.
#   TIMEOUT_S  seconds per handshake, 1 or more (default 10; GNU timeout treats 0 as no limit).
# The second argument is the SNI name to send. Default: the host part, unless it is an IP address.
# "-" sends no SNI (what a scan by IP address sends).
#
# Needs a POSIX shell, $OPENSSL, timeout, grep, sed, head and tr.

OPENSSL=${OPENSSL:-openssl}
TIMEOUT_S=${TIMEOUT_S:-10}

cnt() { echo "COULD NOT TELL: $*"; exit 2; }

for t in "$OPENSSL" timeout grep sed head tr; do
  command -v "$t" >/dev/null 2>&1 || cnt "$t not found, nothing tested"
done

[ $# -ge 1 ] && [ $# -le 2 ] || cnt "usage: sh sweet32.sh host:port [sni|-]"
hp=$1
case $hp in
  *://*|*/*) cnt "give host:port, not a URL ($hp)" ;;
esac
port=${hp##*:}
host=${hp%:*}
case $port in
  ''|*[!0-9]*) cnt "no numeric port in '$hp' (give host:port)" ;;
esac
[ -n "$host" ] && [ "$host" != "$hp" ] || cnt "no host in '$hp' (give host:port)"
case $TIMEOUT_S in ''|*[!0-9]*) cnt "TIMEOUT_S must be a whole number of seconds, 1 or more" ;; esac
[ "$TIMEOUT_S" -ge 1 ] 2>/dev/null || cnt "TIMEOUT_S must be a whole number of seconds, 1 or more"

# SNI: default to the host name; none for an IP address or "-".
sni=${2:-}
if [ -z "$sni" ]; then
  case $host in
    *[!0-9.]*) case $host in *:*|\[*) sni=- ;; *) sni=$host ;; esac ;;
    *) sni=- ;;
  esac
fi

# Can this client offer 3DES at all? Ask for the list with and without @SECLEVEL=0
# (OpenSSL 1.0.x does not know @SECLEVEL).
ver=$("$OPENSSL" version 2>&1 | head -n 1)
list=$("$OPENSSL" ciphers '3DES:@SECLEVEL=0' 2>/dev/null) || list=
clist='3DES:@SECLEVEL=0'
if ! printf '%s\n' "$list" | grep -Eq 'DES-CBC3|3DES'; then
  list=$("$OPENSSL" ciphers '3DES' 2>/dev/null) || list=
  clist='3DES'
fi
if ! printf '%s\n' "$list" | grep -Eq 'DES-CBC3|3DES'; then
  err=$("$OPENSSL" ciphers '3DES' 2>&1 | head -n 2 | tr '\n' ' ')
  cnt "this client ($ver) did not list any 3DES cipher suite, so nothing was sent. Upstream builds of OpenSSL 1.1.0 and later cannot offer 3DES; a client config error has the same effect. Use a client that can (see README). Client said: $err"
fi

help=$("$OPENSSL" s_client -help 2>&1)
finding=
reasons=
for proto in tls1_2 tls1_1 tls1; do
  if ! printf '%s\n' "$help" | grep -q -- " -$proto "; then
    reasons="$reasons
  $proto: this client cannot offer $proto"
    continue
  fi
  if [ "$sni" = - ]; then
    out=$(printf 'Q\n' | timeout "$TIMEOUT_S" "$OPENSSL" s_client -connect "$host:$port" "-$proto" -cipher "$clist" 2>&1)
  else
    out=$(printf 'Q\n' | timeout "$TIMEOUT_S" "$OPENSSL" s_client -connect "$host:$port" -servername "$sni" "-$proto" -cipher "$clist" 2>&1)
  fi
  rc=$?
  newc=$(printf '%s\n' "$out" | sed -n 's/^New, .*Cipher is \([^ ]*\).*$/\1/p' | head -n 1)
  sesc=$(printf '%s\n' "$out" | sed -n 's/^ *Cipher *: *\([^ ]*\).*$/\1/p' | head -n 1)
  sesp=$(printf '%s\n' "$out" | sed -n 's/^ *Protocol *: *\([^ ]*\).*$/\1/p' | head -n 1)
  if [ "$rc" = 124 ] || [ "$rc" = 137 ] || [ "$rc" = 143 ]; then
    why="no complete answer within ${TIMEOUT_S}s (exit $rc)"
  elif ! printf '%s\n' "$out" | grep -q '^CONNECTED('; then
    why="no TLS connection: $(printf '%s\n' "$out" | grep -Ei 'error|refused|unknown|resolve|connect:' | head -n 1)"
  elif [ -n "$newc" ] && [ "$newc" = "$sesc" ] && printf '%s\n' "$newc" | grep -Eq 'DES-CBC3|3DES'; then
    finding="$finding
  $proto: server chose $newc (session protocol $sesp)"
    continue
  elif printf '%s\n' "$out" | grep -Eqi 'wrong version number|unknown protocol|packet length too long|http request'; then
    why="no TLS answer of this version (wrong version number, unknown protocol or HTTP): not a TLS port, or a server that speaks only an older version"
  elif printf '%s\n' "$out" | grep -Eqi 'alert protocol version|unsupported protocol|wrong ssl version|no protocols available'; then
    why="the version was refused, so 3DES with $proto was not tried"
  elif printf '%s\n' "$out" | grep -Eqi 'alert handshake failure|no shared cipher|no ciphers available|no cipher match'; then
    why="handshake failure: the server took none of the 3DES suites offered with $proto"
  else
    why="answer could not be read (truncated or unknown; exit $rc, cipher '${newc:-none}')"
  fi
  reasons="$reasons
  $proto: $why"
done

if [ -n "$finding" ]; then
  echo "FINDING: $host:$port (SNI ${sni}) chose a 3DES cipher suite:$finding"
  [ -n "$reasons" ] && echo "Other versions:$reasons"
  echo "Client: $ver"
  exit 1
fi
echo "COULD NOT TELL: no 3DES handshake completed with $host:$port (SNI ${sni}).$reasons"
echo "Client: $ver. Not tried: SSL 3.0, the other address family of a name that has both, other SNI names, other ports and IP addresses, 64-bit ciphers other than 3DES (IDEA, RC2, DES)."
exit 2
