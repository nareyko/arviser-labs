#!/bin/sh
# Test: the server must refuse TLS 1.0 and TLS 1.1 handshakes.
# Usage: tls-old-versions.sh host:port
# Exit 0 = pass (both refused), 1 = fail (at least one accepted), 2 = not tested.
# Needs: POSIX sh, openssl, timeout (GNU coreutils or BusyBox). Checked with both.
#
# The client lowers its own OpenSSL security level (@SECLEVEL=0). Without that, an OpenSSL 3
# client refuses TLS 1.0 and 1.1 itself and every server looks fixed.
# "Refused" is counted only on positive evidence: a protocol-version alert from the server
# ("alert protocol version", or "unsupported protocol" when the server answered with a higher
# version). A handshake failure is retried with every cipher the client has; if it still fails,
# the version is not proven refused (exit 2). A timeout, a non-TLS answer, a client-side refusal or anything unclear
# is "not tested" (exit 2), never "pass".
target="$1"
[ -n "$target" ] || { echo "usage: $0 host:port"; exit 2; }
command -v openssl >/dev/null 2>&1 || { echo "ERROR openssl not found, nothing tested"; exit 2; }
command -v timeout >/dev/null 2>&1 || { echo "ERROR timeout not found, nothing tested"; exit 2; }
host=${target%:*}
# One handshake attempt. Prints a verdict word: accepted:<cipher>, refused:<reason>, cipher,
# timeout, client, noconn, nottls or unclear.
try() { # version cipherlist
  out=$(echo | timeout 10 openssl s_client -connect "$target" -servername "$host" \
        -"$1" -cipher "$2" 2>&1)
  code=$?
  case $code in 124|137|143) echo timeout; return;; esac
  if printf '%s\n' "$out" | grep -Eq 'no protocols available|no ciphers available|unknown option|[Uu]nsupported option|Option unknown'; then echo client; return; fi
  printf '%s\n' "$out" | grep -q '^CONNECTED(' || { echo noconn; return; }
  cipher=$(printf '%s\n' "$out" | sed -n 's/^[[:space:]]*Cipher[[:space:]]*:[[:space:]]*//p' | head -n 1)
  if [ -n "$cipher" ] && [ "$cipher" != "0000" ] && [ "$cipher" != "(NONE)" ]; then echo "accepted:$cipher"; return; fi
  for w in 'alert protocol version' 'unsupported protocol'; do
    printf '%s\n' "$out" | grep -q "$w" && { echo "refused:$w"; return; }
  done
  printf '%s\n' "$out" | grep -q 'alert handshake failure' && { echo cipher; return; }
  printf '%s\n' "$out" | grep -Eq 'wrong version number|packet length too long|record layer failure' && { echo nottls; return; }
  echo unclear
}
rc=0
for v in tls1 tls1_1; do
  r=$(try "$v" 'DEFAULT:@SECLEVEL=0')
  # A handshake failure can mean "version refused" or "no shared cipher". Retry with every cipher
  # the client has, so a server that offers TLS 1.0 only with an unusual cipher is still found.
  if [ "$r" = cipher ]; then r=$(try "$v" 'ALL:COMPLEMENTOFALL:@SECLEVEL=0'); fi
  case $r in
    accepted:*) echo "FAIL $target accepts $v (cipher ${r#accepted:})"; rc=1;;
    refused:*)  echo "ok   $target refuses $v (${r#refused:})";;
    cipher)     echo "ERROR $target $v: handshake failure with every client cipher; the version is not proven refused, check with testssl.sh"; exit 2;;
    timeout)    echo "ERROR $target $v: no answer within 10 s, nothing tested"; exit 2;;
    client)     echo "ERROR $target $v: this openssl client cannot offer $v, nothing tested"; exit 2;;
    noconn)     echo "ERROR $target $v: no TCP connection, nothing tested"; exit 2;;
    nottls)     echo "ERROR $target $v: the port did not answer with TLS, nothing tested"; exit 2;;
    *)          echo "ERROR $target $v: no cipher and no protocol-version alert, check by hand"; exit 2;;
  esac
done
exit $rc
