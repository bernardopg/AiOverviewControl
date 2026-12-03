# Repository branch rules and rulesets

The desired GitHub policies are versioned in
`.github/repository-rules/main.json` and `release-tags.json`, which are repository
rulesets, and `labeler-pull-request-target.json`, a repository Actions event
policy. They are not workflows that silently grant themselves administrative access.
Applying or changing them requires repository admin permission; review both the
committed policy and the live GitHub policy after any administrative change.

## Main branch

`main: reviewed delivery and complete changelog` applies to `refs/heads/main`:

- Pull request required: no direct delivery to main, including administrator pushes.
- Force pushes and deletion forbidden; no bypass actors are configured.
- All review conversations must be resolved.
- The branch must be up to date and pass the fourteen named checks in the policy,
  including **Changelog integrity**, **DCO sign-off** (see
  [CONTRIBUTING.md](../CONTRIBUTING.md#developer-certificate-of-origin)), **Secret scan** (gitleaks and verified
  TruffleHog over the full history), **Statement coverage** (97% minimum),
  **Fuzz provider responses** and **Workflow security audit** (zizmor). Checks are bound to the GitHub Actions app
  (integration ID 15368), not a same-named status posted by an arbitrary actor.
- Required approving-review count is **zero**: this repository permits a sole
  maintainer to merge their own release PR after gates pass. This is not a claim
  of independent human approval. Set it to one when another eligible reviewer is
  available; requiring self-approval would deadlock the release workflow.

These are the branch protection rules, enforced by a modern branch-target
ruleset. Do not duplicate them with an independently drifting legacy branch
protection policy. The policy deliberately permits merge commits so the source
commits and their CI evidence remain in the release's ancestry.

## Changelog contract

`scripts/check-changelog` is the common executable interface for PR CI, metadata,
packaging and release-body extraction. It rejects missing/duplicate version
sections, empty headings, comments, fenced snippets and placeholder-only notes.

- No version bump: add a substantive new bullet to **Unreleased**, compared with
  the PR base. Reordering/removing old bullets or modifying comments is not enough.
- Version bump: advance `plugin.json` beyond the base and create a unique,
  substantive matching version section. Leave Unreleased available for future PRs.
- Release publication: validate the tag against the manifest and emit only its
  section, with relative documentation links bound to that immutable tag.
- Archives: validate their own manifest/changelog, not uncommitted local text.

All PRs, including docs/tooling PRs, have the same notes contract. This avoids
path-based exceptions that would allow important release behavior to go undocumented.
GitHub rulesets themselves cannot understand Markdown: the mandatory check is
what makes the content rule enforceable. Required checks only protect the
workflow code actually running; administrators can still edit repository settings.

## Release tags

`release tags: immutable` applies to `refs/tags/v*`: updates/deletion are forbidden
without changing the policy. GitHub rejected a tag-name-pattern rule for this
repository, so semantic naming is enforced by the release gate rather than claimed
as a tag-creation restriction. Publication requires `vMAJOR.MINOR.PATCH` matching
the manifest. Tag creation alone does not prove CI: the release workflow separately
enforces tag/manifest agreement, main ancestry, full reusable CI and validated
release notes before publishing assets.

## Actions event policy for the labeler

Since 2026-12-02 GitHub blocks the `pull_request_target` event in public
repositories unless an Actions event policy allows it. Without one, every
Labeler run ends in **Startup failure** with "GitHub restricts
`pull_request_target` on public repositories by default"
([Securely using `pull_request_target`](https://docs.github.com/en/actions/reference/security/securely-using-pull_request_target)).

`Labeler: allow pull_request_target`
(`.github/repository-rules/labeler-pull-request-target.json`) is an active
repository Actions policy that targets only `.github/workflows/labeler.yml` and
allows only `pull_request_target` for it. The labeler needs that event to label
pull requests from forks, whose `pull_request` token is read-only. It reads
`.github/labeler.yml` from the base branch and never checks out or runs pull
request code. Every other workflow stays under GitHub's default policy, so a
new `pull_request_target` workflow does not run until a policy names it.

## Apply and audit

Use admin-authenticated GitHub tooling, preserving any unrelated rulesets. For a
new policy:

```bash
gh api --method POST repos/OWNER/REPO/rulesets --input .github/repository-rules/main.json
gh api --method POST repos/OWNER/REPO/rulesets --input .github/repository-rules/release-tags.json
gh api repos/OWNER/REPO/rulesets
# Read each returned ID and compare the enforcement, scope and complete rule set.
gh api repos/OWNER/REPO/rulesets/RULESET_ID
```

The labeler's Actions event policy has its own endpoint:

```bash
gh api --method POST -H 'X-GitHub-Api-Version: 2026-03-10' \
  repos/OWNER/REPO/actions/policies --input .github/repository-rules/labeler-pull-request-target.json
gh api -H 'X-GitHub-Api-Version: 2026-03-10' repos/OWNER/REPO/actions/policies
```

Do not use an admin bypass or disable checks to fix an empty changelog. Repair the
notes on the PR branch, rerun the check, then merge the verified head. For a
mistaken published version, make a new version/tag rather than rewriting the old one.
