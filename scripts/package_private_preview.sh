#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
root="$PWD/build/phase11"
mkdir -p "$root"
work=$(mktemp -d "$root/package.XXXXXXXX")
archive="$work/Morrow.xcarchive"
echo "Local build directory: $work"
feed=
settings=()
case "${1:-}" in
    preview) ;;
    upgrade-source)
        port="${2:-}"
        [[ "$port" =~ ^[1-9][0-9]{3,4}$ ]] && ((port >= 1024 && port <= 65535)) || exit 2
        feed="http://127.0.0.1:$port/appcast.xml"
        settings=(MARKETING_VERSION=0.1.1 CURRENT_PROJECT_VERSION=2)
        ;;
    *) echo 'Usage: package_private_preview.sh preview | upgrade-source <loopback port>' >&2; exit 2 ;;
esac

xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Release \
    -destination generic/platform=macOS -derivedDataPath "$root/release-dd" \
    -clonedSourcePackagesDirPath "$root/dd/SourcePackages" -disableAutomaticPackageResolution -jobs 5 \
    -archivePath "$archive" -allowProvisioningUpdates "MORROW_UPDATE_FEED_URL=$feed" \
    ${settings[@]+"${settings[@]}"} archive >"$work/archive.log" 2>&1
plutil -replace destination -string export -o "$work/export.plist" Config/Notarize.plist
xcodebuild -exportArchive -archivePath "$archive" -exportPath "$work/export" \
    -exportOptionsPlist "$work/export.plist" -allowProvisioningUpdates >"$work/export.log" 2>&1
PYTHONPATH=scripts python3 -B -c 'from verify_phase11_artifact import verify_app
from pathlib import Path
import sys
print(verify_app(Path(sys.argv[1]), sys.argv[2]))' "$work/export/Morrow.app" "$feed"
xcodebuild -exportArchive -archivePath "$archive" -exportPath "$work/upload" \
    -exportOptionsPlist Config/Notarize.plist -allowProvisioningUpdates >"$work/notarize.log" 2>&1
bash scripts/finish_private_preview.sh "$work" "$feed"
