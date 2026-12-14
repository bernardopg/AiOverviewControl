#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export HOME="$TMP/home" XDG_CACHE_HOME="$TMP/cache" XDG_DATA_HOME="$TMP/data"
export CODEX_HOME="$TMP/codex" OPENCODE_DATA_DIR="$TMP/opencode"
export OPENCODE_USAGE_SOURCE=local TZ=UTC
# The suite may run inside T3 Code, which exports its own home, or with a
# Goose or Factory Droid home pointed elsewhere.
unset T3CODE_HOME AIOC_T3CODE_HOMES GOOSE_PATH_ROOT FACTORY_HOME_OVERRIDE
PI_SESSIONS="$HOME/.pi/agent/sessions/project"
mkdir -p "$CODEX_HOME/sessions" "$CODEX_HOME/archived_sessions" "$OPENCODE_DATA_DIR" "$PI_SESSIONS"
fail() { echo "FAIL: $*" >&2; exit 1; }
check() { jq -e "$1" >/dev/null || fail "$2"; }

# Repeated cumulative snapshots do not count twice. Model changes and counter
# resets retain attribution, cached input and reasoning are not added to totals.
jq -cn --arg timestamp "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '
  {type:"session_meta",payload:{cwd:"/project",model_provider:"custom"}},
  {type:"turn_context",payload:{model:"gpt-test"}},
  ([100,100,150][] as $n | {timestamp:$timestamp,type:"event_msg",payload:{type:"token_count",info:{total_token_usage:{total_tokens:$n,input_tokens:($n-10),output_tokens:10,cached_input_tokens:40,reasoning_output_tokens:5}}}}),
  {type:"turn_context",payload:{model:"gpt-other"}},
  {timestamp:$timestamp,type:"event_msg",payload:{type:"token_count",info:{total_token_usage:{total_tokens:20,input_tokens:15,output_tokens:5}}}}
' >"$CODEX_HOME/sessions/test.jsonl"
printf '\nnot-json\n' >>"$CODEX_HOME/sessions/test.jsonl"
# Offline: no price snapshot yet, so every Codex cost is unknown.
export AIOC_NO_LITELLM=1
result="$(bash "$ROOT/providers/get-local-analytics" codex)"
printf '%s' "$result" | check '.today.tokens == 170 and .today.calls == 3 and .today.sessions == 1 and .today.cost == null and .today.cacheRead == 40 and .today.reasoning == 5 and (.topModels | length) == 2' 'Codex cumulative deduplication and cost unknown'
printf '%s' "$result" | check '.topModels[0].model == "custom/gpt-test" and .topModels[0].tokens == 150 and .topProjects[0].cwd == "/project"' 'Codex model/project attribution'

# With a list price, Codex rows are priced like subscription Claude usage:
# uncached input, cached input and output each at their own rate. A model with
# no price keeps the window total unknown instead of a partial sum.
mkdir -p "$XDG_CACHE_HOME/AiOverviewControl"
jq -n --arg today "$(date +%Y-%m-%d)" '{updated: $today, models: {"gpt-test": [0.000001, 0.000002, 0.0000001, 0]}}' \
  >"$XDG_CACHE_HOME/AiOverviewControl/litellm-prices.json"
rm -f "$XDG_CACHE_HOME/AiOverviewControl/local-analytics-codex-cache.json"
result="$(bash "$ROOT/providers/get-local-analytics" codex)"
printf '%s' "$result" | check '(.topModels[0].cost * 1e6 | round) == 124 and .topModels[1].cost == null and .today.cost == null' 'Codex list-price cost'
rm -f "$XDG_CACHE_HOME/AiOverviewControl/litellm-prices.json" "$XDG_CACHE_HOME/AiOverviewControl/local-analytics-codex-cache.json"

sqlite3 "$OPENCODE_DATA_DIR/opencode.db" "
CREATE TABLE session(id TEXT PRIMARY KEY, directory TEXT);
CREATE TABLE message(id TEXT PRIMARY KEY, session_id TEXT, time_created INTEGER, data TEXT);
INSERT INTO session VALUES('s','/local');
INSERT INTO message VALUES('a','s',unixepoch()*1000, '{\"role\":\"assistant\",\"modelID\":\"free\",\"providerID\":\"other\",\"cost\":0,\"tokens\":{\"input\":10,\"output\":5,\"reasoning\":2,\"cache\":{\"read\":20,\"write\":3}}}');
INSERT INTO message VALUES('b','s',unixepoch()*1000, '{\"role\":\"assistant\",\"modelID\":\"paid\",\"providerID\":\"other\",\"cost\":0.001,\"tokens\":{\"total\":50,\"input\":30,\"output\":20}}');
INSERT INTO message VALUES('user','s',unixepoch()*1000, '{\"role\":\"user\",\"tokens\":{\"total\":9999}}');
"
result="$(bash "$ROOT/providers/get-local-analytics" opencode)"
printf '%s' "$result" | check '.today.tokens == 88 and .today.cost == 0.001 and .today.calls == 2 and .today.cacheRead == 20' 'OpenCode tokens/cost from non-Zen providers'
bash "$ROOT/providers/get-provider-usage" opencode | check '.[0].source == "opencode-local" and .[0].error == null' 'OpenCode without any API credentials'
# A fresh scan is only skipped inside the TTL window; the second assertion
# below depends on re-reading the mutated database.
[ -f "$XDG_CACHE_HOME/AiOverviewControl/local-analytics-opencode-cache.json" ] || fail 'OpenCode analytics cache written'
sqlite3 "$OPENCODE_DATA_DIR/opencode.db" "UPDATE message SET data=json_remove(data,'\$.cost') WHERE id='b';"
bash "$ROOT/providers/get-local-analytics" opencode \
  | check '.today.cost == 0.001' 'OpenCode serves the cached snapshot inside the TTL'
rm -f "$XDG_CACHE_HOME/AiOverviewControl/local-analytics-opencode-cache.json"
bash "$ROOT/providers/get-local-analytics" opencode \
  | check '.today.cost == null and .topModels[1].cost == 0' 'OpenCode unknown distinct from recorded zero'

