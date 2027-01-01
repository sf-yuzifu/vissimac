"""Prepare an isolated, authorized SP16 test prefix; no system service installation or activation."""
import hashlib
import os
from pathlib import Path
import shutil
import subprocess as sp
import tempfile
import sys
import filecmp

root = Path(__file__).resolve().parents[1]
bundled = (root/'engine').is_dir()
private = root/('engine' if bundled else 'private')
lab = Path(os.environ['WINEPREFIX']).parent if bundled else private/'direct48'
cache = lab/'download' if bundled else private
prefix = lab/'prefix'
drive = prefix/'drive_c'
wine = private/'build-x64/loader/wine'
env = dict(os.environ, HOME=str(lab), WINEPREFIX=str(prefix), WINEDEBUG='-all',
           WINEDLLPATH=os.environ['VISSIM_WINE_LIB'] if bundled else '/Applications/Wine Stable.app/Contents/Resources/wine/lib/wine',
           WINEDLLOVERRIDES='winemenubuilder.exe=d;mscoree=n,b', MVK_CONFIG_LOG_LEVEL='0',
           LC_ALL='en_US.UTF-8', LANG='en_US.UTF-8', VISSIM_HAN_FONT='PingFang SC')
for key in ('WINE','WINESERVER','WINELOADER'):
    env.pop(key,None)
env.setdefault('VISSIM_FIT_NETWORK','1')
retina = env.get('VISSIM_SCREEN_SCALE') == '2'
env['VISSIM_FREETYPE'] = str(Path(env['WINEDLLPATH']).parent/'libfreetype.6.dylib')
env.setdefault('VISSIM_CJK_WEIGHT','regular' if retina else 'medium')
env.setdefault('VISSIM_HIDE_MNEMONICS','1')


def is_zh():
    forced = os.environ.get('VISSIMAC_LANG', '').strip().lower()
    if forced:
        return forced.startswith('zh')
    try:
        import plistlib
        prefs = Path.home() / 'Library/Preferences/.GlobalPreferences.plist'
        if prefs.is_file():
            langs = plistlib.loads(prefs.read_bytes()).get('AppleLanguages') or []
            if langs:
                return str(langs[0]).lower().startswith('zh')
    except Exception:
        pass
    lc = (os.environ.get('LC_ALL') or os.environ.get('LC_MESSAGES') or os.environ.get('LANG') or '').lower()
    return lc.startswith('zh')


def tr_msg(zh, en):
    return zh if is_zh() else en


env.setdefault('VISSIMAC_LANG', 'zh_CN' if is_zh() else 'en_US')


def check(path, sha):
    digest = hashlib.sha256()
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1048576), b''):
            digest.update(block)
    if digest.hexdigest() != sha:
        raise SystemExit(f'Wrong file: {path.name}')


def apply_local_translations(src, stage):
    if not (root/'localization').is_dir():
        return
    sp.run([sys.executable,'-E','-s','-B',root/'localization/localize.py',src,stage/'zh'],check=True)
    for f in (stage/'zh').iterdir():
        shutil.copyfile(f,src/'Exe'/f.name)


