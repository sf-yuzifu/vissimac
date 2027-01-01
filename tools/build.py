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


def independent(contents):
    resources = contents / 'Resources'
    resources.mkdir()
    info = dict(CFBundleIdentifier='local.vissim2025.student.community',
                CFBundleName=NAME[:-4], CFBundlePackageType='APPL',
                CFBundleIconFile='Vissim.icns', LSMinimumSystemVersion='14.0',
                NSHighResolutionCapable=True)
    icons = contents.parent.parent / 'Vissim.iconset'
    icons.mkdir()
    square = icons.parent / 'square.png'
    run('sips', '-s', 'format', 'png', '-c', '756', '756', ROOT / 'packaging/Interchange.jpg', '--out', square)
    for size in (16, 32, 128, 256, 512):
        for scale, suffix in ((1, ''), (2, '@2x')):
            run('sips', '-Z', str(size * scale), square, '--out', icons / f'icon_{size}x{size}{suffix}.png')
    run('iconutil', '-c', 'icns', icons, '-o', resources / 'Vissim.icns')
    shutil.copyfile(ROOT / 'LICENSE', resources / 'LICENSE')
    return info


def legacy(source, contents):
    run('codesign', '--verify', '--deep', '--strict', source)
    donor = source / 'Contents'
    info = plistlib.loads((donor / 'Info.plist').read_bytes())
    if (info['CFBundleIdentifier'], info['CFBundleShortVersionString']) != ('local.vissim2025.student.mac', '0.3.2'):
        raise SystemExit('Expected an authorized local copy of the 0.3.2 Mac wrapper')
    for name in ['Helpers', 'Resources']:
        run('ditto', donor / name, contents / name)
    if any(p.is_symlink() for p in contents.rglob('*')):
        raise SystemExit('Unexpected symlink in local build inputs')
    resources = contents / 'Resources'
    if digest(resources / 'runtime.tar.gz') != RUNTIME:
        raise SystemExit('Runtime integrity check failed')
    (resources / 'runtime.sha256').write_text(RUNTIME + '\n')
    return info


def build(source, output):
    if output.exists():
        raise SystemExit(f'Output already exists: {output}')
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        app = Path(temp) / NAME
        contents = app / 'Contents'
        resources = contents / 'Resources'
        (contents / 'MacOS').mkdir(parents=True)
        info = legacy(source, contents) if source else independent(contents)
        info.update(CFBundleExecutable='VissimLauncher', CFBundleShortVersionString='0.4.0', CFBundleVersion='6')
        (contents / 'Info.plist').write_bytes(plistlib.dumps(info))
        for name in ['native', 'codemeter', 'fetch16'] + (['install', 'run-wine'] if source else ['first-run', 'dotnet48']):
            script = ROOT / 'scripts' / (name + '.sh')
            run('/bin/bash', '-n', script)
            shutil.copyfile(script, resources / script.name)
        programs = [('Launcher', 'MacOS/VissimLauncher'), ('Apply', 'Helpers/Apply')] if source else [('Community', 'MacOS/VissimLauncher')]
        for name, target in programs:
            run('swiftc', '-O', '-target', 'arm64-apple-macos14', ROOT / 'launcher' / (name + '.swift'), '-o', contents / target)
        run('codesign', '--force', '--sign', '-', app)
        run('codesign', '--verify', '--deep', '--strict', app)
        app.rename(output)
    print(output)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, help='Explicit private 0.3.2 Metal wrapper')
    args = parser.parse_args()
    build(args.source.resolve(strict=True) if args.source else None, ROOT / 'build' / NAME)
