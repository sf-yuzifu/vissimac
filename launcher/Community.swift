import AppKit

let fm = FileManager.default
let bundle = Bundle.main
let integrated = fm.fileExists(atPath: bundle.resourceURL!.appendingPathComponent("engine").path)
let home = fm.homeDirectoryForCurrentUser
let base = home.appendingPathComponent("Library/Application Support/Vissim Mac Community" + (integrated ? "/Integrated" : ""))
let probe = CommandLine.arguments.dropFirst().first == "--preflight"
let process = Process()
process.executableURL = URL(fileURLWithPath: "/bin/bash")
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
    var environment = ProcessInfo.processInfo.environment
    environment["HOME"] = home.path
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
    let timer = Timer.scheduledTimer(withTimeInterval:0.6,repeats:true) { _ in
        let text = String(decoding:reader.availableData,as:UTF8.self)
        for line in text.split(separator:"\n") where line.hasPrefix("PHASE:") {
            status.stringValue = String(line.dropFirst(6))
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
                let tip = tips[p.terminationStatus] ?? "请检查当前步骤和安装日志。"
                alert("启动未完成（\(p.terminationStatus)）", "\(status.stringValue)\n\(tip)\n\(url.path)\n分享日志前请移除账号、路径及许可信息。")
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
