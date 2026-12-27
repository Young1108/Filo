"""不访问用户目录，在临时文件夹中验证迁移。"""
import plistlib
import runpy
import sqlite3
import tempfile
import unittest
from pathlib import Path

module = runpy.run_path(str(Path(__file__).with_name("import-history.py")))
migrate = module["migrate"]


class ImportTests(unittest.TestCase):
    def test_snapshot(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            source = root / "old.sqlite"
            prefs = root / "prefs.plist"
            prefs.write_bytes(plistlib.dumps({"ignoredApps": ["com.example"], "unrelated": "ignored"}))
            db = sqlite3.connect(source)
            self.addCleanup(db.close)
            db.executescript("""
                PRAGMA journal_mode=WAL;
                CREATE TABLE Z_METADATA (Z_VERSION INTEGER);
                CREATE TABLE ZHISTORYITEM (ZPIN TEXT);
                CREATE TABLE ZHISTORYITEMCONTENT (ZVALUE BLOB);
                INSERT INTO ZHISTORYITEM VALUES ('q');
                INSERT INTO ZHISTORYITEMCONTENT VALUES (X'FF00');
            """)
            db.executemany("INSERT INTO ZHISTORYITEM VALUES (?)", [(None,)] * 201)
            db.commit()
            library = root / "new"
            self.assertEqual(migrate(source, library, prefs), 202)
            settings = next((library / "Preferences").glob("*.plist"))
            self.assertEqual(plistlib.loads(settings.read_bytes()), {"ignoredApps": ["com.example"], "historySize": 201})
            with self.assertRaises(FileExistsError):
                migrate(source, library, prefs)
            self.assertEqual(db.execute("SELECT COUNT(*) FROM ZHISTORYITEM").fetchone(), (202,))
            db.close()
            copied = sqlite3.connect(library / "Application Support/Filo/Storage.sqlite")
            self.assertEqual(copied.execute("SELECT ZVALUE FROM ZHISTORYITEMCONTENT").fetchone(), (b"\xff\x00",))
            copied.close()

    def test_unknown_database(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            source = root / "blank.sqlite"
            source.touch()
            with self.assertRaises(sqlite3.Error):
                migrate(source, root)
            self.assertFalse((root / "Application Support/Filo/Storage.sqlite").exists())


if __name__ == "__main__":
    unittest.main()
