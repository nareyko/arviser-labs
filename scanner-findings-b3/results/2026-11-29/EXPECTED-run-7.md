# Expected results for runs 7 to 9, written before run 7

Written 2026-11-29T07:01Z, before run 7. Same cases and exits as `EXPECTED-run-4.md` (written 06:53Z, before run 4). Changes since: the Apache target is renamed `apache-xfo-hdr` (was `apache-xfo-fixed`), and N31 and N32 must also print the line "the redirect chain loops or never reaches a page that was read", which run 4 did not. Background, as written before run 4: after an independent check of runs 1 to 3. The test was rewritten under the owner's rule of 29 November 2026: it answers only FINDING (exit 1) or COULD NOT TELL (exit 2) and has no exit 0. Every case that gave exit 0 in runs 1 to 3 is now expected to give exit 2 and print what the response carried. New cases: a self-redirect (N31), a two-URL redirect loop (N32), a folded header line (F1). Other changes: curl runs with `--noproxy '*'`, `tail` joins the tool check (one more missing-tool case). Every row applies to both clients.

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
| N9 |  | `http://ngx-xfo:8086/` | 1 | FINDING: two X-Frame-Options lines (app and nginx) |
| N10 |  | `http://ngx-xfo:8087/` | 2 | no finding; COULD NOT TELL, printing what the response carried (proxy_hide_header leaves one) |
| N11 |  | `http://ngx-xfo:8088/` | 1 | FINDING: meta tags only; a meta note is printed |
| N12 |  | `http://ngx-xfo:8089/` | 1 | FINDING: report-only does not count; a note is printed |
| N13 |  | `http://ngx-xfo:8090/` | 1 | FINDING: first frame-ancestors (*) counts; a duplicate note is printed |
| N14 |  | `http://ngx-xfo:8091/ http://ngx-xfo:8091/x/` | 2 | no finding; COULD NOT TELL, printing what the response carried (case-insensitive names and keyword; trimmed XFO value) |
| N15 |  | `http://ngx-xfo:8092/` | 2 | no finding; COULD NOT TELL, printing what the response carried (second CSP line restricts) |
| N16 |  | `http://ngx-xfo:8093/` | 2 | no finding; COULD NOT TELL, printing what the response carried (second comma-joined policy restricts) |
| N17 |  | `http://ngx-xfo:8094/` | 1 | FINDING: two XFO values in one line |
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
| A3 |  | `http://apache-xfo-hdr/ http://apache-xfo-hdr/app/` | 1 | FINDING: `/app/`: two X-Frame-Options (always table plus the app's) |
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
| N31 | | `http://ngx-xfo:8101/` | 2 | COULD NOT TELL: `/` redirects to itself; the loop line is printed |
| N32 | | `http://ngx-xfo:8102/a http://ngx-xfo:8102/b` | 2 | COULD NOT TELL: `/a` and `/b` redirect to each other, both listed, nothing is read; the loop line is printed for each |
| F1 | | `http://hang:8085/` | 1 | FINDING: the folded CSP line holds frame-ancestors *, which overrides X-Frame-Options DENY once the lines are joined |

Missing tools: with `curl`, `awk`, `grep`, `sed`, `tail` or `mktemp` removed from PATH, against `http://ngx-xfo/`: exit 2 each, on both clients.

Scanners: unchanged targets, so the same alerts as runs 1 to 3 are expected, with the 8097 ZAP row uncertain (it varied). `hang:8085` is not scanned.
