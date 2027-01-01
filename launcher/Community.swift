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
let window = NSWindow(contentRect: NSRect(x:0,y:0,width:500,height:130),styleMask:[.titled,.miniaturizable],backing:.buffered,defer:false)
let status = NSTextField(wrappingLabelWithString:"正在检查 Wine 和 CodeMeter 服务…")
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
    if integrated, let primary = NSScreen.screens.first {
        let screens = NSScreen.screens
        var target = screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? primary
        if let index = Int(environment["VISSIM_SCREEN_INDEX"] ?? ""), screens.indices.contains(index) { target = screens[index] }
        let scale = environment["VISSIM_DISPLAY"] == "desktop" ? 1 : Int(target.backingScaleFactor)
        environment["VISSIM_SCREEN_SCALE"] = String(scale)
        environment["VISSIM_TARGET_CENTER"] = "\(Int(target.frame.midX)*scale),\(Int(primary.frame.maxY-target.frame.midY)*scale)"
    }
    environment.removeValue(forKey:"VISSIM_OPEN_NETWORK")
    if integrated, let path = CommandLine.arguments.dropFirst().first, path.hasPrefix("/") {
        let network = URL(fileURLWithPath:path).resolvingSymlinksInPath()
        let work = home.appendingPathComponent("PTV Vissim 2025 作业").resolvingSymlinksInPath()
        guard network.path.hasPrefix(work.path + "/"), network.pathExtension.lowercased() == "inpx", fm.isReadableFile(atPath:network.path) else {
            throw CocoaError(.fileReadInvalidFileName)
        }
        environment["VISSIM_OPEN_NETWORK"] = network.path
    }
    process.environment = environment
    window.title = "PTV Vissim 2025"
    status.frame = NSRect(x:24,y:58,width:450,height:46)
    let bar = NSProgressIndicator(frame:NSRect(x:24,y:30,width:450,height:16))
    bar.isIndeterminate = true
    bar.startAnimation(nil)
    window.contentView?.addSubview(status)
    window.contentView?.addSubview(bar)
    window.center()
    window.makeKeyAndOrderFront(nil)
    let reader = try FileHandle(forReadingFrom:url)
    var pending = Data()
    let timer = Timer.scheduledTimer(withTimeInterval:0.6,repeats:true) { _ in
        pending.append(reader.availableData)
        while let newline = pending.firstIndex(of:10) {
            let line = String(decoding:pending[..<newline],as:UTF8.self)
            pending.removeSubrange(...newline)
            if line.hasPrefix("PHASE:") {
                bar.isIndeterminate = true
                bar.startAnimation(nil)
                status.stringValue = String(line.dropFirst(6))
            } else if line.hasPrefix("PROGRESS:") {
                let bytes = line.dropFirst(9).split(separator:"/").compactMap { Int($0) }
                guard bytes.count == 2, bytes[1] > 0, (0...bytes[1]).contains(bytes[0]) else { continue }
                bar.isIndeterminate = false
                bar.doubleValue = 100 * Double(bytes[0]) / Double(bytes[1])
                status.stringValue = "正在下载 PTV Vissim 2025（\(Int(bar.doubleValue))%）\n已完成 \(bytes[0]/1000000) / \(bytes[1]/1000000) MB，重试时会保留完整分片。"
            }
        }
        if status.stringValue.hasPrefix("正在启动"), NSWorkspace.shared.runningApplications.contains(where: { $0.executableURL?.path.hasPrefix(bundle.bundlePath + "/Contents/Resources/engine/") == true && $0.activationPolicy == .regular }) {
            window.orderOut(nil)
        }
    }
    process.terminationHandler = { p in
        DispatchQueue.main.async {
            timer.invalidate()
            try? reader.close()
            window.orderOut(nil)
            try? file.close()
            if p.terminationStatus != 0 {
                let tips: [Int32:String] = [21:"安装包校验失败，请核对下载来源。", 22:"请检查应用数据目录是否存在符号链接。", 23:"运行组件不完整，请检查磁盘空间与日志。", 27:"下载未完成，请检查网络后重新打开应用。", 28:"PTV 安装包校验失败，请重新打开应用以重新下载。"]
                let extra: [Int32:String] = [26:"请确认安装磁盘有至少 12 GiB 可用空间，然后重试。",75:"已有安装或运行任务，请先退出再重试。"]
                let tip = extra[p.terminationStatus] ?? tips[p.terminationStatus] ?? "请检查当前步骤和安装日志。"
                let a = NSAlert()
                a.messageText = "安装或启动未完成（\(p.terminationStatus)）"
                a.informativeText = "\(tip)\n分享日志前请移除账号、路径及许可信息。"
                a.addButton(withTitle:"关闭")
                a.addButton(withTitle:"显示日志")
                if [21,23,26,27,28,75].contains(p.terminationStatus) { a.addButton(withTitle:"重试") }
                app.activate(ignoringOtherApps:true)
                switch a.runModal() {
                case .alertSecondButtonReturn: NSWorkspace.shared.activateFileViewerSelecting([url])
                case .alertThirdButtonReturn:
                    let next = Process()
                    next.executableURL = bundle.executableURL
                    next.arguments = Array(CommandLine.arguments.dropFirst())
                    do { try next.run() } catch { alert("请重新打开应用", error.localizedDescription) }
                default: break
                }
            }
            app.terminate(nil)
        }
    }
    try process.run()
    app.run()
} catch {
    alert("无法启动安装工具", error.localizedDescription)
    exit(1)
}
