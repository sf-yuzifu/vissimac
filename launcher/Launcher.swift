import AppKit
import UniformTypeIdentifiers

let fm = FileManager.default, application = NSApplication.shared
let res = Bundle.main.resourceURL!
let home = fm.homeDirectoryForCurrentUser
let base = home.appendingPathComponent("Library/Application Support/PTV Vissim 2025")
let work = home.appendingPathComponent("PTV Vissim 2025 作业")

let root = base.appendingPathComponent("2025-SP16")
let log = base.appendingPathComponent("启动记录.log")
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:490,height:142),styleMask:[.titled],backing:.buffered,defer:false)
let label = NSTextField(wrappingLabelWithString:"")
let vendorURL = URL(string:"https://www.wibu.com/us/support/user/downloads-user-software/file/download/18699.html")!

func prompt(_ title:String, _ text:String, _ options:[String]) -> Int {
    window.orderOut(nil); application.activate(ignoringOtherApps:true)
    let a=NSAlert(); a.messageText=title; a.informativeText=text
    for name in options {a.addButton(withTitle:name)}
    return a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
}
func stop(_ code:Int32) {
    let failures:[Int32:String] = [
        21:"本机安装文件与官方 SP16 不匹配。",22:"安装目录不完整，已保留所有文件。",
        23:"运行包校验或解压失败，请检查可用空间。",24:"当前账户名称不受支持。",
        25:"无法读取官方安装程序。",26:"路网模板与测试版本不一致。",
        27:"无法完成官网下载，重新打开可续传。",28:"下载校验失败，请重新下载。",
        41:"本机已有其他服务占用 CodeMeter 端口。请在没有旧许可服务的Mac 上使用。为保护原有许可，PTV Vissim 2025没有停止任何服务。",
        42:"CodeMeter 工具签名不符合 Wibu 官方签名，已停止。",
        43:"未能确认 macOS 原生 CodeMeter 服务在 22350 端口运行。请在 CodeMeter 控制中心检查服务状态。",
        45:"随包学生许可文件校验失败，未导入。",
        46:"CodeMeter 未确认学生许可导入成功。请检查控制中心或向学校、PTV 咨询。请勿重置许可数据。",
        9:"PTV 未能打开学生版或许可窗口被关闭。请检查许可状态。"]
    if code != 0 && prompt("PTV Vissim 2025 · \(code)",failures[code] ?? "启动未完成，请查看启动记录。",["关闭","显示日志"]) == 1 {
        NSWorkspace.shared.activateFileViewerSelecting([log])
    }
    application.terminate(nil)
}
func task(_ script:String,_ args:[String],_ message:String,_ done:@escaping(Int32)->Void) {
    var environment = ProcessInfo.processInfo.environment
    if let screen=NSScreen.screens.first {
        environment["VISSIM_SCREEN_SCALE"]=String(Int(screen.backingScaleFactor))
        environment["VISSIM_SCREEN_POINTS"]="\(Int(screen.frame.width)) \(Int(screen.frame.height))"
    }
    let layout=NSScreen.screens.map { s -> String in
        let id=(s.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.stringValue ?? "?"
        let frame=NSStringFromRect(s.frame)
        return [id,frame,String(Int(s.backingScaleFactor))].joined(separator:":")
    }
    environment["VISSIM_SCREEN_LAYOUT"]=layout.joined(separator:";")
    if recheck && script=="native.sh" && args.last != "check" { environment["VISSIM_RECHECK"]="1" }
    // Snapshot once: changing Wine DPI in a running WinForms process is unsafe.
    if let primary=NSScreen.screens.first {
        let cursor=NSEvent.mouseLocation
        let current=NSScreen.screens.first { $0.frame.contains(cursor) } ?? primary
        var target=current
        if let index=Int(environment["VISSIM_SCREEN_INDEX"] ?? ""),NSScreen.screens.indices.contains(index) { target=NSScreen.screens[index] }
        if recheck && script=="native.sh" && args.last != "check" {
            let names=NSScreen.screens.map { "\($0.localizedName) · \(Int($0.backingScaleFactor))×" }
            let index=prompt("选择 Vissim 显示器","本次启动将使用所选屏幕的缩放比例。兼容模式使用主屏幕的标准清晰度。",names+["兼容模式"])
            if NSScreen.screens.indices.contains(index) { target=NSScreen.screens[index] }
            else { target=primary; environment["VISSIM_DISPLAY"]="desktop" }
        }
        let scale=environment["VISSIM_DISPLAY"] == "desktop" ? 1 : Int(target.backingScaleFactor)
        environment["VISSIM_DISPLAY"]=scale==2 ? "retina" : "desktop"
        let x=Int(target.frame.midX)*scale, y=Int(primary.frame.maxY-target.frame.midY)*scale
        environment["VISSIM_TARGET_CENTER"]="\(x),\(y)"
        environment["VISSIM_SCREEN_SCALE"]=String(scale)
        let snapshot=root.appendingPathComponent("logs/active-screens.txt")
        let update = {
            guard let first=NSScreen.screens.first else { return }
            let text=NSScreen.screens.map { screen -> String in
                let r=screen.visibleFrame
                return [r.minX,first.frame.maxY-r.maxY,r.width,r.height].map { String(Int($0)*scale) }.joined(separator:",")
            }.joined(separator:"\n")
            try? text.write(to:snapshot,atomically:true,encoding:.utf8)
        }
        update()
        _ = NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,object:nil,queue:.main) { _ in
            DispatchQueue.main.asyncAfter(deadline:.now()+1) { update() }
        }
        window.setFrameOrigin(NSPoint(x:target.visibleFrame.midX-window.frame.width/2,y:target.visibleFrame.midY-window.frame.height/2))
    }

    let launchEnvironment=environment
    label.stringValue=message;window.makeKeyAndOrderFront(nil)
    DispatchQueue.global().async {
        let p=Process();p.environment=launchEnvironment;p.executableURL=URL(fileURLWithPath:"/bin/bash");p.arguments=[res.appendingPathComponent(script).path]+args
        let file=try? FileHandle(forWritingTo:log);file?.seekToEndOfFile();p.standardOutput=file;p.standardError=file
        var rc:Int32=127
        do {try p.run();p.waitUntilExit();rc=p.terminationStatus} catch {}
        try? file?.close();let result=rc
        DispatchQueue.main.async {done(result)}
    }
}
func start(_ mode:String="start") {
    let began=Date()
    let timer=Timer.scheduledTimer(withTimeInterval:1,repeats:true) { t in
        if Date().timeIntervalSince(began)>5 {
            label.stringValue="正在启动 PTV Vissim 2025 · 已等待 \(Int(Date().timeIntervalSince(began))) 秒\n作业请存到 H:，可通过下方按钮打开作业文件夹。"
        }
        if NSWorkspace.shared.runningApplications.contains(where:{$0.executableURL?.path.hasPrefix(root.path+"/wine-install/") == true && $0.activationPolicy == .regular && $0.localizedName == "PTV Vissim 2025"}) {window.orderOut(nil);t.invalidate()}
    }
    task("native.sh",[root.path,mode],"正在检查许可并启动 PTV Vissim 2025。\n作业请存到 H:，可通过下方按钮打开作业文件夹。") { rc in
        timer.invalidate()
        if rc == 40 {
            if prompt("需要 macOS 版 CodeMeter","请从 Wibu 官网安装运行时后重新打开。",["打开 Wibu 官网","关闭"]) == 0 { NSWorkspace.shared.open(vendorURL) }
            return stop(0)
        }
        if rc == 44 && mode == "start" {
            guard prompt("本机未列出 Vissim 学生许可","仅在获准使用时继续。将由 macOS CodeMeter 尝试导入本次 PTV 官方安装包随附的学生许可，许可可能绑定本机。不会迁移已有激活。",["取消","确认导入"]) == 1 else {return stop(0)}
            return start("import")
        }
        stop(rc)
    }
}
func install(_ path:String) {
    task("install.sh",[root.path,path,work.path],path.isEmpty ? "正在从 PTV 下载约 1.4 GB，随后自动校验并安装。\n若网络中断，重新打开可续传。" : "正在校验安装文件并创建运行环境。") { rc in
        if rc == 0 {return start()}
        if [21,27,28].contains(rc) {return choose()}
        stop(rc)
    }
}
func choose() {
    let choice=prompt("安装 PTV Vissim 2025","请确认你有学生版使用资格。首次安装请预留 8 GB。可从 PTV 下载约 1.4 GB，或选择已有的 SP16 官方安装文件。",["从 PTV 下载","选择官方 EXE","取消"])
    if choice==0 {return install("")}
    if choice==1 {
        let panel=NSOpenPanel();panel.message="选择 Setup_VISSIM_2025.00-16_x64.exe";panel.allowedContentTypes=[UTType(filenameExtension:"exe")!]
        if panel.runModal() == .OK, let file=panel.url {return install(file.path)}
    }
    stop(0)
}
var recheck=false
func begin() {
    recheck=NSEvent.modifierFlags.contains(.option)
    if NSRunningApplication.runningApplications(withBundleIdentifier:Bundle.main.bundleIdentifier!).contains(where:{$0.processIdentifier != ProcessInfo.processInfo.processIdentifier}) {
        NSWorkspace.shared.open(work);return stop(0)
    }
    let path=Bundle.main.bundlePath
    if path.hasPrefix("/Volumes/") || path.contains("/AppTranslocation/") {
        _=prompt("请先复制PTV Vissim 2025","请把PTV Vissim 2025拖到应用程序，再从那里打开。",["好"]);return stop(0)
    }
    do {
        try fm.createDirectory(at:base,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        try Data("\(Date())\n".utf8).write(to:log,options:.atomic)
    } catch {return stop(22)}
    task("native.sh",[base.path,"check"],"正在检查 CodeMeter 许可服务。") { rc in
        if rc == 40 {
            guard prompt("安装 CodeMeter","将从 Wibu 官网下载并验证 macOS 版 CodeMeter，然后打开官方安装器。需要管理员批准安装系统服务。安装完成后请重新打开 PTV Vissim 2025。",["下载并打开安装器","取消"])==0 else {return stop(0)}
            return task("codemeter.sh",[base.path],"正在下载并校验 Wibu CodeMeter（约 138 MB）…") { result in
                if result != 0 && prompt("无法打开官方安装器","请从 Wibu 官网下载 macOS 运行时，打开镜像并双击 CmInstall.pkg。安装后重新打开应用。",["打开官网","关闭"])==0 {NSWorkspace.shared.open(vendorURL)}
                stop(0)
            }
        }
        if rc != 0 {return stop(rc)}
        let probe=Process();probe.executableURL=URL(fileURLWithPath:"/usr/bin/arch");probe.arguments=["-x86_64","/usr/bin/true"]
        do {try probe.run();probe.waitUntilExit()} catch {return stop(127)}
        if probe.terminationStatus != 0 {
            if prompt("需要 Rosetta","按 Apple 提示完成安装后，请重新打开PTV Vissim 2025。",["请求安装","取消"])==0 {NSWorkspace.shared.open(Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/RosettaCheck.app"))}
            return stop(0)
        }
        if fm.fileExists(atPath:root.appendingPathComponent(".sp16-ready").path) {return start()}
        if fm.fileExists(atPath:root.path) {return stop(22)}
        choose()
    }
}
class Delegate:NSObject,NSApplicationDelegate {
    @objc func showWork() { NSWorkspace.shared.open(work) }
    @objc func showManual() { NSWorkspace.shared.open(root.appendingPathComponent("app/Vissim2025/Doc/Other/Vissim - Manual - CHI.pdf")) }
    func applicationShouldHandleReopen(_ sender:NSApplication, hasVisibleWindows flag:Bool)->Bool {
        if !flag {
            if let a=NSWorkspace.shared.runningApplications.first(where: { $0.executableURL?.path.hasPrefix(root.path+"/wine-install/") == true && $0.activationPolicy == .regular && $0.localizedName == "PTV Vissim 2025" }) { a.activate(options:[.activateAllWindows]) }
            else { showWork() }
        }
        return true
    }
    func applicationDockMenu(_ sender:NSApplication) -> NSMenu? {
        let m=NSMenu()
        m.addItem(withTitle:"打开作业文件夹",action:#selector(showWork),keyEquivalent:"").target=self
        m.addItem(withTitle:"打开中文手册",action:#selector(showManual),keyEquivalent:"").target=self
        return m
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        window.title="PTV Vissim 2025";label.frame=NSRect(x:26,y:48,width:438,height:66);label.font = .systemFont(ofSize:15)
        window.setContentSize(NSSize(width:490,height:178))
        label.frame.origin.y += 36
        let files=NSButton(title:"打开 H: 作业文件夹",target:self,action:#selector(showWork))
        let manual=NSButton(title:"中文手册",target:self,action:#selector(showManual))
        files.frame=NSRect(x:20,y:14,width:180,height:32);manual.frame=NSRect(x:204,y:14,width:114,height:32)
        window.contentView!.addSubview(files);window.contentView!.addSubview(manual)
        let bar=NSProgressIndicator(frame:NSRect(x:26,y:61,width:438,height:15));bar.isIndeterminate=true;bar.startAnimation(nil)
        window.contentView!.addSubview(label);window.contentView!.addSubview(bar);DispatchQueue.main.async {begin()}
    }
}
let delegate=Delegate();application.delegate=delegate;application.setActivationPolicy(.accessory);application.run()
