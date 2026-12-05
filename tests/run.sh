#!/bin/bash
set -eu
export LC_ALL=C
unset CDPATH

root=$(cd -P -- "$(dirname -- "$0")/.." && pwd -P)
work=$(mktemp -d "${TMPDIR:-/tmp}/mac-screens-tests.XXXXXXXX")
work=$(cd -P -- "$work" && pwd -P)
trap 'find "$work" -depth -delete' EXIT

passed=0
failed=0
skipped=0
pass() { passed=$((passed + 1)); }
fail() { failed=$((failed + 1)); printf 'FAIL: %s\n' "$*" >&2; }

# Isolate the CLI from any locally built overlay and from real power commands.
mkdir -p "$work/copy/build" "$work/guard" "$work/state" "$work/compiler"
cp "$root/mac-screens" "$root/check-idle.awk" "$work/copy/"
export FORBIDDEN_LOG="$work/unexpected-calls"
cat > "$work/guard/deny" <<'SH'
#!/bin/sh
printf '%s\n' "${0##*/}" >> "$FORBIDDEN_LOG"
exit 99
SH
chmod +x "$work/guard/deny"
tools=(pmset caffeinate launchctl getconf lockf)
for name in "${tools[@]}"; do
    ln -s deny "$work/guard/$name"
done
ln -s "$work/guard/deny" "$work/copy/build/blackout"
cd -- "$work"
command_dir=$work/guard

expect_cli() {
    local expected=$1 status=0
    shift
    output=$(PATH="$command_dir:$PATH" TMPDIR="$work/state" \
        "$work/copy/mac-screens" "$@" 2>&1) || status=$?
    if [[ $status == "$expected" ]]; then
        pass
    else
        fail "mac-screens $*: expected exit $expected, got $status ($output)"
    fi
}

contains() {
    if [[ $output == *"$1"* ]]; then
        pass
    else
        fail "expected '$1' in output: $output"
    fi
}

expect_cli 0 --help
expect_cli 2
expect_cli 2 unknown
expect_cli 2 --dry-run
expect_cli 2 --lock off
expect_cli 2 off --unexpected
expect_cli 2 on --lock
expect_cli 2 status extra
expect_cli 2 --dry-run black extra

expect_cli 0 --dry-run off
contains 'caffeinate -i -m -s'
contains 'pmset displaysleepnow'
expect_cli 0 --dry-run off --lock
contains '2'
expect_cli 0 --dry-run on
contains 'caffeinate -u -t 1'
expect_cli 0 --dry-run toggle --lock
contains 'pmset displaysleepnow'
contains 'caffeinate -u -t 1'
expect_cli 0 --dry-run status
expect_cli 0 --dry-run black
contains 'build/blackout'

expect_cli 1 check-idle < "$root/examples/display-held.txt"
contains 'FAIL: an assertion prevents display idle sleep'
expect_cli 0 check-idle <<'SAMPLE'
   PreventUserIdleSystemSleep  1
   PreventUserIdleDisplaySleep 0
SAMPLE
contains 'PASS:'
expect_cli 1 check-idle <<'SAMPLE'
   PreventUserIdleSystemSleep  0
   PreventUserIdleDisplaySleep 0
SAMPLE
contains 'FAIL:'
expect_cli 2 check-idle <<'SAMPLE'
   PreventUserIdleSystemSleep  1
   PreventUserIdleDisplaySleep 0
   PreventUserIdleDisplaySleep 1
SAMPLE
expect_cli 2 check-idle <<'SAMPLE'
   PreventUserIdleSystemSleep  yes
   PreventUserIdleDisplaySleep 0
SAMPLE
expect_cli 2 check-idle <<'SAMPLE'
   PreventUserIdleSystemSleep  1
SAMPLE

good_input=$'PreventUserIdleSystemSleep 1\nPreventUserIdleDisplaySleep 0'
ln -s copy/mac-screens "$work/tool link"
for entry in copy/mac-screens './tool link'; do
    if CDPATH=. PATH="$command_dir:$PATH" "$entry" check-idle <<< "$good_input" >/dev/null; then
        pass
    else
        fail "cannot find checker when called as $entry"
    fi
done
expect_cli 0 check-idle <<< $'PreventUserIdleSystemSleep 1\r\nPreventUserIdleDisplaySleep 0\r'
contains 'PASS:'
printf 'PreventUserIdleSystemSleep 1\000bad\nPreventUserIdleDisplaySleep 0\n' > "$work/corrupt"
expect_cli 2 check-idle < "$work/corrupt"
contains 'INVALID:'
printf 'PreventUserIdleSystemSleep 1\377\nPreventUserIdleDisplaySleep 0\n' > "$work/corrupt"
expect_cli 2 check-idle < "$work/corrupt"
contains 'INVALID:'
printf 'Other text \377\n%s\n' "$good_input" > "$work/unrelated"
expect_cli 0 check-idle < "$work/unrelated"
contains 'PASS:'
expect_cli 2 check-idle < /dev/null
contains 'INVALID:'

if [[ -f $FORBIDDEN_LOG ]]; then
    fail "an offline check invoked $(cat "$FORBIDDEN_LOG")"
else
    pass
fi
if [[ -n $(ls -A "$work/state") ]]; then
    fail 'an offline check wrote runtime state'
else
    pass
fi

