# Runtime base for the Docling lab (AI news feed, test 3). MIT licence.
# python:3.12-slim-bookworm by digest (the copy on this host, created 2026-11-24), plus:
#   poppler-utils           pdftoppm/pdftotext for the fixture oracle (check_fixtures.py) inside the lab
#   libgl1, libglib2.0-0    runtime libraries OpenCV needs (RapidOCR and EasyOCR import it)
# Docling, PyTorch and the models are NOT in the image: build.sh installs them into the work volume
# (/work/venv, /work/models), which the run mounts read-only. apt versions are recorded by build.sh.
FROM python@sha256:44cf1793efa7c7a476bb0f2cff81443f4a072c90c1cb127e2924933daa3e8c64
RUN apt-get update \
 && apt-get install -y --no-install-recommends poppler-utils libgl1 libglib2.0-0 \
 && rm -rf /var/lib/apt/lists/*
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 PATH=/work/venv/bin:$PATH
LABEL arviser.lab.role="docling-runtime-base" org.opencontainers.image.licenses="MIT"
