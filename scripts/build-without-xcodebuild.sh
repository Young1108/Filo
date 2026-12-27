#!/bin/zsh
# Release build without xcodebuild.
#
# Why this exists: `xcodebuild` resolves SwiftPM dependencies, which spawns
# `sandbox-exec`. Inside an already sandboxed process tree that fails with
# `sandbox_apply: Operation not permitted`, and the macro plugins
# (`@Observable`, `@State`, SwiftData `@Model`) fail the same way. This script
# compiles the app module directly with `swiftc`, reusing the package objects
# that a previous successful `xcodebuild` left in `.build/Build/Products/Release`.
#
# Prerequisite: run scripts/build-release.command at least once on a machine
# where xcodebuild works, so `.build/Build/Products/Release/*.o` exists.
set -e

REPO="${FILO_REPO:-${0:A:h:h}}"
OUT="${FILO_OUT:-/tmp/Filo-new}"
P="$REPO/.build/Build/Products/Release"

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
cd "$REPO"

if [ ! -d "$P" ]; then
  echo "缺少 $P，请先在能跑 xcodebuild 的环境执行 scripts/build-release.command" >&2
  exit 1
fi

SDK=$(xcrun --show-sdk-path --sdk macosx)

# zsh does not word-split unquoted variables, so the file list is expanded with
# ${(f)}.
FILES=(${(f)"$(find Filo -name '*.swift' | sort)"})

xcrun swiftc -O -whole-module-optimization \
  -num-threads 8 -module-name Filo \
  -swift-version 6 -default-isolation=MainActor \
  -enable-upcoming-feature InferIsolatedConformances \
  -enable-upcoming-feature NonisolatedNonsendingByDefault \
  -sdk "$SDK" -target arm64-apple-macos26.0 \
  -plugin-path "$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins" \
  -plugin-path "$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins" \
  -I "$P" -F "$P" "${FILES[@]}" \
  "$P"/{Defaults,Fuse,KeyboardShortcuts,LaunchAtLogin,Logging,Sauce,Settings,SwiftHEXColors}.o \
  -Xlinker -rpath -Xlinker @executable_path/../Frameworks \
  -o "$OUT"

echo "built $OUT"
