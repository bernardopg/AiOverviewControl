#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP_ROOT="$(mktemp -d)"
trap 'rm -rf "$TMP_ROOT"' EXIT
# Sandbox the history writer so fixture-backed dispatcher runs never append
# snapshots to the developer's real usage-history.jsonl (see record_history
# in providers/get-provider-usage).
export XDG_CACHE_HOME="$TMP_ROOT/cache"

FAKE_BIN="$TMP_ROOT/bin"
CONFIG_HOME="$TMP_ROOT/.config"
DB="$CONFIG_HOME/Antigravity IDE/User/globalStorage/state.vscdb"
mkdir -p "$FAKE_BIN" "$(dirname "$DB")"
: > "$DB"

export FAKE_CURL_LOG="$TMP_ROOT/curl-argv.log"
export FAKE_CURL_STDIN="$TMP_ROOT/curl-stdin.log"
export FAKE_FETCH_COUNT_FILE="$TMP_ROOT/fetch-count"
export REFRESH_ONE='1//ABCDEFGHIJKLMNOPQRSTUVWXYZabcdef'
export REFRESH_TWO='1//zyxwvutsrqponmlkjihgfedcba987654'

cat > "$FAKE_BIN/sqlite3" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$REFRESH_ONE"
SH

cat > "$FAKE_BIN/secret-tool" <<'SH'
#!/usr/bin/env bash
printf '{"refresh_token":"%s"}\n' "$REFRESH_TWO"
SH

cat > "$FAKE_BIN/curl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail

printf '%q ' "$@" >> "$FAKE_CURL_LOG"
printf '\n' >> "$FAKE_CURL_LOG"

out=""
url=""
ua=""
args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
  case "${args[$i]}" in
    -o)
      out="${args[$((i + 1))]}"
      i=$((i + 1))
      ;;
    "User-Agent: "*)
      ua="${args[$i]#User-Agent: }"
      ;;
    http://*|https://*)
      url="${args[$i]}"
      ;;
  esac
done

write_body() {
  printf '%s' "$1" > "$out"
}

case "$url" in
  */token)
    refresh="$(cat)"
    printf '%s\n' "$refresh" >> "$FAKE_CURL_STDIN"
    if [ "$refresh" = "$REFRESH_TWO" ]; then
      email="two@example.invalid"
      access="access-two"
    else
      email="one@example.invalid"
      access="access-one"
    fi
    payload="$(printf '{"email":"%s"}' "$email" | base64 | tr -d '\n=' | tr '+/' '-_')"
    write_body "{\"access_token\":\"$access\",\"id_token\":\"x.$payload.x\"}"
    printf '200'
    ;;
  */v1internal:loadCodeAssist)
    case "${FAKE_LOAD_MODE:-success}" in
      missing)
        write_body '{}'
        printf '200'
        ;;
      forbidden)
        write_body '{"error":{"message":"forbidden"}}'
        printf '403'
        ;;
      *)
        write_body '{"cloudaicompanionProject":{"id":"project-1"}}'
        printf '200'
        ;;
    esac
    ;;
  */v1internal:retrieveUserQuotaSummary|*/v1internal:fetchAvailableModels)
    count=0
    [ ! -f "$FAKE_FETCH_COUNT_FILE" ] || count="$(cat "$FAKE_FETCH_COUNT_FILE")"
    count=$((count + 1))
    printf '%s' "$count" > "$FAKE_FETCH_COUNT_FILE"
    mode="${FAKE_FETCH_MODE:-success}"
    if [ "$mode" = "partial" ] && [ "$count" -ge 2 ]; then mode="rate"; fi
    case "$mode" in
      rate)
        write_body '{"error":{"message":"rate limited"}}'
        printf '429'
        ;;
      schema)
        write_body '{"unexpected":true}'
        printf '200'
        ;;
      split)
        # Issue #144: each client identity is only given some of the pools.
        case "$ua" in
          antigravity/ide/*)
            write_body '{"groups":[{"displayName":"Claude and GPT models","buckets":[{"bucketId":"3p-5h","window":"5h","remainingFraction":0.1,"resetTime":"2026-07-20T05:00:00Z"},{"bucketId":"3p-weekly","window":"weekly","remainingFraction":0.6,"resetTime":"2026-07-27T00:00:00Z"}]}]}'
            ;;
          antigravity/cli/*)
            write_body '{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"gemini-5h","window":"5h","remainingFraction":0.8,"resetTime":"2026-07-20T05:00:00Z"},{"bucketId":"gemini-weekly","window":"weekly","remainingFraction":0.3,"resetTime":"2026-07-27T00:00:00Z"}]},{"displayName":"CLAUDE AND GPT MODELS","buckets":[{"bucketId":"3p-5h","window":"5h","remainingFraction":0.9,"resetTime":"2026-07-20T05:00:00Z"}]},{"displayName":7},"not-a-group"]}'
            ;;
          *)
            write_body '{"groups":[{"displayName":"Pinned Models","buckets":[{"bucketId":"pin-5h","window":"5h","remainingFraction":0.5,"resetTime":"2026-07-20T05:00:00Z"}]}]}'
            ;;
        esac
        printf '200'
        ;;
      malformed_summary)
        write_body '{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"gemini-5h","window":"5h"}]}]}'
        printf '200'
        ;;
      models)
        write_body '{"models":{"gemini-pro":{"displayName":"Gemini Pro","quotaInfo":{"remainingFraction":0.2,"resetTime":"2026-07-20T00:00:00Z"}}}}'
        printf '200'
        ;;
      fallback)
        case "$url" in
          */v1internal:retrieveUserQuotaSummary)
            write_body '{"error":{"message":"not supported"}}'
            printf '404'
            ;;
          *)
            write_body '{"models":{"gemini-pro":{"displayName":"Gemini Pro","quotaInfo":{"remainingFraction":0.2,"resetTime":"2026-07-20T00:00:00Z"}}}}'
            printf '200'
            ;;
        esac
        ;;
      *)
        write_body '{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"gemini-5h","displayName":"5 hour limit","window":"5h","remainingFraction":0.8,"resetTime":"2026-07-20T05:00:00Z"},{"bucketId":"gemini-weekly","displayName":"Weekly limit","window":"weekly","remainingFraction":0.3,"resetTime":"2026-07-27T00:00:00Z"}]},{"displayName":"Claude and GPT Models","buckets":[{"bucketId":"3p-5h","displayName":"5 hour limit","window":"5-hour","remainingFraction":0.1,"resetTime":"2026-07-20T05:00:00Z"},{"bucketId":"3p-weekly","displayName":"Weekly limit","window":"7d","remainingFraction":0.6,"resetTime":"2026-07-27T00:00:00Z"},{"bucketId":"future-limit","displayName":"Future limit","window":"monthly","remainingFraction":0.05}]}]}'
        printf '200'
        ;;
    esac
    ;;
  *)
    write_body '{"error":{"message":"unexpected fake URL"}}'
    printf '500'
    ;;
