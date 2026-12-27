import Foundation
import SQLite3

struct Habit: Identifiable {
    var key: String, type: String, title: String, lesson: String
    var box: Int, due: Double, muted: Bool
    var total: Int, recent: Int, last: Double
    var id: String { key }
    var mastered: Bool { box >= Store.intervals.count - 1 }
    var isRegular: Bool { total >= 2 }
}

struct Event { var wrong: String, right: String, sentence: String, offset: Int, ts: Double, rule: String }

private let TRANSIENT = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

/// Everything lives in one SQLite file on this Mac. Main thread only.
final class Store: ObservableObject {
    static let shared = Store()
    static let day = 86400.0
    static let intervals: [Double] = [0, 1, 3, 7, 14, 30]   // days until a habit comes back, by box
    let dir: URL
    private var db: OpaquePointer?
    @Published var revision = 0

    init() {
        if let p = ProcessInfo.processInfo.environment["OPENCORRECT_DATA"] { dir = URL(fileURLWithPath: p) }
        else { dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("OpenCorrect") }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        sqlite3_open(dir.appendingPathComponent("slips.db").path, &db)
        run("PRAGMA journal_mode=WAL"); run("PRAGMA synchronous=NORMAL")
        run("""
        CREATE TABLE IF NOT EXISTS events(id INTEGER PRIMARY KEY, ts REAL, habit TEXT, rule TEXT, wrong TEXT, right TEXT, sentence TEXT, offset INT, app TEXT)
        """)
        run("CREATE INDEX IF NOT EXISTS ev_habit ON events(habit, ts)")
        run("CREATE TABLE IF NOT EXISTS habits(key TEXT PRIMARY KEY, type TEXT, title TEXT, lesson TEXT, box INT DEFAULT 0, due REAL DEFAULT 0, muted INT DEFAULT 0)")
        run("CREATE TABLE IF NOT EXISTS days(day TEXT PRIMARY KEY, chars INT DEFAULT 0, slips INT DEFAULT 0, drills INT DEFAULT 0, right INT DEFAULT 0)")
        run("CREATE TABLE IF NOT EXISTS ignored(what TEXT PRIMARY KEY)")
        rows("SELECT what FROM ignored") { self.ignored.insert(self.str($0, 0)) }
    }

    private(set) var ignored = Set<String>()   // "w:word" or "r:Rule"

