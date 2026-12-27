#!/bin/zsh
# 公证输出单独存放，避免与临时签名的开发包混用。
set -euo pipefail
cd "${0:A:h:h}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
identity="${FILO_DEVELOPER_ID:-}"
profile="${FILO_NOTARY_PROFILE:-Filo-notary}"
if [[ "$identity" != "Developer ID Application: "* ]] ||
   ! security find-identity -v -p codesigning | grep -F "\"$identity\"" >/dev/null; then
  echo '请将 FILO_DEVELOPER_ID 设为钥匙串中有效的 Developer ID Application 证书全名。' >&2
  exit 1
fi
xcrun notarytool history --keychain-profile "$profile" >/dev/null
unset FILO_REPO FILO_DMG_OUT FILO_RELEASE_VERSION
./scripts/build-release.command
work=$(mktemp -d "${TMPDIR:-/tmp}/filo-notary.XXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/Filo.app"
ditto .build/Build/Products/Release/Filo.app "$app"
xattr -cr "$app"
codesign --force --timestamp --options runtime --entitlements Filo/Filo.entitlements --sign "$identity" "$app"
codesign --verify --deep --strict "$app"
notarize() {
  local artifact="$1"
  xcrun notarytool submit "$artifact" --keychain-profile "$profile" --wait --output-format plist > "$work/result.plist"
  if [[ "$(plutil -extract status raw "$work/result.plist")" != Accepted ]]; then
    plutil -p "$work/result.plist" >&2
    return 1
  fi
}
staple() {
  xcrun stapler staple "$1"
  xcrun stapler validate "$1"
}
ditto -c -k --keepParent "$app" "$work/Filo.zip"
notarize "$work/Filo.zip"
staple "$app"
spctl --assess --type execute --verbose "$app"
FILO_APP="$app" FILO_DIST_DIR="$work" FILO_ADHOC_SIGN=0 ./scripts/package-dmg.sh
images=("$work"/Filo-*.dmg)
[[ ${#images[@]} == 1 ]]
image="${images[1]}"
codesign --force --timestamp --sign "$identity" "$image"
notarize "$image"
staple "$image"
codesign --verify --strict "$image"
spctl --assess --type open --context context:primary-signature --verbose "$image"
hdiutil verify "$image"
mkdir -p dist/notarized
cp "$image" dist/notarized/
cd dist/notarized
shasum -a 256 "${image:t}" > "${image:t}.sha256"
shasum -a 256 -c "${image:t}.sha256"
