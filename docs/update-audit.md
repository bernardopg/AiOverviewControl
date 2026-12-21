# Dependency and workflow audit

Verified on 2026-12-21 against upstream releases and repository settings.
Updates normally wait seven days. The pinned versions below are the versions
tested for this release. Runner images and distribution packages can change.

## Automated updates

[Dependabot](../.github/dependabot.yml) checks GitHub Actions at the root,
Python wheels in `tests/fuzz` and the Dockerfile in `.clusterfuzzlite` every
Monday. Keep the Atheris hashes and image digest when accepting changes.
Binary downloads, the static jq build argument and the Dux checkout require
a separate release and digest review. The plugin has no npm or Rust lockfile.

## Pinned tools

| Consumer | Verified version | Source |
| --- | --- | --- |
| Git checkout | 7.0.1 | [checkout](https://github.com/actions/checkout/releases/tag/v7.0.1) |
| Path labels | 7.0.0 | [labeler](https://github.com/actions/labeler/releases/tag/v7.0.0) |
| Provenance | 4.2.2 | [attest-build-provenance](https://github.com/actions/attest-build-provenance/releases/tag/v4.2.2) |
| OpenSSF | 2.6.0 | [scorecard-action](https://github.com/ossf/scorecard-action/releases/tag/v2.6.0) |
| Scorecard upload | 4.39.7 | [codeql-action](https://github.com/github/codeql-action/releases/tag/v4.39.7) |
| Workflow syntax | 1.7.12 | [actionlint](https://github.com/rhysd/actionlint/releases/tag/v1.7.12) |
| Shell diagnostics | 0.12.0 | [ShellCheck](https://github.com/koalaman/shellcheck/releases/tag/v0.12.0) |
| Statement coverage | 44 | [kcov](https://github.com/SimonKagstrom/kcov/releases/tag/v44) |
| Translation lint and sync | 5.6.1 | [Crowdin CLI](https://github.com/crowdin/crowdin-cli/releases/tag/5.6.1) |
| Secret patterns | 8.30.1 | [Gitleaks](https://github.com/gitleaks/gitleaks/releases/tag/v8.30.1) |
| Verified secrets | 3.100.1 | [TruffleHog](https://github.com/trufflesecurity/trufflehog/releases/tag/v3.100.1) |
| Workflow security | 1.33.1 | [zizmor](https://github.com/zizmorcore/zizmor/releases/tag/v1.33.1) |
| Native integration | 2.1.2 | [Dux Shell](https://github.com/duxlabs-dev/dux-shell/releases/tag/v2.1.2) |

Use the exact hashes in [CI](../.github/workflows/ci.yml),
[security](../.github/workflows/security.yml), [Crowdin](../.github/workflows/crowdin.yml)
and [ClusterFuzzLite](../.github/workflows/cflite.yml). The native gate checks
out Dux Shell with its submodules and uses headless Sway. Dux Shell 2.2.1 and
TruffleHog 3.100.2 were inside the seven-day window at review time.

## Delivery boundaries

The [workflow tests](../tests/test-workflow-dependencies.sh) check immutable
action references, checkout credentials, binary checksums, the release job
order and Dependabot directories. The [release job](../.github/workflows/release.yml)
first checks main ancestry and a signed tag with a temporary GPG keyring.
Reusable CI runs without repository secrets. The publishing job checks the tag
again and attaches both archives, checksums and provenance.

GitHub manages CodeQL with extended queries for Actions, JavaScript/TypeScript
and Python. Local files and remote inputs are in scope. The Scorecard workflow
uploads its own SARIF. Its review and branch protection findings reflect the
single-maintainer policy described in [repository rules](repository-rules.md).

## OSS-Fuzz image quarantine

GCR exposes the upload time in its manifest listing, but Dependabot cannot
always read it. Docker proposals can arrive immediately. The required
Changelog integrity job and the ClusterFuzzLite build both run
`scripts/check-builder-age` on pull requests before accepting a changed
builder. Missing metadata, an unpinned image or fewer than seven full days
since upload fail the check. Unchanged pins need no registry connection.
Actions and pip retain their Dependabot cooldowns.

Review the exact digest in the [GCR listing](https://gcr.io/v2/oss-fuzz-base/base-builder-python/tags/list).
Rerun failed jobs after the waiting period or choose an older verified digest.
Include a substantive Unreleased entry for dependency PRs. Pushing a manual
change to a Dependabot branch transfers responsibility for subsequent updates
to the maintainer.
