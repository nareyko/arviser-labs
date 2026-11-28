# Expected results, written before the first run

Written 2026-11-26T14:58Z, before `scripts/run-lab.sh` was run for the first time. A result that differs is reported as a surprise, not tuned away.

| Test | ngx-vuln / app-vuln | ngx-fixed / app-fixed | Traps |
| --- | --- | --- | --- |
| tls-old-versions.sh | FAIL: TLS 1.0 and 1.1 accepted (ngx-vuln). app-vuln: ok, Node refuses below TLS 1.2 by default | ok | ngx-traps:443 (TLS 1.0 listed, default security level): expected ok, OpenSSL refuses. Unsure: depends on the OpenSSL build in the image |
| default-level client against ngx-vuln | client refuses TLS 1.0 itself, so a naive check reports "not enabled" | n/a | n/a |
| hsts.sh | FAIL on both URLs | ok on /, /api/data, /login and the 404 | ngx-traps:8443: ok on /, FAIL on /app/ |
| cors.sh | FAIL, "*" (both nginx and cors() defaults) | ok, unlisted origin gets none, trusted origin echoed | n/a |
| git-exposure.sh | FAIL, repository and credential URL | ok (404) | :9443 SPA and :10443 catch-all: ok, flagged as catch-all |
| cookie-flags.sh | FAIL, Secure and HttpOnly missing | ok | proxy:9443 (proxy_cookie_flags): ok. proxy:443 (session, no trust proxy): FAIL, no cookie set. proxy:8443 (trust proxy): ok |
| testssl.sh | TLS 1 and 1.1 offered on ngx-vuln | not offered | ngx-traps:443 not offered |
| nuclei | git-config and deprecated-tls on ngx-vuln; missing STS header | only other missing headers, no git-config, no deprecated-tls | no git-config on :9443 and :10443 (html filter, no [core]); STS missing on /app/ |
| ZAP baseline | 10098, 10035-1, 10010, 10011 (and others) | none of 10098, 10035, 10010, 10011 | not scanned |
