#!/bin/zsh
# Drives the installed dictation-pause with a fake player and a fake mic user. Close real media first.
cd "$(dirname "$0")"
T=$(mktemp -d)
app=$T/NPTest.app/Contents
mkdir -p $app/MacOS
swiftc -O player.swift -o $app/MacOS/NPTest
cat > $app/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>uk.noaharram.nptest</string><key>CFBundleExecutable</key><string>NPTest</string><key>CFBundlePackageType</key><string>APPL</string></dict></plist>
P
codesign --force --sign - $T/NPTest.app
# $1: output name, $2: code identifier
mic() {
  cat > $T/$1.plist <<P
<?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict><key>CFBundleIdentifier</key><string>$2</string><key>NSMicrophoneUsageDescription</key><string>test</string></dict></plist>
P
  swiftc -O mic.swift -o $T/$1 -Xlinker -sectcreate -Xlinker __TEXT -Xlinker __info_plist -Xlinker $T/$1.plist
  codesign --force --sign - -i $2 $T/$1
}
mic claude com.anthropic.mictest
mic other uk.noaharram.othermic
fail=0
expect() { # $1 name, $2 expected events
  sleep 1.5
  got=$(tail -n +$((seen+1)) $T/events | tr '\n' ' ' | sed 's/ $//')
  seen=$(wc -l < $T/events)
  if [[ $got == "$2" ]]; then echo "ok   $1"; else echo "FAIL $1: expected '$2' got '$got'"; fail=1; fi
}
$app/MacOS/NPTest > $T/events & player=$!
seen=0; expect "player starts" "PLAY"
$T/claude 2 >/dev/null; expect "playing: pause, then resume" "PAUSE PLAY"
kill -USR2 $player; expect "setup: pause" "PAUSE"
$T/claude 2 >/dev/null; expect "already paused: untouched" ""
kill -USR1 $player; expect "setup: play" "PLAY"
$T/claude 1 >/dev/null; $T/claude 1 >/dev/null; sleep 1
got=$(tail -n +$((seen+1)) $T/events | tr "\n" " "); seen=$(wc -l < $T/events)
[[ $got == (PAUSE PLAY |PAUSE PLAY PAUSE PLAY ) ]] && echo "ok   two quick dictations" || { echo "FAIL two quick dictations: $got"; fail=1; }
$T/claude 4 >/dev/null & m=$!; sleep 2; kill -USR1 $player; wait $m; expect "play pressed mid-dictation" "PAUSE PLAY"
$T/other 2 >/dev/null; expect "another app using the mic: ignored" ""
$T/other 8 >/dev/null & o=$!; sleep 2; $T/claude 2 >/dev/null; expect "Claude while another app holds the mic" "PAUSE PLAY"; wait $o
kill $player; sleep 1
$T/claude 2 >/dev/null; sleep 1; echo "nothing open: see log"; tail -2 ~/Library/Logs/dictation-pause.log
rm -rf $T
exit $fail
