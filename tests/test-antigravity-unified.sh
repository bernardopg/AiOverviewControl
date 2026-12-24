#!/usr/bin/env bash
# Offline contract for the unified Antigravity sign-in (issues #171 and #173),
# which the app and the agy CLI share: its own keyring entry, token file, OAuth
# client and account track header, and accounts only the running app can answer
# for. The fake Google answers as the real one did on 2026-12-24.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

unset "${!ANTIGRAVITY_@}"
export HOME="$TMP/home" XDG_CACHE_HOME="$TMP/cache" XDG_CONFIG_HOME="$TMP/config"
export ANTIGRAVITY_PROC_DIR="$TMP/proc" FAKE_ARGV="$TMP/argv.log" FAKE_CFG="$TMP/cfg.log"
export UNIFIED='1//unified-refresh-token-0123456789abcdef' LEGACY='1//legacy-refresh-token-0123456789abcdef'
DAEMON_DIR="$HOME/.gemini/antigravity/daemon"
mkdir -p "$TMP/bin" "$DAEMON_DIR" "$XDG_CONFIG_HOME" "$TMP/proc/4242"

# The two keyring entries. A payload names its account unless FAKE_UNNAMED=1.
cat > "$TMP/bin/secret-tool" <<'SH'
#!/usr/bin/env bash
payload() {
  if [ "${FAKE_UNNAMED:-0}" = 1 ]; then printf '{"token":{"refresh_token":"%s"}}' "$1"
  else printf '{"auth_method":"oauth","id_token_email":"%s","token":{"access_token":"stale-access","refresh_token":"%s"}}' "$2" "$1"; fi
}
case "$*" in
  "lookup service gemini username antigravity-unified")
    [[ "${FAKE_SLOTS:-unified}" == *unified* ]] || exit 1; payload "$UNIFIED" Uni@example.invalid ;;
  "lookup service gemini username antigravity")
    [[ "${FAKE_SLOTS:-unified}" == *legacy* ]] || exit 1; payload "${FAKE_LEGACY_TOKEN:-$LEGACY}" "${FAKE_LEGACY_EMAIL:-old@example.invalid}" ;;
  *) exit 1 ;;
esac
SH
# Each refresh token works only with its own client. Without the account track
# header a unified token gets no project and no quota summary. The second backend
# (aicode) reports a used account as unused, so the adapter must never ask it.
cat > "$TMP/bin/curl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$FAKE_ARGV"
out="" url="" prev="" client="" token="" track=""
for arg in "$@"; do
  [ "$prev" != -o ] || out="$arg"
  if [ "$prev" = --config ]; then
    cfg="$(cat "$arg")"; printf '%s\n' "$cfg" >> "$FAKE_CFG"
    case "$cfg" in *access-unified*) token=unified ;; *access-legacy*) token=legacy ;; esac
  fi
  case "$arg" in http*) url="$arg" ;; "X-Aicode-Account-Track: consumer") track=1 ;; client_id=884354919052-*) client=unified ;; client_id=1071006060591-*) client=legacy ;; esac
  prev="$arg"
