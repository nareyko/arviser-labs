#!/bin/sh
# Ad-hoc check after runs 1 to 3: why nuclei reports nothing on ngx-xfo:8098 (http:// redirect to
# an HTTPS port without the header). Runs nuclei with -debug against 8098, and against 8444 directly.
# Same isolation as run-lab.sh; container names start with sfb3-adhoc-. Writes to $OUT.
set -eu
LAB=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:?}; OUT=${OUT:?}; mkdir -p "$OUT"; OUT=$(cd "$OUT" && pwd)
NGINX=nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9
NODE=node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee
DEBIAN=debian@sha256:734a72b3d6142a71993b4bc580ca01d8ca687f77a2c422d96a961d3376b179bc
NET=sfb3-adhoc
NAMES="sfb3-adhoc-app-xfo sfb3-adhoc-app-embed sfb3-adhoc-ngx"
cleanup() { for n in $NAMES; do docker rm -f "$n" >/dev/null 2>&1 || true; done; docker network rm $NET >/dev/null 2>&1 || true; }
trap cleanup EXIT; cleanup
docker network create --internal --subnet 10.213.49.0/24 $NET >/dev/null
HARD="--network $NET --read-only --security-opt no-new-privileges --cap-drop ALL"
docker run -d --name sfb3-adhoc-app-xfo $HARD --network-alias app-xfo-xfo --user node --tmpfs /tmp -v "$LAB/targets/express:/app:ro" -w /app -e VARIANT=xfo $NODE node app.js >/dev/null
docker run -d --name sfb3-adhoc-app-embed $HARD --network-alias app-xfo-embed --user node --tmpfs /tmp -v "$LAB/targets/express:/app:ro" -w /app -e VARIANT=embed $NODE node app.js >/dev/null
sleep 2
docker run -d --name sfb3-adhoc-ngx $HARD --network-alias ngx-xfo --cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add NET_BIND_SERVICE \
  --tmpfs /var/cache/nginx --tmpfs /var/run --tmpfs /tmp -v "$WORK/certs:/etc/ssl/site:ro" -v "$LAB/targets/nginx/frame.conf:/etc/nginx/conf.d/default.conf:ro" $NGINX >/dev/null
sleep 3
for u in http://ngx-xfo:8098 https://ngx-xfo:8444 http://ngx-xfo:8097; do
  f=$(echo "$u" | sed 's#https*://##; s#[:/]#-#g')
  docker run --rm --network $NET -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$WORK/nuclei-b3:/n:ro" -v "$OUT:/out" $DEBIAN \
    /n/nuclei -duc -ni -nc -debug -t /n/tpl/http-missing-security-headers.yaml -u "$u" -jsonl -o "/out/$f.jsonl" > "$OUT/$f.debug.txt" 2>&1 || true
done
echo "done: $OUT"