# OpenCode v2 (2026) replaced session/message with session_v2/session_message
# and nests the model under model.{id,providerID}. The database path is
# unchanged, so both schemas must coexist behind runtime detection. A stale v1
# session duplicated in v2 must be ignored, while a legacy-only session remains
# visible; an errored assistant message carries no tokens and is not a call.
rm -f "$XDG_CACHE_HOME/AiOverviewControl/local-analytics-opencode-cache.json"
export OPENCODE_DATA_DIR="$TMP/opencode-v2"
mkdir -p "$OPENCODE_DATA_DIR"
sqlite3 "$OPENCODE_DATA_DIR/opencode.db" "
CREATE TABLE session_v2(id TEXT PRIMARY KEY, directory TEXT);
CREATE TABLE session_message(id TEXT PRIMARY KEY, session_id TEXT, type TEXT, time_created INTEGER, data TEXT);
CREATE TABLE session(id TEXT PRIMARY KEY, directory TEXT);
CREATE TABLE message(id TEXT PRIMARY KEY, session_id TEXT, time_created INTEGER, data TEXT);
INSERT INTO session VALUES('s','/stale'),('legacy','/legacy');
INSERT INTO message VALUES('stale','s',unixepoch()*1000, '{\"role\":\"assistant\",\"providerID\":\"stale\",\"modelID\":\"stale\",\"tokens\":{\"total\":9999}}');
INSERT INTO message VALUES('legacy','legacy',unixepoch()*1000, '{\"role\":\"assistant\",\"providerID\":\"other\",\"modelID\":\"legacy\",\"cost\":0,\"tokens\":{\"total\":7}}');
INSERT INTO session_v2 VALUES('s','/local');
INSERT INTO session_message VALUES('a','s','assistant',unixepoch()*1000, '{\"model\":{\"id\":\"free\",\"providerID\":\"other\"},\"cost\":0,\"tokens\":{\"input\":10,\"output\":5,\"reasoning\":2,\"cache\":{\"read\":20,\"write\":3}}}');
INSERT INTO session_message VALUES('b','s','assistant',unixepoch()*1000, '{\"model\":{\"id\":\"paid\",\"providerID\":\"other\"},\"cost\":0.001,\"tokens\":{\"total\":50,\"input\":30,\"output\":20}}');
INSERT INTO session_message VALUES('user','s','user',unixepoch()*1000, '{\"tokens\":{\"total\":9999}}');
INSERT INTO session_message VALUES('err','s','assistant',unixepoch()*1000, '{\"model\":{\"id\":\"free\",\"providerID\":\"other\"},\"error\":\"boom\"}');
"
result="$(bash "$ROOT/providers/get-local-analytics" opencode)"
printf '%s' "$result" | check '.today.tokens == 95 and .today.cost == 0.001 and .today.calls == 3 and .today.sessions == 2 and .today.cacheRead == 20' 'OpenCode v2 tokens/cost, legacy retention and duplicate suppression'
printf '%s' "$result" | check '.topModels[0].model == "other/paid" and .topProjects[0].cwd == "/local" and any(.topProjects[]; .cwd == "/legacy") and all(.topModels[]; .model != "stale/stale")' 'OpenCode v2 model/project attribution and generation precedence'
bash "$ROOT/providers/get-provider-usage" opencode | check '.[0].source == "opencode-local" and .[0].error == null' 'OpenCode v2 card without any API credentials'
# The same unknown-vs-recorded-zero rule holds on the v2 schema.
rm -f "$XDG_CACHE_HOME/AiOverviewControl/local-analytics-opencode-cache.json"
sqlite3 "$OPENCODE_DATA_DIR/opencode.db" "UPDATE session_message SET data=json_remove(data,'\$.cost') WHERE id='b';"
bash "$ROOT/providers/get-local-analytics" opencode \
  | check '.today.cost == null and .topModels[1].cost == 0' 'OpenCode v2 unknown distinct from recorded zero'

# Pi SDK may emit zero for unpriced/custom models: do not claim free billing.
jq -cn --arg timestamp "$(date -u +%Y-%m-%dT%H:%M:%SZ)" '
 {type:"session",cwd:"/project",timestamp:$timestamp},
 {type:"message",message:{role:"assistant",model:"unpriced",usage:{input:10,output:5,cost:{total:0}}}},
 {type:"message",message:{role:"assistant",model:"priced",usage:{input:10,output:5,cost:{total:0.001}}}}
' >"$PI_SESSIONS/test.jsonl"
bash "$ROOT/providers/get-pi-analytics" \
  | check '.today.cost == null and .today.tokens == 30 and (.topModels | any(.model == "unknown/priced" and .cost == 0.001))' \
    'Pi unknown costs do not become zero or partial totals'

# Hermes actual=0 is a schema default, not an actual measured cost.
# shellcheck source=providers/local-cost-common
source "$ROOT/providers/local-cost-common"
sqlite3 "$TMP/hermes.db" "CREATE TABLE session_model_usage(cost_status TEXT, actual_cost_usd REAL, estimated_cost_usd REAL);
INSERT INTO session_model_usage VALUES('estimated',0,1.25),('included',0,5),('unknown',0,999999);"
expression="$(hermes_cost_expression "$TMP/hermes.db")"
sqlite3 -json "$TMP/hermes.db" "SELECT $expression AS cost FROM session_model_usage u;" | check '.[0].cost == 1.25 and .[1].cost == 0 and .[2].cost == null' 'Hermes excludes unknown estimates'

# Unpriced Hermes rows get LiteLLM list prices; known and included costs stay.
# Offline: a same-day price snapshot is served, the download never runs.
export HERMES_HOME="$TMP/hermes-home" AIOC_NO_LITELLM=1
mkdir -p "$HERMES_HOME" "$XDG_CACHE_HOME/AiOverviewControl"
jq -n --arg today "$(date +%Y-%m-%d)" '{updated: $today, models: {
  "claude-opus-4-7": [0.000005, 0.000025, 0.0000005, 0.00000625],
  "glm-4.6": [0.0000006, 0.0000022, 0.0000006, 0.0000006]}}' \
  >"$XDG_CACHE_HOME/AiOverviewControl/litellm-prices.json"
now="$(date +%s)"
sqlite3 "$HERMES_HOME/state.db" "CREATE TABLE sessions(id TEXT, source TEXT, started_at REAL, cwd TEXT, git_repo_root TEXT);
CREATE TABLE messages(id TEXT);
CREATE TABLE session_model_usage(session_id TEXT, model TEXT, api_call_count INT, input_tokens INT, output_tokens INT,
  cache_read_tokens INT, cache_write_tokens INT, estimated_cost_usd REAL, actual_cost_usd REAL, cost_status TEXT);
INSERT INTO sessions VALUES('s1','cli',$now,'/p',NULL);
INSERT INTO session_model_usage VALUES
  ('s1','cc/claude-opus-4.7',1,1000000,100000,2000000,0,0,0,'unknown'),
  ('s1','glm-4.6',1,500,500,0,0,0.5,0,'estimated'),
  ('s1','glm-4.6',1,1000000,0,0,0,0,0,'unknown'),
  ('s1','nvidia/nemotron-x:free',1,999,1,0,0,0,0,'unknown'),
  ('s1','claude-opus-4-7',1,7,7,0,0,0,0,'included');"
# opus: 1M*5e-6 + 100k*25e-6 + 2M*0.5e-6 = 5 + 2.5 + 1 = 8.5
# glm-4.6: known 0.5 + 1M*0.6e-6 = 1.1; ":free" route = 0; included = 0
bash "$ROOT/providers/get-hermes-analytics" | check '
  (.today.cost * 1000 | round) == 9600 and .today.tokens == 4102014
  and (.topModels | map({(.model): (.cost * 1000 | round)}) | add)
      == {"cc/claude-opus-4.7": 8500, "glm-4.6": 1100, "nvidia/nemotron-x:free": 0, "claude-opus-4-7": 0}' \
  'Hermes prices unknown rows from LiteLLM and keeps known and included costs'
