# Lab: scanner findings, batch 4: 3DES and SWEET32

Lab for one page of the knowledge-base family "Scanner findings, explained for the team that received them": weak TLS ciphers, 3DES and SWEET32 (Nessus 42873 "SSL Medium Strength Cipher Suites Supported (SWEET32)", Nessus 94437, testssl.sh `SWEET32` and `3DES_IDEA`, nmap `ssl-enum-ciphers`, CVE-2016-2183). nginx and Apache httpd targets that allow 3DES, that do not, and that are fixed half way; negative cases the test must answer COULD NOT TELL; one shell test; two scanners (testssl.sh, nmap).

Status: lab for an arviser.com knowledge-base page on scanner findings; the page will be linked here when it is published. Licence: MIT (`LICENSE`). Tool output inside `results/` keeps its own licence: testssl.sh output is program output (testssl.sh is GPLv2), nmap output is program output.

## Why two old images

The current official images, nginx 1.30.8 and httpd 2.4.71, link OpenSSL 3.5.9. Upstream OpenSSL has built 3DES suites only with the non-default `enable-weak-ssl-ciphers` option since 1.1.0 (some distributions set it, for example RHEL 8's OpenSSL 1.1.1), and these builds do not use it: `openssl ciphers 3DES` answers "no cipher match", and no server config can make them offer 3DES. To reproduce the finding, the lab also runs:

- nginx 1.10.3 (official image of 2017-03-27, Debian 8, OpenSSL `1.0.1t-1+deb8u6`);
- httpd 2.4.23 (official image of 2016-12-13, Debian 8, OpenSSL `1.0.1t-1+deb8u5`).

Both carry Debian's fix for CVE-2016-2183, which moved 3DES from HIGH to MEDIUM, so nginx's default `HIGH:!aNULL:!MD5` offers no 3DES there. httpd 2.4.25 was tried first: its Debian OpenSSL `1.0.2k-1~bpo8+1` was built with 3DES marked weak, and no config served 3DES (`results/2026-12-02/smoke-3`).

These images are old and carry known vulnerabilities. They run only on an internal Docker network with no outside access.

## What is here

| Path | What it is |
| --- | --- |
| `targets/nginx/old.conf` | nginx 1.10.3: defaults (443); `HIGH:MEDIUM:!aNULL:!MD5:!3DES` (8443); 3DES last with `ssl_prefer_server_ciphers on` (8444); half fixes by SNI name, default server open (8445) and named server open (8446); TLS 1.0 only (8447); `-3DES` then `DES-CBC3-SHA` (8448); `!3DES` then `DES-CBC3-SHA` (8449); `!DES` (8450); `HIGH:MEDIUM:!aNULL:!MD5` (8451); the 8443 line plus `!IDEA` (8452); nginx's documented default plus `!3DES`, the line printed on the page (8453); IPv6 only with 3DES allowed (9008); plain HTTP redirecting to HTTPS (80). |
| `targets/nginx/new.conf` | nginx 1.30.8: defaults (443); a list that asks for 3DES with old versions and `@SECLEVEL=0` (8443); TLS 1.3 only (8444). |
| `targets/nginx/only-3des.conf` | Config check only: `ssl_ciphers DES-CBC3-SHA;` on nginx 1.30.8 (`nginx -t`). |
| `targets/apache/old.conf` | httpd 2.4.23: no `SSLCipherSuite` (443); the 2.4.23 sample line `HIGH:MEDIUM:!MD5:!RC4` (8443); the current sample line with `!3DES` (8444); half fixes by SNI name (8445, 8446); 3DES last with `SSLHonorCipherOrder on` (8447); 3DES allowed with a client certificate required (8448); the current sample line plus `!IDEA` (8449). |
| `targets/apache/new.conf` | httpd 2.4.71: no `SSLCipherSuite` (443); the old sample line (8443); a list that asks for 3DES first with `@SECLEVEL=0` (8444); `-D only3des`: `SSLCipherSuite DES-CBC3-SHA` alone (config check and start, not served). |
| `targets/hang/hang.js` | A port that accepts and never answers (443), an SSH banner (2222), a truncated ServerHello (9444). |
| `targets/client-gnu/Dockerfile` | GNU client: the nginx 1.30.8 image (Debian 13, GNU tools, OpenSSL 3.5.9 as `openssl`) plus the static OpenSSL 1.0.2 build shipped in the testssl.sh 3.2.5 image, as `openssl-legacy`. |
| `targets/client/Dockerfile` | BusyBox client: Alpine with BusyBox tools plus the same `openssl-legacy`. |
| `tests/sweet32.sh` | The test. Exit 1 FINDING, 2 COULD NOT TELL; no exit 0. |
| `scripts/run-lab.sh` | Starts everything on an internal Docker network, records versions and config checks, runs the test from both clients, the missing-tool cases, informational probes and the scanners, writes `results/<date>/<run>/`. Images pinned by digest. |
| `scripts/summarize.py` | Builds `summary.md` for one run: each case against the expected file, GNU against BusyBox, a check for forbidden words in the test output, scanner results. Standard library only. |
| `results/2026-12-02/` | `EXPECTED-run-1.md` (written before run 1) and `EXPECTED-run-4.md` (written before run 4, after the first independent check) and `EXPECTED-run-7.md` (written before run 7, after the second), `environment.md`, record runs `run-7` to `run-9` (current test and targets), earlier record runs `run-1` to `run-6` (each with `summary.md`, `versions.txt`, `tests/`, `tests-busybox/`, `info/probes.txt`, `testssl/`, `nmap/`), and history: `smoke-1` to `smoke-4` (lab faults found before the record runs; see `EXPECTED-run-1.md`). |

## The test

`sweet32.sh host:port [sni|-]`, with `OPENSSL` naming an OpenSSL binary that can still offer 3DES. It offers only 3DES suites, once each with TLS 1.2, TLS 1.1 and TLS 1.0, and reads the answer. It answers only two things, under the owner's rule of 29 November 2026; there is no exit 0.

| Answer | When |
| --- | --- |
| FINDING (exit 1) | the server chose a 3DES suite: the `New, ... Cipher is` line and the `SSL-Session` block name the same 3DES suite (a server that then aborts, for example for a missing client certificate, is still reported) |
| COULD NOT TELL (exit 2) | everything else, with the reason for each version: the server refused the version or every 3DES suite; no complete answer within `TIMEOUT_S` (default 10); no TCP connection; not a TLS port (plain HTTP, SSH); a truncated or unreadable answer; a client that lists no 3DES suite (an upstream-default OpenSSL 1.1.0 or later, or a client config error); a missing tool; a URL or a missing port instead of `host:port`; `TIMEOUT_S` below 1 (GNU `timeout` treats 0 as no limit) |

It needs a POSIX shell, `$OPENSSL`, `timeout`, `grep`, `sed`, `head` and `tr`, and answers COULD NOT TELL if one is missing. The SNI name defaults to the host part unless it is an IP address; `-` sends none. Same answers with GNU tools (Debian) and BusyBox (Alpine).

Not tried by the test: SSL 3.0, the other address of a host name that has both IPv4 and IPv6 (the client connects to one; in runs 7 to 9 both clients took IPv6, see `tests*/dual-stack.txt`, while in the independent check's run the BusyBox client took IPv4), so test each address too, IPv6 in brackets (`sh tests/sweet32.sh '[2001:db8::1]:443' app.example.com`); other SNI names than the one given, other ports and IP addresses, and 64-bit ciphers other than 3DES (IDEA, RC2, single DES), which testssl.sh's SWEET32 check also counts.

## Run it here

1. Pull the images by the digests in `scripts/run-lab.sh` and build the clients: `docker build -t sfb4-gnu-client:local targets/client-gnu` and `docker build -t sfb4-busybox-client:local targets/client` (no network needed once the images are pulled).
2. `chmod -R a+rX targets tests scripts`, then `WORK=$WORK OUT=results/<date>/run-1 sh scripts/run-lab.sh` and `EXPECTED=EXPECTED-run-7.md python3 -I scripts/summarize.py results/<date>/run-1`.

The network uses the subnets 10.213.49.0/24 and fd42:91::/64; set `SUBNET` or `SUBNET6` if one is taken. `SCANNERS=0` skips testssl.sh and nmap. One run takes about five minutes, most of it testssl.sh.

## Run the test on your own host

Run it only against systems you own or are allowed to test. You need an OpenSSL that can still offer 3DES. One way: the binary inside the testssl.sh image, a Linux x86-64 binary (on macOS or ARM it does not run and the test answers COULD NOT TELL): `docker run --rm --entrypoint cat drwetter/testssl.sh@sha256:4d416222ad11e88e16c715e99ebb159a8f535e2f052dd722099e0a3955202e82 /home/testssl/bin/openssl.Linux.x86_64 > openssl-legacy && chmod +x openssl-legacy`, then `OPENSSL=./openssl-legacy OPENSSL_CONF=/dev/null sh tests/sweet32.sh app.example.com:443`. Without `OPENSSL_CONF=/dev/null` that binary may fail on an OpenSSL 3 system config and the test answers COULD NOT TELL.

## Limits

One build each of two old and two current servers, synthetic targets, one day. The configurations are deterministic, so three record runs show that the test and the scanners are stable here, not that results hold for other builds. Not run: Nessus (commercial), SSL Labs (needs a public host), IIS, load balancers, CDNs, real old clients (Windows XP, Java 6 or 7).
