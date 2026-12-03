#!/usr/bin/env bash
# Offline contract for tracked Antigravity accounts (antigravity-<id>): each
# card keeps only the session signed in to its email, reports that account's
# plan, never touches another account's quota, and fails honestly when the
# account is missing or misconfigured.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

export HOME="$TMP/home" XDG_CACHE_HOME="$TMP/cache" XDG_CONFIG_HOME="$TMP/config"
export ANTIGRAVITY_NO_LOCAL_RPC=1 ANTIGRAVITY_API_BASE_URL="https://fake.antigravity.invalid"
export FAKE_LOG="$TMP/curl.log" FAKE_CFG="$TMP/cfg.log"
export REFRESH_ONE='1//ONEONEONEONEONEONEONEONEONEONEONE' REFRESH_TWO='1//TWOTWOTWOTWOTWOTWOTWOTWOTWOTWOTWO'
mkdir -p "$TMP/bin" "$HOME" \
  "$XDG_CONFIG_HOME/Antigravity IDE/User/globalStorage" "$XDG_CONFIG_HOME/Antigravity/User/globalStorage"
: > "$XDG_CONFIG_HOME/Antigravity IDE/User/globalStorage/state.vscdb"
: > "$XDG_CONFIG_HOME/Antigravity/User/globalStorage/state.vscdb"

# Each install holds a different account.
cat > "$TMP/bin/sqlite3" <<'SH'
#!/usr/bin/env bash
case "$1" in
  *"Antigravity IDE"*) printf '%s\n' "$REFRESH_ONE" ;;
  *) printf '%s\n' "$REFRESH_TWO" ;;
esac
SH
cat > "$TMP/bin/secret-tool" <<'SH'
#!/usr/bin/env bash
exit 1
SH
# The bearer token arrives in a --config file; the fake answers per account.
cat > "$TMP/bin/curl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
out="" url="" token="" prev=""
for arg in "$@"; do
  [ "$prev" != -o ] || out="$arg"
  if [ "$prev" = --config ]; then
    cfg="$(cat "$arg")"; printf '%s\n' "$cfg" >> "$FAKE_CFG"
    case "$cfg" in *access-one*) token=one ;; *access-two*) token=two ;; esac
  fi
  case "$arg" in http*) url="$arg" ;; esac
  prev="$arg"
done
printf '%s %s\n' "${url##*/}" "$token" >> "$FAKE_LOG"
case "$url" in
  */token)
    refresh="$(cat)"
    if [ "$refresh" = "$REFRESH_TWO" ]; then
      [ "${FAKE_TWO_REFRESH:-ok}" = ok ] || { printf '{"error_description":"Token has been expired or revoked."}' > "$out"; printf 400; exit 0; }
      email="Two@Example.invalid" access=access-two
    else
      email="one@example.invalid" access=access-one
    fi
    payload="$(printf '{"email":"%s"}' "$email" | base64 | tr -d '\n=' | tr '+/' '-_')"
    printf '{"access_token":"%s","id_token":"x.%s.x"}' "$access" "$payload" > "$out"; printf 200 ;;
  */v1internal:loadCodeAssist)
    if [ "$token" = one ] && [ "${FAKE_ONE_LCA:-ok}" != ok ]; then
      printf '{"error":{"message":"denied"}}' > "$out"; printf 403; exit 0
    fi
    if [ "$token" = one ]; then
      printf '{"cloudaicompanionProject":"p-one","currentTier":{"id":"standard-tier","name":"Antigravity"},"paidTier":{"id":"g1-pro-tier","name":"Google AI Pro"}}' > "$out"
    else
      printf '{"cloudaicompanionProject":{"id":"p-two"},"currentTier":{"id":"free-tier","name":"Antigravity\\u0007 Starter"}}' > "$out"
    fi
    printf 200 ;;
  */v1internal:retrieveUserQuotaSummary)
    if [ "$token" = one ]; then fraction=0.25; else fraction=0.9; fi
    printf '{"groups":[{"displayName":"Gemini Models","buckets":[{"bucketId":"g-weekly","window":"weekly","remainingFraction":%s,"resetTime":"2026-12-10T00:00:00Z"}]}]}' "$fraction" > "$out"
    printf 200 ;;
  *) printf '{}' > "$out"; printf 404 ;;
esac
SH
chmod +x "$TMP/bin/"*
export PATH="$TMP/bin:$PATH"

export AIOC_ANTIGRAVITY_ACCOUNTS
AIOC_ANTIGRAVITY_ACCOUNTS='{"antigravity-one":{"name":"Work","email":"ONE@example.invalid"},"antigravity-two":{"name":"Personal","email":"two@example.invalid"},"antigravity-gone":{"name":"Gone","email":"gone@example.invalid"},"antigravity-bad":{"name":"Bad","email":"not an email"}}'
usage() { : > "$FAKE_LOG"; bash "$ROOT/providers/get-provider-usage" "$1"; }

