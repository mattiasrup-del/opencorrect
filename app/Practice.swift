import AppKit
import AVFoundation
import SwiftUI

struct Question: Identifiable {
    enum Kind { case pick([String]), type, fix }
    let id = UUID()
    var habit: Habit
    var kind: Kind
    var prompt: String      // has "___" for pick/type
    var answer: String
    var original = ""       // fix: the sentence as written
    var rule = ""
    var own = false         // from the user's own writing
}

enum Drill {
    static func canDrill(_ h: Habit) -> Bool {
        h.type != "rule" || fixBank[String(h.key.dropFirst(5))] != nil || Store.shared.events(habit: h.key).contains { corrected($0) != nil }
    }

    private static func blank(_ e: Event) -> String? {
        let ns = e.sentence as NSString, r = NSRange(location: e.offset, length: e.wrong.utf16.count)
        guard !e.sentence.isEmpty, NSMaxRange(r) <= ns.length, ns.substring(with: r) == e.wrong else { return nil }
        return ns.replacingCharacters(in: r, with: "___")
    }
    static func corrected(_ e: Event) -> String? {
        guard let b = blank(e), !(e.right.isEmpty && e.rule != "RepeatedWords") else { return nil }
        return b.replacingOccurrences(of: e.right.isEmpty ? " ___" : "___", with: e.right)
    }

    static func questions(for h: Habit) -> [Question] {
        let events = Store.shared.events(habit: h.key)
        switch h.type {
        case "spell":
            // a sentence of their own if we kept one, then from sound alone
            var qs: [Question] = []
            if let e = events.first(where: { blank($0) != nil && $0.sentence.count > $0.wrong.count + 4 }), let b = blank(e) {
                qs.append(Question(habit: h, kind: .type, prompt: b, answer: h.title, own: true))
            }
            qs.append(Question(habit: h, kind: .type, prompt: "", answer: h.title))
            return qs
        case "mix":
            guard let m = mixups.first(where: { "mix:" + $0.id == h.key }) else { return [] }
            var qs = m.drills.shuffled().prefix(3).map { Question(habit: h, kind: .pick(m.words), prompt: $0.0, answer: $0.1) }
            if let e = events.first(where: { e in m.words.contains { $0.lowercased() == plainApostrophe(e.right).lowercased() } && blank(e) != nil }),
               let b = blank(e), let w = m.words.first(where: { $0.lowercased() == plainApostrophe(e.right).lowercased() }) {
                qs[qs.count - 1] = Question(habit: h, kind: .pick(m.words), prompt: b, answer: w, own: true)
            }
            return qs
        default:
            var seen = Set<String>()
            let rule = String(h.key.dropFirst(5))
            let own: [Question] = events.compactMap { e in
                guard let c = corrected(e), seen.insert(e.sentence).inserted else { return nil }
                return Question(habit: h, kind: .fix, prompt: "", answer: c, original: e.sentence, rule: e.rule, own: true)
            }.prefix(2).map { $0 }
            let bank = (fixBank[rule] ?? []).shuffled().prefix(max(0, 3 - own.count))
                .map { Question(habit: h, kind: .fix, prompt: "", answer: $0.1, original: $0.0, rule: rule) }
            return own + bank
        }
    }

    static func norm(_ s: String) -> String {
        plainApostrophe(s).lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func grade(_ q: Question, _ given: String) -> Bool {
        switch q.kind {
        case .pick: return given == q.answer
        case .type: return norm(given) == norm(q.answer)
        case .fix:
            let cased = caseSensitiveRules.contains(q.rule)
            func n(_ t: String) -> String { cased ? plainApostrophe(t).split(whereSeparator: \.isWhitespace).joined(separator: " ") : norm(t) }
            if n(given) == n(q.answer) { return true }
            // other valid fixes: roughly the same sentence, and the checker no longer objects
            let a = Set(n(q.original).split(separator: " ")), b = Set(n(given).split(separator: " "))
            guard n(given) != n(q.original), a.subtracting(b).count <= 5, b.subtracting(a).count <= 5 else { return false }
            func hits(_ t: String) -> Int { Checker.shared.blocking(t).filter { $0.rule == q.rule }.count + Checker.shared.blocking(t + "\n").filter { $0.rule == q.rule }.count }
            let before = hits(q.original)
            return before > 0 && hits(given) == 0
        }
    }
}

final class Session: ObservableObject {
    @Published var queue: [Question] = []
    @Published var at = 0
    @Published var result: Bool?
    @Published var finished = false
    private(set) var score: [String: (right: Int, total: Int)] = [:]
    private(set) var titles: [(key: String, title: String)] = []
    private let voice = AVSpeechSynthesizer()
    var current: Question? { queue.indices.contains(at) ? queue[at] : nil }

