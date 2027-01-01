import AppKit

let fm = FileManager.default
let bundle = Bundle.main
let base = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Vissim Mac Community")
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
    process.terminationHandler = { p in
        DispatchQueue.main.async {
            try? file.close()
            if p.terminationStatus != 0 {
                alert("启动未完成（\(p.terminationStatus)）", "请检查 \(url.path)\n分享日志前请移除账号、路径及许可信息。")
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
