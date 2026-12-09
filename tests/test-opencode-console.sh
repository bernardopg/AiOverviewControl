#!/usr/bin/env bash
# OpenCode Console adapter — fake-curl fixture test. The billing fixtures
# follow the routes the Console's Billing pages read (drawer status, ledger,
# request logs); the usage fixture follows the documented export columns
# (opencode.ai/docs/console/api/usage-export). {{Dn}} days are rewritten to
# "n days ago", and the export's lines end in \r\n as the real ones do.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FIX="$ROOT/tests/fixtures"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export XDG_CACHE_HOME="$TMP/cache"
mkdir -p "$TMP/bin" "$TMP/r"

day() { date -u -d "$(date -u +%Y-%m-%d) -$1 days" +%Y-%m-%d; }
days() { sed -e "s/{{D0}}/$(day 0)/g" -e "s/{{D2}}/$(day 2)/g" -e "s/{{D10}}/$(day 10)/g" "$@"; }
days -e 's/\r$//' -e 's/$/\r/' "$FIX/opencode-console-usage.csv" >"$TMP/usage.csv"
days "$FIX/opencode-console-ledger.json" >"$TMP/ledger.json"

# Fake curl: answers each route from $FAKE_DIR/<route>.body and .code, and
# logs headers and URLs like the real transport the adapter uses. The
# request-logs route answers page 2 when the URL carries a cursor.
cat >"$TMP/bin/curl" <<'STUB'
#!/usr/bin/env bash
# Adapters pass secret headers through --config files; expand them back to -H.
_cfg=(); while [ $# -gt 0 ]; do if [ "$1" = --config ] || [ "$1" = -K ]; then while IFS= read -r _l; do case "$_l" in 'header = "'*) _v="${_l#header = \"}"; _cfg+=(-H "${_v%\"}") ;; esac; done < "$2"; shift 2; else _cfg+=("$1"); shift; fi; done; set -- "${_cfg[@]}"
out=""; write_code=0; route=""; args=("$@")
for ((i = 0; i < ${#args[@]}; i++)); do
  case "${args[$i]}" in
    -o) out="${args[$((i + 1))]}" ;;
    -w) write_code=1 ;;
    -H) printf 'H %s\n' "${args[$((i + 1))]}" >>"$FAKE_LOG" ;;
    http*)
      printf 'U %s\n' "${args[$i]}" >>"$FAKE_LOG"
      case "${args[$i]}" in
        */billing/drawer/status) route=status ;;
        */billing/ledger) route=ledger ;;
        */request-logs*cursor=*) route=logs2 ;;
        */request-logs*) route=logs ;;
        */usage/export*) route=usage ;;
      esac ;;
  esac
done
[ -z "$out" ] || cp "$FAKE_DIR/$route.body" "$out"
[ "$write_code" -eq 0 ] || cat "$FAKE_DIR/$route.code"
exit 0
STUB
chmod +x "$TMP/bin/curl"

fail() { echo "FAIL: $1" >&2; exit 1; }
# answer ROUTE BODY_FILE [STATUS]
answer() { cp "$2" "$TMP/r/$1.body"; printf '%s' "${3:-200}" >"$TMP/r/$1.code"; }
defaults() {
  rm -rf "$XDG_CACHE_HOME"
  answer status "$FIX/opencode-console-status.json"
  answer ledger "$TMP/ledger.json"
  answer logs "$FIX/opencode-console-request-logs-1.json"
  answer logs2 "$FIX/opencode-console-request-logs-2.json"
  answer usage "$TMP/usage.csv"
}
run() {
  : >"$TMP/log"
  env -u AIOC_VAULT_OPENCODE_CONSOLE PATH="$TMP/bin:$PATH" FAKE_LOG="$TMP/log" FAKE_DIR="$TMP/r" \
    OPENCODE_CONSOLE_API_KEY="${1-oc_sk_test}" \
    "$ROOT/providers/get-provider-usage" opencode-console 2>/dev/null
}
field() { jq -r ".[0].$1" <<<"$out"; }
printf 'Forbidden\n' >"$TMP/denied.txt"