    func begin(_ habits: [Habit]) {
        var q: [Question] = []
        for h in habits.prefix(5) {
            let qs = Drill.questions(for: h)
            if !qs.isEmpty { titles.append((h.key, h.title)); q += qs }
        }
        // mixing topics makes it stick better than blocks, but keep each habit's order
        var by = Dictionary(grouping: q, by: { $0.habit.key }), out: [Question] = []
        while !by.isEmpty { for (k, _) in titles { if var l = by[k] { out.append(l.removeFirst()); by[k] = l.isEmpty ? nil : l } } }
        queue = out; at = 0; result = nil; finished = out.isEmpty
        speakIfNeeded()
    }
    func say(_ s: String) {
        voice.stopSpeaking(at: .immediate)
        let u = AVSpeechUtterance(string: s); u.rate = 0.42; voice.speak(u)
    }
    func speakIfNeeded() { if let q = current, case .type = q.kind { say(q.answer) } }
    func answer(_ s: String) {
        guard let q = current, result == nil else { return }
        let ok = Drill.grade(q, s)
        result = ok
        var sc = score[q.habit.key] ?? (0, 0); sc.total += 1; if ok { sc.right += 1 }
        score[q.habit.key] = sc
    }
    func next() {
        at += 1; result = nil
        if at >= queue.count {
            for (k, v) in score { Store.shared.graded(k, passed: v.right == v.total, questions: v.total, right: v.right) }
            finished = true
        } else { speakIfNeeded() }
    }
}

// MARK: views
private let accent = Color(red: 0.23, green: 0.51, blue: 0.96)
private let good = Color(red: 0.13, green: 0.65, blue: 0.37), bad = Color(red: 0.90, green: 0.27, blue: 0.27)

struct BigButton: ButtonStyle {
    var tint = accent
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
            .padding(.horizontal, 18).padding(.vertical, 9)
            .background(RoundedRectangle(cornerRadius: 8).fill(tint.opacity(c.isPressed ? 0.8 : 1)))
    }
}

struct QuestionView: View {
    @ObservedObject var s: Session
    let q: Question
    @State private var typed = ""
    @State private var retype = ""
    @State private var picked = ""
    @FocusState private var focus: Bool

