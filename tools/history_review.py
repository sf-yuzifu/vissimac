"""Read-only, local Git history checks. Never push or alter refs."""
from pathlib import Path
import subprocess as sp

ROOT = Path(__file__).resolve().parents[1]
BLOCKED = {'11d0f968cb06126978539382df1583c5a03e759e',
           'a56cdfbe072ada9bff21bb99c22089f886c4339a',
           'e1a3f8d8090adc4997e8de4c7bf8da19aa994e2a',
           '6923d9eb87bc08d1fbc69a7e9c00b320ec746680'}


def review(root=ROOT):
    def git(*args):
        return sp.check_output(['git','--no-replace-objects',*args],cwd=root)
    if git('rev-parse','--is-shallow-repository').strip() != b'false':
        raise ValueError('Full history required')
    commits = git('rev-list','--all','HEAD').splitlines()
    found = set()
    trees = set()
    for commit in commits:
        tree = git('rev-parse',commit.decode()+'^{tree}').strip()
        if tree in trees:
            continue
        trees.add(tree)
        for entry in git('ls-tree','-rz',tree.decode()).split(b'\0'):
            if not entry:
                continue
            header,name = entry.split(b'\t',1)
            oid = header.split()[-1].decode()
            path = name.decode(errors='replace').casefold()
            if (oid in BLOCKED or path.startswith(('localization/','private/','build/'))
                    or path.endswith(('.wibucmrau','.wibucmrac','.inpx','.bundle','.dmg','.exe','.reg'))
                    or path == 'packaging/appicon.jpg'):
                found.add((oid,path))
    return len(commits),sorted(found)


if __name__ == '__main__':
    count, hits = review()
    print(f'{count} commits; {len(hits)} flagged path/object pairs')
    for oid,path in hits:
        print(oid,repr(path))
    if hits:
        raise SystemExit('History requires review. No refs changed.')
