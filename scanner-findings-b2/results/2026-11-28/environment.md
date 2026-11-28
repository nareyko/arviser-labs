# Environment for runs 1 to 3 (2026-11-28)

Runner: Claude Opus 5.5 (agent). Reviewer: none yet. Host: Linux, Docker, one internal network (10.213.47.0/24), no published ports.

## Images (pinned by digest in scripts/run-lab.sh)

- `nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9` image sha256:77a4afeb99e02e0b067b4cb9c21e59eb8d9265d61289ab5a87510706ace581b5
- `httpd@sha256:eef26a140e2817b6d9fa9b9eba883eb79b5a40032ca988503c8f7e40f90d0959` image sha256:a894d888bc96fb372b66ddb88762b3741822de84c628e4722f59b2a98474fafc
- `node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee` image sha256:b774d993885c47eca14db241ba8cc7e5789235142f76e4a2a6a65ec350a1bac0
- `debian@sha256:734a72b3d6142a71993b4bc580ca01d8ca687f77a2c422d96a961d3376b179bc` image sha256:43f84a0b210f98845ef003912981774c95efe439eaa4b1cb62cf803fd46fc82a
- `ghcr.io/testssl/testssl.sh@sha256:c24449ff42391fede3aa4d6f24cb00bfdbd53784625750f03fc20c7fcbc63711` image sha256:622bd551f1c6cf4895ba70c8922dd96182712f5b6f0549b0ed3a47a072c2c94b
- `zaproxy/zap-stable@sha256:9624669db72f54d86c4b46a7064518bd9bf79d8c61a4c31befa9923489f328af` image sha256:52ea8d2e5e4d6334337cd9037b297e62b01b36e63e0274417693797420450f32
- `sfb2-busybox-client:local` image sha256:b82268de64b86806b792d3f0d0aa3a79b7084f6f93d22f3ebe3a3ef6aefe290c

Versions: see run-N/versions.txt (nginx 1.30.8, OpenSSL 3.5.9, Apache 2.4.71, Node.js v22.23.5, Express 5.3.0, helmet 8.3.0, BusyBox 1.37.0, nuclei 3.11.1). testssl.sh 3.2.5 and ZAP 2.17.0 by the digests above (same digests as the `scanner-findings` lab in this repository).

## nuclei

- binary from nuclei_3.11.1_linux_amd64.zip, zip sha256 ea63d4ae232808cd7c6bc00d0142428e231fab59dae01042246097d195835ab6 (matches the release checksums file), binary sha256 c49588140f357cbdddd5436dec11201953a4c5390faeec90777f9ee2cfd70251
- template `apache-detect.yaml` from nuclei-templates eb2824963c8aebdf147743042fedeee2b0416709, sha256 2b15aaf0e02234242b44a86684fa38aa7bb68cb01d88b41de5f78cc971a8cdd3
- template `expired-ssl.yaml` from nuclei-templates eb2824963c8aebdf147743042fedeee2b0416709, sha256 23e2fa79491ae665e809b9af4b6636f7b4c21ad7d05c5d54801ecd0c29a16088
- template `mismatched-ssl-certificate.yaml` from nuclei-templates eb2824963c8aebdf147743042fedeee2b0416709, sha256 8946b8e66ea6c2d5f13810f15c321e35a6a1e212cbd07daa8c3882a41f808fa9
- template `nginx-version.yaml` from nuclei-templates eb2824963c8aebdf147743042fedeee2b0416709, sha256 aa410fb8361f2109ac247b16419040cc2cce1e3d9c76f0a51593806e7c1b7cd7
- template `php-detect.yaml` from nuclei-templates eb2824963c8aebdf147743042fedeee2b0416709, sha256 f5d9f62b0afc9c160312d7d7d33ce1e3f5751c4d656b34b2db07d00e1b170e2e
- template `self-signed-ssl.yaml` from nuclei-templates eb2824963c8aebdf147743042fedeee2b0416709, sha256 bfdadaaa257aba1ba29c095d0d44237a44a2d5ceb4f58cf0993ec1a484af6fc1
- template `untrusted-root-certificate.yaml` from nuclei-templates eb2824963c8aebdf147743042fedeee2b0416709, sha256 d9d1c176cca2e23233d17fabd56b693630d0c35ad713891d599c2636f095275e

## Lab files at runs 1 to 3 (sha256)

- `tests/cert-trust.sh` `fff4c1cd85545a20ea76c922e2e42f7868c7545a5307796c0dbc221377db20b0`
- `tests/version-disclosure.sh` `e31fca482b826164bec92e597550f2068edb1d05e0a38efc6390cc7af9eee613`
- `scripts/make-certs.sh` `f4c356c71263c5480406d460be010a62f2cb27366d8e6fa857be201d64225ddf`
- `scripts/run-lab.sh` `b55eb6670883592e7621c027c0251f0f45142695c12a420b5f5dbd0080474339`
- `scripts/summarize.py` `20962c91db770d381581fc905253ca66266435af97603cdfab7521044b8e824d`
- `targets/nginx/cert.conf` `40f1bcd36c7e9dfed5514efbbb727fa3a39b99cf5402e5d1c4cbcac4aa630a95`
- `targets/nginx/version.conf` `88a3424ca51575949b088f18222bdb721c93a1c856ef426cdfffc2ec89d7e129`
- `targets/nginx/webroot/index.html` `1e492d8584bd30562686039fc7b38e7910102e3dedc090a287dc466ece8d39f1`
- `targets/apache/cert.conf` `4114da73a9b45f65f55bb42e18697db950b9b159f713c885611eb99c8c059359`
- `targets/apache/version-fixed.conf` `6a3c2477f6674bbb0552547d0fd883f78fba0e94e76a0ca6c7145a3b60c8fc01`
- `targets/apache/version-vuln.conf` `d021cb3924a8ffa7ab9eb53c892a671d5000b3f16fad0ad862db7643e089b0bb`
- `targets/express/app.js` `b3092c66fc5cffa6a9abc4ba614bd3f44fd59c095282b364b9f81f3a0a6358e5`
- `targets/express/package-lock.json` `2b8f2adba4d92a4f4c2e8032237b7bdefac3983790c07beb93bcda65c9441cd9`
- `targets/node/cert-app.js` `b43a50959a0b751548bae1d7e3a99bcea749f735d952028c8d06e860cbae8c59`
- `targets/hang/hang.js` `7808b991ab5dfee3652dbbc6aee9ca5c3c55f71a3b5cd901044f39659be2773f`
- `targets/client/Dockerfile` `4d254638297a7a02b7c010f082ff24d1d2bdb343c495cc8220bb591f5c28ae76`
