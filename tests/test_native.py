from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from tools import build, prepare_lab as lab


class NativeDocuments(unittest.TestCase):
    def test_registration(self):
        info = {}
        build.register_network(info)
        doc, = info['CFBundleDocumentTypes']
        kind, = info['UTImportedTypeDeclarations']
        self.assertEqual(doc['LSItemContentTypes'], [kind['UTTypeIdentifier']])
        self.assertEqual(doc['LSHandlerRank'], 'Alternate')
        self.assertEqual(kind['UTTypeTagSpecification']['public.filename-extension'], ['inpx'])

    def test_documents(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            work = root/'作业'
            work.mkdir()
            (root/'h:').symlink_to(work)
            (root/'z:').symlink_to('/')
            local = work/'路网 A.INPX'
            local.touch()
            self.assertEqual(lab.network_argument(local,root), 'H:\\路网 A.INPX')
            other = root/'作业副本.inpx'
            other.touch()
            link = work/'链接.inpx'
            link.symlink_to(other)
            self.assertEqual(lab.network_argument(link,root),'Z:'+str(other).replace('/','\\'))
            for name in ['坏:名.inpx','坏\\名.inpx','a.layx','a*.inpx','a\n.inpx']:
                path = root/name
                path.touch()
                with self.assertRaises(ValueError):
                    lab.network_argument(path,root)
            (root/'z:').unlink()
            with self.assertRaises(ValueError):
                lab.network_argument(other,root)

    def test_app_scoped_commands(self):
        with patch.object(lab.sp,'run') as run:
            lab.configure_commands()
            self.assertEqual({c.args[0][5] for c in run.call_args_list},
                             {'LeftCommandIsCtrl','RightCommandIsCtrl','LeftOptionIsAlt'})
            for c in run.call_args_list:
                self.assertIn('AppDefaults\\Vissim250.exe\\Mac Driver',c.args[0][3])
