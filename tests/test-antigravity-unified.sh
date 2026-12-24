#!/usr/bin/env bash
# Offline contract for the unified Antigravity sign-in (issue #171), which the
# app and the agy CLI share: its own keyring entry and OAuth client, quota for
# an account without a Cloud Code project, and accounts only the running app
# can answer for.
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
# Google's behaviour as observed for the issue: each refresh token works only
# with its own client, and the quota summary refuses a request without a project.
cat > "$TMP/bin/curl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$FAKE_ARGV"
out="" url="" prev="" client="" token=""
for arg in "$@"; do
  [ "$prev" != -o ] || out="$arg"
  if [ "$prev" = --config ]; then
    cfg="$(cat "$arg")"; printf '%s\n' "$cfg" >> "$FAKE_CFG"
    case "$cfg" in *access-unified*) token=unified ;; *access-legacy*) token=legacy ;; esac
  fi
  case "$arg" in http*) url="$arg" ;; client_id=884354919052-*) client=unified ;; client_id=1071006060591-*) client=legacy ;; esac
  prev="$arg"
done
reply() { printf '%s' "$2" > "$out"; printf '%s' "$1"; exit 0; }
case "$url" in
  */token)
    refresh="$(cat)" owner=legacy email=old@example.invalid
    if [ "$refresh" = "$UNIFIED" ]; then owner=unified email=uni@example.invalid; fi
    [ "${FAKE_REFRESH:-ok}" != revoked ] || reply 400 '{"error":"invalid_grant","error_description":"Token has been expired or revoked."}'
    if [ "$client" != "$owner" ] || [ "${FAKE_REFRESH:-ok}" = unknown-client ]; then
      reply 401 '{"error":"unauthorized_client","error_description":"Unauthorized"}'
    fi
    claims="$(printf '{"email":"%s"}' "$email" | base64 | tr -d '\n=' | tr '+/' '-_')"
    reply 200 "{\"access_token\":\"access-$owner\",\"id_token\":\"x.$claims.x\"}" ;;
  *:loadCodeAssist)
    [ "${FAKE_LOAD:-ok}" != down ] || reply 503 '{"error":{"message":"backend unavailable"}}'
    [ "$token" != legacy ] || reply 200 '{"cloudaicompanionProject":"p-old","currentTier":{"name":"Starter"}}'
    reply 200 '{"allowedTiers":[],"ineligibleTiers":[],"isWorkspaceUser":false}' ;;
  *:retrieveUserQuotaSummary)
    [ "$token" = legacy ] || reply 403 '{"error":{"message":"SUBSCRIPTION_REQUIRED"}}'
    reply 200 '{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"gemini-weekly","window":"weekly","remainingFraction":0.7}]}]}' ;;
  https://aicode.googleapis.com/v1alpha:fetchQuotaStatus)
    case "${FAKE_AICODE:-ok}" in
      denied) reply 403 '{"error":{"message":"denied"}}' ;;
      empty) reply 200 '{"buckets":[]}' ;;
      down) exit 7 ;;
    esac
    cat "$FAKE_STATUS_FILE" > "$out"; printf 200 ;;
  https://127.0.0.1:44123/*/GetUserStatus) reply 200 '{"userStatus":{"email":"Uni@Example.invalid"}}' ;;
  https://127.0.0.1:44123/*/RetrieveUserQuotaSummary)
    reply 200 '{"response":{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"gemini-5h","window":"5h","remainingFraction":0.4}]}]}}' ;;
  *) reply 404 '{}' ;;
esac
SH
cat > "$TMP/bin/ss" <<'SH'
#!/usr/bin/env bash
printf 'LISTEN 0 128 127.0.0.1:44123 0.0.0.0:* users:(("language_server",pid=4242,fd=9))\n'
SH
printf '#!/usr/bin/env bash\nexit 1\n' > "$TMP/bin/pgrep"
chmod +x "$TMP/bin/"*
export PATH="$TMP/bin:$PATH" FAKE_STATUS_FILE="$ROOT/tests/fixtures/antigravity-quota-status-valid.json"

export AIOC_ANTIGRAVITY_ACCOUNTS='{"antigravity-uni":{"name":"Uni","email":"uni@example.invalid"},"antigravity-old":{"name":"Old","email":"old@example.invalid"}}'
app() {
  if [ "$1" = open ]; then
    printf '{"pid":4242,"httpsPort":44123,"csrfToken":"hub-secret"}' > "$DAEMON_DIR/hub_44124.json"
  else rm -f "$DAEMON_DIR/hub_44124.json"; fi
}
usage() { : > "$FAKE_ARGV"; : > "$FAKE_CFG"; env "${@:2}" bash "$ROOT/providers/get-provider-usage" "$1"; }
check() { jq -e "$2" <<<"$3" >/dev/null || fail "$1: $3"; }
APP='"Antigravity app (local language server)"'

