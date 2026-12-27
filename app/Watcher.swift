import AppKit
import ApplicationServices

// MARK: small AX helpers
func axGet(_ e: AXUIElement, _ a: String) -> CFTypeRef? {
    var v: CFTypeRef?
    return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil
}
func axString(_ e: AXUIElement, _ a: String) -> String? { axGet(e, a) as? String }
func axElement(_ e: AXUIElement, _ a: String) -> AXUIElement? {
    guard let v = axGet(e, a), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
    return (v as! AXUIElement)
}
func axRange(_ e: AXUIElement, _ a: String) -> NSRange? {
    guard let v = axGet(e, a), CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
    var r = CFRange()
    return AXValueGetValue(v as! AXValue, .cfRange, &r) ? NSRange(location: r.location, length: r.length) : nil
}
func axFrame(_ e: AXUIElement) -> CGRect? {
    guard let p = axGet(e, kAXPositionAttribute), let s = axGet(e, kAXSizeAttribute),
          CFGetTypeID(p) == AXValueGetTypeID(), CFGetTypeID(s) == AXValueGetTypeID() else { return nil }
    var pt = CGPoint.zero, sz = CGSize.zero
    AXValueGetValue(p as! AXValue, .cgPoint, &pt); AXValueGetValue(s as! AXValue, .cgSize, &sz)
    return CGRect(origin: pt, size: sz)
}
func axBounds(_ e: AXUIElement, _ r: NSRange) -> CGRect? {
    var cf = CFRange(location: r.location, length: r.length)
    guard let arg = AXValueCreate(.cfRange, &cf) else { return nil }
    var v: CFTypeRef?
    guard AXUIElementCopyParameterizedAttributeValue(e, kAXBoundsForRangeParameterizedAttribute as CFString, arg, &v) == .success,
          let v, CFGetTypeID(v) == AXValueGetTypeID() else { return nil }
    var rect = CGRect.zero
    guard AXValueGetValue(v as! AXValue, .cgRect, &rect), rect.width > 1, rect.height > 4 else { return nil }
    return rect
}
func axSettable(_ e: AXUIElement, _ a: String) -> Bool {
    var b: DarwinBoolean = false
    return AXUIElementIsAttributeSettable(e, a as CFString, &b) == .success && b.boolValue
}
@discardableResult func axSelect(_ e: AXUIElement, _ r: NSRange) -> Bool {
    var cf = CFRange(location: r.location, length: r.length)
    guard let v = AXValueCreate(.cfRange, &cf) else { return false }
    return AXUIElementSetAttributeValue(e, kAXSelectedTextRangeAttribute as CFString, v) == .success
}
/// AX uses a top-left origin, AppKit a bottom-left one.
func flip(_ r: CGRect) -> CGRect {
    let h = NSScreen.screens.first?.frame.height ?? 0
    return CGRect(x: r.minX, y: h - r.maxY, width: r.width, height: r.height)
}

let debugOn = ProcessInfo.processInfo.environment["OPENCORRECT_DEBUG"] != nil
func dbg(_ s: @autoclosure () -> String) { if debugOn { FileHandle.standardError.write((s() + "\n").data(using: .utf8)!) } }

/// Watches whichever text field has focus, in any app.
final class Watcher {
    static let shared = Watcher()
    private var observer: AXObserver?
    private var appElement: AXUIElement?
    private(set) var pid: pid_t = 0
    private(set) var bundleID = ""
    private(set) var appName = ""
    private var field: AXUIElement?
    private var tracker: Tracker?
    private var firstCheck = true
    private(set) var slips: [Slip] = []
    private var checkedText = ""
    private var generation = 0
    private var checkTimer: Timer?, settleTimer: Timer?, layoutTimer: Timer?
    private var monitors: [Any] = []
    private let maxChars = 60_000

