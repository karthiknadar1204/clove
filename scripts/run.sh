#!/bin/bash
set -euo pipefail
repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
"$repo_root/scripts/build.sh" Debug
open -a "$repo_root/build/DerivedData/Build/Products/Debug/Morrow.app" --args --show-popover
