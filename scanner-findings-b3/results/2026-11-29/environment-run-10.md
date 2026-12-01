# Environment for runs 10 to 12 (2026-11-29), history since runs 13 to 15

Runner: Claude Opus 5.5 (agent). Reviewer: none yet. Run times (UTC): run 10 07:33:54 to 07:40:33, run 11 to 07:47:14, run 12 to 07:53:44. Expected results: `EXPECTED-run-10.md` (07:33Z, before run 10).

Images: the same digests as in `environment.md`, pulled again by digest at about 07:33Z (removed after runs 7 to 9); the BusyBox client rebuilt to the same image ID (sha256:6f0ed372c59d46746b26751dec1db5cedf620f3b4c791755128ad56a1274d412). nuclei binary and template unchanged.

Changes since runs 7 to 9: X-Frame-Options values lower-cased and de-duplicated before judging; no-finding string for frame-ancestors; host-wildcard note; query-only redirects; lab targets 8104 to 8107 and hang:8086; an http-level add_header in the nginx config; wider helmet and inheritance probes; summarize.py checks the host-wildcard note and the old string.

## Lab files at runs 10 to 12 (sha256)

- `tests/frame-options.sh` `bb63d9ae81529fa311431df273a12de44608a5536555cdad0da1c531a374324c`
- `scripts/run-lab.sh` `330e46c2431e9e2c853ad166c8c800ea731866ee8285016e2bcab7bb1a908c9a`
- `scripts/summarize.py` `4fceabd82293ba2911f8bf70e4cd95c8326ee28f04c62e04998d1bfe9832eb53`
- `targets/nginx/frame.conf` `6308b70c89a26f8cd79a1428e60897e7cd5c2939f490751914d5a5f696652848`
- `targets/apache/frame.conf` `6ccb1a71b6ae230a8a7b3000b2c5f922364ac7753c1d04dae6394a115fa68823`
- `targets/apache/webroot/index.html` `26ce66c1c7624569e825eb1fd4499f21d33262f95419d0333fb3d387260ccf04`
- `targets/express/app.js` `066737bfa800192662077ea635990016cd84359753204002279614d86eef922e`
- `targets/express/package.json` `74fb9f6e4fbdb50c7c7fe3dc4a1ee3a5aba740539deba4e38cfabb231cb6e7fd`
- `targets/express/package-lock.json` `448c495c2b1441f2cc6d03576055579ad1e7c1870c70fe85d3cc20d89459b9af`
- `targets/hang/hang.js` `99a8bd8d238ac9a68b3168109c52f9a0d84e2743ec9348dea20fdd6c40032055`
- `targets/client/Dockerfile` `ecfe5455f9902699decae7d41d53bdb437e14038312101c4f7257a7d5f54739b`
- `results/2026-11-29/EXPECTED-run-10.md` `0e6572270f5f40566afe6b16f37e9eea1080a74ba960e29af58f32f50317f647`

## Against the expectations

- Test: 57 cases as expected on both clients in each run; message checks clean; six missing-tool cases exit 2 on both.
- Probes: as expected (Strict-Transport-Security on 80, 8082 and 8082/app/, not on 8080; helmet sends the README defaults).
- ZAP: 10020 alerts on the same targets in all three runs, but the URLs per alert differed: `app-xfo-vuln:3000/app/` and `ngx-xfo:8084/app/` (10020-1) in runs 11 and 12 only; `ngx-xfo:8086/app/` (10020-2) in runs 10 and 11 only. 8081 `/app/` and 8097 `/` and `/home/` appeared in all three. (Corrected after a third independent check; this line first said the alerts were the same.)
- nuclei: as in earlier runs (8098 no match).
