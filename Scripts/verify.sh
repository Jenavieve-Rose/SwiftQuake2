#!/bin/zsh
# SPDX-License-Identifier: GPL-2.0-or-later
#
# The gate: everything that must hold before a phase is committed, apart from Scripts/parity.sh.
#
#     Scripts/verify.sh [--all | --since REV]
#
# It checks the formatting, the licence lines, the Xcode project, the imports and the test targets; builds the
# package and the app from nothing, for Debug and for Release, without a warning; runs the phase's tests twice,
# optimised with Metal's validation on and then under the Thread Sanitizer; and runs the app's tests.
#
# The builds and tests run side by side, so their lines can come in any order.
#
# --all        Run every test, not only this phase's.
# --since REV  Count the test files changed since REV as this phase's.
#
# The logs are in .build/verify. A step that fails ends its lane, and the run with a non-zero exit code.
set -euo pipefail
cd "${0:A:h}/.."

all=false
since=''
while (( $# )); do
    case $1 in
        --all) all=true; shift ;;
        --since) since=${2:?--since needs a commit}; shift 2 ;;
        *) print -u2 "verify.sh: unknown argument $1"; exit 2 ;;
    esac
done

output=$PWD/.build/verify
rm -rf -- "${output:?}"
mkdir -p $output

# The two warnings that don't count: Xcode's remark that an app without App Intents has none, and SwiftPM's when
# two test processes that start together both make the link to the build folder. One of them makes it.
harmless=(-e 'warning: Metadata extraction skipped, no AppIntents.framework dependency found'
    -e "warning: unable to create symbolic link at $output/threads/debug: ")

