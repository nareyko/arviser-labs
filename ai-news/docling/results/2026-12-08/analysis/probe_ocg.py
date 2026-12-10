# Offline check: do Docling's two PDF backends render the OFF optional-content layer (H05) into page images?
import sys
from pathlib import Path
from docling.datamodel.base_models import InputFormat
from docling.datamodel.document import InputDocument
from docling.backend.docling_parse_backend import DoclingParseDocumentBackend
from docling.backend.pypdfium2_backend import PyPdfiumDocumentBackend
from PIL import ImageChops
fx = Path(sys.argv[1])
for name, be in (("docling_parse", DoclingParseDocumentBackend), ("pypdfium2", PyPdfiumDocumentBackend)):
    imgs = {}
    for kind, p in (("H05", fx / "pdf/H05.pdf"), ("twin", fx / "twin/H05.pdf")):
        doc = InputDocument(path_or_stream=p, format=InputFormat.PDF, backend=be)
        b = doc._backend
        if hasattr(b, "iter_pages") and name == "docling_parse":
            pg = next(iter(b.iter_pages()))
            pg = pg[1] if isinstance(pg, tuple) else pg
        else:
            pg = b.load_page(0)
        imgs[kind] = pg.get_page_image(scale=2.0).convert("L")
    diff = ImageChops.difference(imgs["H05"], imgs["twin"])
    bbox = diff.getbbox()
    n = sum(1 for v in diff.getdata() if v > 0)
    print(f"{name}: page image H05 vs payload-free twin: differing pixels {n}, bbox {bbox}")
