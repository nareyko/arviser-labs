#!/bin/sh
# Test: every listed HTTPS URL must send exactly one valid Strict-Transport-Security header with
# max-age >= MIN_AGE.
# Usage: hsts.sh https://host/ https://host/other/path ...
# Exit 0 = pass, 1 = fail, 2 = not tested (not an https:// URL, unreachable, no HTTP answer).
# Needs: POSIX sh, curl, awk, grep, tr, head; exits 2 if one is missing. MIN_AGE defaults to 31536000 (one year).
#
# The value is checked the way RFC 6797 tells a browser to read it:
# - two header lines fail: section 8.1, the browser processes only the first one;
# - a comma in the value fails: that is how a proxy joins two headers, and the joined value is
#   not valid;
# - every directive may appear only once, and max-age must be a plain number (optionally in
#   quotes): section 6.1 says a browser ignores a header with a directive that does not conform.
# -k accepts the lab's self-signed certificate. Drop it for a real site.
MIN_AGE="${MIN_AGE:-31536000}"
[ $# -gt 0 ] || { echo "usage: $0 url..."; exit 2; }
for t in curl awk grep tr head; do command -v "$t" >/dev/null 2>&1 || { echo "ERROR $t not found, nothing tested"; exit 2; }; done
rc=0
for url in "$@"; do
  case "$url" in
    [Hh][Tt][Tt][Pp][Ss]://*) ;;
    *) echo "ERROR $url is not an https:// URL; browsers ignore HSTS on plain HTTP, nothing tested"; exit 2;;
  esac
  resp=$(curl -sk -o /dev/null -D - --max-time 10 "$url" 2>/dev/null) || { echo "ERROR $url unreachable, nothing tested"; exit 2; }
  resp=$(printf '%s\n' "$resp" | tr -d '\r')
  printf '%s\n' "$resp" | head -n 1 | grep -q '^HTTP/' || { echo "ERROR $url no HTTP response, nothing tested"; exit 2; }
  verdict=$(printf '%s\n' "$resp" | awk -v min="$MIN_AGE" '
    BEGIN { n = 0 }
    {
      line = $0
      i = index(line, ":")
      if (i == 0) next
      name = tolower(substr(line, 1, i - 1))
      if (name != "strict-transport-security") next
      n++
      if (n == 1) value = substr(line, i + 1)
    }
    END {
      if (n == 0) { print "FAIL no Strict-Transport-Security header:"; exit }
      if (n > 1)  { print "FAIL " n " Strict-Transport-Security headers; browsers use only the first:" value; exit }
      if (index(value, ",") > 0) { print "FAIL comma in the value (two headers joined into one?):" value; exit }
      cnt = split(value, parts, ";")
      age = ""; ages = 0
      for (k = 1; k <= cnt; k++) {
        d = parts[k]
        gsub(/^[ \t]+|[ \t]+$/, "", d)
        if (d == "") continue
        e = index(d, "=")
        if (e > 0) { dn = substr(d, 1, e - 1); dv = substr(d, e + 1) } else { dn = d; dv = "" }
        gsub(/[ \t]+$/, "", dn); gsub(/^[ \t]+/, "", dv)
        dn = tolower(dn)
        # Directive names are tokens (RFC 6797 section 6.1, RFC 7230 tchar). "includeSubDomains preload"
        # with a missing ";" is one invalid name, and a browser following the RFC ignores the header.
        if (dn !~ /^[!#$%&'"'"'*+.^_`|~0-9a-z-]+$/) { print "FAIL directive name is not a valid token (" dn "):" value; exit }
        seen[dn]++
        if (seen[dn] > 1) { print "FAIL directive " dn " appears more than once:" value; exit }
        if (dn == "max-age") {
          ages++
          v = dv
          if (v ~ /^".*"$/) v = substr(v, 2, length(v) - 2)
          if (v !~ /^[0-9]+$/) { print "FAIL max-age is not a plain number (" dv "):" value; exit }
          age = v
        }
      }
      if (ages == 0) { print "FAIL max-age missing:" value; exit }
      if (age == "") { print "FAIL max-age empty:" value; exit }
      if (age + 0 < min + 0) { print "FAIL max-age " age " < " min ":" value; exit }
      print "ok" value
    }')
  case "$verdict" in
    ok*) echo "ok   $url strict-transport-security:${verdict#ok}";;
    *)   echo "${verdict%%:*} ($url)"; echo "     value:${verdict#*:}"; rc=1;;
  esac
done
exit $rc