# step NAME COMMAND...: runs a command with its output in a log. It fails if the command does, or if the log
# holds a warning: some of the tools' warnings aren't errors even when the compiler's are.
step() {
    local name=$1 log=$output/${1// /-}.log started=$SECONDS
    shift
    if ! "$@" > $log 2>&1; then
        tail -40 $log >&2
        print -u2 "verify.sh: FAILED: $name (all of it is in $log)"
        exit 1
    fi
    if grep -E '(^|[: ])warning: ' $log | grep -vF $harmless >&2; then
        print -u2 "verify.sh: FAILED: $name gave the warnings above ($log)"
        exit 1
    fi
    print "verify.sh: $name: ok ($(( SECONDS - started )) s)"
}

licence_lines() {
    local file bad=0
    git ls-files --cached --others --exclude-standard -- '*.swift' '*.metal' '*.[ch]' '*.py' '*.sh' '*.yml' \
        | while IFS= read -r file; do
            [[ -e $file ]] || continue
            head -3 $file | grep -q 'SPDX-License-Identifier: GPL-2.0-or-later' || { print "$file"; bad=1 }
        done
    (( ! bad )) || { print 'The files above have no SPDX line.'; return 1 }
}

# XcodeGen writes paths relative to the project, so the project is made again in place and compared with a copy.
xcode_project() {
    cp -R SwiftQuake2.xcodeproj $output/committed.xcodeproj
    xcodegen generate --quiet
    diff -r -x xcuserdata -x project.xcworkspace $output/committed.xcodeproj SwiftQuake2.xcodeproj
}

app() {
    xcodebuild -project SwiftQuake2.xcodeproj -scheme SwiftQuake2 -destination 'platform=macOS,arch=arm64' \
        -derivedDataPath $output/app "$@"
}

# Every filter must be a test that ran: a filter that matches nothing would pass without testing anything.
tests() {
    local log=$output/${1// /-}.log name=$1
    shift
    step $name "$@"
    grep -qE 'Test run with [1-9][0-9]* tests?' $log \
        || { print -u2 "verify.sh: FAILED: $name ran no test ($log)"; exit 1 }
}

step 'formatting' swift format lint --strict --recursive App AppTests Engine/Package.swift Engine/Sources Engine/Tests
step 'licence lines' licence_lines
step 'Xcode project' xcode_project
step 'import check itself' Scripts/check-imports.sh --self-test
step 'imports' Scripts/check-imports.sh
step 'test targets' Scripts/check-test-targets.sh
[[ -d ../Quake-2 ]] && step 'tables of monsters' python3 Reference/monster-tables.py --check

# The long tests of the game on retail maps have processes of their own under the Thread Sanitizer, which would
# take one process many minutes. Each of the six gets every sixth map (SWIFTQUAKE2_PART). The runs with players and
# those with monsters follow, each in its own process and only so many at a time, so that the Mac isn't asked for more
# than it has.
long='Quake2ServerTests\.RetailGameTests/'
mapped='Quake2ServerTests\.MonsterMapTests/'
played='Quake2ServerTests\.PlayedGameTests/'
hunted='Quake2ServerTests\.HuntTests/'
played_runs=(alone armoury frags partners chat wet guests)
hunts=(fact1 jail5 city2 lab strike)
brawls=(troops heavy air mixed)
shares=6
at_once=$(( $(sysctl -n hw.ncpu) * 2 / 3 ))
has_long=$all

filters=()
if ! $all; then
    names=("${(@f)$(Scripts/phase-tests.sh $since)}")
    [[ -n $names[1] ]] || { print -u2 'verify.sh: FAILED: no test file has changed in this phase'; exit 1 }
    for name in $names; do
        filters+=(--filter $name)
        case $name in
            '^Quake2ServerTests\.' | '^Quake2ServerTests\.RetailGameTests/' | '^Quake2ServerTests\.PlayedGameTests/' \
                | '^Quake2ServerTests\.MonsterMapTests/' | '^Quake2ServerTests\.HuntTests/')
                has_long=true ;;
        esac
    done
fi
package=(--package-path Engine)
release=(-c release -Xswiftc -enable-testing)

# The rest doesn't depend on each other's results, so it runs in three lanes at once. Each build has a folder of
# its own; two builds in one folder would wait for each other or fail.
debug_lane() {
    step 'package Debug' swift build $package --scratch-path $output/debug --build-tests
    step 'q2tool' swift run $package --scratch-path $output/debug --skip-build q2tool
    grep -q '3.19, protocol 34' $output/q2tool.log || { print -u2 'verify.sh: FAILED: q2tool has no banner'; exit 1 }
    step 'package with Thread Sanitizer' \
        swift build $package --scratch-path $output/threads --build-tests --sanitize thread
    thread_tests
}

# Runs the tests under the Thread Sanitizer, the long ones side by side with the others. All of them run, each once.
thread_tests() {
    local name='tests with Thread Sanitizer' running=() failed=false part job
    local run=(swift test $package --scratch-path $output/threads --sanitize thread --skip-build --ignore-lock)
    if ! $has_long; then
        tests $name $run $filters
        return
    fi
    # Each job is a name, what is set for it, and its filter and what that leaves out.
    local jobs=() words
    jobs+=("$name, long but the maps|-|$long|${long}every")
    jobs+=("$name, frames with monsters|-|$mapped|${mapped}every")
    for part in {1..$shares}; do
        jobs+=("$name, maps $part of $shares|SWIFTQUAKE2_PART=$part/$shares|${long}every|-")
        jobs+=("$name, maps with monsters $part of $shares|SWIFTQUAKE2_PART=$part/$shares|${mapped}every|-")
        jobs+=("$name, arena $part of $shares|SWIFTQUAKE2_PART=$part/$shares|${hunted}round|-")
    done
    for part in $played_runs; do jobs+=("$name, played $part|-|$played$part|-"); done
    for part in $hunts tour; do jobs+=("$name, hunt $part|SWIFTQUAKE2_ROUND=$part|${hunted}hunt|-"); done
    for part in $hunts; do jobs+=("$name, saves $part|SWIFTQUAKE2_ROUND=$part|${hunted}saves|-"); done
    for part in $brawls; do jobs+=("$name, brawl $part|SWIFTQUAKE2_ROUND=$part|${hunted}brawl|-"); done

    ( tests $name $run $filters --skip $long --skip $played --skip $mapped --skip $hunted ) &
    running+=($!)
    for job in $jobs; do
        words=("${(@s:|:)job}")
        # Begin the next one as soon as any has ended.
        while (( ${#running} >= at_once )); do
            for part in $running; do
                kill -0 $part 2> /dev/null && continue
                wait $part || failed=true
                running=(${running:#$part})
            done
            (( ${#running} < at_once )) || sleep 0.5
        done
        [[ $words[2] == - ]] && words[2]=SWIFTQUAKE2_ANY=1
        [[ $words[4] == - ]] && words[4]=NOTHING_IS_LEFT_OUT
        ( tests $words[1] env $words[2] $run --filter $words[3] --skip $words[4] ) &
        running+=($!)
    done
    for job in $running; do wait $job || failed=true; done
    $failed && exit 1
    return 0
}

release_lane() {
    step 'package Release' swift build $package --scratch-path $output/release --build-tests $release
    tests 'tests with Metal validation' env MTL_DEBUG_LAYER=1 MTL_SHADER_VALIDATION=1 \
        swift test $package --scratch-path $output/release $release $filters
}

app_lane() {
    step 'app Debug' app -quiet -configuration Debug build
    tests 'app tests' app -configuration Debug -only-testing:SwiftQuake2Tests test
    step 'app Release' app -quiet -configuration Release build
}

lanes=()
for lane in debug_lane release_lane app_lane; do
    ( $lane ) &
    lanes+=($!)
done
failed=false
for lane in $lanes; do wait $lane || failed=true; done
$failed && { print -u2 'verify.sh: FAILED: see above'; exit 1 }
print 'verify.sh: passed'
