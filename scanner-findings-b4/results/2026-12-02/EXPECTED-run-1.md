# Expected results for record runs 1 to 3, written before run 1

Written 2026-12-02T08:55Z, after four smoke runs and before record run 1. The smoke runs found four lab faults and two facts about the images, all kept in `smoke-1` to `smoke-4`:

- smoke-1: the static OpenSSL 1.0.2 binary was copied into the clients with mode 0750, so under `--cap-drop ALL` the test could not run it. Every case answered COULD NOT TELL ("openssl-legacy not found"), which is the fail-closed answer. Fixed with `COPY --chmod=0755`.
- smoke-2: nginx 1.10.3 with its default `ssl_ciphers HIGH:!aNULL:!MD5` offered no 3DES, because Debian's `1.0.1t-1+deb8u6` carries the CVE-2016-2183 fix that moved 3DES from HIGH to MEDIUM. The "allows 3DES" nginx cases now use `HIGH:MEDIUM:!aNULL:!MD5`, a list from older guides.
- smoke-2: the 2.4.25 image's `httpd-foreground` ignores its arguments, so the lab config never loaded. httpd is now started directly.
- smoke-3: Apache 2.4.25 links Debian's OpenSSL `1.0.2k-1~bpo8+1`, whose changelog says "Mark RC4 and 3DES as weak which removes them from the SSL/TLS protocol"; no config could make it offer 3DES. The old Apache target is now 2.4.23 (OpenSSL `1.0.1t-1+deb8u5`).
- smoke-4: every row below matched; the "wrong version number" reason was reworded afterwards, since a TLS 1.0-only server answers a TLS 1.2 hello that way.

Env "legacy" means `OPENSSL=openssl-legacy OPENSSL_CONF=/dev/null` (the static OpenSSL 1.0.2 from the testssl.sh image). Every row applies to both clients (GNU and BusyBox). The test has no exit 0: 1 is FINDING, 2 is COULD NOT TELL.

