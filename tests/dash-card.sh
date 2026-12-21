#!/usr/bin/env bash
# Run the real Dux registry, overview grid and settings in a private profile.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp"/{bin,home/.config/dms,cache/AiOverviewControl}
cp "$root/tests/dash-card.qml" "$tmp/shell.qml"
ln -s "$root" "$tmp/plugin"
out="${AIOC_CAPTURE_DIR:-$tmp/shots}"
mkdir -p "$out"
cat > "$tmp/bin/dms" <<'SH'
#!/usr/bin/env bash
[[ "$1" != ipc ]] || echo "$*" >> "$HOME/clicks"
SH
chmod +x "$tmp/bin/dms"
ln -s /usr/bin/true "$tmp/bin/curl"
echo '{"dashCards":[]}' > "$tmp/home/.config/dms/settings.json"
snapshot="$tmp/cache/AiOverviewControl/dash-snapshot.json"
jq -n '{version:1,items:[{name:"OpenCode Console",percent:62,balance:"$18.86",hasLimit:true,resetsAt:((now+7200)|todate)}, {name:"T3 Code",balance:"$217.15 · 387.8M tok",percent:0},{name:"Claude",percent:0},{name:"Codex",percent:88},{name:"Copilot",error:true},{name:"Pi",percent:33}]}' > "$snapshot"
for pass in first restart; do
    status=0
    env -i PATH="$tmp/bin:/usr/bin:/bin" HOME="$tmp/home" XDG_CACHE_HOME="$tmp/cache" LANG=C.UTF-8 \
        XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" WAYLAND_DISPLAY="$WAYLAND_DISPLAY" QT_QPA_PLATFORM=wayland \
        QML_XHR_ALLOW_FILE_READ=1 QML_IMPORT_PATH="$1" AIOC_ROOT="$tmp" AIOC_SHOTS="$out" AIOC_PASS="$pass" \
        timeout 20 qs --no-color -p "$tmp/shell.qml" > "$tmp/log" 2>&1 || status=$?
    if [[ "$status" != 0 ]] || ! grep -q "DASH_OK $pass" "$tmp/log" || grep -Eq 'DASH_FAIL|ReferenceError|TypeError|Binding loop|Cannot assign|AiOverviewDashCard.*Unable to assign' "$tmp/log"; then
        tail -60 "$tmp/log" >&2
        exit 1
    fi
    grep DASH_OK "$tmp/log"
done
[[ "$(cat "$tmp/home/clicks")" == 'ipc call aiOverviewControl toggle' ]]
