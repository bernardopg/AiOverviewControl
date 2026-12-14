#!/usr/bin/env bash
# Herdr card: agent status from herdr-core's own registry, never from `hc`.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
holder=""
listener=""
cleanup() {
  [ -z "$holder" ] || kill "$holder" 2>/dev/null || true
  [ -z "$listener" ] || kill "$listener" 2>/dev/null || true
  rm -rf "$TMP"
}
trap cleanup EXIT
export HOME="$TMP/home" XDG_CACHE_HOME="$TMP/cache" XDG_STATE_HOME="$TMP/state"
mkdir -p "$HOME"
fail() { echo "FAIL: $*" >&2; exit 1; }
check() { jq -e "$1" >/dev/null || fail "$2"; }
usage() { bash "$ROOT/providers/get-provider-usage" "${1:-herdr}"; }
# Stands in for a running core: names its socket in core.lock, optionally
# takes the exclusive flock on that file, listens, then touches `ready`.
serve() {
  python3 - "$@" <<'PYSERVE' &
import fcntl, os, socket, sys, time
lock, sock, mode = sys.argv[1:4]
handle = open(lock, "w")
handle.write(sock + "\n")
handle.flush()
if mode == "flock":
    fcntl.flock(handle, fcntl.LOCK_EX)
server = socket.socket(socket.AF_UNIX)
server.bind(sock)
server.listen()
open(lock + ".ready", "w").close()
time.sleep(300)
PYSERVE
}
waitready() {
  for _ in $(seq 100); do
    [ -f "$1.ready" ] && return 0
    sleep 0.1
  done
  fail "fixture core did not start: $1"
}

usage | check '.[0].source == "herdr-local" and (.[0].error.message | contains("not found"))' 'herdr missing state card'

core="$XDG_STATE_HOME/herdr-core/default"
mkdir -p "$core" "$XDG_STATE_HOME/herdr-core/work" "$XDG_STATE_HOME/herdr-core/empty" "$TMP/run"
# The registry shape herdr-core writes (`hc schema`, Terminal). A plain shell
# has no status and is a live terminal, not an agent; its command line holds a
# prompt that must never reach the card.
jq -n '{next_id: 9, terminals: {
  "1": {address:"t1", name:"impl", state:"live", cwd:"/work/a", turn:3, status_ms:1000,
        labels:{where:"a / Claude Code"}, status:{state:"working", app:"claude-code"}, argv:["claude"]},
  "2": {address:"t2", name:null, state:"live", cwd:"/work/a", turn:0, status_ms:2000, parent:"t1",
        labels:{}, status:{state:"blocked", kind:"permission", app:"codex", msg:"Allow rm -rf?"}},
  "3": {address:"t3", state:"live", cwd:"/work/b", turn:1, status_ms:1500, labels:{}, status:{state:"error", app:"pi"}},
  "4": {address:"t4", state:"live", cwd:"/work/c", turn:5, status_ms:500, labels:{"herdr.seen":"5"}, status:{state:"done", app:"claude-code"}},
  "5": {address:"t5", state:"live", cwd:"/work/d", turn:6, status_ms:700, labels:{"herdr.seen":"5"}, status:{state:"done", app:"claude-code"}},
  "6": {address:"t6", state:"live", cwd:"/work/e", turn:"x", status_ms:"x", status:{state:"thinking"}},
  "7": {address:"t7", state:"live", cwd:"/work/f", turn:0, status:null, argv:["zsh","-c","SECRET-PROMPT"]},
  "8": {address:"t8", state:"finished", cwd:"/work/g", turn:2, status:{state:"working", app:"codex"}}
}}' >"$core/terminals.json"
# A second core that is not running: its stale "live" terminals do not count.
jq -n '{terminals: {"1": {address:"t1", state:"live", cwd:"/x", status:{state:"working", app:"codex"}}}}' \
  >"$XDG_STATE_HOME/herdr-core/work/terminals.json"
# Its core.lock names a socket file nobody listens on any more.
printf '%s\n' "$TMP/run/work.sock" >"$XDG_STATE_HOME/herdr-core/work/core.lock"
: >"$TMP/run/work.sock"