esac
SH

chmod +x "$FAKE_BIN/curl" "$FAKE_BIN/sqlite3" "$FAKE_BIN/secret-tool"

run_adapter() {
  PATH="$FAKE_BIN:$PATH" \
    XDG_CONFIG_HOME="$CONFIG_HOME" \
    ANTIGRAVITY_API_BASE_URL="https://fake.antigravity.invalid" \
    "$ROOT/providers/get-provider-usage" antigravity ""
}

: > "$FAKE_CURL_LOG"
: > "$FAKE_CURL_STDIN"
rm -f "$FAKE_FETCH_COUNT_FILE"
MISSING_PROJECT="$(FAKE_LOAD_MODE=missing ANTIGRAVITY_STATE_DB="$DB" run_adapter)"
printf '%s' "$MISSING_PROJECT" | jq -e '
  .[0].error.code == 500
  and .[0].accountErrors[0].stage == "fetchQuotaStatus"
  and (.[0].error.message | contains("cloudaicompanionProject"))
' >/dev/null
if grep -q 'fetchAvailableModels' "$FAKE_CURL_LOG"; then
  echo "fetchAvailableModels was called without a Cloud Code Assist project" >&2
  exit 1
fi
if grep -Fq "$REFRESH_ONE" "$FAKE_CURL_LOG"; then
  echo "refresh token leaked into curl argv" >&2
  exit 1
fi
grep -Fxq "$REFRESH_ONE" "$FAKE_CURL_STDIN"

: > "$FAKE_CURL_LOG"
rm -f "$FAKE_FETCH_COUNT_FILE"
FORBIDDEN="$(FAKE_LOAD_MODE=forbidden ANTIGRAVITY_STATE_DB="$DB" run_adapter)"
printf '%s' "$FORBIDDEN" | jq -e '
  .[0].error.code == 403
  and .[0].accountErrors[0].stage == "loadCodeAssist"
' >/dev/null

: > "$FAKE_CURL_LOG"
rm -f "$FAKE_FETCH_COUNT_FILE"
RATE_LIMITED="$(FAKE_FETCH_MODE=rate ANTIGRAVITY_STATE_DB="$DB" run_adapter)"
printf '%s' "$RATE_LIMITED" | jq -e '
  .[0].error.code == 429
  and (.[0].accountErrors[0].stage | test("retrieveUserQuotaSummary|fetchAvailableModels"))
' >/dev/null

