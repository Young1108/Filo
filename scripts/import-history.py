#!/usr/bin/env python3
"""只读导入同结构的历史库。目标必须全新，已有记录时禁止覆盖或合并。"""
import argparse
import os
import plistlib
import sqlite3
import subprocess
import tempfile
from contextlib import closing
from pathlib import Path

BUNDLE = "com.young1108.Filo"
PREFERENCES = {
    "historySize", "sortBy", "pinOrder", "pinTo", "pasteByDefault", "removeFormattingByDefault",
    "enabledPasteboardTypes", "ignoreAllAppsExceptListed", "ignoredApps", "ignoredPasteboardTypes",
    "ignoreRegexp", "searchMode", "highlightMatch", "showSpecialSymbols", "showApplicationIconsInStack",
    "showHexColorSwatch", "clearOnQuit", "ignoreEvents",
}


def migrate(source, library, prefs=None):
    target = library / "Application Support/Filo/Storage.sqlite"
    settings = library / "Preferences" / (BUNDLE + ".plist")
    if any(target.parent.glob(target.name + "*")) or (prefs and settings.exists()):
        raise FileExistsError("Filo 已有数据或偏好，请保留现有文件，不支持覆盖导入。")
    values = {}
    if prefs:
        with prefs.open("rb") as f:
            values = {k: v for k, v in plistlib.load(f).items()
                      if k in PREFERENCES or k.startswith("KeyboardShortcuts_")}
    target.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=target.parent) as work:
        snapshot = Path(work) / target.name
        with closing(sqlite3.connect(source.resolve().as_uri() + "?mode=ro", uri=True)) as old, \
                closing(sqlite3.connect(snapshot)) as new:
            old.backup(new)
            if new.execute("PRAGMA quick_check").fetchone() != ("ok",):
                raise ValueError("源数据库未通过 SQLite 完整性校验")
            for table in ["Z_METADATA", "ZHISTORYITEM", "ZHISTORYITEMCONTENT"]:
                new.execute("SELECT 1 FROM " + table + " LIMIT 1")
            rows = new.execute("SELECT count(*) FROM ZHISTORYITEM").fetchone()[0]
            count = new.execute("SELECT count(*) FROM ZHISTORYITEM WHERE ZPIN IS NULL").fetchone()[0]
            new.execute("PRAGMA journal_mode=DELETE")
        # 避免首次启动按默认的 200 条上限裁掉迁入的历史。
        if count > values.get("historySize", 200):
            values["historySize"] = count
        if values:
            settings.parent.mkdir(parents=True, exist_ok=True)
            config = Path(work) / "preferences.plist"
            config.write_bytes(plistlib.dumps(values))
            os.link(config, settings)
        try:
            os.link(snapshot, target)
        except OSError:
            if values:
                settings.unlink()
            raise
    return rows


if __name__ == "__main__":
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("source", type=Path, help="旧版 Storage.sqlite 路径")
    args.add_argument("--preferences", type=Path, help="旧版的偏好 plist，可选")
    options = args.parse_args()
    if subprocess.run(["pgrep", "-x", "Filo"], stdout=subprocess.DEVNULL).returncode == 0:
        args.error("请退出 Filo 后再执行")
    library = Path.home() / "Library/Containers" / BUNDLE / "Data/Library"
    os.umask(0o077)
    try:
        total = migrate(options.source, library, options.preferences)
    except (OSError, ValueError, sqlite3.Error, plistlib.InvalidFileException) as error:
        args.error(str(error))
    print(f"已迁入 {total} 条记录，原库保持不变。")
