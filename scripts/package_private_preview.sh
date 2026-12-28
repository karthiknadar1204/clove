#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
root="$PWD/build/phase11"
feed=
settings=()
case "${1:-}" in
    preview) [[ $# == 1 ]] || exit 2 ;;
    upgrade-source)
        port="${2:-}"
        [[ $# == 2 && "$port" =~ ^[1-9][0-9]{3,4}$ ]] && ((port >= 1024 && port <= 65535)) || exit 2
        feed="http://127.0.0.1:$port/appcast.xml"
        settings=(MARKETING_VERSION=0.2.0 CURRENT_PROJECT_VERSION=3)
        ;;
    *) echo 'Usage: package_private_preview.sh preview | upgrade-source <loopback port>' >&2; exit 2 ;;
esac

mkdir -p "$root"
work=$(mktemp -d "$root/package.XXXXXXXX")
archive="$work/Morrow.xcarchive"
echo "Local build directory: $work"
packages="$root/dd/SourcePackages"
[[ -d "$packages/checkouts/Sparkle" ]] || packages="$PWD/build/DerivedData/SourcePackages"

xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Release \
    -destination generic/platform=macOS -derivedDataPath "$root/release-dd" \
    -clonedSourcePackagesDirPath "$packages" -disableAutomaticPackageResolution -onlyUsePackageVersionsFromResolvedFile -jobs 5 \
    -archivePath "$archive" "MORROW_UPDATE_FEED_URL=$feed" \
    ${settings[@]+"${settings[@]}"} archive >"$work/archive.log" 2>&1
plutil -replace destination -string export -o "$work/export.plist" Config/Notarize.plist
plutil -insert manageAppVersionAndBuildNumber -bool NO "$work/export.plist"
plutil -insert uploadSymbols -bool NO "$work/export.plist"
[[ "$(plutil -extract destination raw "$work/export.plist")" == export ]]
xcodebuild -exportArchive -archivePath "$archive" -exportPath "$work/export" \
    -exportOptionsPlist "$work/export.plist" >"$work/export.log" 2>&1
app="$work/export/Morrow.app"
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
zip="Morrow-$version-Preview.zip"
ditto -c -k --keepParent --sequesterRsrc "$app" "$work/$zip"
(cd "$work" && shasum -a 256 "$zip" > "$zip.sha256")
PYTHONPATH=scripts python3 -B -c 'from test_signed_update import verify_local_preview
from pathlib import Path
import json, sys
print(json.dumps(verify_local_preview(Path(sys.argv[1]), sys.argv[2], sys.argv[3]), indent=2))' \
    "$work/$zip" "$(cut -d ' ' -f1 "$work/$zip.sha256")" "$feed" | tee "$work/local-verification.json"
