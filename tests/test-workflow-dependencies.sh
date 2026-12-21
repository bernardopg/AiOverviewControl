#!/usr/bin/env bash
# Offline supply-chain contract, not a claim about future upstream releases.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
python3 - <<'PY'
import re
from pathlib import Path

def unpinned(source):
    result = []
    for match in re.finditer(r'^\s*(?:-\s*)?uses:\s*(\S+)', source, re.M):
        action = match.group(1)
        if action.startswith('./'):
            continue
        if not re.fullmatch(r'[^@\s]+@[a-f0-9]{40}', action):
            result.append(action)
    return result

assert unpinned('    - uses: actions/checkout@v4\n') == ['actions/checkout@v4']
assert not unpinned('    - uses: actions/checkout@' + 'a' * 40 + ' # v7.0.1\n')
assert not unpinned('    uses: ./.github/workflows/ci.yml\n')
assert unpinned('    uses: owner/repo/workflow.yml@main\n')
errors = []
for file in Path('.github/workflows').glob('*.yml'):
    errors.extend(f'{file}: mutable external reference {x}' for x in unpinned(file.read_text()))
source = Path('.github/workflows/ci.yml').read_text()
for name in ('ACTIONLINT', 'SHELLCHECK', 'CROWDIN_CLI'):
    if not re.search(r'^\s+' + name + r'_SHA256: "[a-f0-9]{64}"$', source, re.M):
        errors.append(f'{name}: missing artifact checksum')
if 'crowdin-linux-x64' not in source or 'steps.crowdin_cli.outputs.binary' not in source:
    errors.append('Crowdin native CLI artifact/output contract missing')
if 'steps.crowdin_cli.outputs.jar' in source or 'CROWDIN_JAR' in source:
    errors.append('Crowdin 5 must not use the legacy Java launcher')

security = Path('.github/workflows/security.yml').read_text()
for name in ('GITLEAKS', 'TRUFFLEHOG', 'ZIZMOR'):
    if not re.search(r'^\s+' + name + r'_SHA256: "[a-f0-9]{64}"$', security, re.M):
        errors.append(f'{name}: missing artifact checksum')
for command in ('gitleaks git', 'trufflehog git file://.', '--results=verified', 'zizmor --format=github'):
    if command not in security:
        errors.append(f'security.yml no longer runs: {command}')
for file in Path('.github/workflows').glob('*.yml'):
    text = file.read_text()
    if re.search(r'^\s*secrets:\s*inherit\b', text, re.M):
        errors.append(f'{file}: forwards every secret (secrets: inherit)')
    # A persisted checkout token is readable by every later step.
    for match in re.finditer(r'uses: actions/checkout@\S+[^\n]*\n((?:\s{8,}[^\n]*\n){0,6})', text):
        if 'persist-credentials: false' not in match.group(1):
            line = text[:match.start()].count('\n') + 1
            errors.append(f'{file}:{line}: checkout persists credentials')
release = Path('.github/workflows/release.yml').read_text()
if 'actions/attest-build-provenance@' not in release or '--verify-tag' not in release:
    errors.append('release.yml must attest provenance and publish only a pushed tag')
if 'git verify-tag' not in release or 'origin/main:.github/release-signing-keys.asc' not in release:
    errors.append('release.yml must verify the tag signature against the keys on main')
if 'fuzz_provider_responses.py' not in security or 'fuzz_local_readers.py' not in security or '--require-hashes' not in security:
    errors.append('security.yml must fuzz provider responses with hash-pinned dependencies')
for line in Path('tests/fuzz/requirements.txt').read_text().splitlines():
    if re.match(r'^[A-Za-z0-9_.-]+', line) and not re.match(r'^[A-Za-z0-9_.-]+==[^ ]+ \\$', line):
        errors.append(f'tests/fuzz/requirements.txt: {line!r} is not pinned to an exact, hashed version')
crowdin = Path('.github/workflows/crowdin.yml').read_text()
for key in ('CROWDIN_CLI_VERSION', 'CROWDIN_CLI_SHA256'):
    pattern = rf'^  {key}: "([^"]+)"$'
    if not re.findall(pattern, source, re.M) or re.findall(pattern, source, re.M) != re.findall(pattern, crowdin, re.M):
        errors.append(f'{key} mismatch between lint and sync')
if 'CROWDIN_API_TOKEN' in source + release or "github.ref == 'refs/heads/main'" not in crowdin:
    errors.append('Crowdin credentials belong only in the main sync')
if 'needs: validate' not in release or 'needs: ci' not in release or 'git rev-parse "refs/tags/$TAG^{commit}"' not in release:
    errors.append('Release must bind the signed tag to HEAD before CI and publication')
if not re.search(r'KCOV_SHA256: "[0-9a-f]{64}"', source) or './tests/*.qml' not in source:
    errors.append('Missing kcov checksum or QML test lint')
dependabot = Path('.github/dependabot.yml').read_text()
for ecosystem, directory in [('github-actions','/'), ('pip','/tests/fuzz'), ('docker','/.clusterfuzzlite')]:
    if f'package-ecosystem: "{ecosystem}"\n    directory: "{directory}"' not in dependabot:
        errors.append(f'Dependabot missing {ecosystem} in {directory}')
labeler = Path('.github/workflows/labeler.yml').read_text()
if 'actions/checkout@' in labeler or re.search(r'^\s*(?:- )?run:', labeler, re.M):
    errors.append('Labeler must never check out or execute PR code')
if errors:
    raise SystemExit('\n'.join(errors))
print('OK: immutable action references, artifact checksums, Crowdin 5 native launcher, '
      'secret/workflow scans, scoped secrets, signed tags, hashed fuzz dependencies and release provenance')
PY

# Exercise the real age gate with a local repository and offline registry.
gate="$PWD/scripts/check-builder-age"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q
mkdir .clusterfuzzlite
file=.clusterfuzzlite/Dockerfile
printf 'FROM old\n' > "$file"
git add "$file"
commit_fixture() {
    git -c user.name=Test -c user.email=test@example.invalid commit -qam fixture
}
commit_fixture
base=$(git rev-parse HEAD)
digest=sha256:$(printf '%064d' 1)
printf 'FROM gcr.io/oss-fuzz-base/base-builder-python@%s\n' "$digest" > "$file"
commit_fixture
cat > curl <<'STUB'
#!/bin/sh
printf '%s\n' "$REGISTRY"
STUB
chmod +x curl
export PATH="$tmp:$PATH"
export REGISTRY
for age in 6 8; do
    REGISTRY=$(jq -nc --arg key "$digest" --argjson days "$age" \
        '{manifest:{($key):{timeUploadedMs:((now-$days*86400)*1000|floor|tostring)}}}')
    if "$gate" "$base" >/dev/null 2>&1; then
        [[ $age == 8 ]]
    else
        [[ $age == 6 ]]
    fi
done
REGISTRY='{}'
if "$gate" "$base" >/dev/null 2>&1; then
    echo 'Accepted missing registry data' >&2
    exit 1
fi
"$gate" "$(git rev-parse HEAD)"

# Editing build instructions without changing the pin needs no registry data.
pinned=$(git rev-parse HEAD)
printf 'RUN true\n' >> "$file"
commit_fixture
"$gate" "$pinned"

# A mutable tag must fail even with an otherwise eligible registry entry.
printf 'FROM gcr.io/oss-fuzz-base/base-builder-python:latest\n' > "$file"
commit_fixture
if "$gate" "$pinned" >output 2>&1; then
    echo 'Accepted mutable builder tag' >&2
    exit 1
fi
grep -Fq 'Expected one digest-pinned OSS-Fuzz Python builder' output
