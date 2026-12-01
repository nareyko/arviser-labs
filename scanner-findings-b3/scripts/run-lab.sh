#!/bin/sh
# Scanner-findings lab, batch 3: missing anti-clickjacking header (ZAP 10020 and related IDs).
# Starts the targets on an internal Docker network, runs the test from two clients (GNU tools
# and BusyBox), the negative and missing-tool cases and two scanners (ZAP baseline, nuclei),
# writes everything to $OUT, then removes the containers and the network it created.
#
# Images are pinned by digest. The BusyBox client is built locally from targets/client/Dockerfile.
# The nuclei 3.11.1 binary and the template http-missing-security-headers.yaml are in
# $WORK/nuclei-b3 (see README). node_modules is in targets/express (see README).
#
# The network is --internal: containers reach each other, nothing reaches outside, no port is
# published on the host. No container is privileged. Every container name starts with sfb3-.
# SCANNERS=0 skips ZAP and nuclei.
set -eu
LAB=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:?set WORK to a folder outside the repository}
OUT=${OUT:?set OUT to the run folder, for example results/2026-11-29/run-1}
SCANNERS=${SCANNERS:-1}
NET=sfb3
SUBNET=10.213.48.0/24
NGINX=nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9      # nginx:1.30.8
HTTPD=httpd@sha256:eef26a140e2817b6d9fa9b9eba883eb79b5a40032ca988503c8f7e40f90d0959      # httpd:2.4 (2.4.71)
NODE=node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee        # node:22-slim
DEBIAN=debian@sha256:734a72b3d6142a71993b4bc580ca01d8ca687f77a2c422d96a961d3376b179bc    # debian:bookworm-slim
ZAP=zaproxy/zap-stable@sha256:9624669db72f54d86c4b46a7064518bd9bf79d8c61a4c31befa9923489f328af  # 2.17.0
BUSYBOX_CLIENT=sfb3-busybox-client:local
mkdir -p "$OUT/tests" "$OUT/tests-busybox" "$OUT/nuclei" "$OUT/zap"
OUT=$(cd "$OUT" && pwd)   # docker -v needs an absolute path

# Self-signed certificate for the two HTTPS ports, generated per run, never committed.
rm -rf "$WORK/certs"; mkdir -p "$WORK/certs"
docker run --rm --network none -u "$(id -u):$(id -g)" -v "$WORK/certs:/c" $NGINX \
  openssl req -x509 -newkey rsa:2048 -nodes -days 2 -subj /CN=ngx-xfo -addext subjectAltName=DNS:ngx-xfo \
  -keyout /c/key.pem -out /c/cert.pem 2>/dev/null
chmod -R a+rX "$WORK/certs"

