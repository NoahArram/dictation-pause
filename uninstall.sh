#!/bin/zsh
launchctl bootout gui/$UID/uk.noaharram.dictation-pause 2>/dev/null
rm -f ~/Library/LaunchAgents/uk.noaharram.dictation-pause.plist ~/.local/bin/dictation-pause ~/Library/Logs/dictation-pause.log
