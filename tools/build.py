"""Rebuild the native front end locally. Never export an activated prefix."""
import argparse
import hashlib
import plistlib
import shutil
import subprocess as sp
import tempfile
import tarfile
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
                CFBundleName=NAME[:-4], CFBundleDisplayName=NAME[:-4], CFBundlePackageType='APPL',
                CFBundleIconFile='Vissim.icns', LSMinimumSystemVersion='14.0',
                NSHighResolutionCapable=True)
    icons = contents.parent.parent / 'Vissim.iconset'
    icons.mkdir()
    square = icons.parent / 'square.png'
    run('swift',ROOT/'packaging/AppIcon.swift',square)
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


def bundle_metal(payload, core):
    archive = ROOT/'private/dxmt-v0.81.tar.gz'
    if not archive.exists():
        with tempfile.TemporaryDirectory(dir=archive.parent) as tmp:
            download = Path(tmp)/archive.name
            run('curl','--proto','=https','--proto-redir','=https','-fsSL','--retry','2',
                'https://github.com/3Shain/dxmt/releases/download/v0.81/'+archive.name,'-o',download)
            verify_dxmt(download)
            download.replace(archive)
    verify_dxmt(archive)
    overlay = payload/'metal'
    unix, pe = overlay/'x86_64-unix', overlay/'x86_64-windows'
    unix.mkdir(parents=True)
    pe.mkdir()
    with tarfile.open(archive,'r:gz') as package:
        for dest in [unix/'winemetal.so',pe/'dxgi.dll',pe/'winemetal.dll',pe/'d3d11.dll',pe/'d3d10core.dll']:
            member = package.getmember('v0.81/'+dest.relative_to(overlay).as_posix())
            if not member.isfile():
                raise ValueError(member.name)
            with package.extractfile(member) as data, dest.open('xb') as output:
                shutil.copyfileobj(data,output)
    shutil.copyfile(pe/'d3d11.dll',pe/'dxmt11.dll')
    shutil.copyfile(core/'d3d11.dll',overlay/'d3d11.dll')
    driver = core/'dlls/winemac.drv'
    shutil.copyfile(driver/'x86_64-windows/winemac.drv',pe/'winemac.drv')
    shutil.copyfile(driver/'winemac.so',unix/'winemac.so')
    shutil.copyfile(ROOT/'licenses/DXMT.txt',overlay/'DXMT.txt')
    for lib in ('winemac.so','winemetal.so'):
        run('codesign','--force','--sign','-',unix/lib)


def verify_dxmt(archive):
    if digest(archive) != '476e59eccd974c3dc74510ea8a9d8d923684414ff1a67c3c76d919cc05eccbe3':
        raise SystemExit('DXMT 0.81 checksum mismatch')


def bundle_core(resources, enhanced=False):
    if __package__:
        from .oss_notices import install
    else:
        from oss_notices import install
    install(resources)
    shutil.copyfile(ROOT/'scripts/portable.sh',resources/'portable.sh')
    core = ROOT/'private/build-x64'
    payload = resources/'engine'
    bundle_metal(payload,core)
    files = ['loader/wine', 'loader/wine.inf', 'server/wineserver', 'dlls/ntdll/ntdll.so']
    files += ['dlls/win32u/win32u.so']
    files += [f'dlls/{m}/x86_64-windows/{m}.dll' for m in ['ntdll','apisetschema','user32','gdiplus','win32u']]
    files += [str(f.relative_to(core)) for f in (core/'nls').glob('*.nls')]
    if 'nls/l_intl.nls' not in files:
        raise SystemExit('Build the Wine core first')
    for name in files:
        dest = payload/'build-x64'/name
        dest.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy(core/name,dest)
    shutil.copy(ROOT/'private/innoextract',payload/'innoextract')
    inputs = ['tools/prepare_lab.py','compatibility/winforms/LiteStart.cs','compatibility/winforms/ChineseFonts.cs']
    if enhanced:
        inputs += ['localization/localize.py','localization/zh_terms.py','localization/zh-sp16.txt','localization/zh-ui.txt']
    for name in inputs:
        dest = resources/name
        dest.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(ROOT/name,dest)
    for path in ['innoextract','build-x64/loader/wine','build-x64/server/wineserver','build-x64/dlls/ntdll/ntdll.so','build-x64/dlls/win32u/win32u.so']:
        run('codesign','--force','--sign','-',payload/path)
    # LaunchServices can take the initial Dock title from the executable basename.
    # Leave loader/wine intact for the Wine build-tree discovery and helper processes.
    loader = payload/'build-x64/loader/wine'
    shutil.copy(loader,loader.with_name(NAME[:-4]))


def register_network(info):
    kind = 'local.vissim2025.student.network'
    info['UTImportedTypeDeclarations'] = [dict(UTTypeIdentifier=kind,
        UTTypeDescription='PTV Vissim Network', UTTypeConformsTo=['public.xml'],
        UTTypeTagSpecification={'public.filename-extension':['inpx']})]
    info['CFBundleDocumentTypes'] = [dict(CFBundleTypeName='PTV Vissim Network',
        CFBundleTypeRole='Editor', LSHandlerRank='Alternate', LSItemContentTypes=[kind],
        CFBundleTypeExtensions=['inpx'])]


def build(source, output, integrated=False, enhanced=False):
    if enhanced and not integrated:
        raise ValueError('Local translations require --integrated')
    if output.exists():
        raise SystemExit(f'Output already exists: {output}')
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temp:
        app = Path(temp) / NAME
        contents = app / 'Contents'
        resources = contents / 'Resources'
        (contents / 'MacOS').mkdir(parents=True)
        info = legacy(source, contents) if source else independent(contents)
        if integrated:
            info['LSMinimumSystemVersion'] = '15.0'
            register_network(info)
            info['VissimLocalTranslations'] = enhanced
            bundle_core(resources, enhanced)
        info.update(CFBundleExecutable='VissimLauncher', CFBundleShortVersionString='0.4.0', CFBundleVersion='13')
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
        if integrated:
            run('python3','-B',ROOT/'tools/audit_app.py',app)
        app.rename(output)
    print(output)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument('--source', type=Path, help='Explicit private 0.3.2 Metal wrapper')
    group.add_argument('--integrated', action='store_true', help='Include locally built Wine core and extractor')
    parser.add_argument('--local-translations', action='store_true', help='Private integrated test only')
    args = parser.parse_args()
    build(args.source.resolve(strict=True) if args.source else None, ROOT / 'build' / NAME, args.integrated, args.local_translations)
