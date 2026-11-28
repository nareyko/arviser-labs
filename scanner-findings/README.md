# Lab: scanner findings, checked before and after the fix

Lab for the knowledge-base family "Scanner findings, explained for the team that received them". Five findings, vulnerable and fixed variants of each on nginx, Apache httpd and Express, negative cases that a test must not pass, five shell tests, and three scanners (testssl.sh, nuclei, ZAP baseline).

Pages that use this lab: [TLS 1.0 or TLS 1.1 enabled](https://arviser.com/library/findings/tls-1-0-1-1-enabled), [HSTS missing](https://arviser.com/library/findings/hsts-missing), [ZAP alert 10098, Cross-Domain Misconfiguration](https://arviser.com/library/findings/zap-10098-cross-domain-misconfiguration), [Exposed .git/config](https://arviser.com/library/findings/exposed-git-config), [Cookie without Secure or HttpOnly flag](https://arviser.com/library/findings/cookie-without-secure-httponly). Licence: MIT (`LICENSE`); third-party text inside the results is listed in `results/NOTICE.md`.

## What is here

| Path | What it is |
| --- | --- |
| `targets/nginx/vuln.conf` | nginx with TLS 1.0 and 1.1 on, no HSTS, the web root's `.git/` served, `Access-Control-Allow-Origin: *` on `/api/`, a session cookie without flags. |
| `targets/nginx/fixed.conf` | The same site with each finding fixed as the pages describe. |
| `targets/nginx/traps.conf` | Cases where config and wire disagree, and partial fixes: TLS 1.0 listed but refused (443), HSTS lost in one location (8443), SPA fallback (9443), plain-text catch-all (10443), TLS 1.1 still on (11443), two HSTS headers with `max-age=0` first (12443), `max-age=300` (13443), SPA with `.git/config` deleted but `HEAD` left (14443), dot-path rule bypassed by a `^~` alias (15443) and the same with the rule repeated (16443). |
| `targets/nginx/proxy.conf` | TLS proxy in front of plain-HTTP Express apps: session cookie without and with `trust proxy` (443, 8443), `proxy_cookie_flags` (9443), a CORS allowlist on top of an app that sends `*` (10443) and the same with `proxy_hide_header` (11443), `proxy_cookie_flags ... samesite=lax` rewriting `SameSite=None` (12443) and the line without `samesite` (13443). |
| `targets/apache/lab.conf` | Apache httpd 2.4: port 443 uses the page snippets (TLS, HSTS with `onsuccess unset` plus `always set`, `RedirectMatch 404 /\.git(/\|$)`, `Header edit Set-Cookie` for a proxied app). Port 8443 uses the variants the independent check flagged. |
| `targets/express/app.js` | Express 5 app. `VARIANT=vuln`, `fixed`, `partial`, `reflect`, `plain`, `sso`, `corsstar`, `helmet`, `session`. |
| `targets/hang/hang.js` | Accepts TCP connections and never answers, a stand-in for a hung terminator. |
| `targets/client/Dockerfile` | Second test client: Alpine with BusyBox `sh`, `sed`, `grep` and `timeout`, plus curl and openssl. |
| `tests/*.sh` | The five tests. Exit 0 pass, 1 fail, 2 not tested. |
| `scripts/run-lab.sh` | Starts everything on an internal Docker network, runs tests from both clients, runs the scanners, writes `results/<date>/run-N/`. Images pinned by digest. |
| `scripts/check-snippets.py` | Checks that every line of the nginx, Apache and Express snippets printed on the pages appears in the lab targets (upstream addresses excepted). Run as `python3 -I scripts/check-snippets.py <pages-dir>`; output kept in `run-8/check-snippets.txt`. A printed line that appears anywhere in the targets counts, including a negative-case server block; the vhost or port it belongs to is not checked. |
| `scripts/summarize.py` | Builds `summary.md` from the raw files of one run, including a GNU-versus-BusyBox exit-code comparison. Standard library only. |
| `results/2026-11-26/` | `EXPECTED.md` and `EXPECTED-run-4.md` (written before the runs), `environment.md` (runs 1 to 3) and `environment-run-4.md`, `EXPECTED-run-6.md` to `EXPECTED-run-8.md`, a smoke run and runs 1 to 8. Run 8 is the record the pages cite. Runs 4 and 5 were checked in round 2 of the independent check; runs 6 and 7 add the round-2 false-pass shapes and our own variants. |

## The tests

The HTTP tests need a POSIX shell, `curl` and `awk` (the `.git` test also `dd` and `cmp`); the TLS test needs `openssl` and `timeout`. Every test exits 2 if a tool it needs is missing. They avoid GNU-only options and were run with GNU tools (Debian) and with BusyBox (Alpine): in run 7 all test commands gave the same exit code on both. Header names are matched in any case and values trimmed, as browsers do.

| Test | Finding | Fails when | Not tested (exit 2) when |
| --- | --- | --- | --- |
| `tls-old-versions.sh host:port` | TLS 1.0/1.1 enabled | a TLS 1.0 or 1.1 handshake negotiates a cipher, also after a retry with every client cipher. "Refused" needs a protocol-version alert. | handshake failure with every cipher, no TCP connection, no answer in 10 s, the port does not speak TLS, the local openssl cannot offer the version, unclassified output |
| `hsts.sh url...` | HSTS missing | any URL lacks the header or sends it twice, the value has a comma or a repeated directive, or `max-age` is missing, empty, not a plain number or below `MIN_AGE` (default 31536000) | the URL is not `https://`, or gives no HTTP answer |
| `cors.sh url [trusted-origin]` | ZAP 10098 | an unlisted origin (`https://evil.example.test` or `null`) gets `*` or its own value back, or any response carries two `Access-Control-Allow-Origin` headers or a comma-separated value | no HTTP answer |
| `git-exposure.sh base-url` | nuclei `git-config` | any of `HEAD`, `config`, `index`, `logs/HEAD`, `packed-refs`, `description` under `/.git/` returns repository content and differs from a random `/.git/` path | any request gets no answer |
| `cookie-flags.sh url [names]` | cookie without Secure/HttpOnly | a cookie lacks `Secure`, or `HttpOnly` unless listed; a cookie in `SAMESITE_NONE` is not `SameSite=None`; no cookie is set at all | no HTTP answer |

## Result, run 8 (2026-11-26, nginx 1.30.8, Apache httpd 2.4.71)

Every result matched `EXPECTED-run-4.md` as amended by `EXPECTED-run-6.md` to `EXPECTED-run-8.md`. Summary in `results/2026-11-26/run-8/summary.md`. Runs 6 and 7 had the same results for every case they share with run 8. Run 8 adds a directive name that is not a valid token (`includeSubDomains preload` without `;`, fails) and seven runs with one required tool removed from PATH (`awk`, `cmp`, `dd`, `curl`, `timeout`), each of which exits 2 on both clients.

| Test | Fail (vulnerable, partial or false-pass shape) | Pass (fixed or valid variant) | Not tested |
| --- | --- | --- | --- |
| TLS | ngx-vuln, TLS 1.1 still on (11443), cipher mismatch (17443, found by the retry), apache 8443 | ngx-fixed, nginx trap 443, apache 443, Express | plain-HTTP port, hung port, unknown host |
| HSTS | ngx-vuln, app-vuln, `/app/` on 8443, two headers (12443, proxy 15443, apache 8443), `max-age=300`, duplicate `max-age`, comma-joined value, `max-age=...abc`, duplicate directive, no `max-age`, unbalanced quote, blank value | ngx-fixed (4 URLs incl. 404), helmet, helmet without includeSubDomains, apache 443, proxy 14443, quoted value with odd case and spaces, capitalised name with a tab | `http://` URL, hung port |
| CORS | ngx-vuln, app-vuln, app-reflect, proxy 10443, `"* "`, tab before `*`, capitalised name, comma list, echo of any origin incl. `null` | ngx-fixed, app-fixed, proxy 11443 | hung port |
| .git | ngx-vuln, half fix (14443), `^~` alias (15443 `/static`), block of HEAD and config only (25443), block of four files (26443), CRLF detached HEAD (35443), apache 8443 | ngx-fixed, SPA and catch-all, 15443 root, 16443 `/static`, `deny all` 403 (36443), apache 443 | hung port |
| Cookie | ngx-vuln, app-vuln, app-partial, proxy 443, proxy 12443, apache 8443, apache 9443 (one-line edit, HttpOnly missing), "secure" only in value and path | ngx-fixed, app-fixed, proxy 9443, 8443, 13443, apache 443 (both apps), capitalised header and odd spacing | hung port |

Scanners: testssl.sh saw TLS 1 and 1.1 on ngx-vuln, apache 8443 and the cipher-mismatch trap, TLS 1.1 only on 11443. nuclei `deprecated-tls` agreed on every host:port target except the cipher-mismatch trap, where it reported nothing; with a URL without a port it reported nothing, and its debug output shows `Could not make network request for (:443)`. nuclei `git-config` matched ngx-vuln and `/static` on 15443, and missed the half fix (14443) and the block of HEAD and config (25443). ZAP baseline reported 10098, 10035-1, 10010, 10011 and 10054-1 on both vulnerable targets and none on the fixed ones.

## Surprises (kept, not tuned away)

1. Smoke run: nginx targets did not start (mode 640 configs with `--cap-drop ALL`), and two tests reported "ok" against hosts that did not resolve.
2. Run 1: the SPA trap shared the web root with the fake repository, and `try_files` served the real file.
3. Run 1: nuclei `deprecated-tls` reported nothing for a URL without a port.
4. Independent check of runs 2 and 3: the first test versions passed a hung port and a plain-HTTP port (TLS), two HSTS headers with `max-age=0` first, and a half-deleted `.git/`, and the TLS test passed when `timeout` was missing. Four page snippets broke a site or left the finding open (Apache `Header always edit` for a proxied cookie, `proxy_cookie_flags ... samesite=lax`, a second CORS layer, Apache `always set` HSTS in front of an app). Run 4 reproduces each case.
5. Round 2 of the independent check (runs 4 and 5): four more false passes of a different shape (a cipher mismatch counted as a refusal, a duplicated or malformed `max-age`, a block of only the paths scanners request, `*` with a trailing space) and a one-line Apache cookie edit that skips cookies that already have `Secure`. Run 6 adds each, plus our own variants. A second self-attack after run 6 found that the `.git` test would miss a detached HEAD hash written with CRLF; fixed, and the case is in run 7.

## Run it here

1. Pull the images by the digests in `scripts/run-lab.sh` and build the BusyBox client: `docker build -t sflab-busybox-client:local targets/client`.
2. Into `$WORK/nuclei/` outside the repository: the nuclei 3.11.1 Linux binary (check the release checksum) and, from nuclei-templates commit `eb28249`, `git-config.yaml`, `deprecated-tls.yaml`, `http-missing-security-headers.yaml` in `tpl/`.
3. `npm install` in `targets/express` (inside `node:22-slim`; the lock file pins versions).
4. `chmod -R a+rX targets tests`, then `WORK=$WORK OUT=results/<date>/run-1 scripts/run-lab.sh` and `python3 -I scripts/summarize.py results/<date>/run-1`.

About 2.8 GB of images, most of it ZAP. A run takes about six minutes.

## Run the tests on your own site

Remove `-k` from the curl lines for a real site, so a bad certificate is not ignored. Run them only against systems you own or are allowed to test.

## Limits

One version each of nginx, Apache, OpenSSL and Express, synthetic targets, one day. Each test ran once per target per client in run 4. The configurations are deterministic, so repeats show the lab is stable, not that the result holds for other builds. No CDN, load balancer or platform (Cloudflare, AWS, Vercel, Netlify, IIS) was run; the pages cite their documentation for those sections. LibreSSL clients (the macOS default) were not tried.
