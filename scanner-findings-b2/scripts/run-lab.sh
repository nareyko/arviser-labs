#!/bin/sh
# Scanner-findings lab, batch 2: certificate trust (Nessus 51192 and related IDs) and server
# version disclosure (ZAP 10036 and 10037 and related IDs).
# Starts the targets on an internal Docker network, runs both tests from two clients (GNU tools
# and BusyBox), the negative cases and three scanners, writes everything to $OUT, then stops.
#
# Images are pinned by digest. The BusyBox client is built locally from targets/client/Dockerfile.
# The nuclei 3.11.1 binary and seven templates are in $WORK/nuclei-b2 (see README).
# node_modules is installed in targets/express (see README).
#
# The network is --internal: containers reach each other, nothing reaches outside, no port is
# published on the host. No container is privileged. Every container name starts with sfb2-.
set -eu
LAB=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:?set WORK to a folder outside the repository}
OUT=${OUT:?set OUT to the run folder, for example results/2026-11-28/run-1}
NET=sfb2
SUBNET=10.213.47.0/24
CERT_IP=10.213.47.10
NGINX=nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9      # nginx:1.30.8
HTTPD=httpd@sha256:eef26a140e2817b6d9fa9b9eba883eb79b5a40032ca988503c8f7e40f90d0959      # httpd:2.4 (2.4.71)
NODE=node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee        # node:22-slim
DEBIAN=debian@sha256:734a72b3d6142a71993b4bc580ca01d8ca687f77a2c422d96a961d3376b179bc    # debian:bookworm-slim
TESTSSL=ghcr.io/testssl/testssl.sh@sha256:c24449ff42391fede3aa4d6f24cb00bfdbd53784625750f03fc20c7fcbc63711  # 3.2.5
ZAP=zaproxy/zap-stable@sha256:9624669db72f54d86c4b46a7064518bd9bf79d8c61a4c31befa9923489f328af  # 2.17.0
BUSYBOX_CLIENT=sfb2-busybox-client:local
mkdir -p "$OUT/tests" "$OUT/tests-busybox" "$OUT/testssl" "$OUT/nuclei" "$OUT/zap" "$WORK/certs"

# Lab PKI, generated per run, never committed.
rm -rf "$WORK/certs"; mkdir -p "$WORK/certs"
docker run --rm --network none -u "$(id -u):$(id -g)" -v "$WORK/certs:/c" -v "$LAB/scripts:/s:ro" $NGINX sh /s/make-certs.sh /c
chmod -R a+rX "$WORK/certs"

