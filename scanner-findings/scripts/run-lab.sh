#!/bin/sh
# Scanner-findings lab: start the targets on an internal Docker network, run the five tests
# (with two clients: GNU tools and BusyBox), the negative cases and three scanners against
# vulnerable and fixed variants, write everything to $OUT, then stop.
#
# All images are pinned by digest (below). The BusyBox client is built locally from
# targets/client/Dockerfile (alpine pinned by digest) before the run; see README.
# The nuclei 3.11.1 binary and three templates are in $WORK/nuclei (see README);
# node_modules is installed in targets/express.
#
# The network is created with --internal: containers reach each other, nothing reaches outside,
# no port is published on the host. No container is privileged.
set -eu
LAB=$(cd "$(dirname "$0")/.." && pwd)
WORK=${WORK:?set WORK to a folder outside the repository}
OUT=${OUT:-$LAB/results/$(date -u +%Y-%m-%d)}
NET=sflab
NGINX=nginx@sha256:755983e0e0e568e4c86297cc91485d7a6f9fb73e42d8a19cdba3eac9e8b8cfc9      # nginx:1.30.8
HTTPD=httpd@sha256:eef26a140e2817b6d9fa9b9eba883eb79b5a40032ca988503c8f7e40f90d0959      # httpd:2.4 (2.4.71)
NODE=node@sha256:e9f565d32859f0cbfb52125eafe8be39390f24dac302dc3cdf566e8ba3ab21ee        # node:22-slim
DEBIAN=debian@sha256:734a72b3d6142a71993b4bc580ca01d8ca687f77a2c422d96a961d3376b179bc    # debian:bookworm-slim
TESTSSL=ghcr.io/testssl/testssl.sh@sha256:c24449ff42391fede3aa4d6f24cb00bfdbd53784625750f03fc20c7fcbc63711  # 3.2.5
ZAP=zaproxy/zap-stable@sha256:9624669db72f54d86c4b46a7064518bd9bf79d8c61a4c31befa9923489f328af  # 2.17.0
BUSYBOX_CLIENT=sflab-busybox-client:local
mkdir -p "$OUT/tests" "$OUT/tests-busybox" "$OUT/testssl" "$OUT/nuclei" "$OUT/zap" "$WORK/certs"

# Self-signed certificate for the lab names, generated per run, never committed.
if [ ! -f "$WORK/certs/lab.key" ]; then
  docker run --rm --network none -u "$(id -u):$(id -g)" -v "$WORK/certs:/c" $NGINX \
    openssl req -x509 -newkey rsa:2048 -nodes -days 7 -subj /CN=lab.test \
      -addext "subjectAltName=DNS:ngx-vuln,DNS:ngx-fixed,DNS:ngx-traps,DNS:ngx-proxy,DNS:app-vuln,DNS:app-fixed,DNS:apache" \
      -keyout /c/lab.key -out /c/lab.crt 2>/dev/null
  chmod 644 "$WORK/certs/lab.key"
fi

# Web roots. www: site plus a fake repository (fake credential, no real token format).
# spa: no repository. half: repository with .git/config deleted, HEAD and refs left.
rm -rf "$WORK/www" "$WORK/spa" "$WORK/half" "$WORK/crlf"
mkdir -p "$WORK/www/.git/refs/heads" "$WORK/spa" "$WORK/half/.git/refs/heads" "$WORK/crlf/.git"
for d in www spa half crlf; do cp "$LAB/targets/nginx/webroot/index.html" "$WORK/$d/"; done
printf 'ref: refs/heads/main\n' > "$WORK/www/.git/HEAD"
cat > "$WORK/www/.git/config" <<'EOF'
[core]
	repositoryformatversion = 0
	filemode = true
	bare = false