# shellcheck disable=SC2016 # literal dollar amounts throughout
{
# 1. Owner key. The last credit purchase is the $50 one two days ago. The
# balance right after it = 30.75 now + 1.75 spent on the rest of that day
# (request logs, two pages; the anthropic request is billed by its provider)
# + 6.25 on the whole days since (export rows after that day) = 38.75.
defaults
out="$(run)"
[ "$(field source)" = "opencode-console-api" ] || fail "source"
[ "$(field usage.primary.displayValue)" = '$30.75' ] || fail "balance amount in the pill"
[ "$(field usage.primary.isBalance)" = "true" ] || fail "balance window"
[ "$(field usage.primary.hasLimit)" = "true" ] || fail "balance measured against the post-top-up balance"
[ "$(field usage.primary.usedPercent)" = "20.65" ] || fail "percent (1 - 30.75/38.75)"
[ "$(field usage.primary.resetDescription)" = "Since top-up · $(day 2)" ] || fail "top-up label"
[ "$(field usage.secondary.displayValue)" = '$6.25 · 15 req' ] || fail "today"
[ "$(field usage.tertiary.displayValue)" = '$9.25 · claude-sonnet-5-5 $5.00 · gpt-6.2-sol $4.25' ] || fail "week and top models"
[ "$(field usage.tertiary.resetDescription)" = "Week and top models" ] || fail "week label the widget translates"
[ "$(field billing.credits.balance)" = "30.75" ] || fail "billing balance"
[ "$(field credits.remaining)" = "\$30.75 available · \$38.75 after the \$50.00 top-up on $(day 2) · auto-recharge off" ] || fail "credits text"
grep -qx 'H Authorization: Bearer oc_sk_test' "$TMP/log" || fail "auth header"
grep -qx 'U https://opencode.ai/console/api/billing/ledger' "$TMP/log" || fail "ledger URL"
since=$(( $(date -u -d "$(day 2)T10:00:00Z" +%s) * 1000 ))
until=$(( $(date -u -d "$(day 1)" +%s) * 1000 ))
grep -qx "U https://opencode.ai/console/api/request-logs?since=${since}&until=${until}&outcome=succeeded&limit=100" "$TMP/log" \
  || fail "request logs bounded to the rest of the top-up day"
grep -q 'request-logs.*&cursor=%7B%22v%22%3A2' "$TMP/log" || fail "second page asked with the encoded cursor"

# 2. The baseline is final once the top-up day is over: the next refresh
# reads it from the cache and asks no request logs.
out="$(run)"
[ "$(field usage.primary.usedPercent)" = "20.65" ] || fail "cached baseline"
! grep -q 'request-logs' "$TMP/log" || fail "request logs asked again"

# 3. A top-up today is priced from the logs alone and not cached.
defaults
jq --arg t "$(day 0)T00:00:01.000Z" '.[0].createdAt = $t' "$TMP/ledger.json" >"$TMP/today.json"
answer ledger "$TMP/today.json"
out="$(run)"
[ "$(field usage.primary.usedPercent)" = "5.38" ] || fail "same-day baseline (1 - 30.75/32.50)"
[ ! -f "$XDG_CACHE_HOME/AiOverviewControl/opencode-console-baseline.json" ] || fail "same-day baseline cached"
out="$(run)"
grep -q 'request-logs' "$TMP/log" || fail "same-day baseline recomputed"

# 4. An older top-up asks the 30-day export for the days since.
defaults
jq '.[0].createdAt = .[2].createdAt' "$TMP/ledger.json" >"$TMP/older.json"
answer ledger "$TMP/older.json"
out="$(run)"
grep -q 'usage/export?range=30d' "$TMP/log" || fail "30d export for an older top-up"

# 5. Request logs refused: no baseline, the balance alone as an amount.
defaults
answer logs "$TMP/denied.txt" 403
out="$(run)"
[ "$(field usage.primary.isBalance)" = "true" ] || fail "balance window without a baseline"
[ "$(field usage.primary.displayValue)" = '$30.75' ] || fail "balance amount"
[ "$(field usage.primary.hasLimit)" = "null" ] || fail "no bar without a baseline"
[ "$(field credits.remaining)" = "\$30.75 available · last top-up \$50.00 on $(day 2) · auto-recharge off" ] || fail "credits without a baseline"

# 6. Auto-recharge and an overdue invoice reach the credits line.
defaults
jq '.autoRecharge.enabled = true | .overdue = true' "$FIX/opencode-console-status.json" >"$TMP/auto.json"
answer status "$TMP/auto.json"
out="$(run)"
jq -e '.[0].credits.remaining | endswith("auto-recharge $20.00 below $5.00 · overdue invoice")' <<<"$out" >/dev/null || fail "auto-recharge text"

# 7. An invoiced workspace is measured against its credit limit.
defaults
jq '.billing.creditLimitMicroCents = "10000000000" | .billing.availableMicroCents = "4000000000"' \
  "$FIX/opencode-console-status.json" >"$TMP/invoiced.json"
answer status "$TMP/invoiced.json"
out="$(run)"
[ "$(field usage.primary.usedPercent)" = "60" ] || fail "credit limit percent"
[ "$(field usage.primary.resetDescription)" = "Credit limit" ] || fail "credit limit label"

# 8. A service account key: billing refused, usage readings kept, and no
# other billing route is asked.
defaults
answer status "$TMP/denied.txt" 403
out="$(run)"
[ "$(field usage.primary.resetDescription)" = "Today" ] || fail "usage-only primary"
[ "$(field usage.primary.hasLimit)" = "false" ] || fail "usage-only plain reading"
[ "$(field billing)" = "null" ] || fail "no billing without access"
jq -e '.[0].credits.remaining | test("personal API key")' <<<"$out" >/dev/null || fail "billing note"
! grep -q 'billing/ledger\|request-logs' "$TMP/log" || fail "billing routes asked without access"

# 9. A member key: billing without workspace usage. The days after the
# top-up cannot be priced, so the balance shows as an amount.
defaults
answer usage "$TMP/denied.txt" 403
out="$(run)"
[ "$(field usage.primary.displayValue)" = '$30.75' ] || fail "billing-only primary"
[ "$(field usage.secondary)" = "null" ] || fail "billing-only has no usage windows"
}