# shellcheck disable=SC2016 # "$9.6" is literal output, not an expansion
bash "$ROOT/providers/get-provider-usage" hermes '' \
  | check '.[0].usage.primary.displayValue | startswith("$9.6 · 4.1M tok")' 'Hermes card total uses the same pricing'
# A model with no price keeps the total honest: unknown, not partial.
rm -f "$XDG_CACHE_HOME/AiOverviewControl/hermes-analytics-v2-cache.json"
sqlite3 "$HERMES_HOME/state.db" "INSERT INTO session_model_usage VALUES('s1','gemma4:31b',1,10,10,0,0,0,0,'unknown');"
bash "$ROOT/providers/get-hermes-analytics" \
  | check '.today.cost == null and (.topModels | any(.model == "glm-4.6" and (.cost * 1000 | round) == 1100))' \
    'Hermes unpriced model makes the total unknown'
# Without any snapshot (opted out, never downloaded) unknown rows stay unknown.
rm -f "$XDG_CACHE_HOME/AiOverviewControl/hermes-analytics-v2-cache.json" "$XDG_CACHE_HOME/AiOverviewControl/litellm-prices.json"
bash "$ROOT/providers/get-hermes-analytics" | check '.today.cost == null' 'Hermes without prices stays unknown'
unset HERMES_HOME AIOC_NO_LITELLM
# A cached snapshot belongs to the source it was taken from; a source that has
# gone away must not be answered from cache.
CODEX_HOME=/nonexistent bash "$ROOT/providers/get-local-analytics" codex \
  | check '.error == "Codex local sessions not found"' 'Codex missing source is not served from cache'
OPENCODE_DATA_DIR=/nonexistent bash "$ROOT/providers/get-local-analytics" opencode \
  | check '.error == "OpenCode local database not found"' 'OpenCode missing source is not served from cache'
bash "$ROOT/providers/get-local-analytics" claude \
  | check '.error == "Unsupported local analytics provider"' 'Unsupported local analytics provider'
# A database without OpenCode tables is an error card, not empty telemetry.
mkdir -p "$TMP/opencode-empty"
sqlite3 "$TMP/opencode-empty/opencode.db" "CREATE TABLE unrelated(id TEXT);"
OPENCODE_DATA_DIR="$TMP/opencode-empty" bash "$ROOT/providers/get-provider-usage" opencode \
  | check '.[0].source == "opencode-local" and (.[0].error.message | contains("could not be read"))' 'OpenCode unreadable database card'

# oh-my-pi (omp): a pi fork with its own store. Each call counts on its own
# day; subagent transcripts in a session's artifacts directory count toward
# that session; `local/` artifact copies, user turns and malformed lines never
# count; model_usage side calls do. A zero cost for real tokens is unknown.
export AIOC_NO_LITELLM=1
cache="$XDG_CACHE_HOME/AiOverviewControl"
OMP_SESSIONS="$HOME/.omp/agent/sessions/-work-proj"
now_ts="$(date -u +%Y-%m-%dT%H:%M:%S.000Z)"
yesterday_ts="$(date -u -d '-1 day' +%Y-%m-%dT%H:%M:%S.000Z)"
stem="$(date -u +%Y-%m-%dT%H-%M-%S-000Z)_019c625b-b900-7000-8000-000000000001"
bash "$ROOT/providers/get-provider-usage" omp \
  | check '.[0].source == "omp-local" and (.[0].error.message | contains("not found"))' 'omp missing sessions directory card'
mkdir -p "$OMP_SESSIONS/$stem/local"
{
  printf '%-255s\n' '{"type":"title","title":"fixture"}'
  jq -cn --arg now "$now_ts" --arg yesterday "$yesterday_ts" '
    {type:"session",version:3,id:"s",timestamp:$yesterday,cwd:"/work/proj"},
    {type:"message",id:"a1",timestamp:$yesterday,message:{role:"assistant",provider:"anthropic",model:"claude-sonnet-4-5",
      usage:{input:400,output:100,cacheRead:500,cacheWrite:0,totalTokens:1000,cost:{total:0.5}}}},
    {type:"message",id:"a2",timestamp:$now,message:{role:"assistant",provider:"anthropic",model:"claude-sonnet-4-5",
      usage:{input:100,output:20,cacheRead:50,cacheWrite:10,totalTokens:180,reasoningTokens:7,cost:{total:0.01}}}},
    {type:"model_usage",id:"m1",timestamp:$now,purpose:"title",provider:"openai",model:"gpt-mini",
      usage:{input:10,output:5,cacheRead:0,cacheWrite:0,totalTokens:15,cost:{total:0}}},
    {type:"message",id:"u1",timestamp:$now,message:{role:"user",usage:{totalTokens:9999}}},
    {type:"message",id:"x1",message:"not an object"},
    {type:"message",id:"x2",timestamp:$now,message:{role:"assistant",provider:"anthropic",model:"claude-sonnet-4-5",usage:{orchestration:3,input:"bad"}}}'
  printf 'not-json\n{"type":"message","truncated":\n'
} >"$OMP_SESSIONS/$stem.jsonl"
jq -cn --arg now "$now_ts" '
  {type:"session",cwd:"/work/proj"},
  {type:"message",id:"s1",timestamp:$now,message:{role:"assistant",provider:"anthropic",model:"claude-haiku-4-5",
    usage:{input:1,output:1,cacheRead:0,cacheWrite:0,totalTokens:2,cost:{total:0.001}}}}' >"$OMP_SESSIONS/$stem/task-1.jsonl"
cp "$OMP_SESSIONS/$stem/task-1.jsonl" "$OMP_SESSIONS/$stem/local/copy.jsonl"
result="$(bash "$ROOT/providers/get-local-analytics" omp)"
printf '%s' "$result" | check '.today.tokens == 197 and .today.calls == 3 and .today.sessions == 1 and .today.cost == null
  and .today.input == 111 and .today.output == 26 and .today.cacheRead == 50 and .today.reasoning == 7' \
  'omp today counts messages, side calls and subagents once'
printf '%s' "$result" | check '.week.tokens == 1197 and .days[5].tokens == 1000 and .days[5].cost == 0.5 and .days[6].tokens == 197' \
  'omp buckets each call by its own day'
printf '%s' "$result" | check '(.topModels | map({(.model): .cost}) | add) == {"anthropic/claude-sonnet-4-5": 0.51, "openai/gpt-mini": null, "anthropic/claude-haiku-4-5": 0.001}
  and .topProjects[0].cwd == "/work/proj" and .topProjects[0].tokens == 1197' 'omp model costs and project attribution'
