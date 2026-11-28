# Environment for run 4 (2026-11-26)

Host: Linux 7.0.0-43-generic, Docker 29.10.0. Runner: Claude Opus 5.5 (agent). Reviewer: none yet (runs 2 and 3 were checked in round 1 of an independent review, 3 rounds, 2026-11-26).

## Images, pinned by digest in `scripts/run-lab.sh`

- `nginx:1.30.8` nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9
- `httpd:2.4` httpd@sha256:eef26a140e2817b6d9fa9b9eba883eb79b5a40032ca988503c8f7e40f90d0959
- `node:22-slim` node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee
- `debian:bookworm-slim` debian@sha256:734a72b3d6142a71993b4bc580ca01d8ca687f77a2c422d96a961d3376b179bc
- `alpine:latest` alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
- `ghcr.io/testssl/testssl.sh` @sha256:c24449ff42391fede3aa4d6f24cb00bfdbd53784625750f03fc20c7fcbc63711 (3.2.5)
- `zaproxy/zap-stable` @sha256:9624669db72f54d86c4b46a7064518bd9bf79d8c61a4c31befa9923489f328af (ZAP 2.17.0; loaded add-ons in `run-4/zap-addonlist.txt`: pscanrules v77.0.0, ascanrules v84.0.0)
- `sflab-busybox-client:local`, built from `targets/client/Dockerfile` on alpine (digest above), image sha256:b82268de64b86806b792d3f0d0aa3a79b7084f6f93d22f3ebe3a3ef6aefe290c

## Tools

- nuclei v3.11.1, zip sha256 `ea63d4ae232808cd7c6bc00d0142428e231fab59dae01042246097d195835ab6`, templates at nuclei-templates `eb2824963c8aebdf147743042fedeee2b0416709`:
  - `git-config.yaml` sha256 `bd8bdfa0b5ed5bf4d3712edb793adfd0987d9282e51c6f7d673bf14b9e4dd524`
  - `deprecated-tls.yaml` sha256 `7d6a40c8e14364b4aa090fee8635ce5e073afe69b915eb74ebf473d0c5bc5034`
  - `http-missing-security-headers.yaml` sha256 `7f45803f73ac6810b9b302df6be2c472a82d9164a7807328614efa83e6eac275`
- Versions reported inside the containers: `run-4/versions.txt`.

## Lab files (sha256)

- `tests/cookie-flags.sh` `6e53eb02f3b43c44f6013413a4874a738a89e6aa1a6d26b8d231dc881d0c885a`
- `tests/cors.sh` `d1a2efc63dd19dbfed020337febccf50d1dbfac7677721f6c6dda500a0c41692`
- `tests/git-exposure.sh` `3e20a9acb00e5a11fff6104848d54b77e477115d665a2071e3ae64cc80bc726d`
- `tests/hsts.sh` `a66f4ee3474985b99c845e8913d6835e2b68c96180dc28bff2e9bf15925650d2`
- `tests/tls-old-versions.sh` `bb5232d4b9221c7ab50cde70d12ea353598383e69052c32ac4ee2ccd74787437`
- `targets/nginx/fixed.conf` `074b5fadc3264726daf973976ed5a6106723e31f8debe04174533e8a3039463d`
- `targets/nginx/proxy.conf` `dd041c4a5a68de1795f04d81c68bc69cc7f2fd830765da99c6e65b96c269223a`
- `targets/nginx/traps.conf` `225c5945ed971704263940d2ae42ccf7fd51c7ac67035e1f9951d5278e330550`
- `targets/nginx/vuln.conf` `f5f73d26ef1bb692ffd00152ebc79ecf0087bfd721ac307463122d8f745d9a00`
- `targets/apache/lab.conf` `7e09529137a9e6c239d0883151960cb701748266a406835d7c783fd117f8828c`
- `targets/express/app.js` `5b553b21bdc1f1583ff0d08cc9d378e29a76e476cd0603da7fd5cf69c2e90933`
- `targets/hang/hang.js` `33ff9f463b4bd44e8db329ec9e82110276ba127917749f005c60e08e23a129e5`
- `targets/client/Dockerfile` `f844856a5061eb2be5d3baff60851987c4be5ef12e0e2c47c296bda3ca3e4c22`
- `scripts/run-lab.sh` `2369db03eb44f40ce4fc75edd185a8d3364db15d459d059d8415451d0e58fefc`
- `scripts/summarize.py` `42c8296fd3084aa492eacab9539db04928e99c5d20bf9a5070f46d7be5616e57`

## Isolation

One Docker network created with `--internal`, no published ports. Targets run `--read-only`, `--cap-drop ALL` (nginx and Apache get back CHOWN, SETUID, SETGID, NET_BIND_SERVICE), `no-new-privileges`; Express and the hung-port target run as user `node`. Nothing privileged. Network was used only before the run (image pulls, BusyBox client build, nuclei and npm downloads in the first runs).

Wording of the reviewer line edited on 2026-11-26 after the run; the hashes above describe run 4 and are unchanged.
