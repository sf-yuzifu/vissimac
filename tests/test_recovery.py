import hashlib
import re
import subprocess as sp
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class Recovery(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = Path(tmp.name)/'恢复 验证'
        self.home.mkdir()

    def shell(self, commands, expected=0):
        result = sp.run(['/bin/bash','-euo','pipefail','-c', '''
            source "$1"
            base="$HOME"
            portable_paths
            export WINEPREFIX="$base/prefix"
            setup=fixture.exe
        '''+commands, 'test', ROOT/'scripts/portable.sh'],env={'HOME':str(self.home)},
                        text=True,capture_output=True,timeout=15)
        self.assertEqual(result.returncode,expected,result.stderr)

    def test_interrupted_repair_and_repeated_rollback(self):
        self.shell('''
            mkdir "$WINEPREFIX" "$tools" "$cache"
            touch "$base/.ready" "$WINEPREFIX/old" "$tools/old" "$cache/keep"
            begin_repair
            mkdir "$WINEPREFIX" "$tools"
            touch "$WINEPREFIX/new" "$base/.runtime"
        ''')
        self.shell('''
            rollback
            rollback
            [[ -f $WINEPREFIX/old && -f $tools/old && -f $base/.ready && -f $cache/keep && ! -e $base/.runtime ]]
            mkdir "$base/.restore"
            mv "$WINEPREFIX" "$base/.restore/"
            rollback
            [[ -f $WINEPREFIX/old && -f $tools/old ]]
        ''')

    def test_cleanup_only_known_packages(self):
        self.shell('''
            mkdir -p "$cache/chunks"
            touch "$cache/2013-x64.exe" "$cache/$setup" "$cache/project.inpx" "$cache/chunks/0000.part"
            if clean_downloads; then exit 1; fi
            touch "$base/.ready"
            clean_downloads
            [[ ! -e $cache/2013-x64.exe && ! -e $cache/$setup && -f $cache/project.inpx && -f $cache/chunks/0000.part ]]
            mv "$cache" "$base/keep"
            ln -s "$base/keep" "$cache"
            clean_downloads
        ''',22)

    def test_local_import_preserves_good_copy(self):
        self.shell('''
            mkdir "$cache"
            echo official > "$base/local file"
            expected=$(shasum -a 256 < "$base/local file" | awk '{print $1}')
            import_setup "$base/local file"
            echo bad > "$base/local file"
            import_setup "$base/local file"
        ''',21)
        self.assertEqual((self.home/'download/fixture.exe').read_text(),'official\n')

    def test_pause_during_transfer(self):
        self.shell('''
            mkdir "$cache"
            VISSIM_PAUSE="$base/pause"
            curl() { touch "$VISSIM_PAUSE"; exec sleep 10; }
            verified_download fixture bad https://example.invalid
        ''',29)
        self.assertFalse(list((self.home/'download').iterdir()))

    def test_retry_missing_part_and_ignore_unrelated_files(self):
        chunks = self.home/'chunks'
        chunks.mkdir()
        (chunks/'0000.part').write_bytes(b'1234')
        (chunks/'9999.part').write_bytes(b'unrelated')
        text=(ROOT/'scripts/fetch16.sh').read_text()
        for key,value in dict(name='fixture',size=6,chunk=4,sha=hashlib.sha256(b'123456').hexdigest()).items():
            text=re.sub('^'+key+'=.*$',key+'='+str(value),text,flags=re.M)
        text=text.replace('for delay in 0 3 10','for delay in 0').replace('paused() {','''
curl() {
    test "$f" = 0001 || exit 1
    if [[ ! -f attempt ]]; then touch attempt; return 1; fi
    echo 'Content-Range: bytes 4-5/6' > "$f.headers"
    printf 56 > "$f.tmp"
}
paused() {''')
        script=self.home/'snapshot'
        script.write_text(text)
        pause=self.home/'stop'
        pause.touch()
        for code in (29,0):
            p=sp.run(['/bin/bash',script,self.home],env={'VISSIM_PAUSE':str(pause)},capture_output=True,timeout=15)
            self.assertEqual(p.returncode,code,p.stderr)
            pause.unlink(missing_ok=True)
        self.assertEqual((self.home/'fixture').read_bytes(),b'123456')
        self.assertEqual((chunks/'9999.part').read_bytes(),b'unrelated')

    def test_assistant_compiles(self):
        sp.run(['swiftc','-typecheck',ROOT/'launcher/Community.swift'],check=True)
