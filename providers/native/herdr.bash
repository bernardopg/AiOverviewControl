# Sourced adapter; shared transport/normalization helpers live in get-provider-usage.
# The tilde path is a literal UI hint, not a path passed to a command.
# shellcheck disable=SC2088
fetch_herdr_native() {
  # Herdr (herdr-core `hc` + herdr-app) keeps coding agents alive in
  # persistent terminals. It records no tokens or cost, so this is a Local
  # runtime card: which agents are working, which need a person (blocked on a
  # permission or a question, or in error), and how many terminals are live.
  #
  # Everything is read from the core's own registry file, never from `hc`:
  # any `hc` command starts a stopped core, which resumes every kept terminal.
  # Each core instance keeps `terminals.json` (rewritten on every change,
  # status reports included). While it runs it holds an exclusive flock on
  # `core.lock` and listens on the socket that file names, so a stopped core
  # is told apart without touching the lock or the socket: the flock shows in
  # /proc/locks, the listening socket in /proc/net/unix. Either is enough,
  # because a container's /proc/locks can leave the flock out, and neither
  # survives the core: a stale socket file is not listening. Only status
  # words, labels, folders and turn
  # counts are read: a terminal's command line can hold a task prompt, so
  # `argv` is never read.
  local root="${XDG_STATE_HOME:-$HOME/.local/state}/herdr-core"
  local dir inode socket running result cores="[]"
  local -a files=()
  for dir in "$root"/*/; do
    dir="${dir%/}"
    [ -f "$dir/terminals.json" ] || continue
    running=false
    if [ -f "$dir/core.lock" ]; then
      inode="$(stat -c %i "$dir/core.lock" 2>/dev/null || true)"
      socket="$(head -n 1 "$dir/core.lock" 2>/dev/null || true)"
      if { [ -n "$inode" ] && grep -Eq "FLOCK +ADVISORY +WRITE +[0-9]+ +[0-9a-f]+:[0-9a-f]+:$inode " /proc/locks 2>/dev/null; } \
        || { [ "${socket#/}" != "$socket" ] && awk -v path="$socket" '$4 == "00010000" && substr($0, length($0) - length(path)) == " " path { found = 1 } END { exit !found }' /proc/net/unix 2>/dev/null; }; then
        running=true
      fi
    fi
    cores="$(jq -c --arg name "${dir##*/}" --argjson running "$running" '. + [{name: $name, running: $running}]' <<<"$cores")"
    files+=("$dir/terminals.json")
  done
  if [ "${#files[@]}" -eq 0 ]; then
    json_error herdr herdr-local 2 provider "Herdr core state not found (~/.local/state/herdr-core)."
    return 0
  fi
  # A registry caught mid-write or in an unknown shape is an error card, not
  # an empty fleet.
  if ! result="$(jq -cn --argjson cores "$cores" '
    def text: if type == "string" and length > 0 then . else null end;
    # The core reports the program own word; Herdr shows a finished turn the
    # person already looked at (the app stamps `herdr.seen` with that turn)
    # as idle, and so does this card. Words it does not know count as idle.
    def word($t):
      ($t.status.state | text // "idle") as $s
      | if $s == "done" and (($t.labels["herdr.seen"] // null) | tostring) == ($t.turn | tostring) then "idle"
        elif ($s | IN("working", "blocked", "error", "done", "idle")) then $s
        else "idle" end;
    def rank: {blocked: 4, error: 4, done: 3, working: 2, idle: 1}[.] // 0;
    [inputs as $doc
      | (input_filename | split("/") | .[-2]) as $core
      | ($cores | map(select(.name == $core)) | first // {running: false}) as $c
      | select($c.running)
      | ($doc.terminals // {}) | if type == "object" then .[] else empty end
      | select(type == "object" and .state == "live")
      | {core: $core, terminal: .}] as $live
    | [$live[] | .terminal as $t | select(($t.status | type) == "object")
        | {address: ($t.address | text), core, name: ($t.name | text),
           app: ($t.status.app | text // "agent"), state: word($t),
           kind: ($t.status.kind | text), where: ($t.labels.where | text),
           cwd: ($t.cwd | text), parent: ($t.parent | text),
           since: (if ($t.status_ms | type) == "number" then $t.status_ms else null end),
           turn: (if ($t.turn | type) == "number" then $t.turn else 0 end)}]
      | sort_by(-(.state | rank), -(.since // 0)) as $agents
    | ($agents | map(.state)) as $states
    | def count($s): $states | map(select(. == $s)) | length;
    {working: count("working"), blocked: count("blocked"), error: count("error"),
     done: count("done"), idle: count("idle"), agents: ($agents | length), live: ($live | length)} as $n
    | ($cores | any(.running)) as $up
    | def window($label; $value):
        {usedPercent:0, hasLimit:false, windowMinutes:null, resetsAt:null,
         resetDescription:$label, displayValue:$value};
    {provider:"herdr", source:"herdr-local",
     usage:{identity:{providerID:"herdr", accountEmail:"Herdr", loginMethod:"local"},
       accountEmail:"Herdr", loginMethod:"local",
       primary: window("Working agents"; "\($n.working)/\($n.agents)"),
       secondary: window("Needs you"; "\($n.blocked + $n.error)"),
       tertiary: window(if $up then "Live terminals" else "Core stopped" end; "\($n.live)"),
       updatedAt:(now | todateiso8601)},
     herdr:{running:$up, cores:($cores | map(.name)), counts:$n, agents:($agents | .[:20])}}
  ' "${files[@]}" 2>/dev/null)"; then
    json_error herdr herdr-local 1 provider "Herdr core state could not be read."
    return 0
  fi
  printf '%s' "$result"
}