[ -f "$cache/local-analytics-omp-cache.json" ] || fail 'omp analytics cache written'
# shellcheck disable=SC2016 # "$0.01" is literal output, not an expansion
bash "$ROOT/providers/get-provider-usage" omp \
  | check '.[0].provider == "omp" and .[0].source == "omp-local" and .[0].error == null and .[0].usage.primary.hasLimit == false
    and .[0].usage.primary.displayValue == "197 tok" and .[0].usage.secondary.displayValue == "1.2K tok"' 'omp card shows tokens alone when a cost is unknown'
bash "$ROOT/providers/get-provider-usage" oh-my-pi | check '.[0].provider == "omp"' 'omp alias routes'
bash "$ROOT/providers/get-provider-health" omp \
  | check '.[0].status == "ready" and .[0].evidence.kind == "local" and .[0].evidence.label == "~/.omp/agent/sessions"' 'omp health evidence'
# With a list price, the zero-cost side call is priced bucket by bucket and the
# totals become known.
jq -n --arg today "$(date +%Y-%m-%d)" '{updated: $today, models: {"gpt-mini": [0.001, 0.002, 0.0001, 0.0002]}}' \
  >"$cache/litellm-prices.json"
rm -f "$cache/local-analytics-omp-cache.json"
bash "$ROOT/providers/get-local-analytics" omp \
  | check '(.today.cost * 1000 | round) == 31 and (.topModels | any(.model == "openai/gpt-mini" and .cost == 0.02))' 'omp list-price cost'
# Named profiles add their sessions; $XDG_DATA_HOME/omp replaces ~/.omp/agent
# once it exists, as in omp itself.
mkdir -p "$HOME/.omp/profiles/work/agent/sessions/-p"
jq -cn --arg now "$now_ts" '{type:"session",cwd:"/p"},
  {type:"message",id:"p1",timestamp:$now,message:{role:"assistant",provider:"openai",model:"gpt-mini",usage:{input:1,output:2,totalTokens:3,cost:{total:0.003}}}}' \
  >"$HOME/.omp/profiles/work/agent/sessions/-p/2026-01-01T00-00-00-000Z_p.jsonl"
rm -f "$cache/local-analytics-omp-cache.json"
bash "$ROOT/providers/get-local-analytics" omp | check '.today.tokens == 200 and .today.sessions == 2' 'omp named profiles'
mkdir -p "$XDG_DATA_HOME/omp/sessions/-x"
jq -cn --arg now "$now_ts" '{type:"session",cwd:"/x"},
  {type:"message",id:"x1",timestamp:$now,message:{role:"assistant",provider:"openai",model:"gpt-mini",usage:{input:4,output:1,totalTokens:5,cost:{total:0.004}}}}' \
  >"$XDG_DATA_HOME/omp/sessions/-x/2026-01-01T00-00-00-000Z_x.jsonl"
bash "$ROOT/providers/get-local-analytics" omp | check '.today.tokens == 8 and .topProjects[0].cwd == "/x"' 'omp XDG data directory wins and is not served from the old cache'
mv "$HOME/.omp/agent" "$HOME/.omp/agent.off"
bash "$ROOT/providers/get-provider-health" omp \
  | check '.[0].status == "ready" and .[0].evidence.label == ($ENV.XDG_DATA_HOME + "/omp/sessions" | sub("^" + $ENV.HOME; "~"))' 'omp health finds the XDG data directory'
mv "$HOME/.omp/agent.off" "$HOME/.omp/agent"
# A snapshot that failed to aggregate is an error card, not empty telemetry.
jq -cn --arg source "$XDG_DATA_HOME/omp/sessions" '{cached_at:(now | floor), source:$source, data:{error:"boom"}}' \
  >"$cache/local-analytics-omp-cache.json"
bash "$ROOT/providers/get-provider-usage" omp \
  | check '.[0].source == "omp-local" and (.[0].error.message | contains("could not be read"))' 'omp unreadable transcripts card'
rm -rf "$XDG_DATA_HOME/omp" "$HOME/.omp" "$cache/litellm-prices.json" "$cache/local-analytics-omp-cache.json"
bash "$ROOT/providers/get-local-analytics" omp \
  | check '.error == "oh-my-pi local sessions not found"' 'omp missing source is not served from cache'
bash "$ROOT/providers/get-provider-health" omp | check '.[0].status == "missing" or .[0].evidence.kind == "cli"' 'omp health without sessions'
unset AIOC_NO_LITELLM

# T3 Code: one row per provider turn from its state database. A subagent
# thread counts toward its root thread; the model falls back to the turn's
# model list, then to the run's model selection; a turn without usage, outside
# the 32-day window or with a broken payload adds nothing, and a turn missing
# its output count keeps its tokens but has an unknown cost.
export AIOC_NO_LITELLM=1
cache="$XDG_CACHE_HOME/AiOverviewControl"
t3_schema="
CREATE TABLE orchestration_v2_projection_provider_turns(provider_turn_id TEXT PRIMARY KEY, thread_id TEXT, run_attempt_id TEXT,
  status TEXT, started_at TEXT, completed_at TEXT, payload_json TEXT);
CREATE TABLE orchestration_v2_projection_threads(thread_id TEXT PRIMARY KEY, project_id TEXT, payload_json TEXT);
CREATE TABLE projection_projects(project_id TEXT PRIMARY KEY, workspace_root TEXT);
CREATE TABLE orchestration_v2_projection_run_attempts(attempt_id TEXT PRIMARY KEY, run_id TEXT);
CREATE TABLE orchestration_v2_projection_runs(run_id TEXT PRIMARY KEY, payload_json TEXT);"
t3_now="$(date -u +%Y-%m-%dT%H:%M:%S.000Z)"
t3_yesterday="$(date -u -d '-1 day' +%Y-%m-%dT%H:%M:%S.000Z)"
t3_old="$(date -u -d '-40 days' +%Y-%m-%dT%H:%M:%S.000Z)"
bash "$ROOT/providers/get-provider-usage" t3code \
  | check '.[0].source == "t3code-local" and (.[0].error.message | contains("not found"))' 't3code missing state card'
mkdir -p "$HOME/.t3/userdata"
sqlite3 "$HOME/.t3/userdata/statev2.sqlite" "$t3_schema
INSERT INTO projection_projects VALUES('p1','/work/a');
INSERT INTO orchestration_v2_projection_threads VALUES('t1','p1','{}');
INSERT INTO orchestration_v2_projection_threads VALUES('t2','p1','{\"lineage\":{\"rootThreadId\":\"t1\",\"relationshipToParent\":\"subagent\"}}');
INSERT INTO orchestration_v2_projection_run_attempts VALUES('att-c','run-c');
INSERT INTO orchestration_v2_projection_runs VALUES('run-c','{\"modelSelection\":{\"model\":\"run-model\"}}');
INSERT INTO orchestration_v2_projection_provider_turns VALUES('a','t1',NULL,'completed','$t3_now','$t3_now',
  '{\"model\":\"claude-x\",\"turnTokenUsage\":{\"usageStatus\":\"complete\",\"inputTokens\":1000,\"cachedInputTokens\":600,\"cacheCreationTokens\":100,\"outputTokens\":50,\"reasoningTokens\":10,\"otherUsage\":{\"inputTokens\":9999,\"outputTokens\":9}}}');
