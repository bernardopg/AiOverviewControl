#!/usr/bin/env bash
# Run from the native suite. An update inside a running shell must reach the
# settings window opened from the popout, not only Settings > Plugins.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp"/{home,plugin/providers}
cp -R "$root"/*.qml "$root"/*.js "$root"/{plugin.json,qmldir,lib,detect,accounts,pill,presentation,i18n,assets} "$tmp/plugin/"
for name in get-provider-usage get-provider-health get-usage-history get-history-stats get-exchange-rates get-local-analytics; do
    printf '#!/bin/bash\necho "[]"\n' > "$tmp/plugin/providers/$name"
    chmod +x "$tmp/plugin/providers/$name"
done
cp -R "$tmp/plugin" "$tmp/next"
cp "$root/tests/settings-reload.qml" "$tmp/window.qml"
for release in plugin:1 next:2; do
    page="$tmp/${release%:*}/AiOverviewControlSettings.qml"
    sed -i "0,/^    id: root\$/s//    id: root\n    property int releaseMarker: ${release#*:}/" "$page"
    grep -q releaseMarker "$page" || { echo 'FAIL: settings page has no marker' >&2; exit 1; }
done
status=0
env -i HOME="$tmp/home" PATH=/usr/bin:/bin LANG=en_US.UTF-8 XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" WAYLAND_DISPLAY="$WAYLAND_DISPLAY" \
    QT_QPA_PLATFORM=wayland QML_IMPORT_PATH="$1" QML_XHR_ALLOW_FILE_READ=1 AIOC_ROOT="$tmp" \
    timeout 40 qs --no-color -p "$tmp/window.qml" > "$tmp/log" 2>&1 || status=$?
if [[ "$status" != 0 ]] || grep -q RELOAD_FAIL "$tmp/log" || ! grep -q RELOAD_OK "$tmp/log"; then
    echo "FAIL: settings window after an in-place update (Quickshell status $status)" >&2
    grep -E 'RELOAD|Error|ERROR' "$tmp/log" | tail -15 >&2
    exit 1
fi
echo 'OK: the settings window shows the updated page after a reload'
