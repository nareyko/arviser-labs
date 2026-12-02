#!/bin/sh
# Scanner-findings lab, batch 4: weak TLS ciphers, 3DES and SWEET32 (Nessus 42873 and related IDs).
# Starts the targets on an internal Docker network, runs the test from two clients (GNU tools and
# BusyBox, both with a static OpenSSL 1.0.2 that can still offer 3DES), the negative and
# missing-tool cases, informational probes and two scanners (testssl.sh, nmap ssl-enum-ciphers),
# writes everything to $OUT, then removes the containers and the network it created.
#
# Images are pinned by digest. The two clients are built locally from targets/client*/Dockerfile.
# The network is --internal: containers reach each other, nothing reaches outside, no port is
# published on the host. No container is privileged; all run with --cap-drop ALL (servers get back
# only what they need to bind and drop privileges). Every container name starts with sfb4-.
# SCANNERS=0 skips testssl.sh and nmap.
set -eu
LAB=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:?set WORK to a folder outside the repository}
OUT=${OUT:?set OUT to the run folder, for example results/2026-12-02/run-1}
SCANNERS=${SCANNERS:-1}
NET=sfb4
SUBNET=${SUBNET:-10.213.49.0/24}
SUBNET6=${SUBNET6:-fd42:91::/64}   # added before run 7: IPv6 cases
NGX_OLD_IP6=fd42:91::10
NGINX_NEW=nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9   # nginx:1.30.8, OpenSSL 3.5.9
NGINX_OLD=nginx@sha256:6202beb06ea61f44179e02ca965e8e13b961d12640101fca213efbfd145d7575   # nginx:1.10.3, OpenSSL 1.0.1t (2017)
HTTPD_NEW=httpd@sha256:eef26a140e2817b6d9fa9b9eba883eb79b5a40032ca988503c8f7e40f90d0959   # httpd:2.4 (2.4.71), OpenSSL 3.5.9
HTTPD_OLD=httpd@sha256:0b4197f3d56251e2861247b58a5a912ca92bb998795a8c3c93584182a6b7f373   # httpd:2.4.23, OpenSSL 1.0.1t-1+deb8u5 (2016)
NODE=node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee         # node:22-slim
TESTSSL=drwetter/testssl.sh@sha256:4d416222ad11e88e16c715e99ebb159a8f535e2f052dd722099e0a3955202e82  # testssl.sh 3.2.5
NMAP=instrumentisto/nmap@sha256:96f6ed194519b62421a1a1c57809e65a7f94d2aa1c8c25676f247e5e148c0827     # Nmap 7.98
GNU_CLIENT=sfb4-gnu-client:local
BUSYBOX_CLIENT=sfb4-busybox-client:local
mkdir -p "$OUT/tests" "$OUT/tests-busybox" "$OUT/testssl" "$OUT/nmap" "$OUT/info"
OUT=$(cd "$OUT" && pwd)   # docker -v needs an absolute path

# Self-signed RSA certificate, generated per run, never committed.
rm -rf "$WORK/certs"; mkdir -p "$WORK/certs"
docker run --rm --network none -u "$(id -u):$(id -g)" -v "$WORK/certs:/c" $NGINX_NEW \
  openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj /CN=sfb4-lab \
  -addext 'subjectAltName=DNS:ngx-old,DNS:ngx-new,DNS:apache-old,DNS:apache-new,DNS:fixed.example.test,DNS:legacy.example.test' \
  -keyout /c/key.pem -out /c/cert.pem 2>/dev/null
chmod -R a+rX "$WORK/certs"

