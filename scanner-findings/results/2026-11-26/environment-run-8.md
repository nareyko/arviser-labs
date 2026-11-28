# Environment for run 8 (2026-11-26)

Images, tools and isolation as in `environment-run-4.md` (same digests; BusyBox client rebuilt, image sha256:b82268de64b86806b792d3f0d0aa3a79b7084f6f93d22f3ebe3a3ef6aefe290c). Runner: Claude Opus 5.5 (agent). Reviewer: none yet.

## Lab files at run 8 (sha256)

- `tests/cookie-flags.sh` `10c0a919f3c42339e509f400ae546878a051d5f20953b11ab4667a9461c75943`
- `tests/cors.sh` `c8902f9735694f4c9c1229e2e18fec0e1a77ce0cd7b6c8536f3f0ec0222ee236`
- `tests/git-exposure.sh` `f209b67584280445de11f2894b6f5817b4b8180ad86d927a47369fe0a44641f3`
- `tests/hsts.sh` `3aa8a3bea962b96e560e3e9d429985451559013cb3664d26b558bd2c9f562d41`
- `tests/tls-old-versions.sh` `7094ad481fd43210a37d74e2ac1f8253d4310e682099f0a12d175e37fc39b605`
- `targets/nginx/fixed.conf` `0491a052c99fe0e8456b5227150c05b402513871a7be6407cc0b41427351c40e`
- `targets/nginx/proxy.conf` `706bcea4e712d9a58bc9d0177886504ebfa9d6fa544fe8074d86a80151ffaf7e`
- `targets/nginx/traps.conf` `1edd7d01ec02157f62ec91d55640ac34b83f1d0ebf1c3154a67bb68a329184b0`
- `targets/nginx/vuln.conf` `f5f73d26ef1bb692ffd00152ebc79ecf0087bfd721ac307463122d8f745d9a00`
- `targets/apache/lab.conf` `877de673d07521d085a7d9eaa3e8ba1ce8f179c168cf17189ccf01a96f301e14`
- `targets/express/app.js` `dfdc45b9fecad3cc2bc41fb6dfde5b1ca53dece180c79a1efb7e251e3dc1a80b`
- `targets/hang/hang.js` `33ff9f463b4bd44e8db329ec9e82110276ba127917749f005c60e08e23a129e5`
- `targets/client/Dockerfile` `f844856a5061eb2be5d3baff60851987c4be5ef12e0e2c47c296bda3ca3e4c22`
- `scripts/run-lab.sh` `b54b66c3c03d17d6bb3b5d6e077e6b4286bb2b3a01cc64c671cfe23d16733a70`
- `scripts/summarize.py` `42c8296fd3084aa492eacab9539db04928e99c5d20bf9a5070f46d7be5616e57`
- `scripts/check-snippets.py` `213d8e3b6123b89f8efec3dfd87ce3ee0f83594accbb754f43de6f41214f9131`

## Change after run 8

`targets/nginx/traps.conf` changed after run 8 in one comment line only (a reference to the review file was replaced with "the independent review"). The hash above, `1edd7d01ec02157f62ec91d55640ac34b83f1d0ebf1c3154a67bb68a329184b0`, is the file as run 8 used it; the current file is `19dc62e2d07dfd2ef65920b9c2f8bc50fd095b513d6172e92382451d9b65974e`. No server block changed, so no rerun.
