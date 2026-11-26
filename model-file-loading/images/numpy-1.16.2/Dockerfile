# numpy 1.16.2 on Python 3.7 (the 1.16 line has no wheels for newer Python), base pinned by digest.
FROM python:3.7-slim@sha256:b53f496ca43e5af6994f8e316cf03af31050bf7944e0e4a308ad86c001cf028b
LABEL arviser-lab="model-file-loading"
RUN pip download --no-cache-dir --no-deps --only-binary=:all: -d /wheels "numpy==1.16.2" \
 && mkdir -p /lab && (cd /wheels && sha256sum *) > /lab/wheel-sha256.txt \
 && pip install --no-cache-dir --no-index --no-deps /wheels/* \
 && pip freeze > /lab/pip-freeze.txt \
 && rm -rf /wheels
COPY src /lab/src
RUN chmod -R a+rX /lab
RUN useradd --uid 10001 --create-home lab
USER lab
WORKDIR /lab