done
reply() { printf '%s' "$2" > "$out"; printf '%s' "$1"; exit 0; }
case "$url" in
  */token)
    refresh="$(cat)" owner=legacy email=old@example.invalid
    if [ "$refresh" = "$UNIFIED" ]; then owner=unified email=uni@example.invalid; fi
    [ "${FAKE_OLD_IS_UNI:-0}" = 0 ] || email=uni@example.invalid
    [ "${FAKE_REFRESH:-ok}" != revoked ] || reply 400 '{"error":"invalid_grant","error_description":"Token has been expired or revoked."}'
    if [ "$client" != "$owner" ] || [ "${FAKE_REFRESH:-ok}" = unknown-client ]; then
      reply 401 '{"error":"unauthorized_client","error_description":"Unauthorized"}'
    fi
    claims="$(printf '{"email":"%s"}' "$email" | base64 | tr -d '\n=' | tr '+/' '-_')"
    reply 200 "{\"access_token\":\"access-$owner\",\"id_token\":\"x.$claims.x\"}" ;;
  *:loadCodeAssist)
    [ "${FAKE_LOAD:-ok}" != down ] || reply 503 '{"error":{"message":"backend unavailable"}}'
    [ "${FAKE_LOAD:-ok}" != "$token-down" ] || reply 503 '{"error":{"message":"backend unavailable"}}'
    [ "$token$track" != unified ] || reply 200 '{"allowedTiers":[],"ineligibleTiers":[{"reasonCode":"GOOGLE_TOS_NOT_SUPPORTED_BY_CLIENT"}],"isWorkspaceUser":false}'
    reply 200 "{\"cloudaicompanionProject\":\"p-$token\",\"paidTier\":{\"name\":\"Starter $token\"}}" ;;
  *:retrieveUserQuotaSummary)
    [ "$token$track" != unified ] || reply 403 '{"error":{"message":"You do not have a valid license of this product."}}'
    [ "${FAKE_QUOTA:-ok}" != "$token-limited" ] || reply 429 '{"error":{"message":"slow down"}}'
    gemini='{"displayName":"Gemini Models","buckets":[{"bucketId":"gemini-weekly","window":"weekly","remainingFraction":0.7,"resetTime":"2026-12-31T16:10:32Z"}]}'
    claude='{"displayName":"Claude and GPT models","buckets":[{"bucketId":"3p-5h","window":"5h","remainingFraction":0.9}]}'
    if [ "${FAKE_QUOTA:-ok}" = no-gemini ]; then reply 200 "{\"groups\":[$claude]}"; fi
    reply 200 "{\"groups\":[$gemini,$claude]}" ;;
  https://aicode.googleapis.com/*)
    reply 200 '{"quotaSummary":{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"gemini-weekly","refreshWindowLabel":"weekly","remainingFraction":1}]}]}}' ;;
  "$APP_SCHEME"://127.0.0.1:44123/*/GetUserStatus) reply 200 '{"userStatus":{"email":"Uni@Example.invalid"}}' ;;
  "$APP_SCHEME"://127.0.0.1:44123/*/RetrieveUserQuotaSummary)
    reply 200 '{"response":{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"gemini-weekly","window":"weekly","remainingFraction":1}]}]}}' ;;
  http://127.0.0.1:*|https://127.0.0.1:*) exit 35 ;;
  *) reply 404 '{}' ;;
esac
SH
cat > "$TMP/bin/ss" <<'SH'
#!/usr/bin/env bash
printf 'LISTEN 0 128 127.0.0.1:44123 0.0.0.0:* users:(("language_server",pid=4242,fd=9))\n'
SH
printf '#!/usr/bin/env bash\nexit 1\n' > "$TMP/bin/pgrep"
chmod +x "$TMP/bin/"*
export PATH="$TMP/bin:$PATH" APP_SCHEME=http

export AIOC_ANTIGRAVITY_ACCOUNTS='{"antigravity-uni":{"name":"Uni","email":"uni@example.invalid"},"antigravity-old":{"name":"Old","email":"old@example.invalid"}}'
# Antigravity 2.42 serves plain HTTP and writes `"httpsPort": 0`. A
# descriptor without that port means the same.
app() {
  case "$1" in
    open) APP_SCHEME=http; printf '{"pid":4242,"httpsPort":0,"httpPort":44123,"csrfToken":"hub-secret"}' > "$DAEMON_DIR/hub_44123.json" ;;
    open-no-https) APP_SCHEME=http; printf '{"pid":4242,"httpPort":44123,"csrfToken":"hub-secret"}' > "$DAEMON_DIR/hub_44123.json" ;;
    open-https) APP_SCHEME=https; printf '{"pid":4242,"httpsPort":44123,"httpPort":44124,"csrfToken":"hub-secret"}' > "$DAEMON_DIR/hub_44123.json" ;;
    closed) rm -f "$DAEMON_DIR/hub_44123.json" ;;
  esac
}
usage() {
  : > "$FAKE_ARGV"; : > "$FAKE_CFG"
  env "${@:2}" bash "$ROOT/providers/get-provider-usage" "$1"
  # It reports a used account as unused (issue #173).
  if grep -q 'aicode.googleapis.com' "$FAKE_ARGV"; then fail "the shadow quota backend was asked"; fi
}
asked() { grep -c "$1" "$FAKE_ARGV" || true; }
check() { jq -e "$2" <<<"$3" >/dev/null || fail "$1: $3"; }
APP='"Antigravity app (local language server)"'

REAL='([.[0].accounts[0].windows[] | [.name, .usedPercent, .resetsAt]] == [
    ["Gemini Models (Weekly)", 30, "2026-12-31T16:10:32Z"], ["Claude & OpenAI Models (5h)", 10, null]])'

