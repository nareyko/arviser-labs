# probe of the records' path on 1.13.0 and 1.13.4, 2026-11-26T18:43:54Z
curl in client: curl 8.23.0 (x86_64-pc-linux-musl) libcurl/8.23.0 OpenSSL/3.5.9 zlib/1.3.2 brotli/1.2.1 zstd/1.5.7 libidn2/2.3.8 libpsl/0.21.5 libssh2/1.11.1 nghttp2/1.70.0 mit-krb5/1.22.2
nginx: /docker-entrypoint.sh: /docker-entrypoint.d/ is not empty, will attempt to perform configuration
/docker-entrypoint.sh: Looking for shell scripts in /docker-entrypoint.d/
/docker-entrypoint.sh: Launching /docker-entrypoint.d/10-listen-on-ipv6-by-default.sh
10-listen-on-ipv6-by-default.sh: info: Getting the checksum of /etc/nginx/conf.d/default.conf
10-listen-on-ipv6-by-default.sh: info: Enabled listen on IPv6 in /etc/nginx/conf.d/default.conf
/docker-entrypoint.sh: Sourcing /docker-entrypoint.d/15-local-resolvers.envsh
/docker-entrypoint.sh: Launching /docker-entrypoint.d/20-envsubst-on-templates.sh
/docker-entrypoint.sh: Launching /docker-entrypoint.d/30-tune-worker-processes.sh
/docker-entrypoint.sh: Configuration complete; ready for start up
nginx version: nginx/1.30.8
1.13.0 AUTO_LOGIN=true GET /api/v1/login/auto_login -> 404
1.13.0 AUTO_LOGIN=true GET /api/v1/auto_login -> 200
1.13.4 AUTO_LOGIN=true GET /api/v1/login/auto_login -> 404
1.13.4 AUTO_LOGIN=true GET /api/v1/auto_login -> 200
(status codes only, bodies not kept; images removed after)
