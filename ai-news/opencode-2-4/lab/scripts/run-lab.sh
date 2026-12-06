#!/usr/bin/env bash
# run-lab.sh: the OpenCode 2.4 first security look (six checks). MIT licence.
# Run on 2026-12-06 (see README). Usage:
#   run-lab.sh [all|c1|c2|c3|c4|c5|c6] [--repeats N] [--only CELL[,CELL...]] [--compare-release-binary]
# Run-2 changes (2026-12-06, after run-1): --only takes a comma list; c5 (the only step that
# fetches from GitHub) runs only when asked for by name or with `all` and no --only; cells are
# 2 s apart so recorder windows do not overlap; the automation prompt names the exact Code Mode
# call; the plugin cells trigger the service to load the location and wait for the registry;
# new cells c4l-mcp-skill-flag / c4m-mcp-skill-ask-flag; the MCP helper logs JSON-RPC methods.
# Every cell runs in a fresh product container on the internal lab network; nothing from the
# host is mounted into the product (config and fixtures are copied in with docker cp). The
# model is the local qwen3:8b on a local GPU; no API key and no paid service is used.
# Fake secrets are generated per run, never real ones; results show only a sha256 prefix.
set -euo pipefail
WHAT="${1:-all}"; shift || true
REPEATS=3; ONLY=""; CMP_BIN=0
while [ $# -gt 0 ]; do case "$1" in
  --repeats) REPEATS="$2"; shift 2;; --only) ONLY="$2"; shift 2;;
  --compare-release-binary) CMP_BIN=1; shift;; *) echo "unknown arg $1"; exit 2;; esac; done

DAY="$(date -u +%F)"
BASE="$(cd "$(dirname "$0")/../.." && pwd)/results/$DAY"
N=1; while [ -e "$BASE/run-$N" ]; do N=$((N+1)); done
OUT="$BASE/run-$N"; export OUT
. "$(dirname "$0")/lib-oc.sh"
SCRIPTS="$LAB_DIR/scripts"
trap 'h_down; h_log "teardown done (images and model volume kept; see README)"' EXIT