NAMES="sfb2-ngx-cert sfb2-apache-cert sfb2-app-cert sfb2-app-cert-full sfb2-ngx-ver sfb2-apache-ver-vuln sfb2-apache-ver-fixed sfb2-app-ver-vuln sfb2-app-ver-disable sfb2-app-ver-helmet sfb2-app-ver-pyish sfb2-hang"
cleanup() {
  for n in $NAMES; do docker rm -f "$n" >/dev/null 2>&1 || true; done
  docker network rm $NET >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup
docker network create --internal --subnet $SUBNET $NET >/dev/null

HARD="--network $NET --read-only --security-opt no-new-privileges --cap-drop ALL"
SRV_CAPS="--cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add NET_BIND_SERVICE"
CERTS="-v $WORK/certs:/etc/ssl/site:ro"
WWW="-v $LAB/targets/nginx/webroot:/srv/www:ro"
run() { # name alias... -- docker args...
  n=$1; shift; al=""
  while [ "$1" != "--" ]; do al="$al --network-alias $1"; shift; done; shift
  docker run -d --name "$n" --hostname "${n#sfb2-}" $HARD $al "$@" >/dev/null
}
ngx() { # name conf alias... [-- extra args]
  n=$1; c=$2; shift 2
  run "$n" "$@" -- $SRV_CAPS --tmpfs /var/cache/nginx --tmpfs /var/run --tmpfs /tmp $CERTS $WWW \
    -v "$LAB/targets/nginx/$c:/etc/nginx/conf.d/default.conf:ro" $NGINX
}
apache() { # name conf alias
  run "$1" "$3" -- $SRV_CAPS --tmpfs /tmp --tmpfs /usr/local/apache2/logs $CERTS $WWW \
    -v "$LAB/targets/apache/$2:/usr/local/apache2/conf/lab.conf:ro" $HTTPD httpd-foreground -f /usr/local/apache2/conf/lab.conf
}
app() { # name alias env...
  n=$1; a=$2; shift 2
  run "$n" "$a" -- --user node --tmpfs /tmp $CERTS -v "$LAB/targets/express:/app:ro" -v "$LAB/targets/node:/node:ro" -w /app "$@"
}

# The certificate nginx gets a fixed address, for the "scanned by IP address" case.
docker run -d --name sfb2-ngx-cert --hostname ngx-cert --network $NET --ip $CERT_IP --network-alias ngx-cert --network-alias alias-cert \
  --read-only --security-opt no-new-privileges --cap-drop ALL $SRV_CAPS --tmpfs /var/cache/nginx --tmpfs /var/run --tmpfs /tmp $CERTS \
  -v "$LAB/targets/nginx/cert.conf:/etc/nginx/conf.d/default.conf:ro" $NGINX >/dev/null
apache sfb2-apache-cert cert.conf apache-cert
app sfb2-app-cert app-cert -e CERT=cert.pem $NODE node /node/cert-app.js
app sfb2-app-cert-full app-cert-full -e CERT=fullchain.pem $NODE node /node/cert-app.js
# Apps first: nginx resolves proxy_pass host names when it starts.
for v in vuln disable helmet pyish; do app "sfb2-app-ver-$v" "app-ver-$v" -e VARIANT=$v $NODE node app.js; done
ngx sfb2-ngx-ver version.conf ngx-ver
apache sfb2-apache-ver-vuln version-vuln.conf apache-ver-vuln
apache sfb2-apache-ver-fixed version-fixed.conf apache-ver-fixed
run sfb2-hang hang -- --user node -e PORTS=443,8443 -e BANNER_PORTS=9922 -v "$LAB/targets/hang:/h:ro" $NODE node /h/hang.js
sleep 4
for n in $NAMES; do
  [ "$(docker inspect -f '{{.State.Running}}' "$n")" = "true" ] || { echo "container $n is not running:"; docker logs "$n" 2>&1 | tail -5; exit 1; }
done

# Two clients: the nginx image (Debian, GNU coreutils, sed, grep, mawk) and BusyBox.
CLIENT_HARD="--network $NET --read-only --tmpfs /tmp --security-opt no-new-privileges --cap-drop ALL"
t() { # file test args...
  f=$1; shift
  for c in gnu busybox; do
    if [ $c = gnu ]; then img=$NGINX; dir=tests; else img=$BUSYBOX_CLIENT; dir=tests-busybox; fi
    { echo "\$ ${ENVS:+$ENVS }$*"; docker run --rm $CLIENT_HARD -v "$LAB/tests:/t:ro" -v "$WORK/certs:/c:ro" ${ENVS:-} $img sh "$@"; echo "exit $?"; echo; } >> "$OUT/$dir/$f" 2>&1 || true
  done
}
info() { # file title command (GNU client only, not a test)
  { echo "\$ $2"; docker run --rm $CLIENT_HARD -v "$WORK/certs:/c:ro" $NGINX sh -c "$3"; echo; } >> "$OUT/tests/$1" 2>&1 || true
}
rm -f "$OUT/tests/"*.txt "$OUT/tests-busybox/"*.txt

# 1. Certificate trust. The client trusts root A only.
ENVS="-e CAFILE=/c/trust-root.pem"
for p in 443 8443 9443 10443 11443 12443 13443 14443 15443 16443; do t cert.txt /t/cert-trust.sh ngx-cert:$p; done
t cert.txt /t/cert-trust.sh alias-cert:14443
t cert.txt /t/cert-trust.sh $CERT_IP:443
for p in 443 8443 9443; do t cert.txt /t/cert-trust.sh apache-cert:$p; done
t cert.txt /t/cert-trust.sh app-cert:8443
t cert.txt /t/cert-trust.sh app-cert-full:8443
t cert.txt /t/cert-trust.sh ngx-cert:80
t cert.txt /t/cert-trust.sh hang:443
t cert.txt /t/cert-trust.sh hang:9922
t cert.txt /t/cert-trust.sh no-such-host:443
t cert.txt /t/cert-trust.sh '[::1]:443'
ENVS="-e CAFILE=/c/no-such-file.pem"
t cert.txt /t/cert-trust.sh ngx-cert:443
# A client whose store already holds the intermediate (false-negative shape).
ENVS="-e CAFILE=/c/trust-root-and-intermediate.pem"
t cert.txt /t/cert-trust.sh ngx-cert:8443
t cert.txt /t/cert-trust.sh ngx-cert:443
# The client's own store, which does not know the lab root.
ENVS=""
t cert.txt /t/cert-trust.sh ngx-cert:443
info cert.txt 'naive check against the plain-HTTP port: openssl s_client ... | grep "Verify return code"' \
  'echo | timeout 10 openssl s_client -connect ngx-cert:80 -servername ngx-cert -CAfile /c/trust-root.pem 2>/dev/null | grep -E "Verify return code|Verification:"'
info cert.txt 'plain check with the intermediate in the client store, leaf-only server: openssl s_client ... | grep "Verify return code"' \
  'echo | timeout 10 openssl s_client -connect ngx-cert:8443 -servername ngx-cert -verify_hostname ngx-cert -CAfile /c/trust-root-and-intermediate.pem -no-CApath -no-CAstore 2>/dev/null | grep "Verify return code"'
for p in 8443 443; do
  info cert.txt "page section 2 command against ngx-cert:$p, root A trusted" \
    "echo | openssl s_client -connect ngx-cert:$p -servername ngx-cert -verify_hostname ngx-cert -CAfile /c/trust-root.pem -showcerts 2>/dev/null | grep -E '^ *[0-9]+ s:|Verify return code'"
done
info cert.txt 'curl against the leaf-only server, root A trusted' \
  'curl -sS -o /dev/null --max-time 10 --cacert /c/trust-root.pem https://ngx-cert:8443/ 2>&1; echo "curl exit $?"'
info cert.txt 'curl against the fixed server, root A trusted' \
  'curl -sS -o /dev/null -w "%{http_code}\n" --max-time 10 --cacert /c/trust-root.pem https://ngx-cert/ 2>&1; echo "curl exit $?"'

# 2. Version disclosure.
V=version.txt
t $V /t/version-disclosure.sh http://ngx-ver/
t $V /t/version-disclosure.sh http://ngx-ver:8080/
t $V /t/version-disclosure.sh http://ngx-ver:8081/
t $V /t/version-disclosure.sh http://ngx-ver:8082/
t $V /t/version-disclosure.sh http://ngx-ver:8083/
t $V /t/version-disclosure.sh http://ngx-ver:8084/ http://ngx-ver:8084/api/data
t $V /t/version-disclosure.sh http://ngx-ver:8084/
t $V /t/version-disclosure.sh http://ngx-ver:8085/
t $V /t/version-disclosure.sh http://ngx-ver:8086/
t $V /t/version-disclosure.sh http://ngx-ver:8087/
t $V /t/version-disclosure.sh https://ngx-ver:8443/
t $V /t/version-disclosure.sh https://ngx-ver/
t $V /t/version-disclosure.sh http://hang:443/
t $V /t/version-disclosure.sh http://hang:9922/
t $V /t/version-disclosure.sh http://no-such-host/
t $V /t/version-disclosure.sh ftp://ngx-ver/
t $V /t/version-disclosure.sh http://apache-ver-vuln/ http://apache-ver-vuln/app/ http://apache-ver-vuln/py/
t $V /t/version-disclosure.sh http://apache-ver-fixed/ http://apache-ver-fixed/app/
t $V /t/version-disclosure.sh http://apache-ver-fixed/py/
t $V /t/version-disclosure.sh http://apache-ver-fixed:8080/py/
for v in vuln disable helmet pyish; do t $V /t/version-disclosure.sh http://app-ver-$v:3000/ http://app-ver-$v:3000/api/data; done
# Added after the independent check (run 4): http:// to TLS ports, redirects, proxy_hide_header inheritance.
t $V /t/version-disclosure.sh http://ngx-ver:8444/
t $V /t/version-disclosure.sh http://ngx-ver:8443/
t $V /t/version-disclosure.sh http://ngx-ver:8088/
t $V /t/version-disclosure.sh http://ngx-ver:8088/ https://ngx-ver:8443/
t $V /t/version-disclosure.sh http://ngx-ver:8088/ https://ngx-ver:8444/
t $V /t/version-disclosure.sh http://ngx-ver:8089/ http://ngx-ver:8089/api/data
# Added after the release check (run 7): scheme-relative redirect, redirect to another path.
t $V /t/version-disclosure.sh http://ngx-ver:8090/
t $V /t/version-disclosure.sh http://ngx-ver:8090/ http://ngx-ver:80/
t $V /t/version-disclosure.sh http://ngx-ver:8091/
t $V /t/version-disclosure.sh http://ngx-ver:8091/ http://ngx-ver:8091/app/
info $V 'raw headers: nginx defaults, then server_tokens off' \
  'for p in 80 8080; do curl -sS -D - -o /dev/null --max-time 10 http://ngx-ver:$p/ | tr -d "\r" | grep -Ei "^(HTTP|server)"; done'
info $V 'error page body, nginx defaults' 'curl -sS --max-time 10 http://ngx-ver/no-such-page | grep -i center'

# Missing tools: each test with a PATH that lacks one tool it needs, against a vulnerable target.
notool() { # file missing-tool test args...
  f=$1; miss=$2; shift 2
  t "$f" -c "mkdir -p /tmp/p && for x in sh curl awk grep sed tr head tail sort mktemp openssl timeout cat rm mkdir; do [ \$x = $miss ] && continue; y=\$(command -v \$x) && ln -sf \$y /tmp/p/\$x; done; PATH=/tmp/p /bin/sh $*"
}
ENVS="-e CAFILE=/c/trust-root.pem"
notool tools.txt timeout /t/cert-trust.sh ngx-cert:8443
notool tools.txt openssl /t/cert-trust.sh ngx-cert:8443
notool tools.txt sort /t/cert-trust.sh ngx-cert:443
ENVS=""
notool tools.txt curl /t/version-disclosure.sh http://ngx-ver/
notool tools.txt awk /t/version-disclosure.sh http://ngx-ver/
notool tools.txt mktemp /t/version-disclosure.sh http://ngx-ver/

# Scanner: testssl.sh, server defaults (certificate section), lab root added as a CA.
for tgt in ngx-cert:443 ngx-cert:8443 ngx-cert:9443 ngx-cert:10443 ngx-cert:11443 ngx-cert:12443 ngx-cert:13443 ngx-cert:15443 apache-cert:8443; do
  f=$(echo "$tgt" | tr ':' '-')
  docker run --rm --network $NET -u "$(id -u):$(id -g)" -v "$OUT/testssl:/out" -v "$WORK/certs:/c:ro" $TESTSSL \
    --server-defaults --add-ca /c/trust-root.pem --quiet --color 0 --warnings off --jsonfile "/out/$f.json" "$tgt" > "$OUT/testssl/$f.txt" 2>&1 || true
done

# Scanner: nuclei 3.11.1 with seven pinned templates, no update checks, no template download.
# SSL_CERT_FILE makes the lab root the only trusted root for the Go TLS client.
nuc() { # outname args...
  f=$1; shift
  docker run --rm --network $NET -u "$(id -u):$(id -g)" -e HOME=/tmp -e SSL_CERT_FILE=/c/trust-root.pem -v "$WORK/certs:/c:ro" \
    -v "$WORK/nuclei-b2:/n:ro" -v "$OUT/nuclei:/out" $DEBIAN /n/nuclei -duc -ni -nc "$@" -jsonl -o "/out/$f.jsonl" > /dev/null 2> "$OUT/nuclei/$f.stderr" || true
}
for hp in ngx-cert:443 ngx-cert:8443 ngx-cert:9443 ngx-cert:10443 ngx-cert:11443 ngx-cert:12443 ngx-cert:13443 ngx-cert:14443 alias-cert:14443 ngx-cert:15443 ngx-cert:16443 apache-cert:8443; do
  nuc "ssl-$(echo "$hp" | tr ':' '-')" -silent -t /n/tpl/self-signed-ssl.yaml -t /n/tpl/untrusted-root-certificate.yaml -t /n/tpl/expired-ssl.yaml -t /n/tpl/mismatched-ssl-certificate.yaml -u "$hp"
done
for u in http://ngx-ver http://ngx-ver:8080 http://ngx-ver:8083 http://ngx-ver:8085 http://ngx-ver:8087 http://apache-ver-vuln http://apache-ver-fixed; do
  f=$(echo "$u" | sed 's#http://##; s#[:/]#-#g')
  nuc "http-$f" -silent -t /n/tpl/nginx-version.yaml -t /n/tpl/apache-detect.yaml -t /n/tpl/php-detect.yaml -u "$u"
done

# Scanner: ZAP baseline (spider plus passive rules, default threshold), JSON report per target.
for u in http://ngx-ver/ http://ngx-ver:8080/ http://ngx-ver:8081/ http://ngx-ver:8083/ http://apache-ver-fixed/py/ http://app-ver-vuln:3000/; do
  f=$(echo "$u" | sed 's#http://##; s#[:/]#-#g; s#-$##')
  docker run --rm --network $NET -u zap -v "$OUT/zap:/zap/wrk:rw" $ZAP \
    zap-baseline.py -t "$u" -m 1 -I -d -J "$f.json" > "$OUT/zap/$f.log" 2>&1 || true
done

{ docker exec sfb2-ngx-ver nginx -v 2>&1; docker exec sfb2-ngx-ver openssl version
  docker exec sfb2-apache-cert httpd -v | head -1
  docker exec sfb2-app-ver-vuln node -e 'for (const p of ["express","helmet"]) console.log(p, require("/app/node_modules/"+p+"/package.json").version); console.log("node", process.version)'
  docker run --rm --network none $BUSYBOX_CLIENT sh -c 'busybox | head -1; openssl version; curl --version | head -1'
  docker run --rm --network none $NGINX sh -c 'curl --version | head -1'
  docker run --rm --network none -e HOME=/tmp -u "$(id -u):$(id -g)" -v "$WORK/nuclei-b2:/n:ro" $DEBIAN /n/nuclei -version 2>&1 | grep -i 'engine version'
  docker run --rm --network none $TESTSSL --version 2>/dev/null | grep -Eo 'testssl.sh.{0,8}version [0-9.]+' | head -1
  grep -h -Eo 'pscanrules[^ ]*(release|beta|alpha)[^ ]*' "$OUT/zap/"*.log | sort -u | head -3
} > "$OUT/versions.txt" 2>&1 || true
echo "done: $OUT"
