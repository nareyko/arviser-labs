#!/bin/sh
# Test: can another site frame the listed HTML pages? (ZAP 10020 and related IDs)
# Usage: frame-options.sh url [url...]      optional env COOKIE='name=value' for signed-in pages
#   List the URLs from the scanner report, one per route group (home, sign-in, account, admin,
#   a page served by each proxied app). Each must answer 2xx with an HTML page.
# Answers only two things (owner rule, 29 November 2026):
#   exit 1  FINDING         a listed page was fetched and its headers do not limit framing
#   exit 2  COULD NOT TELL  no finding, or the page could not be read; what the responses carried
#                           is printed as plain information
# There is no exit 0. No answer of this script means that framing is limited.
# Needs: POSIX sh, curl, awk, grep, sed, tr, head, tail, mktemp; COULD NOT TELL if one is missing.
#
# How a fetched page is read, after the HTML processing model and CSP Level 3:
# - Folded header lines (a line starting with a space or tab) are joined to the line before.
# - Every Content-Security-Policy header line is split on commas into policies, each policy on
#   semicolons into directives. Directive names match in any case; only the first
#   frame-ancestors of a policy counts (CSP 3 ignores duplicates). Report-only policies and
#   <meta> tags do not count.
# - A frame-ancestors list is "any site" when it holds *, a host of * (*:443), or http:, https:, ws: or wss:
#   bare or with a host of * (https://*). Other schemes (data:, chrome-extension:) count as a list.
# - X-Frame-Options values are split on commas, trimmed, lower-cased and de-duplicated first
#   (the HTML Standard reads them as a set).
# - FINDING: no X-Frame-Options and no frame-ancestors; frame-ancestors present and every such
#   list allows any site (browsers then ignore X-Frame-Options, even DENY); or, without
#   frame-ancestors, an X-Frame-Options set that is one value other than deny or sameorigin, or
#   several values none of which is deny, sameorigin or allowall.
# - One distinct value deny or sameorigin (repeats count as one): no finding. Several distinct
#   values that include deny, sameorigin or allowall: no finding, with a note that browsers then
#   block every frame, the site's own included.
# - Everything else is COULD NOT TELL, with the header values printed.
# - COULD NOT TELL as well: no HTTP answer, a status other than 2xx, a listed URL that itself
#   returns 400 (http:// sent to a TLS port), a redirect whose target is not listed, a redirect
#   chain that loops or never reaches a page that was read, a response that is not text/html or
#   application/xhtml+xml, a URL that is not http(s), a missing tool, headers it could not read.
# curl -q: no ~/.curlrc; --noproxy '*': proxy variables are not used; -k: certificates not judged.
[ $# -gt 0 ] || { echo "COULD NOT TELL: usage: $0 url..."; exit 2; }
case "${COOKIE:-}" in
  ""|*=*) ;;
  *) echo "COULD NOT TELL: COOKIE must be name=value (curl would read '$COOKIE' as a file name); nothing was read"; exit 2;;
esac
for t in curl awk grep sed tr head tail mktemp; do
  command -v "$t" >/dev/null 2>&1 || { echo "COULD NOT TELL: $t not found, nothing was read"; exit 2; }
done
tmp=$(mktemp -d) || { echo "COULD NOT TELL: no temporary directory, nothing was read"; exit 2; }
trap 'rm -rf "$tmp"' EXIT
findings=0; n=0; redirs=""; readok=""

origin() { printf '%s\n' "$1" | sed 's#^\([A-Za-z]*://[^/?#]*\).*#\1#' | tr 'A-Z' 'a-z'; }
norm() { _o=$(origin "$1"); _r=$(printf '%s\n' "$1" | sed 's#^[A-Za-z]*://[^/?#]*##'); printf '%s%s\n' "$_o" "${_r:-/}"; }
cnt() { echo "COULD NOT TELL $*"; }