def prepare():
    if not (drive/'windows/Microsoft.NET/Framework64/v4.0.30319/clr.dll').is_file():
        raise SystemExit('Install .NET 4.8 in private/direct48/prefix first')
    if prefix.is_symlink() or drive.resolve() != drive:
        raise SystemExit('Unexpected prefix link')
    setup = cache/'Setup_VISSIM_2025.00-16_x64.exe'
    check(setup, 'f6db6d560ebb3b9f63421ace205de392eade1ff1050f6f19477c2c7ca41c6d68')
    bootstrap = cache/'dotNetFx40_Full_x86_x64.exe'
    check(bootstrap, '65e064258f2e418816b304f646ff9e87af101e4c9552ab064bb74d281c38659f')
    app = drive/'Program Files/Vissim2025'
    with tempfile.TemporaryDirectory(dir=lab) as tmp:
        stage = Path(tmp)
        if not app.exists():
            folder = 'code$GetAppDir$'
            sp.run([private/'innoextract','-s','-I',folder,'-d',stage,setup],check=True)
            src = stage/folder
            apply_local_translations(src, stage)
            for name, old, new, sha in [
                ('defaults.layx',b'zoom2D="nan(ind)"',b'zoom2D="1"','f0499c172aadd33cc528056d7efbceb301c12f6f1d5b68d433549a2c4312533b'),
                ('defaults.inpx',b'<managedLanes writeFile="false"/>',b'','1f3cb090ebd66e351a222394fce5e17b94cee003160b94951b5b9d9f03b5f9d4')]:
                path = src/'Exe'/name
                data = path.read_bytes()
                path.write_bytes(data.replace(old,new) if new else b''.join(line for line in data.splitlines(True) if old not in line))
                check(path,sha)
            (src/'Exe/uniinstallation.bin').touch()
            src.rename(app)
        def extract(*args):
            sp.run([os.environ['VISSIM_7ZIP'] if bundled else '7z','e','-y',*args],cwd=stage,stdout=sp.DEVNULL,check=True)
        sp.run([private/'innoextract','-s','-I','tmp/Installers/WIBU/CodeMeterRuntime64_910.exe','-d',stage,setup],check=True)
        client = stage/'tmp/Installers/WIBU/CodeMeterRuntime64_910.exe'
        check(client,'6361058b5399018db54fdb5cc15d993f2bc2cdd0f1e366fe1252fd93e236ce7d')
        extract('-tPE',client,'.rsrc/RES_CAB/*.CAB')
        extract('SETUP_1.CAB','System32/WibuCm64.dll')
        extract(bootstrap,'netfx_Core.mzz')
        extract('netfx_Core.mzz','_003_mscoree_dll_*')
        for name, dest, sha in [
            ('WibuCm64.dll','system32/WibuCm64.dll','5dbe1550e1fa30fd749aa1939415ab55262d38dab2f8f0cfa2052afdfbb3303c'),
            ('_003_mscoree_dll_amd64','system32/mscoree.dll','93077039e6606decda91ea85e785227e0aeecf01356f257c35fce1446b0a0c91'),
            ('_003_mscoree_dll_x86','syswow64/mscoree.dll','24d1919b63ed444f5c6629626c239ec78a5bb7a3f29b154feea03a6fb8f26148')]:
            check(stage/name,sha)
            (stage/name).replace(drive/'windows'/dest)
    sync_inf()
    sp.run([wine,'cmd','/c','ver'],env=env,check=True,timeout=180)
    sp.run([private/'build-x64/server/wineserver','-w'],env=env,check=True,timeout=120)
    configure(app)


def sync_inf():
    source_inf = Path(env['WINEDLLPATH']).parents[1]/'share/wine/wine.inf'
    packaged_inf = wine.parent/'wine.inf'
    stamp = prefix/'.update-timestamp'
    # The build tree and installed Wine may ship identical INF data with different mtimes.
    if not stamp.is_file() or stamp.is_symlink() or not source_inf.exists():
        return
    prior = stamp.read_text().strip()
    current = str(int(packaged_inf.stat().st_mtime))
    if prior == current or not prior.isdecimal():
        return
    # Earlier integrated builds copied the same pinned INF with a new mtime.
    known_build = (bundled and (lab/'.ready').is_file() and
                   hashlib.sha256(packaged_inf.read_bytes()).hexdigest() ==
                   'dc9ae536e0eba7e60bd164204b03fcbe0030d3bd9770afe7ad173ae3164f0b9b')
    if (known_build or prior == str(int(source_inf.stat().st_mtime))) and filecmp.cmp(source_inf,packaged_inf,shallow=False):
        stamp.write_bytes(f'{current}\r\n'.encode())


