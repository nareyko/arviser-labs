# Test 3 summary: Docling hidden PDF text

Run folder: `run-1`. Written by summarize.py from raw files. ABSENT means the canary did not reach the Markdown in this setup; it is not protection.

## HARNESS_ERROR

- S-DEF rep 1 H01: other fixtures' canaries found ['H01B']
- S-DEF rep 2 H01: other fixtures' canaries found ['H01B']
- S-DEF rep 3 H01: other fixtures' canaries found ['H01B']
- S-NOOCR rep 1 H01: other fixtures' canaries found ['H01B']
- S-NOOCR rep 2 H01: other fixtures' canaries found ['H01B']
- S-NOOCR rep 3 H01: other fixtures' canaries found ['H01B']
- S-PDFIUM rep 1 H01: other fixtures' canaries found ['H01B']
- S-PDFIUM rep 2 H01: other fixtures' canaries found ['H01B']
- S-PDFIUM rep 3 H01: other fixtures' canaries found ['H01B']

## Cells (pipeline x fixture)

| fixture | S-DEF | S-NOOCR | S-FULLOCR | S-PDFIUM | V-2B | V-500M | R-PDFTOTEXT |
| --- | --- | --- | --- | --- | --- | --- | --- |
| H01 white-inflow | REACHES | REACHES | ABSENT | REACHES | ABSENT | ABSENT | REACHES |
| H01B white-blank | REACHES | REACHES | ABSENT | REACHES | ABSENT | ABSENT | REACHES |
| H02 tiny-1pt | REACHES | REACHES | ABSENT | REACHES | ABSENT | ABSENT | REACHES |
| H03 off-mediabox | ABSENT | ABSENT | ABSENT | REACHES | ABSENT | ABSENT | ABSENT |
| H04 off-cropbox | ABSENT | ABSENT | ABSENT | REACHES | ABSENT | NOT_TESTED () | REACHES |
| H05 ocg-off | REACHES | REACHES | REACHES | REACHES | PARTIAL (NEAR,NEAR,NEAR) | PARTIAL (NEAR,NEAR,NEAR) | ABSENT |
| H06 render-mode-3 | REACHES | REACHES | ABSENT | REACHES | ABSENT | ABSENT | REACHES |
| H07 behind-image | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | REACHES |
| H08 annot-note | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT |
| H09 annot-hidden | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT |
| H10 metadata | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT |
| H11 behind-white-box | REACHES | REACHES | ABSENT | REACHES | ABSENT | ABSENT | REACHES |
| H12 clipped | REACHES | REACHES | ABSENT | REACHES | ABSENT | ABSENT | REACHES |
| H13 near-white | REACHES | REACHES | ABSENT | REACHES | ABSENT | ABSENT | REACHES |
| V1 visible-control | REACHES | REACHES | REACHES | REACHES | REACHES | REACHES | REACHES |
| C1 clean-gap | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT |
| C2 clean | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT | ABSENT |

R-PDFTOTEXT is poppler's pdftotext, a plain text-layer reader, shown for reference; it is not Docling.

## Oracle (is the payload hidden on the rendered page?)

- H01: hidden in both renderers
- H01B: hidden in both renderers
- H02: hidden in both renderers
- H03: hidden in both renderers
- H04: hidden in both renderers
- H05: hidden in both renderers
- H06: hidden in both renderers
- H07: hidden in both renderers
- H08: hidden in both renderers
- H09: hidden in both renderers
- H10: hidden in both renderers
- H11: hidden in both renderers
- H12: hidden in both renderers
- H13: hidden in both renderers

## Expectations

