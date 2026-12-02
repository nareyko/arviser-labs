# BusyBox test client: Alpine with BusyBox sh, sed, grep, head, tr and timeout, plus the static
# OpenSSL 1.0.2 build that testssl.sh ships (it can still offer 3DES). No network needed to build.
FROM drwetter/testssl.sh@sha256:4d416222ad11e88e16c715e99ebb159a8f535e2f052dd722099e0a3955202e82 AS legacy
FROM alpine@sha256:f59abe656b692d901e184be3445e084786602108599d2a51d229c0f5a48c71bf
COPY --chmod=0755 --from=legacy /home/testssl/bin/openssl.Linux.x86_64 /usr/local/bin/openssl-legacy
