import AppKit

let fm = FileManager.default
let bundle = Bundle.main
let integrated = fm.fileExists(atPath: bundle.resourceURL!.appendingPathComponent("engine").path)
let home = fm.homeDirectoryForCurrentUser
let base = home.appendingPathComponent("Library/Application Support/Vissim Mac Community" + (integrated ? "/Integrated" : ""))
let probe = CommandLine.arguments.dropFirst().first == "--preflight"
let process = Process()
process.executableURL = URL(fileURLWithPath: "/bin/bash")
var launchEnvironment = ProcessInfo.processInfo.environment
if integrated {
    // Bash reads BASH_ENV before the first line of first-run.sh.
    for key in ["BASH_ENV", "ENV", "CDPATH", "SHELLOPTS", "BASHOPTS", "PERL5OPT", "PERL5LIB"] {
        launchEnvironment.removeValue(forKey:key)
    }
    launchEnvironment["PATH"] = "/usr/bin:/bin:/usr/sbin:/sbin"
    launchEnvironment["HOME"] = home.path
    process.environment = launchEnvironment
}
guard let script = bundle.url(forResource: "first-run", withExtension: "sh") else { exit(127) }
process.arguments = [script.path] + (probe ? ["--preflight"] : [])
if probe {
    try process.run()
    process.waitUntilExit()
    exit(process.terminationStatus)
}

let app = NSApplication.shared
let window = NSWindow(contentRect: NSRect(x:0,y:0,width:530,height:202),styleMask:[.titled,.miniaturizable],backing:.buffered,defer:false)
let status = NSTextField(wrappingLabelWithString:"正在检查 Wine 和 CodeMeter 服务…")
let detail = NSTextField(labelWithString:"")
let cache = base.appendingPathComponent("download")
let pauseURL = base.appendingPathComponent(".pause-" + UUID().uuidString)
let sizes = ["wine.tar.xz":185303032,"python.tar.gz":22754654,"7zip.tar.xz":969612,
             "dotNetFx40_Full_x86_x64.exe":50449456,"ndp48-x86-x64-allos-enu.exe":72721568,
             "2010-x86.exe":5076456,"2010-x64.exe":5677032,"2013-x86.exe":6510544,
             "2013-x64.exe":7201032,"2022-x86.exe":13953392,"2022-x64.exe":25635768]
func exists(_ item:String) -> Bool { fm.fileExists(atPath:base.appendingPathComponent(item).path) }
func choose(_ title:String,_ message:String,_ buttons:[String]) -> Int {
    let a = NSAlert()
    a.messageText = title
    a.informativeText = message
    for label in buttons { a.addButton(withTitle:label) }
    a.buttons.last?.keyEquivalent = "\u{1b}"
    app.activate(ignoringOtherApps:true)
    return a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
}
func exportReport(_ code:Int32, _ stage:String) {
    // Construct a report from fixed fields only. Never copy the raw log or environment.
    let os = ProcessInfo.processInfo.operatingSystemVersion
    var text = "Vissim Mac Community · SP16\nmacOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)\nexit=\(code)\nstage=\(stage)\n"
    for item in [".ready",".runtime",".restore","tools-11.0-1","prefix/system.reg","download/chunks"] {
        text += "\(item)=\(exists(item))\n"
    }
    let panel = NSSavePanel()
    panel.nameFieldStringValue = "Vissim-诊断.txt"
    panel.message = "仅包含系统版本、阶段、退出码和组件存在状态。不包含日志正文、路径、账号或许可内容。"
    if panel.runModal() == .OK, let dest = panel.url {
        do { try text.write(to:dest,atomically:true,encoding:.utf8) } catch { alert("无法保存诊断",error.localizedDescription) }
    }
}
func editor() -> NSRunningApplication? {
    let root = bundle.bundlePath + "/Contents/Resources/engine/"
    return NSWorkspace.shared.runningApplications.first {
        $0.executableURL?.path.hasPrefix(root) == true && $0.activationPolicy == .regular && !$0.isTerminated && $0.localizedName == "PTV Vissim 2025"
    }
}

