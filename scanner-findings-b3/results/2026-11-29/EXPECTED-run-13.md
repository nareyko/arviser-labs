# Expected results for runs 13 to 15, written before run 13

Written 2026-11-29T08:02Z, after a third independent check of runs 10 to 12 and before run 13. Test changes: only `*`, a host of `*`, and `http:`, `https:`, `ws:` or `wss:` (bare or with a host of `*`) count as "allows any site"; other schemes count as a list. A COOKIE value without "=" answers COULD NOT TELL before any request. A redirect to the same URL answers "redirects to itself" directly (N31). An empty X-Frame-Options value prints as "[] (empty)". New cases N37 to N39 and X6. All other rows as in `EXPECTED-run-10.md`. Every row applies to both clients.

| ID | Env | Args | Exit | Reason |
| --- | --- | --- | ---: | --- |
| N1 |  | `http://ngx-xfo/` | 1 | FINDING: no X-Frame-Options, no frame-ancestors |
| N2 |  | `http://ngx-xfo:8080/` | 2 | no finding; COULD NOT TELL, printing what the response carried (frame-ancestors 'self' (XFO SAMEORIGIN ignored)) |
| N3 |  | `http://ngx-xfo:8081/` | 2 | no finding; COULD NOT TELL, printing what the response carried (stated limit: `/app/` not listed) |
| N4 |  | `http://ngx-xfo:8081/ http://ngx-xfo:8081/app/` | 1 | FINDING: `/app/` has its own add_header and lost both frame headers |
| N5 |  | `http://ngx-xfo:8082/ http://ngx-xfo:8082/app/` | 2 | no finding; COULD NOT TELL, printing what the response carried (add_header_inherit merge keeps them on `/app/`) |
| N6 |  | `http://ngx-xfo:8083/` | 1 | FINDING: frame-ancestors * wins over X-Frame-Options DENY |
| N7 |  | `http://ngx-xfo:8084/` | 1 | FINDING: default-src does not cover frame-ancestors; no XFO |
| N8 |  | `http://ngx-xfo:8085/` | 1 | FINDING: ALLOW-FROM is not DENY or SAMEORIGIN |
| N9 | | `http://ngx-xfo:8086/` | 2 | COULD NOT TELL: two X-Frame-Options lines, both SAMEORIGIN; one distinct value, a note says browsers read them as one |
| N10 |  | `http://ngx-xfo:8087/` | 2 | no finding; COULD NOT TELL, printing what the response carried (proxy_hide_header leaves one) |
| N11 |  | `http://ngx-xfo:8088/` | 1 | FINDING: meta tags only; a meta note is printed |
| N12 |  | `http://ngx-xfo:8089/` | 1 | FINDING: report-only does not count; a note is printed |
| N13 |  | `http://ngx-xfo:8090/` | 1 | FINDING: first frame-ancestors (*) counts; a duplicate note is printed |
| N14 |  | `http://ngx-xfo:8091/ http://ngx-xfo:8091/x/` | 2 | no finding; COULD NOT TELL, printing what the response carried (case-insensitive names and keyword; trimmed XFO value) |
| N15 |  | `http://ngx-xfo:8092/` | 2 | no finding; COULD NOT TELL, printing what the response carried (second CSP line restricts) |
| N16 |  | `http://ngx-xfo:8093/` | 2 | no finding; COULD NOT TELL, printing what the response carried (second comma-joined policy restricts) |
| N17 | | `http://ngx-xfo:8094/` | 2 | COULD NOT TELL: SAMEORIGIN and DENY; a note says browsers block every frame, the site's own included |
| N18 |  | `http://ngx-xfo:8095/` | 1 | FINDING: frame-ancestors https: allows any HTTPS site |
| N19 |  | `http://ngx-xfo:8096/` | 2 | no finding; COULD NOT TELL, printing what the response carried (unquoted self is a host name and restricts; a note is printed) |
| N20 |  | `http://ngx-xfo:8097/` | 2 | COULD NOT TELL: redirect to `/home/`, not listed |
| N21 |  | `http://ngx-xfo:8097/ http://ngx-xfo:8097/home/` | 1 | FINDING: `/home/` has no frame header |
| N22 |  | `http://ngx-xfo:8098/` | 2 | COULD NOT TELL: redirect to https://ngx-xfo:8444/, not listed |
| N23 |  | `http://ngx-xfo:8098/ https://ngx-xfo:8444/` | 1 | FINDING: the HTTPS page has no frame header |
| N24 |  | `http://ngx-xfo:8099/missing` | 2 | COULD NOT TELL: status 404, not a page |
| N25 |  | `http://ngx-xfo:8099/` | 1 | FINDING: the real page has no frame header |
| N26 |  | `http://ngx-xfo:8100/` | 2 | no finding; COULD NOT TELL, printing what the response carried (two policies, both restrict; info lines show the partner allowed in one only) |
| N27 |  | `https://ngx-xfo:8443/` | 2 | no finding; COULD NOT TELL, printing what the response carried (fixed HTTPS) |
| N28 |  | `http://ngx-xfo:8443/` | 2 | COULD NOT TELL: plain HTTP to a TLS port: 400 |
| N29 |  | `https://ngx-xfo/` | 2 | COULD NOT TELL: TLS to a plain port: no HTTP answer |
| N30 |  | `http://ngx-xfo/data.json` | 2 | COULD NOT TELL: JSON, not an HTML page |
| A1 |  | `http://apache-xfo-vuln/ http://apache-xfo-vuln/app/` | 1 | FINDING: static page has no header (`/app/` passes with the app's XFO) |
| A2 |  | `http://apache-xfo-hdr/` | 2 | no finding; COULD NOT TELL, printing what the response carried (`Header always set` on a static page) |
| A3 | | `http://apache-xfo-hdr/ http://apache-xfo-hdr/app/` | 2 | COULD NOT TELL on both: `/app/` has two equal SAMEORIGIN lines (note) |
| A4 |  | `http://apache-xfo-hdr:8080/ http://apache-xfo-hdr:8080/app/` | 2 | no finding; COULD NOT TELL, printing what the response carried (onsuccess unset, then always set: one XFO, plus frame-ancestors) |
| E1 |  | `http://app-xfo-vuln:3000/` | 1 | FINDING: Express defaults |
| E2 |  | `http://app-xfo-helmet:3000/` | 2 | no finding; COULD NOT TELL, printing what the response carried (helmet defaults) |
| E3 |  | `http://app-xfo-xfo:3000/` | 2 | no finding; COULD NOT TELL, printing what the response carried (XFO SAMEORIGIN only) |
| E4 |  | `http://app-xfo-embed:3000/` | 2 | no finding; COULD NOT TELL, printing what the response carried (frame-ancestors 'self' plus one partner) |
| E5 |  | `http://app-xfo-signin:3000/account` | 2 | COULD NOT TELL: redirect to `/login`, not listed |
| E6 |  | `http://app-xfo-signin:3000/account http://app-xfo-signin:3000/login` | 2 | no finding; COULD NOT TELL, printing what the response carried (stated limit: the signed-in page is seen only as a redirect; a note says to use COOKIE) |
| E7 | `-e COOKIE=sid=lab` | `http://app-xfo-signin:3000/account http://app-xfo-signin:3000/login` | 1 | FINDING: with the cookie, `/account` has no frame header |
| X1 |  | `http://hang:443/` | 2 | COULD NOT TELL: port accepts and never answers (10 s) |
| X2 |  | `http://hang:9922/` | 2 | COULD NOT TELL: SSH banner, not HTTP |
| X3 |  | `http://no-such-host/` | 2 | COULD NOT TELL: unknown host |
| X4 |  | `ftp://ngx-xfo/` | 2 | COULD NOT TELL: not http(s) |
| X5 |  | `` | 2 | COULD NOT TELL: no URL |
| A5 |  | `http://apache-xfo-hdr:8081/app/` | 2 | no finding; COULD NOT TELL, printing what the response carried (the printed snippet: one XFO; two CSP lines, the app's and Apache's; the "every policy" note is printed (the partner is allowed in one list only)) |
| A6 |  | `http://apache-xfo-hdr:8082/app/` | 2 | no finding; COULD NOT TELL, printing what the response carried (`Header set` replaces the app's CSP: one CSP line, `frame-ancestors 'self'` only; the app's own directives (script-src and the rest) are gone, which the raw-header probe shows; the test cannot see that loss) |
| N31 | | `http://ngx-xfo:8101/` | 2 | COULD NOT TELL: `/` redirects to itself; the line "redirects (302) to itself" is printed |
| N32 | | `http://ngx-xfo:8102/a http://ngx-xfo:8102/b` | 2 | COULD NOT TELL: `/a` and `/b` redirect to each other, both listed, nothing is read; the loop line is printed for each |
| F1 | | `http://hang:8085/` | 1 | FINDING: the folded CSP line holds frame-ancestors *, which overrides X-Frame-Options DENY once the lines are joined |
| N33 | | `http://ngx-xfo:8104/` | 2 | COULD NOT TELL: `https://*.example.com` does not allow every site; host-wildcard note printed |
| N34 | | `http://ngx-xfo:8105/` | 2 | COULD NOT TELL: `*.com`; host-wildcard note naming public suffixes printed |
| N35 | | `http://ngx-xfo:8106/` | 1 | FINDING: two values, neither deny, sameorigin nor allowall |
| N36 | | `http://ngx-xfo:8107/` | 2 | COULD NOT TELL: `sameorigin` and `SAMEORIGIN` are one value after lower-casing; note printed |
| Q1 | | `http://hang:8086/page` | 2 | COULD NOT TELL: query-only redirect to `/page?lang=en`, not listed; the message names the Location |
| Q2 | | `http://hang:8086/page http://hang:8086/page?lang=en` | 1 | FINDING: the page behind the query-only redirect has no frame header |
| N37 | | `http://ngx-xfo:8108/` | 2 | COULD NOT TELL: `'self' chrome-extension:` is a list (only http:, https:, ws:, wss: open framing to any website) |
| N38 | | `http://ngx-xfo:8109/` | 2 | COULD NOT TELL: `chrome-extension://*` is a list |
| N39 | | `http://ngx-xfo:8110/` | 1 | FINDING: `wss:` allows any site |
| X6 | `-e COOKIE=sid` | `http://app-xfo-signin:3000/account` | 2 | COULD NOT TELL: COOKIE without "=" is refused before any request |

Missing tools: with `curl`, `awk`, `grep`, `sed`, `tail` or `mktemp` removed from PATH, against `http://ngx-xfo/`: exit 2 each, on both clients.

Probe expectations (not test cases): `Strict-Transport-Security: max-age=300` on ngx-xfo:80 and on 8082 `/` and `/app/` (add_header_inherit merge); absent on 8080 (its own add_header lines). The helmet target sends Cross-Origin-Opener-Policy: same-origin, Cross-Origin-Resource-Policy: same-origin, Referrer-Policy: no-referrer and Strict-Transport-Security: max-age=31536000; includeSubDomains, per the helmet README.

Scanners: unchanged targets and settings; ZAP 10020 may vary on 8097 and 8081 as in runs 7 to 9.
