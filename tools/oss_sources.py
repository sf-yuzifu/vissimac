"""Build a private, deterministic source review archive from pinned inputs."""
import argparse
import hashlib
import io
import json
import re
from pathlib import Path
import subprocess as sp
import tarfile
import tempfile

if __package__:
    from .oss_notices import ROOT, check, notices
else:
    from oss_notices import ROOT, check, notices

CODE = 'https://codeload.github.com/'
# ID: version, declared license, local cache key, upstream URL, SHA-256
SOURCES = {
    'Wine': ('11.0', 'LGPL-2.1-or-later', 'wine11.tar.gz',
             CODE+'wine-mirror/wine/tar.gz/refs/tags/wine-11.0',
             'f09e8153aa46a581d2b56a5b1363b04832070b9409d9244a68cf482b243ff14a'),
    'innoextract': ('e8960a05eef5ea218bf05a1e23adc3f688c3d5b5', 'Zlib', 'inno.tar.gz',
                    CODE+'LordAro/innoextract/tar.gz/e8960a05eef5ea218bf05a1e23adc3f688c3d5b5',
                    '7d3a3b59a3aa086bd5aad0b3a2f46992ebb976efcb7ac8192eafbff915dd3b1c'),
    'Boost': ('1.93.0', 'BSL-1.0', 'boost-1.93.0.tar.xz',
              'https://github.com/boostorg/boost/releases/download/boost-1.93.0/boost-1.93.0-b2-nodocs.tar.xz',
              '1baff5ff15cf3a36b09711761b2487bab4ad8a32b752419e60ea0c99ee04320f'),
    'DXMT': ('0.81', 'LGPL-2.1-or-later', 'oss-cache/dxmt.tar.gz',
             CODE+'3Shain/dxmt/tar.gz/ca4f7fb1865e8b5bf4e09026ed1763898b2e6709',
             'aaf410518546b9aad31655c62b80a341988d6d9a57ce3f6d5d9644a7e798b17e'),
    'LLVM': ('15.0.7', 'Apache-2.0 WITH LLVM-exception', 'oss-cache/llvm.tar.gz',
             CODE+'llvm/llvm-project/tar.gz/llvmorg-15.0.7',
             '42a0088f148edcf6c770dfc780a7273014a9a89b66f357c761b4ca7c8dfa10ba'),
    'DirectX-Headers': ('9df86f2341616ef1888ae59919feaa6d4fad693d', 'LGPL-2.1-or-later',
                        'oss-cache/directx.tar.gz', CODE+'misyltoad/mingw-directx-headers/tar.gz/9df86f2341616ef1888ae59919feaa6d4fad693d',
                        '9c1b8bbfd2d6c758fac4d93c2808a46bc1eee429fe656b4f21b29e02615aa8aa'),
    'NVAPI-Headers': ('d08488fcc82eef313b0464db37d2955709691e94', 'MIT',
                      'oss-cache/nvapi.tar.gz', CODE+'NVIDIA/nvapi/tar.gz/d08488fcc82eef313b0464db37d2955709691e94',
                      '436936c965f711f743c8606cb7c2621736cecf41e0fd6557555b2f1903b0350f'),
    'DXMT-Wine-SDK': ('v8.16-3shain', 'LGPL-2.1-or-later', 'oss-cache/dxmt-wine.tar.gz',
                      CODE+'3Shain/wine/tar.gz/4dd8a2d6dca39a116d0911f247bbaf1ad5e29471',
                      '3ca8eb27439ad5788ac1ba599d9f68537e126ea3cc9f32f76f916aad95e21d71'),
}
PATCHES = ('ntdll-rosetta-dr-watchpoint', 'user32-setgestureconfig', 'user32-mnemonics',
           'gdiplus-han-font', 'win32u-pingfang', 'private-freetype', 'winemac-surfaces-dock', 'winemac-keys',
           'winemac-menu-brand')
ARCHIVE = ROOT/'private/oss-review/sources.tar'
APP_INPUTS = ('launcher/Community.swift','packaging/AppIcon.swift','packaging/InstallerArt.swift',
              'compatibility/winforms/ChineseFonts.cs','compatibility/winforms/LiteStart.cs',
              'tools/build.py','tools/audit_app.py','tools/dmg.py','tools/prepare_lab.py',
              'tools/oss_audit.py','tools/smoke.py','scripts/native.sh','scripts/first-run.sh',
              'scripts/codemeter.sh','scripts/portable.sh','scripts/fetch16.sh','scripts/dotnet48.sh')


def sha(path):
    h = hashlib.sha256()
    with path.open('rb') as fp:
        for block in iter(lambda: fp.read(1 << 20), b''):
            h.update(block)
    return h.hexdigest()


