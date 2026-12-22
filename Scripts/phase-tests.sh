#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Print the filters that make `swift test` run one phase's tests, one filter on each line.
#
#     Scripts/phase-tests.sh [REV]
#
# A phase's tests are the suites in the test files that changed since REV, which is the last commit whose
# subject starts with "Phase N:" unless it is given. A changed file without a suite is a helper, so its whole
# target runs. If no phase has been committed yet, every test target runs.
set -euo pipefail
cd "${0:A:h}/.."

base=${1:-$(git log -1 --format=%H --extended-regexp --grep='^Phase [0-9]+: ' 2> /dev/null || true)}
if [[ -z $base ]]; then
    for folder in Engine/Tests/*Tests(/); do print -r -- "^${folder:t}\."; done
    exit 0
fi
git rev-parse --quiet --verify "$base^{commit}" > /dev/null \
    || { print -u2 "phase-tests.sh: $base is not a commit"; exit 2 }

{
    git diff --name-only --diff-filter=d $base -- Engine/Tests
    git ls-files --others --exclude-standard -- Engine/Tests
} | sort -u | while IFS= read -r file; do
    target=${${file#Engine/Tests/}%%/*}
    [[ $target == *Tests ]] || continue
    suites=()
    if [[ $file == *.swift ]]; then
        suites=(${(f)"$(sed -nE '/^@Suite/,/\{/s/^.*(struct|class|actor|enum)[[:space:]]+([A-Za-z0-9_]+).*$/\2/p' $file)"})
    fi
    if (( $#suites )); then
        for suite in $suites; do print -r -- "^$target\.$suite/"; done
    else
        print -r -- "^$target\."
    fi
done | sort -u
