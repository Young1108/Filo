#!/bin/zsh
# Package the current HEAD and create a *draft* GitHub release.
#
# Usage:
#   scripts/release-github.sh v1.0.0
#
# The release is deliberately a draft. Review the assets and notes on GitHub,
# then publish it manually. Nothing is tagged or uploaded until this script is
# explicitly run.
set -euo pipefail

REPO="${FILO_REPO:-${0:A:h:h}}"
cd "$REPO"
REMOTE="${FILO_REMOTE:-origin}"
REPO_SLUG=$(gh repo view "$(git remote get-url "$REMOTE")" --json nameWithOwner --jq .nameWithOwner)
[[ "$REPO_SLUG" == "Young1108/Filo" ]] || { echo "请确认远端指向 Young1108/Filo" >&2; exit 1; }
TAG="${1:-}"

if [[ -z "$TAG" ]]; then
  echo "用法: scripts/release-github.sh v1.0.0" >&2
  exit 1
fi

if [[ "$TAG" != v* ]]; then
  echo "发布标签必须以 v 开头，例如 v1.0.0" >&2
  exit 1
fi

if [[ -n "$(git status --porcelain)" ]]; then
  echo "工作树不干净，请先提交或收纳改动。" >&2
  git status --short
  exit 1
fi

if git rev-parse -q --verify "refs/tags/$TAG" >/dev/null; then
  echo "本地已存在标签 $TAG" >&2
  exit 1
fi

LOCAL_HEAD=$(git rev-parse HEAD)
REMOTE_HEAD=$(git ls-remote --heads "$REMOTE" refs/heads/main | awk '{print $1}')
if [[ "$LOCAL_HEAD" != "$REMOTE_HEAD" ]]; then
  echo "HEAD 尚未推送到 $REMOTE/main，请先推送提交再发布。" >&2
  echo "local:  $LOCAL_HEAD" >&2
  echo "remote: ${REMOTE_HEAD:-missing}" >&2
  exit 1
fi

if ! gh auth status >/dev/null 2>&1; then
  echo "gh 未登录，先运行 gh auth login" >&2
  exit 1
fi

RELEASE_VERSION="${TAG#v}"
export FILO_RELEASE_VERSION="$RELEASE_VERSION"
"$REPO/scripts/build-release.command"
"$REPO/scripts/package-dmg.sh"

setopt local_options null_glob
DMGS=("$REPO"/dist/Filo-"$RELEASE_VERSION"-*.dmg)
if [[ ${#DMGS[@]} -ne 1 ]]; then
  echo "无法唯一定位刚生成的 DMG，请检查 dist/ 目录。" >&2
  exit 1
fi
DMG="${DMGS[1]}"

gh release create "$TAG" "$DMG" "${DMG}.sha256" \
  --repo "$REPO_SLUG" \
  --target "$LOCAL_HEAD" \
  --title "Filo ${RELEASE_VERSION}" \
  --generate-notes \
  --draft

echo "已创建草稿 Release: $TAG"
echo "检查并发布: https://github.com/${REPO_SLUG}/releases"