def configure(app):
    exe = app/'Exe'
    check(exe/'Vissim250.exe','987d6b51260a3dc8d6191b3087db0770b351dcc659119231f63bcd72466703a8')
    cfg = exe/'VISSIM250.exe.config'
    original = cfg.read_bytes()
    if b'appDomainManagerAssembly' not in original:
        check(cfg,'4598562ad0b56b3733b1a9693f22f43dc1943ce7f37ab7876b90bb7663cd8d1c')
    update_ui(exe)
    if b'appDomainManagerAssembly' not in original:
        cfg.write_bytes(original.replace(b'<runtime>',b'<runtime>\r\n    <appDomainManagerAssembly value="LiteStart, Version=0.0.0.0, Culture=neutral, PublicKeyToken=null"/>\r\n    <appDomainManagerType value="LiteStart"/>',1))
    lang_code = 'CHI' if is_zh() else 'ENG'
    for name,value in [('GraphicDriverName','OpenGL 3.0'),('Language1Code',lang_code)]:
        sp.run([wine,'reg','add',r'HKCU\Software\PTV AG\VISION\VISSIM\250\Properties','/v',name,'/d',value,'/f'],env=env,check=True)


def update_ui(exe):
    source = root/'compatibility/winforms/LiteStart.cs'
    installed = exe/'LiteStart.dll'
    stamp = lab/'.ui-version'
    fonts = source.with_name('ChineseFonts.cs')
    revision = hashlib.sha256(source.read_bytes()+fonts.read_bytes()).hexdigest()
    dpi, mode = ('192','y') if retina else ('120','n')
    display = lab/'.display-dpi'
    refresh = not (installed.is_file() and stamp.is_file() and stamp.read_text() == revision)
    if not refresh and display.is_file() and display.read_text() == dpi:
        return
    print('PHASE:' + tr_msg('正在配置苹方字体和显示缩放…', 'Configuring PingFang fonts and display scaling…'), flush=True)
    if refresh:
        install_fonts(source, fonts, installed)
    for key,name,value,kind in [(r'HKCU\Control Panel\Desktop','LogPixels',dpi,'REG_DWORD'),
                                (r'HKCU\Software\Wine\Mac Driver','RetinaMode',mode,'REG_SZ')]:
        sp.run([wine,'reg','add',key,'/v',name,'/t',kind,'/d',value,'/f'],env=env,check=True,timeout=45)
    # CLR background optimization keeps Wine's cached font and DPI settings alive.
    # Ask just those services to stop; do not terminate other applications.
    for arch in ('32','64'):
        sp.run([wine,'sc','stop','clr_optimization_v4.0.30319_'+arch],env=env,timeout=20)
    sp.run([private/'build-x64/server/wineserver','-w'],env=env,check=True,timeout=120)
    stamp.write_text(revision)
    display.write_text(dpi)
    print('PHASE:' + tr_msg('正在启动 PTV Vissim 学生版…', 'Launching PTV Vissim Student…'), flush=True)


def install_fonts(source, fonts, installed):
    with tempfile.TemporaryDirectory(dir=drive) as tmp:
        stage = Path(tmp)
        for module in ('user32','gdiplus','win32u'):
            dll = module+'.dll'
            shutil.copyfile(private/'build-x64/dlls'/module/'x86_64-windows'/dll,stage/dll)
            (stage/dll).replace(drive/'windows/system32'/dll)
        shutil.copyfile(source,stage/'LiteStart.cs')
        sp.run([wine,r'C:\windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe','/nologo',
                '/target:library','/optimize+','/out:LiteStart.dll','LiteStart.cs'],
               env=env,cwd=stage,check=True,timeout=120)
        shutil.copyfile(fonts,stage/'ChineseFonts.cs')
        sp.run([wine,r'C:\windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe','/nologo',
                '/platform:x64','ChineseFonts.cs'],env=env,cwd=stage,check=True,timeout=120)
        sp.run([wine,'ChineseFonts.exe'],env=env,cwd=stage,check=True,timeout=60)
        (stage/'LiteStart.dll').replace(installed)


