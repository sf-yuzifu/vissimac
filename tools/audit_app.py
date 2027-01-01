"""Maintainer-only dependency and deployment checks for an integrated app."""
from pathlib import Path
import plistlib
import re
import subprocess as sp
import sys


def check_commands(name, commands, ceiling, libraries):
    versions = re.findall(r'^\s+minos ([\d.]+)', commands, re.M)
    if not versions or any(tuple(map(int, v.split('.')[:2])) > ceiling for v in versions):
        raise ValueError(f'{name}: unsupported deployment target {versions}')
    for block in commands.split('Load command ')[1:]:
        match = re.search(r'^\s+cmd (LC_\w+)', block, re.M)
        if not match or match[1] == 'LC_ID_DYLIB':
            continue
        field = re.search(r'^\s+(?:name|path) (.+?) \(offset ', block, re.M)
        if not field:
            continue
        path = field[1]
        if path.startswith(('/usr/lib/', '/System/Library/')):
            continue
        if match[1] == 'LC_RPATH' and path.startswith(('@loader_path/', '@executable_path/')):
            continue
        if path.startswith('@rpath/') and path[7:] in libraries:
            continue
        raise ValueError(f'{name}: unexpected {match[1]} {path}')
    return versions[0]


def audit(app):
    contents = app/'Contents'
    engine = contents/'Resources/engine'
    info = plistlib.loads((contents/'Info.plist').read_bytes())
    if info['LSMinimumSystemVersion'] != '15.0' or not engine.is_dir():
        raise ValueError('Expected the integrated macOS 15 build')
    loader = engine/'build-x64/loader/wine'
    named = loader.with_name('VissiMac')
    if named.read_bytes() != loader.read_bytes() or info.get('CFBundleDisplayName') != named.name:
        raise ValueError('Incorrect Dock name or unexpected loader')
    plist_hex = sp.check_output(['otool','-X','-s','__TEXT','__info_plist',named],text=True)
    plist_bytes = bytes.fromhex(''.join(line.split(None,1)[1] for line in plist_hex.splitlines() if '\t' in line or ' ' in line))
    if plistlib.loads(plist_bytes).get('CFBundleName') != named.name:
        raise ValueError('Unexpected embedded loader CFBundleName')
    native = [contents/'MacOS/VissimLauncher', engine/'innoextract',named,
              engine/'build-x64/loader/wine', engine/'build-x64/server/wineserver',
              engine/'build-x64/dlls/ntdll/ntdll.so', engine/'build-x64/dlls/win32u/win32u.so',
              engine/'metal/x86_64-unix/winemac.so',engine/'metal/x86_64-unix/winemetal.so']
    for path in contents.rglob('*'):
        if path.is_symlink():
            raise ValueError('Unexpected symlink: '+path.name)
        if not path.is_file():
            continue
        data = path.read_bytes()
        if data[:4] in (b'\xcf\xfa\xed\xfe',b'\xca\xfe\xba\xbe') and path not in native:
            raise ValueError('Unreviewed native binary: '+path.name)
        # The pinned DXMT library contains upstream LLVM assertion paths.
        if path != native[-1] and (b'/Users/' in data or '/Users/'.encode('utf-16le') in data):
            raise ValueError('Local home path in '+path.name)
    for i, path in enumerate(native):
        arch = 'arm64' if i < 2 else 'x86_64'
        sp.run(['lipo',path,'-verify_arch',arch],check=True)
        commands = sp.check_output(['otool','-l',path],text=True)
        version = check_commands(path.name,commands,(15,0),{p.name for p in native if p.suffix=='.so'})
        print(f'{path.name}: {arch}, minimum macOS {version}')


if __name__ == '__main__':
    audit(Path(sys.argv[1]))
