# Sourced adapter; shared transport/normalization helpers live in get-provider-usage.
fetch_claude_native() {
  if [ ! -f "$CLAUDE_SCRIPT" ]; then
    json_error claude claude-local 127 runtime "Local Claude usage helper is missing."
    return 0
  fi

  local tmp_out tmp_err status
  tmp_out="$(mktemp)"
  tmp_err="$(mktemp)"
  bash "$CLAUDE_SCRIPT" >"$tmp_out" 2>"$tmp_err"
  status=$?

  if [ "$status" -ne 0 ]; then
    local message
    message="$(cat "$tmp_err" 2>/dev/null || true)"
    [ -n "$message" ] || message="Claude local usage helper exited with status $status."
    rm -f "$tmp_out" "$tmp_err"
    json_error claude claude-local "$status" runtime "$message"
    return 0
  fi

  local fields
  fields="$(jq -Rnc '
    reduce inputs as $line ({};
      ($line | capture("^(?<key>[^=]+)=(?<value>.*)$")?) as $kv
      | if $kv then .[$kv.key] = $kv.value else . end
    )
  ' < "$tmp_out")"
  rm -f "$tmp_out" "$tmp_err"

  # Local analytics come from transcripts, not OAuth, so they are built first
  # and survive a rejected or failed usage request.
  local analytics
  analytics="$(jq -nc --argjson d "$fields" '
    def num($k): (($d[$k] // 0) | tonumber? // 0);
    def text($k): ($d[$k] // "");
    def nullable($v): if ($v == null or $v == "") then null else $v end;
    {
      weekMessages:num("WEEK_MESSAGES"),
      weekSessions:num("WEEK_SESSIONS"),
      weekTokens:num("WEEK_TOKENS"),
      monthTokens:num("MONTH_TOKENS"),
      alltimeSessions:num("ALLTIME_SESSIONS"),
      alltimeMessages:num("ALLTIME_MESSAGES"),
      firstSession:nullable($d.FIRST_SESSION),
      todayCost:num("TODAY_COST"),
      weekCost:num("WEEK_COST"),
      monthCost:num("MONTH_COST"),
      dailyTokens:(text("DAILY") | split(",") | map(tonumber? // 0)),
      dailyCosts:(text("DAILY_COSTS") | split(",") | map(tonumber? // 0)),
      weekModels:text("WEEK_MODELS"),
      weekModelCosts:text("WEEK_MODEL_COSTS"),
      weekProjects:text("WEEK_PROJECTS"),
      rateLimitTier:(text("RATE_LIMIT_TIER") | if . == "" then "unknown" else . end),
      scopedModel:text("SCOPED_LIMIT_MODEL"),
      extraUsage:{
        enabled:(text("EXTRA_USAGE_ENABLED") == "true"),
        used:num("EXTRA_USAGE_USED"), limit:num("EXTRA_USAGE_LIMIT"),
        utilization:num("EXTRA_USAGE_UTIL"), currency:text("EXTRA_USAGE_CURRENCY")
      }
    }
  ')"

  local usage_error_kind usage_error_message
  usage_error_kind="$(jq -rn --argjson d "$fields" '$d.USAGE_ERROR_KIND // ""')"
  usage_error_message="$(jq -rn --argjson d "$fields" '$d.USAGE_ERROR_MESSAGE // ""')"
  if [ -n "$usage_error_message" ]; then
    json_error claude claude-oauth 1 "${usage_error_kind:-provider}" "$usage_error_message" \
      | jq -c --argjson a "$analytics" '. + {analytics:$a}'
    return 0
  fi

  jq -n --argjson d "$fields" --argjson analytics "$analytics" '
    def nullable($v): if ($v == null or $v == "") then null else $v end;
    def clamp($n): if $n < 0 then 0 elif $n > 100 then 100 else $n end;
    # The API writes resets_at as "2026-11-02T08:59:59.617745+00:00".
    def epoch($v): try ($v | sub("\\.[0-9]+"; "") | sub("\\+00:00$"; "Z") | fromdateiso8601) catch null;
    # A cached snapshot served while the endpoint fails can outlive one of
    # its windows. Past its reset the old percentage no longer applies, so
    # the window reads as freshly reset instead of re-alerting on it.
    def window($pct; $reset; $minutes; $label):
      nullable($reset) as $at
      | (if $at != null and ((epoch($at) // infinite) <= now) then {used: 0, at: null}
         else {used: clamp(($pct // 0 | tonumber? // 0)), at: $at} end) as $w
      | {usedPercent: $w.used, windowMinutes: $minutes, resetsAt: $w.at, resetDescription: $label};
    # A snapshot keeps the time it was fetched, so a fallback copy reads as stale.
    (($d.USAGE_UPDATED_AT // "") | tonumber? // null) as $fetched
    # While the endpoint backs off (HTTP 429/5xx), the next request time and
    # why, so the card can say when the snapshot will be refreshed.
    | (($d.USAGE_RETRY_AT // "") | tonumber? // null) as $retry
    | (($d.PLAN_WINDOWS // "") == "false" and ($d.SPEND_UTIL // "") != "") as $spendOnly
    | {
      provider:"claude",
      # The session and weekly numbers came from the Claude Code status line
      # (providers/claude-statusline-bridge) rather than the usage endpoint.
      source:(if ($d.USAGE_SOURCE // "") == "statusline" then "claude-statusline" else "claude-local" end),
      usage:{
        identity:{
          providerID:"claude",
          accountEmail:"Claude Code",
          loginMethod:($d.SUBSCRIPTION_TYPE // "unknown")
        },
        accountEmail:"Claude Code",
        loginMethod:($d.SUBSCRIPTION_TYPE // "unknown"),
        # A usage-billed seat (Enterprise) has neither a session nor a weekly
        # window: its spend cap is the window that can run out (issue #148).
        primary:(if $spendOnly then
            ({daily: [1440, "Daily spend"], weekly: [10080, "Weekly spend"]}[$d.SPEND_PERIOD // ""] // [43200, "Monthly spend"]) as $p
            | window($d.SPEND_UTIL; $d.SPEND_RESET; $p[0]; $p[1])
          else window($d.FIVE_HOUR_UTIL; $d.FIVE_HOUR_RESET; 300; "5 hour") end),
        secondary:(if $spendOnly then null else window($d.SEVEN_DAY_UTIL; $d.SEVEN_DAY_RESET; 10080; "7 day") end),
        tertiary:(
          if (($d.SCOPED_LIMIT_MODEL // "") != "") then
            window($d.SCOPED_LIMIT_UTIL; $d.SCOPED_LIMIT_RESET; 10080; ("7 day · " + $d.SCOPED_LIMIT_MODEL))
          else null end
        ),
        updatedAt:(($fetched // now) | floor | todateiso8601),
        retryAt:(if $retry != null then ($retry | floor | todateiso8601) else null end),
        retryReason:(if $retry != null then
            (if ($d.USAGE_RETRY_REASON // "") == "rate_limited" then "rate_limited" else "server_error" end)
          else null end)
      },
      credits:{remaining:($d.RATE_LIMIT_TIER // "unknown")},
      billing:{
        extraUsage:(
          (try ($d.CLAUDE_SPEND // "" | fromjson) catch null) as $spend
          # extra_usage states the cap and what was spent in minor units; it
          # stands in when spend leaves them out.
          | ((($d.EXTRA_USAGE_DECIMALS // "") | tonumber?) // 2) as $dec
          | ((($d.EXTRA_USAGE_LIMIT // "") | tonumber?) // 0) as $cap
          | {
              enabled:(($d.EXTRA_USAGE_ENABLED // "") == "true"),
              used:($spend.used.amount // (if $cap > 0 then (((($d.EXTRA_USAGE_USED // "") | tonumber?) // 0) / pow(10; $dec)) else null end)),
              limit:($spend.limit.amount // (if $cap > 0 then $cap / pow(10; $dec) else null end)),
              currency:($spend.limit.currency // $spend.used.currency // nullable($d.EXTRA_USAGE_CURRENCY)),
              limitReached:(($d.EXTRA_USAGE_LIMIT_REACHED // "") == "true"),
              disabledReason:nullable($d.EXTRA_USAGE_DISABLED_REASON)
            }
        ),
        credits:(try ($d.CLAUDE_PREPAID // "" | fromjson) catch null)
      },
      limitResets:(
        (try ($d.CLAUDE_RESETS // "" | fromjson) catch null)
        | if type == "object" then . + {supported:true} else null end
      ),
      analytics:$analytics
    }
  '
}