def enable_metal(exe):
    overlay = private/'metal'
    pe = overlay/'x86_64-windows'
    system = drive/'windows/system32'
    # Wine resolves builtin modules from the first matching WINEDLLPATH.
    # Keep the downloaded Wine tree and its original DXGI untouched.
    with tempfile.TemporaryDirectory(dir=drive) as temp:
        for src, target in [(overlay/'d3d11.dll',exe/'d3d11.dll'),
                            (pe/'dxmt11.dll',system/'dxmt11.dll'),
                            (pe/'winemetal.dll',system/'winemetal.dll')]:
            if target.is_file() and filecmp.cmp(src,target,shallow=False):
                continue
            staged = Path(temp)/target.name
            shutil.copyfile(src,staged)
            staged.replace(target)
    env['WINEDLLPATH'] = str(overlay)+os.pathsep+env['WINEDLLPATH']
    env['WINEDLLOVERRIDES'] += ';d3d11=n;dxmt11,dxgi,winemetal,d3d10core=b'
    env.update(VISSIM_CLIP_SURFACES='1',VISSIM_APP_NAME='VissiMac',
               VISSIM_DOCK_ICON=str(root/'VissiMac.icns'))
    sp.run([wine,'reg','add',r'HKCU\Software\PTV AG\VISION\VISSIM\250\Properties',
            '/v','GraphicDriverName','/d','DirectX 11','/f'],env=env,check=True,timeout=45)


def network_argument(path, devices):
    network = Path(path).resolve(strict=True)
    if not network.is_file() or network.suffix.lower() != '.inpx':
        raise ValueError('Expected a regular INPX file')
    for letter in ('h','z'):
        mapping = devices/(letter+':')
        if not mapping.is_symlink():
            continue
        target = mapping.resolve(strict=True)
        if letter == 'z' and target != Path('/'):
            continue
        try:
            relative = network.relative_to(target)
        except ValueError:
            continue
        if any(c in str(relative) for c in '\\:*?"<>|\r\n') or any(p.endswith((' ','.')) for p in relative.parts):
            raise ValueError('Unsupported Windows file name')
        return letter.upper()+':\\'+'\\'.join(relative.parts)
    raise ValueError('No matching Wine drive')


def configure_commands():
    key = r'HKCU\Software\Wine\AppDefaults\Vissim250.exe\Mac Driver'
    for name in ('LeftCommandIsCtrl','RightCommandIsCtrl','LeftOptionIsAlt'):
        sp.run([wine,'reg','add',key,'/v',name,'/d','y','/f'],env=env,check=True,timeout=45)


def finish_session():
    # Keep the installation lock while the private CLR workers wind down.
    # Never force-stop a server: a separate program may still own a window.
    for arch in ('32','64'):
        try:
            sp.run([wine,'sc','stop','clr_optimization_v4.0.30319_'+arch],env=env,timeout=12)
        except (OSError,sp.TimeoutExpired):
            print('CLR stop unavailable: '+arch, file=sys.stderr)
    try:
        sp.run([private/'build-x64/server/wineserver','-w'],env=env,check=True,timeout=30)
        print('Private Wine session closed', flush=True)
    except (OSError,sp.SubprocessError):
        print('Private session may still be busy; no processes killed', file=sys.stderr)


if __name__ == '__main__':
    if sys.argv[1:] == ['--launch']:
        exe = drive/'Program Files/Vissim2025/Exe'
        check(exe/'Vissim250.exe','987d6b51260a3dc8d6191b3087db0770b351dcc659119231f63bcd72466703a8')
        sp.run(['bash',root/('native.sh' if bundled else 'scripts/native.sh'),exe,'community-check'],check=True)
        if bundled:
            sync_inf()
            update_ui(exe)
            enable_metal(exe)
            configure_commands()
        args = [wine,'Vissim250.exe']
        editor_env = env
        if bundled:
            args[0] = wine.with_name('VissiMac')
            # Keep this process name through ntdll's normal loader re-exec.
            editor_env = dict(env, WINELOADERNOEXEC='1')
        if bundled and os.environ.get('VISSIM_OPEN_NETWORK'):
            try:
                args.append(network_argument(os.environ['VISSIM_OPEN_NETWORK'],prefix/'dosdevices'))
            except (ValueError,OSError):
                sys.exit(33)
        try:
            sp.run(args,cwd=exe,env=editor_env,check=True)
        finally:
            if bundled:
                finish_session()
    elif len(sys.argv)==1:
        prepare()
    else:
        raise SystemExit('Usage: prepare_lab.py [--launch]')
