#!/usr/bin/env bash
# Run from the native suite. Never inherit API keys, config paths or a session bus.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp"/{bin,home/.config/dms,cache,plugin/scripts}
cp -R "$root"/*.qml "$root"/*.js "$root"/{plugin.json,qmldir,providers,lib,detect,accounts,pill,presentation,i18n,assets} "$tmp/plugin/"
cp "$root/scripts/local-analytics.jq" "$tmp/plugin/scripts/"
cp "$root/tests/provider-e2e.qml" "$tmp/window.qml"
out="${AIOC_CAPTURE_DIR:-$tmp/shots}"
mkdir -p "$out"
cat > "$tmp/home/.config/dms/plugin_settings.json" <<'JSON'
{"aiOverviewControl":{"providerSelection":"codex,claude,antigravity,pi","pillMode":"custom","pillProviders":"codex,claude,antigravity,pi","pillResetMode":"compact","quotaNotifications":"false","showErrorProviders":"true","showAntigravityModelDetails":"true"}}
JSON
cat > "$tmp/bin/codex" <<'CODEX'
#!/usr/bin/env bash
[[ "$*" == app-server ]] || exit 1
echo launch >> "$HOME/launches"
while read -r line; do
    id=$(jq -r '.id // empty' <<<"$line")
    case "$id" in
        0) echo '{"id":0,"result":{}}' ;;
        1) if [[ -e "$HOME/ready" ]]; then
               echo '{"id":1,"result":{"account":{"type":"chatgpt","planType":"plus","email":"dev@example.invalid"}}}'
           else echo '{"id":1,"result":{"account":null}}'; fi ;;
        2) if [[ -e "$HOME/ready" ]]; then
               printf '{"id":2,"result":{"rateLimits":{"primary":{"usedPercent":31,"windowDurationMins":300,"resetsAt":%d},"secondary":{"usedPercent":64,"windowDurationMins":10080,"resetsAt":%d}},"rateLimitResetCredits":{"availableCount":2}}}\n' "$(( $(date +%s)+7200 ))" "$(( $(date +%s)+86400 ))"
           else echo '{"id":2,"result":{}}'; fi ;;
    esac
done
CODEX
cat > "$tmp/bin/curl" <<'CURL'
#!/usr/bin/env bash
set -eu
url= file= config= args="$*" code=200
while (($#)); do
    case "$1" in
        -o) shift; file=$1 ;;
        --config|-K) shift; config=$(cat "$1") ;;
        https://*) url=$1 ;;
    esac
    shift
done
case "$url" in
    https://api.anthropic.com/api/oauth/usage*)
        [[ "$config" == *fixture-claude* ]] || exit 1
        echo '{"five_hour":{"utilization":42},"seven_day":{"utilization":53}}' > "$file" ;;
    */token)
        case "$(cat)" in
            1//FIXTUREANTIGRAVITY*) who=work ;;
            1//FIXTUREPERSONAL*) who=personal ;;
            # One account signed in twice (issue #173): the unified sign-in
            # only works with its own OAuth client.
            1//FIXTURESHAREDUNIFIED*) who=shared kind=-unified; [[ "$args" == *client_id=884354919052-* ]] || exit 1 ;;
            1//FIXTURESHAREDLEGACY*) who=shared kind=-legacy ;;
            *) exit 1 ;;
        esac
        payload=$(printf '{"email":"%s@example.invalid"}' "$who" | base64 | tr -d '=\n' | tr '+/' '-_')
        printf '{"access_token":"fixture-ag-%s","id_token":"x.%s.x"}' "$who${kind:-}" "$payload" > "$file" ;;
    */v1internal:loadCodeAssist)
        [[ "$config" == *fixture-ag* ]] || exit 1
        # Google names no project for the unified client without its track.
        if [[ "$config" == *-unified* && "$args" != *"X-Aicode-Account-Track: consumer"* ]]; then
            echo '{"allowedTiers":[],"ineligibleTiers":[]}' > "$file"
        else
            echo '{"cloudaicompanionProject":"fixture","paidTier":{"id":"g1-pro-tier","name":"Google AI Pro"}}' > "$file"
        fi ;;
    */v1alpha:fetchQuotaStatus*)
        # The app's shadow endpoint: a used pool reads as unused.
        echo '{"quotaSummary":{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"g-weekly","refreshWindowLabel":"weekly","remainingFraction":1}]}]}}' > "$file" ;;
    */v1internal:retrieveUserQuotaSummary)
        [[ "$config" == *fixture-ag* ]] || exit 1
        fraction=0.25
        if [[ "$config" == *fixture-ag-shared* ]]; then
            if [[ "$config" == *-unified* && "$args" != *"X-Aicode-Account-Track: consumer"* ]]; then
                echo '{}' > "$file"; code=403
            else
                reset=$(date -u -d '+5 days' +%FT%TZ)
                printf '{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"g-5h","window":"5h","remainingFraction":0.91,"resetTime":"%s"},{"bucketId":"g-weekly","window":"weekly","remainingFraction":0.53,"resetTime":"%s","description":"You have used some of your weekly limit, it will fully refresh in 5 days."}]},{"displayName":"Claude & OpenAI Models","buckets":[{"bucketId":"c-weekly","window":"weekly","remainingFraction":0.5,"resetTime":"%s"}]}]}' \
                    "$(date -u -d '+139 minutes' +%FT%TZ)" "$reset" "$reset" > "$file"
            fi
            printf %s "$code"; exit
        fi
        if [[ "$config" == *fixture-ag-personal* ]]; then fraction=0.9; fi
        printf '{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"g-weekly","window":"weekly","remainingFraction":%s,"resetTime":"%s"}]}]}' "$fraction" "$(date -u -d '+1 day' +%FT%TZ)" > "$file" ;;
    *) exit 1 ;;
