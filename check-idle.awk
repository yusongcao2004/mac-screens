# Read the two idle-sleep flags in a pmset assertion summary.
{ sub(/\r$/, "") }
$1 == "PreventUserIdleSystemSleep" || $1 == "PreventUserIdleDisplaySleep" {
    count[$1]++
    if (NF != 2 || $2 !~ /^[01]$/)
        invalid = 1
    flag[$1] = $2
}

END {
    system_key = "PreventUserIdleSystemSleep"
    display_key = "PreventUserIdleDisplaySleep"
    if (invalid || count[system_key] != 1 || count[display_key] != 1) {
        print "INVALID: expected one 0 or 1 for each idle-sleep flag"
        exit 2
    }

    if (!flag[system_key])
        print "FAIL: the system idle-sleep flag is clear"
    if (flag[display_key])
        print "FAIL: an assertion prevents display idle sleep"
    if (!flag[system_key] || flag[display_key])
        exit 1

    print "PASS: system idle sleep is held and the display idle-sleep flag is clear"
}
