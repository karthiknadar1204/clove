#!/bin/bash
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
work="$(cd "${1:?Pass the private build directory}" && pwd -P)"
[[ "$work" == "$PWD"/build/phase11/* ]] || exit 2
app="$work/notarized/Morrow.app"
if [[ ! -d "$app" ]]; then
    for ((i=0; i<40; i++)); do
        if xcodebuild -exportNotarizedApp -archivePath "$work/Morrow.xcarchive" \
            -exportPath "$work/notarized" >"$work/notary-result.log" 2>&1; then break; fi
        grep -q 'is processing' "$work/notary-result.log" || exit 1
        sleep 15
    done
fi
[[ -d "$app" ]]
if ! xcrun stapler validate "$app" >"$work/stapler.log" 2>&1; then
    xcrun stapler staple "$app"
fi
version=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || exit 1
feed="${2-}"
zip="Morrow-$version-Preview.zip"
ditto -c -k --keepParent --sequesterRsrc "$app" "$work/notarized/$zip"
(cd "$work/notarized" && shasum -a 256 "$zip" > "$zip.sha256")
python3 scripts/verify_phase11_artifact.py "$work/notarized/$zip" --expected-feed "$feed" \
    --sha256 "$(cut -d ' ' -f1 "$work/notarized/$zip.sha256")" | tee "$work/verification.json"
