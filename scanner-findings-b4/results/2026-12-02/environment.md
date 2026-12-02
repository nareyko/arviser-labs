# Environment for record runs 1 to 3 (2026-12-02)

Runner: Claude Opus 5.5 (agent). Reviewer: an independent agent, 2026-12-02 (round 1, `sweet32-3des-ciphers.check.md`). Host: Linux, Docker, internal network `sfb4` (10.213.49.0/24), no published ports, every container `--cap-drop ALL` and `no-new-privileges`, servers read-only with tmpfs for runtime folders. Expected results: `EXPECTED-run-1.md`, written 08:55Z before run 1. Run times (UTC): run 1 08:55:22 to 09:00:19, run 2 to 09:05:16, run 3 to 09:10:14. All three summaries: 44 test commands, 0 mismatches, 0 differences between clients; scanner tables identical in the three runs.

## Images (pinned by digest in `scripts/run-lab.sh`)

- `nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9` (image created 2026-11-24)
- `nginx@sha256:6202beb06ea61f44179e02ca965e8e13b961d12640101fca213efbfd145d7575` (image created 2017-03-27)
- `httpd@sha256:eef26a140e2817b6d9fa9b9eba883eb79b5a40032ca988503c8f7e40f90d0959` (image created 2026-11-24)
- `httpd@sha256:0b4197f3d56251e2861247b58a5a912ca92bb998795a8c3c93584182a6b7f373` (image created 2016-12-13)
- `node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee` (image created 2026-11-11)
- `drwetter/testssl.sh@sha256:4d416222ad11e88e16c715e99ebb159a8f535e2f052dd722099e0a3955202e82` (image created 2026-11-27)
- `instrumentisto/nmap@sha256:96f6ed194519b62421a1a1c57809e65a7f94d2aa1c8c25676f247e5e148c0827` (image created 2026-01-29)
- `alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf` (image created 2026-11-05)

Versions as recorded in each run's `versions.txt`: nginx 1.10.3 with OpenSSL 1.0.1t (Debian `1.0.1t-1+deb8u6`); nginx 1.30.8 built with OpenSSL 3.5.7, running 3.5.9; Apache 2.4.23 with Debian `libssl1.0.0 1.0.1t-1+deb8u5`; Apache 2.4.71 with OpenSSL 3.5.9; testssl.sh 3.2.5 with its bundled `OpenSSL 1.0.2-bad (1.0.2k-dev)`; Nmap 7.98 (compiled with openssl-3.5.5). Tried and not used: `httpd:2.4.25` (`httpd@sha256:8f58a3ef340038615498cead8b83fa3b31e4fe5c16961c6c3635e973ac9303ed`), whose OpenSSL has no 3DES (smoke-3).

## Lab files before record run 1 (sha256)

- `tests/sweet32.sh` `cff8bd30ce217f932d7470a9af26e2dac966e5fc3763e36452ffa8c7733854a6`
- `scripts/run-lab.sh` `a7f2c88d7479c1efbf7ac0ff6c155c65225529717deba2d632ee801982ffc15d`
- `scripts/summarize.py` `0dcb4c4619af2f90c99e82d897569d1ffd649948f57c0820e83939c26eba62d5`
- `targets/nginx/old.conf` `94b04e1d98ff749e2c7890f8207eb4847dfa7964feb6a760302b3d2bc45893f3`
- `targets/nginx/new.conf` `4525e2d488008f627fe842d01f364d83dd0904118d29caf4d14e05c564735f0e`
- `targets/nginx/only-3des.conf` `e75b374c2f491b07016591a87a98ecb1b2c5a138e5676c232ccbc80089fd74bb`
- `targets/apache/old.conf` `9031a8c1f08448febcb7d76df5e5d187a0f6f88e85339ed848f365fc601edb2c`
- `targets/apache/new.conf` `8be90788615f90e209c93b845690233c59d89fe48795b4003dd25e55ee4ec9a4`
- `targets/hang/hang.js` `5fd0b6a361d789487c286082ceca404ad377d680547c6359da880f94b0cd7f73`
- `targets/client/Dockerfile` `59db93e126e2e2df49a8813283e47d28366585203342f7f05c2ceb6421199c67`
- `targets/client-gnu/Dockerfile` `824a86a27b24bf8580bcc0201d8253db093ca1ee142cc7ac38bdbf138b6982ab`
- `results/2026-12-02/EXPECTED-run-1.md` `6af81afc8a69635a039aee909246a837f8e9a242d7e6b5b55b98def8a845a771`

## Local images

- sfb4-gnu-client:local sha256:2587542f33538f9071c5fb0efa6392dc8bf999873c8af6c1f651221b0b9a2858
- sfb4-busybox-client:local sha256:45794a93921dc81a04e5c46376928b6a84ba552dbedadc9f2156c051d3bc40db
- static openssl-legacy sha256 e2e993074c87e8df4ab8271185f9789b1dfb9f20d5dfe331824282af34902543

## Files changed after run 1 started

None. Current hashes:

- `tests/sweet32.sh` `cff8bd30ce217f932d7470a9af26e2dac966e5fc3763e36452ffa8c7733854a6`
- `scripts/run-lab.sh` `a7f2c88d7479c1efbf7ac0ff6c155c65225529717deba2d632ee801982ffc15d`
- `scripts/summarize.py` `0dcb4c4619af2f90c99e82d897569d1ffd649948f57c0820e83939c26eba62d5`

# Record runs 4 to 6 (2026-12-02), after the independent check

Runner: Claude Opus 5.5 (agent). Reviewer of runs 1 to 3: an independent agent, 2026-12-02 (`sweet32-3des-ciphers.check.md` in the page's research folder, round 1); Reviewer of runs 4 to 6: an independent agent, 2026-12-02 (round 2, `sweet32-3des-ciphers.check-2.md`). Expected results: `EXPECTED-run-4.md`, written before run 4. Run times (UTC): run 4 09:59:22 to 10:04:41, run 5 to 10:10:02, run 6 to 10:15:23. All three summaries: 48 test commands, 0 mismatches, 0 differences between clients; scanner tables identical in the three runs. Images: the same digests as above; client images unchanged.

Changes before run 4: the test's FINDING wording ("chose a 3DES cipher suite"), `TIMEOUT_S` below 1 refused, IPv6 in "Not tried", upstream wording in the client message; new targets ngx-old:8452, apache-old:8448 and 8449; a `TIMEOUT_S=0` case; a raw probe of apache-old:8448; the probe title for ngx-old:8444 corrected to "DES-CBC3-SHA before AES128-SHA" (the command was unchanged, so earlier `info/probes.txt` files carry the old title); a corrected comment for the old Apache in `run-lab.sh`.

## Lab files before record run 4 (sha256)

- `tests/sweet32.sh` `3a9cb878988a7587dd1869b332368fd1574bb7fbff0e550f3a8fc692d43f6a74`
- `scripts/run-lab.sh` `ef0c9ccf3e07fed123288379d1775d28408bdfbfbc42f0ed09fa55f94b622ee1`
- `scripts/summarize.py` `0dcb4c4619af2f90c99e82d897569d1ffd649948f57c0820e83939c26eba62d5`
- `targets/nginx/old.conf` `09510ea362dc472da7bf73fe887a90053eaf2644c05860a150b58813d1c3c2fa`
- `targets/apache/old.conf` `8c1daf40eb7decb1f5a0779bcd3e46bac8b6b2b36cf9cc82c98dc11cd6b450bc`
- `results/2026-12-02/EXPECTED-run-4.md` `e05dbb4b8e49af70ac548680e3f62f745c57a2232766df0bd1c299c140975759`

# Record runs 7 to 9 (2026-12-02), after the second independent check

Runner: Claude Opus 5.5 (agent). Reviewer of runs 7 to 9: an independent agent, 2026-12-02 (round 3, `sweet32-3des-ciphers.check-3.md`, three small fixes after it; round 4, `sweet32-3des-ciphers.check-4.md`, clean). Expected results: `EXPECTED-run-7.md`, written before run 7. Run times (UTC): run 7 10:34:58 to 10:40:27, run 8 to 10:45:55, run 9 to 10:51:26. All three summaries: 51 test commands, 0 mismatches, 0 differences between clients; scanner tables identical in the three runs. The recorded dual-stack case (`tests*/dual-stack.txt`, not compared) gave FINDING on both clients in all three runs. Images: the same digests as above; client images unchanged. The network now also has the IPv6 subnet fd42:91::/64 (still `--internal`), and ngx-old has fd42:91::10.

Changes before run 7: script header comment and "Not tried" line; new targets ngx-old:8453 (`HIGH:!aNULL:!MD5:!3DES`) and ngx-old:9008 (IPv6 only); cases O16, V1, V2 and the recorded dual-stack case.

## Lab files before record run 7 (sha256)

- `tests/sweet32.sh` `f272421cc0d0e40ee625c4263527223313177f1fddf84f9902d278af31805898`
- `scripts/run-lab.sh` `0804a28531867ac882807e38c639758aee8ef6de9f961160670f6cd18bef251f`
- `scripts/summarize.py` `0dcb4c4619af2f90c99e82d897569d1ffd649948f57c0820e83939c26eba62d5`
- `targets/nginx/old.conf` `6514069b38e5d6566e00a843fec49375db01606551956682dc2afcfd83767198`
- `targets/apache/old.conf` `8c1daf40eb7decb1f5a0779bcd3e46bac8b6b2b36cf9cc82c98dc11cd6b450bc`
- `results/2026-12-02/EXPECTED-run-7.md` `3a0d2c29618719d3e86c89bdc2d94c86582dcb480adf7cdac08e4844b3b1b4de`

## After run 9

- `targets/nginx/old.conf` `9d1974c530540de4989f2f6111e2244d83b00cb2e76fe6421975f0be8e46f5d3` (comment only, after run 9: the 8443 comment; no rerun)
