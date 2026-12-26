#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build
build_dir="$(swift build --show-bin-path)"
objects=()
for object in "$build_dir"/Flowline.build/*.swift.o "$build_dir"/FlowCore.build/*.swift.o; do
    case "$object" in */FlowlineApp.swift.o) continue ;; esac
    objects+=("$object")
done
swiftc -parse-as-library -I "$build_dir/Modules" \
    Tests/FlowlineTests/FlowlineTests.swift Verification/AcceptanceRunner.swift \
    "${objects[@]}" -o "$build_dir/FlowlineAcceptance"
"$build_dir/TimerLogicVerification"
"$build_dir/FlowlineAcceptance"
