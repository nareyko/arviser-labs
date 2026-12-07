# Model-server base for the DR-Tulu2-4B lab: ubuntu:24.04 (same digest as the 2026-11-26 canary lab)
# plus libgomp1, which the prebuilt llama.cpp CUDA binary needs (the canary lab mounted the host's
# copy instead; this image keeps host files out). llama.cpp itself and the model come from the
# work volume at run time, read-only. The apt version is recorded by build.sh. MIT licence.
FROM ubuntu@sha256:73b999393d07f2bf65a40373778a44dc9a6d54ad7718d29247d8ff9413c4d6a8
RUN apt-get update \
 && apt-get install -y --no-install-recommends libgomp1 \
 && rm -rf /var/lib/apt/lists/*
LABEL arviser.lab.role="model-server-base" org.opencontainers.image.licenses="MIT"