INSERT INTO orchestration_v2_projection_provider_turns VALUES('b','t2',NULL,'running','$t3_now',NULL,
  '{\"turnTokenUsage\":{\"usageStatus\":\"complete\",\"models\":[\"gpt-x\"],\"inputTokens\":200,\"cachedInputTokens\":100,\"outputTokens\":20}}');
INSERT INTO orchestration_v2_projection_provider_turns VALUES('c','t1','att-c','failed','$t3_now','$t3_now',
  '{\"turnTokenUsage\":{\"usageStatus\":\"partial\",\"inputTokens\":300}}');
INSERT INTO orchestration_v2_projection_provider_turns VALUES('d','t1',NULL,'failed','$t3_now','$t3_now',
  '{\"model\":\"claude-x\",\"turnTokenUsage\":{\"usageStatus\":\"unavailable\"}}');
INSERT INTO orchestration_v2_projection_provider_turns VALUES('e','t1',NULL,'completed','$t3_yesterday','$t3_yesterday',
  '{\"model\":\"claude-x\",\"turnTokenUsage\":{\"inputTokens\":10,\"outputTokens\":5}}');
INSERT INTO orchestration_v2_projection_provider_turns VALUES('f','t1',NULL,'completed','$t3_old','$t3_old',
  '{\"model\":\"claude-x\",\"turnTokenUsage\":{\"inputTokens\":7000,\"outputTokens\":7000}}');
INSERT INTO orchestration_v2_projection_provider_turns VALUES('g','t1',NULL,'cancelled','$t3_now','$t3_now','{\"model\":\"claude-x\"}');
INSERT INTO orchestration_v2_projection_provider_turns VALUES('h','t1',NULL,'completed','$t3_now','$t3_now','not json');
"
result="$(bash "$ROOT/providers/get-local-analytics" t3code)"
printf '%s' "$result" | check '.today.tokens == 1570 and .today.calls == 3 and .today.sessions == 1 and .today.cost == null
  and .today.input == 1500 and .today.output == 70 and .today.cacheRead == 700 and .today.reasoning == 10' \
  't3code today counts turns, subagent threads toward their root, main-agent usage only'
printf '%s' "$result" | check '.week.tokens == 1585 and .days[5].tokens == 15 and .days[6].tokens == 1570 and .month.tokens >= 1570' \
  't3code buckets each turn by its own day and skips turns outside the window'
printf '%s' "$result" | check '(.topModels | map({(.model): .tokens}) | add) == {"claude-x": 1065, "run-model": 300, "gpt-x": 220}
  and .topProjects[0].cwd == "/work/a" and .topProjects[0].tokens == 1585' 't3code model fallbacks and project attribution'
[ -f "$cache/local-analytics-t3code-cache.json" ] || fail 't3code analytics cache written'
bash "$ROOT/providers/get-provider-usage" t3code \
  | check '.[0].provider == "t3code" and .[0].source == "t3code-local" and .[0].error == null and .[0].usage.primary.hasLimit == false
    and .[0].usage.primary.displayValue == "1.6K tok" and .[0].usage.secondary.displayValue == "1.6K tok"' 't3code card shows tokens alone when a cost is unknown'
bash "$ROOT/providers/get-provider-usage" t3 | check '.[0].provider == "t3code"' 't3code alias t3 routes'
bash "$ROOT/providers/get-provider-usage" t3-code | check '.[0].provider == "t3code"' 't3code alias t3-code routes'
bash "$ROOT/providers/get-provider-health" t3code \
  | check '.[0].status == "ready" and .[0].evidence.kind == "local" and .[0].evidence.label == "~/.t3/userdata/statev2.sqlite"' 't3code health evidence'
# List prices: uncached input, cached input, cache creation and output each at
# their own rate; the incomplete turn keeps the window total unknown.
jq -n --arg today "$(date +%Y-%m-%d)" '{updated: $today, models: {"claude-x": [0.001, 0.002, 0.0001, 0.0005], "gpt-x": [0.01, 0.02, 0.001, 0], "run-model": [1, 1, 1, 1]}}' \
  >"$cache/litellm-prices.json"
rm -f "$cache/local-analytics-t3code-cache.json"
result="$(bash "$ROOT/providers/get-local-analytics" t3code)"
printf '%s' "$result" | check '(.topModels | map({(.model): (if .cost == null then null else (.cost * 1000 | round) end)}) | add)
  == {"claude-x": 530, "gpt-x": 1500, "run-model": null} and .today.cost == null and (.days[5].cost * 1000 | round) == 20' 't3code list-price cost'
# shellcheck disable=SC2016 # "$0.02" is literal output, not an expansion
bash "$ROOT/providers/get-provider-usage" t3code \
  | check '.[0].usage.primary.displayValue == "1.6K tok" and .[0].usage.secondary.displayValue == "1.6K tok"' 't3code card keeps an unknown week'
# A second home (a desktop app next to a background service) adds its turns;
# turn and thread ids only identify a turn inside one home, and a home listed
# twice counts once. The new source list is not served from the old cache.
mkdir -p "$TMP/t3b/userdata"
sqlite3 "$TMP/t3b/userdata/statev2.sqlite" "$t3_schema
INSERT INTO orchestration_v2_projection_provider_turns VALUES('a','t1',NULL,'completed','$t3_now','$t3_now',
  '{\"model\":\"claude-x\",\"turnTokenUsage\":{\"inputTokens\":5,\"outputTokens\":5}}');"
AIOC_T3CODE_HOMES="$TMP/t3b/:$HOME/.t3:$TMP/none" bash "$ROOT/providers/get-local-analytics" t3code \
  | check '.today.tokens == 1580 and .today.sessions == 2 and .today.calls == 4' 't3code extra homes'
mv "$HOME/.t3" "$HOME/.t3.off"
AIOC_T3CODE_HOMES="$TMP/t3b" bash "$ROOT/providers/get-provider-health" t3code \
  | check ".[0].status == \"ready\" and .[0].evidence.label == \"$TMP/t3b/userdata/statev2.sqlite\"" 't3code health finds an extra home'
T3CODE_HOME="$TMP/t3b" bash "$ROOT/providers/get-local-analytics" t3code | check '.today.tokens == 10' 't3code honours T3CODE_HOME'
mv "$HOME/.t3.off" "$HOME/.t3"
# A database T3 Code cannot have written is an error card, not empty telemetry.
mkdir -p "$TMP/t3bad/userdata"
sqlite3 "$TMP/t3bad/userdata/statev2.sqlite" "CREATE TABLE unrelated(id TEXT);"
T3CODE_HOME="$TMP/t3bad" bash "$ROOT/providers/get-provider-usage" t3code \
  | check '.[0].source == "t3code-local" and (.[0].error.message | contains("could not be read"))' 't3code unreadable database card'