# 1. Every card at once: the combined card keeps both accounts; each tracked
#    card keeps only its own, under its own provider ID, with its own plan.
out="$(usage antigravity,antigravity-one,antigravity-two,antigravity-gone,antigravity-bad,antigravity-ghost)"
jq -e '
  length == 6
  and .[0].provider == "antigravity" and (.[0].accounts | length) == 2
  and ([.[0].accounts[].plan] == ["Google AI Pro", "Antigravity Starter"])
  and .[1].provider == "antigravity-one" and .[1].error == null
  and .[1].usage.identity.providerID == "antigravity-one"
  and .[1].usage.identity.accountEmail == "one@example.invalid"
  and .[1].usage.identity.plan == "Google AI Pro"
  and (.[1].accounts | length) == 1 and .[1].accounts[0].windows[0].usedPercent == 75
  and .[2].provider == "antigravity-two" and .[2].usage.identity.accountEmail == "Two@Example.invalid"
  and .[2].usage.identity.plan == "Antigravity Starter" and .[2].accounts[0].windows[0].usedPercent == 10
  and .[3].provider == "antigravity-gone" and .[3].usage == null
  and .[3].error.kind == "authentication" and (.[3].error.message | contains("gone@example.invalid is not signed in"))
  and .[4].provider == "antigravity-bad" and .[4].error.kind == "configuration"
  and .[5].provider == "antigravity-ghost" and .[5].error.kind == "configuration"
' <<<"$out" >/dev/null || fail "tracked account cards: $out"

# 2. A tracked card never asks for another account's quota.
usage antigravity-one >/dev/null
grep -q 'loadCodeAssist one' "$FAKE_LOG" || fail "the tracked account was not asked"
if grep -Eq '(loadCodeAssist|retrieveUserQuotaSummary) two' "$FAKE_LOG"; then
  fail "a tracked card asked for another account's quota"
fi

# 3. Errors stay with their account: a failed refresh of the other session is
#    not this card's error, and an account whose own session cannot be
#    refreshed says so instead of claiming it is signed out.
out="$(FAKE_TWO_REFRESH=revoked usage antigravity-one,antigravity-two)"
jq -e '
  .[0].error == null and (.[0].accountErrors | length) == 0
  and .[1].error.kind == "authentication" and (.[1].error.message | contains("could not be refreshed"))
' <<<"$out" >/dev/null || fail "refresh failure scoping: $out"
out="$(FAKE_ONE_LCA=denied usage antigravity-one,antigravity-two)"
jq -e '
  .[0].error.code == 403 and .[0].accountErrors[0].stage == "loadCodeAssist"
  and .[0].accountErrors[0].email == "one@example.invalid"
  and .[1].error == null and (.[1].accountErrors | length) == 0
' <<<"$out" >/dev/null || fail "per-account loadCodeAssist error: $out"

# 4. Malformed maps never run a request and never evaluate shell input.
for accounts in '{}' '{broken' '["x"]' '{"antigravity-one":{"email":42}}' '{"antigravity-one":"one@example.invalid"}' \
    '{"antigravity-one":{"email":"one@example.invalid$(touch '"$TMP"'/pwned)"}}'; do
  out="$(AIOC_ANTIGRAVITY_ACCOUNTS="$accounts" usage antigravity-one)"
  jq -e '.[0].provider == "antigravity-one" and .[0].error.kind == "configuration"' <<<"$out" >/dev/null \
    || fail "malformed map accepted: $accounts"
  [ ! -s "$FAKE_LOG" ] || fail "malformed map made a request: $accounts"
done
[ ! -e "$TMP/pwned" ] || fail "the account map was evaluated as shell input"

# 5. Readiness follows the account's configuration, offline.
health="$(bash "$ROOT/providers/get-provider-health" antigravity-one,antigravity-bad,antigravity-ghost)"
jq -e '
  (.[] | select(.provider == "antigravity-one") | .status == "ready")
  and (.[] | select(.provider == "antigravity-bad") | .status == "missing" and .detail == "Invalid Antigravity account email")
  and (.[] | select(.provider == "antigravity-ghost") | .status == "missing")
' <<<"$health" >/dev/null || fail "readiness: $health"

# 6. No credential reaches output, argv or logs.
all="$(usage antigravity,antigravity-one,antigravity-two)$health"
for secret in "$REFRESH_ONE" "$REFRESH_TWO" access-one access-two; do
  [[ "$all" != *"$secret"* ]] || fail "credential in output: $secret"
done
! grep -Fq "$REFRESH_ONE" "$FAKE_LOG" || fail "refresh token on a command line"
grep -q 'Bearer access-one' "$FAKE_CFG" || fail "bearer token did not travel in the curl config"

echo 'OK: tracked Antigravity accounts, per-account plan, scoping, errors and readiness'
