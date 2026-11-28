# Run 5: repeat of run 4 after portability edits to the tests

Changes to `tests/*.sh` between run 4 and run 5: `head -1`/`tail -1` became `head -n 1`/`tail -n 1`, and the TLS test no longer uses `grep -o` or the GNU-only BRE alternation `\|` to name the refusal alert. Same targets, images and expected results as run 4 (`../EXPECTED-run-4.md`).

Result: all 52 test commands gave the same exit codes as run 4 on both clients (GNU and BusyBox); testssl, nuclei (same number of results per target, same `:443` debug line) and ZAP gave the same findings. Pages cite run 4; run 5 is the record for the current test files.

Test file hashes for run 5:

- `tests/cookie-flags.sh` `515afba4f7bf9e26fc2f725ec56129ba764f792a2709670265cd8e8136328d32`
- `tests/cors.sh` `fbfbcab9f21d92458efc3dde8db3351d144194d31eb742e246372f5875c73c01`
- `tests/git-exposure.sh` `4534b9a42527ae9b6f16813e19618a263e535bb27b2b0c6c74467e84b8ec6f4f`
- `tests/hsts.sh` `7a22b6c433a2b0d52e68b2cb8b741a8a77eaeebd242e1967dad4be0ae78fe71a`
- `tests/tls-old-versions.sh` `d18d233b3a2fc0291fd8385668b67bc7ae8e9363faf213ea657613e3c7cf5c41`
