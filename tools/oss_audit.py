"""Inventory the mounted integrated DMG. Never upload or authorize a release."""
import argparse
import datetime
import hashlib
import json
from pathlib import Path
import plistlib
import re
import subprocess as sp
import tarfile
import tempfile
import uuid

if __package__:
    from .oss_notices import ROOT, check, notices
    from .oss_sources import SOURCES, sha
else:
    from oss_notices import ROOT, check, notices
    from oss_sources import SOURCES, sha

APP = 'PTV Vissim 2025.app'
IMAGE = ROOT/'build/PTV Vissim 2025.dmg'
NLS = 'bcf57469549d3862f965683e0de4ecacc2a3b9701bb5b8124a685f835d26c985'
DXMT = '476e59eccd974c3dc74510ea8a9d8d923684414ff1a67c3c76d919cc05eccbe3'
WINE = ['loader/wine', 'loader/PTV Vissim 2025', 'loader/wine.inf', 'server/wineserver',
        'dlls/ntdll/ntdll.so', 'dlls/win32u/win32u.so'] + [
        f'dlls/{m}/x86_64-windows/{m}.dll' for m in ('ntdll','apisetschema','user32','gdiplus','win32u')]
PE = ['d3d10core.dll','dxgi.dll','d3d11.dll','dxmt11.dll','winemetal.dll']
LOCAL = ['localization/'+n for n in ('zh-sp16.txt','zh-ui.txt','zh_terms.py','localize.py')]
SCRIPTS = ['first-run.sh','portable.sh','native.sh','codemeter.sh','dotnet48.sh','fetch16.sh']
HOLDS = ('Uncleared localization and installation changes', 'PTV, Microsoft and Wibu permissions',
         'Branding and artwork review', 'NLS provenance, transitive notices and DXMT rebuild',
         'Corresponding source delivery and replacement test')


def tree(root):
    if root.is_symlink() or not root.is_dir():
        raise ValueError('Invalid root')
    result = {}
    for path in sorted(root.rglob('*')):
        if path.is_symlink() or not (path.is_dir() or path.is_file()):
            raise ValueError('Unexpected link or special file: '+path.name)
        if path.is_file():
            result[path.relative_to(root).as_posix()] = sha(path)
    return result


def exact(actual, expected):
    if set(actual) != set(expected):
        raise ValueError('Unexpected or missing payload: '+str(sorted(set(actual)^set(expected))[:5]))


def inspect_app(app):
    files = tree(app)
    res = app/'Contents/Resources'
    check(res/'Notices')
    sources = {n:ROOT/'scripts'/n for n in SCRIPTS}
    info = plistlib.loads((app/'Contents/Info.plist').read_bytes())
    enhanced = info.get('VissimLocalTranslations') is True
    if (res/'localization').exists() != enhanced:
        raise ValueError('Translation payload differs from build configuration')
    for n in (LOCAL if enhanced else []) + ['tools/prepare_lab.py','compatibility/winforms/LiteStart.cs',
                      'compatibility/winforms/ChineseFonts.cs','LICENSE']:
        sources[n] = ROOT/n
    sources['engine/metal/DXMT.txt'] = ROOT/'licenses/DXMT.txt'
    for n, src in sources.items():
        if sha(res/n) != sha(src):
            raise ValueError('Source mismatch: '+n)
    allowed = set(sources) | {'Vissim.icns','engine/innoextract','engine/metal/d3d11.dll',
        'engine/metal/x86_64-unix/winemetal.so','engine/metal/x86_64-unix/winemac.so',
        'engine/metal/x86_64-windows/winemac.drv','Notices/SHA256SUMS.txt'}
    allowed.update('Notices/'+n for n in notices())
    allowed.update('engine/build-x64/'+n for n in WINE)
    nls = sorted((res/'engine/build-x64/nls').glob('*.nls'))
    fingerprint = ''.join(f.name+':'+sha(f)+'\n' for f in nls)
    if hashlib.sha256(fingerprint.encode()).hexdigest() != NLS:
        raise ValueError('NLS set differs from reviewed Wine 11.0')
    allowed.update('engine/build-x64/nls/'+f.name for f in nls)
    allowed.update('engine/metal/x86_64-windows/'+n for n in PE)
    exact(files, {'Contents/'+n for n in ['Info.plist','MacOS/VissimLauncher','_CodeSignature/CodeResources']} |
          {'Contents/Resources/'+n for n in allowed})
    archive = ROOT/'private/dxmt-v0.81.tar.gz'
    if sha(archive) != DXMT:
        raise ValueError('DXMT reference mismatch')
    with tarfile.open(archive) as tar:
        for n in PE:
            name = 'd3d11.dll' if n == 'dxmt11.dll' else n
            ref = tar.extractfile('v0.81/x86_64-windows/'+name).read()
            if (res/'engine/metal/x86_64-windows'/n).read_bytes() != ref:
                raise ValueError('DXMT binary mismatch: '+n)
        with tempfile.TemporaryDirectory(dir=ROOT/'private') as tmp:
            signed = Path(tmp)/'winemetal.so'
            signed.write_bytes(tar.extractfile('v0.81/x86_64-unix/winemetal.so').read())
            sp.run(['codesign','--force','--sign','-',signed],check=True)
            if sha(signed) != sha(res/'engine/metal/x86_64-unix/winemetal.so'):
                raise ValueError('Re-signed DXMT library mismatch')
    # Compare PE output against the just-built components, not a filename alone.
    core = ROOT/'private/build-x64'
    for n in WINE:
        if n.endswith(('.dll','.inf')) and sha(res/'engine/build-x64'/n) != sha(core/n):
            raise ValueError('Wine output mismatch: '+n)
    for n, src in [('d3d11.dll','d3d11.dll'),('x86_64-windows/winemac.drv','dlls/winemac.drv/x86_64-windows/winemac.drv')]:
        if sha(res/'engine/metal'/n) != sha(core/src):
            raise ValueError('Local module mismatch: '+n)
    return files


