# mac-screens

[English](README.md) · [简体中文](README.zh-CN.md) · Deutsch

Ich nutze diesen Shell-Befehl unter macOS, um meine Displays schlafen zu legen, während ein Job weiterläuft. Wenn die Displays eingeschaltet bleiben sollen, kann ich stattdessen auf jedem Bildschirm ein schwarzes Fenster anzeigen. Die Beispiele unten führe ich im Verzeichnis des Repositorys aus.

## Displays schlafen legen

Im Terminal sehe ich mir zuerst eine Vorschau der Befehle zum Schlafen und Aufwecken an.

```sh
./mac-screens --dry-run off
./mac-screens --dry-run on
```

Für eine echte Schlafanforderung nutze ich eine macOS-Anmeldesession mit Zugriff auf launchd und eine Version von `lockf`, die File Descriptors unterstützt.

```sh
./mac-screens off
```

Das registriert bei launchd einen temporären Job, der `caffeinate -i -m -s` ausführt, bittet macOS, die Displays schlafen zu legen, und kehrt zum Terminal zurück. Der Job fordert Schutz vor dem Ruhezustand des Systems und der Festplatte bei Inaktivität an. Die zusätzliche Assertion gegen den Systemruhezustand gilt im Netzbetrieb. Wenn die Maus ein Display aufweckt, bleibt der Job registriert.

```sh
./mac-screens status
./mac-screens on
```

Mit `status` prüfe ich die in dieser Session registrierten Jobs. Es kann `OFF` ausgeben, obwohl ein Display leuchtet. In derselben Session führe ich `on` aus, um die Jobs zu entfernen und das Aufwecken anzufordern. Ich kann auch `./mac-screens toggle` ausführen, um abhängig von den registrierten Jobs umzuschalten.

Wenn ich dieselbe Session später noch erreichen kann, um `on` auszuführen, kann ich mit `./mac-screens off --lock` alle zwei Sekunden den Ruhezustand anfordern. Einmal gestartet, läuft die Wiederholung auch über weitere `off`-Anforderungen hinweg weiter. Mein Konto folgt seinen üblichen Einstellungen für die Bildschirmsperre.

## Bildschirme abdecken

Mit installierten Xcode Command Line Tools und einem macOS-SDK baue ich das Hilfsprogramm einmal.

```sh
mkdir -p build
clang -fobjc-arc blackout.m -framework Cocoa -framework CoreGraphics -framework IOKit -o build/blackout
```

In einer grafischen Anmeldesession starte ich die Abdeckung mit diesem Befehl.

```sh
./mac-screens black
```

Das Hilfsprogramm fordert Schutz vor dem Ruhezustand bei Inaktivität für System und Displays an und öffnet auf jedem beim Start vorhandenen Bildschirm ein schwarzes Fenster. Ich kann es schließen, indem ich ein Fenster anklicke oder eine Taste drücke, während die Abdeckung den Fokus hat. Wenn ich meine Session schützen muss, nutze ich die Systemsperre.

## Flags für den Ruhezustand bei Inaktivität prüfen

Mein synthetisches Beispiel hält absichtlich sowohl das System als auch die Displays wach. Ich kann es prüfen, ohne Energieeinstellungen zu ändern.

```sh
./mac-screens check-idle < examples/display-held.txt
```

Ich erwarte `FAIL: an assertion prevents display idle sleep` und Exit-Code 1. Wird nur das Display-Flag zurückgesetzt, gibt derselbe Check `PASS` aus und liefert 0.

```sh
sed '/PreventUserIdleDisplaySleep/s/1$/0/' examples/display-held.txt | ./mac-screens check-idle
```

Für einen Live-Wert nutze ich `pmset -g assertions | ./mac-screens check-idle`. Die beiden Flags beschreiben die systemweite Richtlinie für den Ruhezustand bei Inaktivität. Ein fehlendes, doppeltes oder fehlerhaftes Flag ergibt Exit-Code 2.

## Tests ausführen

```sh
./tests/run.sh
```

Die Offline-Testsuite führe ich mit Bash und Standard-Kommandozeilentools aus. Sie prüft das Beispiel, die Befehlsargumente und die Zustandswechsel der Jobs mit simulierten Systembefehlen. Mit macOS-SDK und clang kompiliert und linkt sie außerdem das Hilfsprogramm für die schwarzen Fenster und die fünfsekündige Testprobe für die Energie-Assertion in `assert_test.m`. Echtes Schlafen und Aufwecken der Displays, echte Zustandswechsel der Jobs und die Interaktion mit den schwarzen Fenstern brauchen weiterhin einen Test in einer grafischen Session.