    // MARK: sqlite plumbing
    private func prepare(_ sql: String, _ args: [Any]) -> OpaquePointer? {
        var st: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &st, nil) == SQLITE_OK else { NSLog("sql: %s", sqlite3_errmsg(db)); return nil }
        for (i, a) in args.enumerated() {
            let n = Int32(i + 1)
            switch a {
            case let v as Int: sqlite3_bind_int64(st, n, Int64(v))
            case let v as Double: sqlite3_bind_double(st, n, v)
            case let v as String: sqlite3_bind_text(st, n, v, -1, TRANSIENT)
            default: sqlite3_bind_null(st, n)
            }
        }
        return st
    }
    @discardableResult private func run(_ sql: String, _ args: Any...) -> Int {
        guard let st = prepare(sql, args) else { return 0 }
        sqlite3_step(st); sqlite3_finalize(st)
        return Int(sqlite3_last_insert_rowid(db))
    }
    private func rows(_ sql: String, _ args: Any..., each: (OpaquePointer) -> Void) {
        guard let st = prepare(sql, args) else { return }
        while sqlite3_step(st) == SQLITE_ROW { each(st) }
        sqlite3_finalize(st)
    }
    private func str(_ st: OpaquePointer, _ i: Int32) -> String { sqlite3_column_text(st, i).map { String(cString: $0) } ?? "" }

    static func dayKey(_ t: Double = Date().timeIntervalSince1970) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date(timeIntervalSince1970: t))
    }
    private func bump(_ col: String, _ n: Int, at t: Double = Date().timeIntervalSince1970) {
        run("INSERT INTO days(day, \(col)) VALUES(?, ?) ON CONFLICT(day) DO UPDATE SET \(col) = \(col) + excluded.\(col)", Store.dayKey(t), n)
    }

    // MARK: recording
    func addTyped(chars: Int) { bump("chars", chars) }

    /// Returns the event's row id.
    @discardableResult
    func record(_ s: Slip, right: String?, sentence: String, offset: Int, app: String, at t: Double = Date().timeIntervalSince1970) -> Int {
        let h = HabitID.of(s, right: right)
        run("INSERT OR IGNORE INTO habits(key, type, title, lesson) VALUES(?,?,?,?)", h.key, h.type, h.title, lesson(for: s, habit: h))
        // making the mistake for real is the only test that counts, so it goes back to the start
        run("UPDATE habits SET box = 0, due = ? WHERE key = ?", t, h.key)
        let id = run("INSERT INTO events(ts, habit, rule, wrong, right, sentence, offset, app) VALUES(?,?,?,?,?,?,?,?)",
                     t, h.key, s.rule, s.wrong, right ?? s.fixes.first ?? "", sentence, offset, app)
        bump("slips", 1, at: t)
        revision += 1
        return id
    }

    /// The user picked a fix, so now we know what they meant.
    func confirm(event id: Int, slip: Slip, right: String) {
        let h = HabitID.of(slip, right: right)
        run("INSERT OR IGNORE INTO habits(key, type, title, lesson, due) VALUES(?,?,?,?,?)", h.key, h.type, h.title,
            lesson(for: slip, habit: h), Date().timeIntervalSince1970)
        run("UPDATE events SET right = ?, habit = ? WHERE id = ?", right, h.key, id)
        revision += 1
    }

    /// It wasn't a mistake after all.
    func retract(event id: Int) {
        var ts = 0.0
        rows("SELECT ts FROM events WHERE id = ?", id) { ts = sqlite3_column_double($0, 0) }
        guard ts > 0 else { return }
        run("DELETE FROM events WHERE id = ?", id)
        bump("slips", -1, at: ts)
        revision += 1
    }

    func ignore(_ what: String) {
        ignored.insert(what); run("INSERT OR IGNORE INTO ignored VALUES(?)", what)
        if what.hasPrefix("w:") {
            run("DELETE FROM events WHERE rule = 'SpellCheck' AND lower(wrong) = ?", String(what.dropFirst(2)))
        } else { run("DELETE FROM events WHERE rule = ?", String(what.dropFirst(2))) }
        revision += 1
    }
    func unignore(_ what: String) { ignored.remove(what); run("DELETE FROM ignored WHERE what = ?", what); revision += 1 }
    func isIgnored(_ s: Slip) -> Bool { ignored.contains(s.isSpelling ? "w:" + s.wrong.lowercased() : "r:" + s.rule) }

    // MARK: reading
    func habits() -> [Habit] {
        var out: [Habit] = []
        let cut = Date().timeIntervalSince1970 - 30 * Store.day
        rows("""
        SELECT h.key, h.type, h.title, h.lesson, h.box, h.due, h.muted, COUNT(e.id), SUM(e.ts > ?), MAX(e.ts)
        FROM habits h JOIN events e ON e.habit = h.key GROUP BY h.key ORDER BY 9 DESC, 8 DESC, 10 DESC
        """, cut) { st in
            out.append(Habit(key: str(st, 0), type: str(st, 1), title: str(st, 2), lesson: str(st, 3),
                             box: Int(sqlite3_column_int(st, 4)), due: sqlite3_column_double(st, 5), muted: sqlite3_column_int(st, 6) != 0,
                             total: Int(sqlite3_column_int(st, 7)), recent: Int(sqlite3_column_int(st, 8)), last: sqlite3_column_double(st, 9)))
        }
        return out
    }
    func count(habit key: String) -> Int {
        var n = 0; rows("SELECT COUNT(*) FROM events WHERE habit = ?", key) { n = Int(sqlite3_column_int($0, 0)) }; return n
    }
    func events(habit key: String, limit: Int = 12) -> [Event] {
        var out: [Event] = []
        rows("SELECT wrong, right, sentence, offset, ts, rule FROM events WHERE habit = ? ORDER BY ts DESC LIMIT ?", key, limit) { st in
            out.append(Event(wrong: str(st, 0), right: str(st, 1), sentence: str(st, 2), offset: Int(sqlite3_column_int(st, 3)),
                             ts: sqlite3_column_double(st, 4), rule: str(st, 5)))
        }
        return out
    }
    /// Regular mistakes that are ready to drill.
    func due(now: Double = Date().timeIntervalSince1970) -> [Habit] {
        habits().filter { $0.isRegular && !$0.muted && $0.due <= now && Drill.canDrill($0) }
    }
    /// (label, words typed, slips) for each of the last `n` weeks, oldest first.
    func weeks(_ n: Int = 8) -> [(start: Date, words: Int, slips: Int)] {
        var byDay: [String: (Int, Int)] = [:]
        rows("SELECT day, chars, slips FROM days") { byDay[str($0, 0)] = (Int(sqlite3_column_int($0, 1)), Int(sqlite3_column_int($0, 2))) }
        let today = Calendar.current.startOfDay(for: Date())
        return (0..<n).reversed().map { w in
            var c = 0, s = 0
            for d in 0..<7 {
                let date = Calendar.current.date(byAdding: .day, value: -(w * 7 + d), to: today)!
                if let v = byDay[Store.dayKey(date.timeIntervalSince1970 + 3600 * 12)] { c += v.0; s += v.1 }
            }
            return (Calendar.current.date(byAdding: .day, value: -(w * 7 + 6), to: today)!, c / 5, max(0, s))
        }
    }

    // MARK: practice
    func graded(_ key: String, passed: Bool, questions: Int, right: Int) {
        var box = 0
        rows("SELECT box FROM habits WHERE key = ?", key) { box = Int(sqlite3_column_int($0, 0)) }
        box = passed ? min(box + 1, Store.intervals.count - 1) : max(box - 1, 0)
        let wait = passed ? Store.intervals[box] * Store.day : 4 * 3600
        run("UPDATE habits SET box = ?, due = ? WHERE key = ?", box, Date().timeIntervalSince1970 + wait, key)
        bump("drills", questions); bump("right", right)
        revision += 1
    }
    func mute(_ key: String, _ on: Bool) { run("UPDATE habits SET muted = ? WHERE key = ?", on ? 1 : 0, key); revision += 1 }
    func forget(_ key: String) { run("DELETE FROM events WHERE habit = ?", key); run("DELETE FROM habits WHERE key = ?", key); revision += 1 }
    func scrubSentences() { run("UPDATE events SET sentence = ''"); revision += 1 }
    func eraseAll() { for t in ["events", "habits", "days", "ignored"] { run("DELETE FROM \(t)") }; ignored = []; run("VACUUM"); revision += 1 }
    func seedTyped(chars: Int, at t: Double) { bump("chars", chars, at: t) }
}