NAMES="sfb3-app-xfo-vuln sfb3-app-xfo-helmet sfb3-app-xfo-xfo sfb3-app-xfo-embed sfb3-app-xfo-signin sfb3-ngx-xfo sfb3-apache-xfo-vuln sfb3-apache-xfo-hdr sfb3-hang"
cleanup() {
  for n in $NAMES; do docker rm -f "$n" >/dev/null 2>&1 || true; done
  docker network rm $NET >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup
docker network create --internal --subnet $SUBNET $NET >/dev/null

HARD="--network $NET --read-only --security-opt no-new-privileges --cap-drop ALL"
SRV_CAPS="--cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add NET_BIND_SERVICE"
run() { # name alias -- docker args...
  n=$1; a=$2; shift 3
  docker run -d --name "$n" --hostname "${n#sfb3-}" $HARD --network-alias "$a" "$@" >/dev/null
}
# Apps first: nginx resolves proxy_pass host names when it starts.
for v in vuln helmet xfo embed signin; do
  run "sfb3-app-xfo-$v" "app-xfo-$v" -- --user node --tmpfs /tmp -v "$LAB/targets/express:/app:ro" -w /app -e VARIANT=$v $NODE node app.js
done
sleep 2
run sfb3-ngx-xfo ngx-xfo -- $SRV_CAPS --tmpfs /var/cache/nginx --tmpfs /var/run --tmpfs /tmp -v "$WORK/certs:/etc/ssl/site:ro" \
  -v "$LAB/targets/nginx/frame.conf:/etc/nginx/conf.d/default.conf:ro" $NGINX
for v in vuln hdr; do
  run "sfb3-apache-xfo-$v" "apache-xfo-$v" -- $SRV_CAPS --tmpfs /tmp --tmpfs /usr/local/apache2/logs \
    -v "$LAB/targets/apache/webroot:/srv/www:ro" -v "$LAB/targets/apache/frame.conf:/usr/local/apache2/conf/lab.conf:ro" \
    $HTTPD httpd-foreground -f /usr/local/apache2/conf/lab.conf -D $v
done
run sfb3-hang hang -- --user node -e PORTS=443 -e BANNER_PORTS=9922 -e FOLD_PORT=8085 -e QREDIR_PORT=8086 -v "$LAB/targets/hang:/h:ro" $NODE node /h/hang.js
sleep 4
for n in $NAMES; do
  [ "$(docker inspect -f '{{.State.Running}}' "$n")" = "true" ] || { echo "container $n is not running:"; docker logs "$n" 2>&1 | tail -5; exit 1; }
done
docker exec sfb3-ngx-xfo nginx -t > "$OUT/nginx-t.txt" 2>&1 || { cat "$OUT/nginx-t.txt"; exit 1; }
for v in vuln hdr; do docker exec sfb3-apache-xfo-$v httpd -t -f /usr/local/apache2/conf/lab.conf -D $v >> "$OUT/apache-t.txt" 2>&1 || { cat "$OUT/apache-t.txt"; exit 1; }; done

# Two clients: the nginx image (Debian, GNU coreutils, sed, grep, mawk) and BusyBox.
CLIENT_HARD="--network $NET --read-only --tmpfs /tmp --security-opt no-new-privileges --cap-drop ALL"
t() { # file test args...
  f=$1; shift
  for c in gnu busybox; do
    if [ $c = gnu ]; then img=$NGINX; dir=tests; else img=$BUSYBOX_CLIENT; dir=tests-busybox; fi
    { echo "\$ ${ENVS:+$ENVS }$*"; docker run --rm $CLIENT_HARD -v "$LAB/tests:/t:ro" ${ENVS:-} $img sh "$@"; echo "exit $?"; echo; } >> "$OUT/$dir/$f" 2>&1 || true
  done
}
info() { # file title command (GNU client only, not a test)
  { echo "\$ $2"; docker run --rm $CLIENT_HARD $NGINX sh -c "$3"; echo; } >> "$OUT/tests/$1" 2>&1 || true
}
rm -f "$OUT/tests/"*.txt "$OUT/tests-busybox/"*.txt
F=frame.txt
T=/t/frame-options.sh
ENVS=""
# nginx
t $F $T http://ngx-xfo/
t $F $T http://ngx-xfo:8080/
t $F $T http://ngx-xfo:8081/
t $F $T http://ngx-xfo:8081/ http://ngx-xfo:8081/app/
t $F $T http://ngx-xfo:8082/ http://ngx-xfo:8082/app/
t $F $T http://ngx-xfo:8083/
t $F $T http://ngx-xfo:8084/
t $F $T http://ngx-xfo:8085/
t $F $T http://ngx-xfo:8086/
t $F $T http://ngx-xfo:8087/
t $F $T http://ngx-xfo:8088/
t $F $T http://ngx-xfo:8089/
t $F $T http://ngx-xfo:8090/
t $F $T http://ngx-xfo:8091/ http://ngx-xfo:8091/x/
t $F $T http://ngx-xfo:8092/
t $F $T http://ngx-xfo:8093/
t $F $T http://ngx-xfo:8094/
t $F $T http://ngx-xfo:8095/
t $F $T http://ngx-xfo:8096/
t $F $T http://ngx-xfo:8097/
t $F $T http://ngx-xfo:8097/ http://ngx-xfo:8097/home/
t $F $T http://ngx-xfo:8098/
t $F $T http://ngx-xfo:8098/ https://ngx-xfo:8444/
t $F $T http://ngx-xfo:8099/missing
t $F $T http://ngx-xfo:8099/
t $F $T http://ngx-xfo:8100/
t $F $T https://ngx-xfo:8443/
t $F $T http://ngx-xfo:8443/
t $F $T https://ngx-xfo/
t $F $T http://ngx-xfo/data.json
# Apache
t $F $T http://apache-xfo-vuln/ http://apache-xfo-vuln/app/
t $F $T http://apache-xfo-hdr/
t $F $T http://apache-xfo-hdr/ http://apache-xfo-hdr/app/
t $F $T http://apache-xfo-hdr:8080/ http://apache-xfo-hdr:8080/app/
# Added after smoke-1: Apache in front of an app with its own CSP.
t $F $T http://apache-xfo-hdr:8081/app/
t $F $T http://apache-xfo-hdr:8082/app/
# Express
t $F $T http://app-xfo-vuln:3000/
t $F $T http://app-xfo-helmet:3000/
t $F $T http://app-xfo-xfo:3000/
t $F $T http://app-xfo-embed:3000/
t $F $T http://app-xfo-signin:3000/account
t $F $T http://app-xfo-signin:3000/account http://app-xfo-signin:3000/login
ENVS="-e COOKIE=sid=lab"
t $F $T http://app-xfo-signin:3000/account http://app-xfo-signin:3000/login
ENVS=""
# Added before run 4: redirect loops and a folded header.
t $F $T http://ngx-xfo:8101/
t $F $T http://ngx-xfo:8102/a http://ngx-xfo:8102/b
t $F $T http://hang:8085/
# Added before run 10: host wildcards, value sets, a query-only redirect.
t $F $T http://ngx-xfo:8104/
t $F $T http://ngx-xfo:8105/
t $F $T http://ngx-xfo:8106/
t $F $T http://ngx-xfo:8107/
t $F $T http://hang:8086/page
t $F $T http://hang:8086/page 'http://hang:8086/page?lang=en'
# Added before run 13: other schemes, wss:, a COOKIE without "=".
t $F $T http://ngx-xfo:8108/
t $F $T http://ngx-xfo:8109/
t $F $T http://ngx-xfo:8110/
ENVS="-e COOKIE=sid"
t $F $T http://app-xfo-signin:3000/account
ENVS=""
# Negative cases
t $F $T http://hang:443/
t $F $T http://hang:9922/
t $F $T http://no-such-host/
t $F $T ftp://ngx-xfo/
t $F $T

# Information probes (GNU client only): raw headers, and the one-line check most guides give.
info $F 'page section 2 command against ngx-xfo:80 and :8080' \
  'for p in 80 8080; do echo "-- $p"; curl -sS -D - -o /dev/null --max-time 10 http://ngx-xfo:$p/ | grep -iE "^(HTTP/|x-frame-options|content-security-policy)"; done'
info $F 'raw headers, Express helmet() defaults' \
  'curl -sS -D - -o /dev/null --max-time 10 http://app-xfo-helmet:3000/ | tr -d "\r" | grep -Ei "^(HTTP|x-frame-options|content-security-policy|cross-origin|strict-transport-security|referrer-policy|origin-agent|x-)"'
info $F 'http-level add_header (Strict-Transport-Security) on ngx-xfo 80, 8080, 8082 and 8082/app/' \
  'for u in http://ngx-xfo/ http://ngx-xfo:8080/ http://ngx-xfo:8082/ http://ngx-xfo:8082/app/; do echo "-- $u"; curl -sS -D - -o /dev/null --max-time 10 $u | tr -d "\r" | grep -Ei "^(HTTP|strict-transport-security|x-frame-options|content-security-policy|cache-control)"; done'
info $F 'raw folded header from hang:8085' \
  'curl -sS -D - -o /dev/null --max-time 10 http://hang:8085/ | tr -d "\r" | grep -Ei -A1 "^(HTTP|x-frame-options|content-security-policy)"'
info $F 'raw frame headers, 8083 (DENY plus frame-ancestors *), 8086 (two XFO), 8100 (two CSP)' \
  'for p in 8083 8086 8100; do echo "-- $p"; curl -sS -D - -o /dev/null --max-time 10 http://ngx-xfo:$p/ | tr -d "\r" | grep -Ei "^(HTTP|x-frame-options|content-security-policy)"; done'
info $F 'raw frame headers, Apache hdr /app/ on 80, 8080, 8081 and 8082' \
  'for p in 80 8080 8081 8082; do echo "-- $p"; curl -sS -D - -o /dev/null --max-time 10 http://apache-xfo-hdr:$p/app/ | tr -d "\r" | grep -Ei "^(HTTP|x-frame-options|content-security-policy)"; done'
info $F 'one-line check: curl -sI URL | grep -i x-frame-options, against 8083, 8097, 8098 and 8099/missing' \
  'for u in http://ngx-xfo:8083/ http://ngx-xfo:8097/ http://ngx-xfo:8098/ http://ngx-xfo:8099/missing; do echo "-- $u"; curl -sI --max-time 10 $u | tr -d "\r" | grep -i x-frame-options; done'

# Missing tools: the test with a PATH that lacks one tool it needs, against the vulnerable target.
notool() { # file missing-tool test args...
  f=$1; miss=$2; shift 2
  t "$f" -c "mkdir -p /tmp/p && for x in sh curl awk grep sed tr head tail mktemp cat rm mkdir; do [ \$x = $miss ] && continue; y=\$(command -v \$x) && ln -sf \$y /tmp/p/\$x; done; PATH=/tmp/p /bin/sh $*"
}
for m in curl awk grep sed tail mktemp; do notool tools.txt $m $T http://ngx-xfo/; done

if [ "$SCANNERS" = 1 ]; then
  # nuclei 3.11.1 with one pinned template, no update checks, no template download.
  for u in http://ngx-xfo http://ngx-xfo:8080 http://ngx-xfo:8081 http://ngx-xfo:8083 http://ngx-xfo:8085 http://ngx-xfo:8088 \
           http://ngx-xfo:8094 http://ngx-xfo:8097 http://ngx-xfo:8098 http://ngx-xfo:8099 http://app-xfo-helmet:3000; do
    f=$(echo "$u" | sed 's#http://##; s#[:/]#-#g')
    docker run --rm --network $NET -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$WORK/nuclei-b3:/n:ro" -v "$OUT/nuclei:/out" $DEBIAN \
      /n/nuclei -duc -ni -nc -silent -t /n/tpl/http-missing-security-headers.yaml -u "$u" -jsonl -o "/out/$f.jsonl" > /dev/null 2> "$OUT/nuclei/$f.stderr" || true
  done
  # ZAP baseline (spider plus passive rules, default threshold), JSON report per target.
  for u in http://ngx-xfo/ http://ngx-xfo:8080/ http://ngx-xfo:8081/ http://ngx-xfo:8083/ http://ngx-xfo:8084/ http://ngx-xfo:8085/ \
           http://ngx-xfo:8086/ http://ngx-xfo:8088/ http://ngx-xfo:8090/ http://ngx-xfo:8094/ http://ngx-xfo:8097/ http://ngx-xfo:8099/ \
           http://apache-xfo-hdr/ http://app-xfo-vuln:3000/; do
    f=$(echo "$u" | sed 's#http://##; s#[:/]#-#g; s#-$##')
    docker run --rm --network $NET -u zap -v "$OUT/zap:/zap/wrk:rw" $ZAP \
      zap-baseline.py -t "$u" -m 1 -I -d -J "$f.json" > "$OUT/zap/$f.log" 2>&1 || true
  done
fi

{ docker exec sfb3-ngx-xfo nginx -v 2>&1; docker exec sfb3-ngx-xfo openssl version
  docker exec sfb3-apache-xfo-hdr httpd -v | head -1
  docker exec sfb3-app-xfo-vuln node -e 'for (const p of ["express","helmet"]) console.log(p, require("/app/node_modules/"+p+"/package.json").version); console.log("node", process.version)'
  docker run --rm --network none $BUSYBOX_CLIENT sh -c 'busybox | head -1; curl --version | head -1'
  docker run --rm --network none $NGINX sh -c 'curl --version | head -1; awk -W version 2>&1 | head -1; sed --version | head -1; grep --version | head -1'
  if [ "$SCANNERS" = 1 ]; then
    docker run --rm --network none -e HOME=/tmp -u "$(id -u):$(id -g)" -v "$WORK/nuclei-b3:/n:ro" $DEBIAN /n/nuclei -version 2>&1 | grep -i 'engine version'
    grep -h -Eo 'pscanrules[^ ]*(release|beta|alpha)[^ ]*' "$OUT/zap/"*.log | sort -u | head -3
  fi
} > "$OUT/versions.txt" 2>&1 || true
echo "done: $OUT"