def inspect_image():
    digest = sha(IMAGE)
    if IMAGE.with_suffix('.sha256').read_text() != digest+'  '+IMAGE.name+'\n':
        raise ValueError('Image checksum mismatch')
    with tempfile.TemporaryDirectory(dir=ROOT/'private') as mount:
        root = Path(mount)
        sp.run(['hdiutil','attach','-readonly','-nobrowse','-noautoopen','-mountpoint',mount,IMAGE],check=True)
        try:
            exact([f.name for f in root.iterdir()], [APP,'Applications','.DS_Store','.background.tiff','.VolumeIcon.icns'])
            if (root/'Applications').readlink() != Path('/Applications'):
                raise ValueError('Wrong Applications link')
            app = root/APP
            sp.run(['codesign','--verify','--strict','--deep',app],check=True)
            files = inspect_app(app)
            if files != tree(ROOT/'build'/APP):
                raise ValueError('DMG and local App differ')
            info = plistlib.loads((app/'Contents/Info.plist').read_bytes())
            inventory = {APP+'/'+n:h for n,h in files.items()}
            for n in ['.DS_Store','.background.tiff','.VolumeIcon.icns']:
                f = root/n
                if f.is_symlink() or not f.is_file():
                    raise ValueError('Unexpected volume entry: '+n)
                inventory[n] = sha(f)
            if inventory['.VolumeIcon.icns'] != files['Contents/Resources/Vissim.icns']:
                raise ValueError('Volume icon mismatch')
            # SPDX 2.3 mandates SHA-1 for file and package verification codes.
            # Integrity checks above always use SHA-256.
            return digest,info,{n:(h,hashlib.sha1((root/n).read_bytes()).hexdigest())
                                for n,h in inventory.items()}
        finally:
            sp.run(['hdiutil','detach',mount],check=True)


def downloads():
    # Installation inputs are not redistributed components.
    portable = (ROOT/'scripts/portable.sh').read_text().replace('\\\n',' ')
    result = re.findall(r"verified_download (\S+\.tar\.\w+) ([a-f0-9]{64})\s+'(https://[^']+)'",portable)
    result += re.findall(r'^(20\d\d-x\d+) ([a-f0-9]{64}) (https://\S+)',portable,re.M)
    for script, name, marker in [('first-run','dotNetFx40_Full_x86_x64.exe',r'verified_download "\$fx" '),
                                  ('dotnet48','ndp48-x86-x64-allos-enu.exe','sha='),
                                  ('codemeter','CodeMeter-macOS',' = '),
                                  ('fetch16','Setup_VISSIM_2025.00-16_x64.exe','')]:
        text = (ROOT/'scripts'/(script+'.sh')).read_text()
        digest = re.search(marker+r'([a-f0-9]{64})',text)[1]
        url = re.search(r'''https://[^\s'"`]+''',text[text.index('verified_download "$fx"'):] if script=='first-run' else text)[0]
        result.append((name,digest,url.replace('$name',name).replace('$fx',name).replace('$file',name)))
    if len(result) != 13:
        raise ValueError('Review changed installation inputs')
    return result