    private var needsRetype: Bool { if case .type = q.kind, s.result == false { return Drill.norm(retype) != Drill.norm(q.answer) }; return false }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                Spacer()
                if q.own { Text("From your own writing").font(.system(size: 11)).foregroundStyle(.orange) }
            }
            switch q.kind {
            case .pick(let words):
                sentence(fill: s.result == nil ? nil : q.answer)
                HStack(spacing: 10) {
                    ForEach(Array(words.enumerated()), id: \.offset) { i, w in
                        Button { picked = w; s.answer(w) } label: {
                            Text(w).font(.system(size: 15, weight: .medium)).frame(minWidth: 70).padding(.horizontal, 12).padding(.vertical, 9)
                                .background(RoundedRectangle(cornerRadius: 8).fill(pickColor(w)))
                                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.15)))
                        }.buttonStyle(.plain).keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: []).disabled(s.result != nil)
                    }
                }
            case .type:
                if !q.prompt.isEmpty { sentence(fill: s.result == nil ? nil : q.answer) }
                HStack {
                    Button { s.say(q.answer); focus = true } label: { Label("Hear it again", systemImage: "speaker.wave.2.fill") }.buttonStyle(.link)
                }
                field($typed, "Type the word you hear").disabled(s.result != nil)
                if s.result == false {
                    Text(q.answer).font(.system(size: 22, weight: .bold, design: .monospaced)).foregroundStyle(good)
                    field($retype, "Type it correctly once to move on")
                }
            case .fix:
                // TextEditor, because a TextField selects everything on focus and one key would wipe it
                TextEditor(text: $typed).font(.system(size: 17)).scrollContentBackground(.hidden).autocorrectionDisabled()
                    .frame(height: 76).padding(6).background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.15))).focused($focus)
                    .disabled(s.result != nil).onAppear { typed = q.original }
                    .onChange(of: typed) { if typed.contains("\n") { typed = typed.replacingOccurrences(of: "\n", with: ""); submit() } }
                if s.result != nil { Text(q.answer).font(.system(size: 15)).foregroundStyle(good).textSelection(.enabled) }
            }
            if let r = s.result {
                VStack(alignment: .leading, spacing: 4) {
                    Text(r ? "Right." : "Not quite.").font(.system(size: 14, weight: .bold)).foregroundStyle(r ? good : bad)
                    if !q.habit.lesson.isEmpty { Text(q.habit.lesson.replacingOccurrences(of: "`", with: "\"")).font(.system(size: 13)).fixedSize(horizontal: false, vertical: true) }
                }
            }
            Spacer(minLength: 0)
            HStack {
                Spacer()
                if s.result != nil {
                    Button("Next") { s.next() }.buttonStyle(BigButton()).keyboardShortcut(.defaultAction).disabled(needsRetype).opacity(needsRetype ? 0.4 : 1)
                } else if case .pick(let w) = q.kind {
                    Text(w.count == 2 ? "Press 1 or 2" : "Press 1, 2 or 3").font(.system(size: 11)).foregroundStyle(.tertiary)
                } else {
                    Button("Check") { submit() }.buttonStyle(BigButton()).keyboardShortcut(.defaultAction)
                }
            }
        }
        .onAppear { focus = true }
        .onChange(of: s.result) { focus = true }
    }

    private var title: String {
        switch q.kind {
        case .pick: return "WHICH ONE FITS?"
        case .type: return "SPELL IT"
        case .fix: return "FIX THE MISTAKE IN THIS SENTENCE"
        }
    }
    private func submit() { if !typed.trimmingCharacters(in: .whitespaces).isEmpty { s.answer(typed) } }
    private func pickColor(_ w: String) -> Color {
        guard s.result != nil else { return Color.primary.opacity(0.05) }
        if w == q.answer { return good.opacity(0.25) }
        return w == picked ? bad.opacity(0.25) : Color.primary.opacity(0.03)
    }
    private func sentence(fill: String?) -> some View {
        let parts = q.prompt.components(separatedBy: "___")
        let first = parts[0].isEmpty
        let word = fill.map { first ? $0.prefix(1).uppercased() + $0.dropFirst() : $0 } ?? "_____"
        return (Text(parts[0]) + Text(word).bold().foregroundColor(fill == nil ? .secondary : good) + Text(parts.dropFirst().joined(separator: "_____")))
            .font(.system(size: 19)).fixedSize(horizontal: false, vertical: true)
    }
    private func field(_ b: Binding<String>, _ hint: String) -> some View {
        TextField(hint, text: b, axis: .vertical).textFieldStyle(.plain).font(.system(size: 17)).autocorrectionDisabled()
            .padding(10).background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Color.primary.opacity(0.15))).focused($focus)
    }
}

struct PracticeTab: View {
    @ObservedObject var store = Store.shared
    @StateObject private var s = Session()
    @State private var running = false

    var body: some View {
        Group {
            if running, s.finished { done }
            else if running, let q = s.current {
                VStack(spacing: 16) {
                    ProgressView(value: Double(s.at), total: Double(max(s.queue.count, 1))).tint(accent)
                    QuestionView(s: s, q: q).id(q.id)
                }
            } else { home }
        }.padding(26)
    }