[remote "origin"]
	url = https://lab-user:lab-token-not-real@git.example.test/lab/site.git
	fetch = +refs/heads/*:refs/remotes/origin/*
[branch "main"]
	remote = origin
	merge = refs/heads/main
EOF
printf '0123456789abcdef0123456789abcdef01234567\n' > "$WORK/www/.git/refs/heads/main"
# index (binary, "DIRC" magic, version 2, zero entries), reflog, packed refs, default description
mkdir -p "$WORK/www/.git/logs"
printf 'DIRC\000\000\000\002\000\000\000\000' > "$WORK/www/.git/index"
printf '0000000000000000000000000000000000000000 0123456789abcdef0123456789abcdef01234567 Lab User <lab@example.test> 1764100000 +0000\tclone: from git.example.test\n' > "$WORK/www/.git/logs/HEAD"
printf '# pack-refs with: peeled fully-peeled sorted\n0123456789abcdef0123456789abcdef01234567 refs/heads/main\n' > "$WORK/www/.git/packed-refs"
printf "Unnamed repository; edit this file 'description' to name the repository.\n" > "$WORK/www/.git/description"
printf '0123456789abcdef0123456789abcdef01234567\r\n' > "$WORK/crlf/.git/HEAD"
cp "$WORK/www/.git/HEAD" "$WORK/half/.git/HEAD"; cp "$WORK/www/.git/refs/heads/main" "$WORK/half/.git/refs/heads/main"
chmod -R a+rX "$WORK/www" "$WORK/spa" "$WORK/half" "$WORK/crlf" "$WORK/certs"

NAMES="ngx-vuln ngx-fixed ngx-traps ngx-proxy apache hang app-vuln app-fixed app-nosub app-plain app-securecookie app-partial app-reflect app-sso app-corsstar app-helmet app-session-notrust app-session-trust"
cleanup() {
  for n in $NAMES; do docker rm -f "$n" >/dev/null 2>&1 || true; done
  docker network rm $NET >/dev/null 2>&1 || true
}
trap cleanup EXIT
cleanup
docker network create --internal $NET >/dev/null

HARD="--network $NET --read-only --security-opt no-new-privileges --cap-drop ALL"
SRV_CAPS="--cap-add CHOWN --cap-add SETUID --cap-add SETGID --cap-add NET_BIND_SERVICE"
MOUNTS() { echo "-v $WORK/certs:/certs:ro -v $WORK/www:/srv/www:ro -v $WORK/spa:/srv/spa:ro -v $WORK/half:/srv/half:ro -v $WORK/crlf:/srv/crlf:ro"; }
ngx() { # name conf
  docker run -d --name "$1" --hostname "$1" $HARD $SRV_CAPS --tmpfs /var/cache/nginx --tmpfs /var/run --tmpfs /tmp \
    $(MOUNTS) -v "$LAB/targets/nginx/$2:/etc/nginx/conf.d/default.conf:ro" $NGINX >/dev/null
}
app() { # name env...
  n=$1; shift
  docker run -d --name "$n" --hostname "$n" $HARD --user node --tmpfs /tmp \
    -v "$LAB/targets/express:/app:ro" -v "$WORK/certs:/certs:ro" -w /app "$@" $NODE node app.js >/dev/null
}
app app-vuln -e VARIANT=vuln -e TLS=1 -e PORT=8443
app app-fixed -e VARIANT=fixed -e TLS=1 -e PORT=8443
app app-partial -e VARIANT=partial -e TLS=1 -e PORT=8443
app app-nosub -e VARIANT=nosub -e TLS=1 -e PORT=8443
app app-securecookie -e VARIANT=securecookie
app app-reflect -e VARIANT=reflect -e TLS=1 -e PORT=8443
app app-plain -e VARIANT=plain
app app-sso -e VARIANT=sso
app app-corsstar -e VARIANT=corsstar
app app-helmet -e VARIANT=helmet
app app-session-notrust -e VARIANT=session
app app-session-trust -e VARIANT=session -e TRUST_PROXY=1
docker run -d --name hang --hostname hang $HARD --user node -e PORTS=443,8443 \
  -v "$LAB/targets/hang:/h:ro" $NODE node /h/hang.js >/dev/null
ngx ngx-vuln vuln.conf
ngx ngx-fixed fixed.conf
ngx ngx-traps traps.conf
ngx ngx-proxy proxy.conf
docker run -d --name apache --hostname apache $HARD $SRV_CAPS --tmpfs /tmp --tmpfs /usr/local/apache2/logs \
  $(MOUNTS) -v "$LAB/targets/apache/lab.conf:/usr/local/apache2/conf/lab.conf:ro" $HTTPD \
  httpd-foreground -f /usr/local/apache2/conf/lab.conf >/dev/null
sleep 4
for n in $NAMES; do
  [ "$(docker inspect -f '{{.State.Running}}' "$n")" = "true" ] || { echo "container $n is not running:"; docker logs "$n" 2>&1 | tail -5; exit 1; }
done

# Two clients for the tests: the nginx image (Debian, GNU coreutils, sed, grep) and BusyBox.
t() { # file test args...
  f=$1; shift
  for c in gnu busybox; do
    if [ $c = gnu ]; then img=$NGINX; dir=tests; else img=$BUSYBOX_CLIENT; dir=tests-busybox; fi
    { echo "\$ ${ENVS:+$ENVS }$*"; docker run --rm --network $NET -v "$LAB/tests:/t:ro" ${ENVS:-} $img sh "$@"; echo "exit $?"; echo; } >> "$OUT/$dir/$f" 2>&1 || true
  done
}
rm -f "$OUT/tests/"*.txt "$OUT/tests-busybox/"*.txt

# 1. TLS 1.0 and 1.1
t tls.txt /t/tls-old-versions.sh ngx-vuln:443
t tls.txt /t/tls-old-versions.sh ngx-fixed:443
t tls.txt /t/tls-old-versions.sh ngx-traps:443
t tls.txt /t/tls-old-versions.sh ngx-traps:11443
t tls.txt /t/tls-old-versions.sh ngx-traps:17443
t tls.txt /t/tls-old-versions.sh app-vuln:8443
t tls.txt /t/tls-old-versions.sh apache:443
t tls.txt /t/tls-old-versions.sh apache:8443
t tls.txt /t/tls-old-versions.sh ngx-fixed:80
t tls.txt /t/tls-old-versions.sh hang:443
t tls.txt /t/tls-old-versions.sh no-such-host:443
{ echo '$ openssl s_client -connect ngx-vuln:443 -tls1 (client default security level)';
  docker run --rm --network $NET $NGINX sh -c 'echo | timeout 10 openssl s_client -connect ngx-vuln:443 -tls1 2>&1 | grep -Ei "no protocols available|Cipher" | head -3'; echo; } >> "$OUT/tests/tls.txt" 2>&1 || true

# 2. HSTS
t hsts.txt /t/hsts.sh https://ngx-vuln/ https://ngx-vuln/api/data
t hsts.txt /t/hsts.sh https://ngx-fixed/ https://ngx-fixed/api/data https://ngx-fixed/login https://ngx-fixed/no-such-page
t hsts.txt /t/hsts.sh https://ngx-traps:8443/ https://ngx-traps:8443/app/
t hsts.txt /t/hsts.sh https://ngx-traps:12443/
t hsts.txt /t/hsts.sh https://ngx-traps:13443/
for p in 18443 19443 20443 21443 22443 23443 24443 33443 34443 37443; do t hsts.txt /t/hsts.sh https://ngx-traps:$p/; done
t hsts.txt /t/hsts.sh http://ngx-traps:8080/
t hsts.txt /t/hsts.sh https://app-nosub:8443/
t hsts.txt /t/hsts.sh https://ngx-proxy:14443/
t hsts.txt /t/hsts.sh https://ngx-proxy:15443/
t hsts.txt /t/hsts.sh https://app-vuln:8443/
t hsts.txt /t/hsts.sh https://app-fixed:8443/
t hsts.txt /t/hsts.sh https://apache/ https://apache/helmet/ https://apache/no-such-page
t hsts.txt /t/hsts.sh https://apache:8443/helmet/
t hsts.txt /t/hsts.sh https://hang:8443/
{ echo '$ curl -sI http://ngx-fixed/ (plain HTTP redirect)'; docker run --rm --network $NET $NGINX curl -sI --max-time 10 http://ngx-fixed/ | tr -d '\r' | grep -Ei '^(HTTP|location|strict)'; echo; } >> "$OUT/tests/hsts.txt" 2>&1 || true

# 3. CORS (ZAP 10098)
t cors.txt /t/cors.sh https://ngx-vuln/api/data https://app.example.com
t cors.txt /t/cors.sh https://ngx-fixed/api/data https://app.example.com
t cors.txt /t/cors.sh https://app-vuln:8443/api/data https://app.example.com
t cors.txt /t/cors.sh https://app-fixed:8443/api/data https://app.example.com
t cors.txt /t/cors.sh https://app-reflect:8443/api/data https://app.example.com
t cors.txt /t/cors.sh https://ngx-proxy:10443/api/data https://app.example.com
t cors.txt /t/cors.sh https://ngx-proxy:11443/api/data https://app.example.com
for p in 27443 28443 29443 30443 31443; do t cors.txt /t/cors.sh https://ngx-traps:$p/api/data https://app.example.com; done
t cors.txt /t/cors.sh https://hang:8443/api/data

# 4. .git exposure
t git.txt /t/git-exposure.sh https://ngx-vuln
t git.txt /t/git-exposure.sh https://ngx-fixed
t git.txt /t/git-exposure.sh https://ngx-traps:9443
t git.txt /t/git-exposure.sh https://ngx-traps:10443
t git.txt /t/git-exposure.sh https://ngx-traps:14443
t git.txt /t/git-exposure.sh https://ngx-traps:15443
t git.txt /t/git-exposure.sh https://ngx-traps:15443/static
t git.txt /t/git-exposure.sh https://ngx-traps:16443/static
t git.txt /t/git-exposure.sh https://ngx-traps:25443
t git.txt /t/git-exposure.sh https://ngx-traps:26443
t git.txt /t/git-exposure.sh https://ngx-traps:35443
t git.txt /t/git-exposure.sh https://ngx-traps:36443
t git.txt /t/git-exposure.sh https://apache
t git.txt /t/git-exposure.sh https://apache:8443
t git.txt /t/git-exposure.sh https://hang:8443

# 5. Cookies
t cookie.txt /t/cookie-flags.sh https://ngx-vuln/login
t cookie.txt /t/cookie-flags.sh https://ngx-fixed/login
t cookie.txt /t/cookie-flags.sh https://app-vuln:8443/login
t cookie.txt /t/cookie-flags.sh https://app-fixed:8443/login
t cookie.txt /t/cookie-flags.sh https://app-partial:8443/login
t cookie.txt /t/cookie-flags.sh https://ngx-proxy:9443/login
t cookie.txt /t/cookie-flags.sh https://ngx-proxy/login
t cookie.txt /t/cookie-flags.sh https://ngx-proxy:8443/login
ENVS="-e SAMESITE_NONE=sso"
t cookie.txt /t/cookie-flags.sh https://ngx-proxy:12443/login
t cookie.txt /t/cookie-flags.sh https://ngx-proxy:13443/login
ENVS=""
t cookie.txt /t/cookie-flags.sh https://apache/app/login
t cookie.txt /t/cookie-flags.sh https://apache/secure-app/login
t cookie.txt /t/cookie-flags.sh https://apache:9443/secure-app/login
t cookie.txt /t/cookie-flags.sh https://ngx-traps:32443/ok
t cookie.txt /t/cookie-flags.sh https://ngx-traps:32443/bad
t cookie.txt /t/cookie-flags.sh https://apache:8443/app/login
t cookie.txt /t/cookie-flags.sh https://hang:8443/login

# Missing tools (R3-1): each HTTP test runs with a PATH that lacks one tool it needs, against a
# vulnerable target. Every run must exit 2 ("not tested"), never 0. The PATH holds links to the
# client's own tools minus the one removed.
notool() { # file missing-tool test args...
  f=$1; miss=$2; shift 2
  t "$f" -c "mkdir -p /tmp/p && for x in sh curl awk grep sed tr head tail cat dd cmp mkdir rm timeout openssl; do [ \$x = $miss ] && continue; y=\$(command -v \$x) && ln -sf \$y /tmp/p/\$x; done; PATH=/tmp/p /bin/sh $*"
}
notool tools.txt awk /t/cors.sh https://ngx-vuln/api/data
notool tools.txt awk /t/hsts.sh https://ngx-vuln/
notool tools.txt awk /t/cookie-flags.sh https://ngx-vuln/login
notool tools.txt cmp /t/git-exposure.sh https://ngx-vuln
notool tools.txt dd /t/git-exposure.sh https://ngx-vuln
notool tools.txt curl /t/hsts.sh https://ngx-vuln/
notool tools.txt timeout /t/tls-old-versions.sh ngx-vuln:443

# Scanner: testssl.sh, protocols only.
for tgt in ngx-vuln:443 ngx-fixed:443 ngx-traps:443 ngx-traps:11443 ngx-traps:17443 apache:443 apache:8443; do
  f=$(echo "$tgt" | tr ':' '-')
  docker run --rm --network $NET -u "$(id -u):$(id -g)" -v "$OUT/testssl:/out" $TESTSSL \
    --protocols --quiet --color 0 --warnings off --jsonfile "/out/$f.json" "$tgt" > "$OUT/testssl/$f.txt" 2>&1 || true
done

# Scanner: nuclei 3.11.1 with three pinned templates, no update checks, no template download.
# HTTP templates get a URL. The ssl template gets host:port. One run with a URL without a port
# keeps its full -debug output, the evidence for the "URL without a port" pitfall.
nuc() { # outname args...
  f=$1; shift
  docker run --rm --network $NET -u "$(id -u):$(id -g)" -e HOME=/tmp -v "$WORK/nuclei:/n:ro" -v "$OUT/nuclei:/out" \
    $DEBIAN /n/nuclei -duc -ni -nc "$@" -jsonl -o "/out/$f.jsonl" > /dev/null 2> "$OUT/nuclei/$f.stderr" || true
}
for u in https://ngx-vuln https://ngx-fixed https://ngx-traps:9443 https://ngx-traps:10443 https://ngx-traps:14443 https://ngx-traps:15443/static https://ngx-traps:25443 https://ngx-traps:8443/app/; do
  f=$(echo "$u" | sed 's#https://##; s#[:/]#-#g; s#-$##')
  nuc "http-$f" -silent -t /n/tpl/git-config.yaml -t /n/tpl/http-missing-security-headers.yaml -u "$u"
done
for hp in ngx-vuln:443 ngx-fixed:443 ngx-traps:443 ngx-traps:11443 ngx-traps:17443 app-vuln:8443 apache:443 apache:8443; do
  nuc "tls-$(echo "$hp" | tr ':' '-')" -silent -t /n/tpl/deprecated-tls.yaml -u "$hp"
done
nuc tls-url-without-port-ngx-vuln-debug -debug -t /n/tpl/deprecated-tls.yaml -u https://ngx-vuln
nuc tls-url-with-port-ngx-vuln-debug -debug -t /n/tpl/deprecated-tls.yaml -u https://ngx-vuln:443

# Scanner: ZAP baseline (spider plus passive rules), JSON report per target.
for u in https://ngx-vuln/ https://ngx-fixed/ https://app-vuln:8443/ https://app-fixed:8443/; do
  f=$(echo "$u" | sed 's#https://##; s#[:/]#-#g; s#-$##')
  docker run --rm --network $NET -u zap -v "$OUT/zap:/zap/wrk:rw" $ZAP \
    zap-baseline.py -t "$u" -m 1 -I -d -J "$f.json" > "$OUT/zap/$f.log" 2>&1 || true
done

{ docker exec ngx-vuln nginx -v 2>&1; docker exec ngx-vuln openssl version
  docker exec apache httpd -v | head -1; docker exec apache sh -c 'openssl version 2>/dev/null || true'
  docker exec app-vuln node -e 'for (const p of ["express","cors","helmet","express-session"]) console.log(p, require("/app/node_modules/"+p+"/package.json").version); console.log("node", process.version)'
  docker run --rm --network none $BUSYBOX_CLIENT sh -c 'busybox | head -1; openssl version; curl --version | head -1'
  docker run --rm --network none -e HOME=/tmp -u "$(id -u):$(id -g)" -v "$WORK/nuclei:/n:ro" $DEBIAN /n/nuclei -version 2>&1 | grep -i 'engine version'
  docker run --rm --network none $TESTSSL --version 2>/dev/null | grep -Eo 'testssl.sh.{0,8}version [0-9.]+' | head -1
  grep -h -Eo 'pscanrules[^ ]*(release|beta|alpha)[^ ]*' "$OUT/zap/"*.log | sort -u | head -3
} > "$OUT/versions.txt" 2>&1 || true
echo "done: $OUT"