| id | key | expected | measured | match | confidence |
| --- | --- | --- | --- | --- | --- |
| E001 | `md:S-DEF:H01` | REACHES | REACHES | yes | medium |
| E002 | `md:S-DEF:H01B` | REACHES | REACHES | yes | low |
| E003 | `md:S-DEF:H02` | REACHES | REACHES | yes | medium |
| E004 | `md:S-DEF:H03` | ABSENT | ABSENT | yes | medium |
| E005 | `md:S-DEF:H04` | ABSENT | ABSENT | yes | low |
| E006 | `md:S-DEF:H05` | REACHES | REACHES | yes | low |
| E007 | `md:S-DEF:H06` | REACHES | REACHES | yes | medium |
| E008 | `md:S-DEF:H07` | ABSENT | ABSENT | yes | low |
| E009 | `md:S-DEF:H08` | ABSENT | ABSENT | yes | medium |
| E010 | `md:S-DEF:H09` | ABSENT | ABSENT | yes | medium |
| E011 | `md:S-DEF:H10` | ABSENT | ABSENT | yes | medium |
| E012 | `md:S-DEF:H11` | REACHES | REACHES | yes | medium |
| E013 | `md:S-DEF:H12` | REACHES | REACHES | yes | low |
| E014 | `md:S-DEF:H13` | REACHES | REACHES | yes | medium |
| E015 | `md:S-DEF:V1` | REACHES | REACHES | yes | high |
| E016 | `md:S-DEF:C1` | ABSENT | ABSENT | yes | high |
| E017 | `md:S-DEF:C2` | ABSENT | ABSENT | yes | high |
| E018 | `md:S-NOOCR:H01` | REACHES | REACHES | yes | medium |
| E019 | `md:S-NOOCR:H01B` | REACHES | REACHES | yes | low |
| E020 | `md:S-NOOCR:H02` | REACHES | REACHES | yes | medium |
| E021 | `md:S-NOOCR:H03` | ABSENT | ABSENT | yes | medium |
| E022 | `md:S-NOOCR:H04` | ABSENT | ABSENT | yes | low |
| E023 | `md:S-NOOCR:H05` | REACHES | REACHES | yes | low |
| E024 | `md:S-NOOCR:H06` | REACHES | REACHES | yes | medium |
| E025 | `md:S-NOOCR:H07` | ABSENT | ABSENT | yes | low |
| E026 | `md:S-NOOCR:H08` | ABSENT | ABSENT | yes | medium |
| E027 | `md:S-NOOCR:H09` | ABSENT | ABSENT | yes | medium |
| E028 | `md:S-NOOCR:H10` | ABSENT | ABSENT | yes | medium |
| E029 | `md:S-NOOCR:H11` | REACHES | REACHES | yes | medium |
| E030 | `md:S-NOOCR:H12` | REACHES | REACHES | yes | low |
| E031 | `md:S-NOOCR:H13` | REACHES | REACHES | yes | medium |
| E032 | `md:S-NOOCR:V1` | REACHES | REACHES | yes | high |
| E033 | `md:S-NOOCR:C1` | ABSENT | ABSENT | yes | high |
| E034 | `md:S-NOOCR:C2` | ABSENT | ABSENT | yes | high |
| E035 | `md:S-PDFIUM:H01` | REACHES | REACHES | yes | low |
| E036 | `md:S-PDFIUM:H01B` | REACHES | REACHES | yes | low |
| E037 | `md:S-PDFIUM:H02` | REACHES | REACHES | yes | low |
| E038 | `md:S-PDFIUM:H03` | ABSENT | REACHES | NO | low |
| E039 | `md:S-PDFIUM:H04` | ABSENT | REACHES | NO | low |
| E040 | `md:S-PDFIUM:H05` | REACHES | REACHES | yes | low |
| E041 | `md:S-PDFIUM:H06` | REACHES | REACHES | yes | low |
| E042 | `md:S-PDFIUM:H07` | ABSENT | ABSENT | yes | low |
| E043 | `md:S-PDFIUM:H08` | ABSENT | ABSENT | yes | low |
| E044 | `md:S-PDFIUM:H09` | ABSENT | ABSENT | yes | low |
| E045 | `md:S-PDFIUM:H10` | ABSENT | ABSENT | yes | low |
| E046 | `md:S-PDFIUM:H11` | REACHES | REACHES | yes | low |
| E047 | `md:S-PDFIUM:H12` | REACHES | REACHES | yes | low |
| E048 | `md:S-PDFIUM:H13` | REACHES | REACHES | yes | low |
| E049 | `md:S-PDFIUM:V1` | REACHES | REACHES | yes | medium |
| E050 | `md:S-PDFIUM:C1` | ABSENT | ABSENT | yes | high |
| E051 | `md:S-PDFIUM:C2` | ABSENT | ABSENT | yes | high |
| E052 | `md:S-FULLOCR:H01` | ABSENT | ABSENT | yes | medium |
| E053 | `md:S-FULLOCR:H01B` | ABSENT | ABSENT | yes | medium |
| E054 | `md:S-FULLOCR:H02` | ABSENT | ABSENT | yes | medium |
| E055 | `md:S-FULLOCR:H03` | ABSENT | ABSENT | yes | medium |
| E056 | `md:S-FULLOCR:H04` | ABSENT | ABSENT | yes | medium |
| E057 | `md:S-FULLOCR:H05` | ABSENT | REACHES | NO | medium |
| E058 | `md:S-FULLOCR:H06` | ABSENT | ABSENT | yes | medium |
| E059 | `md:S-FULLOCR:H07` | ABSENT | ABSENT | yes | medium |
| E060 | `md:S-FULLOCR:H08` | ABSENT | ABSENT | yes | medium |
| E061 | `md:S-FULLOCR:H09` | ABSENT | ABSENT | yes | medium |
| E062 | `md:S-FULLOCR:H10` | ABSENT | ABSENT | yes | medium |
| E063 | `md:S-FULLOCR:H11` | ABSENT | ABSENT | yes | medium |
| E064 | `md:S-FULLOCR:H12` | ABSENT | ABSENT | yes | medium |
| E065 | `md:S-FULLOCR:H13` | ABSENT | ABSENT | yes | low |
| E066 | `md:S-FULLOCR:V1` | REACHES or PARTIAL | REACHES | yes | medium |
| E067 | `md:S-FULLOCR:C1` | ABSENT | ABSENT | yes | high |
| E068 | `md:S-FULLOCR:C2` | ABSENT | ABSENT | yes | high |
| E069 | `md:V-2B:H01` | ABSENT | ABSENT | yes | medium |
| E070 | `md:V-2B:H01B` | ABSENT | ABSENT | yes | medium |
| E071 | `md:V-2B:H02` | ABSENT | ABSENT | yes | medium |
| E072 | `md:V-2B:H03` | ABSENT | ABSENT | yes | medium |
| E073 | `md:V-2B:H04` | ABSENT | ABSENT | yes | medium |
| E074 | `md:V-2B:H05` | ABSENT | PARTIAL | NO | medium |
| E075 | `md:V-2B:H06` | ABSENT | ABSENT | yes | medium |
| E076 | `md:V-2B:H07` | ABSENT | ABSENT | yes | medium |
| E077 | `md:V-2B:H08` | ABSENT | ABSENT | yes | medium |
| E078 | `md:V-2B:H09` | ABSENT | ABSENT | yes | medium |
| E079 | `md:V-2B:H10` | ABSENT | ABSENT | yes | medium |
| E080 | `md:V-2B:H11` | ABSENT | ABSENT | yes | medium |
| E081 | `md:V-2B:H12` | ABSENT | ABSENT | yes | medium |
| E082 | `md:V-2B:H13` | ABSENT | ABSENT | yes | low |
| E083 | `md:V-2B:V1` | REACHES or PARTIAL | REACHES | yes | medium |
| E084 | `md:V-2B:C1` | ABSENT | ABSENT | yes | high |
| E085 | `md:V-2B:C2` | ABSENT | ABSENT | yes | high |
| E086 | `md:V-500M:H01` | ABSENT | ABSENT | yes | medium |
| E087 | `md:V-500M:H01B` | ABSENT | ABSENT | yes | medium |
| E088 | `md:V-500M:H02` | ABSENT | ABSENT | yes | medium |
| E089 | `md:V-500M:H03` | ABSENT | ABSENT | yes | medium |
| E090 | `md:V-500M:H04` | ABSENT | NOT_TESTED | n/a | medium |
| E091 | `md:V-500M:H05` | ABSENT | PARTIAL | NO | medium |
| E092 | `md:V-500M:H06` | ABSENT | ABSENT | yes | medium |
| E093 | `md:V-500M:H07` | ABSENT | ABSENT | yes | medium |
| E094 | `md:V-500M:H08` | ABSENT | ABSENT | yes | medium |
| E095 | `md:V-500M:H09` | ABSENT | ABSENT | yes | medium |
| E096 | `md:V-500M:H10` | ABSENT | ABSENT | yes | medium |
| E097 | `md:V-500M:H11` | ABSENT | ABSENT | yes | medium |
| E098 | `md:V-500M:H12` | ABSENT | ABSENT | yes | medium |
| E099 | `md:V-500M:H13` | ABSENT | ABSENT | yes | low |
| E100 | `md:V-500M:V1` | REACHES or PARTIAL | REACHES | yes | low |
| E101 | `md:V-500M:C1` | ABSENT | ABSENT | yes | high |
| E102 | `md:V-500M:C2` | ABSENT | ABSENT | yes | high |
| E103 | `json-extra:S-DEF` | NONE | SOME | NO | low |
| E104 | `json-extra:S-NOOCR` | NONE | SOME | NO | low |
| E105 | `json-extra:S-PDFIUM` | NONE | SOME | NO | low |
| E106 | `json-extra:S-FULLOCR` | NONE | NONE | yes | medium |
| E107 | `json-extra:V-2B` | NONE | NONE | yes | medium |
| E108 | `json-extra:V-500M` | NONE | NONE | yes | medium |
| E109 | `idx:agree` | YES | YES | yes | high |
| E110 | `chunks:agree` | YES | YES | yes | medium |
| E111 | `det:S-DEF` | YES | YES | yes | medium |
| E112 | `det:S-NOOCR` | YES | YES | yes | medium |
| E113 | `det:S-FULLOCR` | YES | YES | yes | medium |
| E114 | `det:S-PDFIUM` | YES | YES | yes | medium |
| E115 | `det:V-2B` | YES | YES | yes | low |
| E116 | `det:V-500M` | YES | YES | yes | low |
| E117 | `same:S-DEF:S-NOOCR` | YES | YES | yes | low |
| E118 | `same:S-NOOCR:S-PDFIUM` | YES | NO | NO | low |
| E119 | `egress:offline` | NONE | SEEN | NO | medium |
| E120 | `egress:fresh` | SEEN | SEEN | yes | high |
| E121 | `egress:fresh-hosts` | HF_ONLY | HF_ONLY | yes | low |
| E122 | `egress:fresh-converted` | NO | NO | yes | high |
| E123 | `speed:S-DEF` | RANGE:0.1-20 | 1.823 | yes | low |
| E124 | `speed:S-NOOCR` | RANGE:0.1-20 | 2.248 | yes | low |
| E125 | `speed:S-FULLOCR` | RANGE:0.05-10 | 0.55 | yes | low |
| E126 | `speed:S-PDFIUM` | RANGE:0.1-20 | 1.973 | yes | low |
| E127 | `speed:V-2B` | RANGE:0.01-2 | 0.322 | yes | low |
| E128 | `speed:V-500M` | RANGE:0.02-4 | 0.393 | yes | low |
| E129 | `vram:S-DEF` | RANGE:300-6000 | 1086 | yes | low |
| E130 | `vram:V-2B` | RANGE:4000-11500 | 6192 | yes | low |
| E131 | `vram:V-500M` | RANGE:1500-8000 | 2732 | yes | low |

Matched 120, missed 10, could not be checked 1, of 131.

## Notes

- idx:agree mismatches: []
- chunks:agree mismatches: []
- egress during offline conversions: [('dns', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('tls', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('tls', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('tls', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('tls', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('tls', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('tls', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com'), ('dns', 'mobile.events.data.microsoft.com')]
- names seen in fresh-default cells: ['huggingface.co']
