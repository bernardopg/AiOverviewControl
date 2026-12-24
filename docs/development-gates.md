# Offline metadata and QML runtime gates

## Metadata and optional pre-push hook

Run `scripts/check-metadata` from any directory. It checks the release version
heading, numeric `major.minor.patch` version, locale JSON validity and exact
key parity, executable test/adapter files, and explicit CI registration of all
`tests/test-*.sh` suites. CI invokes the same script.

Install the repository hook explicitly (it is not installed automatically):

```bash
git config --local core.hooksPath .githooks
```

The hook checks the current working tree's metadata and, when `gitleaks` is
installed, scans only the commits being pushed for secrets. It is a
fast safeguard, **not** a replacement for the integration, shellcheck,
QML lint, package, and remote CI gates. If you already have `core.hooksPath`
configured, integrate the call into that hook instead of overwriting it.

`tests/test-metadata.sh` exercises rejection cases in a temporary fixture;
it never changes repository metadata or permissions.

## Workflow dependencies

See [update-audit.md](update-audit.md) for verified upstream versions and the
scope of repository-managed tooling.
`tests/test-workflow-dependencies.sh` guards immutable external action references,
downloaded-tool checksums and the Crowdin 5 native launcher. This offline test
does not discover future releases; Dependabot covers actions, pip and Docker, while pinned binary
versions still need explicit upstream review.

## Security scans

GitHub-managed CodeQL runs the extended suite for Actions, JavaScript/TypeScript
and Python with remote and local sources. Keep the managed setup enabled.
A second workflow uploading the same categories would duplicate results.
ShellCheck, Qt syntax checks and native tests cover the other runtime surfaces.
The security job starts both fuzzers together, waits for both and fails on
either exit status. Scorecard reports the actual single-maintainer policy.


`.github/workflows/security.yml` runs on every PR, push to `main` and weekly:

- **Secret scan**: gitleaks over the full Git history with redacted output, then
  TruffleHog reporting only credentials their issuer still accepts.
- **Workflow security audit**: zizmor over `.github/workflows`, failing on
  medium or higher findings.

Both are required checks on `main`. Reproduce them locally before pushing
workflow or fixture changes:

```bash
gitleaks git --no-banner --redact .
trufflehog git file://. --results=verified --fail --no-update
GH_TOKEN="$(gh auth token)" zizmor --min-severity=medium .github/workflows
```

