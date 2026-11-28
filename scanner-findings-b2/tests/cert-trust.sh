#!/bin/sh
# Test: the TLS certificate on host:port must be trusted by a client that holds only root CAs:
# a complete chain sent by the server, valid dates, and the expected host name.
# Usage: cert-trust.sh host:port [name]
#   name  the host name the certificate must match, also sent as SNI (default: host).
#         An IPv4 address is checked as an IP address and sent without SNI.
#         IPv6 addresses are not supported (exit 2); use a host name that resolves to one.
# Env:    CAFILE=file  trust only the roots in this PEM file (default: this machine's trust store).
# Exit 0 = pass, 1 = fail, 2 = not tested.
# Needs: POSIX sh, openssl (OpenSSL 3), timeout, grep, sed, head, tail, sort; exits 2 if one is missing.
#
# Why the checks are as they are (each case is in the lab):
# - "Verify return code: 0 (ok)" alone proves nothing. openssl s_client prints it when the port
#   does not speak TLS and no certificate arrived. Pass needs a received certificate.
# - A client whose own store holds the intermediate completes a chain the server did not send.
#   So on success every certificate below the trust anchor must also be in what the server sent.
# - Timeouts, refused connections, unknown hosts, non-TLS ports and client errors are exit 2.
target="$1"
[ -n "$target" ] || { echo "usage: $0 host:port [name]"; exit 2; }
for t in openssl timeout grep sed head tail sort; do
  command -v "$t" >/dev/null 2>&1 || { echo "ERROR $t not found, nothing tested"; exit 2; }
done
host=${target%:*}
name=${2:-$host}
case "$target$name" in *\[*|*:*:*) echo "ERROR $target: IPv6 addresses are not supported by this test, use a host name; nothing tested"; exit 2;; esac
case "$name" in
  *:*) echo "ERROR name $name: IPv6 addresses are not supported by this test, use a host name; nothing tested"; exit 2;;
  *[!0-9.]*) mode=dns;;
  *) mode=ip;;
esac
if [ "$mode" = ip ]; then set -- -verify_ip "$name" -noservername; else set -- -verify_hostname "$name" -servername "$name"; fi
if [ -n "${CAFILE:-}" ]; then
  [ -r "$CAFILE" ] || { echo "ERROR CAFILE $CAFILE not readable, nothing tested"; exit 2; }
  set -- "$@" -CAfile "$CAFILE" -no-CApath -no-CAstore
fi
out=$(echo | timeout 10 openssl s_client -connect "$target" -showcerts "$@" 2>&1)
code=$?
case $code in 124|137|143) echo "ERROR $target: no answer within 10 s, nothing tested"; exit 2;; esac
if printf '%s\n' "$out" | grep -Eq 'unknown option|[Uu]nsupported option|Option unknown|Could not (open|read|find)|Error (loading|setting|opening)'; then
  echo "ERROR $target: this openssl client could not run the check (LibreSSL or bad CAFILE?), nothing tested"; exit 2
fi
printf '%s\n' "$out" | grep -q '^CONNECTED(' || { echo "ERROR $target: no TCP connection, nothing tested"; exit 2; }
if printf '%s\n' "$out" | grep -q 'no peer certificate available' || ! printf '%s\n' "$out" | grep -q -- '-----BEGIN CERTIFICATE-----'; then
  echo "ERROR $target: no certificate received (not a TLS port, or the handshake failed), nothing tested"; exit 2
fi
vline=$(printf '%s\n' "$out" | grep '^ *Verify return code: ' | tail -n 1)
vc=$(printf '%s\n' "$vline" | sed -n 's/^ *Verify return code: \([0-9][0-9]*\) .*/\1/p')
[ -n "$vc" ] || { echo "ERROR $target: no verification result in the output, check by hand"; exit 2; }
leaf_s=$(printf '%s\n' "$out" | sed -n 's/^ *0 s:\(.*\)$/\1/p' | head -n 1)
leaf_v=$(printf '%s\n' "$out" | sed -n 's/^ *v:.*NotAfter: \(.*\)$/\1/p' | head -n 1)
sent=$(printf '%s\n' "$out" | grep -c '^ *[0-9][0-9]* s:')
if [ "$vc" != 0 ]; then
  first=$(printf '%s\n' "$out" | sed -n 's/^verify error:num=\([0-9]*\):\(.*\)$/\1 (\2)/p' | head -n 1)
  echo "FAIL $target name $name: ${vline#*: }"
  [ -n "$first" ] && echo "     first error: $first"
  echo "     leaf: $leaf_s, not after $leaf_v; certificates sent: $sent"
  exit 1
fi
# Verified chain, from the depth lines: depth 0 is the leaf, the highest depth is the trust anchor.
top=$(printf '%s\n' "$out" | sed -n 's/^depth=\([0-9][0-9]*\) .*/\1/p' | sort -n | tail -n 1)
[ -n "$top" ] || { echo "ERROR $target: no verified chain in the output, check by hand"; exit 2; }
d=0
while [ "$d" -lt "$top" ]; do
  subj=$(printf '%s\n' "$out" | sed -n "s/^depth=$d \(.*\)$/\1/p" | head -n 1)
  if ! printf '%s\n' "$out" | sed -n 's/^ *[0-9][0-9]* s:\(.*\)$/\1/p' | grep -qxF -- "$subj"; then
    echo "FAIL $target name $name: the server did not send \"$subj\"; this client found it in its own store, clients without it fail"
    echo "     leaf: $leaf_s, not after $leaf_v; certificates sent: $sent"
    exit 1
  fi
  d=$((d + 1))
done
echo "ok   $target name $name: chain verified, $sent certificate(s) sent, leaf $leaf_s, not after $leaf_v"
exit 0
