import AppKit
import ServiceManagement
import SwiftUI

enum LoginItem {
    static var on: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set { do { if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { NSLog("login item: \(error)") } }
    }
}

final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var item: NSStatusItem!
    private var window: NSWindow?
    private var welcome: NSWindow?
    private var trustTimer: Timer?
    private var bag: Any?
    private var sources: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ n: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu(); menu.delegate = self; item.menu = menu
        updateIcon()
        bag = Store.shared.$revision.sink { [weak self] _ in DispatchQueue.main.async { self?.updateIcon() } }
        Timer.scheduledTimer(withTimeInterval: 600, repeats: true) { [weak self] _ in self?.updateIcon() }
        Checker.shared.warmUp()
        Overlay.shared.openPractice = { [weak self] in self?.open(0) }
        if debugOn {   // test hooks: USR1 applies the first fix, USR2 opens the card
            for (sig, f) in [(SIGUSR1, { if let s = Watcher.shared.slips.first, let x = s.fixes.first { Watcher.shared.apply(s, fix: x) } }),
                             (SIGUSR2, { Overlay.shared.badgeClicked() }), (SIGINFO, { Card.shared.close(); Watcher.shared.applyAll() })] as [(Int32, () -> Void)] {
                signal(sig, SIG_IGN)
                let src = DispatchSource.makeSignalSource(signal: sig, queue: .main); src.setEventHandler(handler: f); src.resume(); sources.append(src)
            }
        }
        if AXIsProcessTrusted() { Watcher.shared.start() } else {
            showWelcome()
            trustTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] t in
                if AXIsProcessTrusted() { t.invalidate(); Watcher.shared.start(); self?.updateIcon() }
            }
        }
    }

    private func updateIcon() {
        let trusted = AXIsProcessTrusted()
        let name = !trusted ? "exclamationmark.triangle" : Prefs.paused ? "pause.circle" : "pencil.and.scribble"
        item.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: "OpenCorrect")
        item.button?.imagePosition = .imageLeading
        let due = Store.shared.due().count
        item.button?.title = due > 0 && trusted ? " \(due)" : ""
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ t: String, _ a: Selector?, key: String = "", on: Bool = false) {
            let i = NSMenuItem(title: t, action: a, keyEquivalent: key); i.target = self; i.state = on ? .on : .off; menu.addItem(i)
        }
        if !AXIsProcessTrusted() { add("Turn on Accessibility access…", #selector(showWelcome)); menu.addItem(.separator()) }
        let due = Store.shared.due().count
        add(due > 0 ? "Practice (\(due) due)" : "Practice", #selector(practice))
        add("My slips", #selector(slips))
        let top = Store.shared.habits().filter { $0.isRegular && !$0.muted }.prefix(3)
        if !top.isEmpty {
            menu.addItem(.separator()); add("Your usual suspects", nil)
            for h in top { add("   \(h.title)  ×\(h.total)", nil) }
        }
        menu.addItem(.separator())
        if let a = NSWorkspace.shared.frontmostApplication, let id = a.bundleIdentifier, a.processIdentifier != getpid() {
            let i = NSMenuItem(title: "Check my writing in \(a.localizedName ?? id)", action: #selector(toggleApp(_:)), keyEquivalent: "")
            i.target = self; i.representedObject = id; i.state = Prefs.skipped.contains(id) ? .off : .on; menu.addItem(i)
        }
        add("Pause", #selector(pause), on: Prefs.paused)
        add("Settings…", #selector(settings))
        if Links.coffee != nil { add("Buy me a coffee", #selector(coffee)) }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit OpenCorrect", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @objc private func showWelcome() {
        if welcome == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: WelcomeView { [weak self] in self?.welcome?.close() }))
            w.styleMask = [.titled, .closable]; w.title = "Welcome to OpenCorrect"; w.isReleasedWhenClosed = false; w.center()
            welcome = w
        }
        NSApp.activate(ignoringOtherApps: true)
        welcome?.makeKeyAndOrderFront(nil)
    }
    @objc private func coffee() { if let u = Links.coffee { NSWorkspace.shared.open(u) } }
    @objc private func practice() { open(0) }
    @objc private func slips() { open(1) }
    @objc private func settings() { open(2) }
    @objc private func pause() { Prefs.paused.toggle(); Watcher.shared.refreshAfterSettingsChange(); updateIcon() }
    @objc private func toggleApp(_ i: NSMenuItem) {
        guard let id = i.representedObject as? String else { return }
        if Prefs.skipped.contains(id) { Prefs.skipped.removeAll { $0 == id } } else { Prefs.skipped.append(id) }
        Watcher.shared.refreshAfterSettingsChange()
    }
    private func open(_ tab: Int) {
        if window == nil {
            window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
            window?.title = "OpenCorrect"; window?.isReleasedWhenClosed = false
        }
        window?.contentView = NSHostingView(rootView: MainView(tab: tab))
        window?.setContentSize(NSSize(width: 540, height: 520))
        if window?.isVisible != true { window?.center() }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
    func applicationShouldHandleReopen(_ s: NSApplication, hasVisibleWindows: Bool) -> Bool { open(0); return true }
}

if CommandLine.arguments.contains("--selftest") { selfTest(); exit(0) }
if let i = CommandLine.arguments.firstIndex(of: "--lint") { lintFiles(Array(CommandLine.arguments[(i + 1)...])); exit(0) }
if let i = CommandLine.arguments.firstIndex(of: "--snapshots") { snapshots(CommandLine.arguments[i + 1]); exit(0) }
let app = NSApplication.shared
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