# A running core holds an exclusive flock on core.lock and listens on the
# socket it names, as herdr-core does. Killing the holder releases both.
serve "$core/core.lock" "$TMP/run/default.sock" flock
holder=$!
waitready "$core/core.lock"

result="$(usage)"
printf '%s' "$result" | check '.[0].provider == "herdr" and .[0].error == null and .[0].herdr.running == true
  and .[0].herdr.cores == ["default", "work"]
  and .[0].herdr.counts == {working:1, blocked:1, error:1, done:1, idle:2, agents:6, live:7}' 'herdr counts per status'
printf '%s' "$result" | check '.[0].usage.primary == {usedPercent:0, hasLimit:false, windowMinutes:null, resetsAt:null, resetDescription:"Working agents", displayValue:"1/6"}
  and .[0].usage.secondary.resetDescription == "Needs you" and .[0].usage.secondary.displayValue == "2"
  and .[0].usage.tertiary.resetDescription == "Live terminals" and .[0].usage.tertiary.displayValue == "7"' 'herdr card windows'
printf '%s' "$result" | check '[.[0].herdr.agents[] | .address] == ["t2", "t3", "t5", "t1", "t4", "t6"]' 'herdr agents most urgent first'
printf '%s' "$result" | check '.[0].herdr.agents[0] == {address:"t2", core:"default", name:null, app:"codex", state:"blocked",
  kind:"permission", where:null, cwd:"/work/a", parent:"t1", since:2000, turn:0}
  and (.[0].herdr.agents[] | select(.address == "t6") | .app == "agent" and .since == null and .turn == 0)
  and (.[0].herdr.agents[] | select(.address == "t1") | .where == "a / Claude Code" and .name == "impl")' 'herdr agent rows'
grep -q 'SECRET-PROMPT' <<<"$result" && fail 'herdr never reads a command line'
grep -q 'Allow rm' <<<"$result" && fail 'herdr never reads the status message'
usage herdr-app | check '.[0].provider == "herdr" and .[0].herdr.counts.agents == 6' 'herdr alias herdr-app routes'
usage herdr-core | check '.[0].provider == "herdr"' 'herdr alias herdr-core routes'
bash "$ROOT/providers/get-provider-health" herdr \
  | check '.[0].status == "ready" and .[0].evidence.kind == "local" and .[0].evidence.label == "'"${XDG_STATE_HOME/#$HOME/\~}"'/herdr-core"' 'herdr health evidence'

# A stopped core leaves "live" records behind; none of them is live now.
kill "$holder"; wait "$holder" 2>/dev/null || true; holder=""
usage | check '.[0].error == null and .[0].herdr.running == false and .[0].herdr.counts.live == 0 and .[0].herdr.agents == []
  and .[0].usage.primary.displayValue == "0/0" and .[0].usage.tertiary.resetDescription == "Core stopped"
  and .[0].usage.tertiary.displayValue == "0"' 'herdr stopped core'

# Where /proc/locks leaves the flock out (a container), the listening socket
# alone shows the core is running.
rm -f "$TMP/run/work.sock"
serve "$XDG_STATE_HOME/herdr-core/work/core.lock" "$TMP/run/work.sock" socket
listener=$!
waitready "$XDG_STATE_HOME/herdr-core/work/core.lock"
usage | check '.[0].herdr.running == true and .[0].herdr.counts.working == 1 and .[0].herdr.counts.live == 1
  and [.[0].herdr.agents[] | .core] == ["work"]' 'herdr core seen through its socket'
kill "$listener"; wait "$listener" 2>/dev/null || true; listener=""

# A registry caught mid-write is an error card.
printf '{"terminals": {' >"$core/terminals.json"
usage | check '.[0].source == "herdr-local" and (.[0].error.message | contains("could not be read"))' 'herdr unreadable registry card'

rm -rf "$XDG_STATE_HOME/herdr-core"
bash "$ROOT/providers/get-provider-health" herdr | check '.[0].status == "missing" or .[0].evidence.kind == "cli"' 'herdr health without state'

echo 'OK: Herdr agent status card'
