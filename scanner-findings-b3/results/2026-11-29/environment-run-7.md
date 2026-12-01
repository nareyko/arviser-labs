# Environment for runs 7 to 9 (2026-11-29), the record runs

Runner: Claude Opus 5.5 (agent). Reviewer: none yet. Run times (UTC): run 7 07:01:17 to 07:07:43, run 8 to 07:14:14, run 9 to 07:20:40. Expected results: `EXPECTED-run-7.md` (07:01Z, before run 7).

Images: the same digests as in `environment.md`. nginx 1.30.8, httpd 2.4.71 and ZAP 2.17.0 were pulled again by digest at 06:53Z (they had been removed after run 3); the BusyBox client was rebuilt to the same image ID (sha256:6f0ed372c59d46746b26751dec1db5cedf620f3b4c791755128ad56a1274d412). nuclei binary and template unchanged.

History, not the record: `history-run-4-no-loop-message/` (run 4 against `EXPECTED-run-4.md`), `history-run-5-interrupted/`; runs 1 to 3 used the earlier pass/fail test.

Changes since runs 1 to 3: the test answers only FINDING (exit 1) or COULD NOT TELL (exit 2); curl `--noproxy '*'`; folded header lines joined; `tail` in the tool check; redirect chains resolved, loops answered COULD NOT TELL; new targets 8101, 8102 (nginx) and 8085 (raw server in `hang.js`); Apache host renamed `apache-xfo-hdr`; `summarize.py` checks the loop line and forbidden words.

## Lab files at runs 7 to 9 (sha256)

- `tests/frame-options.sh` `6ed1f62a26dc8d26a2dc5413c0b18900ca2249af63b622e86fcebb56c62b52ab`
- `scripts/run-lab.sh` `18bbe5ee2847b826ed5ac411942d96bd68a6a671e8732fc095d9a80c3ffb6e5b`
- `scripts/summarize.py` `9ccceb1ba86beff01ccd3d7fb4a0ba6fd527f96884c9ea2cb03c615acf437173`
- `targets/nginx/frame.conf` `727e9d90c4456cd6cc3843c1c079e6c9a08730dbfc6095c38fbfc5a6fafeadb3`
- `targets/apache/frame.conf` `8e8b88e5aca44726063591e5522007a7062343413a3938e10f638871a9632f37`
- `targets/apache/webroot/index.html` `26ce66c1c7624569e825eb1fd4499f21d33262f95419d0333fb3d387260ccf04`
- `targets/express/app.js` `066737bfa800192662077ea635990016cd84359753204002279614d86eef922e`
- `targets/express/package.json` `74fb9f6e4fbdb50c7c7fe3dc4a1ee3a5aba740539deba4e38cfabb231cb6e7fd`
- `targets/express/package-lock.json` `448c495c2b1441f2cc6d03576055579ad1e7c1870c70fe85d3cc20d89459b9af`
- `targets/hang/hang.js` `c5251a0a14bd48e269de3dba01e62f9f0cda20a9e3fd9dc999e5de4cd38a6185`
- `targets/client/Dockerfile` `ecfe5455f9902699decae7d41d53bdb437e14038312101c4f7257a7d5f54739b`
- `results/2026-11-29/EXPECTED-run-7.md` `fd7705d6adc681a7722baca653ca9b1eef66c6110868675bef49a962e4688ea1`

## Against the expectations

- Test: 51 cases as expected on both clients in each run; loop line present; no output line uses pass, safe, fixed or protected; six missing-tool cases exit 2 on both.
- ZAP: as in runs 1 to 3, except that 10020 on 8097 and on 8081 `/app/` varied between runs (see summary.md of each run).
- nuclei: same as runs 1 to 3 in all three runs (8098 no match).
