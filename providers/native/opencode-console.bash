# Sourced adapter; shared transport/normalization helpers live in get-provider-usage.
#
# OpenCode Console (formerly Zen) pay-as-you-go: prepaid credits that cover a
# whole workspace. The main bar is the balance against what it was right
# after the last top-up, so credits left over from before the top-up count
# in the baseline. Sources, none of them in the API docs except the export;
# they are the routes the Console's own Billing pages read:
#   GET /console/api/billing/drawer/status  balance, credit limit, auto-recharge
#   GET /console/api/billing/ledger         credit purchases (the top-ups)
#   GET /console/api/request-logs           per-request cost, to price the part
#                                           of the top-up day after the top-up
#   GET /console/api/v2/usage/export        documented daily CSV: whole days
#                                           after the top-up day, today's spend,
#                                           the last 7 days and the top models
# Billing and request logs answer an owner's or admin's personal API key;
# service account keys get 403 there, and the card keeps the usage readings.
#
# Baseline after the top-up = balance now + spend since the top-up. It is
# computed once per top-up and cached; the logs are asked only for the rest
# of the top-up's UTC day, so their volume stays bounded.

# opencode_console_get KEY URL OUT_FILE -> prints the HTTP status.
opencode_console_get() {
  curl -sS --max-time 15 -o "$3" -w '%{http_code}' \
    --config <(curl_header_config "Authorization: Bearer ${1}") \
    "$2" 2>/dev/null || true
}

# opencode_console_is_export FILE -> true when FILE starts with the usage
# export header. No pipe into `grep -q`: under pipefail its early exit can
# fail the pipeline.
opencode_console_is_export() {
  local header
  IFS= read -r header <"$1" 2>/dev/null || [ -n "${header:-}" ] || return 1
  [[ "$header" == day,*cost_micro_cents* ]]
}