check() {
  url=$1; n=$((n + 1)); h="$tmp/$n.h"; b="$tmp/$n.b"
  if [ -n "${COOKIE:-}" ]; then set -- -b "$COOKIE"; else set --; fi
  if ! curl -q --noproxy '*' -sk --max-time 10 -A 'frame-options-test' -D "$h" -o "$b" "$@" "$url" 2>/dev/null; then
    cnt "$url: no HTTP answer, nothing was read"; return
  fi
  # Last header block only (a 100 Continue comes first), CR removed, folded lines joined.
  tr -d '\r' < "$h" | awk '
    /^HTTP\// { n = 0 }
    /^[ \t]/ && n > 0 { v = $0; sub(/^[ \t]+/, " ", v); l[n] = l[n] v; next }
    { l[++n] = $0 }
    END { for (i = 1; i <= n; i++) print l[i] }' > "$h.u"
  status=$(head -n 1 "$h.u")
  case "$status" in HTTP/*) ;; *) cnt "$url: not an HTTP response, nothing was read"; return;; esac
  code=$(printf '%s\n' "$status" | awk '{ print $2 }')
  case "$code" in
    400) cnt "$url: the URL itself was rejected (400), check scheme and port; nothing was read"; return;;
    3[0-9][0-9])
      loc=$(awk 'tolower(substr($0, 1, 9)) == "location:" { v = substr($0, 10); gsub(/^[ \t]+|[ \t]+$/, "", v); print v; exit }' "$h.u")
      case "$loc" in
        "") target="";;
        [Hh][Tt][Tt][Pp]://*|[Hh][Tt][Tt][Pp][Ss]://*) target=$loc;;
        //*) target="${url%%://*}:$loc";;
        /*) target="$(origin "$url")$loc";;
        \?*) base=${url%%[?#]*}; target="$base$loc";;
        *) base=${url%%[?#]*}; target="${base%/*}/$loc";;
      esac
      tn=$(norm "$target")
      if [ -n "$target" ] && [ "$tn" = "$(norm "$url")" ]; then
        cnt "$url: redirects ($code) to itself (Location: $loc); the page was not read"; return
      fi
      if [ -n "$target" ]; then
        case " $listed " in
          *" $tn "*) echo "info $url redirects ($code) to $target, which is listed and read on its own"
                     redirs="$redirs $(norm "$url")>$tn"; return;;
        esac
      fi
      cnt "$url: redirects ($code) to ${target:-nowhere} (Location: ${loc:-none}); that URL, query string included, is not listed, so the page behind the redirect was not read"
      return;;
    2[0-9][0-9]) ;;
    *) cnt "$url: status $code, not a page; list a URL that answers 2xx"; return;;
  esac
  ctype=$(awk 'tolower(substr($0, 1, 13)) == "content-type:" { print tolower(substr($0, 14)) }' "$h.u" | tail -n 1 | tr -d ' \t')
  case "$ctype" in
    text/html|text/html\;*|application/xhtml+xml|application/xhtml+xml\;*) ;;
    *) cnt "$url: Content-Type '${ctype:-none}' is not an HTML page"; return;;
  esac
  res=$(awk '
    function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
    function kind(v,   t, k, i, x, other, any) {
      k = split(trim(v), t, /[ \t]+/); other = 0; any = 0
      if (k == 0 || (k == 1 && tolower(t[1]) == "'"'"'none'"'"'")) return "none"
      for (i = 1; i <= k; i++) {
        x = tolower(t[i])
        if (x == "'"'"'none'"'"'") continue
        other++
        if (x == "*" || x ~ /^(http|https|ws|wss):$/ || x ~ /^((http|https|ws|wss):\/\/)?\*(:[0-9*]+)?(\/.*)?$/) any = 1
        else if (x ~ /^([a-z][a-z0-9+.-]*:\/\/)?\*\./) wild = wild " " t[i]
      }
      if (other == 0) return "none"
      return any ? "any" : "list"
    }
    {
      i = index($0, ":"); if (i == 0) next
      name = tolower(substr($0, 1, i - 1)); v = substr($0, i + 1)
      if (name == "x-frame-options") {
        xlines++; m = split(v, parts, ",")
        for (j = 1; j <= m; j++) { x0 = tolower(trim(parts[j])); xv[++xn] = trim(parts[j]); if (!(x0 in xset)) { xset[x0] = 1; xd++; xdl[xd] = x0 } }
      } else if (name == "content-security-policy") {
        np = split(v, pols, ",")
        for (p = 1; p <= np; p++) {
          nd = split(pols[p], dirs, ";"); found = 0
          for (d = 1; d <= nd; d++) {
            dd = trim(dirs[d]); if (dd == "") continue
            dn = dd; sub(/[ \t].*$/, "", dn); dn = tolower(dn)
            if (dn != "frame-ancestors") continue
            if (found) { print "note a second frame-ancestors in one policy is ignored by browsers: " dd; continue }
            found = 1; val = substr(dd, length("frame-ancestors") + 1)
            fa++; fk[fa] = kind(val); fv[fa] = trim(val)
          }
        }
      } else if (name == "content-security-policy-report-only" && tolower(v) ~ /frame-ancestors/) {
        print "note the response carried Content-Security-Policy-Report-Only with frame-ancestors; report-only is not enforced"
      }
    }
    END {
      lim = 0
      for (k = 1; k <= fa; k++) {
        print "info the response carried frame-ancestors (policy " k "): " (fv[k] == "" ? "(empty list)" : fv[k]) (fk[k] == "any" ? " [allows any site]" : "")
        if (fk[k] != "any") lim = 1
        if (wild != "") { print "note frame-ancestors has a host wildcard (" substr(wild, 2) "): every subdomain under it may frame the page; on a public suffix or a shared hosting domain that is every customer there"; wild = "" }
        if (fv[k] ~ /(^|[ \t])(self|none)([ \t]|$)/) print "note unquoted self or none in frame-ancestors is read as a host name; the keywords are '"'"'self'"'"' and '"'"'none'"'"'"
      }
      if (fa > 1 && lim) print "note a frame has to be allowed by every policy; a site missing from one list cannot frame the page"
      xs = (xlines > 0 && xn == 0) ? "[] (empty)" : ""
      for (k = 1; k <= xn; k++) xs = xs (k > 1 ? ", " : "") "[" xv[k] "]"
      if (lim) {
        if (xlines > 0) print "info the response carried X-Frame-Options " xs "; browsers ignore it when frame-ancestors is present"
        print "VERDICT none the response carried a frame-ancestors that does not allow every site; no finding"; exit
      }
      if (fa > 0) { print "VERDICT finding frame-ancestors allows any site; browsers then ignore X-Frame-Options " (xlines ? xs : "(none sent)"); exit }
      if (xlines == 0) { print "VERDICT finding no X-Frame-Options and no frame-ancestors"; exit }
      if (xd == 1 && (xdl[1] == "deny" || xdl[1] == "sameorigin")) {
        if (xn > 1) print "note X-Frame-Options came as " xn " values in " xlines " header line(s), all " xdl[1] "; browsers read them as one (ZAP reports separate lines as 10020-2)"
        print "VERDICT none the response carried X-Frame-Options " xs " and no frame-ancestors; no finding"; exit
      }
      if (xd > 1 && (("deny" in xset) || ("sameorigin" in xset) || ("allowall" in xset))) {
        print "note X-Frame-Options has " xd " different values " xs "; browsers then block every frame, the site'"'"'s own included"
        print "VERDICT none the response carried X-Frame-Options " xs " and no frame-ancestors; no finding"; exit
      }
      print "VERDICT finding X-Frame-Options " xs " is not one DENY or SAMEORIGIN value; browsers treat it as absent"
    }' "$h.u")
  verdict=$(printf '%s\n' "$res" | sed -n 's/^VERDICT //p' | head -n 1)
  printf '%s\n' "$res" | grep -E '^(info|note) ' | sed "s#^\([a-z]*\) #\1 $url: #"
  if grep -Eiq '<meta[^>]*http-equiv=["'"'"']?(x-frame-options|content-security-policy)' "$b"; then
    echo "note $url: a <meta> tag sets X-Frame-Options or a CSP; browsers ignore both for framing"
  fi
  case "$verdict" in
    finding\ *) echo "FINDING $url ($code): ${verdict#finding }"; findings=1; readok="$readok $(norm "$url")";;
    none\ *) cnt "$url ($code): ${verdict#none }"; readok="$readok $(norm "$url")";;
    *) cnt "$url: headers could not be read";;
  esac
}

listed=""
for url in "$@"; do
  case "$url" in [Hh][Tt][Tt][Pp]://*|[Hh][Tt][Tt][Pp][Ss]://*) ;; *) echo "COULD NOT TELL: $url is not an http:// or https:// URL, nothing was read"; exit 2;; esac
  listed="$listed $(norm "$url")"
done
[ -n "${COOKIE:-}" ] && echo "note requests carry the cookie from COOKIE"
for url in "$@"; do check "$url"; done
# Each redirect must lead, through listed redirects, to a page that was read.
for r in $redirs; do
  src=${r%%>*}; cur=$src; hops=0; end=""
  while [ $hops -lt 10 ]; do
    nxt=""
    for s in $redirs; do [ "${s%%>*}" = "$cur" ] && { nxt=${s#*>}; break; }; done
    [ -z "$nxt" ] && { end=$cur; break; }
    cur=$nxt; hops=$((hops + 1))
  done
  case " $readok " in
    *" $end "*) if [ -n "$end" ]; then echo "info $src: the redirect chain ends at $end, which was read"
                else cnt "$src: the redirect chain loops or never reaches a page that was read"; fi;;
    *) cnt "$src: the redirect chain loops or never reaches a page that was read";;
  esac
  [ -z "${COOKIE:-}" ] && echo "note $src answered with a redirect; a signed-in page fetched without its cookie looks like this; run again with COOKIE=..."
done
[ "$findings" = 1 ] && exit 1
echo "COULD NOT TELL: no finding on the $# listed URL(s). Only missing protection is reported; the lines above show what the responses carried. URLs, route groups and signed-in pages that were not listed were not read."
exit 2
