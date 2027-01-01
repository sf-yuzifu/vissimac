import hashlib
import io
import re
import tarfile
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from tools import oss_audit as audit, oss_sources as sources, oss_notices as notices


class DistributionTests(unittest.TestCase):
    def test_original_language_files_untouched(self):
        from tools import prepare_lab as lab
        with tempfile.TemporaryDirectory() as d, patch.object(lab,'root',Path(d)), \
                patch.object(lab.sp,'run') as run:
            src = Path(d)/'app'
            (src/'Exe').mkdir(parents=True)
            original = src/'Exe/sample.txt'
            original.write_bytes(b'original')
            lab.apply_local_translations(src,Path(d))
            run.assert_not_called()
            self.assertEqual(original.read_bytes(),b'original')

    def test_notices_fail_closed(self):
        with tempfile.TemporaryDirectory() as d:
            folder = Path(d)/'Notices'
            notices.install(folder.parent)
            self.assertIn('Wine-Authors.txt', notices.notices())
            self.assertIn('LLVM.txt', notices.notices())
            file = folder/'NOTICE.txt'
            file.write_text('changed')
            with self.assertRaises(ValueError):
                notices.check(folder)
            file.unlink()
            with self.assertRaises(ValueError):
                notices.check(folder)

    def test_corrupt_source_never_used(self):
        with tempfile.TemporaryDirectory() as d, patch.object(sources.sp,'run') as run:
            root = Path(d)
            (root/'wine11.tar.gz').write_bytes(b'wrong')
            with self.assertRaises(ValueError):
                sources.acquire(root,sources.SOURCES['Wine'],True)
            run.assert_not_called()

    def test_candidate_scope_and_determinism(self):
        def export():
            buf = io.BytesIO()
            with tarfile.open(fileobj=buf,mode='w') as archive:
                sources.project(archive,sources.review_files())
                for member in archive:
                    self.assertTrue(member.isfile())
                    self.assertEqual(member.mtime,0)
                    self.assertNotRegex(member.name,r'(^|/)(private|localization|build|\.git)/|\.(dll|exe|app|inpx|reg|log|wibucmrau)$')
            return buf.getvalue()
        self.assertEqual(export(),export())
        script = (sources.ROOT/'scripts/build-wine-core.sh').read_text()
        self.assertEqual(re.search(r'for part in (.*); do',script)[1].split(),list(sources.PATCHES))
        for key,(_,_,_,_,digest) in sources.SOURCES.items():
            self.assertRegex(digest,r'^[a-f0-9]{64}$')
            if key in ('Wine','Boost','innoextract'):
                self.assertIn(digest,script+(sources.ROOT/'scripts/build-extractor.sh').read_text())

    def test_unexpected_files_and_links(self):
        for name in ['course.inpx','vendor.dll','account.log','activation.wibucmrau','.hidden']:
            with self.assertRaises(ValueError):
                audit.exact(['LICENSE',name],['LICENSE'])
        with tempfile.TemporaryDirectory() as d:
            (Path(d)/'redirect').symlink_to('missing')
            with self.assertRaises(ValueError):
                audit.tree(Path(d))

    def test_sbom_boundaries(self):
        self.assertEqual(len(audit.downloads()),13)
        for _,digest,url in audit.downloads():
            self.assertRegex(digest,r'^[0-9a-f]{64}$')
            self.assertTrue(url.startswith('https://'))
            self.assertNotIn('$',url)
        doc = audit.sbom('a'*64,dict(CFBundleVersion='12',CFBundleShortVersionString='0.4.0'),
                         {audit.APP+'/Contents/Info.plist':('b'*64,'c'*40)})
        self.assertEqual(doc['spdxVersion'],'SPDX-2.3')
        app = next(p for p in doc['packages'] if p['SPDXID']=='SPDXRef-App')
        self.assertEqual(app['packageVerificationCode']['packageVerificationCodeValue'],
                         hashlib.sha1(b'c'*40).hexdigest())
        refs = {p['SPDXID'] for p in doc['packages']+doc['files']+[doc]}
        for r in doc['relationships']:
            self.assertIn(r['spdxElementId'],refs)
            self.assertIn(r['relatedSpdxElement'],refs)
            if r['relationshipType']=='CONTAINS':
                self.assertNotIn('External-',r['relatedSpdxElement'])

    def test_publication_stays_blocked(self):
        with tempfile.TemporaryDirectory() as d, patch.object(audit,'ROOT',Path(d)), \
                patch.object(audit,'inspect_image',return_value=('a'*64,{},{})), \
                patch.object(audit,'sbom',return_value={'packages':[]}), \
                patch('sys.argv',['oss_audit.py','--public']):
            with self.assertRaisesRegex(SystemExit,'PUBLIC RELEASE BLOCKED'):
                audit.main()
