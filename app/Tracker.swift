import Foundation

/// Follows one text field and decides which slips are really the user's.
/// Not logged: text that was already there, pasted text, the word still being typed,
/// and anything fixed within a couple of seconds.
final class Tracker {
    let app: String
    private(set) var text = ""
    private var started = false
    private var foreign = Set<String>()          // slips we saw that the user didn't type
    private var firstSeen: [String: Double] = [:]
    private var logged: [String: Int] = [:]      // id -> event row
    private var pending: [String: (Slip, String, Int)] = [:]
    private var pasteUntilChecked = false
    static let settle = 2.5

    init(app: String) { self.app = app }

    /// "2nd `recieved` in this field". Counting occurrences survives edits elsewhere in the text,
    /// which neighboring-text fingerprints don't.
    private static func ids(_ slips: [Slip]) -> [String] {
        var n: [String: Int] = [:]
        return slips.map { let k = $0.rule + "|" + $0.wrong; n[k, default: 0] += 1; return k + "|\(n[k]!)" }
    }
    private var lastSlips: [Slip] = []
    private func id(_ s: Slip) -> String? { lastSlips.firstIndex(of: s).map { Tracker.ids(lastSlips)[$0] } }

    static func sentence(around r: NSRange, in ns: NSString) -> (String, Int) {
        var a = r.location, b = NSMaxRange(r)
        func stop(_ i: Int) -> Bool {
            let c = ns.character(at: i)
            if c == 10 || c == 13 { return true }
            return (c == 46 || c == 33 || c == 63) && (i + 1 >= ns.length || [32, 10, 13].contains(ns.character(at: i + 1)))
        }
        while a > 0, r.location - a < 140, !stop(a - 1) { a -= 1 }
        while b < ns.length, b - NSMaxRange(r) < 140 { let end = stop(b); if end, [10, 13].contains(ns.character(at: b)) { break }; b += 1; if end { break } }
        while a < r.location, ns.character(at: a) == 32 { a += 1 }
        let safe = ns.rangeOfComposedCharacterSequences(for: NSRange(location: a, length: b - a))
        return (ns.substring(with: safe), r.location - safe.location)
    }

    /// Step 1: the field's text changed. Returns the old text if it was just cleared (message sent).
    func textChanged(to new: String) -> String? {
        defer { text = new; started = true }
        guard started else { return nil }
        let delta = new.utf16.count - text.utf16.count
        if delta > 40 { pasteUntilChecked = true }
        else if delta > 0 { Store.shared.addTyped(chars: delta) }
        if text.utf16.count > 3, new.utf16.count < 2 || delta < -text.utf16.count * 3 / 4 { return text }
        return nil
    }

    /// Step 2: the checker came back for `checked`. `caret` is nil when the field is done with.
    func update(slips: [Slip], checked: String, caret: Int?, now: Double = Date().timeIntervalSince1970, first: Bool) {
        let ns = checked as NSString
        var present = Set<String>()
        let paste = pasteUntilChecked; pasteUntilChecked = false
        lastSlips = slips
        // fixed ones free up their slot, so making the same mistake again later counts again
        let ids = Tracker.ids(slips), live = Set(ids)
        logged = logged.filter { live.contains($0.key) }; foreign = foreign.filter(live.contains)
        for (s, id) in zip(slips, ids) where NSMaxRange(s.range) <= ns.length {
            present.insert(id)
            if first || (paste && firstSeen[id] == nil) { foreign.insert(id) }
            if foreign.contains(id) || logged[id] != nil { continue }
            if firstSeen[id] == nil { firstSeen[id] = now }
            let (sent, off) = Tracker.sentence(around: s.range, in: ns)
            pending[id] = (s, sent, off)
            let typingHere = caret.map { $0 >= s.range.location && $0 <= NSMaxRange(s.range) } ?? false
            if caret == nil || (!typingHere && now - firstSeen[id]! >= Tracker.settle) { log(id, now) }
        }
        for id in Array(firstSeen.keys) where !present.contains(id) && logged[id] == nil { firstSeen[id] = nil; pending[id] = nil }
    }

    var hasPending: Bool { pending.contains { logged[$0.key] == nil } }

    private func log(_ id: String, _ now: Double) {
        guard let (s, sent, off) = pending.removeValue(forKey: id) else { return }
        logged[id] = Store.shared.record(s, right: nil, sentence: Prefs.keepSentences ? sent : "", offset: off, app: app, at: now)
    }

    /// Field lost focus or was sent: whatever is still wrong counts.
    func finish(slips: [Slip], checked: String) {
        update(slips: slips, checked: checked, caret: nil, first: false)
        firstSeen = [:]; pending = [:]
    }
    /// After a send the same words can be mistyped again, and that counts again.
    func reset() { logged = [:]; foreign = []; firstSeen = [:]; pending = [:] }

    func applied(_ s: Slip, fix: String, in checked: String) {
        guard let id = id(s), !foreign.contains(id) else { return }
        if pending[id] != nil { log(id, Date().timeIntervalSince1970) }   // needed the app to fix it, so it counts
        if let ev = logged[id] { Store.shared.confirm(event: ev, slip: s, right: fix) }
    }
    func dismissed(_ s: Slip, in checked: String) {
        guard let id = id(s) else { return }
        if let ev = logged[id] { Store.shared.retract(event: ev) }
        pending[id] = nil; foreign.insert(id)
    }
}
