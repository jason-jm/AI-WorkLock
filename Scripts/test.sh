#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

# Some standalone Command Line Tools versions ship Swift Testing outside the plugin search path.
plugins="$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
if [[ -f "$plugins/libTestingMacros.dylib" ]]; then
    exec swift test --disable-xctest -Xswiftc -plugin-path -Xswiftc "$plugins" "$@"
fi
exec swift test --disable-xctest "$@"
