from pathlib import Path
import re
import os
import subprocess as sp
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


class SourceTests(unittest.TestCase):
    def test_deployment_audit(self):
        from tools.audit_app import check_commands
        stub = 'Load command 0\n cmd LC_BUILD_VERSION\n minos 15.0\nLoad command 1\n cmd LC_LOAD_DYLIB\n name @rpath/ntdll.so (offset 24)\n'
        def check(data):
            return check_commands('driver',data,(15,0),{'ntdll.so'})
        self.assertEqual(check(stub),'15.0')
        for data in (stub.replace('15.0','27.3'),stub.replace('ntdll.so','missing.so'),
                     stub.replace('@rpath','/opt/homebrew/lib'),
                     stub+'Load command 2\n cmd LC_RPATH\n path /tmp/build (offset 12)\n'):
            with self.assertRaises(ValueError):
                check(data)

    def test_metal_overlay(self):
        from unittest.mock import patch
        from tools import prepare_lab as lab, build
        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp)
            pe = base/'metal/x86_64-windows'
            system = base/'windows/system32'
            exe = base/'Exe'
            for folder in (pe,system,exe):
                folder.mkdir(parents=True)
            (base/'metal/d3d11.dll').write_bytes(b'proxy')
            (pe/'dxmt11.dll').write_bytes(b'dxmt')
            (pe/'winemetal.dll').write_bytes(b'bridge')
            (system/'dxgi.dll').write_bytes(b'original')
            with self.assertRaises(SystemExit):
                build.verify_dxmt(pe/'dxmt11.dll')
            for _ in range(2):
                env = dict(WINEDLLPATH='wine',WINEDLLOVERRIDES='mscoree=n,b')
                with patch.multiple(lab,private=base,drive=base,env=env), patch.object(lab.sp,'run') as run:
                    lab.enable_metal(exe)
                    self.assertIn('DirectX 11',run.call_args.args[0])
                    self.assertEqual(env['WINEDLLPATH'],str(base/'metal')+os.pathsep+'wine')
                    self.assertIn('mscoree=n,b;d3d11=n',env['WINEDLLOVERRIDES'])
                    self.assertEqual((exe/'d3d11.dll').read_bytes(),b'proxy')
                    self.assertEqual((system/'dxmt11.dll').read_bytes(),b'dxmt')
                    self.assertEqual((system/'dxgi.dll').read_bytes(),b'original')

    def test_ui_upgrade(self):
        from unittest.mock import patch
        from tools import prepare_lab as lab
        with tempfile.TemporaryDirectory() as d:
            base = Path(d)
            exe = base/'Exe'
            exe.mkdir()
            dll = exe/'LiteStart.dll'
            dll.write_bytes(b'previous')
            def compile_or_register(cmd, **kwargs):
                if '/target:library' in cmd:
                    (kwargs['cwd']/'LiteStart.dll').write_bytes(b'updated')
            (base/'windows/system32').mkdir(parents=True)
            for module in ('user32','gdiplus','win32u'):
                folder=base/'build-x64/dlls'/module/'x86_64-windows'
                folder.mkdir(parents=True)
                (folder/(module+'.dll')).write_bytes(b'fixture')
            with patch.multiple(lab,lab=base,drive=base,private=base,retina=False), patch.object(lab.sp,'run') as run:
                run.side_effect = sp.CalledProcessError(1,'csc')
                with self.assertRaises(sp.CalledProcessError):
                    lab.update_ui(exe)
                self.assertEqual(dll.read_bytes(),b'previous')
                self.assertFalse((base/'.ui-version').exists())
                run.side_effect = compile_or_register
                lab.update_ui(exe)
                self.assertEqual(dll.read_bytes(),b'updated')
                self.assertTrue(any('ChineseFonts.exe' in c.args[0] for c in run.call_args_list))
                self.assertEqual((base/'.display-dpi').read_text(),'120')
                run.reset_mock()
                lab.update_ui(exe)
                run.assert_not_called()
                lab.retina=True
                lab.update_ui(exe)
                self.assertEqual((base/'.display-dpi').read_text(),'192')
                self.assertFalse(any('ChineseFonts.exe' in c.args[0] for c in run.call_args_list))

    def test_first_run_cancel_before_system_changes(self):
        # Exercise the packaged branch with an isolated, non-interactive dialog.
        with tempfile.TemporaryDirectory() as d:
            home = Path(d)
            (home/'engine').mkdir()
            (home/'portable.sh').write_text((ROOT/'scripts/portable.sh').read_text())
            (home/'native.sh').write_text('exit "$SERVICE"\n')
            original = (ROOT/'scripts/first-run.sh').read_text()
            stub = '''
uname() { echo arm64; }
install_space() { return 0; }
arch() { return "$ROSETTA"; }
osascript() { echo "$2" > "$HOME/dialog"; echo cancel; }
'''
            script = home/'first-run.sh'
            script.write_text(original.replace('ask() {',stub+'\nask() {').replace('/usr/sbin/softwareupdate','/usr/bin/false'))
            for lang, cases in [
                ('zh_CN', [('1','40','Apple Rosetta'),('0','40','macOS CodeMeter'),
                           ('0','42','签名验证失败'),('0','0','学生版使用资格')]),
                ('en_US', [('1','40','Apple Rosetta'),('0','40','macOS CodeMeter'),
                           ('0','42','signature verification failed'),('0','0','Student edition eligibility')]),
            ]:
                for rosetta, service, prompt in cases:
                    sp.run(['/bin/bash',script],env=dict(HOME=d,ROSETTA=rosetta,SERVICE=service,VISSIMAC_LANG=lang),check=True,timeout=8)
                    self.assertIn(prompt,(home/'dialog').read_text())
                    (home/'dialog').unlink()
                    self.assertFalse(list(home.rglob('prefix')))
                    self.assertFalse(list(home.rglob('download')))

    def test_resume_complete_ranges_and_reject_corruption(self):
        import hashlib
        with tempfile.TemporaryDirectory() as d:
            cache = Path(d)/'下载 测试'
            chunks = cache/'chunks'
            chunks.mkdir(parents=True)
            data = b'0123456789'
            script = (ROOT/'scripts/fetch16.sh').read_text()
            for key, value in dict(name='fixture',chunk=4,size=len(data),sha=hashlib.sha256(data).hexdigest()).items():
                script = re.sub(f'^{key}=.*$',f'{key}={value}',script,flags=re.M)
            script = script.replace('if curl ', 'if false ')
            runner = Path(d)/'fetch16.sh'
            runner.write_text(script)
            for payload in (b'X'+data[1:],data):
                for i in range(3):
                    (chunks/f'{i:04}.part').write_bytes(payload[i*4:i*4+4])
                proc = sp.run(['/bin/bash',runner,cache],capture_output=True,text=True,timeout=10)
                self.assertIn('PROGRESS:10/10',proc.stdout)
                self.assertEqual(proc.returncode,0 if data==payload else 28,proc.stderr)
                self.assertFalse(list(chunks.glob('*.part')))
                self.assertEqual((cache/'fixture').exists(),data==payload)
            self.assertEqual((cache/'fixture').read_bytes(),data)

    def test_preflight_space_and_lock(self):
        with tempfile.TemporaryDirectory() as d:
            script = r'''
                base="$HOME"
                source "$1"
                df() { echo "disk 0 0 $available 0 /"; }
                available=12582911
                rc=0; install_space || rc=$?
                test "$rc" = 26
                available=12582912
                install_space
                exec 9>>"$base/lock"
                /usr/bin/lockf -s -t 0 9
                rc=0; /usr/bin/lockf -ks -t 0 "$base/lock" true || rc=$?
                test "$rc" = 75
                exec 9>&-
                /usr/bin/lockf -ks -t 0 "$base/lock" true
            '''
            sp.run(['/bin/bash','-eu','-c',script,'test',ROOT/'scripts/portable.sh'],env=dict(HOME=d),check=True)

    def test_portable_install(self):
        with tempfile.TemporaryDirectory() as d:
            script = r'''
                source "$1"
                base="$HOME/自动 安装"
                portable_paths
                [[ $PATH == /usr/bin:/bin:/usr/sbin:/sbin && -z ${PYTHONHOME:-} ]]
                [[ -z ${WINEPATH:-}${WINELOADERNOEXEC:-}${PERL5LIB:-}${CDPATH:-} ]]
                [[ $WINE == "$base/"* && $python == "$base/"* && $VISSIM_7ZIP == "$base/"* ]]
                export WINEPREFIX="$base/prefix"
                mkdir -p "$cache" "$WINEPREFIX/drive_c/windows/"{system32,syswow64}
                curl() { printf invalid > "${@: -2:1}"; }
                rc=0
                verified_download file bad https://invalid.example || rc=$?
                [[ $rc == 21 && ! -e "$cache/file" ]]
                for dir in system32 syswow64; do
                    for dll in msvcr100 msvcr120 msvcp120 vcomp120 msvcp140 vcruntime140; do
                        echo test > "$WINEPREFIX/drive_c/windows/$dir/$dll.dll"
                    done
                done
                verified_download() { [[ ${#2} == 64 && $3 == https://download.*microsoft.com/* ]] || exit 1; touch "$cache/$1"; }
                WINE=/usr/bin/true WINESERVER=/usr/bin/true
                portable_vc
            '''
            result = sp.check_output(['/bin/bash','-eu','-c',script,'test',ROOT/'scripts/portable.sh'],
                                     env=dict(HOME=d, LC_ALL='en_US.UTF-8', PYTHONHOME='/invalid', WINEPATH='/invalid',
                                              WINELOADERNOEXEC='1', PERL5LIB='/invalid', CDPATH='/invalid'),text=True)
            self.assertEqual(result.count('PHASE:'),6)

    def test_run_record(self):
        from tools.check_run import verify
        with tempfile.TemporaryDirectory() as d:
            before, saved, record = (Path(d)/n for n in ('before','saved','record'))
            xml = ('<network><links><link no="1" name="{}"/></links>'
                   '<vehicleInputs><vehicleInput no="2"/></vehicleInputs>'
                   '<simulation simPeriod="60"/></network>')
            before.write_text(xml.format('A'))
            saved.write_text(xml.format('B'))
            header = '$VEHICLE:SIMSEC;NO;LANE\\LINK\\NO;POS\n1;2;1;0\n'
            for row in ['59;2;1;12', '60;2;1;0', '60;2;3;12']:
                record.write_text(header+row)
                with self.assertRaises(ValueError):
                    verify(before,saved,record,1,'B')
            record.write_text(header+'60;2;1;12')
            self.assertEqual(verify(before,saved,record,1,'B')['moved'],1)
            with self.assertRaises(ValueError):
                verify(before,before,record,1,'B')

    def test_dotnet_rejects_corrupt_cache_before_wine(self):
        with tempfile.TemporaryDirectory() as d:
            cache = Path(d) / '下载 测试'
            cache.mkdir()
            (cache/'ndp48-x86-x64-allos-enu.exe').write_bytes(b'incomplete')
            prefix = Path(d)/'prefix'
            env = dict(os.environ, WINE='/nonexistent/wine', WINEPREFIX=str(prefix))
            result = sp.run(['/bin/bash', ROOT/'scripts/dotnet48.sh', cache], env=env)
            self.assertEqual(result.returncode, 21)
            self.assertFalse(prefix.exists())

    def test_scripts(self):
        for f in [ROOT/'Start.command', *(ROOT/'scripts').glob('*.sh')]:
            sp.run(['/bin/bash', '-n', f], check=True)
        self.assertTrue((ROOT/'Start.command').stat().st_mode & 0o111)

    def test_swift(self):
        sp.run(['swiftc', '-typecheck', ROOT/'launcher/Launcher.swift'], check=True)

    def test_bilingual_auto_switch(self):
        from unittest.mock import patch
        from tools import prepare_lab as lab
        with patch.dict(os.environ, {'VISSIMAC_LANG': 'zh_CN'}, clear=False):
            self.assertTrue(lab.is_zh())
            self.assertEqual(lab.tr_msg('中文', 'English'), '中文')
        with patch.dict(os.environ, {'VISSIMAC_LANG': 'en_US'}, clear=False):
            self.assertFalse(lab.is_zh())
            self.assertEqual(lab.tr_msg('中文', 'English'), 'English')
        for lang, expected in [('zh_CN', '中文提示'), ('en_US', 'English text')]:
            out = sp.check_output(
                ['/bin/bash', '-eu', '-c', 'source "$1"; tr_msg "中文提示" "English text"', 'test', ROOT/'scripts/portable.sh'],
                env={'PATH': '/usr/bin:/bin:/usr/sbin:/sbin', 'VISSIMAC_LANG': lang}, text=True
            )
            self.assertEqual(out, expected)

    def test_setup_identity(self):
        scripts = ROOT/'scripts'
        sha = re.search(r'^sha=([a-f0-9]{64})$', (scripts/'fetch16.sh').read_text(), re.M)[1]
        for name in ['first-run.sh', 'install.sh']:
            self.assertIn(sha, (scripts/name).read_text())

    def test_reject_wrong_setup_and_existing_target(self):
        with tempfile.TemporaryDirectory() as d:
            tmp = Path(d)
            exe = tmp/'wrong.exe'
            exe.write_bytes(b'not an installer')
            target = tmp/'安装 测试'
            cmd = ['bash', ROOT/'scripts/install.sh', target, exe, tmp/'work']
            self.assertEqual(sp.run(cmd).returncode, 21)
            self.assertFalse(target.exists())
            target.mkdir()
            (target/'keep').touch()
            self.assertEqual(sp.run(cmd).returncode, 22)
            self.assertTrue((target/'keep').exists())

    def test_language_patch(self):
        with tempfile.TemporaryDirectory() as d:
            exe, original, patch = (Path(d)/n for n in ('apply', 'text', 'patch'))
            sp.run(['swiftc', ROOT/'launcher/Apply.swift', '-o', exe], check=True)
            original.write_bytes(b'one\r\ntwo\r\n')
            patch.write_bytes('1\n+中文 %s\r\n'.encode())
            sp.run([exe, original, patch], check=True)
            before = original.read_bytes()
            self.assertEqual(before, 'two\r\n中文 %s\r\n'.encode())
            patch.write_bytes(b'+partial\n999\n')
            self.assertEqual(sp.run([exe, original, patch]).returncode, 65)
            self.assertEqual(original.read_bytes(), before)

    def test_no_private_artifacts_in_history(self):
        objects = sp.check_output(['git', 'rev-list', '--objects', '--all'], cwd=ROOT).splitlines()
        for line in objects:
            oid, _, path = line.partition(b' ')
            if not path or sp.check_output(['git','cat-file','-t',oid], cwd=ROOT).strip() != b'blob':
                continue
            self.assertNotRegex(path.lower(), rb'\.(exe|dll|pkg|dmg|reg|inpx|inp0|layx|db|log|delta|wibucmrau|gz|zip|p12)$')
            data = sp.check_output(['git','cat-file','blob',oid], cwd=ROOT)
            self.assertLess(len(data), 1024*1024)
            if path == b'packaging/Interchange.jpg':
                self.assertTrue(data.startswith(b'\xff\xd8'))
                continue
            self.assertNotIn(b'\0', data)
            self.assertNotRegex(data, rb'/Users/[\w.-]+/|gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{30,}|-----BEGIN [A-Z ]*PRIVATE KEY-----')
