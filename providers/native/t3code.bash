# Sourced adapter; shared transport/normalization helpers live in get-provider-usage.
# The tilde path is a literal UI hint, not a path passed to a command.
# shellcheck disable=SC2088
fetch_t3code_native() {
  # T3 Code is Analytics-only like pi and omp: an agent front end with no quota
  # API of its own. The card's numbers come from get-local-analytics, which
  # reads T3 Code's state database once per TTL window and serves its cached
  # snapshot in between, so this envelope stays cheap on every poll.
  local stats
  stats="$(bash "$SCRIPT_DIR/get-local-analytics" t3code)"
  if printf '%s' "$stats" | jq -e '.error == "T3 Code local state not found"' >/dev/null 2>&1; then
    json_error t3code t3code-local 2 provider "T3 Code state database not found (~/.t3/userdata/statev2.sqlite)."
    return 0
  fi
  if ! printf '%s' "$stats" | jq -e 'has("today") and (has("error") | not)' >/dev/null 2>&1; then
    json_error t3code t3code-local 1 provider "T3 Code state database could not be read."
    return 0
  fi
  printf '%s' "$stats" | jq -c '
    def compact($v):
      (($v // 0)) as $n
      | if $n >= 1000000000 then (((($n / 100000000) | round) / 10) | tostring) + "B"
        elif $n >= 1000000 then (((($n / 100000) | round) / 10) | tostring) + "M"
        elif $n >= 1000 then (((($n / 100) | round) / 10) | tostring) + "K"
        else (($n | round) | tostring)
        end;
    # A window whose cost is unknown shows tokens alone rather than an
    # invented $0 (a model with no list price, or an incomplete turn).
    def money($v):
      if $v == null then null
      elif $v > 0 and $v < 0.01 then "<$0.01"
      else ("$" + (($v * 100 | round) / 100 | tostring)) end;
    def window($w; $label):
      {usedPercent:0, hasLimit:false, windowMinutes:null, resetsAt:null, resetDescription:$label,
       displayValue: ((money($w.cost) | if . == null then "" else . + " · " end)
         + compact($w.tokens) + " tok")};
    . as $d | {
      provider:"t3code", source:"t3code-local",
      usage:{identity:{providerID:"t3code", accountEmail:"T3 Code", loginMethod:"local"},
        accountEmail:"T3 Code", loginMethod:"local",
        primary: window($d.today; "Today"),
        secondary: window($d.week; "Week"),
        tertiary: null,
        updatedAt:(now | todateiso8601)},
      credits:{remaining:"Local harness telemetry"}}
  '
}
