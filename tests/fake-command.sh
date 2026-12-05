#!/bin/sh
set -eu

# These commands only read and write the test's temporary directory.
jobs=$TMPDIR/jobs
case ${0##*/} in
    getconf) [ "$*" = DARWIN_USER_TEMP_DIR ] && printf '%s\n' "$TMPDIR" ;;
    lockf) [ "$*" = '-t 10 9' ] ;;
    pmset) [ "$*" = displaysleepnow ] && [ ! -f "$TMPDIR/reject-sleep" ] ;;
    caffeinate)
        [ "$*" = '-u -t 1' ] || exit 1
        printf 'wake\n' >> "$TMPDIR/events" ;;
    launchctl)
        case "$1" in
            list)
                [ ! -f "$TMPDIR/reject-list" ] || exit 1
                if [ "$#" -eq 2 ]; then
                    test -f "$jobs/$2"
                else
                    for job in "$jobs"/*; do
                        if [ -f "$job" ]; then printf '%s\t0\t%s\n' - "${job##*/}"; fi
                    done
                fi ;;
            submit)
                [ "$2" = -l ] && [ "$4" = -- ] || exit 1
                if [ -e "$jobs/$3" ]; then
                    echo "duplicate submission: $3" >> "$TMPDIR/events"
                    exit 1
                fi
                # Save the arguments as text. Never execute the submitted command.
                printf '%s\n' "$@" > "$jobs/$3" ;;
            remove)
                if [ -f "$TMPDIR/lose-list-on-remove" ]; then
                    # The service is still stopping when its status becomes unreadable.
                    touch "$TMPDIR/reject-list"
                    exit 0
                fi
                [ ! -f "$TMPDIR/reject-remove-$2" ] || exit 1
                rm -- "$jobs/$2"
                # Model a job which exited between listing and removal.
                [ ! -f "$TMPDIR/already-gone" ] ;;
            *) exit 99 ;;
        esac ;;
    *) exit 99 ;;
esac
