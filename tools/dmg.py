"""Local-only disk image. Never attach the generated image to a public Release."""
from pathlib import Path
import subprocess as sp, tempfile, shutil, plistlib, os
from contextlib import contextmanager
from ds_store import DSStore
from mac_alias import Alias, Bookmark
lab=Path(__file__).resolve().parents[1]/'packaging'
stage=dist=lab.parent/'build'
name='PTV Vissim 2025'
def run(*args):sp.run(args,check=True)
def sha(p):return sp.check_output(['shasum','-a','256',p]).decode().split()[0]
@contextmanager
def mounted(image, readonly=False):
    info=plistlib.loads(sp.check_output(['hdiutil','attach','-plist','-nobrowse','-noautoopen',
                                        '-readonly' if readonly else '-readwrite',image]))
    volume=Path(next(x['mount-point'] for x in info['system-entities'] if 'mount-point' in x))
    try: yield volume
    finally: sp.run(['hdiutil','detach',volume],check=True)

def decorate(v):
    bg=v/'.background.tiff';run('SetFile','-a','C',v)
    with DSStore.open(str(v/'.DS_Store'),'w+') as d:
        d['.']['vSrn']=('long',1);d['.']['icvl']=(b'type','icnv')
        d['.']['bwsp']=dict(WindowBounds='{{150, 120}, {720, 480}}',ShowStatusBar=False,ShowTabView=False,ShowPathbar=False,ShowToolbar=False,ShowSidebar=False,ContainerShowSidebar=False,SidebarWidth=0)
        d['.']['icvp']=dict(viewOptionsVersion=1,backgroundType=2,backgroundImageAlias=Alias.for_file(str(bg)).to_bytes(),backgroundColorRed=1.,backgroundColorGreen=1.,backgroundColorBlue=1.,gridOffsetX=0.,gridOffsetY=0.,gridSpacing=100.,arrangeBy='none',showIconPreview=False,showItemInfo=False,labelOnBottom=True,textSize=13.,iconSize=128.,scrollPositionX=0.,scrollPositionY=0.)
        d['.']['pBBk']=Bookmark.for_file(str(bg));d[name+'.app']['Iloc']=(188,178);d['Applications']['Iloc']=(532,178)
with tempfile.TemporaryDirectory(dir=stage) as td:
    t=Path(td);folder=t/'staging';folder.mkdir()
    app=folder/(name+'.app')
    run('codesign','--verify','--deep','--strict',stage/app.name)
    run('ditto',stage/app.name,app)
    (folder/'Applications').symlink_to('/Applications')
    run('swift',lab/'InstallerArt.swift',lab/'Interchange.jpg',t/'1.tiff',t/'2.tiff');run('tiffutil','-cathidpicheck',t/'1.tiff',t/'2.tiff','-out',t/'bg.tiff')
    rw=t/'rw.dmg';result=t/(name+'.dmg')
    shutil.copyfile(t/'bg.tiff',folder/'.background.tiff')
    shutil.copyfile(app/'Contents/Resources/Vissim.icns',folder/'.VolumeIcon.icns')
    run('hdiutil','create','-srcfolder',folder,'-volname',name,'-fs','HFS+','-format','UDRW',rw)
    with mounted(rw) as v:decorate(v)
    run('hdiutil','convert',rw,'-format','UDZO','-o',result);run('hdiutil','verify',result)
    with mounted(result,True) as v:
        run('codesign','--verify','--deep','--strict',v/app.name)
        assert (v/'Applications').readlink()==Path('/Applications') and {x.name for x in v.iterdir() if not x.name.startswith('.')}=={app.name,'Applications'}
        run('diff','-qr',app,v/app.name)
    digest=sha(result);print(result.stat().st_size,digest);os.replace(result,dist/result.name)
    (dist/(name+'.sha256')).write_text(digest+'  '+result.name+'\n')
