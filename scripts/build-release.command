#!/bin/zsh
set -euo pipefail
cd "${FILO_REPO:-${0:A:h:h}}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
mkdir -p .build
touch .build/.metadata_never_index
log="${FILO_BUILD_LOG:-$PWD/.build/filo-release.log}"
if ! xcodebuild -project Filo.xcodeproj -scheme Filo -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath .build \
  -disableAutomaticPackageResolution -skipPackageUpdates \
  CLANG_ENABLE_CODE_COVERAGE=NO ENABLE_CODE_COVERAGE=NO \
  DEPLOYMENT_POSTPROCESSING=YES STRIP_INSTALLED_PRODUCT=YES STRIP_STYLE=non-global \
  CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM="" ONLY_ACTIVE_ARCH=YES build > "$log" 2>&1; then
  tail -50 "$log" >&2
  exit 1
fi
app="$PWD/.build/Build/Products/Release/Filo.app"
codesign --verify --deep --strict "$app"
if LC_ALL=C grep -aq '__llvm_prf' "$app/Contents/MacOS/Filo"; then
  echo "Release 包含 LLVM 覆盖率计数器，请检查构建设置。" >&2
  exit 1
fi
if LC_ALL=C grep -aFq "$PWD/" "$app/Contents/MacOS/Filo"; then
  echo "Release 含本机构建路径，请检查调试符号剥离设置。" >&2
  exit 1
fi
echo "构建完成 $app"
