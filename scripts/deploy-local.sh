#!/bin/zsh
# 仅在手工执行时安装。使用完整产物，避免混用不同版本的资源与可执行文件。
set -euo pipefail
cd "${FILO_REPO:-${0:A:h:h}}"
source_app="$PWD/.build/Build/Products/Release/Filo.app"
dest="${FILO_DEST:-/Applications/Filo.app}"
[[ -x "$source_app/Contents/MacOS/Filo" && "${dest:t}" == Filo.app && ! -L "$dest" ]] || {
  echo "请先构建 Release 并确认目标为 Filo.app" >&2
  exit 1
}
codesign --verify --deep --strict "$source_app"
if pgrep -x Filo >/dev/null; then
  echo "请先退出 Filo，避免丢失正在编辑的内容。" >&2
  exit 1
fi
stage=$(mktemp -d "${dest:h}/.filo.XXXXXX")
trap 'rm -rf "$stage"' EXIT
ditto "$source_app" "$stage/Filo.app"
codesign --verify --deep --strict "$stage/Filo.app"
backup_dir="${FILO_REPO:-$PWD}/.build/Filo-backups"
mkdir -p "$backup_dir"
touch "$backup_dir/.metadata_never_index"
backup_name="Filo.app.backup-$(date +%Y%m%d-%H%M%S)"
backup="$backup_dir/$backup_name"
if [[ -e "$dest" ]]; then
  [[ ! -e "$backup" ]] || exit 1
  mv "$dest" "$backup"
  echo "旧版本备份 $backup"
fi
if ! mv "$stage/Filo.app" "$dest"; then
  [[ -e "$backup" ]] && mv "$backup" "$dest"
  exit 1
fi
echo "已安装 $dest"