Test fixtures must use obviously fake values (`fixture-work`, `offline-lint-placeholder`)
that match no real credential format. If gitleaks flags a fixture, change the
fixture rather than adding an allowlist. `scorecard.yml` publishes the OpenSSF
Scorecard on main, weekly and on branch-protection changes, and the Release workflow
attests build provenance for the published archives (see
[SECURITY.md](../.github/SECURITY.md#verifying-a-release)).

## Pinned order and retention feedback

Drag the ↕ handle on a pinned card onto another pinned card to insert before
it; no long press is required. The handle captures the gesture rather than
letting the page's Flickable scroll. Other card areas retain normal scrolling.
Unknown/self drops cannot add or remove pins; the runtime suite exercises forward
and backward moves and nonmutation.

The native suite uses an isolated home, a test settings service and offline
adapters. Install QtTest and Pillow for the visible pass. To retain captures,
run `AIOC_CAPTURE_DIR=/tmp/aioc-shots AIOC_REQUIRE_NATIVE_UI=1 AIOC_TEST_POINTER=1 tests/test-widget-runtime.sh` under Wayland with Dux Shell imports.
The visible pass changes every key in `settingDefaults` through its control
and checks the saved value before reset. A new key without a case fails the
suite. The service shim delegates reads and writes to Dux Shell's SettingsData
in a temporary home. A second Quickshell process loads the file, verifies
the resulting values (including automatically tracked profiles), clicks the
reset button twice and checks every default. QtTest supplies synthetic events.
The dropdown compositor grab is disabled, form fixtures populate text fields
before clicking Add and the test selects sections programmatically.

The suite also checks search, history polling, diagnostics and eight captures
across five locales. The preference count covers one change and reset per
key. It excludes combinations, other plugin flows and live provider accounts.
It is independent of shell statement coverage.

The dashboard replays a 700 ms history reveal and allows one to five Canvas
paint completions. The scene graph clips a fixed texture between repaints.
The settings pass reports the sample count, p95, maximum and count above
1000/60 ms for four bulk changes. These are Qt frame intervals. They include
scheduler jitter and cannot identify missed compositor presentations.
Compare runs on the same display, renderer and load. Headless CI timing
is informational.

`AIOC_TEST_POINTER=1 tests/test-widget-runtime.sh` also opens a temporary fixture window
and sends a fast synthetic mouse drag (without a hold). It checks that pin order
changes while page scroll position does not. The default invocation keeps windows
hidden and checks common header-center alignment for handle, logo, percentage,
actions and collapsed accent stripe. QtTest is required for the optional pointer
exercise. Other monitor/scale and touch configurations still need manual checks.

Settings displays the number of valid history snapshots and the number removed
by the latest trim. `providers/get-history-stats` reads only local files; the
settings page requests it when History and data opens and then follows the
configured refresh interval while visible. Rapid reopens reuse a five-second
snapshot. `history-trim.json` is written
atomically inside the existing history lock.

## Native provider journeys

With `AIOC_TEST_POINTER=1`, `tests/test-widget-runtime.sh` also runs
`tests/provider-e2e.sh`. To repeat just this pass under Wayland after
`scripts/qmlls-setup`, use

```bash
AIOC_CAPTURE_DIR=/tmp/aioc-providers tests/provider-e2e.sh "$HOME/.cache/dms-qmlls"
```

The test loads the real widget and provider scripts in a temporary home.
It starts with four unavailable cards, creates local session data, clicks
each Retry badge and verifies the remaining error count. Local telemetry
must recover before a full refresh. It then checks both bar orientations,
each expanded dashboard panel and the snapshot read by the Dash card.
One Antigravity account is signed in twice, with the current and the older
keyring entry, and must appear once with its real use (issue #173).
Five PNGs capture the initial failure and each recovered provider.

| Provider | Inputs and assertions |
| --- | --- |
| Codex / ChatGPT | Offline app-server JSONL exchange, Plus identity, 5-hour and weekly usage, countdown, available resets, usage link, cache reuse and session tokens with unknown cost |
| Claude | Offline OAuth response, session and weekly percentages, local transcript tokens and Claude details |
| Antigravity | Two SQLite IDE databases, offline OAuth and quota responses, independent accounts at 75% and 10%, leading identity and expanded account panel |
| pi | Local JSONL session, two models, 3,500 tokens, $0.75 and a plain reading without a countdown |

The test substitutes HTTP, CLI and keyring boundaries. SQLite, jq, adapter
processes, history files and Quickshell rendering run locally. It does not
log into a real account or spend reset credits. The four journeys measure
provider coverage for these scenarios only. Separate adapter suites exercise
additional authentication, cache, profile, pricing and malformed-input cases.

## QML runtime smoke

`tests/test-qml-smoke.sh` requires Quickshell (`qs`) and runs with the Qt offscreen
platform. CI provides it in an Arch Linux container. A temporary shell loads the
actual `LocalAnalyticsReader.qml`, with a deterministic bash adapter replacing
network/local account access. The suite checks pinned-order invariants, valid JSON, malformed JSON,
adapter errors, nonzero exit status, deadline cancellation, retry after timeout,
failure-retention policy, empty-argument scripts, and suppression of duplicate refreshes. All subprocesses are bounded and the
shell instance is stopped during cleanup. This test does not reload your Dux Shell.

The extracted component receives its provider, script path, and timeout from the
widget. It does not depend on Dux Shell services or dashboard state. The widget exposes
`codexStats`/`opencodeStats` snapshots from the reader's `result`.
Neither overrides QtQuick Item's default `data` property. The component is loaded
by URL so an existing Dux Shell engine's cached qmldir cannot break hot reload.

`tests/test-currency-qml.sh` also runs offscreen and verifies conversion, locale,
precision, unavailable-rate fallback and currency changes during an active request.

`tests/test-widget-runtime.sh` instantiates the actual widget, both bar pills,
extracted dashboard, settings body and settings window with real Dux Shell imports and
fixture provider scripts for the general smoke pass. Its default pass keeps the windows hidden. It checks empty-provider bindings and live BRL→USD changes.
The entry point is also compiled through DMS-style cache-busted `file://...?...`
URLs. It exercises the remaining-quota toggle, both pills, independent Claude
profiles through actual refresh/retry processes, per-profile analytics, a separate
Claude Code details panel per profile and window selection, settings reconstruction/persistence, removal/override cleanup and reset
with both features enabled together. Translation-load errors fail the suite.
Use `scripts/qmlls-setup` first, or supply the import-tree parent with
`AIOC_DMS_IMPORTS`. It needs a native Wayland connection because Qt offscreen
cannot construct Dux Shell PanelWindow types; without these prerequisites it reports
**SKIP** locally. CI makes it mandatory: the `qml-runtime` job checks out
Dux Shell (`duxlabs-dev/dux-shell`) at a pinned tag (with its `dux-qml-common` submodule), builds
the import tree with `scripts/qmlls-setup`, starts headless sway
(`WLR_BACKENDS=headless`, pixman renderer) and runs the suite, including the
pointer-drag pass, with `AIOC_REQUIRE_NATIVE_UI=1` so a missing prerequisite
fails instead of skipping. Bump the pinned Dux Shell ref when the plugin targets a
newer Dux Shell.

See [refactoring.md](refactoring.md) for the controller/dashboard/native-adapter
boundaries and [currency.md](currency.md) for monetary units and network policy.
Lint of all root QML files and recursive syntax/ShellCheck of `providers/` remain
mandatory.

## Running Dux Shell discovery

Use `scripts/reload-plugin` rather than guessing a config path. `dms run` can
launch Quickshell under `/run/user/<uid>/dms-shell/<hash>` (Dux Shell 2.x;
`danklinux-shell/<hash>` on 1.x), not `~/.config/quickshell/dms`. The script discovers running instances via
`qs list --all`, queries each plugin IPC target, and reloads only shells where
the plugin is loaded. It never enables intentionally disabled plugins.
Before contacting the running shell for `aiOverviewControl`, the helper validates
manifest/translation JSON, component/qmldir/JavaScript file availability and the
absence of merge conflicts in runtime source. A rejected checkout leaves the live
widget untouched. `tests/test-dms-reload.sh` checks this fail-closed behavior,
discovery and failure handling using a fake qs.

A Quickshell process started before a new QML/JavaScript dependency was installed
may reject a cache-busted reload with **File name case mismatch**, even when the
same code compiles in a fresh process. Restart Dux Shell once (`dms restart`) after such
an upgrade. A second normal load can reuse the old compiled component, so a
successful fallback is not proof that the new features are running. After the
restart, verify plugin status and repeat the reload; reopen any old popout.

## Translation coverage

`tests/test-i18n.sh` verifies every static QML translation lookup, all 38 provider
notes, exact key parity, nonempty strings, and interpolation parameters across
English, Portuguese (Brazil), Chinese (Simplified), Spanish, and German. The
provider notes previously bypassed the translation layer; they now use locale
keys (localized concise descriptions). Product names, CLI commands, environment
variable names, CSV/JSONL identifiers, and user/API-returned diagnostics remain
literal by design. This structural gate does not certify native-speaker wording
or translate arbitrary server messages.

## Codex credit snapshots

The dispatcher delegates persistence to `providers/record-usage-history`.
Quota snapshots retain their existing `{ts, provider, pct}` fields. For Codex,
a numeric nonnegative `credits.balance` also adds `creditBalance`, including
zero. The adapter populates this only from `rateLimitResetCredits.availableCount`;
its legacy `credits.remaining` individual-limit fallback is never recorded as a
balance. This is a count of reset credits, **not a USD balance**.
Unavailable/string-only balances are not persisted. A credit-only reading has
no `pct` field, so it cannot produce a fake zero-percent sparkline.

The writer uses a stable `flock` lock around append and retention, private cache
permissions, and atomic trimming through a unique temporary file. Recording is
best-effort: a cache write failure must not fail the provider refresh. The cache
remains `${XDG_CACHE_HOME:-~/.cache}/AiOverviewControl/usage-history.jsonl`.

JSONL exports preserve the optional field. CSV exports append `credit_balance`
after `percent`; unavailable values are empty, not zero. Consumers that assume
exactly four CSV columns need to accept the additional column. The history
reader tolerates malformed lines and returns only numeric percentage readings.
`tests/test-credit-history.sh` covers balance zero, unavailable balance,
concurrent appends, retention, and exports without accessing real accounts.

Codex now emits `windowMinutes` without an English `resetDescription`, letting
the existing widget window-label translations choose the label in every locale.

## Fuzzing

`tests/fuzz/fuzz_provider_responses.py` is an [atheris](https://github.com/google/atheris)
harness: it serves arbitrary HTTP statuses and bodies through a fake `curl` to
every API-key adapter and fails when the dispatcher does not return exactly
one well-formed result or when the fake credential appears in the output.

```bash
python3 -m venv /tmp/fuzz-venv
/tmp/fuzz-venv/bin/pip install --no-deps --require-hashes -r tests/fuzz/requirements.txt
/tmp/fuzz-venv/bin/python tests/fuzz/fuzz_provider_responses.py -max_total_time=60
```

`tests/fuzz/fuzz_local_readers.py` does the same for files read from disk: a
Claude Code transcript or `.credentials.json`, a Codex or pi session log, an
OpenCode message row (SQLite), the Grok CLI `auth.json` and the Cline CLI
`providers.json`. It fails on a non-zero exit, output the widget cannot parse
(Claude's `KEY=VALUE` lines included), a leaked credential, or a credential on
curl's command line. Run it the same way, with `fuzz_local_readers.py`.

The **Fuzz provider responses** job runs both harnesses directly, and the
**ClusterFuzzLite** workflow runs the same harnesses packaged by
`.clusterfuzzlite/build.sh`. To reproduce the ClusterFuzzLite build locally:

```bash
docker build -t aioc-cflite -f .clusterfuzzlite/Dockerfile .
docker run --rm -e SANITIZER=address -e FUZZING_LANGUAGE=python -e FUZZING_ENGINE=libfuzzer \
  -e ARCHITECTURE=x86_64 -v "$PWD/out:/out" aioc-cflite compile
```

## Statement coverage

The badge measures shell statements only. It does not measure E2E, QML,
JavaScript or the embedded jq programs. The QML smoke suite separately
checks the shared selection and rounding rules, including ties, empty
lists, missing timestamps and transitions between units.

`scripts/coverage [OUTPUT_DIR]` runs every non-QML `tests/test-*.sh` suite
under [kcov](https://github.com/SimonKagstrom/kcov), merges the runs and prints
statement coverage of `providers/` and `scripts/`, with a per-file table in
`OUTPUT_DIR/files.tsv` (default `./coverage/`, ignored by git). Set
`AIOC_COVERAGE_MIN=97` to fail below 97%, as the **Statement coverage** CI job
does. Coverage is at 100%; the gate leaves room for a hard-to-fake branch, but
a new adapter or script ships with tests for every statement.

The reporter checks that every provider file and every Bash script in
`scripts/` except the coverage runner is present exactly once. Empty reports,
missing sources and paths outside the source root fail. Use a fresh output
directory under the checkout or temporary directory. Subsequent runs reuse
only a directory marked by the runner.

The README coverage badge reads `coverage` from `docs/badges.json`: the whole
percentage, rounded down, so it never states more than was measured. CI runs
with `AIOC_COVERAGE_BADGE=check` and fails, naming the measured number, when
the file is stale. `AIOC_COVERAGE_BADGE=write scripts/coverage` updates it; build
the pinned kcov first (below), since another kcov build can count differently.

kcov's own percentage counts every physical line, including the body of a
multi-line jq or awk program, a heredoc body and a backslash-continued line.
Those lines belong to the statement that starts above them and are never
reported as executed, so `scripts/coverage-report` drops them and counts a
statement as one group, covered when any of its lines ran: kcov records the
hit of a multi-line quoted command on its closing line. The elements of a
multi-line array assignment are grouped the same way. Lines that run no
command (an empty `200) ;;` case branch, a `fi ;;` or `esac ;;` closing a
branch, a `}` or `done` that redirects a block) are never traced by bash, so
they join the statement above them too. `tests/test-coverage-report.sh` pins
these rules. The jq programs themselves are exercised by the fixture
assertions, not measured line by line.

bash reports a multi-line command inside a command substitution on its last
line, which kcov often does not list, so the statement reads as unexecuted even
when a test ran it. Keep such commands attributable: put curl arguments in an
array declared with `local -a` (or `declare -a` outside a function) and keep
the `$(curl "${args[@]}" …)` call on one line, write a short jq or awk program
on the same line as its command, move a longer jq program into a function
whose body is a plain command, and move a loop out of a `$(… | while …)`
pipeline into a function. A plain multi-line array assignment (`args=(…)`)
has the same problem; the `local`/`declare` form does not.

kcov 43 loses line tracking after a command whose multi-line quoted argument
contains a single quote, such as SQL with `''` literals: the statements after
it read as unexecuted. kcov fixed this after 43 (commit `ba175851`), so CI
builds the checksum-verified v44 release. Build it locally if your kcov is 43 or
older:

```bash
git clone https://github.com/SimonKagstrom/kcov /tmp/kcov && cd /tmp/kcov
git checkout v44
cmake -B build -DCMAKE_BUILD_TYPE=Release && cmake --build build --parallel
cd -
PATH="/tmp/kcov/build/src:$PATH" scripts/coverage
```

Coverage suites must not clear the environment (`env -i`) or unset
`BASH_ENV`: kcov traces child `bash` processes through it. Capture a
command's output before `grep -q` instead of piping into it; under kcov the
early pipe close turns into an `EPIPE` failure with `pipefail`.
