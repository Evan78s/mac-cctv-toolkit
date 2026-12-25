import AppKit
import SwiftUI

// MARK: - App 入口
// 用 NSApplication + NSHostingView 承载 SwiftUI 界面，
// 这样无需 .xcodeproj 也能生成一个可运行的 macOS GUI 程序。

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?
    private let appState = AppState()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let rootView = ContentView().environmentObject(appState)

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 680),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = "CastReceiver · 局域网投屏接收端"
        window.titlebarAppearsTransparent = true
        window.center()
        window.minSize = NSSize(width: 760, height: 560)
        window.contentView = NSHostingView(rootView: rootView)
        window.makeKeyAndOrderFront(nil)
        self.window = window

        NSApp.activate(ignoringOtherApps: true)
        appState.log("CastReceiver 已启动", level: .success)
        appState.log("正在启动 DLNA 投屏接收服务…", level: .info)
        appState.startServices()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        appState.stopServices()
    }
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.regular)
application.run()
