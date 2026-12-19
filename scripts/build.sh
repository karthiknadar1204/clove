#!/bin/bash
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
configuration="${1:-Debug}"
case "$configuration" in Debug|Release) ;; *) echo 'Use Debug or Release.' >&2; exit 2 ;; esac
cd "$repo_root"
mkdir -p build
xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration "$configuration" \
  -derivedDataPath build/DerivedData build > "build/native-${configuration}.log" 2>&1
echo "Built: $repo_root/build/DerivedData/Build/Products/$configuration/Morrow.app"
