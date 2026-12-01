# Environment for runs 13 to 15 (2026-11-29), the record runs

Runner: Claude Opus 5.5 (agent). Reviewer: none yet. Run times (UTC): run 13 08:02:49 to 08:09:17, run 14 to 08:15:44, run 15 to 08:22:16. Expected results: `EXPECTED-run-13.md` (08:02Z, before run 13).

Images: the same digests as in `environment.md`, pulled again by digest at about 08:02Z; the BusyBox client rebuilt to the same image ID (sha256:6f0ed372c59d46746b26751dec1db5cedf620f3b4c791755128ad56a1274d412). nuclei binary and template unchanged.

Changes since runs 10 to 12 (now history-run-10 to history-run-12): only `*`, a host of `*`, and http:, https:, ws:, wss: (bare or with a host of `*`) count as allowing any site; COOKIE without "=" refused; self-redirect answered directly; empty X-Frame-Options printed as "[] (empty)"; targets 8108 to 8110; one COOKIE case.

## Lab files at runs 13 to 15 (sha256)

- `tests/frame-options.sh` `9b682118255c5acb1750f27f4b603218d83202922fdb2525c4e3ee7dbc0e11a0`
- `scripts/run-lab.sh` `243c914b3a6a3fa4e5f0200f2f57d94d1f1b6beefd0b437740b300ff256dffb0`
- `scripts/summarize.py` `ec68997397d67b5cd7fd890858ada9bb2f1d02767766f9194f3eba7dbcbb5f82`
- `targets/nginx/frame.conf` `7ff4c1ac1ff4d79de9c6bf8198f245628a3219896e4f772bbe95cf546e70d854`
- `targets/apache/frame.conf` `6ccb1a71b6ae230a8a7b3000b2c5f922364ac7753c1d04dae6394a115fa68823`
- `targets/apache/webroot/index.html` `26ce66c1c7624569e825eb1fd4499f21d33262f95419d0333fb3d387260ccf04`
- `targets/express/app.js` `066737bfa800192662077ea635990016cd84359753204002279614d86eef922e`
- `targets/express/package.json` `74fb9f6e4fbdb50c7c7fe3dc4a1ee3a5aba740539deba4e38cfabb231cb6e7fd`
- `targets/express/package-lock.json` `448c495c2b1441f2cc6d03576055579ad1e7c1870c70fe85d3cc20d89459b9af`
- `targets/hang/hang.js` `99a8bd8d238ac9a68b3168109c52f9a0d84e2743ec9348dea20fdd6c40032055`
- `targets/client/Dockerfile` `ecfe5455f9902699decae7d41d53bdb437e14038312101c4f7257a7d5f54739b`
- `results/2026-11-29/EXPECTED-run-13.md` `91d6375156ee12af390185c7901ef8a46f9bf04128d0c80e1deda145b5400b7d`

## Against the expectations

- Test: 61 cases as expected on both clients in each run; message checks clean; six missing-tool cases exit 2 on both.
- ZAP 10020 targets and URLs per run: 8081 `/app/` 10020-1 in run 13 only; 8097 10020-1 under `/` and `/home/` in runs 13 and 15, none in run 14; app-xfo-vuln `/` 10020-1 in runs 13 and 14, `/app/` in all three; ngx-xfo:8088 `/app/` 10020-1 in runs 13 and 15. All other 10020 rows (80, 8084, 8085, 8086, 8088 `/`, 8099, Apache `/app/`) and the 10055-13 frame-ancestors rows (8083, 8090 and others) in all three runs.
- nuclei: same in all three runs (8098 no match).
