"""Build the LiteMetal-only Wine host and AppKit menu, leaving shared objects intact."""
from pathlib import Path
import plistlib,subprocess as sp,shutil,os,sys
import argparse
parser=argparse.ArgumentParser(description='Relink a patched Wine 11 x86-64 build without modifying the original')
for arg in ('source','build','wine','out'):parser.add_argument(arg,type=Path)
args=parser.parse_args()
build=args.build.resolve(strict=True);src=args.source.resolve(strict=True)/'dlls/winemac.drv'
unix=args.wine.resolve(strict=True)/'lib/wine/x86_64-unix'
out=args.out.resolve();out.mkdir(parents=True,exist_ok=False)
lab=Path(__file__).resolve().parent.parent/'metal'
name='PTV Vissim 2025'
def cc(*args):sp.run(['xcrun','clang','-arch','x86_64','-mmacosx-version-min=14.0',*args],cwd=build,check=True)
data=(unix/'wine').read_bytes();info=plistlib.loads(data[data.index(b'<?xml'):data.index(b'</plist>')+8]);info.update(CFBundleName=name,CFBundleDisplayName=name,CFBundleExecutable=name,CFBundleIdentifier='local.vissim2025.sp16.host',CFBundleDevelopmentRegion='zh-Hans',CFBundleLocalizations=['zh-Hans','en'],NSHighResolutionCapable=True)
(out/'host.plist').write_bytes(plistlib.dumps(info))
cc('-o',out/name,'loader/main.o','-Wl,-segalign,0x1000,-pagezero_size,0x1000,-sectcreate,__TEXT,__info_plist,'+str(out/'host.plist'),'-Wl,-no_pie,-image_base,0x200000000,-no_huge,-no_fixup_chains,-segalign,0x1000,-segaddr,WINE_RESERVE,0x1000,-segaddr,WINE_TOP_DOWN,0x7ff000000000')
text=(src/'cocoa_app.m').read_text();needle='    return ((NSDictionary*)localized_strings)[@(stringID)];';assert text.count(needle)==1
text=text.replace(needle,'''    if (getenv("VISSIM_MENU_ZH")) {
        switch (stringID) {
            case STRING_MENU_ITEM_HIDE_APPNAME: return @"隐藏%@";
            case STRING_MENU_ITEM_HIDE: return @"隐藏";
            case STRING_MENU_ITEM_HIDE_OTHERS: return @"隐藏其他";
            case STRING_MENU_ITEM_SHOW_ALL: return @"全部显示";
            case STRING_MENU_ITEM_QUIT_APPNAME: return @"退出%@";
            case STRING_MENU_ITEM_QUIT: return @"退出";
            case STRING_MENU_WINDOW: return @"窗口";
            case STRING_MENU_ITEM_MINIMIZE: return @"最小化";
            case STRING_MENU_ITEM_ZOOM: return @"缩放";
            case STRING_MENU_ITEM_ENTER_FULL_SCREEN: return @"进入全屏幕";
            case STRING_MENU_ITEM_BRING_ALL_TO_FRONT: return @"前置全部窗口";
        }
    }
'''+needle)
text=text.replace('@implementation WineApplicationController\n','''@implementation WineApplicationController
- (void)openVissimLocation:(NSMenuItem *)item {
    NSURL *url = item.representedObject;
    if (url.isFileURL) [[NSWorkspace sharedWorkspace] openURL:url];
}
- (NSMenu *)applicationDockMenu:(NSApplication *)sender {
    NSDictionary *env = NSProcessInfo.processInfo.environment;
    NSString *root = env[@"VISSIM_LOCAL_ROOT"];
    if (!root.length) return nil;
    BOOL zh = env[@"VISSIM_MENU_ZH"] != nil;
    NSMenu *menu = [[[NSMenu alloc] init] autorelease];
    NSArray *paths = @[env[@"VISSIM_WORK_DIR"] ?: [root stringByAppendingPathComponent:@"work"], [root stringByAppendingPathComponent:@"app/Vissim2025/Doc/Other/Vissim - Manual - CHI.pdf"]];
    NSArray *titles = zh ? @[@"打开作业文件夹", @"打开中文手册"] : @[@"Open Coursework Folder", @"Open Chinese Manual"];
    for (NSUInteger i=0;i<paths.count;i++) {
        NSString *path = paths[i];
        if (![[NSFileManager defaultManager] fileExistsAtPath:path]) continue;
        NSMenuItem *entry = [menu addItemWithTitle:titles[i] action:@selector(openVissimLocation:) keyEquivalent:@""];
        entry.target = self;
        entry.representedObject = [NSURL fileURLWithPath:path];
    }
    return menu;
}
''')
text=text.replace('[NSApp setWindowsMenu:submenu];','''[NSApp setWindowsMenu:submenu];
            if (displayName.length) NSLog(@"Vissim AppKit: %@ / %@", menuName, submenu.title);''')
(out/'cocoa_app.m').write_text(text)
cc('-c','-o',out/'cocoa_app.o',out/'cocoa_app.m','-Idlls/winemac.drv','-I'+str(src),'-Iinclude','-I'+str(src.parents[1]/'include'),'-D__WINESRC__','-DWINE_UNIX_LIB','-fvisibility=hidden','-fno-stack-protector','-fno-strict-aliasing','-fPIC','-O2')
cc('-c','-o',out/'metal-view.o',lab/'metal-view.c','-Idlls/winemac.drv','-I'+str(src),'-Iinclude','-I'+str(src.parents[1]/'include'),'-D__WINESRC__','-DWINE_UNIX_LIB','-fvisibility=hidden','-O2')
objects=[out/'cocoa_app.o' if f.name=='cocoa_app.o' else f for f in sorted((build/'dlls/winemac.drv').glob('*.o'))]
cc('-o',out/'winemac.so','-dynamiclib','-install_name','@rpath/winemac.so','-Wl,-rpath,@loader_path/',out/'metal-view.o',*objects,'dlls/ntdll/ntdll.so','dlls/win32u/win32u.so',*[a for fw in 'AppKit Carbon CoreVideo Foundation IOKit Metal OpenGL QuartzCore Security'.split() for a in ('-framework',fw)])
for f in (name,'winemac.so'):
    sp.run(['codesign','--force','--sign','-',out/f],check=True)
    sp.run(['codesign','--verify','--strict',out/f],check=True)
