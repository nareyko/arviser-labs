# Environment for runs 1 to 3 (2026-11-29)

Runner: Claude Opus 5.5 (agent). Reviewer: none yet. Run times (UTC): smoke-1 06:15:59 to 06:16:57; run 1 06:18:41 to 06:25:05; run 2 to 06:31:28; run 3 to 06:37:49; ad-hoc nuclei check 06:38.

## Images (pinned by digest in scripts/run-lab.sh)

- `nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9` image sha256:77a4afeb99e02e0b067b4cb9c21e59eb8d9265d61289ab5a87510706ace581b5 (pulled for this lab)
- `httpd@sha256:eef26a140e2817b6d9fa9b9eba883eb79b5a40032ca988503c8f7e40f90d0959` image sha256:a894d888bc96fb372b66ddb88762b3741822de84c628e4722f59b2a98474fafc (pulled for this lab)
- `zaproxy/zap-stable@sha256:9624669db72f54d86c4b46a7064518bd9bf79d8c61a4c31befa9923489f328af` image sha256:52ea8d2e5e4d6334337cd9037b297e62b01b36e63e0274417693797420450f32 (pulled for this lab); `/zap/plugin` holds `pscanrules-release-70.zap` and `pscanrules-release-77.zap`; which one loaded is not in the logs
- `node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee` image sha256:b774d993885c47eca14db241ba8cc7e5789235142f76e4a2a6a65ec350a1bac0 (already present, not pulled)
- `debian@sha256:734a72b3d6142a71993b4bc580ca01d8ca687f77a2c422d96a961d3376b179bc` image sha256:43f84a0b210f98845ef003912981774c95efe439eaa4b1cb62cf803fd46fc82a (already present)
- `sfb3-busybox-client:local` image sha256:6f0ed372c59d46746b26751dec1db5cedf620f3b4c791755128ad56a1274d412, built from `targets/client/Dockerfile` on `alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf` (already present); apk `busybox-1.37.0-r31`, `curl-8.23.0-r0`

Versions: see run-N/versions.txt (nginx 1.30.8, OpenSSL 3.5.9, Apache 2.4.71, Node.js v22.23.5, Express 5.3.0, helmet 8.3.0, BusyBox 1.37.0, curl 8.23.0 and 8.14.1, mawk 1.3.4, GNU sed 4.9, GNU grep 3.11, nuclei 3.11.1). ZAP 2.17.0 by digest.

`targets/express/node_modules` was copied from the `scanner-findings-b2` lab in this repository (same express 5.3.0 and helmet 8.3.0, installed there with `npm install` from the same lock file versions), since the lab network has no outside access.

## nuclei

- binary sha256 c49588140f357cbdddd5436dec11201953a4c5390faeec90777f9ee2cfd70251 (same binary as the `scanner-findings-b2` lab in this repository, from nuclei_3.11.1_linux_amd64.zip with the release checksum)
- template `http-missing-security-headers.yaml` from nuclei-templates eb2824963c8aebdf147743042fedeee2b0416709, sha256 7f45803f73ac6810b9b302df6be2c472a82d9164a7807328614efa83e6eac275

## Lab files at runs 1 to 3 (sha256)

- `tests/frame-options.sh` `6b7dbbbde77217c942b275a9e4f2f9368945d62d939401e4bd0ea15c075df4db`
- `scripts/run-lab.sh` `8751b3adf1f527782e67a86f355076c576b0e0c2e6b0f293bab826a0ef4f527b`
- `scripts/summarize.py` `5f44ca576cb43c956863b601402f60c613de887a24ecb0347fcbd27a2a80da6a`
- `targets/nginx/frame.conf` `57d68154659a25856800ea7548bd4524fc1cd9f9155f79d5c9497b8d635c8169`
- `targets/apache/frame.conf` `a7a3dcd13532b58665d9371157c6b40a1961c5ea7709b1f2f835f2ae63dfb59f`
- `targets/apache/webroot/index.html` `26ce66c1c7624569e825eb1fd4499f21d33262f95419d0333fb3d387260ccf04`
- `targets/express/app.js` `066737bfa800192662077ea635990016cd84359753204002279614d86eef922e`
- `targets/express/package.json` `74fb9f6e4fbdb50c7c7fe3dc4a1ee3a5aba740539deba4e38cfabb231cb6e7fd`
- `targets/express/package-lock.json` `448c495c2b1441f2cc6d03576055579ad1e7c1870c70fe85d3cc20d89459b9af`
- `targets/hang/hang.js` `7808b991ab5dfee3652dbbc6aee9ca5c3c55f71a3b5cd901044f39659be2773f`
- `targets/client/Dockerfile` `ecfe5455f9902699decae7d41d53bdb437e14038312101c4f7257a7d5f54739b`
- `results/2026-11-29/EXPECTED.md` `69e8b2d600277d69b724d35d84c022bb927c6851890e7db2581ab1ef2af3bbf1`
- `results/2026-11-29/EXPECTED-additions.md` `351e356ed9839f20beb8ede916681b4b1ef44dbc4c062d7764297ce3f2c2ebee`

`scripts/adhoc-nuclei-8098.sh` was written after run 3 and ran once (`adhoc-nuclei-8098/`).

## Against the expectations

- Test: all 48 cases matched `EXPECTED.md` and `EXPECTED-additions.md` on both clients in runs 1 to 3; the five missing-tool cases gave exit 2 on both.
- ZAP: as expected except 8097, which was predicted as "redirect skipped": runs 1 and 3 filed 10020-1 under `/` and `/home/`, run 2 reported no 10020. 8094 gave nothing, as predicted. 10055 fired on more targets than predicted ("not predicted" in `EXPECTED.md`).
- nuclei: as expected except 8098 (predicted: match after the redirect; got: no match, the redirect to another scheme and port was not followed, see `adhoc-nuclei-8098/`). 8097 followed the relative redirect and matched (predicted "unknown").
