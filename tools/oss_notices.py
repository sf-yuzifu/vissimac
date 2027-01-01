"""Exact notice set shared by the packager and copied-image tests."""
from hashlib import sha256
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parents[1]


def notices():
    return {name: digest for digest, name in (line.split() for line in
            (ROOT/'licenses/SHA256SUMS.txt').read_text().splitlines())}


def check(folder):
    expected = notices()
    if folder.is_symlink() or {p.name for p in folder.iterdir()} != set(expected) | {'SHA256SUMS.txt'}:
        raise ValueError('Unexpected or missing license files')
    for name, digest in expected.items():
        path = folder/name
        if path.is_symlink() or not path.is_file() or sha256(path.read_bytes()).hexdigest() != digest:
            raise ValueError('License mismatch: ' + name)
    index = folder/'SHA256SUMS.txt'
    if index.is_symlink() or index.read_bytes() != (ROOT/'licenses'/index.name).read_bytes():
        raise ValueError('Modified notice inventory')


def install(resources):
    check(ROOT/'licenses')
    shutil.copytree(ROOT/'licenses', resources/'Notices')
    check(resources/'Notices')