func document(_ input:URL) -> URL? {
    let file = input.resolvingSymlinksInPath().standardizedFileURL
    guard file.isFileURL, file.pathExtension.lowercased() == "inpx",
          file.path.rangeOfCharacter(from:CharacterSet(charactersIn:"\\:*?\"<>|\r\n")) == nil,
          !file.pathComponents.contains(where:{$0.hasSuffix(" ") || $0.hasSuffix(".")}),
          (try? file.resourceValues(forKeys:[.isRegularFileKey]).isRegularFile) == true,
          fm.isReadableFile(atPath:file.path) else { return nil }
    return file
}

final class PauseHandler: NSObject, NSApplicationDelegate {
    var network:URL?
    var nextNetwork:URL?
    var started = false
    var invalid = false
    var running = false
    var receivedLaunchEvent = false
    func applicationShouldOpenUntitledFile(_ sender:NSApplication) -> Bool {
        receivedLaunchEvent = true
        return false
    }
    func showEditor() {
        if let target = editor() {
            target.unhide()
            senderToBackground()
            target.activate(options:[.activateAllWindows])
        } else {
            window.deminiaturize(nil)
            window.makeKeyAndOrderFront(nil)
            app.activate(ignoringOtherApps:true)
        }
    }
    func senderToBackground() {
        if running && app.activationPolicy() == .regular { app.setActivationPolicy(.accessory) }
    }
    func applicationDidBecomeActive(_ notification:Notification) {
        guard running, app.modalWindow == nil else { return }
        DispatchQueue.main.async { if self.running && app.modalWindow == nil { self.showEditor() } }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication, hasVisibleWindows flag:Bool) -> Bool {
        if started { showEditor() }
        return false
    }
    func application(_ sender:NSApplication, open urls:[URL]) {
        receivedLaunchEvent = true
        guard urls.count == 1, let file = document(urls[0]) else {
            invalid = !started
            alert("无法打开工程","请一次选择一个可读取的 .inpx 文件。文件名和上级目录不能包含 Windows 不支持的字符。")
            return
        }
        if !started { network = file; return }
        if file == network { nextNetwork = nil; showEditor(); return }
        guard running, editor() != nil else {
            alert("正在准备 Vissim","请等待当前操作完成后再打开工程。")
            return
        }
        if choose("打开「\(file.lastPathComponent)」？","请先在 Vissim 中保存改动并退出。选择「退出后打开」后，当前会话正常结束时会打开所选工程。",["退出后打开","返回 Vissim"]) == 0 {
            nextNetwork = file
            showEditor()
        } else { nextNetwork = nil; showEditor() }
    }
    var canPause = false
    @objc func pause(_ sender:NSButton) {
        guard canPause else { return }
        if fm.createFile(atPath:pauseURL.path,contents:Data()) {
            sender.isEnabled = false
            sender.title = "正在安全暂停…"
            detail.stringValue = "当前操作完成后暂停。重新打开应用即可继续。"
        } else { alert("无法请求暂停","请检查磁盘空间和目录权限。") }
    }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        if process.isRunning && running, let target = editor() {
            showEditor(); target.terminate()
            return .terminateCancel
        }
        if process.isRunning && canPause {
            pause(pauseButton)
            return .terminateCancel
        }
        return .terminateNow
    }
}
let handler = PauseHandler()
let pauseButton = NSButton(title:"暂停安装",target:handler,action:#selector(PauseHandler.pause(_:)))
struct Meter {
    var samples:[(Double,Int)] = []
    mutating func update(_ bytes:Int,_ total:Int) -> String {
        let now = ProcessInfo.processInfo.systemUptime
        if bytes < (samples.last?.1 ?? 0) { samples.removeAll() }
        samples.append((now,bytes))
        while samples.count > 2 && now - samples[1].0 > 30 { samples.removeFirst() }
        let elapsed = now - samples[0].0
        let rate = Double(bytes - samples[0].1) / max(0.01,elapsed)
        let size = String(format:"%.1f / %.1f MB",Double(bytes)/1e6,Double(total)/1e6)
        if bytes >= total { return size + "  ·  正在校验" }
        if elapsed < 2 || rate <= 0 { return size + (elapsed > 15 ? "  ·  等待网络响应…" : "  ·  正在估算速度…") }
        let seconds = Int(ceil(Double(total-bytes)/rate))
        return size + String(format:"  ·  %.2f MB/s  ·  预计还需 %d:%02d",rate/1e6,seconds/60,seconds%60)
    }
}
func alert(_ title: String, _ message: String) {
    let a = NSAlert()
    a.messageText = title
    a.informativeText = message
    app.activate(ignoringOtherApps: true)
    a.runModal()
}
if bundle.bundlePath.hasPrefix("/Volumes/") || bundle.bundlePath.contains("/AppTranslocation/") {
    alert("请先复制应用", "将 PTV Vissim 2025 拖入应用程序后再打开。已有同名应用时请勿覆盖。")
    exit(0)
}
var mode = "start"
var selected = ""
let maintenance = CommandLine.arguments.contains("--assistant") || NSEvent.modifierFlags.contains(.option)
let fresh = !exists(".ready") && !exists(".restore")
if integrated {
    app.delegate = handler
    // Deliver the initial Finder open-documents event before freezing the child's environment.
    if let path = CommandLine.arguments.dropFirst().first, path.hasPrefix("/") {
        guard let file = document(URL(fileURLWithPath:path)) else {
            alert("无法打开工程","请选择可读取的 .inpx 文件并检查所在目录的名称。")
            exit(1)
        }
        handler.network = file
    }
    if maintenance {
        switch choose("安装与维护", "检查系统服务、运行库与主程序，或重建专用运行环境。作业目录和系统许可不会被清理。",["检查环境","修复环境","清理安装缓存","导出诊断","取消"]) {
        case 0: mode = "diagnose"
        case 1: mode = "repair"
        case 2:
            guard choose("清理安装缓存？","仅移除已安装组件的 12 个已知下载包，最多约 1.8 GB。保留未完成的分片、作业、环境和备份。下次修复可能需要联网。",["清理缓存","取消"]) == 0 else { exit(0) }
            mode = "clean"
        case 3: exportReport(0,"inventory"); exit(0)
        default: exit(0)
        }
    }
    if mode == "repair" {
        guard choose("重建专用运行环境？","将备份当前环境并重新部署组件。新环境使用默认设置；旧环境中的 C: 文件保留在备份中。请预留 12 GiB 并退出 Vissim。",["继续修复","取消"]) == 0 else { exit(0) }
    }
    if (mode == "start" && fresh) || mode == "repair" {
        let resume = exists("download") || exists("prefix")
        switch choose(resume ? "继续安装 PTV Vissim 2025" : "安装 PTV Vissim 2025", "需要 12 GiB 可用空间。自动安装会优先复用已校验的组件和下载分片。也可选择官方 2025 SP16 安装包（约 1.4 GB）。其他缺失组件仍需联网。\n\n以后按住 ⌥ 打开应用可检查、修复或清理缓存。",[resume ? "继续安装" : "自动安装","选择本地安装包…","取消"]) {
        case 0: break
        case 1:
            let panel = NSOpenPanel()
            panel.message = "选择官方 Setup_VISSIM_2025.00-16_x64.exe，安装前将验证 SHA-256。"
            panel.allowsMultipleSelection = false
            panel.canChooseDirectories = false
            guard panel.runModal() == .OK, let path = panel.url else { exit(0) }
            selected = path.path
        default: exit(0)
        }
        handler.canPause = true
    }
    process.arguments = [script.path,mode,selected]
}
do {
    if (try? base.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true { throw CocoaError(.fileWriteNoPermission) }
    try fm.createDirectory(at: base, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let url = base.appendingPathComponent("启动-\(UUID().uuidString).log")
    guard fm.createFile(atPath: url.path, contents: nil, attributes: [.posixPermissions: 0o600]) else { throw CocoaError(.fileWriteUnknown) }
    let file = try FileHandle(forWritingTo: url)
    process.standardOutput = file
    process.standardError = file
    process.standardInput = FileHandle.nullDevice
    process.currentDirectoryURL = base
    var environment = launchEnvironment
    environment["HOME"] = home.path
    environment["VISSIM_PAUSE"] = pauseURL.path
    let snapshot = base.appendingPathComponent("screens-\(UUID().uuidString).txt")
    if integrated, let primary = NSScreen.screens.first {
        let screens = NSScreen.screens
        var target = screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? primary
        if let index = Int(environment["VISSIM_SCREEN_INDEX"] ?? ""), screens.indices.contains(index) { target = screens[index] }
        let scale = environment["VISSIM_DISPLAY"] == "desktop" ? 1 : Int(target.backingScaleFactor)
        environment["VISSIM_SCREEN_SCALE"] = String(scale)
        environment["VISSIM_TARGET_CENTER"] = "\(Int(target.frame.midX)*scale),\(Int(primary.frame.maxY-target.frame.midY)*scale)"
        environment["VISSIM_ACTIVE_SCREENS"] = "Z:" + snapshot.path.replacingOccurrences(of:"/",with:"\\")
        func updateScreens() {
            guard let first = NSScreen.screens.first else { return }
            let text = NSScreen.screens.map { screen -> String in
                let r = screen.visibleFrame
                return [r.minX,first.frame.maxY-r.maxY,r.width,r.height].map { String(Int($0)*scale) }.joined(separator:",")
            }.joined(separator:"\n")
            try? text.write(to:snapshot,atomically:true,encoding:.utf8)
        }
        updateScreens()
        _ = NotificationCenter.default.addObserver(forName:NSApplication.didChangeScreenParametersNotification,object:nil,queue:.main) { _ in
            DispatchQueue.main.asyncAfter(deadline:.now()+1) { if process.isRunning { updateScreens() } }
        }
        window.setFrameOrigin(NSPoint(x:target.visibleFrame.midX-window.frame.width/2,y:target.visibleFrame.midY-window.frame.height/2))
    }
    environment.removeValue(forKey:"VISSIM_OPEN_NETWORK")
    process.environment = environment
    window.title = "PTV Vissim 2025"
    status.frame = NSRect(x:24,y:123,width:482,height:50)
    status.font = .systemFont(ofSize:16,weight:.semibold)
    detail.frame = NSRect(x:24,y:72,width:482,height:22)
    detail.textColor = .secondaryLabelColor
    detail.font = .monospacedDigitSystemFont(ofSize:12,weight:.regular)
    pauseButton.frame = NSRect(x:351,y:17,width:157,height:32)
    pauseButton.isHidden = !handler.canPause
    let hint = NSTextField(labelWithString:integrated ? "按住 ⌥ 打开应用可检查与修复环境" : "")
    hint.frame = NSRect(x:24,y:23,width:320,height:20)
    hint.textColor = .secondaryLabelColor
    for view in [detail,pauseButton,hint] as [NSView] { window.contentView?.addSubview(view) }
    let bar = NSProgressIndicator(frame:NSRect(x:24,y:103,width:482,height:16))
    bar.isIndeterminate = true
    bar.startAnimation(nil)
    window.contentView?.addSubview(status)
    window.contentView?.addSubview(bar)
    if !integrated { window.center() }
    window.makeKeyAndOrderFront(nil)
    let reader = try FileHandle(forReadingFrom:url)
    var pending = Data()
    var meter = Meter()
    var transfer: (URL,Int)?
    var stage = mode
    var ptv: Int?
    var installed = false
    var retrying = false
    func progress(_ count:Int,_ total:Int) {
        bar.isIndeterminate = false
        bar.doubleValue = 100 * Double(count) / Double(total)
        detail.stringValue = meter.update(count,total)
    }
    let timer = Timer.scheduledTimer(withTimeInterval:0.6,repeats:true) { _ in
        pending.append(reader.availableData)
        while let newline = pending.firstIndex(of:10) {
            let line = String(decoding:pending[..<newline],as:UTF8.self)
            pending.removeSubrange(...newline)
            if line == "LiteStart: main VISSIMDialogs.HauptFenster" {
                if let network = handler.network { NSDocumentController.shared.noteNewRecentDocumentURL(network) }
            } else if line.hasPrefix("PHASE:") {
                meter = Meter(); transfer = nil; ptv = nil; retrying = false
                detail.stringValue = ""
                bar.isIndeterminate = true
                bar.startAnimation(nil)
                status.stringValue = String(line.dropFirst(6))
                if let key = ["Rosetta","CodeMeter","部署","字体","启动","恢复","Wine","Python","PTV",".NET","Visual C++"].first(where:{line.contains($0)}) { stage = key }
                if line.hasPrefix("PHASE:正在启动 PTV Vissim 学生版，请") { handler.canPause = false; pauseButton.isHidden = true }
            } else if line == "INSTALLED:ok" {
                installed = true
                handler.canPause = false; pauseButton.isHidden = true
            } else if line.hasPrefix("TRANSFER:") {
                transfer = nil; meter = Meter()
                let fields = line.components(separatedBy:":")
                if fields.count == 3, let total = sizes[fields[1]], fields[2].hasPrefix("part."), !fields[2].contains("/") {
                    stage = fields[1]
                    transfer = (cache.appendingPathComponent(fields[2]),total)
                    status.stringValue = "正在下载 " + stage
                } else {
                    detail.stringValue = "下载校验完成"
                    bar.isIndeterminate = true; bar.startAnimation(nil)
                    status.stringValue = "正在准备组件：" + stage
                }
            } else if line.hasPrefix("VC:"), sizes[String(line.dropFirst(3))+".exe"] != nil {
                stage = "VC++ " + String(line.dropFirst(3))
                status.stringValue = "正在安装 Microsoft " + stage
                detail.stringValue = "请勿关闭应用。运行库安装完成后可安全暂停。"
            } else if line == "PTV:begin" {
                ptv = 0; stage = "PTV"
            } else if line == "RETRY:PTV" {
                retrying = true
            } else if line.hasPrefix("PROGRESS:") {
                let bytes = line.dropFirst(9).split(separator:"/").compactMap { Int($0) }
                guard bytes.count == 2, bytes[1] > 0, (0...bytes[1]).contains(bytes[0]) else { continue }
                ptv = bytes[0]; stage = "PTV"; retrying = false
            }
        }
        if let (file,total) = transfer, let count = try? file.resourceValues(forKeys:[.fileSizeKey]).fileSize {
            progress(min(count,total),total)
        }
        if let count = ptv {
            progress(count,1401865552)
            status.stringValue = retrying ? "网络不稳定，正在重试未完成的分片…" : "正在下载 PTV Vissim 2025（\(Int(bar.doubleValue))%）"
        }
        if !pauseButton.isEnabled { detail.stringValue = "已请求暂停，等待当前操作完成。" }
        if integrated, status.stringValue.hasPrefix("正在启动"), !handler.running, editor() != nil {
            handler.running = true
            window.orderOut(nil)
            app.setActivationPolicy(.accessory)
        }
        if handler.running && app.modalWindow == nil { handler.senderToBackground() }
    }
    process.terminationHandler = { p in
        DispatchQueue.main.async {
            timer.invalidate()
            handler.running = false
            if integrated { app.setActivationPolicy(.regular) }
            try? fm.removeItem(at:snapshot)
            handler.canPause = false
            try? fm.removeItem(at:pauseURL)
            try? reader.close()
            window.orderOut(nil)
            try? file.close()
            if p.terminationStatus == 0, let next = handler.nextNetwork {
                let launch = Process()
                launch.executableURL = bundle.executableURL
                launch.arguments = [next.path]
                launch.environment = launchEnvironment
                do { try launch.run() } catch { alert("请从 Finder 重新打开工程",error.localizedDescription) }
            } else if p.terminationStatus == 75, integrated, editor() != nil {
                handler.showEditor()
                if handler.network != nil { alert("已有 Vissim 会话","请在当前窗口按 ⌘O 打开工程，或先保存并退出。") }
            } else if p.terminationStatus == 33 {
                alert("无法打开工程","请检查文件是否可读，或把工程和配套文件一起复制到作业文件夹。")
            } else if p.terminationStatus == 29 {
                alert("已暂停安装","已保留下载进度。重新打开应用继续；修复已暂停时请按住 ⌥ 重新选择修复。")
            } else if p.terminationStatus != 0 {
                let tips: [Int32:String] = [21:"安装包校验失败，请核对下载来源。", 22:"请检查应用数据目录是否存在符号链接。", 23:"运行组件不完整，请检查磁盘空间与日志。", 27:"下载未完成，请检查网络后重新打开应用。", 28:"PTV 安装包校验失败，请重新打开应用以重新下载。"]
                let extra: [Int32:String] = [26:"请确认安装磁盘有至少 12 GiB 可用空间，然后重试。",75:"已有安装或运行任务，请先退出再重试。"]
                let advice: [Int32:String] = [21:"文件与官方版本不符，请重新选择官方 SP16 安装包或使用自动下载。",23:"专用组件缺失或损坏，请选择修复环境。",27:"下载中断。检查网络后重试，已完成的 PTV 分片会保留。",32:"旧环境恢复未完成。请保留 .restore 目录并检查磁盘空间。",39:"请重新打开应用安装 Rosetta。",40:"未安装 CodeMeter。请正常打开应用按提示安装。",41:"本机许可端口冲突，请检查 CodeMeter 服务。",42:"CodeMeter 官方签名验证失败，请从 Wibu 官网核实。",43:"无法确认 CodeMeter 服务状态，请检查系统服务。",44:"未检测到学生资格。请正常启动并按授权提示操作。"]
                let tip = advice[p.terminationStatus] ?? extra[p.terminationStatus] ?? tips[p.terminationStatus] ?? "请检查当前步骤和安装日志。"
                let a = NSAlert()
                a.messageText = "安装或启动未完成（\(p.terminationStatus)）"
                a.informativeText = "\(tip)\n可导出不含个人路径和许可信息的诊断摘要。原始日志仅供本机查看。"
                for label in ["重试","安装与维护…","导出诊断…","显示原始日志","关闭"] { a.addButton(withTitle:label) }
                a.buttons.last?.keyEquivalent = "\u{1b}"
                app.activate(ignoringOtherApps:true)
                let choice = a.runModal().rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
                switch choice {
                case 3: NSWorkspace.shared.activateFileViewerSelecting([url])
                case 2: exportReport(p.terminationStatus,stage)
                case 0,1:
                    let next = Process()
                    next.executableURL = bundle.executableURL
                    next.arguments = choice == 1 ? ["--assistant"] : Array(CommandLine.arguments.dropFirst())
                    do { try next.run() } catch { alert("请重新打开应用", error.localizedDescription) }
                default: break
                }
            } else if mode == "clean" { alert("缓存清理完成","作业、专用运行环境和备份均已保留。") }
            else if mode == "diagnose" { alert("环境检查通过","Rosetta、CodeMeter、学生产品列表、专用工具、运行库和 SP16 主程序检查通过。最终授权状态由 PTV 判定。") }
            if p.terminationStatus == 0 && installed && exists(".ready") && choose("是否清理安装缓存？","保留安装包可节省以后修复时的下载时间。也可按住 ⌥ 打开应用，稍后再清理。",["保留缓存","清理缓存"]) == 1 {
                let clean = Process(); clean.executableURL = process.executableURL; clean.environment = environment
                clean.arguments = [script.path,"clean"]
                do { try clean.run(); clean.waitUntilExit(); if clean.terminationStatus != 0 { alert("未能清理缓存","请退出 Vissim 后再试。") } } catch { alert("清理未完成",error.localizedDescription) }
            }
            app.terminate(nil)
        }
    }
    func start() {
        guard !handler.started else { return }
        if handler.invalid { app.terminate(nil); return }
        handler.started = true
        if let network = handler.network {
            var env = process.environment ?? [:]
            env["VISSIM_OPEN_NETWORK"] = network.path
            process.environment = env
        }
        do { try process.run() } catch { alert("无法启动安装工具",error.localizedDescription); app.terminate(nil) }
    }
    if integrated {
        let deadline = ProcessInfo.processInfo.systemUptime + 0.8
        Timer.scheduledTimer(withTimeInterval:0.05,repeats:true) { timer in
            if handler.receivedLaunchEvent || handler.network != nil || ProcessInfo.processInfo.systemUptime >= deadline {
                timer.invalidate(); start()
            }
        }
    } else { start() }
    app.run()
} catch {
    alert("无法启动安装工具", error.localizedDescription)
    exit(1)
}