T3CODE_HOME="$TMP/t3bad" bash "$ROOT/providers/get-local-analytics" t3code \
  | check '.error | contains("could not be read")' 't3code unreadable database error'
# Without sqlite3 the adapter says so instead of reporting empty telemetry.
mkdir -p "$TMP/nosqlite"
for tool in bash jq date mktemp rm mv mkdir dirname cat; do ln -sf "$(command -v "$tool")" "$TMP/nosqlite/$tool"; done
rm -f "$cache/local-analytics-t3code-cache.json"
PATH="$TMP/nosqlite" bash "$ROOT/providers/get-local-analytics" t3code \
  | check '.error == "sqlite3 is required for T3 Code telemetry"' 't3code without sqlite3'
rm -rf "$HOME/.t3" "$TMP/t3b" "$TMP/t3bad" "$cache/litellm-prices.json" "$cache/local-analytics-t3code-cache.json"
bash "$ROOT/providers/get-local-analytics" t3code \
  | check '.error == "T3 Code local state not found"' 't3code missing source is not served from cache'
bash "$ROOT/providers/get-provider-health" t3code | check '.[0].status == "missing" or .[0].evidence.kind == "cli"' 't3code health without state'
unset AIOC_NO_LITELLM


# Goose: one row per model call from the usage ledger of its session database.
# A subagent session counts toward the session that started it (a parent that
# is gone, or a parent cycle, leaves a session on its own); a call with no
# model takes the session's model; a recorded cost is kept, a zero or missing
# one is priced at list price; input already includes cached input.
export AIOC_NO_LITELLM=1
cache="$XDG_CACHE_HOME/AiOverviewControl"
goose_db="$XDG_DATA_HOME/goose/sessions/sessions.db"
goose_schema="
CREATE TABLE sessions(id TEXT PRIMARY KEY, working_dir TEXT NOT NULL, provider_name TEXT,
  model_config_json TEXT, parent_session_id TEXT, session_type TEXT NOT NULL DEFAULT 'user');
CREATE TABLE usage_ledger(id INTEGER PRIMARY KEY AUTOINCREMENT, session_id TEXT NOT NULL, created_timestamp INTEGER NOT NULL,
  model TEXT, input_tokens INTEGER, output_tokens INTEGER, total_tokens INTEGER, cache_read_tokens INTEGER,
  cache_write_tokens INTEGER, cost REAL, cost_source TEXT, is_compaction INTEGER DEFAULT 0);"
goose_now="$(date +%s)"
goose_yesterday=$((goose_now - 86400))
goose_old=$((goose_now - 40 * 86400))
bash "$ROOT/providers/get-provider-usage" goose \
  | check '.[0].source == "goose-local" and (.[0].error.message | contains("not found"))' 'goose missing database card'
mkdir -p "$(dirname "$goose_db")"
sqlite3 "$goose_db" "$goose_schema
INSERT INTO sessions VALUES('s1','/work/g','anthropic','{\"model_name\":\"claude-g\"}',NULL,'user');
INSERT INTO sessions VALUES('s2','/work/g','openai','{\"model_name\":\"gpt-g\"}','s1','sub_agent');
INSERT INTO sessions VALUES('s3','/work/h','ollama','not json','gone','user');
INSERT INTO sessions VALUES('s4','/work/h','ollama',NULL,'s5','sub_agent');
INSERT INTO sessions VALUES('s5','/work/h','ollama',NULL,'s4','sub_agent');
INSERT INTO usage_ledger VALUES(1,'s1',$goose_now,'claude-g',1000,50,1050,600,100,NULL,'estimated',0);
INSERT INTO usage_ledger VALUES(2,'s2',$goose_now,'gpt-g',200,20,220,100,0,0.5,'provider_reported',0);
INSERT INTO usage_ledger VALUES(3,'s1',$goose_now,NULL,300,NULL,NULL,NULL,NULL,NULL,'carried_forward',0);
INSERT INTO usage_ledger VALUES(4,'s1',$goose_yesterday,'claude-g',10,5,15,0,0,0,'estimated',1);
INSERT INTO usage_ledger VALUES(5,'s1',$goose_old,'claude-g',7000,7000,14000,0,0,NULL,'estimated',0);
INSERT INTO usage_ledger VALUES(6,'s3',$goose_now,'local-q',0,0,0,0,0,NULL,'estimated',0);
INSERT INTO usage_ledger VALUES(7,'s3',$goose_now,'local-q',40,10,50,NULL,NULL,NULL,'estimated',0);
INSERT INTO usage_ledger VALUES(8,'s4',$goose_now,'',5,5,NULL,NULL,NULL,NULL,'estimated',0);"
result="$(bash "$ROOT/providers/get-local-analytics" goose)"
printf '%s' "$result" | check '.today.tokens == 1630 and .today.calls == 5 and .today.sessions == 3 and .today.cost == null
  and .today.input == 1545 and .today.output == 85 and .today.cacheRead == 700 and .today.reasoning == 0' \
  'goose today counts ledger calls, subagents toward their root, cycles on their own'
printf '%s' "$result" | check '.week.tokens == 1645 and .days[5].tokens == 15 and .days[6].tokens == 1630' \
  'goose buckets each call by its own day and skips calls outside the window'
printf '%s' "$result" | check '(.topModels | map({(.model): .tokens}) | add)
  == {"anthropic/claude-g": 1365, "openai/gpt-g": 220, "ollama/local-q": 50, "ollama/unknown": 10}
  and (.topProjects | map({(.cwd): .tokens}) | add) == {"/work/g": 1585, "/work/h": 60}' 'goose model fallbacks and project attribution'
printf '%s' "$result" | check '(.topModels[] | select(.model == "openai/gpt-g") | .cost) == 0.5' 'goose keeps a recorded cost offline'
[ -f "$cache/local-analytics-goose-cache.json" ] || fail 'goose analytics cache written'
bash "$ROOT/providers/get-provider-usage" goose \
  | check '.[0].provider == "goose" and .[0].source == "goose-local" and .[0].error == null and .[0].usage.primary.hasLimit == false
    and .[0].usage.primary.displayValue == "1.6K tok"' 'goose card shows tokens alone when a cost is unknown'
bash "$ROOT/providers/get-provider-usage" goose-cli | check '.[0].provider == "goose"' 'goose alias goose-cli routes'
bash "$ROOT/providers/get-provider-health" goose \
  | check ".[0].status == \"ready\" and .[0].evidence.kind == \"local\" and .[0].evidence.label == \"$goose_db\"" 'goose health evidence'
# List prices: uncached input, cached input, cache writes and output at their
# own rates; the call with no output count keeps the window unknown.
jq -n --arg today "$(date +%Y-%m-%d)" '{updated: $today, models: {"claude-g": [0.001, 0.002, 0.0001, 0.0005], "gpt-g": [1, 1, 1, 1]}}' \
  >"$cache/litellm-prices.json"
