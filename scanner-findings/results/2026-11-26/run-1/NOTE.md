# Run 1: two lab design faults, kept on record

1. **SPA trap served the fake repository.** `traps.conf` port 9443 used the same web root as `ngx-vuln`, which holds the fake `.git/`. `try_files $uri $uri/ /index.html` serves an existing file before it falls back, so `/.git/config` was served for real and both `git-exposure.sh` and nuclei `git-config` reported it correctly. This is a lab fault, not a false positive, and it shows that an SPA fallback does not hide a real repository. Run 2 gives port 9443 its own web root without `.git/`.
2. **nuclei `deprecated-tls` reported nothing against `https://ngx-vuln`** although testssl.sh and `tls-old-versions.sh` both saw TLS 1.0 and 1.1. A debug re-run showed `Could not make network request for (:443) ... no address found for host`: with a URL without a port, the template's `{{Host}}:{{Port}}` address came out as `:443`. With `ngx-vuln:443` or `https://ngx-vuln:443` it reported `tls_1.0` and `tls_1.1`. Run 2 passes `host:port` to the ssl template and keeps one URL-without-port run as evidence.

All other results in this folder match `../EXPECTED.md`. Pages use run 2.