# 10. A top-up day busier than the 30-page ceiling: the baseline stays
# unknown and the balance shows as an amount.
defaults
answer logs2 "$FIX/opencode-console-request-logs-1.json"
out="$(run)"
[ "$(grep -c 'request-logs' "$TMP/log")" = "30" ] || fail "request logs stop at 30 pages"
[ "$(field usage.primary.hasLimit)" = "null" ] || fail "no baseline past the page ceiling"
[ ! -f "$XDG_CACHE_HOME/AiOverviewControl/opencode-console-baseline.json" ] || fail "unknown baseline cached"

# 11. A top-up 40 days ago (the older purchase dropped) asks the 90-day
# export; one older than the 90-day export cannot be priced.
defaults
jq --arg t "$(day 40)T10:00:00.000Z" 'del(.[2]) | .[0].createdAt = $t' "$TMP/ledger.json" >"$TMP/old.json"
answer ledger "$TMP/old.json"
out="$(run)"
grep -q 'usage/export?range=90d' "$TMP/log" || fail "90d export for a top-up 40 days ago"
[ "$(field usage.primary.hasLimit)" = "true" ] || fail "baseline from the 90d export"
defaults
jq --arg t "$(day 100)T10:00:00.000Z" 'del(.[2]) | .[0].createdAt = $t' "$TMP/ledger.json" >"$TMP/ancient.json"
answer ledger "$TMP/ancient.json"
out="$(run)"
! grep -q 'usage/export?range=[39]0d' "$TMP/log" || fail "export asked for a top-up past 90 days"
[ "$(field usage.primary.displayValue)" = '$30.75' ] || fail "balance alone past 90 days"
[ "$(field usage.primary.hasLimit)" = "null" ] || fail "no bar past 90 days"

# 12. A billing-refused key with a usage export that is not ready, rate
# limited, malformed or failing: the error names the usage answer.
for case in "429:rate limited" "503:not available yet" "500:returned HTTP 500"; do
  defaults
  answer status "$TMP/denied.txt" 403
  answer usage "$TMP/denied.txt" "${case%%:*}"
  out="$(run)"
  [ "$(field error.code)" = "${case%%:*}" ] || fail "${case%%:*} code"
  jq -e --arg m "${case#*:}" '.[0].error.message | contains($m)' <<<"$out" >/dev/null || fail "${case%%:*} message"
done
defaults
answer status "$TMP/denied.txt"
answer usage "$TMP/denied.txt"
out="$(run)"
jq -e '.[0].error.message | test("unexpected payload")' <<<"$out" >/dev/null || fail "unexpected payload"

# 13. Errors: both refused, a rejected key, a missing key.
defaults
answer status "$TMP/denied.txt" 403
answer usage "$TMP/denied.txt" 403
out="$(run)"
[ "$(field error.code)" = "403" ] || fail "403 code"
jq -e '.[0].error.message | test("Billing › Read")' <<<"$out" >/dev/null || fail "403 message"
answer status "$TMP/denied.txt" 401
answer usage "$TMP/denied.txt" 401
out="$(run)"
[ "$(field error.code)" = "401" ] || fail "401 code"
out="$(run "")"
[ "$(field error.code)" = "2" ] || fail "missing key"

# 14. Settings health.
health="$(OPENCODE_CONSOLE_API_KEY=oc_sk_test "$ROOT/providers/get-provider-health" opencode-console)"
[ "$(jq -r '.[0].status' <<<"$health")" = "ready" ] || fail "health ready"
health="$(env -u OPENCODE_CONSOLE_API_KEY -u AIOC_VAULT_OPENCODE_CONSOLE "$ROOT/providers/get-provider-health" opencode-console)"
[ "$(jq -r '.[0].status' <<<"$health")" = "missing" ] || fail "health missing"

echo "OK: test-opencode-console"
