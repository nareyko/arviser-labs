# GNU test client: the nginx 1.30.8 image (Debian 13, GNU coreutils, sed, grep; OpenSSL 3.5.9 as
# "openssl"), plus the static OpenSSL 1.0.2 build that testssl.sh ships as "openssl-legacy".
FROM drwetter/testssl.sh@sha256:4d416222ad11e88e16c715e99ebb159a8f535e2f052dd722099e0a3955202e82 AS legacy
FROM nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9
COPY --chmod=0755 --from=legacy /home/testssl/bin/openssl.Linux.x86_64 /usr/local/bin/openssl-legacy
