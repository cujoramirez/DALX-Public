#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp DALX/Examples.json "$tmp/"
sources=()
while IFS= read -r -d '' file; do
    sources+=("$file")
done < <(find DALX -name '*.swift' ! -name DALXApp.swift -print0)
xcrun swiftc -swift-version 5 -default-isolation MainActor -parse-as-library \
    "${sources[@]}" Tests/Smoke.swift -o "$tmp/ViewerChecks"
"$tmp/ViewerChecks"