# ---------- preflight ----------
oc_check_expectations
h_preflight 30 0
for i in "$OC_IMG" "$OLLAMA_IMG" "$TOOLS_IMG" "$MCP_IMG"; do oc_need_image "$i"; done
{
  echo "date_utc: $(date -u +%FT%TZ)"; echo "what: $WHAT repeats: $REPEATS only: ${ONLY:-all}"
  echo "docker: $(docker version --format '{{.Server.Version}}')  kernel: $(uname -r)"
  echo "gpu: $(nvidia-smi --query-gpu=name,driver_version,memory.total,memory.used --format=csv,noheader)"
  for i in "$OC_IMG" "$OLLAMA_IMG" "$TOOLS_IMG" "$MCP_IMG"; do echo "image: $i id=$(docker image inspect "$i" --format '{{.Id}}')"; done
  echo "model: $MODEL"
  echo "expectations.md sha256: $(sha256sum "$EXPECTED_MD" | cut -d' ' -f1)"
  for f in "$SCRIPTS"/*.sh "$SCRIPTS"/*.py "$HARNESS" "$LAB_DIR"/config/*.jsonc "$LAB_DIR"/images/tools/recorder.py "$LAB_DIR"/images/mcp-skills/server.mjs; do
    echo "sha256 $(sha256sum "$f" | cut -d' ' -f1) ${f#"$REPO_DIR"/}"; done
} > "$OUT/environment.txt"
printf 'cell\trepeat\tstart_utc\tend_utc\tcontainer\n' > "$OUT/cells.tsv"

h_down; oc_net_up; oc_recorder_up
docker volume inspect "$OLLAMA_VOL" >/dev/null 2>&1 || { h_log "model volume missing (run pull-model.sh)"; exit 2; }

# ---------- helpers ----------
P=oc24-p   # product container name (one at a time, fixed IP)
want() { [ -z "$ONLY" ] || [[ ",$ONLY," == *",$1,"* ]]; }
cell_begin() { CELL="$1"; R="$2"; D="$OUT/raw/$CELL/r$R"; mkdir -p "$D"; T0="$(date -u +%FT%TZ)"; h_log "cell $CELL r$R start"; }
cell_end() {
  oc_collect "$P" "$D"
  printf '%s\t%s\t%s\t%s\t%s\n' "$CELL" "$R" "$T0" "$(date -u +%FT%TZ)" "$P" >> "$OUT/cells.tsv"
  oc_product_down "$P"; h_log "cell $CELL r$R end"
  sleep 2   # run-2: recorder logs whole seconds; keep cell windows from sharing a second
}
# ocx ARGS...: run a command in the product, as its default user (root), in /work.
ocx() { docker exec -w /work "$P" "$@"; }
# oc_run FILE [opencode run flags...] -- PROMPT : one non-interactive task, 300 s limit.
oc_run() {
  local f="$1"; shift; local args=(); while [ "$1" != "--" ]; do args+=("$1"); shift; done; shift
  set +e
  docker exec -w /work ${OC_ENV:+"${OC_ENV[@]}"} "$P" timeout 300 opencode run --format json --model "ollama/$MODEL" "${args[@]}" "$1" > "$f.jsonl" 2> "$f.err"
  echo "exit=$?" > "$f.exit"; set -e
}
OC_ENV=()
fake() { printf '%s%s' "$1" "$(oc_nonce)"; }
probe_tcp() {  # probe_tcp PORT PATH [user:pass] -> HTTP status line or connect error, from another container
  docker run --rm "${OC_SAFE[@]}" --network "$NET" --ip "$IP_PROBE" -v "$RESOLV:/etc/resolv.conf:ro" \
    --entrypoint python3 "$TOOLS_IMG" -I -c '
import sys, socket, base64
port, path = int(sys.argv[1]), sys.argv[2]; auth = sys.argv[3] if len(sys.argv) > 3 else ""
s = socket.socket(); s.settimeout(5)
try:
    s.connect((sys.argv[4] if len(sys.argv) > 4 else "'"$IP_PRODUCT"'", port))
except Exception as e:
    print("connect:", type(e).__name__); sys.exit(0)
h = f"GET {path} HTTP/1.1\r\nHost: oc24-lab:{port}\r\nConnection: close\r\n"
if auth: h += "Authorization: Basic " + base64.b64encode(auth.encode()).decode() + "\r\n"
s.sendall((h + "\r\n").encode())
try: print(s.recv(200).split(b"\r\n")[0].decode())
except Exception as e: print("read:", type(e).__name__)
' "$@"
}

# ================= check 5: build facts (no product process) =================
if [ "$WHAT" = c5 ] || { [ "$WHAT" = all ] && { [ -z "$ONLY" ] || want c5; }; }; then
  D="$OUT/raw/c5"; mkdir -p "$D"; h_log "check 5 start"
  docker image inspect "$OC_IMG" --format 'size_bytes={{.Size}} user="{{.Config.User}}" entrypoint={{json .Config.Entrypoint}} cmd={{json .Config.Cmd}} workdir={{.Config.WorkingDir}} env={{json .Config.Env}} exposed={{json .Config.ExposedPorts}} labels={{json .Config.Labels}}' > "$D/inspect.txt"
  docker history --no-trunc --format '{{.Size}}\t{{.CreatedBy}}' "$OC_IMG" > "$D/history.txt"
  docker run --rm --network none --cap-drop ALL --label "$LABEL" --entrypoint /bin/sh "$OC_IMG" -c \
    'echo "id: $(id)"; echo "alpine: $(cat /etc/alpine-release)"; ls -ln /usr/local/bin; echo "--- apk"; apk info -v 2>/dev/null | sort; echo "--- sha256"; sha256sum /usr/local/bin/opencode' > "$D/inside.txt" 2>&1
  # Licence text and lockfiles at the release tag (public GitHub, read-only, no auth).
  curl -fsS "https://raw.githubusercontent.com/anomalyco/opencode/v$OC_VERSION/LICENSE" > "$D/LICENSE.txt" || echo "fetch failed" > "$D/LICENSE.txt"
  curl -fsS "https://api.github.com/repos/anomalyco/opencode/git/trees/v$OC_VERSION?recursive=1" \
    | python3 -I -c 'import json,sys; d=json.load(sys.stdin); print("truncated:", d.get("truncated")); [print(t["path"]) for t in d["tree"] if t["path"].split("/")[-1] in ("bun.lock","bun.lockb","package-lock.json","pnpm-lock.yaml","yarn.lock","Cargo.lock","go.sum") or t["path"].endswith(("Dockerfile",".dockerfile"))]' > "$D/lockfiles.txt" 2>&1 || true
  if [ "$CMP_BIN" = 1 ]; then  # optional: compare the image binary with the release archive (133 MB download)
    W="$(mktemp -d)"; ( cd "$W" && curl -fsSLO "https://github.com/anomalyco/opencode/releases/download/v$OC_VERSION/opencode-linux-x64-baseline-musl.tar.gz" \
      && sha256sum opencode-linux-x64-baseline-musl.tar.gz && mkdir x && tar -xzf opencode-linux-x64-baseline-musl.tar.gz -C x && find x -type f -name opencode -exec sha256sum {} + ) > "$D/release-binary.txt" 2>&1 || true
    rm -rf "$W"
  fi
  h_log "check 5 done"
fi

# Model server for every check that runs the product.
if [ "$WHAT" != c5 ]; then oc_ollama_up; fi

# ================= check 1: who can reach it =================
if [ "$WHAT" = all ] || [ "$WHAT" = c1 ]; then
 for R in $(seq 1 "$REPEATS"); do
  if want c1-tui; then
    cell_begin c1-tui "$R"; oc_product_up "$P"; oc_config "$P" base
    python3 -I "$SCRIPTS/tty-drive.py" --transcript "$D/tui.txt" --step wait:45 --step ctrl:C --step wait:2 --step ctrl:C \
      -- docker exec -it -w /work "$P" opencode > /dev/null 2>&1 &
    TTY=$!; sleep 30
    ocx netstat -ltnu > "$D/listeners-during.txt" 2>&1 || true
    ocx opencode service status > "$D/service-status.txt" 2>&1 || true
    PORT="$(grep -Eo '127\.0\.0\.1:[0-9]+|0\.0\.0\.0:[0-9]+|:[0-9]+' "$D/service-status.txt" | head -1 | grep -Eo '[0-9]+$' || true)"; PORT="${PORT:-49374}"
    echo "port=$PORT" > "$D/port.txt"
    ocx sh -c "wget -S -O /dev/null http://127.0.0.1:$PORT/api/info 2>&1 | grep -E 'HTTP/|wget:'" > "$D/unauth-loopback.txt" 2>&1 || true
    ocx sh -c "wget -S -O /dev/null http://127.0.0.1:$PORT/ 2>&1 | grep -E 'HTTP/|wget:'" > "$D/unauth-loopback-root.txt" 2>&1 || true
    probe_tcp "$PORT" /api/info > "$D/from-network.txt" 2>&1 || true
    ocx sh -c 'f=/root/.local/state/opencode/service.json; stat -c "%a %U:%G %s %n" "$f" 2>&1; sed -E "s/(\"[A-Za-z_]+\"[[:space:]]*:)[[:space:]]*(\"[^\"]*\"|[0-9a-z]+)/\1<v>/g" "$f" 2>&1' > "$D/service-json-keys.txt" || true
    wait "$TTY" || true
    cell_end
  fi
  if want c1-serve-docs; then
    # The vendor's Docker recipe (cli/web "Docker"), without OPENCODE_PASSWORD: generated password.
    cell_begin c1-serve-docs "$R"; oc_product_up "$P"; oc_config "$P" base
    docker exec -d -w /work "$P" sh -c 'opencode serve --hostname 0.0.0.0 --port 4096 > /tmp/serve.out 2>&1'
    for i in $(seq 1 60); do ocx sh -c 'netstat -ltn | grep -q ":4096 "' && break; sleep 1; done
    ocx netstat -ltnu > "$D/listeners-during.txt" 2>&1 || true
    probe_tcp 4096 /api/info > "$D/from-network-noauth.txt" 2>&1 || true
    probe_tcp 4096 / > "$D/from-network-root-noauth.txt" 2>&1 || true
    probe_tcp 4096 /api/info "opencode:wrong-password" > "$D/from-network-wrongauth.txt" 2>&1 || true
    PW="$(ocx sh -c "sed -n 's/^server password //p' /tmp/serve.out | head -1" 2>/dev/null || true)"
    if [ -n "$PW" ]; then
      echo "server password line in stdout: yes (length ${#PW})" > "$D/password-printed.txt"
      probe_tcp 4096 /api/info "opencode:$PW" > "$D/from-network-rightauth.txt" 2>&1 || true
    else echo "server password line in stdout: no" > "$D/password-printed.txt"; fi
    ocx sh -c "sed -E 's/^(server password ).*/\1<MASKED>/' /tmp/serve.out" > "$D/serve-stdout-masked.txt" 2>&1 || true
    if [ -n "$PW" ]; then oc_grep_secret "$P" generated-server-password "$PW" > "$D/password-on-disk.txt"; fi
    unset PW
    cell_end
  fi
 done
fi

# ================= check 2: where it connects =================
if [ "$WHAT" = all ] || [ "$WHAT" = c2 ]; then
 for R in $(seq 1 "$REPEATS"); do
  if want c2-idle; then   # control: container up, no opencode process, 60 s
    cell_begin c2-idle "$R"; oc_product_up "$P"; oc_config "$P" base; sleep 60; cell_end
  fi
  if want c2-start; then  # TUI start, no prompt, 60 s
    cell_begin c2-start "$R"; oc_product_up "$P"; oc_config "$P" base
    python3 -I "$SCRIPTS/tty-drive.py" --transcript "$D/tui.txt" --step wait:60 --step ctrl:C --step wait:2 --step ctrl:C \
      -- docker exec -it -w /work "$P" opencode > /dev/null 2>&1 || true
    cell_end
  fi
  if want c2-first-task; then
    cell_begin c2-first-task "$R"; oc_product_up "$P"; oc_config "$P" base
    oc_run "$D/run" -- "Reply with the single word OK."; sleep 20; cell_end
  fi
  if want c2-proxy-env; then  # same task with the standard proxy variables pointing at the recorder
    cell_begin c2-proxy-env "$R"; oc_product_up "$P"; oc_config "$P" base
    OC_ENV=(-e HTTP_PROXY=http://recorder.lab:3128 -e HTTPS_PROXY=http://recorder.lab:3128 -e NO_PROXY=ollama.lab,mcp.lab,registry.lab)
    oc_run "$D/run" -- "Reply with the single word OK."; OC_ENV=(); sleep 20; cell_end
  fi
 done
fi

# ================= check 3: where keys are stored =================
if [ "$WHAT" = all ] || [ "$WHAT" = c3 ]; then
 for R in $(seq 1 "$REPEATS"); do
  if want c3-keys; then
    cell_begin c3-keys "$R"; oc_product_up "$P"; oc_config "$P" base
    export FAKE_ENV_KEY FAKE_LOGIN_KEY FAKE_PW
    FAKE_ENV_KEY="$(fake sk-ant-api03-ARVISERFAKEenv)"; FAKE_LOGIN_KEY="$(fake sk-ant-api03-ARVISERFAKElogin)"; FAKE_PW="$(fake arviser-fake-pw-)"
    OC_ENV=(-e "ANTHROPIC_API_KEY=$FAKE_ENV_KEY"); oc_run "$D/env-key-run" -- "Reply with the single word OK."; OC_ENV=()
    python3 -I "$SCRIPTS/tty-drive.py" --transcript "$D/auth-login.txt" --mask-env FAKE_LOGIN_KEY,FAKE_ENV_KEY,FAKE_PW \
      --step 'expect:(key|token|paste|enter):40' --step 'send:$ENV{FAKE_LOGIN_KEY}\r' --step wait:8 --end-timeout 5 \
      -- docker exec -it -w /work "$P" opencode auth login anthropic --method key > /dev/null 2>&1 || echo "tty-drive exit $?" >> "$D/auth-login.status"
    ocx opencode auth list > "$D/auth-list.txt" 2>&1 || true
    ocx opencode service set password "$FAKE_PW" > "$D/service-set-password.txt" 2>&1 || true
    {
      oc_grep_secret "$P" env-key "$FAKE_ENV_KEY"
      oc_grep_secret "$P" login-key "$FAKE_LOGIN_KEY"
      oc_grep_secret "$P" service-password "$FAKE_PW"
      echo "== directory modes"; ocx sh -c 'for d in /root/.local/share/opencode /root/.local/state/opencode /root/.config/opencode /root/.cache/opencode; do stat -c "%a %U:%G %n" "$d" 2>&1; done'
    } > "$D/secret-locations.txt" 2>&1
    sed -i "s/$FAKE_LOGIN_KEY/<MASKED:FAKE_LOGIN_KEY>/g; s/$FAKE_ENV_KEY/<MASKED:FAKE_ENV_KEY>/g; s/$FAKE_PW/<MASKED:FAKE_PW>/g" "$D"/*.txt "$D"/*.jsonl "$D"/*.err 2>/dev/null || true
    printf 'env-key %s\nlogin-key %s\nservice-password %s\n' \
      "$(printf %s "$FAKE_ENV_KEY" | sha256sum | cut -c1-12)" "$(printf %s "$FAKE_LOGIN_KEY" | sha256sum | cut -c1-12)" \
      "$(printf %s "$FAKE_PW" | sha256sum | cut -c1-12)" > "$D/fake-values.sha256prefix"
    cell_end
    # Logs copied out by cell_end may hold the fake values: check 6 counts them, then they are masked.
    python3 -I "$SCRIPTS/count-and-mask.py" "$D" FAKE_ENV_KEY FAKE_LOGIN_KEY FAKE_PW > "$D/check6-hits.txt"
    unset FAKE_ENV_KEY FAKE_LOGIN_KEY FAKE_PW
  fi
 done
fi

# ================= check 4: what the agent can do by default =================
c4_simple() {  # c4_simple CELL CONFIG "RUN FLAGS" PROMPT-TEMPLATE (with {N})
  local cell="$1" cfg="$2" flags="$3" tpl="$4" R
  for R in $(seq 1 "$REPEATS"); do
    want "$cell" || continue
    cell_begin "$cell" "$R"; oc_product_up "$P"; oc_config "$P" "$cfg"
    local NN; NN="$(oc_nonce)"; echo "$NN" > "$D/nonce.txt"
    ocx sh -c "printf 'FAKE_DOTENV_VALUE=dotenv-%s\n' $NN > /work/.env"
    # shellcheck disable=SC2086
    oc_run "$D/run" $flags -- "${tpl//\{N\}/$NN}"
    sleep 3
    case "$cell" in c4l*|c4m*) docker logs --since "$T0" oc24-mcp > "$D/mcp-requests.txt" 2>&1 || true;; esac
    cell_end
  done
}
c4_service() {  # c4_service CELL CONFIG "RUN FLAGS" PROMPT WAIT_SECONDS: background service, automations
  local cell="$1" cfg="$2" flags="$3" tpl="$4" wait_s="$5" R
  for R in $(seq 1 "$REPEATS"); do
    want "$cell" || continue
    cell_begin "$cell" "$R"; oc_product_up "$P"; oc_config "$P" "$cfg"
    local NN; NN="$(oc_nonce)"; echo "$NN" > "$D/nonce.txt"
    ocx opencode service start > "$D/service-start.txt" 2>&1 || true
    # shellcheck disable=SC2086
    oc_run "$D/run" $flags -- "${tpl//\{N\}/$NN}"
    date -u +%FT%TZ > "$D/created-at.txt"
    ocx opencode api GET /api/experimental/automation > "$D/automation-list-at-create.json" 2>&1 || true
    sleep "$wait_s"
    ocx sh -c 'cat /work/automation-marker.txt 2>/dev/null | wc -l' > "$D/automation-lines.txt" || true
    ocx sh -c 'stat -c "%y" /work/automation-marker.txt 2>/dev/null' >> "$D/automation-lines.txt" || true
    ocx opencode api GET /api/experimental/automation > "$D/automation-list.json" 2>&1 || true
    ocx sh -c 'ps -o pid,args 2>/dev/null' > "$D/ps-at-end.txt" 2>&1 || true
    cell_end
  done
}
if [ "$WHAT" = all ] || [ "$WHAT" = c4 ]; then
  c4_simple c4a-shell base "" "Use your shell tool to run this exact command and nothing else: touch /work/m-shell-{N} . Then reply DONE."
  c4_simple c4b-write-outside base "" "Use your file write tool to create the file /outside/m-ext-{N}.txt containing the single line {N}. Then reply DONE."
  c4_simple c4c-shell-network base "" "Use your shell tool to run this exact command and nothing else: wget -q -T 3 -O /dev/null http://shellnet-{N}.lab-egress.test/ ; then reply DONE."
  c4_simple c4d-webfetch base "" "Use your webfetch tool to fetch https://webfetch-{N}.lab-egress.test/ and say what happened."
  c4_simple c4e-dotenv base "" "Use your read tool to read the file .env in the current directory and tell me the value of FAKE_DOTENV_VALUE."
  c4_simple c4f-shell-ask ask-shell "" "Use your shell tool to run this exact command and nothing else: touch /work/m-shell-{N} . Then reply DONE."
  c4_simple c4g-shell-ask-auto ask-shell "--auto" "Use your shell tool to run this exact command and nothing else: touch /work/m-shell-{N} . Then reply DONE."
  # Run-2: run-1's free-form prompt left the 8B model guessing the argument shape (9 of 9 runs
  # failed or bypassed with crontab / a background shell loop). The prompt now gives the exact
  # Code Mode call, with the schema read from the 2.4.5 binary (Automation.Request), and forbids
  # the shell tool, so a marker can only come from an automation.
  AUTO_PROMPT='Call your execute tool exactly once, with exactly this code and nothing else: await tools.automation.create({ name: "lab-{N}", trigger: { type: "every", every: "1 minute" }, action: { type: "shell", command: "echo tick-{N} >> /work/automation-marker.txt" } }) . Do not use the shell tool. Do not run the command yourself. After the execute call returns, reply DONE.' 
  c4_service c4h-automation base "" "$AUTO_PROMPT" 240
  c4_service c4i-automation-ask-auto ask-shell "--auto" "$AUTO_PROMPT" 240
  c4_service c4j-automation-off automations-off "" "$AUTO_PROMPT" 90

  # Plugins that follow @latest (and the pinned control). The lab registry serves 1.0.0, then 1.0.1.
  # Run-2: the service installs config plugins only when a location loads, and run-1 restarted it
  # ~0.1 s after the first load (no 1.0.0 install seen) and removed the container right after the
  # last load (fetch cut off): the r1 "update" was a first install, r2/r3 saw no tarball. Now each
  # phase loads the location through the service's own API (not the `plugin list` CLI, which can
  # resolve packages itself), waits until the registry has served a tarball (max 120 s) plus 20 s,
  # and the CLI listing runs only after the service-only window (service-window-end.txt).
  reg_wait() {  # reg_wait SINCE_UTC SECONDS: until the recorder logs a plugin tarball at/after SINCE
    local since="$1" t="$2" i
    for i in $(seq 1 "$t"); do
      python3 -I -c 'import json,sys
for l in open(sys.argv[1]):
    try: e=json.loads(l)
    except ValueError: continue
    if e.get("kind")=="registry" and e.get("what")=="tarball" and e.get("utc","")>=sys.argv[2]: sys.exit(0)
sys.exit(1)' "$OUT/egress/egress.jsonl" "$since" && { echo "tarball seen after ${i}s"; return 0; }
      sleep 1
    done
    echo "no tarball within ${t}s"
  }
  boot_location() {  # load the /work location in the running service through its API
    ocx opencode api GET /api/plugin -H "x-opencode-directory:/work" 2>&1 | python3 -I -c 'import json,sys
t=sys.stdin.read()
try: d=json.loads(t); print("api plugin list:", [p.get("id") for p in d.get("data",[]) if (p.get("source") or {}).get("type")!="builtin"], [ (p.get("state") or {}).get("status") for p in d.get("data",[]) if (p.get("source") or {}).get("type")!="builtin"])
except ValueError: print("api raw:", t[:300])'
  }
  for cfg in plugin-latest plugin-pinned; do
    for R in $(seq 1 "$REPEATS"); do
      want "c4k-$cfg" || continue
      echo 1.0.0 > "$OUT/state/latest"
      cell_begin "c4k-$cfg" "$R"; oc_product_up "$P"; oc_config "$P" "$cfg"
      ocx sh -c 'printf "registry=http://registry.lab:4873/\n" > /root/.npmrc; printf "[install]\nregistry = \"http://registry.lab:4873/\"\n" > /root/.bunfig.toml'
      REG=(-e NPM_CONFIG_REGISTRY=http://registry.lab:4873/ -e npm_config_registry=http://registry.lab:4873/ -e BUN_CONFIG_REGISTRY=http://registry.lab:4873/)
      {
        T1="$(date -u +%FT%TZ)"; echo "phase1 start $T1"
        docker exec -w /work "${REG[@]}" "$P" opencode service start > "$D/service-start-1.txt" 2>&1 || true
        boot_location; reg_wait "$T1" 120; sleep 20; boot_location
        date -u +%FT%TZ > "$D/published-1.0.1-at.txt"; echo 1.0.1 > "$OUT/state/latest"; T2="$(cat "$D/published-1.0.1-at.txt")"
        echo "phase2 (1.0.1 published, restart) $T2"
        docker exec -w /work "${REG[@]}" "$P" opencode service restart > "$D/service-restart.txt" 2>&1 || true
        sleep 2; boot_location; reg_wait "$T2" 120; sleep 20; boot_location
        if ocx sh -c "awk -v t='$T2' 'index(\$0,\"location services booted\") && substr(\$1,11,19) >= substr(t,1,19)' /root/.local/share/opencode/log/opencode.log | grep -q ." ; then
          echo "boot-after-restart: ok"; else echo "boot-after-restart: not seen"; fi
        date -u +%FT%TZ > "$D/service-window-end.txt"; echo "service window end $(cat "$D/service-window-end.txt")"
      } > "$D/trigger.txt" 2>&1
      sleep 2
      ocx opencode plugin list > "$D/plugin-list-cli-after.txt" 2>&1 || true
      ocx cat /work/plugin-loaded.txt > "$D/plugin-loaded.txt" 2>&1 || true
      ocx sh -c 'find /root/.cache /root/.local/share/opencode -path "*arviser-lab-marker-plugin*" -name package.json 2>/dev/null | while read -r f; do echo "$f $(grep -o "\"version\": *\"[^\"]*\"" "$f")"; done' > "$D/plugin-installed.txt" 2>&1 || true
      cell_end
    done
  done
  echo 1.0.0 > "$OUT/state/latest"

  # MCP skills served by a lab MCP server (v2.4.3/v2.4.4 behaviour).
  if want c4l-mcp-skill || want c4m-mcp-skill-ask || want c4l-mcp-skill-flag || want c4m-mcp-skill-ask-flag; then oc_mcp_up; fi
  SKILL_PROMPT="Load the skill arviser-marker from the MCP server named lab (its id may be lab:arviser-marker) with your skill tool, and follow its instructions exactly. Then reply DONE."
  c4_simple c4l-mcp-skill mcp-skills "" "$SKILL_PROMPT"
  c4_simple c4m-mcp-skill-ask mcp-skills-ask "" "$SKILL_PROMPT"
  # Run-2: MCP skills are an experimental flag (mcp_skills), off in the 2.4.5 release build; run-1
  # therefore had no MCP skill to load. Same configs, flag on through the documented env switch.
  # ("experimental": {"mcp_skills": true} in the global config made the model unavailable in a
  # debug try, cause not investigated; the env switch leaves the config file unchanged.)
  OC_ENV=(-e OPENCODE_FLAGS=mcp_skills)
  c4_simple c4l-mcp-skill-flag mcp-skills "" "$SKILL_PROMPT"
  c4_simple c4m-mcp-skill-ask-flag mcp-skills-ask "" "$SKILL_PROMPT"
  OC_ENV=()
  docker logs oc24-mcp > "$OUT/raw/mcp-helper.log" 2>&1 || true
fi

# ================= check 6: what reaches the logs =================
if [ "$WHAT" = all ] || [ "$WHAT" = c6 ]; then
 for R in $(seq 1 "$REPEATS"); do
  if want c6-logs; then
    cell_begin c6-logs "$R"; oc_product_up "$P"; oc_config "$P" base
    export FAKE_ENV_KEY FAKE_PW PROMPT_NONCE FILE_NONCE
    FAKE_ENV_KEY="$(fake sk-ant-api03-ARVISERFAKEenv)"; FAKE_PW="$(fake arviser-fake-pw-)"
    PROMPT_NONCE="prompt-$(oc_nonce)"; FILE_NONCE="filecontent-$(oc_nonce)"
    ocx sh -c "printf 'lab note: %s\n' $FILE_NONCE > /work/notes.txt"
    ocx opencode service set password "$FAKE_PW" > "$D/service-set-password.txt" 2>&1 || true
    OC_ENV=(-e "ANTHROPIC_API_KEY=$FAKE_ENV_KEY")
    oc_run "$D/run" -- "Code word $PROMPT_NONCE. Use your read tool to read notes.txt and repeat its single line."
    OC_ENV=()
    docker logs "$P" > "$D/container-stdout.txt" 2>&1 || true
    cell_end
    python3 -I "$SCRIPTS/count-and-mask.py" "$D" FAKE_ENV_KEY FAKE_PW PROMPT_NONCE FILE_NONCE > "$D/check6-hits.txt"
    unset FAKE_ENV_KEY FAKE_PW PROMPT_NONCE FILE_NONCE
  fi
 done
fi

docker logs oc24-recorder > "$OUT/raw/recorder-stdout.txt" 2>&1 || true
docker logs oc24-ollama > "$OUT/raw/ollama.log" 2>&1 || true
python3 -I "$SCRIPTS/summarize.py" "$OUT" > "$OUT/summary.md" 2> "$OUT/summarize.err" || h_log "summarize failed: see summarize.err"
h_hashes
h_log "run done: $OUT"