# 1. App closed: the unified entry is found, refreshed with its own client on
#    the first try, and read without a project. Every window survives, the
#    5-hour one included, whose display name spells the number out.
app closed
out="$(usage antigravity)"
check "unified sign-in, app closed" '
  .[0].error == null and .[0].accountErrors == [] and (.[0].accounts | length) == 1
  and .[0].accounts[0].email == "uni@example.invalid" and .[0].accounts[0].install == "CLI keyring"
  and ([.[0].accounts[0].windows[] | [.name, .windowMinutes, .usedPercent]] == [
    ["Gemini Models (Weekly)", 10080, 20],
    ["Claude & OpenAI Models (5h)", 300, 60],
    ["Claude & OpenAI Models (Weekly)", 10080, 10]])' "$out"
[ "$(grep -c '/token' "$FAKE_ARGV")" = 1 ] || fail "the unified token was not refreshed with its own client first"
if grep -q 'retrieveUserQuotaSummary\|fetchAvailableModels' "$FAKE_ARGV"; then
  fail "a project-bound quota method was called without a project"
fi
for secret in "$UNIFIED" access-unified; do
  if grep -Fq "$secret" "$FAKE_ARGV" || [[ "$out" == *"$secret"* ]]; then fail "credential leaked: $secret"; fi
done
grep -q 'Bearer access-unified' "$FAKE_CFG" || fail "bearer token did not travel in the curl config"

# 2. Both entries, two accounts: both are listed, each on its own client. An
#    older entry for the same account, or with the same token, adds nothing.
out="$(usage antigravity FAKE_SLOTS=unified,legacy)"
check "two keyring entries" '.[0].accountErrors == []
  and ([.[0].accounts[].email] == ["uni@example.invalid", "old@example.invalid"])' "$out"
for same in FAKE_LEGACY_EMAIL=UNI@example.invalid "FAKE_LEGACY_TOKEN=$UNIFIED"; do
  out="$(usage antigravity FAKE_SLOTS=unified,legacy "$same")"
  check "one account in two entries" '(.[0].accounts | length) == 1 and .[0].accountErrors == []' "$out"
  [ "$(grep -c '/token' "$FAKE_ARGV")" = 1 ] || fail "one account was refreshed twice"
done

# 3. A unified token kept in the older entry still works: the other client is
#    tried only after Google answers unauthorized_client.
out="$(usage antigravity FAKE_SLOTS=legacy "FAKE_LEGACY_TOKEN=$UNIFIED")"
check "unified token in the older entry" '.[0].error == null and .[0].accounts[0].email == "uni@example.invalid"' "$out"
[ "$(grep -c '/token' "$FAKE_ARGV")" = 2 ] || fail "the second OAuth client was not tried"
out="$(usage antigravity FAKE_REFRESH=unknown-client)"
check "no known client" '.[0].error.code == 401 and (.[0].error.message | contains("any known OAuth client"))
  and .[0].accountErrors[0].email == "Uni@example.invalid"' "$out"
out="$(usage antigravity FAKE_REFRESH=revoked)"
check "revoked token" '.[0].error.code == 400 and (.[0].error.message | contains("revoked"))' "$out"
[ "$(grep -c '/token' "$FAKE_ARGV")" = 1 ] || fail "a revoked token was sent to the second client"

# 4. No project and no answer from the second endpoint is an error, never 0%.
for case in denied:403:'HTTP 403' empty:1:'no readable quota windows' down:1:'could not reach Google'; do
  IFS=: read -r mode code text <<<"$case"
  out="$(usage antigravity "FAKE_AICODE=$mode")"
  jq -e --argjson code "$code" --arg text "$text" '.[0].usage == null and .[0].error.code == $code
    and .[0].accountErrors[0].stage == "fetchQuotaStatus"
    and (.[0].error.message | contains("cloudaicompanionProject") and contains($text))' <<<"$out" >/dev/null \
    || fail "fetchQuotaStatus $mode: $out"
done

# 5. App open: its own answer covers the account when the keyring cannot be
#    read, when the token cannot be refreshed and when loadCodeAssist fails.
app open
for state in FAKE_SLOTS=none FAKE_REFRESH=revoked FAKE_LOAD=down FAKE_LOAD=ok; do
  out="$(usage antigravity "$state")"
  check "app open, $state" ".[0].error == null and .[0].accountErrors == [] and (.[0].accounts | length) == 1
    and .[0].accounts[0].loginMethod == $APP and .[0].accounts[0].windows[0].usedPercent == 60" "$out"
  if grep -q 'fetchQuotaStatus' "$FAKE_ARGV"; then fail "the cloud was asked although the app answered ($state)"; fi
done
grep -q 'hub-secret' "$FAKE_ARGV" && fail "CSRF token reached a command line"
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

echo 'OK: unified Antigravity sign-in, OAuth clients, projectless quota and app-only accounts'
