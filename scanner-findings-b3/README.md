# Lab: scanner findings, batch 3, checked before and after the fix

Lab for one page of the knowledge-base family "Scanner findings, explained for the team that received them": the missing anti-clickjacking header (ZAP 10020, with the related Nessus, nuclei and Burp IDs). Variants without the header, with it and with it set half way on nginx, Apache httpd and Express, negative cases that the test must answer COULD NOT TELL, one shell test, and two scanners (ZAP baseline, nuclei).

Status: lab for an arviser.com knowledge-base page on scanner findings; the page will be linked here when it is published. Licence: MIT (`LICENSE`). Tool output inside `results/` keeps its own licence: ZAP reports carry ZAP's alert texts (Apache 2.0), nuclei output carries template metadata (MIT).

## What is here

| Path | What it is |
| --- | --- |
| `targets/nginx/frame.conf` | nginx defaults (80); the printed snippet (8080); a `location` with its own `add_header` that loses the frame headers (8081) and the same with `add_header_inherit merge` (8082); `X-Frame-Options: DENY` with `frame-ancestors *` (8083); `default-src 'self'` only (8084); `ALLOW-FROM` (8085); proxy with two `X-Frame-Options` (8086) and with `proxy_hide_header` (8087); meta tags only (8088); report-only CSP (8089); a duplicate directive (8090); odd but valid case and spacing (8091); two CSP lines (8092); two comma-joined policies (8093); two values in one XFO line (8094); `frame-ancestors https:` (8095); unquoted `self` (8096); a redirect to `/home/` (8097); an `http://` redirect to an HTTPS port without the header (8098); a header only on 404 pages (8099); a proxy that adds `frame-ancestors 'self'` in front of an app that allows a partner (8100); HTTPS with the snippet (8443) and without the header (8444); `/` redirecting to itself (8101) and `/a`, `/b` redirecting to each other (8102); host wildcards (8104, 8105); `X-Frame-Options` value sets (8106, 8107); other schemes and `wss:` (8108 to 8110); one `http`-level `add_header Strict-Transport-Security` that servers with their own `add_header` lines do not inherit; a JSON answer (`/data.json` on 80). |
| `targets/apache/frame.conf` | Apache defaults (`-D vuln`); `Header always set` only, in front of an app that sends its own `X-Frame-Options` (`-D hdr`, port 80); `Header onsuccess unset` plus `Header always set` (port 8080). |
| `targets/express/app.js` | `VARIANT=vuln` (defaults), `helmet`, `xfo` (helmet without its CSP), `embed` (frame-ancestors with one partner), `signin` (`/account` redirects to `/login` without the lab cookie and answers without a frame header with it). |
| `targets/hang/hang.js` | A port that accepts and never answers (443), one that answers with an SSH banner (9922), a raw HTTP page with a CSP folded over two lines (8085), and a query-only redirect (8086). |
| `targets/client/Dockerfile` | Second test client: Alpine with BusyBox tools and curl. |
| `tests/frame-options.sh` | The test. Exit 1 FINDING, 2 COULD NOT TELL; no exit 0. |
| `scripts/run-lab.sh` | Starts everything on an internal Docker network, runs the test from both clients, the missing-tool cases and the scanners, writes `results/<date>/run-N/`. Images pinned by digest. |
| `scripts/summarize.py` | Builds `summary.md` for one run: each case against `EXPECTED.md`, GNU against BusyBox, scanner hits. Standard library only. |
| `scripts/adhoc-nuclei-8098.sh` | One-off nuclei debug run after run 3 (why the `http://` redirect on 8098 gave no match). |
| `results/2026-11-29/` | Expected results before each round (`EXPECTED.md`, `EXPECTED-additions.md`, `EXPECTED-run-4.md`, `EXPECTED-run-7.md`, `EXPECTED-run-10.md`, `EXPECTED-run-13.md`), `environment*.md`, record runs 13 to 15 (`summary.md` in each: answers per case and client, message checks, missing tools, scanner hits), history: a smoke folder, runs 1 to 3 (earlier pass/fail test), run 4 (loop message missing), run 5 (stopped), runs 7 to 9 and 10 to 12 in `history-run-N` (repeated X-Frame-Options values, then every bare scheme, counted as a finding), and `adhoc-nuclei-8098/`. Summaries of runs 13 to 15 are built with `EXPECTED=EXPECTED-run-13.md`. |

## The test

`frame-options.sh url...` (optional env `COOKIE='name=value'` for pages behind sign-in). It answers only two things, under the owner's rule of 29 November 2026; there is no exit 0.

| Answer | When |
| --- | --- |
| FINDING (exit 1) | a listed page was fetched and carried no frame header; or `frame-ancestors` that allows any site (`*`, a host of `*`, or `http:`, `https:`, `ws:` or `wss:`, bare or with a host of `*`; other schemes count as a list) in every policy that has it, even next to `X-Frame-Options: DENY`; or, without `frame-ancestors`, an `X-Frame-Options` whose values, lower-cased with repeats counted once, are one value other than `deny` or `sameorigin` (`ALLOW-FROM`) or several values none of which is `deny`, `sameorigin` or `allowall`; headers only in `<meta>` tags or a report-only policy count as none |
| COULD NOT TELL (exit 2) | everything else, with what each response carried printed as information (several different `X-Frame-Options` values that include `deny`, `sameorigin` or `allowall` come with a note that browsers block every frame; a host wildcard in `frame-ancestors` comes with a note); also no HTTP answer, a status other than 2xx, a listed URL that returns 400, a redirect whose target, query string included, is not listed, a redirect to itself, a redirect chain that loops, a COOKIE value without `=`, a response that is not HTML, a URL that is not http(s), a missing tool, unreadable headers |

It needs a POSIX shell, `curl`, `awk`, `grep`, `sed`, `tr`, `head`, `tail`, `mktemp`, and answers COULD NOT TELL if one is missing. curl runs with `-q --noproxy '*'`; folded header lines are joined. Same answers with GNU tools (Debian) and BusyBox (Alpine).

## Run it here

1. Pull the images by the digests in `scripts/run-lab.sh` and build the client: `docker build -t sfb3-busybox-client:local targets/client`.
2. Into `$WORK/nuclei-b3/` outside the repository: the nuclei 3.11.1 Linux binary (check the release checksum) and, from nuclei-templates commit `eb28249`, `http/misconfiguration/http-missing-security-headers.yaml` in `tpl/`.
3. `npm ci` in `targets/express` inside `node:22-slim` (the lock file pins express 5.3.0 and helmet 8.3.0).
4. `chmod -R a+rX targets tests scripts`, then `WORK=$WORK OUT=results/<date>/run-1 sh scripts/run-lab.sh` and `EXPECTED=EXPECTED-run-13.md python3 -I scripts/summarize.py results/<date>/run-1`.

The network uses the subnet 10.213.48.0/24; change `SUBNET` if it is taken. About 2.5 GB of images, most of it ZAP. `SCANNERS=0` skips ZAP and nuclei.

## Run the test on your own site

Run it only against systems you own or are allowed to test.

## Limits

One version each of nginx, Apache, Express and helmet, synthetic targets, one day. The configurations are deterministic, so three record runs show the test is stable (ZAP's results varied), not that results hold for other builds. No browser was run: the test follows the HTML and CSP specifications. Nessus, Burp, IIS, CDNs, load balancers and hosting platforms were not run.
