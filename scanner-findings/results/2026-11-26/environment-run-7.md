# Environment for runs 6 and 7 (2026-11-26)

Images, tools and isolation as in `environment-run-4.md` (same digests, pinned in `scripts/run-lab.sh`; BusyBox client rebuilt from `targets/client/Dockerfile`, image sha256:b82268de64b86806b792d3f0d0aa3a79b7084f6f93d22f3ebe3a3ef6aefe290c). Runner: Claude Opus 5.5 (agent). Reviewer: none yet.

## Lab files at run 7 (sha256)

- `tests/cookie-flags.sh` `879fc14bf3adad4450b3cb6cff7d3ff4708416c9b681fe383b7de63bdf6ac1fe`
- `tests/cors.sh` `deabbacc7cb433088d00a800c8be1945543c71b5eb5a6c6319e4c80fa2a305fc`
- `tests/git-exposure.sh` `a854da59619a40ccbbc496bd34ccf233ef65077f12a0f3098f0dbffeb9547016`
- `tests/hsts.sh` `41d08e8abd6808ad4ae6302791774bf95602932cc227b15dad501a27abaf7aa9`
- `tests/tls-old-versions.sh` `7094ad481fd43210a37d74e2ac1f8253d4310e682099f0a12d175e37fc39b605`
- `targets/nginx/fixed.conf` `0491a052c99fe0e8456b5227150c05b402513871a7be6407cc0b41427351c40e`
- `targets/nginx/proxy.conf` `706bcea4e712d9a58bc9d0177886504ebfa9d6fa544fe8074d86a80151ffaf7e`
- `targets/nginx/traps.conf` `f2d522345a9e518ff80ce0d534e9eb77f315b08ff1e72a3a6684bbd501d6ae48`
- `targets/nginx/vuln.conf` `f5f73d26ef1bb692ffd00152ebc79ecf0087bfd721ac307463122d8f745d9a00`
- `targets/apache/lab.conf` `877de673d07521d085a7d9eaa3e8ba1ce8f179c168cf17189ccf01a96f301e14`
- `targets/express/app.js` `dfdc45b9fecad3cc2bc41fb6dfde5b1ca53dece180c79a1efb7e251e3dc1a80b`
- `targets/hang/hang.js` `33ff9f463b4bd44e8db329ec9e82110276ba127917749f005c60e08e23a129e5`
- `targets/client/Dockerfile` `f844856a5061eb2be5d3baff60851987c4be5ef12e0e2c47c296bda3ca3e4c22`
- `scripts/run-lab.sh` `7fee69f1960ce029bad6b375ce4ef49d6175be3bcaa06dc1427523b0422fbc57`
- `scripts/summarize.py` `42c8296fd3084aa492eacab9539db04928e99c5d20bf9a5070f46d7be5616e57`
- `scripts/check-snippets.py` `213d8e3b6123b89f8efec3dfd87ce3ee0f83594accbb754f43de6f41214f9131`