# opencode_console_usage_rows FILE -> OpenCode-billed export rows as JSON
# lines {day, model, requests, cost}. Columns after user_name are read from
# the row end, so a comma in a member or service account name cannot shift
# them. Your own providers bill you directly, so only `opencode` rows count.
opencode_console_usage_rows() {
  jq -R -c '
    sub("\r$"; "") | select(length > 0 and (startswith("day,") | not))
    | split(",") | select(length >= 14 and .[-10] == "opencode")
    | {day: .[0], model: .[-9], requests: (.[-8] | tonumber? // 0),
       cost: ((.[-2] | tonumber? // 0) / 100000000)}
  ' "$1"
}

# opencode_console_baseline KEY API_BASE ENTRY_ID CREATED_AT AVAILABLE_USD
# -> the balance right after the top-up, or nothing when it cannot be priced.
opencode_console_baseline() {
  local key="$1" api="$2" id="$3" created="$4" available="$5"
  local cache="$AIOC_CACHE_ROOT/opencode-console-baseline.json"
  local cached
  cached="$(jq -r --arg id "$id" 'select(.id == $id) | .baseline // empty' "$cache" 2>/dev/null || true)"
  if [ -n "$cached" ]; then
    printf '%s' "$cached"
    return 0
  fi

  local t_s t_day today end_s now_s until_ms age range
  t_s="$(date -u -d "$created" +%s 2>/dev/null)" || return 0
  t_day="$(date -u -d "@$t_s" +%Y-%m-%d)"
  today="$(date -u +%Y-%m-%d)"
  end_s="$(date -u -d "$t_day +1 day" +%s)"
  now_s="$(date -u +%s)"
  until_ms=$(( (end_s < now_s ? end_s : now_s) * 1000 ))

  # The rest of the top-up day, request by request.
  local tmp logs_cost="0" cursor="" pages=0 code
  tmp="$(mktemp)"
  while :; do
    code="$(opencode_console_get "$key" \
      "$api/request-logs?since=$((t_s * 1000))&until=${until_ms}&outcome=succeeded&limit=100${cursor:+&cursor=$(jq -rn --arg c "$cursor" '$c | @uri')}" \
      "$tmp")"
    if [ "$code" != "200" ] || ! jq -e '.items | type == "array"' "$tmp" >/dev/null 2>&1; then
      rm -f "$tmp"
      return 0
    fi
    logs_cost="$(jq -r --argjson sum "$logs_cost" \
      '$sum + ([.items[] | select((.provider // "opencode") == "opencode") | .cost // 0] | add // 0)' "$tmp")"
    cursor="$(jq -r '.nextCursor // empty' "$tmp")"
    pages=$((pages + 1))
    [ -n "$cursor" ] || break
    # ponytail: 3,000 requests on the top-up day is the ceiling; past it the
    # baseline stays unknown. Upgrade path: an hourly usage route.
    if [ "$pages" -ge 30 ]; then
      rm -f "$tmp"
      return 0
    fi
  done

  # Whole days after the top-up day, from the daily export.
  local export_cost="0" final=0
  if [ "$t_day" != "$today" ]; then
    final=1
    age=$(( ($(date -u -d "$today" +%s) - $(date -u -d "$t_day" +%s)) / 86400 ))
    if [ "$age" -lt 7 ]; then range=7d
    elif [ "$age" -lt 30 ]; then range=30d
    elif [ "$age" -lt 90 ]; then range=90d
    else rm -f "$tmp"; return 0; fi
    code="$(opencode_console_get "$key" "$api/v2/usage/export?range=$range" "$tmp")"
    if [ "$code" != "200" ] || ! opencode_console_is_export "$tmp"; then
      rm -f "$tmp"
      return 0
    fi
    export_cost="$(opencode_console_usage_rows "$tmp" | jq -s -r --arg d "$t_day" '[.[] | select(.day > $d) | .cost] | add // 0')"
  fi
  rm -f "$tmp"

  local baseline
  baseline="$(jq -rn --argjson a "$available" --argjson l "$logs_cost" --argjson e "$export_cost" \
    '($a + $l + $e) * 100 | round / 100')"
  # Once the top-up day is over its spend no longer changes, so the baseline
  # is final; on the day itself it is recomputed on every refresh.
  if [ "$final" -eq 1 ]; then
    mkdir -p "$AIOC_CACHE_ROOT"
    jq -cn --arg id "$id" --argjson b "$baseline" '{id: $id, baseline: $b}' >"$cache"
  fi
  printf '%s' "$baseline"
}

fetch_opencode_console_native() {
  local key="${OPENCODE_CONSOLE_API_KEY:-}"
  [ -n "$key" ] || key="$(vault_key opencode-console)"
  if [ -z "$key" ]; then
    json_error opencode-console opencode-console-api 2 provider "OPENCODE_CONSOLE_API_KEY is not set and AIOC_VAULT_OPENCODE_CONSOLE found no unlocked keyring entry."
    return 0
  fi

  local api="${OPENCODE_CONSOLE_BASE_URL:-https://opencode.ai}"
  api="${api%/}/console/api"
  local tmp status_code usage_code topup="" baseline=""
  tmp="$(mktemp -d)"
  status_code="$(opencode_console_get "$key" "$api/billing/drawer/status" "$tmp/status.json")"
  if [ "$status_code" = "200" ] && jq -e '.billing | type == "object"' "$tmp/status.json" >/dev/null 2>&1; then
    opencode_console_get "$key" "$api/billing/ledger" "$tmp/ledger.json" >/dev/null
    # The last credit purchase, bought by hand or by auto-recharge.
    topup="$(jq -c 'if type == "array" then
        map(select((.entryType // "") | test("credit_purchase|recharge|top.?up"; "i")))
        | sort_by(.createdAt // "") | last // empty
      else empty end' "$tmp/ledger.json" 2>/dev/null || true)"
    if [ -n "$topup" ]; then
      local available
      available="$(jq -r '(.billing.availableMicroCents // .billing.balanceMicroCents // empty | tonumber? // empty) / 100000000' "$tmp/status.json" 2>/dev/null || true)"
      [ -z "$available" ] || baseline="$(opencode_console_baseline "$key" "$api" \
        "$(jq -r '.id // empty' <<<"$topup")" "$(jq -r '.createdAt // empty' <<<"$topup")" "$available")"
    fi
  else
    printf 'null' >"$tmp/status.json"
  fi
  [ -n "$topup" ] || topup="null"
  usage_code="$(opencode_console_get "$key" "$api/v2/usage/export?range=7d" "$tmp/usage.csv")"
  if [ "$usage_code" = "200" ] && opencode_console_is_export "$tmp/usage.csv"; then
    opencode_console_usage_rows "$tmp/usage.csv" >"$tmp/rows.jsonl"
  else
    usage_code="${usage_code:-0}"
    rm -f "$tmp/rows.jsonl"
  fi

  # Neither source answered: report the more telling refusal.
  if jq -e '. == null' "$tmp/status.json" >/dev/null && [ ! -f "$tmp/rows.jsonl" ]; then
    local code="$usage_code" message
    [ "$status_code" = "401" ] && code=401
    case "$code" in
      401) message="OpenCode Console rejected the API key (HTTP 401): it is revoked, expired or not a Console key." ;;
      403) message="This key can read neither billing nor usage (HTTP 403). Use an owner's or admin's personal API key with Billing › Read and Usage › Read." ;;
      429) message="OpenCode Console rate limited the request (HTTP 429); retrying on the next refresh." ;;
      503) message="OpenCode Console usage totals are not available yet (HTTP 503); retrying on the next refresh." ;;
      200) message="OpenCode Console returned an unexpected payload." ;;
      *) message="OpenCode Console returned HTTP ${code:-0}." ;;
    esac
    rm -rf "$tmp"
    json_error opencode-console opencode-console-api "${code:-1}" provider "$message"
    return 0
  fi

  local has_usage=false
  [ -f "$tmp/rows.jsonl" ] && has_usage=true
  [ -f "$tmp/rows.jsonl" ] || : >"$tmp/rows.jsonl"
  jq -s -c \
    --slurpfile status "$tmp/status.json" \
    --argjson topup "$topup" \
    --arg baseline "$baseline" \
    --argjson has_usage "$has_usage" \
    --arg today "$(date -u +%Y-%m-%d)" \
    --arg week_start "$(date -u -d "$(date -u +%Y-%m-%d) -6 days" +%Y-%m-%d)" \
    --arg status_code "$status_code" '
    def fix2: (. * 100 | round) as $c | ($c | fabs) as $a
      | (if $c < 0 then "-" else "" end)
        + (($a / 100 | floor) | tostring) + "."
        + (($a - ($a / 100 | floor) * 100) | tostring | if length == 1 then "0" + . else . end);
    def usd: if . > 0 and . < 0.01 then "<$0.01" else "$" + fix2 end;
    # Billing money is micro-cents, as decimal strings; 1 USD = 1e8.
    def dollars: if . == null then null else (tostring | tonumber? // null) | if . == null then null else . / 100000000 end end;
    def total: map(.cost) | add // 0;

    map(select(.day >= $week_start)) as $rows
    | $status[0] as $s
    | ($s != null) as $has_billing
    | ($rows | map(select(.day == $today))) as $day
    | ($rows | group_by(.model) | map({model: .[0].model, cost: total})
        | map(select(.cost > 0)) | sort_by(-.cost) | .[:3]) as $top

    | ($topup.amountMicroCents | dollars) as $topup_usd
    | (($topup.createdAt // "") | .[0:10]) as $topup_day
    | ($baseline | tonumber? // null) as $after_topup
    | ($s.billing.availableMicroCents // $s.billing.balanceMicroCents | dollars) as $available
    | ($s.billing.creditLimitMicroCents | dollars) as $credit_limit
    # Invoiced workspaces draw on a credit limit; prepaid ones on what the
    # balance was right after the last top-up.
    | ($credit_limit != null and $credit_limit > 0) as $invoiced
    | (if $invoiced then $credit_limit else $after_topup end) as $measure
    | ($s.autoRecharge // {}) as $auto

    | (if $has_billing and $available != null then
        # Measured against a cap, the balance keeps its bar and the usage
        # colours (hasLimit) and the pill shows the amount (isBalance), as
        # the OpenRouter key balance does; the cap is in the credits line.
        (if $measure != null and $measure > 0 then {
            usedPercent: ([[(1 - $available / $measure) * 100, 0] | max, 100] | min | . * 100 | round / 100),
            isBalance: true,
            hasLimit: true,
            windowMinutes: null,
            resetsAt: null,
            resetDescription: (if $invoiced then "Credit limit" else "Since top-up · " + $topup_day end),
            displayValue: ($available | usd)
          } else {
            # Nothing to measure against: the balance alone.
            usedPercent: (if $available <= 0 then 100 else 0 end),
            isBalance: true,
            windowMinutes: null,
            resetsAt: null,
            resetDescription: "Balance",
            displayValue: ($available | usd)
          } end)
      else null end) as $balance_window
    | (if $has_usage then {
        usedPercent: 0, hasLimit: false, windowMinutes: null, resetsAt: null,
        resetDescription: "Today",
        displayValue: (($day | total | usd) + " · " + ($day | map(.requests) | add // 0 | tostring) + " req")
      } else null end) as $today_window
    | (if $has_usage then {
        usedPercent: 0, hasLimit: false, windowMinutes: null, resetsAt: null,
        resetDescription: "Week and top models",
        displayValue: (($rows | total | usd)
          + (if ($top | length) > 0 then " · " + ($top | map(.model + " " + (.cost | usd)) | join(" · ")) else "" end))
      } else null end) as $week_window
    | ([$balance_window, $today_window, $week_window] | map(select(. != null))) as $windows

    | {
        provider: "opencode-console",
        source: "opencode-console-api",
        usage: {
          identity: {providerID: "opencode-console", accountEmail: "OpenCode Console", loginMethod: "api-key"},
          accountEmail: "OpenCode Console",
          loginMethod: "api-key",
          primary: $windows[0],
          secondary: ($windows[1] // null),
          tertiary: ($windows[2] // null),
          updatedAt: (now | todateiso8601)
        },
        credits: {remaining: (
          if $has_billing then
            ([ (if $available != null then ($available | usd) + " available" else null end),
               (if $topup_usd != null then
                  (if $after_topup != null then ($after_topup | usd) + " after the " else "last top-up " end)
                  + ($topup_usd | usd) + (if $after_topup != null then " top-up" else "" end)
                  + " on " + $topup_day
                else null end),
               (if $auto.enabled == true
                  then "auto-recharge " + ($auto.rechargeAmountDollars | usd) + " below " + ($auto.thresholdDollars | usd)
                  else "auto-recharge off" end),
               (if $s.overdue == true then "overdue invoice" else null end)
             ] | map(select(. != null)) | join(" · "))
          elif $status_code == "403" then
            "Billing needs an owner or admin personal API key with Billing › Read; showing usage only"
          else "Billing unavailable (HTTP " + $status_code + "); showing usage only" end)},
        billing: (if $has_billing and $available != null
          then {credits: {balance: ($available * 100 | round / 100), currency: "USD"}} else null end)
      }
  ' "$tmp/rows.jsonl"
  rm -rf "$tmp"
}
