#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Fail if code has no tests, or if tests exist that a run would leave out:
#
#   - each engine module with code has a folder Engine/Tests/<Module>Tests;
#   - each such folder is a target in Engine/Package.swift, so `swift test` runs it;
#   - each such target is in the scheme in project.yml, so Xcode runs it too.
#
# A module that holds only comments is waiting for its phase and needs no tests. q2tool has no test target
# either: Scripts/verify.sh runs it.
set -euo pipefail
cd "${0:A:h}/.."
bad=0

complain() { print -u2 "check-test-targets.sh: $1"; bad=1 }

for folder in Engine/Sources/*(/); do
    module=${folder:t}
    [[ $module == q2tool ]] && continue
    if grep -qhvE '^[[:space:]]*(//.*)?$' $folder/**/*.swift && [[ ! -d Engine/Tests/${module}Tests ]]; then
        complain "$module has code but no Engine/Tests/${module}Tests"
    fi
done

targets=$(swift package --package-path Engine describe --type json)
for folder in Engine/Tests/*Tests(/); do
    target=${folder:t}
    grep -q "\"name\" : \"$target\"" <<< $targets || complain "$target is not in Engine/Package.swift"
    grep -q "package: SwiftQuake2Engine/$target\$" project.yml || complain "$target is not in the scheme in project.yml"
done

(( bad )) && exit 1
print 'check-test-targets.sh: all code has tests, and every run includes them'
