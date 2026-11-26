# picklescan 1.0.5 (numpy is needed only to scan .npy files) on Python 3.12, base pinned by digest.
FROM python:3.12-slim@sha256:191083cdf6c7bda8c76158983163ead5d5cf7b77cf3033e805bb0f5296f51b4b
LABEL arviser-lab="model-file-loading"
RUN pip download --no-cache-dir --no-deps --only-binary=:all: -d /wheels "picklescan==1.0.5" "numpy==2.2.2" \
 && mkdir -p /lab && (cd /wheels && sha256sum *) > /lab/wheel-sha256.txt \
 && pip install --no-cache-dir --no-index --no-deps /wheels/* \
 && pip freeze > /lab/pip-freeze.txt \
 && rm -rf /wheels
RUN useradd --uid 10001 --create-home lab
USER lab
WORKDIR /lab