| ID | Env | Args | Exit | Reason |
| --- | --- | --- | ---: | --- |
| O1 | legacy | `ngx-old:443` | 2 | nginx 1.10.3 defaults; HIGH has no 3DES in this OpenSSL build; handshake failure on all three versions |
| O2 | legacy | `ngx-old:8443` | 2 | `HIGH:MEDIUM:!aNULL:!MD5:!3DES`; handshake failure |
| O3 | legacy | `ngx-old:8444` | 1 | 3DES last with `ssl_prefer_server_ciphers on`: a client that offers only 3DES still gets it |
| O4 | legacy | `ngx-old:8445` | 1 | half fix: SNI `ngx-old` is unknown, so the default server (allows 3DES) answers |
| O5 | legacy | `ngx-old:8445 fixed.example.test` | 2 | the named server's list applies to that SNI name |
| O6 | legacy | `ngx-old:8445 -` | 1 | no SNI: the default server answers (what a scan by IP address sees) |
| O7 | legacy | `ngx-old:8446` | 2 | default server fixed |
| O8 | legacy | `ngx-old:8446 legacy.example.test` | 1 | the legacy name still allows 3DES |
| O9 | legacy | `ngx-old:8447` | 1 | TLS 1.0 only: 3DES with TLS 1.0; TLS 1.2 and 1.1 hellos get "wrong version number" |
| O10 | legacy | `ngx-old:8448` | 1 | `-3DES` then `DES-CBC3-SHA` added back |
| O11 | legacy | `ngx-old:8449` | 2 | `!3DES` then `DES-CBC3-SHA`: "!" removes it for good |
| O12 | legacy | `ngx-old:8450` | 1 | `!DES` leaves triple DES in |
| O13 | legacy | `ngx-old:8451` | 1 | `HIGH:MEDIUM:!aNULL:!MD5` |
| O14 | legacy | `ngx-old:80` | 2 | plain HTTP that redirects to HTTPS: not a TLS port |
| N1 | legacy | `ngx-new:443` | 2 | nginx 1.30.8 / OpenSSL 3.5.9 defaults: handshake failure at TLS 1.2, older versions refused |
| N2 | legacy | `ngx-new:8443` | 2 | asks for 3DES with `@SECLEVEL=0` and old versions: this OpenSSL has no 3DES |
| N3 | legacy | `ngx-new:8444` | 2 | TLS 1.3 only: every version the client offers is refused |
| A1 | legacy | `apache-old:443` | 1 | Apache 2.4.23 with no `SSLCipherSuite`: OpenSSL DEFAULT includes 3DES |
| A2 | legacy | `apache-old:8443` | 1 | the 2.4.23 sample line `HIGH:MEDIUM:!MD5:!RC4` |
| A3 | legacy | `apache-old:8444` | 2 | the current sample line `HIGH:MEDIUM:!MD5:!RC4:!3DES` |
| A4 | legacy | `apache-old:8445` | 2 | half fix: unknown SNI name gets the first (fixed) virtual host |
| A5 | legacy | `apache-old:8445 legacy.example.test` | 1 | the legacy virtual host still allows 3DES |
| A6 | legacy | `apache-old:8446` | 1 | first virtual host allows 3DES |
| A7 | legacy | `apache-old:8446 fixed.example.test` | 2 | the fixed virtual host's list applies to that SNI name |
| A8 | legacy | `apache-old:8447` | 1 | 3DES last with `SSLHonorCipherOrder on` |
| B1 | legacy | `apache-new:443` | 2 | Apache 2.4.71 / OpenSSL 3.5.9 defaults |
| B2 | legacy | `apache-new:8443` | 2 | the old sample line: no 3DES in this OpenSSL |
| B3 | legacy | `apache-new:8444` | 2 | asks for 3DES first with `@SECLEVEL=0`: no 3DES in this OpenSSL |
| X1 | legacy | `hang:443` | 2 | accepts and never answers: timeout on each version |
| X2 | legacy | `hang:2222` | 2 | SSH banner: not TLS |
| X3 | legacy | `hang:9444` | 2 | truncated ServerHello: answer could not be read |
| X4 | legacy | `nohost.invalid:443` | 2 | name does not resolve: no connection |
| X5 | legacy | `ngx-old:9999` | 2 | closed port: no connection |
| X6 | legacy | `https://ngx-old/` | 2 | a URL, not host:port |
| X7 | legacy | `ngx-old` | 2 | no port |
| X8 | legacy TIMEOUT_S=abc | `ngx-old:443` | 2 | bad time limit |
| X9 |  | `ngx-old:443` | 2 | the client's own openssl: OpenSSL 3.5.9 on GNU lists no 3DES; BusyBox has no `openssl` |
| X10 | OPENSSL=openssl-legacy | `ngx-old:443` | 2 | the static 1.0.2 binary without `OPENSSL_CONF=/dev/null` fails on the system config and lists nothing |
| T1 |  | `without openssl-legacy: sh ngx-old:443` | 2 | missing tool |
| T2 |  | `without timeout: sh ngx-old:443` | 2 | missing tool |
| T3 |  | `without grep: sh ngx-old:443` | 2 | missing tool |
| T4 |  | `without sed: sh ngx-old:443` | 2 | missing tool |
| T5 |  | `without head: sh ngx-old:443` | 2 | missing tool |
| T6 |  | `without tr: sh ngx-old:443` | 2 | missing tool |

Scanners (not part of the pass rule, recorded as they print):

- testssl.sh 3.2.5 `-W -s`: "Triple DES Ciphers / IDEA offered" and "SWEET32 ... VULNERABLE, uses 64 bit block ciphers" on every target the test answers FINDING for when testssl.sh sends the same SNI name; "not offered" and "not vulnerable (OK)" on the others. On the half-fixed ports, the answer follows the name testssl.sh was given.
- nmap 7.98 `ssl-enum-ciphers`: `TLS_*_WITH_3DES_EDE_CBC_SHA` rated C with the warning "64-bit block cipher 3DES vulnerable to SWEET32 attack" on the same targets; none on the others.
- Config checks in `versions.txt`: nginx 1.30.8 `nginx -t` with `ssl_ciphers DES-CBC3-SHA` alone fails with "no cipher match"; httpd 2.4.71 `httpd -t` with `SSLCipherSuite DES-CBC3-SHA` alone says "Syntax OK", and the same config fails at start with AH01898.
