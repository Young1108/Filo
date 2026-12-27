#!/bin/zsh
# Package the finished Filo.app into a drag-to-Applications DMG.
#
set -euo pipefail

REPO="${FILO_REPO:-${0:A:h:h}}"
SOURCE_APP="${FILO_APP:-$REPO/.build/Build/Products/Release/Filo.app}"
DIST="${FILO_DIST_DIR:-$REPO/dist}"

if [[ ! -d "$SOURCE_APP" ]]; then
  echo "找不到应用: $SOURCE_APP" >&2
  echo "先运行 scripts/build-release.command，或用 FILO_APP 指定 .app" >&2
  exit 1
fi

SHORT_VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' \
  "$SOURCE_APP/Contents/Info.plist")
BUILD_VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' \
  "$SOURCE_APP/Contents/Info.plist")
RELEASE_VERSION="${FILO_RELEASE_VERSION:-$SHORT_VERSION}"
ARCHS=$(lipo -archs "$SOURCE_APP/Contents/MacOS/Filo" | tr ' ' '-')
ARCHS="${ARCHS:-unknown}"

mkdir -p "$DIST"
OUT="${FILO_DMG_OUT:-$DIST/Filo-${RELEASE_VERSION}-${ARCHS}.dmg}"
VOLUME_NAME="${FILO_DMG_VOLUME_NAME:-Filo ${RELEASE_VERSION}}"

STAGE=$(mktemp -d "${TMPDIR:-/tmp}/filo-dmg.XXXXXX")
cleanup() {
  rm -rf "$STAGE"
}
trap cleanup EXIT INT TERM
INDEX_MARKER="$STAGE/.metadata_never_index"
touch "$INDEX_MARKER"

# ditto preserves the bundle structure, symlinks and extended attributes better
# than cp -R for signed app bundles.
ditto "$SOURCE_APP" "$STAGE/Filo.app"

# Preserve sandbox entitlements when signing an unsigned CI build.
# Set FILO_ADHOC_SIGN=0 when the staged app is already Developer ID signed.
if [[ "${FILO_ADHOC_SIGN:-1}" == "1" ]]; then
  # Finder metadata/resource forks copied from the installed app make codesign
  # fail with "resource fork, Finder information, or similar detritus not
  # allowed". Strip extended attributes on the disposable copy only.
  xattr -cr "$STAGE/Filo.app"
  codesign --force --sign - --entitlements "$REPO/Filo/Filo.entitlements" --options runtime "$STAGE/Filo.app"
fi

rm -f "$OUT" "${OUT}.sha256"

BACKGROUND="$REPO/packaging/dmg-background.png"
DMGBUILD_SETTINGS="$REPO/packaging/dmg-settings.py"
DMGBUILD_LIB="$REPO/packaging/python"
DMGBUILD_LOG="${TMPDIR:-/tmp}/filo-dmgbuild.log"
FANCY_DMG="${FILO_DMG_FANCY:-1}"
FANCY_CREATED=0

if [[ "$FANCY_DMG" == "1" && -f "$BACKGROUND" \
  && -f "$DMGBUILD_SETTINGS" && -f "$DMGBUILD_LIB/dmgbuild/__init__.py" \
  && -x /usr/bin/python3 ]]; then
  echo "创建带背景的安装窗口..."

  # dmgbuild writes .DS_Store directly and does not need Finder automation.
  # The vendored Python packages keep this path available on a clean macOS
  # install and on GitHub Actions.
  if env PATH="/usr/bin:/bin:/usr/sbin:/sbin" \
    PYTHONPATH="$DMGBUILD_LIB" \
    /usr/bin/python3 -m dmgbuild \
    -s "$DMGBUILD_SETTINGS" \
    -Dapp="$STAGE/Filo.app" \
    -Dindex_marker="$INDEX_MARKER" \
    -Dbackground="$BACKGROUND" \
    -Dvolume_icon="$SOURCE_APP/Contents/Resources/AppIcon.icns" \
    "$VOLUME_NAME" "$OUT" >"$DMGBUILD_LOG" 2>&1; then
    FANCY_CREATED=1
  else
    echo "dmgbuild 失败，回退到无背景 DMG。日志: $DMGBUILD_LOG" >&2
    tail -20 "$DMGBUILD_LOG" >&2 || true
    rm -f "$OUT"
  fi
fi

if [[ "$FANCY_CREATED" != "1" ]]; then
  # Plain fallback remains fully installable. It is also used when Python or
  # the vendored builder is unavailable.
  echo "创建基础安装镜像..."
  ln -sfn /Applications "$STAGE/Applications"

  if [[ -f "$SOURCE_APP/Contents/Resources/AppIcon.icns" ]] && command -v SetFile >/dev/null; then
    cp "$SOURCE_APP/Contents/Resources/AppIcon.icns" "$STAGE/.VolumeIcon.icns"
    SetFile -a C "$STAGE" 2>/dev/null || true
  fi

  # macOS 26 deprecates `hdiutil create` in favour of `diskutil image create
  # from`. Keep hdiutil as a fallback so the script still works on older macOS.
  if diskutil image create from --help >/dev/null 2>&1; then
    if ! IMAGE_OUTPUT=$(diskutil image create from \
      --format UDZO \
      --volumeName "$VOLUME_NAME" \
      "$STAGE" "$OUT" 2>&1); then
      echo "$IMAGE_OUTPUT" >&2
      exit 1
    fi
  else
    hdiutil create \
      -volname "$VOLUME_NAME" \
      -srcfolder "$STAGE" \
      -ov \
      -format UDZO \
      -imagekey zlib-level=9 \
      "$OUT" >/dev/null
  fi
fi

hdiutil verify "$OUT" >/dev/null

CHECKSUM=$(shasum -a 256 "$OUT" | awk '{print $1}')
printf '%s  %s\n' "$CHECKSUM" "$(basename "$OUT")" > "${OUT}.sha256"

echo "应用版本: $SHORT_VERSION ($BUILD_VERSION)"
echo "架构: $ARCHS"
echo "DMG: $OUT"
echo "SHA-256: $CHECKSUM"
