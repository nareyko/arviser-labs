# Environment for the 2026-11-26 runs

Host: Linux 7.0.0-43-generic, Docker 29.10.0. Runner: Claude Opus 5.5 (agent), 2026-11-26. Reviewer: none yet.

## Images (RepoDigests)

- `nginx:1.30.7` nginx@sha256:7fad6c0dff97965adbddf28027d934b111fc0221a554315dc274712f3fba24d3
- `node:22-slim` node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee
- `debian:bookworm-slim` debian@sha256:734a72b3d6142a71993b4bc580ca01d8ca687f77a2c422d96a961d3376b179bc
- `ghcr.io/testssl/testssl.sh:3.2` ghcr.io/testssl/testssl.sh@sha256:c24449ff42391fede3aa4d6f24cb00bfdbd53784625750f03fc20c7fcbc63711
- `zaproxy/zap-stable:latest` zaproxy/zap-stable@sha256:9624669db72f54d86c4b46a7064518bd9bf79d8c61a4c31befa9923489f328af

## Tools

- nuclei v3.11.1, `nuclei_3.11.1_linux_amd64.zip` sha256 `ea63d4ae232808cd7c6bc00d0142428e231fab59dae01042246097d195835ab6` (matches the release checksums file and the GitHub asset digest). MIT.
- nuclei-templates at commit `eb2824963c8aebdf147743042fedeee2b0416709` (2026-11-26T09:19:06Z), three files, MIT:
  - `git-config.yaml` sha256 `bd8bdfa0b5ed5bf4d3712edb793adfd0987d9282e51c6f7d673bf14b9e4dd524`
  - `deprecated-tls.yaml` sha256 `7d6a40c8e14364b4aa090fee8635ce5e073afe69b915eb74ebf473d0c5bc5034`
  - `http-missing-security-headers.yaml` sha256 `7f45803f73ac6810b9b302df6be2c472a82d9164a7807328614efa83e6eac275`
- testssl.sh 3.2.5 (image above). GPLv2.
- ZAP 2.17.0 (`/zap/zap-2.17.0.jar`), passive rules add-on `pscanrules-release-77` present. Apache 2.0.
- OpenSSL 3.5.7 (in nginx:1.30.7, Debian 13), used by nginx and by the test client.
- Node v22.23.5; express 5.3.0, cors 2.8.6, helmet 8.3.0, express-session 1.19.0 (`targets/express/package-lock.json` sha256 `c4c662d133fe258e5fa6a9f0ec7970b151ada64cceb39e263838445ef6630705`).

## Lab files (sha256)

- `tests/cookie-flags.sh` `5a6da11b9acea4d452f5a2660178dec837f3cd47f3c63948bcc0a1c884380de8`
- `tests/cors.sh` `7223089627497a28c17025e037df561653054262a948e3e6f3581b5e7247c7fb`
- `tests/git-exposure.sh` `d2c6416aff5005e8c153814f387f605892aa4223f04038a292137366b1b5a353`
- `tests/hsts.sh` `464b0173afeafc7b7bd9743459c54e9995d83ad3346363c80b97959b396e0609`
- `tests/tls-old-versions.sh` `ce9e7bd295cc42b6bd5984e33dc0b81bd91f0ed3c4fd74c6191c7cfdf58d08d4`
- `targets/nginx/fixed.conf` `074b5fadc3264726daf973976ed5a6106723e31f8debe04174533e8a3039463d`
- `targets/nginx/proxy.conf` `bf0887d8503a8b39ecf6b58276d21cbe14a05d6cb6a13805a52dfe01d141bfd6`
- `targets/nginx/traps.conf` `56322069b78672cf439aaf5ef73953a4d8ae61df00b8782d63326100aa8e5de6`
- `targets/nginx/vuln.conf` `f5f73d26ef1bb692ffd00152ebc79ecf0087bfd721ac307463122d8f745d9a00`
- `targets/express/app.js` `6d86e0d188403ab20d3febc9acb211d6e27e74ffc3ca58b2e46da2d6e73e5813`
- `scripts/run-lab.sh` `aeb16c9e4f1b6914e87f9112167e84f503a0eed259bec854837bb3891d8d29f6`
- `scripts/summarize.py` `3a19f00d6a8ff9848be7a2e57d315c6a03d1d139e8c5739fd5f7d7de8e3429b7`

## Isolation

All containers on one Docker network created with `--internal` (no route outside, no published ports). Targets run with `--read-only`, `--cap-drop ALL` (nginx gets back CHOWN, SETUID, SETGID, NET_BIND_SERVICE), `no-new-privileges`, Express as user `node`. No container is privileged. Network was used only before the runs, to pull images, download nuclei and three templates, and run `npm install`.