def acquire(cache, entry, fetch):
    _, _, name, url, digest = entry
    target = cache/name
    if target.is_symlink() or target.parent.resolve() != cache.resolve()/Path(name).parent:
        raise ValueError('Unsafe source cache: '+name)
    if fetch and not target.exists():
        target.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=target.parent) as td:
            tmp = Path(td)/'download'
            sp.run(['curl','-q','--proto','=https','--proto-redir','=https','-fsSL','--retry','2',
                    '--max-time','600',url,'-o',tmp],check=True)
            if sha(tmp) != digest:
                raise ValueError('Unexpected upstream archive: '+name)
            tmp.replace(target)
    if not target.is_file() or sha(target) != digest:
        raise ValueError('Missing or corrupt source: '+name)
    return target


def review_files():
    # No recursive checkout export: omit git metadata, installations, artwork,
    # vendor-specific setup, translations, diagnostics and test projects.
    files = ['LICENSE','docs/oss-build.md','scripts/build-wine-core.sh','scripts/build-extractor.sh','scripts/rebuild-dxmt.sh',
             'compatibility/metal/depth.c','compatibility/metal/metal-view.c',
             'tools/oss_sources.py','tools/oss_notices.py','licenses/SHA256SUMS.txt']
    files += ['compatibility/wine/wine-11.0-'+part+'.patch' for part in PATCHES]
    files += ['licenses/'+name for name in notices()]
    return files


def add(tar, name, data, executable=False):
    # Fixed owner, modes, order and timestamps; no user or machine metadata.
    info = tarfile.TarInfo(name)
    info.mode = 0o755 if executable else 0o644
    info.size = len(data)
    tar.addfile(info, io.BytesIO(data))


def project(tar, files):
    for name in sorted(files):
        path = ROOT/name
        if path.resolve() != path or not path.is_file() or not path.is_relative_to(ROOT):
            raise ValueError('Unsafe project input: '+name)
        data = path.read_bytes()
        if b'\0' in data or re.search(rb'/Users/[\w.-]+/',data) or data.startswith((b'MZ', b'PK\x03\x04')):
            raise ValueError('Unexpected project content: '+name)
        add(tar, name, data, name.endswith('.sh'))


def generate(fetch=False, candidate=False, image=None):
    check(ROOT/'licenses')
    if image:
        if candidate or not re.fullmatch('[0-9a-f]{64}',image):
            raise ValueError('Expected a reviewed image SHA-256')
        if __package__:
            from .oss_audit import inspect_image, IMAGE
        else:
            from oss_audit import inspect_image, IMAGE
        if sha(IMAGE) != image:
            raise ValueError('Wrong image')
        digest, app_info, contents = inspect_image()
        if digest != image or app_info.get('VissimLocalTranslations') is not False:
            raise ValueError('Only stock language builds are covered')
    dest = ARCHIVE.with_name('source-candidate.tar') if candidate else ARCHIVE
    if image:
        dest = ARCHIVE.with_name('sources-'+image+'.tar')
    dest.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=dest.parent) as td:
        tmp = Path(td)/dest.name
        with tarfile.open(tmp, 'w', format=tarfile.GNU_FORMAT) as tar:
            project(tar, review_files())
            if not candidate:
                for key, entry in SOURCES.items():
                    src = acquire(ROOT/'private',entry,fetch)
                    print('Verified',key,entry[0],flush=True)
                    if key == 'NVAPI-Headers':
                        with tarfile.open(src) as upstream:
                            for m in upstream:
                                if m.isfile() and m.name.count('/') == 1 and m.name.endswith('.h'):
                                    add(tar,'external/nvapi/'+Path(m.name).name,upstream.extractfile(m).read())
                    else:
                        info = tarfile.TarInfo('private/'+entry[2])
                        info.size = src.stat().st_size
                        with src.open('rb') as fp:
                            tar.addfile(info,fp)
                # Optional packaging references exist only in the full checkout.
                if image:
                    project(tar,APP_INPUTS)
                    add(tar,'packaging/Interchange.jpg',(ROOT/'packaging/Interchange.jpg').read_bytes())
                    record = dict(image=image,build=app_info['CFBundleVersion'],privateReviewOnly=True,
                                  files={n:v[0] for n,v in contents.items()})
                    add(tar,'image.json',json.dumps(record,sort_keys=True,indent=2).encode())
                elif (ROOT/'tools/build.py').exists():
                    project(tar,['tools/build.py','tools/audit_app.py'])
            add(tar,'sources.json',json.dumps(SOURCES,indent=2,sort_keys=True).encode())
        digest = sha(tmp)
        tmp.replace(dest)
        dest.with_suffix('.sha256').write_text(digest+'  '+dest.name+'\n')
        print(dest.name,digest)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument('--fetch',action='store_true')
    group.add_argument('--candidate',action='store_true')
    parser.add_argument('--image',help='Bind private review sources to this default integrated DMG SHA-256')
    generate(**vars(parser.parse_args()))
