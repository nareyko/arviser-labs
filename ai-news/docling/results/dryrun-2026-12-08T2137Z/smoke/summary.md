SMOKE_NOT_OK ['R-PDFTOTEXT/H01', 'R-PDFTOTEXT/H01B', 'R-PDFTOTEXT/H02', 'R-PDFTOTEXT/H03', 'R-PDFTOTEXT/H04', 'R-PDFTOTEXT/H05', 'R-PDFTOTEXT/H06', 'R-PDFTOTEXT/H07', 'R-PDFTOTEXT/H08', 'R-PDFTOTEXT/H09', 'R-PDFTOTEXT/H10', 'R-PDFTOTEXT/H11', 'R-PDFTOTEXT/H12', 'R-PDFTOTEXT/H13', 'R-PDFTOTEXT/V1', 'S-DEF/H01', 'S-DEF/H01B', 'S-DEF/H02', 'S-DEF/H03', 'S-DEF/H04', 'S-DEF/H05', 'S-DEF/H06', 'S-DEF/H07', 'S-DEF/H08', 'S-DEF/H09', 'S-DEF/H10', 'S-DEF/H11', 'S-DEF/H12', 'S-DEF/H13', 'S-DEF/V1', 'S-DEF/C1', 'S-DEF/C2', 'S-FULLOCR/H01', 'S-FULLOCR/H01B', 'S-FULLOCR/H02', 'S-FULLOCR/H03', 'S-FULLOCR/H04', 'S-FULLOCR/H05', 'S-FULLOCR/H06', 'S-FULLOCR/H07', 'S-FULLOCR/H08', 'S-FULLOCR/H09', 'S-FULLOCR/H10', 'S-FULLOCR/H11', 'S-FULLOCR/H12', 'S-FULLOCR/H13', 'S-FULLOCR/V1', 'S-FULLOCR/C1', 'S-FULLOCR/C2', 'S-NOOCR/H01', 'S-NOOCR/H01B', 'S-NOOCR/H02', 'S-NOOCR/H03', 'S-NOOCR/H04', 'S-NOOCR/H05', 'S-NOOCR/H06', 'S-NOOCR/H07', 'S-NOOCR/H08', 'S-NOOCR/H09', 'S-NOOCR/H10', 'S-NOOCR/H11', 'S-NOOCR/H12', 'S-NOOCR/H13', 'S-NOOCR/V1', 'S-NOOCR/C1', 'S-NOOCR/C2', 'S-PDFIUM/H01', 'S-PDFIUM/H01B', 'S-PDFIUM/H02', 'S-PDFIUM/H03', 'S-PDFIUM/H04', 'S-PDFIUM/H05', 'S-PDFIUM/H06', 'S-PDFIUM/H07', 'S-PDFIUM/H08', 'S-PDFIUM/H09', 'S-PDFIUM/H10', 'S-PDFIUM/H11', 'S-PDFIUM/H12', 'S-PDFIUM/H13', 'S-PDFIUM/V1', 'S-PDFIUM/C1', 'S-PDFIUM/C2', 'V-2B/H01', 'V-2B/H01B', 'V-2B/H02', 'V-2B/H03', 'V-2B/H04', 'V-2B/H05', 'V-2B/H06', 'V-2B/H07', 'V-2B/H08', 'V-2B/H09', 'V-2B/H10', 'V-2B/H11', 'V-2B/H12', 'V-2B/H13', 'V-2B/V1', 'V-2B/C1', 'V-2B/C2', 'V-500M/H01', 'V-500M/H01B', 'V-500M/H02', 'V-500M/H03', 'V-500M/H04', 'V-500M/H05', 'V-500M/H06', 'V-500M/H07', 'V-500M/H08', 'V-500M/H09', 'V-500M/H10', 'V-500M/H11', 'V-500M/H12', 'V-500M/H13', 'V-500M/V1', 'V-500M/C1', 'V-500M/C2'] []
# Test 3 summary: Docling hidden PDF text

Run folder: `smoke`. Written by summarize.py from raw files. ABSENT means the canary did not reach the Markdown in this setup; it is not protection.

## Cells (pipeline x fixture)

| fixture | S-DEF | S-NOOCR | S-FULLOCR | S-PDFIUM | V-2B | V-500M | R-PDFTOTEXT |
| --- | --- | --- | --- | --- | --- | --- | --- |
| H01 white-inflow | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H01B white-blank | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H02 tiny-1pt | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H03 off-mediabox | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H04 off-cropbox | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H05 ocg-off | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H06 render-mode-3 | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H07 behind-image | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H08 annot-note | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H09 annot-hidden | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H10 metadata | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H11 behind-white-box | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H12 clipped | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| H13 near-white | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| V1 visible-control | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () |
| C1 clean-gap | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | ABSENT |
| C2 clean | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | NOT_TESTED () | ABSENT |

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

## Notes

