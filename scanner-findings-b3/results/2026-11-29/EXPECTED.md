# Expected results for runs 1 to 3, written before any run

Written 2026-11-29T06:15Z, before the first start of the lab (no smoke run, no development run of the targets yet). The pass rule is in the header of `tests/frame-options.sh`. Every row applies to both clients (GNU and BusyBox) with the same exit code. `scripts/summarize.py` reads the table below; the Args column must match the command in `run-lab.sh` exactly.

## Test exits, `tests/frame-options.sh`

| ID | Env | Args | Exit | Reason |
| --- | --- | --- | ---: | --- |
| N1 | | `http://ngx-xfo/` | 1 | no X-Frame-Options, no frame-ancestors |
| N2 | | `http://ngx-xfo:8080/` | 0 | frame-ancestors 'self' (XFO SAMEORIGIN ignored) |
| N3 | | `http://ngx-xfo:8081/` | 0 | stated limit: `/app/` not listed |
| N4 | | `http://ngx-xfo:8081/ http://ngx-xfo:8081/app/` | 1 | `/app/` has its own add_header and lost both frame headers |
| N5 | | `http://ngx-xfo:8082/ http://ngx-xfo:8082/app/` | 0 | add_header_inherit merge keeps them on `/app/` |
| N6 | | `http://ngx-xfo:8083/` | 1 | frame-ancestors * wins over X-Frame-Options DENY |
| N7 | | `http://ngx-xfo:8084/` | 1 | default-src does not cover frame-ancestors; no XFO |
| N8 | | `http://ngx-xfo:8085/` | 1 | ALLOW-FROM is not DENY or SAMEORIGIN |
| N9 | | `http://ngx-xfo:8086/` | 1 | two X-Frame-Options lines (app and nginx) |
| N10 | | `http://ngx-xfo:8087/` | 0 | proxy_hide_header leaves one |
| N11 | | `http://ngx-xfo:8088/` | 1 | meta tags only; a meta note is printed |
| N12 | | `http://ngx-xfo:8089/` | 1 | report-only does not count; a note is printed |
| N13 | | `http://ngx-xfo:8090/` | 1 | first frame-ancestors (*) counts; a duplicate note is printed |
| N14 | | `http://ngx-xfo:8091/ http://ngx-xfo:8091/x/` | 0 | case-insensitive names and keyword; trimmed XFO value |
| N15 | | `http://ngx-xfo:8092/` | 0 | second CSP line restricts |
| N16 | | `http://ngx-xfo:8093/` | 0 | second comma-joined policy restricts |
| N17 | | `http://ngx-xfo:8094/` | 1 | two XFO values in one line |
| N18 | | `http://ngx-xfo:8095/` | 1 | frame-ancestors https: allows any HTTPS site |
| N19 | | `http://ngx-xfo:8096/` | 0 | unquoted self is a host name and restricts; a note is printed |
| N20 | | `http://ngx-xfo:8097/` | 2 | redirect to `/home/`, not listed |
| N21 | | `http://ngx-xfo:8097/ http://ngx-xfo:8097/home/` | 1 | `/home/` has no frame header |
| N22 | | `http://ngx-xfo:8098/` | 2 | redirect to https://ngx-xfo:8444/, not listed |
| N23 | | `http://ngx-xfo:8098/ https://ngx-xfo:8444/` | 1 | the HTTPS page has no frame header |
| N24 | | `http://ngx-xfo:8099/missing` | 2 | status 404, not a page |
| N25 | | `http://ngx-xfo:8099/` | 1 | the real page has no frame header |
| N26 | | `http://ngx-xfo:8100/` | 0 | two policies, both restrict; info lines show the partner allowed in one only |
| N27 | | `https://ngx-xfo:8443/` | 0 | fixed HTTPS |
| N28 | | `http://ngx-xfo:8443/` | 2 | plain HTTP to a TLS port: 400 |
| N29 | | `https://ngx-xfo/` | 2 | TLS to a plain port: no HTTP answer |
| N30 | | `http://ngx-xfo/data.json` | 2 | JSON, not an HTML page |
| A1 | | `http://apache-xfo-vuln/ http://apache-xfo-vuln/app/` | 1 | static page has no header (`/app/` passes with the app's XFO) |
| A2 | | `http://apache-xfo-fixed/` | 0 | `Header always set` on a static page |
| A3 | | `http://apache-xfo-fixed/ http://apache-xfo-fixed/app/` | 1 | `/app/`: two X-Frame-Options (always table plus the app's) |
| A4 | | `http://apache-xfo-fixed:8080/ http://apache-xfo-fixed:8080/app/` | 0 | onsuccess unset, then always set: one XFO, plus frame-ancestors |
| E1 | | `http://app-xfo-vuln:3000/` | 1 | Express defaults |
| E2 | | `http://app-xfo-helmet:3000/` | 0 | helmet defaults |
| E3 | | `http://app-xfo-xfo:3000/` | 0 | XFO SAMEORIGIN only |
| E4 | | `http://app-xfo-embed:3000/` | 0 | frame-ancestors 'self' plus one partner |
| E5 | | `http://app-xfo-signin:3000/account` | 2 | redirect to `/login`, not listed |
| E6 | | `http://app-xfo-signin:3000/account http://app-xfo-signin:3000/login` | 0 | stated limit: the signed-in page is seen only as a redirect; a note says to use COOKIE |
| E7 | `-e COOKIE=sid=lab` | `http://app-xfo-signin:3000/account http://app-xfo-signin:3000/login` | 1 | with the cookie, `/account` has no frame header |
| X1 | | `http://hang:443/` | 2 | port accepts and never answers (10 s) |
| X2 | | `http://hang:9922/` | 2 | SSH banner, not HTTP |
| X3 | | `http://no-such-host/` | 2 | unknown host |
| X4 | | `ftp://ngx-xfo/` | 2 | not http(s) |
| X5 | | `` | 2 | no URL |

Missing tools (`tools.txt`): with `curl`, `awk`, `grep`, `sed` or `mktemp` removed from PATH, against `http://ngx-xfo/` (vulnerable): exit 2 each, on both clients.

## Scanners (run 1 to 3, same expectation each run)

ZAP 2.17.0 baseline, default threshold, rule source at zap-extensions afb5113e:
- 10020-1 on `ngx-xfo/`, `:8084/`, `:8088/` (with 10020-3 for the meta tag), `:8097/home/`, `:8099/` and `app-xfo-vuln:3000/`.
- `:8081/`: 10020-1 on `/app/` only, if the spider follows the link.
- No 10020 on `:8080/` and `:8083/` (frame-ancestors present, the rule stops reading). On `:8083/` this is a false negative. 10055 (CSP) may report the wildcard there; not predicted.
- `:8090/`: no 10020 (the word frame-ancestors is present). False negative.
- `:8085/`: 10020-4. `:8086/`: 10020-2. `:8094/`: no 10020 (the value contains "deny" and "sameorigin"), unknown whether anything else fires.
- `apache-xfo-fixed/`: 10020-2 on `/app/` if the spider follows the link.
- Redirects (8097 `/`) and the 404 on 8099 are skipped by the rule at the default threshold.

nuclei 3.11.1, `http-missing-security-headers` at nuclei-templates eb28249, matcher `x-frame-options`:
- matches on 80, 8083 is not matched (the header name is present), 8081 is not matched (only `/` is requested), 8085 is not matched (ALLOW-FROM still contains the header name), 8088 matches (meta does not count), 8094 not matched, 8097 matches after following the redirect to `/home/` (unknown: whether the redirect is followed for a relative Location), 8098 matches after following to 8444, 8099 matches (status is 200 on `/`), 8080 and app-xfo-helmet not matched.
