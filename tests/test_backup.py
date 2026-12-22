import io
from pathlib import Path
import sqlite3
import subprocess
import sys
import tarfile
import tempfile
import unittest


class BackupTests(unittest.TestCase):
    def test_databases_are_copied_and_named_folders_left_out(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            src = root / 'src'
            for name in ('settings/keys.json', 'documents/1/a.png', 'kept/settings/x.txt'):
                (src / name).parent.mkdir(parents=True, exist_ok=True)
                (src / name).write_text('secret')
            live = sqlite3.connect(src / 'library.sqlite3')
            live.execute('PRAGMA journal_mode=WAL')
            live.execute('CREATE TABLE source(id TEXT)')
            live.execute("INSERT INTO source VALUES ('own-1')")
            live.commit()  # still open, so the row is only in the -wal file
            script = Path(__file__).resolve().parents[1] / 'backup/snapshot.py'
            raw = subprocess.check_output([sys.executable, str(script), str(src), 'settings', 'documents'])
            live.close()
            with tarfile.open(fileobj=io.BytesIO(raw), mode='r:gz') as archive:
                self.assertEqual(sorted(archive.getnames()), ['kept/settings/x.txt', 'library.sqlite3'])
                copy = root / 'copy.sqlite3'
                copy.write_bytes(archive.extractfile('library.sqlite3').read())
            with sqlite3.connect(copy) as db:
                self.assertEqual(db.execute('SELECT id FROM source').fetchall(), [('own-1',)])


if __name__ == '__main__':
    unittest.main()