    private var home: some View {
        let due = store.due(), all = store.habits()
        return VStack(alignment: .leading, spacing: 14) {
            if !due.isEmpty {
                Text("\(due.count) thing\(due.count == 1 ? "" : "s") you keep getting wrong").font(.system(size: 22, weight: .bold))
                Text("About a minute. Next up:").foregroundStyle(.secondary)
                ForEach(due.prefix(5)) { h in
                    HStack { Text(h.title).font(.system(size: 15, weight: .medium)); Spacer(); Text("\(h.total)×").monospacedDigit().foregroundStyle(.secondary) }
                        .padding(.vertical, 3)
                }
                Spacer()
                HStack { Spacer(); Button("Start") { s.begin(due); running = true }.buttonStyle(BigButton()).keyboardShortcut(.defaultAction) }
            } else if all.contains(where: \.isRegular) {
                Text("Nothing due right now").font(.system(size: 22, weight: .bold))
                let next = all.filter { $0.isRegular && !$0.muted }.map(\.due).min() ?? 0
                Text("Next practice " + Date(timeIntervalSince1970: next).formatted(.relative(presentation: .named)) + ". If you make one of your usual mistakes before then, it comes back right away.")
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer()
            } else {
                Text("Just write like normal").font(.system(size: 22, weight: .bold))
                Text("OpenCorrect is watching for patterns. Once you make the same mistake twice, it shows up here as practice."
                     + (all.isEmpty ? "" : " So far: \(all.count) one-off slip\(all.count == 1 ? "" : "s").")).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                Spacer()
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var done: some View {
        let right = s.score.values.reduce(0) { $0 + $1.right }, total = s.score.values.reduce(0) { $0 + $1.total }
        return VStack(alignment: .leading, spacing: 12) {
            Text("\(right) of \(total)").font(.system(size: 30, weight: .bold))
            ForEach(s.titles, id: \.key) { t in
                let v = s.score[t.key] ?? (0, 0), ok = v.right == v.total
                HStack {
                    Image(systemName: ok ? "checkmark.circle.fill" : "arrow.counterclockwise.circle.fill").foregroundStyle(ok ? good : .orange)
                    Text(t.title); Spacer()
                    Text(ok ? "comes back later" : "again in 4 hours").font(.system(size: 12)).foregroundStyle(.secondary)
                }
            }
            Spacer()
            HStack { Spacer(); Button("Done") { running = false }.buttonStyle(BigButton()).keyboardShortcut(.defaultAction) }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct HabitsTab: View {
    @ObservedObject var store = Store.shared
    @State private var open: String?

    var body: some View {
        let habits = store.habits(), weeks = store.weeks()
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                trend(weeks)
                if habits.isEmpty { Text("No slips logged yet.").foregroundStyle(.secondary) }
                VStack(spacing: 0) {
                    ForEach(habits) { h in row(h); Divider() }
                }
            }.padding(26)
        }
    }

    private func trend(_ weeks: [(start: Date, words: Int, slips: Int)]) -> some View {
        let rate = weeks.map { $0.words >= 50 ? Double($0.slips) / Double($0.words) * 1000 : nil }
        let top = max(rate.compactMap { $0 }.max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 8) {
            Text("Slips per 1,000 words, by week").font(.system(size: 13, weight: .semibold))
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(weeks.enumerated()), id: \.offset) { i, w in
                    VStack(spacing: 4) {
                        Text(rate[i].map { String(format: $0 < 10 ? "%.1f" : "%.0f", $0) } ?? "").font(.system(size: 10)).monospacedDigit().foregroundStyle(.secondary)
                        RoundedRectangle(cornerRadius: 3).fill(rate[i] == nil ? Color.primary.opacity(0.08) : accent.opacity(i == weeks.count - 1 ? 1 : 0.55))
                            .frame(height: rate[i].map { max(3, 70 * $0 / top) } ?? 3)
                        Text(w.start.formatted(.dateTime.month(.abbreviated).day())).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1).fixedSize()
                    }.frame(maxWidth: .infinity)
                    .help("\(w.slips) slips in about \(w.words) words")
                }
            }.frame(height: 110, alignment: .bottom)
        }
    }

    private func row(_ h: Habit) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Text(h.title).font(.system(size: 14, weight: .medium)).foregroundStyle(h.muted ? .secondary : .primary)
                Spacer()
                Text(status(h)).font(.system(size: 11)).foregroundStyle(.secondary)
                HStack(spacing: 3) {
                    ForEach(1..<Store.intervals.count, id: \.self) { i in
                        Circle().fill(i <= h.box ? good : Color.primary.opacity(0.12)).frame(width: 7, height: 7)
                    }
                }.help("Fills up as you pass practice. Resets if you slip in real writing.").opacity(h.isRegular ? 1 : 0)
                Text("\(h.total)×").monospacedDigit().frame(width: 36, alignment: .trailing)
            }.contentShape(Rectangle()).onTapGesture { open = open == h.key ? nil : h.key }
            if open == h.key {
                ForEach(Array(store.events(habit: h.key, limit: 5).enumerated()), id: \.offset) { _, e in
                    Text("\(e.wrong) → \(e.right.isEmpty ? "(remove)" : e.right)" + (e.sentence.isEmpty ? "" : "   “\(e.sentence)”"))
                        .font(.system(size: 12)).foregroundStyle(.secondary).lineLimit(2)
                }
                HStack(spacing: 14) {
                    Button(h.muted ? "Practice this again" : "Stop practicing this") { store.mute(h.key, !h.muted) }
                    Button("Forget it") { store.forget(h.key) }
                }.buttonStyle(.link).font(.system(size: 12))
            }
        }.padding(.vertical, 9)
    }
    private func status(_ h: Habit) -> String {
        if h.muted { return "muted" }
        if !h.isRegular { return "once so far" }
        if h.mastered { return "beaten" }
        return h.due <= Date().timeIntervalSince1970 ? "due" : "back " + Date(timeIntervalSince1970: h.due).formatted(.relative(presentation: .named))
    }
}