: > "$FAKE_CURL_LOG"
rm -f "$FAKE_FETCH_COUNT_FILE"
SCHEMA_CHANGED="$(FAKE_FETCH_MODE=schema ANTIGRAVITY_STATE_DB="$DB" run_adapter)"
printf '%s' "$SCHEMA_CHANGED" | jq -e '
  .[0].error.code == 1
  and (.[0].error.message | contains("no readable quota windows"))
' >/dev/null

# A deployment without quota-summary support falls back to the previous
# fetchAvailableModels path instead of blanking an otherwise valid account.
rm -f "$FAKE_FETCH_COUNT_FILE"
FALLBACK="$(FAKE_FETCH_MODE=fallback ANTIGRAVITY_STATE_DB="$DB" run_adapter)"
printf '%s' "$FALLBACK" | jq -e '
  .[0].error == null
  and .[0].usage.primary.name == "Gemini Models"
  and .[0].usage.primary.usedPercent == 80
' >/dev/null
[ "$(cat "$FAKE_FETCH_COUNT_FILE")" = "2" ]
grep -Fq 'v1internal:retrieveUserQuotaSummary' "$FAKE_CURL_LOG"
grep -Fq 'v1internal:fetchAvailableModels' "$FAKE_CURL_LOG"
grep -Fq 'project-1' "$FAKE_CURL_LOG"
# Issue #133: Gemini Models pool is gated on client version >= 2.6.0.
grep -Eq 'X-Client-Version[^0-9]*2\.6\.0' "$FAKE_CURL_LOG" \
  || { echo "expected X-Client-Version 2.6.0 in curl args" >&2; exit 1; }
grep -Eq 'antigravity/ide/2\.6\.0' "$FAKE_CURL_LOG" \
  || { echo "expected antigravity/ide/2.6.0 User-Agent in curl args" >&2; exit 1; }

# Issue #144: the default asks as both client identities and merges the
# pools, so an account given Gemini Models only as the CLI (and Claude and
# GPT only as the IDE) still shows all four windows. A group both answers
# list keeps the first answer's values.
: > "$FAKE_CURL_LOG"
SPLIT="$(FAKE_FETCH_MODE=split ANTIGRAVITY_STATE_DB="$DB" run_adapter)"
printf '%s' "$SPLIT" | jq -e '
  .[0].error == null
  and ([.[0].accounts[0].windows[].name] | sort) == ([
    "Claude & OpenAI Models (5h)", "Claude & OpenAI Models (Weekly)",
    "Gemini Models (5h)", "Gemini Models (Weekly)"] | sort)
  and ([.[0].accounts[0].windows[] | select(.name == "Claude & OpenAI Models (5h)")][0].usedPercent == 90)
' >/dev/null || { echo "client identity pools were not merged: $SPLIT" >&2; exit 1; }
[ "$(grep -c 'retrieveUserQuotaSummary' "$FAKE_CURL_LOG")" = 2 ] \
  || { echo "expected one quota summary request per client identity" >&2; exit 1; }
grep -Eq 'antigravity/ide/2\.6\.0' "$FAKE_CURL_LOG" && grep -Eq 'antigravity/cli/2\.6\.0' "$FAKE_CURL_LOG" \
  || { echo "expected antigravity/ide/2.6.0 and antigravity/cli/2.6.0 User-Agents" >&2; exit 1; }

# An explicit ANTIGRAVITY_USER_AGENT pins one identity: one request, no merge.
: > "$FAKE_CURL_LOG"
PINNED="$(ANTIGRAVITY_USER_AGENT="custom/1.0" FAKE_FETCH_MODE=split ANTIGRAVITY_STATE_DB="$DB" run_adapter)"
printf '%s' "$PINNED" | jq -e '[.[0].accounts[0].windows[].name] == ["Pinned Models (5h)"]' >/dev/null \
  || { echo "ANTIGRAVITY_USER_AGENT did not pin one identity: $PINNED" >&2; exit 1; }
[ "$(grep -c 'retrieveUserQuotaSummary' "$FAKE_CURL_LOG")" = 1 ] \
  || { echo "a pinned User-Agent must send a single quota summary request" >&2; exit 1; }

# The client version is overridable for forward compatibility.
: > "$FAKE_CURL_LOG"
rm -f "$FAKE_FETCH_COUNT_FILE"
ANTIGRAVITY_CLIENT_VERSION=2.7.0 FAKE_FETCH_MODE=fallback ANTIGRAVITY_STATE_DB="$DB" run_adapter >/dev/null
grep -Eq 'X-Client-Version[^0-9]*2\.7\.0' "$FAKE_CURL_LOG" \
  || { echo "expected overridden X-Client-Version 2.7.0 in curl args" >&2; exit 1; }
