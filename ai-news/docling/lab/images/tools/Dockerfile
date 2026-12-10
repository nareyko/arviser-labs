# Lab tools image (copied unchanged from labs/ai-news/dr-tulu2-4b, tests 1 and 2): the recording sinkhole (recorder.py), the SYN watcher (tcpdump)
# and the no-op probe used by the isolation dry run. Not the product.
# Base pinned by digest (alpine 3.23, same digest as labs/tested-threats).
# apk packages are not pinned to a version; build.sh records `apk info -v`
# from the built image into results/build/ so the exact versions are on file.
FROM alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
RUN apk add --no-cache python3 tcpdump \
 && adduser -D -H -u 10001 recorder \
 && mkdir -p /out /state /fixtures && chown recorder /out /state
COPY --chmod=0755 recorder.py /usr/local/bin/recorder.py
LABEL arviser.lab.role="tools" org.opencontainers.image.licenses="MIT"
USER 10001
CMD ["python3", "-I", "/usr/local/bin/recorder.py"]
