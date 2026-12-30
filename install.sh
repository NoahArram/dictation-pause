#!/bin/zsh
set -euo pipefail
cd "$(dirname "$0")"
command -v swiftc >/dev/null && xcrun --find swiftc >/dev/null || { echo "Install the Command Line Tools first: xcode-select --install"; exit 1 }
if ! command -v media-control >/dev/null && [[ ! -x /opt/homebrew/bin/media-control && ! -x /usr/local/bin/media-control ]]; then
  command -v brew >/dev/null || { echo "Install Homebrew first (https://brew.sh), then run this again"; exit 1 }
  brew install media-control
fi
# A stable signing identity keeps permission grants across rebuilds; ad-hoc ("-") works but may not.
if [[ -z ${IDENTITY:-} ]]; then
  security find-identity -v -p codesigning | grep -q "Apple Development" && IDENTITY="Apple Development" || IDENTITY=-
fi
plist=~/Library/LaunchAgents/uk.noaharram.dictation-pause.plist
mkdir -p ~/.local/bin ~/Library/LaunchAgents ~/Library/Logs
swiftc -O -swift-version 5 main.swift -o ~/.local/bin/dictation-pause
codesign --force --sign "$IDENTITY" -i uk.noaharram.dictation-pause ~/.local/bin/dictation-pause
sed "s|HOME_DIR|$HOME|g" uk.noaharram.dictation-pause.plist > $plist
launchctl bootout gui/$UID/uk.noaharram.dictation-pause 2>/dev/null || true
sleep 0.5
launchctl bootstrap gui/$UID $plist