# 1. App closed: the unified entry is found, refreshed with its own client on
#    the first try, and read through its project like any other account.
app closed
out="$(usage antigravity)"
check "unified sign-in, app closed" ".[0].error == null and .[0].accountErrors == [] and (.[0].accounts | length) == 1
  and .[0].accounts[0].email == \"uni@example.invalid\" and .[0].accounts[0].install == \"CLI keyring\"
  and .[0].accounts[0].plan == \"Starter unified\" and $REAL" "$out"
[ "$(asked '/token')" = 1 ] || fail "the unified token was not refreshed with its own client first"
[ "$(asked 'googleapis.com/v1internal')" = "$(asked 'X-Aicode-Account-Track: consumer')" ] \
  || fail "a Cloud Code request left without the account track"
for secret in "$UNIFIED" access-unified; do
  if grep -Fq "$secret" "$FAKE_ARGV" || [[ "$out" == *"$secret"* ]]; then fail "credential leaked: $secret"; fi
done
grep -q 'Bearer access-unified' "$FAKE_CFG" || fail "bearer token did not travel in the curl config"

# 2. Both entries, two accounts: both are listed, each on its own client, and
#    only the unified one names a track.
out="$(usage antigravity FAKE_SLOTS=unified,legacy)"
check "two keyring entries" '.[0].accountErrors == []
  and ([.[0].accounts[] | [.email, .plan]] == [["uni@example.invalid", "Starter unified"], ["old@example.invalid", "Starter legacy"]])' "$out"
usage antigravity FAKE_SLOTS=legacy >/dev/null
[ "$(asked 'X-Aicode-Account-Track')" = 0 ] || fail "the older sign-in named an account track"

# 3. Both entries, one account (issue #173): it is read once, with its real
#    numbers. When either sign-in cannot be read the other one answers, and the
#    failure is not shown beside a good reading.
for same in FAKE_LEGACY_EMAIL=UNI@example.invalid "FAKE_LEGACY_TOKEN=$UNIFIED"; do
  out="$(usage antigravity FAKE_SLOTS=unified,legacy "$same")"
  check "one account in two entries" "(.[0].accounts | length) == 1 and .[0].accountErrors == [] and $REAL" "$out"
  [ "$(asked '/token')" = 1 ] || fail "one account was refreshed twice"
done
for broken in FAKE_LOAD=unified-down FAKE_QUOTA=unified-limited; do
  out="$(usage antigravity FAKE_SLOTS=unified,legacy FAKE_LEGACY_EMAIL=uni@example.invalid FAKE_OLD_IS_UNI=1 "$broken")"
  check "$broken, older entry answers" ".[0].error == null and .[0].accountErrors == [] and (.[0].accounts | length) == 1
    and .[0].accounts[0].plan == \"Starter legacy\" and $REAL" "$out"
done
out="$(usage antigravity FAKE_SLOTS=unified,legacy FAKE_LOAD=unified-down)"
check "another account's failure stays visible" '(.[0].accounts | map(.email)) == ["old@example.invalid"]
  and [.[0].accountErrors[] | [.email, .stage, .code]] == [["uni@example.invalid", "loadCodeAssist", 503]]' "$out"

# 4. A unified token kept in the older entry still works: the other client is
#    tried only after Google answers unauthorized_client, and the track follows
#    the client that worked.
out="$(usage antigravity FAKE_SLOTS=legacy "FAKE_LEGACY_TOKEN=$UNIFIED")"
check "unified token in the older entry" ".[0].error == null and .[0].accounts[0].email == \"uni@example.invalid\" and $REAL" "$out"
[ "$(asked '/token')" = 2 ] || fail "the second OAuth client was not tried"
out="$(usage antigravity FAKE_REFRESH=unknown-client)"
check "no known client" '.[0].error.code == 401 and (.[0].error.message | contains("any known OAuth client"))
  and .[0].accountErrors[0].email == "Uni@example.invalid"' "$out"
out="$(usage antigravity FAKE_REFRESH=revoked)"
check "revoked token" '.[0].error.code == 400 and (.[0].error.message | contains("revoked"))' "$out"
[ "$(asked '/token')" = 1 ] || fail "a revoked token was sent to the second client"

