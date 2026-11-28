#!/bin/sh
# Test: responses must not disclose software versions in Server, X-Powered-By, X-AspNet-Version
# or X-AspNetMvc-Version headers, or in the signature of an error page.
# Usage: version-disclosure.sh url [url...]
#   List one URL per location or route group (static files, the app, the API, a proxied service).
#   For each scheme://host:port in the list the test also requests a random missing path and sends
#   one request with a 20 000-byte header, so that the server's own 404 and 400 pages are checked.
# Exit 0 = pass, 1 = fail, 2 = not tested.
# Needs: POSIX sh, curl, awk, grep, sed, tr, head, mktemp; exits 2 if one is missing.
#
# Rules, matched to the scanners (see the page):
# - a Server value that contains a digit fails, as ZAP 10036-2 does; a bare product name such as
#   "nginx" is printed as information (ZAP reports it as 10036-1 only at LOW threshold);
# - any X-Powered-By header fails (ZAP 10037), and so do X-AspNet-Version and X-AspNetMvc-Version
#   (ZAP 10061, nuclei aspnet-version-detect);
# - an error page (status 400 and above) whose body names a known server with a version fails.
# Header names are matched in any case. A URL that gives no HTTP answer is exit 2, and so is a
# probe that gives no HTTP answer (unless something already failed).
# A listed URL that itself returns 400 is exit 2: http:// sent to a TLS port gets nginx's 400 page,
# which says nothing about the site (its probes are skipped too). A listed URL that redirects is exit 2
# unless the redirect target (absolute, //host, /path or a relative path, resolved against the URL)
# is itself listed: the page behind the redirect was not checked. List the target, for example
# both http://host/ and https://host/. curl -q: a ~/.curlrc is not read.
# -k: the test reads headers and does not judge the certificate (use cert-trust.sh for that).
[ $# -gt 0 ] || { echo "usage: $0 url..."; exit 2; }
for t in curl awk grep sed tr head mktemp; do
  command -v "$t" >/dev/null 2>&1 || { echo "ERROR $t not found, nothing tested"; exit 2; }
done
tmp=$(mktemp -d) || { echo "ERROR no temporary directory, nothing tested"; exit 2; }
trap 'rm -rf "$tmp"' EXIT
long=$(awk 'BEGIN { s = "a"; while (length(s) < 20000) s = s s; print substr(s, 1, 20000) }')
rnd=$(awk 'BEGIN { srand(); printf "%d%d", rand() * 1000000000, rand() * 1000000000 }')
fails=0; untested=0; n=0

# check label url [curl args...]: one request, judged on headers and (for errors) the body.
check() {
  label=$1; url=$2; shift 2
  n=$((n + 1)); h="$tmp/$n.h"; b="$tmp/$n.b"
  if ! curl -q -sk --max-time 10 -D "$h" -o "$b" "$@" "$url" 2>/dev/null; then
    echo "ERROR $label $url: no HTTP answer, nothing tested"; untested=1; return
  fi
  tr -d '\r' < "$h" > "$h.u"
  status=$(head -n 1 "$h.u")
  case "$status" in HTTP/*) ;; *) echo "ERROR $label $url: not an HTTP response, nothing tested"; untested=1; return;; esac
  code=$(printf '%s\n' "$status" | awk '{ print $2 }')
  if [ "$label" = page ] && [ "$code" = 400 ]; then
    echo "ERROR page $url: the URL itself was rejected (400), check scheme and port; nothing tested"
    untested=1; skip="$skip $(origin "$url")"; return
  fi
  if [ "$label" = page ]; then
    case "$code" in 3[0-9][0-9])
      loc=$(awk 'tolower(substr($0, 1, 9)) == "location:" { v = substr($0, 10); gsub(/^[ \t]+|[ \t]+$/, "", v); print v; exit }' "$h.u")
      # Resolve the target: absolute, scheme-relative (//host...), absolute path, or relative path.
      case "$loc" in
        "") target="";;
        [Hh][Tt][Tt][Pp]://*|[Hh][Tt][Tt][Pp][Ss]://*) target=$loc;;
        //*) target="${url%%://*}:$loc";;
        /*) target="$(origin "$url")$loc";;
        *) base=${url%%[?#]*}; target="${base%/*}/$loc";;
      esac
      tn=$(norm "$target")
      case " $listed " in
        *" $tn "*) [ -n "$target" ] && echo "info $url redirects ($code) to $target, which is listed and checked on its own";;
        *) echo "ERROR page $url: redirects ($code) to ${target:-nowhere}; that URL is not listed, so the page behind the redirect was not checked; nothing tested"; untested=1; return;;
      esac;;
    esac
  fi
  if [ "$label" = 400-probe ] && [ "${code:-0}" -lt 400 ] 2>/dev/null; then
    echo "note 400-probe $url got $code, not an error page; the server's own 400 page was not checked"
  fi
  res=$(awk '
    {
      i = index($0, ":"); if (i == 0) next
      name = tolower(substr($0, 1, i - 1)); v = substr($0, i + 1)
      gsub(/^[ \t]+|[ \t]+$/, "", v)
      if (name == "server") {
        if (v ~ /[0-9]/) print "FAIL Server header with a version: " v
        else print "info Server: " v " (product name only)"
      }
      else if (name == "x-powered-by") print "FAIL X-Powered-By: " v
      else if (name == "x-aspnet-version" || name == "x-aspnetmvc-version") print "FAIL " substr($0, 1, i - 1) ": " v
    }' "$h.u")
  if [ "${code:-0}" -ge 400 ] 2>/dev/null; then
    sig=$(grep -Eio '(nginx|openresty|apache|apache tomcat|microsoft-iis|php|openssl|jetty|lighttpd|litespeed|gunicorn|werkzeug|kestrel)/[0-9][0-9.]*' "$b" | head -n 1)
    [ -n "$sig" ] && res="$res
FAIL error page body shows $sig"
  fi
  if printf '%s\n' "$res" | grep -q '^FAIL'; then
    fails=1
    printf '%s\n' "$res" | grep '^FAIL' | sed "s#^FAIL #FAIL $label $url ($code): #"
  else
    info=$(printf '%s\n' "$res" | sed -n 's/^info //p' | head -n 1)
    echo "ok   $label $url ($code)${info:+: $info}"
  fi
}

# origin URL: scheme://host[:port], lower case.
origin() { printf '%s\n' "$1" | sed 's#^\([A-Za-z]*://[^/?#]*\).*#\1#' | tr 'A-Z' 'a-z'; }
# norm URL: origin in lower case plus the rest unchanged, for comparing redirect targets.
norm() { _o=$(origin "$1"); r=$(printf '%s\n' "$1" | sed 's#^[A-Za-z]*://[^/?#]*##'); printf '%s%s\n' "$_o" "${r:-/}"; }
origins=""; skip=""; listed=""
for url in "$@"; do
  case "$url" in [Hh][Tt][Tt][Pp]://*|[Hh][Tt][Tt][Pp][Ss]://*) ;; *) echo "ERROR $url is not an http:// or https:// URL, nothing tested"; exit 2;; esac
  listed="$listed $(norm "$url")"
  o=$(origin "$url")
  case " $origins " in *" $o "*) ;; *) origins="$origins $o";; esac
done
for url in "$@"; do check page "$url"; done
for o in $origins; do
  case " $skip " in *" $o "*) continue;; esac
  check 404-probe "$o/vd-probe-$rnd"
  check 400-probe "$o/" -H "X-Lab-Probe: $long"
done
[ "$fails" = 1 ] && exit 1
[ "$untested" = 1 ] && exit 2
echo "note only the $# listed URL(s) and their hosts' error pages were checked; list one URL per route group"
exit 0