grep -Eq 'antigravity/ide/2\.7\.0' "$FAKE_CURL_LOG" \
  || { echo "expected overridden antigravity/ide/2.7.0 User-Agent in curl args" >&2; exit 1; }

: > "$FAKE_CURL_LOG"
rm -f "$FAKE_FETCH_COUNT_FILE"
PARTIAL="$(FAKE_FETCH_MODE=partial run_adapter)"
printf '%s' "$PARTIAL" | jq -e '
  .[0].provider == "antigravity"
  and .[0].error == null
  and (.[0].accounts | length) == 1
  and .[0].accounts[0].email == "one@example.invalid"
  and (.[0].accounts[0].windows | length) == 4
  and ([.[0].accounts[0].windows[].name] | index("Gemini Models (5h)")) != null
  and ([.[0].accounts[0].windows[].name] | index("Claude & OpenAI Models (Weekly)")) != null
  and ([.[0].accounts[0].windows[].name] | index("Claude & OpenAI Models (monthly)")) == null
  and .[0].usage.primary.name == "Claude & OpenAI Models (5h)"
  and .[0].usage.primary.usedPercent == 90
  and (.[0].accountErrors | length) == 1
  and .[0].accountErrors[0].email == "two@example.invalid"
  and .[0].accountErrors[0].code == 429
  and (.[0].accountErrors[0].stage | test("retrieveUserQuotaSummary|fetchAvailableModels"))
' >/dev/null

# Verify agy CLI token file fallback when secret-tool and IDE DB are not present
CLI_TOKEN_DIR="$TMP_ROOT/.gemini/antigravity-cli"
mkdir -p "$CLI_TOKEN_DIR"
cat > "$CLI_TOKEN_DIR/antigravity-oauth-token" <<EOF
{"token":{"access_token":"access-three","refresh_token":"$REFRESH_TWO"}}
EOF
rm -f "$DB" "$FAKE_BIN/sqlite3"
cat > "$FAKE_BIN/secret-tool" <<'SH'
#!/usr/bin/env bash
exit 1
SH
chmod +x "$FAKE_BIN/secret-tool"
FILE_FALLBACK="$(HOME="$TMP_ROOT" run_adapter)"
printf '%s' "$FILE_FALLBACK" | jq -e '
  .[0].provider == "antigravity"
  and .[0].error == null
  and (.[0].accounts | length) == 1
  and .[0].accounts[0].install == "CLI file"
  and .[0].accounts[0].email == "two@example.invalid"
  and (.[0].accounts[0].windows | length) == 4
' >/dev/null

# A summary-shaped response with no numeric quota must fail explicitly rather
# than being clamped to a fabricated 100% used window.
MALFORMED="$(FAKE_FETCH_MODE=malformed_summary HOME="$TMP_ROOT" run_adapter)"
printf '%s' "$MALFORMED" | jq -e '
  .[0].error.code == 1
  and (.[0].error.message | contains("no readable quota windows"))
' >/dev/null

HEALTH_FALLBACK="$(HOME="$TMP_ROOT" PATH="$FAKE_BIN:$PATH" "$ROOT/providers/get-provider-health" antigravity)"
printf '%s' "$HEALTH_FALLBACK" | jq -e '
  .[0].provider == "antigravity"
  and .[0].status == "ready"
' >/dev/null

echo "Antigravity live safeguards: OK"

# Issue #132: Antigravity ACP (Zed external agent) stores OAuth credentials at
# ~/.gemini/antigravity-acp/acp_token.json with a top-level refresh_token.
rm -rf "$TMP_ROOT/.gemini/antigravity-cli"
ACP_DIR="$TMP_ROOT/.gemini/antigravity-acp"
mkdir -p "$ACP_DIR"
cat > "$ACP_DIR/acp_token.json" <<EOF
{"client_id":"cid","client_secret":"csecret","refresh_token":"$REFRESH_TWO","token_uri":"https://oauth2.googleapis.com/token","scopes":["openid"]}
EOF
ACP_FALLBACK="$(HOME="$TMP_ROOT" run_adapter)"
printf '%s' "$ACP_FALLBACK" | jq -e '
  .[0].provider == "antigravity"
  and .[0].error == null
  and (.[0].accounts | length) == 1
  and .[0].accounts[0].install == "CLI file"
  and .[0].accounts[0].email == "two@example.invalid"
' >/dev/null

ACP_HEALTH="$(HOME="$TMP_ROOT" PATH="$FAKE_BIN:$PATH" "$ROOT/providers/get-provider-health" antigravity)"
printf '%s' "$ACP_HEALTH" | jq -e '.[0].provider == "antigravity" and .[0].status == "ready"' >/dev/null
