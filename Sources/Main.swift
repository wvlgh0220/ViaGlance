import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var meter: Meter!
    func applicationDidFinishLaunching(_ notification: Notification) {
        installMenus()
        meter = Meter()
        let root = Dashboard(m: meter).ignoresSafeArea()
        let host = NSHostingView(rootView: root)
        host.sizingOptions = []
        let area = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 840)
        let rect = NSRect(x: 0, y: 0, width: min(1080, area.width - 18), height: min(792, area.height - 18))
        window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered, defer: false)
        window.title = "出口一览"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        window.contentMinSize = NSSize(width: 360, height: 320)
        window.contentView = host
        window.center()
        window.setFrameAutosaveName("OutletWindow")
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func installMenus() {
        let root = NSMenu()
        let main = root.addItem(withTitle: "出口一览", action: nil, keyEquivalent: "")
        let a = NSMenu(title: "出口一览")
        a.addItem(
            withTitle: "关于出口一览", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: "")
        a.addItem(.separator())
        a.addItem(withTitle: "隐藏出口一览", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        a.addItem(withTitle: "退出出口一览", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.submenu = a
        let edit = root.addItem(withTitle: "编辑", action: nil, keyEquivalent: "")
        let e = NSMenu(title: "编辑")
        for (name, sel, key) in [
            ("剪切", "cut:", "x"), ("复制", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a"),
        ] { e.addItem(withTitle: name, action: Selector(sel), keyEquivalent: key) }
        edit.submenu = e
        let view = root.addItem(withTitle: "窗口", action: nil, keyEquivalent: "")
        let v = NSMenu(title: "窗口")
        v.addItem(withTitle: "最小化", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        v.addItem(withTitle: "缩放", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        v.addItem(withTitle: "关闭", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        view.submenu = v
        NSApp.mainMenu = root
    }
}
@main enum Launch {
    static func main() {
        outlet_init()
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.setActivationPolicy(.regular)
        application.delegate = delegate
        withExtendedLifetime(delegate) { application.run() }
    }
}
