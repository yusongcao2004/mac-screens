# mac-screens

English · [简体中文](README.zh-CN.md) · [Deutsch](README.de.md)

I use this shell command on macOS to put my displays to sleep while a job keeps running. When I want to keep the displays powered, I can put a black window on each screen instead. I run the examples below from the repository directory.

## Put the displays to sleep

I preview the sleep and wake commands from a terminal.

```sh
./mac-screens --dry-run off
./mac-screens --dry-run on
```

For a real sleep request, I use a macOS login session with access to launchd and a version of `lockf` that supports file descriptors.

```sh
./mac-screens off
```

This registers a temporary job with launchd to run `caffeinate -i -m -s`, asks macOS to put the displays to sleep, and returns to the terminal. The job requests protection from idle system and disk sleep. The extra system sleep assertion applies on AC power. If the mouse wakes a display, the job stays registered.

```sh
./mac-screens status
./mac-screens on
```

I use `status` to check the jobs registered in this session. It can print `OFF` while a display is lit. I run `on` in the same session to remove the jobs and request a wake. I can also run `./mac-screens toggle` to switch according to the registered jobs.

When I can still reach the same session to run `on`, I can use `./mac-screens off --lock` to request sleep every two seconds. Once started, repetition continues across further `off` requests. My account follows its usual screen-lock settings.

## Cover the screens

With the Xcode Command Line Tools and a macOS SDK installed, I build the helper once.

```sh
mkdir -p build
clang -fobjc-arc blackout.m -framework Cocoa -framework CoreGraphics -framework IOKit -o build/blackout
```

In a graphical login session, I start the cover with this command.

```sh
./mac-screens black
```

The helper requests idle sleep protection for the system and displays and opens a black window on each screen present at startup. I can dismiss it by clicking a window or pressing a key while the cover has focus. I use the system lock when I need to protect my session.

## Check the idle sleep flags

My synthetic example deliberately holds both the system and the displays awake. I can check it without changing any power settings.

```sh
./mac-screens check-idle < examples/display-held.txt
```

I expect `FAIL: an assertion prevents display idle sleep` and exit code 1. Clearing just the display flag makes the same check print `PASS` and return 0.

```sh
sed '/PreventUserIdleDisplaySleep/s/1$/0/' examples/display-held.txt | ./mac-screens check-idle
```

For a live reading, I use `pmset -g assertions | ./mac-screens check-idle`. The two flags describe system-wide idle sleep policy. A missing, repeated or malformed flag gives exit code 2.

## Run the tests

```sh
./tests/run.sh
```

I run the offline suite with Bash and standard command-line tools. It checks the example, command arguments and job transitions using simulated system commands. With a macOS SDK and clang it also compiles and links the black window helper and the five-second power assertion probe in `assert_test.m`. Physical display sleep and wake, live job transitions and interaction with the black windows still need a graphical-session test.
