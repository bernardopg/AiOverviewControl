# Sourced adapter; shared transport/normalization helpers live in get-provider-usage.
# The tilde path is a literal UI hint, not a path passed to a command.
# shellcheck disable=SC2088
fetch_omp_native() {
  # oh-my-pi (omp) is Analytics-only like pi: a coding-agent harness with no
  # quota API. The card's numbers come from get-local-analytics, which scans
  # the session transcripts once per TTL window and serves its cached snapshot
  # in between, so this envelope stays cheap on every poll.
  local stats
  stats="$(bash "$SCRIPT_DIR/get-local-analytics" omp)"
  if printf '%s' "$stats" | jq -e '.error == "oh-my-pi local sessions not found"' >/dev/null 2>&1; then
    json_error omp omp-local 2 provider "oh-my-pi session directory not found (~/.omp/agent/sessions)."
    return 0
  fi
  if ! printf '%s' "$stats" | jq -e 'has("today") and (has("error") | not)' >/dev/null 2>&1; then
    json_error omp omp-local 1 provider "oh-my-pi session transcripts could not be read."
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
    # invented $0 (an unpriced or self-hosted model).
    def money($v):
      if $v == null then null
      elif $v > 0 and $v < 0.01 then "<$0.01"
      else ("$" + (($v * 100 | round) / 100 | tostring)) end;
    def window($w; $label):
      {usedPercent:0, hasLimit:false, windowMinutes:null, resetsAt:null, resetDescription:$label,
       displayValue: ((money($w.cost) | if . == null then "" else . + " · " end)
         + compact($w.tokens) + " tok")};
    . as $d | {
      provider:"omp", source:"omp-local",
      usage:{identity:{providerID:"omp", accountEmail:"oh-my-pi", loginMethod:"local"},
        accountEmail:"oh-my-pi", loginMethod:"local",
        primary: window($d.today; "Today"),
        secondary: window($d.week; "Week"),
        tertiary: null,
        updatedAt:(now | todateiso8601)},
      credits:{remaining:"Local harness telemetry"}}
  '
}