def sbom(digest, info, files):
    version = info['CFBundleShortVersionString']+'-'+info['CFBundleVersion']
    doc = dict(spdxVersion='SPDX-2.3',dataLicense='CC0-1.0',SPDXID='SPDXRef-DOCUMENT',
               name='Vissim-Mac-private-'+version,documentNamespace='https://github.com/sf-yuzifu/vissim-mac/spdx/'+str(uuid.uuid4()),
               creationInfo=dict(created=datetime.datetime.now(datetime.timezone.utc).strftime('%Y-%m-%dT%H:%M:%SZ'),
                                 creators=['Tool: vissim-mac-oss-audit']),packages=[],relationships=[],files=[])
    def rel(a, kind, b):
        doc['relationships'].append(dict(spdxElementId='SPDXRef-'+a, relationshipType=kind,relatedSpdxElement='SPDXRef-'+b))
    def package(key,name,version,url,license='NOASSERTION',checksum=None,comment=''):
        p = dict(name=name,SPDXID='SPDXRef-'+key,versionInfo=version,downloadLocation=url,filesAnalyzed=False,
                 licenseDeclared=license,licenseConcluded='NOASSERTION',copyrightText='NOASSERTION',comment=comment)
        if checksum:
            p['checksums'] = [dict(algorithm='SHA256',checksumValue=checksum)]
        doc['packages'].append(p)
    package('Image',IMAGE.name,version,'NOASSERTION',checksum=digest,comment='Private DMG. Applications symlink targets /Applications.')
    rel('DOCUMENT','DESCRIBES','Image')
    package('App',APP,version,'NOASSERTION',comment='Mixed content; project code LGPL-2.1-or-later. Publication blocked.')
    rel('Image','CONTAINS','App')
    for key,(ver,lic,_,url,h) in SOURCES.items():
        package(key,key,ver,'NOASSERTION',lic,comment='Source reference (not binary checksum): '+url+' SHA256 '+h)
        if key in ('Wine','innoextract','DXMT'):
            rel('App','CONTAINS',key)
        elif key in ('Boost','LLVM'):
            rel('innoextract' if key=='Boost' else 'DXMT','STATIC_LINK',key)
        else:
            rel(key,'BUILD_DEPENDENCY_OF','DXMT')
    for key,ver,lic,parent in [('Unicode','17.0.0','Unicode-3.0','Wine'),('CLDR','48','Unicode-3.0','Wine'),
                              ('DXBCParser','DXMT-0.81','MIT','DXMT'),('DXVK-utilities','DXMT-0.81','Zlib','DXMT')]:
        package(key,key,ver,'NOASSERTION',lic,comment='Source attribution; exact compiled subset remains under review.')
        rel(parent,'DEPENDS_ON',key)
    labels = {'wine.tar.xz':('Wine Stable','11.0_1'),'python.tar.gz':('CPython standalone','3.12.16+20261215'),
              '7zip.tar.xz':('7-Zip','26.07'),'CodeMeter-macOS':('CodeMeter macOS','NOASSERTION'),
              'dotNetFx40_Full_x86_x64.exe':('.NET Framework','4.0'),
              'ndp48-x86-x64-allos-enu.exe':('.NET Framework','4.8'),
              'Setup_VISSIM_2025.00-16_x64.exe':('PTV Vissim','2025 SP16')}
    for i,(name,h,url) in enumerate(downloads()):
        key = 'External-'+str(i)
        if name in labels:
            label,ver = labels[name]
        else:
            year,arch = name.split('-')
            label,ver = 'Microsoft Visual C++ '+arch,year
        package(key,label,ver,url,checksum=h,comment='External installation input; not bundled. May be cached or already installed.')
        rel(key,'RUNTIME_DEPENDENCY_OF','App')
    groups = {}
    for i,(name,(h,legacy)) in enumerate(sorted(files.items())):
        key = 'File-'+str(i)
        doc['files'].append(dict(fileName='./'+name,SPDXID='SPDXRef-'+key,licenseConcluded='NOASSERTION',
             copyrightText='NOASSERTION',licenseInfoInFiles=['NOASSERTION'],checksums=[
                 dict(algorithm='SHA1',checksumValue=legacy),dict(algorithm='SHA256',checksumValue=h)]))
        owner = 'App' if name.startswith(APP+'/') else 'Image'
        if '/engine/build-x64/' in name or name.endswith(('/winemac.drv','/winemac.so')):
            owner = 'Wine'
        elif name.endswith('/engine/innoextract'):
            owner = 'innoextract'
        elif '/engine/metal/x86_64-' in name:
            owner = 'DXMT'
        rel(owner,'CONTAINS',key)
        groups.setdefault('SPDXRef-'+owner,[]).append(legacy)
    for package_item in doc['packages']:
        hashes = groups.get(package_item['SPDXID'])
        if hashes:
            code = hashlib.sha1(''.join(sorted(hashes)).encode()).hexdigest()
            package_item.update(filesAnalyzed=True,licenseInfoFromFiles=['NOASSERTION'],
                                packageVerificationCode={'packageVerificationCodeValue':code})
    return doc


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--public',action='store_true')
    args = parser.parse_args()
    digest,info,files = inspect_image()
    doc = sbom(digest,info,files)
    out = ROOT/'private/oss-review'
    out.mkdir(parents=True,exist_ok=True)
    (out/'SBOM.spdx.json').write_text(json.dumps(doc,indent=2,ensure_ascii=False)+'\n')
    (out/'status.json').write_text(json.dumps(dict(dmg=digest,public=False,holds=HOLDS),indent=2)+'\n')
    print('Files:',len(files),'packages:',len(doc['packages']),'PRIVATE ONLY')
    if args.public:
        raise SystemExit('PUBLIC RELEASE BLOCKED: '+'; '.join(HOLDS))


if __name__ == '__main__':
    main()