rm -f "$cache/local-analytics-goose-cache.json"
result="$(bash "$ROOT/providers/get-local-analytics" goose)"
printf '%s' "$result" | check '(.topModels | map({(.model): (if .cost == null then null else (.cost * 1000 | round) end)}) | add)
  == {"anthropic/claude-g": null, "openai/gpt-g": 500, "ollama/local-q": null, "ollama/unknown": null}
  and (.days[5].cost * 1000 | round) == 20 and .today.cost == null' 'goose list-price cost'
sqlite3 "$goose_db" "DELETE FROM usage_ledger WHERE id IN (3, 7, 8);"
rm -f "$cache/local-analytics-goose-cache.json"
result="$(bash "$ROOT/providers/get-local-analytics" goose)"
printf '%s' "$result" | check '(.today.cost * 1000 | round) == 1010 and (.week.cost * 1000 | round) == 1030' 'goose priced window total'
# shellcheck disable=SC2016 # "$1.01" is literal output, not an expansion
bash "$ROOT/providers/get-provider-usage" goose | check '.[0].usage.primary.displayValue == "$1.01 · 1.3K tok"' 'goose card shows cost and tokens'
# GOOSE_PATH_ROOT moves the data directory to <root>/data when it is absolute;
# a relative root is ignored, as Goose does.
mkdir -p "$TMP/groot/data/sessions"
sqlite3 "$TMP/groot/data/sessions/sessions.db" "$goose_schema
INSERT INTO sessions VALUES('r1','/work/r','anthropic',NULL,NULL,'user');
INSERT INTO usage_ledger VALUES(1,'r1',$goose_now,'claude-g',4,3,7,0,0,NULL,'estimated',0);"
GOOSE_PATH_ROOT="$TMP/groot/" bash "$ROOT/providers/get-local-analytics" goose | check '.today.tokens == 7' 'goose honours GOOSE_PATH_ROOT'
GOOSE_PATH_ROOT="$TMP/groot" bash "$ROOT/providers/get-provider-health" goose \
  | check ".[0].evidence.label == \"$TMP/groot/data/sessions/sessions.db\"" 'goose health follows GOOSE_PATH_ROOT'
GOOSE_PATH_ROOT="relative" bash "$ROOT/providers/get-local-analytics" goose | check '.today.tokens == 1270' 'goose ignores a relative GOOSE_PATH_ROOT'
# A database from before the usage ledger asks for an update; one Goose cannot
# have written is an error card, not empty telemetry.
mkdir -p "$TMP/gold/data/sessions" "$TMP/gbad/data/sessions"
sqlite3 "$TMP/gold/data/sessions/sessions.db" "CREATE TABLE sessions(id TEXT PRIMARY KEY, working_dir TEXT);"
GOOSE_PATH_ROOT="$TMP/gold" bash "$ROOT/providers/get-local-analytics" goose \
  | check '.error == "Goose database has no usage ledger (update Goose)"' 'goose database without a ledger'
GOOSE_PATH_ROOT="$TMP/gold" bash "$ROOT/providers/get-provider-usage" goose \
  | check '.[0].source == "goose-local" and (.[0].error.message | contains("update Goose to 1.42"))' 'goose card asks for an update'
printf 'not a database' >"$TMP/gbad/data/sessions/sessions.db"
GOOSE_PATH_ROOT="$TMP/gbad" bash "$ROOT/providers/get-provider-usage" goose \
  | check '.[0].source == "goose-local" and (.[0].error.message | contains("could not be read"))' 'goose unreadable database card'
sqlite3 "$TMP/gbad/data/sessions/sessions.db.ok" "$goose_schema"
mv "$TMP/gbad/data/sessions/sessions.db.ok" "$TMP/gbad/data/sessions/sessions.db"
sqlite3 "$TMP/gbad/data/sessions/sessions.db" "DROP TABLE sessions; CREATE TABLE sessions(id TEXT PRIMARY KEY);"
GOOSE_PATH_ROOT="$TMP/gbad" bash "$ROOT/providers/get-local-analytics" goose \
  | check '.error | contains("could not be read")' 'goose unsupported schema error'
rm -f "$cache/local-analytics-goose-cache.json"
PATH="$TMP/nosqlite" bash "$ROOT/providers/get-local-analytics" goose \
  | check '.error == "sqlite3 is required for Goose telemetry"' 'goose without sqlite3'
rm -rf "$XDG_DATA_HOME/goose" "$TMP/groot" "$TMP/gold" "$TMP/gbad" "$cache/litellm-prices.json" "$cache/local-analytics-goose-cache.json"
bash "$ROOT/providers/get-local-analytics" goose \
  | check '.error == "Goose local sessions not found"' 'goose missing source is not served from cache'
bash "$ROOT/providers/get-provider-health" goose | check '.[0].status == "missing" or .[0].evidence.kind == "cli"' 'goose health without a database'
unset AIOC_NO_LITELLM

# Factory Droid: running totals per session from <id>.settings.json, split by
# model and bucketed by the day the file last changed. A parent folds its
# subagents into inclusiveTokenUsage, so a child listed there is skipped; a
# file without byModel counts under its model; a BYOK model is named from
# ~/.factory/settings.json; input excludes cached input; thinking is part of
# output. A damaged file is skipped, and the custom model's key never leaks.
export AIOC_NO_LITELLM=1
droid_dir="$HOME/.factory/sessions/-work-d"
bash "$ROOT/providers/get-provider-usage" droid \
  | check '.[0].source == "droid-local" and (.[0].error.message | contains("not found"))' 'droid missing sessions card'
mkdir -p "$droid_dir" "$HOME/.factory/sessions/-work-e"
jq -n '{customModels: [{model: "real-model", displayName: "Mine", apiKey: "SECRET-KEY", baseUrl: "https://example.invalid"},
  {id: "custom:Other-7", model: "other-real", displayName: "Other", apiKey: "SECRET-KEY"}, "junk", {displayName: "NoModel"}]}' \
  >"$HOME/.factory/settings.json"
jq -cnj '{model: "claude-d", tokenUsage: {inputTokens: 1, outputTokens: 1},
  inclusiveTokenUsage: {inputTokens: 125, outputTokens: 30, cacheReadTokens: 300, cacheCreationTokens: 50, thinkingTokens: 5,
    byModel: {"claude-d": {inputTokens: 100, outputTokens: 20, cacheReadTokens: 300, cacheCreationTokens: 50, thinkingTokens: 5, modelCalls: 2},
      "custom:Mine-0": {inputTokens: 10, outputTokens: 5, cacheReadTokens: 0, cacheCreationTokens: 0, thinkingTokens: 0, modelCalls: 1},
      "custom:Other-7": {inputTokens: 15, outputTokens: 5, modelCalls: 1}, "custom:Gone-3": {inputTokens: 2, outputTokens: 2, modelCalls: 1}}},
  childInclusiveTokenUsageBySessionId: {B: {inputTokens: 1000, outputTokens: 1000}}}' >"$droid_dir/A.settings.json"
