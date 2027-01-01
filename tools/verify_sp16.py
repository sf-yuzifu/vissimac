"""Local integration test. No Wine, license import, or installed wrapper required."""
import hashlib
from pathlib import Path
import subprocess as sp
import tempfile

root = Path(__file__).resolve().parents[1]
private = root / 'private'
setup = private / 'Setup_VISSIM_2025.00-16_x64.exe'


def verify(path, expected):
    sha = hashlib.sha256()
    with path.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            sha.update(chunk)
    if sha.hexdigest() != expected:
        raise SystemExit(f'Unexpected SHA-256: {path.name}')


verify(setup, 'f6db6d560ebb3b9f63421ace205de392eade1ff1050f6f19477c2c7ca41c6d68')
with tempfile.TemporaryDirectory(dir=private, prefix='SP16 验证 ') as tmp:
    folder = 'code$GetAppDir$'
    sp.run([private/'innoextract', '-s', '-I', folder, '-d', tmp, setup], check=True)
    app = Path(tmp) / folder
    verify(app/'Exe/Vissim250.exe', '987d6b51260a3dc8d6191b3087db0770b351dcc659119231f63bcd72466703a8')
    verify(app/'Exe/VissimStudent.WibuCmRaU', '99d7025ba0eb3ea511d44ac1cf8fcdd8d90bd07a69c01419b69c824a9a0a3075')
    localize = root / 'localization/localize.py'
    if localize.is_file():
        out = Path(tmp) / 'zh'
        sp.run(['python3', '-B', localize, app, out], check=True)
        for name, expected in {
            'KeyPlus.txt': '3a6df4ce0afa420f1b4d7ec727e25ad9e75a20841c958b1dd9567fe3955f03df',
            'lfzaban2.dll': '5970c3abb4e3373168b7cdfe31033ec9c2f3e03afc8571826f3ed0a34d60d066',
            'lfzaban3.dll': 'b2745709178d210c673d7689089f6e0606b5e5fd1ebed3274e568f1b768d839d',
            'vissig_literals.txt': '4a74d7ac1942792a1cb2a618a0945f86643d70f84959228041550a954325fb81',
        }.items():
            verify(out/name, expected)
        print('SP16 setup, executable, Student attachment and four optional local Chinese resources verified.')
    else:
        print('SP16 setup, executable and Student attachment verified (optional local translations absent).')