enum Prefs {
    static let d = ProcessInfo.processInfo.environment["OPENCORRECT_DATA"] != nil ? UserDefaults(suiteName: "io.github.mattiasrup-del.opencorrect.test")! : UserDefaults.standard
    static func on(_ g: CheckGroup) -> Bool { d.object(forKey: "group." + g.rawValue) as? Bool ?? g.defaultOn }
    static func set(_ g: CheckGroup, _ v: Bool) { d.set(v, forKey: "group." + g.rawValue) }
    static var paused: Bool { get { d.bool(forKey: "paused") } set { d.set(newValue, forKey: "paused") } }
    static var keepSentences: Bool { get { d.object(forKey: "keepSentences") as? Bool ?? true } set { d.set(newValue, forKey: "keepSentences") } }
    static let defaultSkip = ["com.apple.Terminal", "com.googlecode.iterm2", "com.mitchellh.ghostty", "dev.warp.Warp-Stable", "net.kovidgoyal.kitty",
        "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92", "com.apple.dt.Xcode", "com.sublimetext.4", "dev.zed.Zed", "com.jetbrains.intellij", "com.jetbrains.pycharm", "com.google.android.studio",
        "com.1password.1password", "com.bitwarden.desktop", "org.keepassxc.keepassxc", "com.apple.keychainaccess", "com.apple.Passwords", "com.apple.systempreferences",
        "com.apple.finder", "com.apple.Spotlight", "com.apple.loginwindow", "com.apple.SecurityAgent"]
    static var skipped: [String] { get { d.stringArray(forKey: "skip") ?? defaultSkip } set { d.set(newValue, forKey: "skip") } }
}