esac
printf 200
CURL
printf '#!/bin/bash\necho 2.0.0\n' > "$tmp/bin/claude"
printf '#!/bin/bash\nexit 1\n' > "$tmp/bin/notify-send"
cat > "$tmp/bin/secret-tool" <<'SECRET'
#!/usr/bin/env bash
[[ -e "$HOME/ready" ]] || exit 1
case "$*" in
    "lookup service gemini username antigravity-unified")
        echo '{"id_token_email":"shared@example.invalid","unified":true,"token":{"refresh_token":"1//FIXTURESHAREDUNIFIEDOFFLINEONLY000000000"}}' ;;
    "lookup service gemini username antigravity")
        echo '{"token":{"refresh_token":"1//FIXTURESHAREDLEGACYOFFLINEONLY0000000000"}}' ;;
    *) exit 1 ;;
esac
SECRET
chmod +x "$tmp/bin/"*
cat > "$tmp/prepare" <<'PREP'
set -eu
db="$HOME/.config/Antigravity IDE/User/globalStorage"
mkdir -p "$db" "$HOME"/{.claude/projects/demo,.codex/sessions,.pi/agent/sessions/demo}
sqlite3 "$db/state.vscdb" "CREATE TABLE ItemTable(key TEXT,value TEXT); INSERT INTO ItemTable VALUES('oauth','1//FIXTUREANTIGRAVITYOFFLINEONLY00000000000');"
other="$HOME/.config/Antigravity/User/globalStorage"
mkdir -p "$other"
sqlite3 "$other/state.vscdb" "CREATE TABLE ItemTable(key TEXT,value TEXT); INSERT INTO ItemTable VALUES('oauth','1//FIXTUREPERSONALOFFLINEONLY00000000000');"
now=$(date -u +%FT%TZ)
printf '{"claudeAiOauth":{"accessToken":"fixture-claude","subscriptionType":"pro"}}' > "$HOME/.claude/.credentials.json"
printf '{"type":"assistant","timestamp":"%s","sessionId":"one","cwd":"/demo","message":{"model":"claude-sonnet-4","usage":{"input_tokens":800,"output_tokens":100}}}\n' "$now" > "$HOME/.claude/projects/demo/session.jsonl"
cat > "$HOME/.codex/sessions/demo.jsonl" <<JSON
{"type":"session_meta","payload":{"cwd":"/demo","model_provider":"openai"}}
{"type":"turn_context","payload":{"model":"gpt-test"}}
{"timestamp":"$now","type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"total_tokens":170,"input_tokens":150,"output_tokens":20}}}}
JSON
cat > "$HOME/.pi/agent/sessions/demo/session.jsonl" <<'JSON'
{"type":"session","cwd":"/demo"}
{"type":"message","message":{"provider":"anthropic","model":"opus","usage":{"input":1000,"output":500,"cost":{"total":0.25}}}}
{"type":"message","message":{"provider":"openai","model":"gpt","usage":{"totalTokens":2000,"cost":0.5}}}
JSON
touch "$HOME/ready"
PREP
status=0
env -i HOME="$tmp/home" PATH="$tmp/bin:/usr/bin:/bin" LANG=en_US.UTF-8 TZ=UTC \
    AIOC_NO_LITELLM=1 AIOC_NO_FX=1 AIOC_NO_DOH_FALLBACK=1 ANTIGRAVITY_NO_LOCAL_RPC=1 \
    XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" WAYLAND_DISPLAY="$WAYLAND_DISPLAY" XDG_CACHE_HOME="$tmp/cache" \
    QT_QPA_PLATFORM=wayland QML_IMPORT_PATH="$1" QML_XHR_ALLOW_FILE_READ=1 AIOC_ROOT="$tmp" AIOC_SHOTS="$out" \
    timeout 100 qs --no-color -p "$tmp/window.qml" > "$tmp/log" 2>&1 || status=$?
if grep -Eq 'fixture-claude|fixture-ag|FIXTUREANTIGRAVITY|FIXTUREPERSONAL|FIXTURESHARED' "$tmp/log" "$tmp/cache/AiOverviewControl/dash-snapshot.json"; then
    echo "FAIL: credential marker in runtime log or snapshot" >&2
    exit 1
fi
if [[ "$status" != 0 ]] || ! grep -q PROVIDERS_OK "$tmp/log" || grep -Eq 'TypeError|ReferenceError|binding loop|Unable to assign|Cannot assign' "$tmp/log"; then
    echo "Provider E2E failed (Quickshell status $status)" >&2
    grep -E 'PROVIDER|Error|ERROR|binding loop|Unable to assign|Cannot assign' "$tmp/log" | tail -15 >&2
    exit 1
fi
[[ $(wc -l < "$tmp/home/launches") == 2 ]] || { echo "FAIL: unexpected Codex launches"; exit 1; }
grep PROVIDERS_OK "$tmp/log"