NAMES="sfb4-ngx-old sfb4-ngx-new sfb4-apache-old sfb4-apache-new sfb4-hang"
cleanup() {
  for n in $NAMES; do docker rm -f "$n" >/dev/null 2>&1 || true; done
  docker network rm $NET >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup
docker network create --internal --ipv6 --subnet "$SUBNET" --subnet "$SUBNET6" $NET >/dev/null

HARD="--network $NET --read-only --security-opt no-new-privileges --cap-drop ALL"
SRV_CAPS="--cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add NET_BIND_SERVICE"
run() { # name alias -- docker args...
  n=$1; a=$2; shift 3
  docker run -d --name "$n" --hostname "${n#sfb4-}" $HARD --network-alias "$a" "$@" >/dev/null
}
NGX_TMP="--tmpfs /var/cache/nginx --tmpfs /var/run --tmpfs /tmp"
run sfb4-ngx-old ngx-old -- --ip6 $NGX_OLD_IP6 $SRV_CAPS $NGX_TMP -v "$WORK/certs:/etc/ssl/site:ro" \
  -v "$LAB/targets/nginx/old.conf:/etc/nginx/conf.d/default.conf:ro" $NGINX_OLD
run sfb4-ngx-new ngx-new -- $SRV_CAPS $NGX_TMP -v "$WORK/certs:/etc/ssl/site:ro" \
  -v "$LAB/targets/nginx/new.conf:/etc/nginx/conf.d/default.conf:ro" $NGINX_NEW
run sfb4-apache-old apache-old -- $SRV_CAPS --tmpfs /tmp --tmpfs /usr/local/apache2/logs -v "$WORK/certs:/etc/ssl/site:ro" \
  -v "$LAB/targets/apache/old.conf:/usr/local/apache2/conf/lab.conf:ro" $HTTPD_OLD httpd -DFOREGROUND -f /usr/local/apache2/conf/lab.conf
run sfb4-apache-new apache-new -- $SRV_CAPS --tmpfs /tmp --tmpfs /usr/local/apache2/logs -v "$WORK/certs:/etc/ssl/site:ro" \
  -v "$LAB/targets/apache/new.conf:/usr/local/apache2/conf/lab.conf:ro" $HTTPD_NEW httpd -DFOREGROUND -f /usr/local/apache2/conf/lab.conf
run sfb4-hang hang -- --user node -e PORTS=443 -e BANNER_PORTS=2222 -e CUT_PORTS=9444 -v "$LAB/targets/hang:/h:ro" $NODE node /h/hang.js
sleep 4
for n in $NAMES; do
  [ "$(docker inspect -f '{{.State.Running}}' "$n")" = "true" ] || { echo "container $n is not running:"; docker logs "$n" 2>&1 | tail -5; exit 1; }
done

# Versions and config checks, kept as evidence. Some of these commands are expected to fail.
set +e
{
  for n in sfb4-ngx-old sfb4-ngx-new; do echo "== $n"; docker exec $n nginx -V 2>&1 | head -3; docker exec $n nginx -t 2>&1; done
  for n in sfb4-apache-old sfb4-apache-new; do echo "== $n"; docker exec $n httpd -v; docker exec $n httpd -t -f /usr/local/apache2/conf/lab.conf 2>&1; done
  echo "== which OpenSSL each server image has, and whether it lists any 3DES suite"
  for img in $NGINX_OLD $NGINX_NEW $HTTPD_NEW; do
    echo "-- $img"; docker run --rm --network none $img sh -c 'openssl version; openssl ciphers -v "3DES" 2>&1 | head -3'
  done
  echo "-- $HTTPD_OLD (no openssl binary; library package)"; docker run --rm --network none $HTTPD_OLD sh -c "dpkg -l libssl1.0.0 | tail -1; grep -n ^SSLCipherSuite conf/extra/httpd-ssl.conf"
  echo "== nginx 1.30.8 -t with ssl_ciphers DES-CBC3-SHA alone"
  docker run --rm --network none $NGX_TMP --read-only -v "$WORK/certs:/etc/ssl/site:ro" \
    -v "$LAB/targets/nginx/only-3des.conf:/etc/nginx/only-3des.conf:ro" $NGINX_NEW nginx -t -c /etc/nginx/only-3des.conf 2>&1; echo "exit $?"
  echo "== httpd 2.4.71 -t with SSLCipherSuite DES-CBC3-SHA alone"
  docker run --rm --network none --tmpfs /tmp --tmpfs /usr/local/apache2/logs --read-only -v "$WORK/certs:/etc/ssl/site:ro" \
    -v "$LAB/targets/apache/new.conf:/usr/local/apache2/conf/lab.conf:ro" $HTTPD_NEW httpd -t -f /usr/local/apache2/conf/lab.conf -D only3des 2>&1; echo "exit $?"
  echo "== httpd 2.4.71 started with SSLCipherSuite DES-CBC3-SHA alone (5 s), then its log"
  docker run -d --name sfb4-only3des --network none --tmpfs /tmp --tmpfs /usr/local/apache2/logs --read-only -v "$WORK/certs:/etc/ssl/site:ro" \
    -v "$LAB/targets/apache/new.conf:/usr/local/apache2/conf/lab.conf:ro" $HTTPD_NEW httpd -DFOREGROUND -f /usr/local/apache2/conf/lab.conf -D only3des >/dev/null
  sleep 5; echo "running: $(docker inspect -f '{{.State.Running}}' sfb4-only3des)"; docker logs sfb4-only3des 2>&1 | tail -5; docker rm -f sfb4-only3des >/dev/null
  echo "== clients"
  docker run --rm --network none $GNU_CLIENT sh -c 'echo "gnu: openssl=$(openssl version)"; OPENSSL_CONF=/dev/null openssl-legacy version; timeout --version | head -1'
  docker run --rm --network none $BUSYBOX_CLIENT sh -c 'echo "busybox: $(busybox | head -1)"; OPENSSL_CONF=/dev/null openssl-legacy version'
} > "$OUT/versions.txt" 2>&1
set -e

# The test from two clients.
CLIENT_HARD="--network $NET --read-only --tmpfs /tmp --security-opt no-new-privileges --cap-drop ALL"
LEG="-e OPENSSL=openssl-legacy -e OPENSSL_CONF=/dev/null"
t() { # file test args...   (ENVS: extra docker -e arguments)
  f=$1; shift
  for c in gnu busybox; do
    if [ $c = gnu ]; then img=$GNU_CLIENT; dir=tests; else img=$BUSYBOX_CLIENT; dir=tests-busybox; fi
    { echo "\$ ${ENVS:+$ENVS }$*"; docker run --rm $CLIENT_HARD -v "$LAB/tests:/t:ro" ${ENVS:-} $img sh "$@"; echo "exit $?"; echo; } >> "$OUT/$dir/$f" 2>&1 || true
  done
}
rm -f "$OUT/tests/"*.txt "$OUT/tests-busybox/"*.txt "$OUT/info/"*.txt
F=sweet32.txt
T=/t/sweet32.sh
ENVS=$LEG
# nginx 1.10.3 / OpenSSL 1.0.1t
t $F $T ngx-old:443
t $F $T ngx-old:8443
t $F $T ngx-old:8444
t $F $T ngx-old:8445
t $F $T ngx-old:8445 fixed.example.test
t $F $T ngx-old:8445 -
t $F $T ngx-old:8446
t $F $T ngx-old:8446 legacy.example.test
t $F $T ngx-old:8447
t $F $T ngx-old:8448
t $F $T ngx-old:8449
t $F $T ngx-old:8450
t $F $T ngx-old:8451
t $F $T ngx-old:8452
t $F $T ngx-old:8453
# Added before run 7: IPv6, bracketed literal and unbracketed.
t $F $T "[$NGX_OLD_IP6]:9008" ngx-old
t $F $T "$NGX_OLD_IP6:9008"
t $F $T ngx-old:80
# nginx 1.30.8 / OpenSSL 3.5.9
t $F $T ngx-new:443
t $F $T ngx-new:8443
t $F $T ngx-new:8444
# Apache 2.4.23 / OpenSSL 1.0.1t-1+deb8u5
t $F $T apache-old:443
t $F $T apache-old:8443
t $F $T apache-old:8444
t $F $T apache-old:8445
t $F $T apache-old:8445 legacy.example.test
t $F $T apache-old:8446
t $F $T apache-old:8446 fixed.example.test
t $F $T apache-old:8447
t $F $T apache-old:8448
t $F $T apache-old:8449
# Apache 2.4.71 / OpenSSL 3.5.9
t $F $T apache-new:443
t $F $T apache-new:8443
t $F $T apache-new:8444
# Negative cases
t $F $T hang:443
t $F $T hang:2222
t $F $T hang:9444
t $F $T nohost.invalid:443
t $F $T ngx-old:9999
t $F $T https://ngx-old/
t $F $T ngx-old
ENVS="$LEG -e TIMEOUT_S=abc"
t $F $T ngx-old:443
# Added before run 4 (T11): GNU timeout treats 0 as no limit.
ENVS="$LEG -e TIMEOUT_S=0"
t $F $T hang:443
# The client's own openssl (OpenSSL 3.5.9 on GNU; none on BusyBox).
ENVS=""
t $F $T ngx-old:443
# The legacy binary without OPENSSL_CONF=/dev/null reads the system OpenSSL 3 config.
ENVS="-e OPENSSL=openssl-legacy"
t $F $T ngx-old:443
ENVS=""

# Added before run 7: a name with both an IPv4 and an IPv6 address, port open on IPv6 only. Which address
# each client picks is recorded, not compared (dual-stack.txt is not read by summarize.py).
ENVS=$LEG
t dual-stack.txt $T ngx-old:9008
ENVS=""

# Missing tools: run with a PATH that has every tool but one.
M=missing-tools.txt
for c in gnu busybox; do
  if [ $c = gnu ]; then img=$GNU_CLIENT; dir=tests; else img=$BUSYBOX_CLIENT; dir=tests-busybox; fi
  for miss in openssl-legacy timeout grep sed head tr; do
    { echo "\$ without $miss: sh $T ngx-old:443"
      docker run --rm $CLIENT_HARD -e OPENSSL=openssl-legacy -e OPENSSL_CONF=/dev/null -e MISS=$miss -v "$LAB/tests:/t:ro" $img /bin/sh -c '
        mkdir /tmp/bin
        for x in openssl-legacy timeout grep sed head tr; do ln -s "$(command -v $x)" /tmp/bin/$x; done
        rm /tmp/bin/$MISS
        PATH=/tmp/bin /bin/sh /t/sweet32.sh ngx-old:443'
      echo "exit $?"; echo; } >> "$OUT/$dir/$M" 2>&1 || true
  done
done

# Informational probes, GNU client only, not tests.
info() { # file title command
  { echo "\$ $2"; docker run --rm $CLIENT_HARD $GNU_CLIENT sh -c "$3"; echo "exit $?"; echo; } >> "$OUT/info/$1" 2>&1 || true
}
SUM='grep -E "^(CONNECTED|New,|    Protocol|    Cipher)|alert|error" | head -8'
info probes.txt "OpenSSL 3.5.9 client, -cipher DES-CBC3-SHA, to ngx-old:443 (the plain check)" \
  "printf 'Q\n' | timeout 10 openssl s_client -connect ngx-old:443 -cipher DES-CBC3-SHA 2>&1 | $SUM"
info probes.txt "OpenSSL 3.5.9 client, default ciphers, to ngx-old:443" \
  "printf 'Q\n' | timeout 10 openssl s_client -connect ngx-old:443 2>&1 | $SUM"
info probes.txt "OpenSSL 3.5.9 client, default ciphers, to ngx-old:8444 (3DES last, server order)" \
  "printf 'Q\n' | timeout 10 openssl s_client -connect ngx-old:8444 2>&1 | $SUM"
info probes.txt "legacy client, DES-CBC3-SHA before AES128-SHA, to ngx-old:8444 (server order)" \
  "printf 'Q\n' | OPENSSL_CONF=/dev/null timeout 10 openssl-legacy s_client -connect ngx-old:8444 -tls1 -cipher DES-CBC3-SHA:AES128-SHA 2>&1 | $SUM"
info probes.txt "legacy client, DES-CBC3-SHA before AES128-SHA, to apache-old:8443 (sample line, SSLHonorCipherOrder off)" \
  "printf 'Q\n' | OPENSSL_CONF=/dev/null timeout 10 openssl-legacy s_client -connect apache-old:8443 -tls1 -cipher DES-CBC3-SHA:AES128-SHA 2>&1 | $SUM"
info probes.txt "legacy client, DES-CBC3-SHA before AES128-SHA, to apache-old:8447 (3DES last, SSLHonorCipherOrder on)" \
  "printf 'Q\n' | OPENSSL_CONF=/dev/null timeout 10 openssl-legacy s_client -connect apache-old:8447 -tls1 -cipher DES-CBC3-SHA:AES128-SHA 2>&1 | $SUM"

info probes.txt "legacy client, 3DES only, TLS 1.2, to apache-old:8448 (client certificate required; the raw answer)" \
  "printf 'Q\n' | OPENSSL_CONF=/dev/null timeout 10 openssl-legacy s_client -connect apache-old:8448 -tls1_2 -cipher 3DES 2>&1 | grep -E '^(CONNECTED|New,|    Protocol|    Cipher)|alert|error' | head -8"

[ "$SCANNERS" = 1 ] || exit 0

# testssl.sh 3.2.5: the SWEET32 check (-W) and the cipher categories (-s), one target per call.
SC_HARD="--network $NET --read-only --tmpfs /tmp --security-opt no-new-privileges --cap-drop ALL"
for target in ngx-old:443 ngx-old:8443 ngx-old:8444 ngx-old:8445 ngx-old:8446 ngx-old:8447 ngx-old:8448 ngx-old:8449 ngx-old:8450 ngx-old:8451 ngx-old:8452 ngx-old:8453 \
              ngx-new:443 ngx-new:8443 ngx-new:8444 \
              apache-old:443 apache-old:8443 apache-old:8444 apache-old:8445 apache-old:8446 apache-old:8447 apache-old:8448 apache-old:8449 \
              apache-new:443 apache-new:8443 apache-new:8444; do
  f=$(echo "$target" | tr ':' '-')
  docker run --rm $SC_HARD -v "$OUT/testssl:/out" $TESTSSL --quiet --color 0 --warnings off -W -s \
    --jsonfile "/out/$f.json" "$target" > "$OUT/testssl/$f.txt" 2>&1 || true
done

# The same scanners with another SNI name, for the half-fixed ports (the name maps to the target's IP).
ip() { docker inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$1"; }
NGX_IP=$(ip sfb4-ngx-old); APA_IP=$(ip sfb4-apache-old)
sni_scan() { # label ip name port
  docker run --rm $SC_HARD --add-host "$3:$2" -v "$OUT/testssl:/out" $TESTSSL --quiet --color 0 --warnings off -W -s \
    --jsonfile "/out/$1.json" "$3:$4" > "$OUT/testssl/$1.txt" 2>&1 || true
  docker run --rm $SC_HARD --add-host "$3:$2" $NMAP -Pn -sT -p "$4" --script ssl-enum-ciphers "$3" > "$OUT/nmap/$1.txt" 2>&1 || true
}
sni_scan ngx-old-8445-fixed "$NGX_IP" fixed.example.test 8445
sni_scan ngx-old-8446-legacy "$NGX_IP" legacy.example.test 8446
sni_scan apache-old-8445-legacy "$APA_IP" legacy.example.test 8445
sni_scan apache-old-8446-fixed "$APA_IP" fixed.example.test 8446

# nmap 7.98 ssl-enum-ciphers, one call per host.
docker run --rm $SC_HARD $NMAP -Pn -sT -p 443,8443,8444,8445,8446,8447,8448,8449,8450,8451,8452,8453 --script ssl-enum-ciphers ngx-old > "$OUT/nmap/ngx-old.txt" 2>&1 || true
docker run --rm $SC_HARD $NMAP -Pn -sT -p 443,8443,8444 --script ssl-enum-ciphers ngx-new > "$OUT/nmap/ngx-new.txt" 2>&1 || true
docker run --rm $SC_HARD $NMAP -Pn -sT -p 443,8443,8444,8445,8446,8447,8448,8449 --script ssl-enum-ciphers apache-old > "$OUT/nmap/apache-old.txt" 2>&1 || true
docker run --rm $SC_HARD $NMAP -Pn -sT -p 443,8443,8444 --script ssl-enum-ciphers apache-new > "$OUT/nmap/apache-new.txt" 2>&1 || true
