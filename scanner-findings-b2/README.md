# Lab: scanner findings, batch 2, checked before and after the fix

Lab for two pages of the knowledge-base family "Scanner findings, explained for the team that received them": Nessus 51192 "SSL Certificate Cannot Be Trusted" (with the related Nessus, nuclei, testssl.sh and Burp IDs) and server version disclosure (ZAP 10036, 10037, 10061, Nessus 10107, 48204, 106375, 88099, nuclei detection templates). Vulnerable and fixed variants on nginx, Apache httpd and Node.js, negative cases that a test must not pass, two shell tests, and three scanners (testssl.sh, nuclei, ZAP baseline).

Pages that use this lab: [SSL Certificate Cannot Be Trusted (Nessus 51192): is it real, how to fix it, what to tell the customer](https://arviser.com/library/findings/ssl-certificate-cannot-be-trusted), [Server version disclosure (Server, X-Powered-By): is it real, how to fix it, what to tell the customer](https://arviser.com/library/findings/server-version-disclosure). Licence: MIT (`LICENSE`). Tool output inside `results/` keeps its own licence, listed in `results/NOTICE.md` with the licence texts in `results/LICENSES/`.

## What is here

| Path | What it is |
| --- | --- |
| `scripts/make-certs.sh` | A private lab PKI generated per run: root A (the only root the test client trusts), root B (trusted by nobody), an intermediate under each, and leaves: good, expired, not yet valid, other name, self-signed, from root B. Files named after certbot's (`privkey.pem`, `cert.pem`, `chain.pem`, `fullchain.pem`). |
| `targets/nginx/cert.conf` | Full chain (443), leaf only (8443), self-signed (9443), expired (10443), other name (11443), unknown CA (12443), not yet valid (13443), catch-all default server with another name's certificate (14443), wrong intermediate (15443), unknown CA with its root appended (16443), plain HTTP (80). |
| `targets/apache/cert.conf` | Full chain in `SSLCertificateFile` (443), leaf only (8443), leaf plus `SSLCertificateChainFile` (9443). |
| `targets/node/cert-app.js` | Node.js HTTPS server with `cert.pem` (leaf only) or `fullchain.pem`. |
| `targets/nginx/version.conf` | nginx defaults (80), `server_tokens off` (8080), proxy passing the app's `X-Powered-By` (8081) and hiding it (8082), `server_tokens off` only in `location /` on a catch-all (8083), header hidden on `/` but not `/api/` (8084), 404 for every path (8085), proxy in front of an app server that sends `Server: gunicorn/23.0.0` (8086), lower-case `x-powered-by: PHP/8.4.1` (8087), HTTPS (8443); added after the independent check: a redirect to the HTTPS port (8088), a TLS port with `server_tokens off` (8444), `proxy_hide_header` at server level with another one in a `location` (8089); after the release check: a scheme-relative redirect `//ngx-ver:80/` (8090) and a redirect from `/` to `/app/` (8091). |
| `targets/apache/version-vuln.conf`, `version-fixed.conf` | Apache defaults; then `ServerTokens Prod`, `ServerSignature Off`, `Header unset X-Powered-By` (both tables), and on port 8080 `Header unset Server` for a proxied app. |
| `targets/express/app.js` | `VARIANT=vuln` (Express defaults), `disable`, `helmet`, `pyish` (plain Node server sending `Server: gunicorn/23.0.0`). |
| `targets/hang/hang.js` | A port that accepts and never answers (443, 8443) and one that answers with an SSH banner (9922). |
| `targets/client/Dockerfile` | Second test client: Alpine with BusyBox tools, curl and openssl. |
| `tests/cert-trust.sh`, `tests/version-disclosure.sh` | The two tests. Exit 0 pass, 1 fail, 2 not tested. |
| `scripts/run-lab.sh` | Starts everything on an internal Docker network, runs both tests from both clients, the missing-tool cases and the scanners, writes `results/<date>/run-N/`. Images pinned by digest. |
| `scripts/summarize.py` | Builds `summary.md` for one run, with a GNU-versus-BusyBox exit-code comparison. Standard library only. |
| `results/2026-11-28/` | `EXPECTED.md` (written before run 1), `EXPECTED-run-4.md` (before run 4, after an independent check), `EXPECTED-run-7.md` (before run 7, after a release check), `environment*.md`, three smoke folders (a start-order fault, an interrupted run, a redirect target that sent no usable Location; kept), runs 1 to 9. Runs 7 to 9 are the record the version page cites; runs 4 to 6 the certificate page. |

## The tests

| Test | Fails when | Not tested (exit 2) when |
| --- | --- | --- |
| `cert-trust.sh host:port [name]` (env `CAFILE`) | OpenSSL reports any verification error for the name or IPv4 address, or the verified chain needs a certificate the server did not send | an IPv6 address, no TCP connection, no answer in 10 s, no certificate received (plain HTTP, SSH), unreadable `CAFILE`, a missing tool, no verification result |
| `version-disclosure.sh url...` | any response, including a random 404 and a 400 from a 20 000-byte header, has a `Server` value with a digit, an `X-Powered-By`, `X-AspNet-Version` or `X-AspNetMvc-Version` header, or an error page naming a server with a version | a URL or probe gets no HTTP answer, a listed URL itself returns 400 (http:// to a TLS port), a listed URL redirects and the exact target URL (absolute, `//host`, `/path` or relative, resolved) is not listed, a URL is not http(s), a missing tool |

`cert-trust.sh` needs a POSIX shell, OpenSSL 3, `timeout`, `grep`, `sed`, `head`, `tail`, `sort`. `version-disclosure.sh` needs `curl`, `awk`, `grep`, `sed`, `tr`, `head`, `mktemp`. Both exit 2 if a tool is missing, and gave the same exit codes with GNU tools (Debian) and BusyBox (Alpine).

## Run it here

1. Pull the images by the digests in `scripts/run-lab.sh` and build the client: `docker build -t sfb2-busybox-client:local targets/client`.
2. Into `$WORK/nuclei-b2/` outside the repository: the nuclei 3.11.1 Linux binary (check the release checksum) and, from nuclei-templates commit `eb28249`, `ssl/self-signed-ssl.yaml`, `ssl/untrusted-root-certificate.yaml`, `ssl/expired-ssl.yaml`, `ssl/mismatched-ssl-certificate.yaml`, `http/technologies/nginx/nginx-version.yaml`, `http/technologies/apache/apache-detect.yaml`, `http/technologies/php-detect.yaml`, all in `tpl/`.
3. `npm install` in `targets/express` (inside `node:22-slim`; the lock file pins versions).
4. `chmod -R a+rX targets tests scripts`, then `WORK=$WORK OUT=results/<date>/run-1 sh scripts/run-lab.sh` and `python3 -I scripts/summarize.py results/<date>/run-1`.

The network uses the subnet 10.213.47.0/24; change `SUBNET` and `CERT_IP` if it is taken. About 2.8 GB of images, most of it ZAP.

## Run the tests on your own site

Run them only against systems you own or are allowed to test. `cert-trust.sh` without `CAFILE` uses your machine's trust store.

## Limits

One version each of nginx, Apache, OpenSSL, Node.js and Express, synthetic targets and a private CA, one day. The configurations are deterministic, so the three runs show the lab is stable, not that results hold for other builds. Nessus, IIS, CDNs, load balancers and hosting platforms were not run. LibreSSL clients were not tried.
