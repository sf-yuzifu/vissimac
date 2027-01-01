"""Exercise the actual DMG copy and non-mutating first-launch preflight."""
import argparse
import os
from pathlib import Path
import plistlib
import subprocess as sp
import tempfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--expect-missing', action='store_true', help='Require missing CodeMeter (40)')
args = parser.parse_args()
build = Path(__file__).resolve().parents[1] / 'build'
name = 'PTV Vissim 2025'
with tempfile.TemporaryDirectory(dir=build) as d:
    home = Path(d)
    target = home / '安装 测试' / (name + '.app')
    target.parent.mkdir()
    info = plistlib.loads(sp.check_output(['hdiutil', 'attach', '-readonly', '-nobrowse',
                                          '-noautoopen', '-plist', build / (name + '.dmg')]))
    volume = next(x['mount-point'] for x in info['system-entities'] if 'mount-point' in x)
    try:
        sp.run(['ditto', Path(volume) / target.name, target], check=True)
    finally:
        sp.run(['hdiutil', 'detach', volume], check=True)
    sp.run(['codesign', '--verify', '--strict', '--deep', target], check=True)
    contents = target / 'Contents'
    if plistlib.loads((contents / 'Info.plist').read_bytes())['CFBundleIdentifier'] != 'local.vissim2025.student.community':
        raise SystemExit('Expected the standalone build')
    expected = {'native.sh', 'first-run.sh', 'dotnet48.sh', 'codemeter.sh', 'fetch16.sh', 'LICENSE', 'Vissim.icns'}
    res = contents/'Resources'
    if (res/'engine').is_dir():
        expected.update(('engine','tools','compatibility','portable.sh','Notices'))
        if plistlib.loads((contents/'Info.plist').read_bytes()).get('VissimLocalTranslations') is True:
            expected.add('localization')
        from oss_notices import check
        check(res/'Notices')
        if (res/'LICENSE').read_bytes() != (build.parent/'LICENSE').read_bytes():
            raise SystemExit('LGPL text mismatch')
        from audit_app import audit
        audit(target)
        metal = res/'engine/metal'
        for name in ('DXMT.txt','d3d11.dll','x86_64-unix/winemac.so','x86_64-unix/winemetal.so',
                     'x86_64-windows/dxgi.dll','x86_64-windows/dxmt11.dll','x86_64-windows/winemetal.dll',
                     'x86_64-windows/winemac.drv','x86_64-windows/d3d10core.dll'):
            if not (metal/name).stat().st_size:
                raise SystemExit('Empty Metal component: '+name)
        for lib in (metal/'x86_64-unix').glob('*.so'):
            sp.run(['codesign','--verify','--strict',lib],check=True)
        for item in res.rglob('*'):
            if item.is_symlink() or item.suffix.lower() in ('.exe','.inpx','.wibucmrau','.reg','.log'):
                raise SystemExit(f'Unexpected payload: {item.name}')
        for item in ('innoextract','build-x64/server/wineserver','build-x64/loader/wine'):
            sp.run([res/'engine'/item,'--version'],check=True,timeout=15)
    if {p.name for p in (contents / 'Resources').iterdir()} != expected:
        raise SystemExit('Unexpected resources')
    result = sp.run([contents / 'MacOS/VissimLauncher', '--preflight'], cwd=home,
                    env=dict(os.environ, HOME=str(home)), timeout=45)
    if result.returncode != (40 if args.expect_missing else 0) or (home / 'Library').exists():
        raise SystemExit(f'Unexpected preflight or HOME writes: {result.returncode}')
    print(f'Copied app preflight: {result.returncode}, no user runtime created')
