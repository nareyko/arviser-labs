# torch 2.10.0 CPU build on Python 3.12, base image pinned by digest.
FROM python:3.12-slim@sha256:191083cdf6c7bda8c76158983163ead5d5cf7b77cf3033e805bb0f5296f51b4b
LABEL arviser-lab="model-file-loading"
COPY images/torch-2.10.0/requirements.txt /lab/requirements.txt
# Download, hash, install offline, delete the wheels. Network is used only here, at build time.
RUN pip download --no-cache-dir --no-deps --only-binary=:all: -d /wheels \
        --index-url https://download.pytorch.org/whl/cpu "torch==2.10.0+cpu" \
 && pip download --no-cache-dir --no-deps --only-binary=:all: -d /wheels -r /lab/requirements.txt \
 && (cd /wheels && sha256sum *) > /lab/wheel-sha256.txt \
 && pip install --no-cache-dir --no-index --no-deps /wheels/* \
 && pip check \
 && pip freeze > /lab/pip-freeze.txt \
 && rm -rf /wheels
COPY src /lab/src
RUN chmod -R a+rX /lab
RUN useradd --uid 10001 --create-home lab
USER lab
WORKDIR /lab
