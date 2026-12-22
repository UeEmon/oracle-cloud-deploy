"""Write a .tar.gz of one Docker volume to stdout. SQLite files are copied with the backup API, so a
database that is being written is still saved consistently. Top-level folders named after the volume are left out. Run by bin/backup.sh with the volume at /src."""
from pathlib import Path
import sqlite3
import sys
import tarfile
import tempfile

SQLITE_SUFFIXES = {'.sqlite3', '.sqlite', '.db'}
SKIP_SUFFIXES = ('-wal', '-shm', '-journal')

src, left_out = Path(sys.argv[1]), set(sys.argv[2:])
with tempfile.TemporaryDirectory() as tmp, tarfile.open(fileobj=sys.stdout.buffer, mode='w|gz') as tar:
    for path in sorted(src.rglob('*')):
        name = str(path.relative_to(src))
        if path.is_dir() or path.name.endswith(SKIP_SUFFIXES) or path.relative_to(src).parts[0] in left_out:
            continue
        if path.suffix in SQLITE_SUFFIXES:
            copy = Path(tmp) / 'copy'
            with sqlite3.connect(path, timeout=30) as source, sqlite3.connect(copy) as target:
                source.backup(target)
            tar.add(copy, arcname=name)
            copy.unlink()
        else:
            tar.add(path, arcname=name)
