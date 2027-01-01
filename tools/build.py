"""Rebuild the native front end locally. Never export an activated prefix."""
import argparse
import hashlib
import plistlib
import shutil
import subprocess as sp
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
NAME = 'PTV Vissim 2025.app'
RUNTIME = '2444edef83bc5c1ab76d8ec72229931f46e7e1b88830ef94ae49f9351b1c29e0'


def run(*cmd):
    sp.run(cmd, check=True)


def digest(file):
    sha = hashlib.sha256()
    with file.open('rb') as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b''):
            sha.update(chunk)
    return sha.hexdigest()


def build(source, output):
    if output.exists():
        raise SystemExit(f'Output already exists: {output}')
    run('codesign', '--verify', '--deep', '--strict', source)
    donor = source / 'Contents'
    info = plistlib.loads((donor / 'Info.plist').read_bytes())
    if (info['CFBundleIdentifier'], info['CFBundleShortVersionString']) != ('local.vissim2025.student.mac', '0.3.2'):
        raise SystemExit('Expected an authorized local copy of the 0.3.2 Mac wrapper')
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        app = Path(temp) / NAME
        contents = app / 'Contents'
        resources = contents / 'Resources'
        (contents / 'MacOS').mkdir(parents=True)
        for name in ['Helpers', 'Resources']:
            run('ditto', donor / name, contents / name)
        if any(p.is_symlink() for p in contents.rglob('*')):
            raise SystemExit('Unexpected symlink in local build inputs')
        if digest(resources / 'runtime.tar.gz') != RUNTIME:
            raise SystemExit('Runtime integrity check failed')
        (resources / 'runtime.sha256').write_text(RUNTIME + '\n')
        info.update(CFBundleExecutable='VissimLauncher', CFBundleShortVersionString='0.4.0', CFBundleVersion='6')
        (contents / 'Info.plist').write_bytes(plistlib.dumps(info))
        for name in ['native', 'install', 'run-wine', 'codemeter', 'fetch16']:
            script = ROOT / 'scripts' / (name + '.sh')
            run('/bin/bash', '-n', script)
            shutil.copyfile(script, resources / script.name)
        for name, target in [('Launcher', 'MacOS/VissimLauncher'), ('Apply', 'Helpers/Apply')]:
            run('swiftc', '-O', '-target', 'arm64-apple-macos14', ROOT / 'launcher' / (name + '.swift'), '-o', contents / target)
        run('codesign', '--force', '--sign', '-', app)
        run('codesign', '--verify', '--deep', '--strict', app)
        app.rename(output)
    print(output)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, default=Path('/Applications') / NAME)
    args = parser.parse_args()
    build(args.source.resolve(strict=True), ROOT / 'build' / NAME)