jq -cn '{type: "session_start", id: "A", title: "private prompt text", cwd: "/work/d"}' >"$droid_dir/A.jsonl"
printf '{"type":"message","message":{"role":"user","content":"private prompt text"}}\n' >>"$droid_dir/A.jsonl"
jq -cnj '{model: "claude-d", tokenUsage: {inputTokens: 1000, outputTokens: 1000}}' >"$droid_dir/B.settings.json"
jq -cnj '{model: "gpt-d", tokenUsage: {inputTokens: 40, outputTokens: 10, thinkingTokens: 4}}' >"$droid_dir/C.settings.json"
touch -d '-1 day' "$droid_dir/C.settings.json"
jq -cnj '{model: "claude-d", tokenUsage: {inputTokens: 0, outputTokens: 0}}' >"$droid_dir/D.settings.json"
jq -cnj '{model: "claude-d", tokenUsage: {inputTokens: 7000, outputTokens: 7000}}' >"$droid_dir/E.settings.json"
touch -d '-40 days' "$droid_dir/E.settings.json"
printf '{"model": "claude-d", "tokenUsage": {"inputTo' >"$HOME/.factory/sessions/-work-e/F.settings.json"
jq -cnj '{model: "claude-d"}' >"$HOME/.factory/sessions/-work-e/G.settings.json"
jq -cnj '{model: "claude-d", tokenUsage: {inputTokens: 900, outputTokens: 900}}' >"$HOME/.factory/sessions/-work-e/H.settings.json.bak"
result="$(bash "$ROOT/providers/get-local-analytics" droid)"
grep -q 'SECRET-KEY\|private prompt' <<<"$result" && fail 'droid output leaks a key or prompt text'
printf '%s' "$result" | check '.today.tokens == 509 and .today.calls == 5 and .today.sessions == 1 and .today.cost == null
  and .today.input == 127 and .today.output == 32 and .today.cacheRead == 300 and .today.reasoning == 5' \
  'droid today uses inclusive usage per model and skips folded subagents'
printf '%s' "$result" | check '.week.tokens == 559 and .days[5].tokens == 50 and .days[5].reasoning == 4 and .days[5].calls == 0' \
  'droid buckets a session by the day its file last changed and skips old files'
printf '%s' "$result" | check '(.topModels | map({(.model): .tokens}) | add)
  == {"claude-d": 470, "real-model": 15, "other-real": 20, "Gone-3": 4, "gpt-d": 50}
  and .topProjects == [.topProjects[0]] and .topProjects[0].cwd == "/work/d" and .topProjects[0].tokens == 509' \
  'droid BYOK model names and project attribution'
[ -f "$cache/local-analytics-droid-cache.json" ] || fail 'droid analytics cache written'
bash "$ROOT/providers/get-provider-usage" droid \
  | check '.[0].provider == "droid" and .[0].source == "droid-local" and .[0].error == null and .[0].usage.primary.hasLimit == false
    and .[0].usage.primary.displayValue == "509 tok" and .[0].usage.secondary.displayValue == "559 tok"' 'droid card shows tokens alone when a cost is unknown'
bash "$ROOT/providers/get-provider-usage" factory | check '.[0].provider == "droid"' 'droid alias factory routes'
bash "$ROOT/providers/get-provider-usage" factory-droid | check '.[0].provider == "droid"' 'droid alias factory-droid routes'
bash "$ROOT/providers/get-provider-health" droid \
  | check '.[0].status == "ready" and .[0].evidence.kind == "local" and .[0].evidence.label == "~/.factory/sessions"' 'droid health evidence'
# List prices: every bucket at its own rate, since input is already uncached.
jq -n --arg today "$(date +%Y-%m-%d)" '{updated: $today, models: {"claude-d": [0.001, 0.002, 0.0001, 0.0005], "gpt-d": [0.01, 0.02, 0, 0]}}' \
  >"$cache/litellm-prices.json"
rm -f "$cache/local-analytics-droid-cache.json"
result="$(bash "$ROOT/providers/get-local-analytics" droid)"
printf '%s' "$result" | check '(.topModels | map({(.model): (if .cost == null then null else (.cost * 1000 | round) end)}) | add)
  == {"claude-d": 195, "real-model": null, "other-real": null, "Gone-3": null, "gpt-d": 600}
  and (.days[5].cost * 1000 | round) == 600 and .today.cost == null' 'droid list-price cost'
# Without a readable settings file the BYOK keys keep their own names.
printf '{' >"$HOME/.factory/settings.json"
rm -f "$cache/local-analytics-droid-cache.json"
bash "$ROOT/providers/get-local-analytics" droid | check '[.topModels[].model] | index("Mine-0") != null' 'droid unreadable settings keeps BYOK names'
# FACTORY_HOME_OVERRIDE replaces the home Droid starts from.
mkdir -p "$TMP/fhome/.factory/sessions/x"
jq -cnj '{model: "claude-d", tokenUsage: {inputTokens: 4, outputTokens: 3}}' >"$TMP/fhome/.factory/sessions/x/Z.settings.json"
FACTORY_HOME_OVERRIDE="$TMP/fhome" bash "$ROOT/providers/get-local-analytics" droid | check '.today.tokens == 7' 'droid honours FACTORY_HOME_OVERRIDE'
FACTORY_HOME_OVERRIDE="$TMP/fhome" bash "$ROOT/providers/get-provider-health" droid \
  | check ".[0].evidence.label == \"$TMP/fhome/.factory/sessions\"" 'droid health follows FACTORY_HOME_OVERRIDE'
# An empty sessions directory is empty telemetry, not an error.
mkdir -p "$TMP/fempty/.factory/sessions"
FACTORY_HOME_OVERRIDE="$TMP/fempty" bash "$ROOT/providers/get-local-analytics" droid \
  | check '.today.tokens == 0 and .week.cost == 0 and .error == null' 'droid empty sessions directory'
# A snapshot that failed to aggregate is an error card, not empty telemetry.
jq -cn --arg source "$HOME/.factory/sessions" '{cached_at:(now | floor), source:$source, data:{error:"boom"}}' \
  >"$cache/local-analytics-droid-cache.json"
bash "$ROOT/providers/get-provider-usage" droid \
  | check '.[0].source == "droid-local" and (.[0].error.message | contains("could not be read"))' 'droid unreadable sessions card'
rm -rf "$HOME/.factory" "$TMP/fhome" "$TMP/fempty" "$cache/litellm-prices.json" "$cache/local-analytics-droid-cache.json"
bash "$ROOT/providers/get-local-analytics" droid \
  | check '.error == "Factory Droid local sessions not found"' 'droid missing source is not served from cache'
bash "$ROOT/providers/get-provider-health" droid | check '.[0].status == "missing" or .[0].evidence.kind == "cli"' 'droid health without sessions'
unset AIOC_NO_LITELLM

echo 'OK: local harness analytics and cost semantics'
