#!/bin/bash
# Opens each surface of the built app and checks what assistive apps (VoiceOver, Voice
# Control, AI agents) can read there; see accessibility_audit.swift. It quits a running
# copy of build/<NAME>.app first and opens it again afterwards. Its windows take no
# clicks or keys. Not part of `make check`: it needs a built app, a screen, the network
# and the Accessibility permission.
# The last run's output is kept in build/accessibility_audit.log.
set -euo pipefail
cd "$(dirname "$0")/.."
. Scripts/lib.sh
APP="build/$NAME.app"
[ -d "$APP" ] || Scripts/build.sh
mkdir -p build
/usr/bin/xcrun swiftc -swift-version 5 Scripts/accessibility_audit.swift -o build/accessibility_audit
LOG=build/accessibility_audit.log
{ date; git log --oneline -1; } > "$LOG"
# pipefail (set above) keeps the audit's own exit status through tee.
build/accessibility_audit "$PWD/$APP" 2>&1 | tee -a "$LOG"
