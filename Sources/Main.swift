import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var meter: Meter!
    func applicationDidFinishLaunching(_ notification: Notification) {
        NotificationCenter.default.addObserver(
            self, selector: #selector(installMenus), name: AppLanguage.changed, object: nil)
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
        window.title = "ViaGlance"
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
    @objc func installMenus() {
        let root = NSMenu()
        let main = root.addItem(withTitle: "ViaGlance", action: nil, keyEquivalent: "")
        let a = NSMenu(title: "ViaGlance")
        a.addItem(
            withTitle: lang("关于 ViaGlance", "About ViaGlance"),
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        a.addItem(.separator())
        a.addItem(
            withTitle: lang("隐藏 ViaGlance", "Hide ViaGlance"), action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h")
        a.addItem(
            withTitle: lang("退出 ViaGlance", "Quit ViaGlance"), action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")
        main.submenu = a
        let edit = root.addItem(withTitle: lang("编辑", "Edit"), action: nil, keyEquivalent: "")
        let e = NSMenu(title: lang("编辑", "Edit"))
        for (name, sel, key) in [
            (lang("剪切", "Cut"), "cut:", "x"), (lang("复制", "Copy"), "copy:", "c"),
            (lang("粘贴", "Paste"), "paste:", "v"), (lang("全选", "Select All"), "selectAll:", "a"),
        ] { e.addItem(withTitle: name, action: Selector(sel), keyEquivalent: key) }
        edit.submenu = e
        let view = root.addItem(withTitle: lang("窗口", "Window"), action: nil, keyEquivalent: "")
        let v = NSMenu(title: lang("窗口", "Window"))
        v.addItem(
            withTitle: lang("最小化", "Minimize"), action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m")
        v.addItem(
            withTitle: lang("缩放", "Zoom"), action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        v.addItem(
            withTitle: lang("关闭", "Close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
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
