#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/snapshots
sources=()
for file in Sources/AIAwakeLockscreen/*.swift; do
    if [[ "$file" != */AIAwakeLockscreenApp.swift ]]; then sources+=("$file"); fi
done
swiftc -target "$(uname -m)-apple-macosx13.0" -parse-as-library "${sources[@]}" Scripts/snapshots.swift -o build/render-snapshots
for folder in Resources/*.lproj; do
    language="$(basename "$folder" .lproj)"
    build/render-snapshots build/snapshots -appLanguage "$language"
done
mkdir -p docs/images
swiftc Scripts/make_preview.swift -o build/compose-snapshots
for dir in build/snapshots/*; do
    [[ -d "$dir" ]] || continue
    build/compose-snapshots "$dir" "docs/images/$(basename "$dir").jpg"
done