    func start() {
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] n in
            if let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication { self?.attach(app) }
        }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Overlay.shared.hide(); self?.relayoutSoon(0.4)
        }
        // Only used as a "something happened" pulse for apps that don't send AX notifications.
        // Which key was pressed is never looked at.
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .leftMouseUp], handler: { [weak self] e in
            let click = e.type == .leftMouseUp
            if let self, !click, self.field == nil, self.appElement != nil { self.blindKeys += 1 }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { self?.pulse(click: click) }
        }) { monitors.append(m) }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.scrollWheel], handler: { [weak self] _ in
            guard let self, !self.slips.isEmpty else { return }
            Overlay.shared.hide(); self.relayoutSoon(0.18)
        }) { monitors.append(m) }
        // Safety net for dictation, menu paste and apps with flaky notifications. Sleeps when you're idle.
        let poll = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self, self.appElement != nil else { return }
            let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
            if idle < 6 { self.refocus(); self.readText() }
        }
        poll.tolerance = 0.4
        if let app = NSWorkspace.shared.frontmostApplication { attach(app) }
    }

    func refreshAfterSettingsChange() {
        detachField(log: false)
        if let app = NSWorkspace.shared.frontmostApplication, app.processIdentifier != getpid() { pid = 0; attach(app) }
    }

    private func attach(_ app: NSRunningApplication) {
        guard app.processIdentifier != pid else { return }
        detachField(log: true)
        if let o = observer { CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(o), .defaultMode) }
        observer = nil; appElement = nil
        blindKeys = 0
        pid = app.processIdentifier; bundleID = app.bundleIdentifier ?? ""; appName = app.localizedName ?? ""
        guard pid != getpid(), !Prefs.paused, !Prefs.skipped.contains(bundleID) else { return }

        let el = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(el, 0.25)
        appElement = el
        // Chromium and Electron keep their accessibility tree off until something asks for it
        chromium = Watcher.isChromium(app)
        wake(el)
        var obs: AXObserver?
        let cb: AXObserverCallback = { _, element, note, _ in Watcher.shared.notified(note as String, element) }
        guard AXObserverCreate(pid, cb, &obs) == .success, let obs else { return }
        observer = obs
        for n in [kAXFocusedUIElementChangedNotification, kAXFocusedWindowChangedNotification, kAXWindowMovedNotification,
                  kAXWindowResizedNotification, kAXWindowMiniaturizedNotification] {
            AXObserverAddNotification(obs, el, n as CFString, nil)
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .defaultMode)
        refocus()
        if chromium { for t in [0.3, 0.7, 1.3, 2.2] { let p = pid; DispatchQueue.main.asyncAfter(deadline: .now() + t) { if self.pid == p, self.field == nil { self.refocus() } } } }
    }

    /// Keys pressed while the app hadn't exposed its text field yet
    private var blindKeys = 0
    private var chromium = false, lastWake = 0.0
    private func wake(_ el: AXUIElement) {
        lastWake = CFAbsoluteTimeGetCurrent()
        if AXUIElementSetAttributeValue(el, "AXManualAccessibility" as CFString, kCFBooleanTrue) != .success, chromium {
            AXUIElementSetAttributeValue(el, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
            // Chrome builds its tree when someone walks it, and drops it again when nobody does
            if let w = axElement(el, kAXFocusedWindowAttribute) {
                var level = [w]
                for _ in 0..<5 { level = level.prefix(8).flatMap { (axGet($0, kAXChildrenAttribute) as? [AXUIElement]) ?? [] }; _ = level.prefix(8).map { axString($0, kAXRoleAttribute) } }
            }
        }
    }

    private static func isChromium(_ app: NSRunningApplication) -> Bool {
        guard let f = app.bundleURL?.appendingPathComponent("Contents/Frameworks"),
              let items = try? FileManager.default.contentsOfDirectory(atPath: f.path) else { return false }
        return items.contains { $0.contains("Chrom") || $0.contains("Electron") || $0.contains("Brave") || $0.contains("Edge") || $0.contains("Arc") }
    }

    private func notified(_ note: String, _ el: AXUIElement) {
        switch note {
        case kAXFocusedUIElementChangedNotification, kAXFocusedWindowChangedNotification: refocus()
        case kAXValueChangedNotification: readText()
        case kAXSelectedTextChangedNotification: break
        case kAXUIElementDestroyedNotification:
            dbg("destroyed"); detachField(log: true); DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.refocus() }
        default: Overlay.shared.hide(); relayoutSoon(0.2)
        }
    }

    private func pulse(click: Bool) {
        guard appElement != nil else { return }
        if field == nil || click { refocus() }
        readText()
    }

    private func refocus() {
        guard let appElement else { return }
        let el = axElement(appElement, kAXFocusedUIElementAttribute)
        if debugOn { var v: CFTypeRef?; let r = AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &v)
            dbg("refocus pid \(pid) err \(r.rawValue) -> \(el.flatMap { axString($0, kAXRoleAttribute) } ?? "nil")") }
        if el == nil, chromium, CFAbsoluteTimeGetCurrent() - lastWake > 0.5 {
            wake(appElement); DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { if self.field == nil { self.refocus() } }
        }
        if let el, let field, CFEqual(el, field) { return }
        detachField(log: true)
        guard let el, eligible(el) else { return }
        field = el; tracker = Tracker(app: appName); firstCheck = true; checkedText = "\u{0}"
        AXUIElementSetMessagingTimeout(el, 0.25)
        if let observer {
            for n in [kAXValueChangedNotification, kAXUIElementDestroyedNotification] { AXObserverAddNotification(observer, el, n as CFString, nil) }
        }
        dbg("focus \(appName) \(axString(el, kAXRoleAttribute) ?? "?")")
        readText()
    }

    private func eligible(_ el: AXUIElement) -> Bool {
        let role = axString(el, kAXRoleAttribute) ?? "", sub = axString(el, kAXSubroleAttribute) ?? ""
        guard [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole].contains(role) else { return false }
        // never touch passwords, and searches aren't writing
        if sub == kAXSecureTextFieldSubrole || sub == kAXSearchFieldSubrole { return false }
        guard axSettable(el, kAXValueAttribute) || axSettable(el, kAXSelectedTextRangeAttribute) else { return false }
        if role != kAXTextAreaRole {
            let hint = ((axString(el, kAXDescriptionAttribute) ?? "") + " " + (axString(el, kAXTitleAttribute) ?? "") + " " +
                        (axString(el, kAXPlaceholderValueAttribute) ?? "")).lowercased()
            if ["address", "search", "url", "email", "e-mail", "user", "password", "card", "phone", "zip", "code"].contains(where: hint.contains) { return false }
        }
        return true
    }

    private func detachField(log: Bool) {
        checkTimer?.invalidate(); settleTimer?.invalidate(); layoutTimer?.invalidate()
        if let field, let observer {
            for n in [kAXValueChangedNotification, kAXUIElementDestroyedNotification] { AXObserverRemoveNotification(observer, field, n as CFString) }
        }
        if log, let t = tracker, !firstCheck { finalize(t, text: t.text, reset: false) }
        generation += 1
        field = nil; tracker = nil; slips = []; hiddenOnce = []
        Overlay.shared.hide(); Card.shared.close()
    }

    private func filtered(_ s: [Slip]) -> [Slip] { s.filter { Prefs.on($0.group) && !Store.shared.isIgnored($0) && !hiddenOnce.contains($0.rule + "|" + $0.wrong) } }

    private func finalize(_ t: Tracker, text: String, reset: Bool) {
        guard !text.isEmpty, text.utf16.count <= maxChars else { if reset { t.reset() }; return }
        Checker.shared.check(text) { all in
            t.finish(slips: self.filtered(all), checked: text)
            if reset { t.reset() }
        }
    }

    private func readText() {
        guard let field, let tracker else { return }
        if let n = axGet(field, kAXNumberOfCharactersAttribute) as? Int, n > maxChars { slips = []; Overlay.shared.hide(); return }
        guard let text = axString(field, kAXValueAttribute) else {
            // the app threw this element away (Chrome rebuilds its tree a lot): find the live one
            dbg("field went stale"); detachField(log: true); DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.refocus() }
            return
        }
        dbg("read \(text.utf16.count)")
        if text == tracker.text, !firstCheck { return }
        if let sent = tracker.textChanged(to: text) { finalize(tracker, text: sent, reset: true) }
        let isFirst = firstCheck
        if firstCheck {
            // Baseline = what the field held the moment we saw it. Never debounced, so typing straight
            // away can't leak into it. Text that appears after typing blind is the user's own.
            firstCheck = false
            let typedBlind = blindKeys > 0 && blindKeys * 10 >= text.utf16.count * 7
            blindKeys = 0
            if !typedBlind { Checker.shared.check(text) { all in tracker.update(slips: self.filtered(all), checked: text, caret: 0, first: true) } }
        }
        // old underlines would be in the wrong place now
        Card.shared.close()
        slips = survivors(of: slips, old: checkedText, new: text)
        checkTimer?.invalidate()
        checkTimer = Timer.scheduledTimer(withTimeInterval: isFirst ? 0.05 : 0.22, repeats: false) { [weak self] _ in self?.runCheck() }
    }

    /// Between a keystroke and the next check, keep slips that sit before the edit.
    private func survivors(of s: [Slip], old: String, new: String) -> [Slip] {
        let common = old.commonPrefix(with: new, options: .literal).utf16.count
        return s.filter { NSMaxRange($0.range) < common }
    }

    private func runCheck() {
        guard let field, let tracker else { return }
        generation += 1
        let gen = generation, text = tracker.text, t0 = CFAbsoluteTimeGetCurrent()
        Checker.shared.check(text) { [weak self] all in
            guard let self, gen == self.generation else { return }
            let caret = axRange(field, kAXSelectedTextRangeAttribute)?.location
            let mine = self.filtered(all)
            tracker.update(slips: mine, checked: text, caret: caret ?? text.utf16.count, first: false)
            self.checkedText = text
            // don't underline the word that's still being typed
            self.slips = mine.filter { s in caret.map { !($0 == NSMaxRange(s.range) && $0 == text.utf16.count) } ?? true }
            dbg("check \(text.utf16.count) chars, \(mine.count) slips, \(Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)) ms")
            self.layout()
            self.settleTimer?.invalidate()
            if tracker.hasPending || self.slips.count != mine.count {
                self.settleTimer = Timer.scheduledTimer(withTimeInterval: Tracker.settle + 0.1, repeats: false) { [weak self] _ in self?.runCheck() }
            }
        }
    }

    private func relayoutSoon(_ t: Double) {
        layoutTimer?.invalidate()
        layoutTimer = Timer.scheduledTimer(withTimeInterval: t, repeats: false) { [weak self] _ in self?.layout() }
    }

    private func layout() {
        guard let field, checkedText.utf16.count >= 12 || !slips.isEmpty, let frame = axFrame(field) else { Overlay.shared.hide(); return }
        var clip = frame
        if let win = axElement(field, kAXWindowAttribute), let wf = axFrame(win) { clip = clip.intersection(wf) }
        // a web text box can be taller than the page it scrolls in
        var p = axElement(field, kAXParentAttribute), hops = 0
        while let e = p, hops < 12 {
            let role = axString(e, kAXRoleAttribute)
            if role == kAXScrollAreaRole, let f = axFrame(e) { clip = clip.intersection(f) }
            if role == kAXWindowRole { break }
            p = axElement(e, kAXParentAttribute); hops += 1
        }
        guard !clip.isNull, clip.width > 20, clip.height > 8 else { Overlay.shared.hide(); return }
        let t0 = CFAbsoluteTimeGetCurrent()
        let ns = checkedText as NSString
        var marks: [Overlay.Mark] = []
        var nodes: [(AXUIElement, NSRange)]?   // rich web editors only answer for their individual text nodes
        func bounds(_ r: NSRange) -> CGRect? {
            if nodes == nil, let b = axBounds(field, r) { return b }
            if nodes == nil { nodes = self.textNodes(of: field, in: ns, deadline: t0 + 0.12) }
            guard let (el, nr) = nodes!.first(where: { NSLocationInRange(r.location, $0.1) }) else { return nil }
            return axBounds(el, NSRange(location: r.location - nr.location, length: min(r.length, NSMaxRange(nr) - r.location)))
        }
        for (i, s) in slips.prefix(80).enumerated() {
            if CFAbsoluteTimeGetCurrent() - t0 > 0.15 { break }   // slow app: the badge still lists everything
            guard let b = bounds(s.range) else { continue }
            var rects = [b]
            if b.height > 44, s.wrong.contains(" ") {   // wrapped onto two lines: underline word by word
                rects = []
                ns.enumerateSubstrings(in: s.range, options: .byWords) { _, r, _, _ in if let w = bounds(r) { rects.append(w) } }
            }
            for r in rects where clip.insetBy(dx: -2, dy: -2).contains(CGPoint(x: r.midX, y: r.maxY - 1)) && r.height < 120 {
                marks.append(.init(rect: flip(r), index: i))
            }
        }
        dbg("layout \(marks.count)/\(slips.count) underlines in \(Int((CFAbsoluteTimeGetCurrent() - t0) * 1000)) ms \(marks.first.map { "\($0.rect)" } ?? "")")
        Overlay.shared.show(marks: marks, slips: slips, field: flip(clip))
        if reopenReview { reopenReview = false; if !slips.isEmpty { Overlay.shared.openReview() } }
    }

    private func textNodes(of root: AXUIElement, in ns: NSString, deadline: Double) -> [(AXUIElement, NSRange)] {
        var out: [(AXUIElement, NSRange)] = [], pos = 0
        func walk(_ e: AXUIElement, _ depth: Int) {
            guard depth < 12, out.count < 600, CFAbsoluteTimeGetCurrent() < deadline else { return }
            for c in (axGet(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] {
                if axString(c, kAXRoleAttribute) == kAXStaticTextRole, let v = axString(c, kAXValueAttribute), !v.isEmpty {
                    let f = ns.range(of: v, options: .literal, range: NSRange(location: pos, length: ns.length - pos))
                    if f.location != NSNotFound { out.append((c, f)); pos = NSMaxRange(f) }
                } else { walk(c, depth + 1) }
            }
        }
        walk(root, 0)
        return out
    }

    private var reopenReview = false
    /// A few words either side, so the card can show the fix in place.
    func context(of s: Slip) -> (String, String) {
        let ns = checkedText as NSString
        guard NSMaxRange(s.range) <= ns.length else { return ("", "") }
        let para = ns.paragraphRange(for: s.range)
        let before = ns.substring(with: NSRange(location: para.location, length: s.range.location - para.location))
        let after = ns.substring(with: NSRange(location: NSMaxRange(s.range), length: max(0, NSMaxRange(para) - NSMaxRange(s.range)))).trimmingCharacters(in: .newlines)
        func clip(_ t: String, tail: Bool) -> String {
            let w = t.split(separator: " ", omittingEmptySubsequences: false)
            guard w.count > 5 else { return t }
            return tail ? "…" + w.suffix(5).joined(separator: " ") : w.prefix(5).joined(separator: " ") + "…"
        }
        return (clip(before, tail: true), clip(after, tail: false))
    }
    func applyAll(pass: Int = 1) {
        // back to front, so earlier ranges stay valid
        let todo = slips.filter { !$0.fixes.isEmpty }.sorted { $0.range.location > $1.range.location }
        let here = tracker
        func step(_ i: Int) {
            if i < todo.count { apply(todo[i], fix: todo[i].fixes[0]) { step(i + 1) }; return }
            // two fixes can overlap ("monday ,"); the second shows up once the first is in
            guard pass < 3, !todo.isEmpty else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { if self.tracker === here { self.applyAll(pass: pass + 1) } }
        }
        step(0)
    }

    // MARK: actions from the card
    func apply(_ s: Slip, fix: String, review: Bool = false, then: (() -> Void)? = nil) {
        guard let field, let tracker, let now = axString(field, kAXValueAttribute) else { return }
        reopenReview = review
        let ns = now as NSString
        guard NSMaxRange(s.range) <= ns.length, ns.substring(with: s.range) == s.wrong else { readText(); return }
        var range = s.range
        if fix.isEmpty {   // removing a word: take the space in front of it too
            if range.location > 0, ns.character(at: range.location - 1) == 32 { range.location -= 1; range.length += 1 }
        }
        let caret = axRange(field, kAXSelectedTextRangeAttribute)
        let want = ns.replacingCharacters(in: range, with: fix)
        guard axSelect(field, range) else { NSSound.beep(); return }
        tracker.applied(s, fix: fix, in: checkedText)

        func restoreCaret() {
            guard let caret, caret.location >= NSMaxRange(range) else { return }
            axSelect(field, NSRange(location: caret.location + fix.utf16.count - range.length, length: caret.length))
        }
        func same(_ a: String?) -> Bool { a?.replacingOccurrences(of: "\u{a0}", with: " ") == want.replacingOccurrences(of: "\u{a0}", with: " ") }
        let target = ns.substring(with: range)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            // make sure the app selected what we asked for before changing anything
            guard axString(field, kAXSelectedTextAttribute) == target else {
                dbg("apply: selection mismatch \(axString(field, kAXSelectedTextAttribute) ?? "nil")")
                if let caret { axSelect(field, caret) }
                NSSound.beep(); return
            }
            var done = false
            if !self.chromium, axSettable(field, kAXSelectedTextAttribute) {   // Chromium applies it late, so typing is safer
                AXUIElementSetAttributeValue(field, kAXSelectedTextAttribute as CFString, fix as CFString)
                done = same(axString(field, kAXValueAttribute))
            }
            if !done, axString(field, kAXValueAttribute) == now { self.type(fix); dbg("apply: typed") } else { dbg("apply: AX") }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { restoreCaret(); self.readText(); then?() }
        }
    }

    /// For apps that won't take text over AX (web pages mostly): type over the selection.
    private func type(_ s: String) {
        let src = CGEventSource(stateID: .privateState)
        if s.isEmpty {
            for down in [true, false] { CGEvent(keyboardEventSource: src, virtualKey: 51, keyDown: down)?.postToPid(pid) }
            return
        }
        let u = Array(s.utf16)
        for down in [true, false] {
            guard let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down) else { continue }
            e.flags = []
            e.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u)
            e.postToPid(pid)
        }
    }

    func ignoreOnce(_ s: Slip) { tracker?.dismissed(s, in: checkedText); hideLocally(s) }
    func ignoreAlways(_ s: Slip) {
        tracker?.dismissed(s, in: checkedText)
        Store.shared.ignore(s.isSpelling ? "w:" + s.wrong.lowercased() : "r:" + s.rule)
        runCheck()
    }
    private var hiddenOnce = Set<String>()
    private func hideLocally(_ s: Slip) { hiddenOnce.insert(s.rule + "|" + s.wrong); slips.removeAll { $0 == s }; layout() }
}
