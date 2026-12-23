#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Fail if a Swift file imports anything but Apple's frameworks and this project's modules (design doc 5.1).
#
#     Scripts/check-imports.sh              Check the package, the app and the tests.
#     Scripts/check-imports.sh --self-test  Check that a planted import of another library is caught.
set -euo pipefail
cd "${0:A:h}/.."

apple=(
    Swift Foundation Synchronization Observation Testing PackageDescription OSLog Darwin System
    SwiftUI AppKit UniformTypeIdentifiers
    Metal QuartzCore CoreGraphics ImageIO simd
    PHASE AVFAudio CoreAudio Accelerate
    Compression CryptoKit
)
own=(Engine/Sources/*(/:t) Quake2TestSupport SwiftQuake2)

# Print "file: module" for every import that is on neither list; fail if there is one.
check() {
    local file line module bad=0
    for file in "$@"; do
        while IFS= read -r line; do
            # Drop attributes, the access level, a kind such as `struct`, and any submodule or symbol.
            module=$(sed -E 's/^.*import[[:space:]]+//; s/^(struct|class|enum|protocol|func|var|let|typealias)[[:space:]]+//; s/[^A-Za-z0-9_].*$//' <<< $line)
            if (( ! ${apple[(Ie)$module]} && ! ${own[(Ie)$module]} )); then
                print -u2 "$file: $module"
                bad=1
            fi
        done < <(grep -E '^[[:space:]]*(@[A-Za-z_()]+[[:space:]]+)*((public|package|internal|fileprivate|private)[[:space:]]+)?import[[:space:]]' $file || true)
    done
    return $bad
}

if [[ ${1:-} == --self-test ]]; then
    folder=$(mktemp -d)
    trap 'rm -r -- "${folder:?}"' EXIT
    print 'import Foundation\npublic import struct Metal.MTLSize\n@testable import Quake2Foundation' > $folder/Good.swift
    print 'import Foundation\n@preconcurrency internal import SDL3' > $folder/Bad.swift
    check $folder/Good.swift || { print -u2 'check-imports.sh: rejects allowed imports'; exit 1 }
    if check $folder/Bad.swift 2> /dev/null; then
        print -u2 'check-imports.sh: does not catch another library'
        exit 1
    fi
    print 'check-imports.sh: self-test passed'
    exit 0
fi

check Engine/Package.swift {Engine/Sources,Engine/Tests,App,AppTests}/**/*.swift \
    || { print -u2 'check-imports.sh: the imports above are not allowed'; exit 1 }
print 'check-imports.sh: only Apple frameworks and our own modules'