# Follow the same executable link to the black helper and propagate its exit code.
status=0
PATH="$command_dir:$PATH" './tool link' black || status=$?
if [[ $status == 99 && $(cat "$FORBIDDEN_LOG") == blackout ]]; then pass
else fail 'black did not run the helper beside the linked CLI'; fi
rm "$work/copy/build/blackout"
expect_cli 1 black
contains 'Build build/blackout first'

# Exercise the state transitions against a file-backed service list.
command_dir=$work/fakes
jobs=$work/state/jobs
mkdir -p "$jobs" "$command_dir"
for name in "${tools[@]}"; do
    ln -s "$root/tests/fake-command.sh" "$command_dir/$name"
done
expect_jobs() {
    local actual expected
    actual=$(ls -1 "$jobs")
    expected=$(printf '%s\n' "$@")
    if [[ $actual == "$expected" ]]; then pass
    else fail "expected jobs [$expected], found [$actual]"; fi
}
awake=local.mac-screens.awake
repeat=local.mac-screens.repeat
expect_cli 0 status
contains 'ON'
expect_cli 0 off
expect_jobs "$awake"
expect_cli 0 status
contains 'OFF'
if [[ $(tail -n 4 "$jobs/$awake") == $'/usr/bin/caffeinate\n-i\n-m\n-s' ]]; then pass
else fail 'unexpected keep-awake command'; fi
expect_cli 0 off --lock
expect_cli 0 off --lock
expect_jobs "$awake" "$repeat"
expect_cli 0 status
contains 'OFF (repeat requested)'
expect_cli 0 toggle
expect_jobs
if [[ $(cat "$work/state/events") == wake ]]; then pass
else fail 'expected a single wake and no duplicate submissions'; fi

# Sleep failure must roll back only the jobs started by this invocation.
touch "$work/state/reject-sleep"
expect_cli 1 off --lock
expect_jobs
rm "$work/state/reject-sleep"
expect_cli 0 off
touch "$work/state/reject-sleep"
expect_cli 1 off --lock
expect_jobs "$awake"
expect_cli 0 on
expect_jobs
rm "$work/state/reject-sleep"

# Spaces are legal inside another service's label.
touch "$jobs/$awake helper"
expect_cli 0 status
contains 'ON'
expect_cli 0 off
expect_jobs "$awake" "$awake helper"
expect_cli 0 on
expect_jobs "$awake helper"
rm "$jobs/$awake helper"

# A missing reply from launchctl does not confirm that the repeat job stopped.
expect_cli 0 off --lock
touch "$work/state/lose-list-on-remove"
: > "$work/state/events"
expect_cli 1 on
contains 'Cannot read the launchd job list'
expect_jobs "$awake" "$repeat"
if [[ ! -s $work/state/events ]]; then pass; else fail 'woke before confirming removal'; fi
rm "$work/state/lose-list-on-remove" "$work/state/reject-list"

# A job which exited on its own already satisfies the removal request.
touch "$work/state/already-gone"
expect_cli 0 on
expect_jobs
rm "$work/state/already-gone"
expect_cli 0 on

# A failed rollback must still release any other newly acquired assertion.
touch "$work/state/reject-sleep" "$work/state/reject-remove-$repeat"
expect_cli 1 off --lock
expect_jobs "$repeat"
rm "$work/state/reject-sleep" "$work/state/reject-remove-$repeat"
expect_cli 0 on
expect_jobs

compile_check() {
    if TMPDIR="$work/compiler" "$compiler" -isysroot "$sdk" -fobjc-arc \
            -fno-modules -Wall -Wextra -Werror "$@"; then
        pass
    else
        fail "clang $*"
    fi
}

# Model an empty caller-owned temporary directory and check it after SDK discovery.
mkdir "$work/caller-temp"
export TMPDIR="$work/caller-temp"
if [[ $(uname -s) == Darwin ]] && xcode-select -p >/dev/null 2>&1 &&
        compiler=$(TMPDIR="$work/compiler" xcrun --no-cache --find clang 2>/dev/null) &&
        sdk=$(TMPDIR="$work/compiler" xcrun --no-cache --sdk macosx --show-sdk-path 2>/dev/null) &&
        [[ -x $compiler && -d $sdk ]]; then
    compile_check -fsyntax-only "$root/blackout.m"
    compile_check -fsyntax-only "$root/assert_test.m"
    compile_check "$root/blackout.m" -framework Cocoa -framework CoreGraphics \
        -framework IOKit -o "$work/compiler/blackout"
    compile_check "$root/assert_test.m" -framework CoreFoundation -framework IOKit \
        -o "$work/compiler/assert_test"
    # Older headers lack the activation method introduced in macOS 14.
    for older_sdk in "${sdk%/*}"/MacOSX13*.sdk; do
        [[ -d $older_sdk && ! $older_sdk -ef $sdk ]] || break
        sdk="$older_sdk" compile_check -fsyntax-only "$root/blackout.m"
        break
    done
else
    printf 'SKIP: Objective-C checks need clang and a macOS SDK\n'
    skipped=1
fi
if [[ -z $(ls -A "$TMPDIR") ]]; then pass
else fail 'the compiler checks left files in the caller temporary directory'; fi

printf 'SUMMARY: %d passed, %d failed, %d skipped\n' "$passed" "$failed" "$skipped"
[[ $failed == 0 ]]
