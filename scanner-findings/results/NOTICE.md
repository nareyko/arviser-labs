# Third-party content in these results

The lab code in this repository is MIT (see `../LICENSE`). The result files also contain text produced by third-party tools, which keeps its own licence:

| Files | Content | Source and licence |
| --- | --- | --- |
| `*/zap/*.json`, `*/zap/*.log`, `*/zap-addonlist.txt` | Alert names, descriptions, solutions and references written by the ZAP project, copied into each report by ZAP | ZAP (zaproxy, zap-extensions), Apache License 2.0, full text in `LICENSES/Apache-2.0.txt` |
| `*/nuclei/*.jsonl`, `*/nuclei/*.stderr` | Template metadata (names, descriptions, references, classification) from nuclei-templates; nuclei's own log lines | nuclei-templates and nuclei, MIT License, Copyright (c) 2025 ProjectDiscovery, Inc.; the copyright and permission notice is in `LICENSES/ProjectDiscovery-MIT.txt` (identical text in both repositories, nuclei at v3.11.1 and nuclei-templates at eb28249) |
| `*/testssl/*` | Program output of testssl.sh 3.2.5 (no testssl.sh code is included) | testssl.sh, GPLv2 (program only) |
| `*/tests*/*.txt`, `summary.md`, `EXPECTED*.md`, `NOTE.md`, `environment*.md` | Our own test output and notes | MIT, like the lab code |

Nothing here is a copy of Tenable or PortSwigger text. Their plugin and issue IDs are cited on the pages only.

## Licence texts

`LICENSES/Apache-2.0.txt` was downloaded from https://www.apache.org/licenses/LICENSE-2.0.txt on 2026-11-26 (sha256 `cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30`); the LICENSE file of zap-extensions at the commit the pages cite is the same licence (it differs only in the bracket style of the appendix template and a leading blank line). `LICENSES/ProjectDiscovery-MIT.txt` is the LICENSE.md of nuclei v3.11.1 (sha256 `5fa6644d2dd1987a79c06f4af210d2cf8cfc4ee799999029d0f9980c9cf95a2c`), byte-identical to the nuclei-templates LICENSE.md at eb28249.