struct SettingsTab: View {
    @ObservedObject var store = Store.shared
    @State private var tick = 0
    @State private var confirmErase = false
    var body: some View {
        let _ = tick
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                section("What to check") {
                    ForEach(CheckGroup.allCases, id: \.self) { g in
                        Toggle(isOn: Binding(get: { Prefs.on(g) }, set: { Prefs.set(g, $0); tick += 1; Watcher.shared.refreshAfterSettingsChange() })) {
                            VStack(alignment: .leading) { Text(g.rawValue); Text(g.blurb).font(.system(size: 11)).foregroundStyle(.secondary) }
                        }
                    }
                }
                section("General") {
                    Toggle("Open at login", isOn: Binding(get: { LoginItem.on }, set: { LoginItem.on = $0; tick += 1 }))
                    Toggle(isOn: Binding(get: { Prefs.keepSentences }, set: { Prefs.keepSentences = $0; tick += 1; if !$0 { store.scrubSentences() } })) {
                        VStack(alignment: .leading) {
                            Text("Keep the sentence around each slip")
                            Text("Lets practice use your own writing. Turning this off deletes the saved ones.").font(.system(size: 11)).foregroundStyle(.secondary)
                        }
                    }
                }
                section("Apps it stays out of") {
                    chips(Prefs.skipped.sorted()) { id in Prefs.skipped.removeAll { $0 == id }; tick += 1; Watcher.shared.refreshAfterSettingsChange() }
                    Text("To add one, switch to that app and use the menu bar icon.").font(.system(size: 11)).foregroundStyle(.secondary)
                }
                if !store.ignored.isEmpty {
                    section("Your dictionary and rules you turned off") { chips(store.ignored.sorted()) { store.unignore($0) } }
                }
                section("Your data") {
                    Text("Everything stays in one file on this Mac. OpenCorrect never connects to the internet.").font(.system(size: 12)).foregroundStyle(.secondary)
                    HStack {
                        Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([store.dir.appendingPathComponent("slips.db")]) }
                        Button("Erase everything…") { confirmErase = true }
                    }
                }
                section("About") {
                    Text("OpenCorrect \(Links.version) is free and open source (GPL-3.0). Its grammar engine is Harper.").font(.system(size: 12)).foregroundStyle(.secondary)
                    HStack {
                        if let coffee = Links.coffee { Button("Buy me a coffee") { NSWorkspace.shared.open(coffee) } }
                        Button("Source code") { NSWorkspace.shared.open(Links.source) }
                        if let l = Bundle.main.url(forResource: "THIRD_PARTY_LICENSES", withExtension: "txt") { Button("Licenses") { NSWorkspace.shared.open(l) } }
                    }
                }
            }.padding(26).frame(maxWidth: .infinity, alignment: .leading)
        }
        .confirmationDialog("Erase all slips, practice progress and your dictionary?", isPresented: $confirmErase) {
            Button("Erase", role: .destructive) { store.eraseAll() }
        }
    }
    private func section<V: View>(_ t: String, @ViewBuilder _ v: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 8) { Text(t).font(.system(size: 13, weight: .semibold)); v() }
    }
    private func chips(_ items: [String], remove: @escaping (String) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(items, id: \.self) { i in
                HStack(spacing: 6) {
                    Button { remove(i) } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.tertiary) }.buttonStyle(.plain)
                    Text(label(i)).font(.system(size: 12))
                }
            }
        }
    }
    private func label(_ i: String) -> String {
        if i.hasPrefix("w:") { return String(i.dropFirst(2)) }
        if i.hasPrefix("r:") { return "Rule: " + ruleTitle(String(i.dropFirst(2))) }
        if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: i) { return u.deletingPathExtension().lastPathComponent }
        return i
    }
}

struct MainView: View {
    @State var tab: Int
    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $tab) { Text("Practice").tag(0); Text("My slips").tag(1); Text("Settings").tag(2) }
                .pickerStyle(.segmented).labelsHidden().frame(width: 300).padding(.top, 14)
            switch tab { case 0: PracticeTab(); case 1: HabitsTab(); default: SettingsTab() }
        }.frame(width: 540, height: 520)
    }
}