# Without a desktop keyring the same sign-in is kept in a file.
TOKEN_FILE="$HOME/.gemini/jetski-standalone-oauth-token-unified"
printf '{"auth_method":"consumer","id_token_email":"uni@example.invalid","unified":true,"token":{"refresh_token":"%s"}}' "$UNIFIED" > "$TOKEN_FILE"
out="$(usage antigravity FAKE_SLOTS=none)"
check "unified token file" ".[0].error == null and .[0].accounts[0].install == \"CLI file\" and $REAL" "$out"
HEALTH="$(FAKE_SLOTS=none bash "$ROOT/providers/get-provider-health" antigravity)"
check "health with a unified token file" '.[0].status == "ready" and .[0].evidence.kind == "login"' "$HEALTH"
rm -f "$TOKEN_FILE"

# 5. App open. Its cached answer (here still unused) never replaces the cloud's
#    numbers; it adds a group the cloud leaves out, and stands in when the
#    keyring, the refresh, loadCodeAssist or the quota request fails.
for mode in open open-no-https open-https; do
  app "$mode"
  out="$(usage antigravity)"
  check "app $mode, cloud leads" ".[0].accounts[0].loginMethod == \"CLI OAuth (refreshed)\" and $REAL" "$out"
  out="$(usage antigravity FAKE_QUOTA=no-gemini)"
  check "app $mode, missing group" '[.[0].accounts[0].windows[] | [.name, .usedPercent]] == [
    ["Gemini Models (Weekly)", 0], ["Claude & OpenAI Models (5h)", 10]]' "$out"
  for state in FAKE_SLOTS=none FAKE_REFRESH=revoked FAKE_LOAD=down FAKE_QUOTA=unified-limited; do
    out="$(usage antigravity "$state")"
    check "app $mode, $state" ".[0].error == null and .[0].accountErrors == [] and (.[0].accounts | length) == 1
      and .[0].accounts[0].loginMethod == $APP and .[0].accounts[0].windows[0].usedPercent == 0" "$out"
  done
  grep -q 'hub-secret' "$FAKE_ARGV" && fail "CSRF token reached a command line"
done
app open
# A stored sign-in the cloud answers for wins over the app's cached answer.
out="$(usage antigravity FAKE_SLOTS=unified,legacy FAKE_LEGACY_EMAIL=uni@example.invalid FAKE_OLD_IS_UNI=1 FAKE_LOAD=unified-down)"
check "app open, older entry answers" ".[0].accounts[0].plan == \"Starter legacy\" and (.[0].accounts | length) == 1 and $REAL" "$out"
# Another stored account keeps its own cloud numbers beside the app's.
out="$(usage antigravity FAKE_SLOTS=legacy)"
check "app account beside a stored one" "([.[0].accounts[] | [.email, .loginMethod]] == [
  [\"old@example.invalid\", \"CLI OAuth (refreshed)\"], [\"uni@example.invalid\", $APP]])" "$out"
out="$(usage antigravity FAKE_SLOTS=none ANTIGRAVITY_NO_LOCAL_RPC=1)"
check "local server opt-out" '.[0].error.code == 2 and (.[0].error.message | contains("No usable Antigravity session"))' "$out"

# 6. Tracked cards: the app's answer reaches only the card of its account, and
#    a stored session that names another account is not even refreshed.
out="$(usage antigravity-uni,antigravity-old FAKE_SLOTS=none)"
check "tracked cards, app open" ".[0].error == null and .[0].accounts[0].loginMethod == $APP
  and .[1].usage == null and (.[1].error.message | contains(\"old@example.invalid is not signed in\"))" "$out"
app closed
out="$(usage antigravity-old FAKE_REFRESH=revoked)"
check "another account's session" '.[0].error.kind == "authentication" and (.[0].error.message | contains("is not signed in"))' "$out"
if grep -q '/token' "$FAKE_ARGV"; then fail "a tracked card refreshed another account's session"; fi
out="$(usage antigravity-uni FAKE_REFRESH=revoked)"
check "own session, named" '.[0].error.code == 400 and (.[0].error.message | contains("revoked"))' "$out"
out="$(usage antigravity-uni FAKE_REFRESH=revoked FAKE_UNNAMED=1)"
check "own session, unnamed" '.[0].error.kind == "authentication" and (.[0].error.message | contains("could not be refreshed"))' "$out"

echo 'OK: unified Antigravity sign-in, OAuth clients, account track and the running app'
