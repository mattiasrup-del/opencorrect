import AppKit
import SwiftUI

private var failures = 0
private func expect(_ ok: Bool, _ what: String) { print(ok ? "  ok   " : "  FAIL ", what); if !ok { failures += 1 } }

/// Run with OPENCORRECT_DATA pointing at a throwaway folder.
func selfTest() {
    setvbuf(stdout, nil, _IONBF, 0)
    guard ProcessInfo.processInfo.environment["OPENCORRECT_DATA"] != nil else { print("set OPENCORRECT_DATA to a temp folder first"); exit(2) }
    let c = Checker.shared, store = Store.shared
    store.eraseAll()
    func found(_ t: String) -> [String] { c.blocking(t).filter { Prefs.on($0.group) }.map { $0.wrong + ">" + ($0.fixes.first ?? "") } }

    print("catches")
    for (t, want) in [("i definately agree", "definately>definitely"), ("Your going to love it.", "Your>You're"), ("I got you're email.", "you're>your"),
        ("There are to many people.", "to>too"), ("It really effected my grades.", "effected>affected"), ("Everyone accept me went.", "accept>except"),
        ("Less people came.", "Less>Fewer"), ("She gave it to John and I.", "I>me"), ("Me and him went home.", "Me and him>He and I"),
        ("I could care less.", "could care less>couldn't care less"), ("He knows I don't know nothing.", "nothing>anything"),
        ("It is better then before.", "then>than"), ("and its better then before", "its>it's"), ("i think its done", "its>it's"), ("more then that", "then>than"),
        ("I forgot my jacket, the car was cold.", "jacket, the car was>jacket. The car was"), ("ok. can you save me a seat\nthanks", "seat>seat?"), ("i dont think so", "dont>don't"), ("im sure", "im>I'm"), ("Wont it break?", "Wont>Won't"), ("ok ill be there", "ill>I'll"), ("lets go", "lets>let's"),
        ("I went to the store, it was closed.", "store, it was>store. It was"), ("I wanted to go but I was tired.", "go>go,"), ("It was raining so we stayed home.", "raining>raining,"),
        ("He fixed the robot and we won the match.", "robot>robot,"), ("If it rains we will stay inside.", "rains>rains,"), ("When I got home I was exhausted.", "home>home,"),
        ("However I think it works.", "However>However,"), ("Unfortunately we lost the game.", "Unfortunately>Unfortunately,"), ("Yes I agree with you.", "Yes>Yes,"),
        ("Are you coming tonight.", "tonight.>tonight?"), ("What time is it.", "it.>it?"), ("This is bad .", "bad .>bad."), ("Hello , world.", "Hello ,>Hello,"),
        ("We won,then we left.", "won,then>won, then"), ("It is done.Then we left.", "done.Then>done. Then"), ("Wait,, what", "Wait,,>Wait,"),
        ("I borrowed my moms car.", "moms>mom's"), ("She asked \"are you there\"", "asked>asked,"), ("I live in Austin Texas now.", "Austin>Austin,"),
        ("On Monday March 3 we leave.", "Monday>Monday,"), ("I have three dog's.", "dog's>dogs"), ("The 1990's were fun.", "1990's>1990s"),
        ("It went well. I think I passed\nNext", "passed>passed."),
        ("then i slept", "i>I"), ("It broke. then it worked.", "then>Then"), ("We met on monday.", "monday>Monday"), ("She moved to texas.", "texas>Texas"),
        ("I take english.", "english>English"), ("I use youtube.", "youtube>YouTube"), ("I saw it on netflix.", "netflix>Netflix"), ("My Dad said hi.", "Dad>dad"),
        ("Ask dr. Lee.", "dr.>Dr."), ("The plan from nasa works.", "nasa>NASA"), ("i definatly did", "definatly>definitely"), ("see you on Wendesday ok", "Wendesday>Wednesday"), ("my freind is wierd", "freind>friend"), ("I should of gone.", "should of>should have"), ("The dog lost it's bone.", "it's>its"),
        ("Whose going tonight?", "Whose>Who's"), ("Me to!", "to>too"), ("It had a huge affect on me.", "affect>effect")] {
        let f = found(t); expect(f.contains(want), "\(t)  \(f)")
    }
    print("leaves alone")
    for t in ["The guy you introduced me to.", "Is that your right hand?", "I went to many places.", "Lol idk tbh gonna go rn", "Email bob_smith@foo.com or see github.com/foo/barbaz",
              "I met Anneliese and Kowalczyk yesterday.", "You're welcome to come.", "Your email is here.", "It took less time than I thought.",
              "John and I went home.", "We talked to Sam and I think he agreed.", "I walk to work early.", "Your so-called friend left.", "What is your best one?",
              "He and I went to school.", "The effect on me was huge.", "I accept all of them.", "That's the place I go to.", "I wrote a list so I won't forget.", "I was scared, I can tell you.", "Have it your own way.", "Harry Connick Jr. won.", "A 12\" neck radius.", "I think she and I will go.", "I know you and he left.", "She is tall but thin.", "I was so tired.", "I came, I saw, I conquered.",
              "If you go, I will stay.", "It's late, isn't it?", "I like it, you know.", "He said he was fine, I think.", "What is done is done.", "How it works is simple.",
              "When I said it was fine I meant it.", "I will do it so that you can rest.", "However you do it, be careful.", "I feel ill today.", "Show me your id please.",
              "She lets go of the rope.", "I live in North Carolina.", "We went to New York City.", "Visit example.com/a,b or node.js now.", "It costs 1,000 dollars, etc., and more.",
              "My friends house the dogs.", "I asked Dad about it.", "My Uncle Bob came.", "I ate three of the dog's treats.", "Wait... what?", "Is it 5 p.m. yet?",
              "Grocery list\nShort heading here\nNext", "I bought apples, pears, and plums.", "No one was there.", "Well water is cold.", "I have a Ph.D. in math.", "Back then it was better. Then we left.", "I felt better then just went home.", "The cat hurt its paw and its good eye.", "The car and its broken window.", "Look at v2.0 and foo_bar(x)."] {
        let f = found(t); expect(f.isEmpty, "\(t)  \(f)")
    }

    print("offsets with emoji and paragraphs")
    let t = "Hi 👋🏽 there\nI recieved it 🎉 and definately liked it"
    expect(c.blocking(t).allSatisfy { (t as NSString).substring(with: $0.range) == $0.wrong } && c.blocking(t).count == 2, "ranges line up")

    print("tracker")
    func type(_ tr: Tracker, _ s: String, caret: Int?, at: Double, first: Bool = false) {
        _ = tr.textChanged(to: s); tr.update(slips: c.blocking(s), checked: s, caret: caret, now: at, first: first)
    }
    var tr = Tracker(app: "Test")
    type(tr, "Old text that is definately here. ", caret: 34, at: 0, first: true)
    type(tr, "Old text that is definately here. ", caret: 34, at: 10)
    expect(store.habits().isEmpty, "text that was already there isn't logged")
    let a = "Old text that is definately here. I recieved"
    type(tr, a, caret: a.utf16.count, at: 11); type(tr, a, caret: a.utf16.count, at: 20)
    expect(store.habits().isEmpty, "word under the caret isn't logged")
    type(tr, a + " it", caret: a.utf16.count + 3, at: 21)
    expect(store.count(habit: "spell:received") == 1, "logged once the caret moves on")
    type(tr, a + " it today", caret: a.utf16.count + 9, at: 30)
    expect(store.count(habit: "spell:received") == 1, "same slip isn't counted twice")
    type(tr, a + " it today tommorow ok", caret: 999, at: 31)
    type(tr, a + " it today tomorrow ok", caret: 999, at: 32)
    type(tr, a + " it today tomorrow ok", caret: 999, at: 40)
    expect(store.count(habit: "spell:tomorrow") == 0, "fixed right away isn't logged")
    let paste = a + " it today tomorrow ok and here is a long pasted block with a seperate mistake in it"
    type(tr, paste, caret: 999, at: 41); type(tr, paste, caret: 999, at: 50)
    expect(store.count(habit: "spell:separate") == 0, "pasted text isn't logged")

    tr = Tracker(app: "Fix")
    type(tr, "", caret: 0, at: 0, first: true)
    let two = "I definately think i beleive you ok"
    type(tr, two, caret: 999, at: 1); type(tr, two, caret: 999, at: 9)
    tr.applied(c.blocking(two).first { $0.wrong == "definately" }!, fix: "definitely", in: two)
    let fixed = two.replacingOccurrences(of: "definately", with: "definitely")
    type(tr, fixed, caret: 999, at: 10); type(tr, fixed, caret: 999, at: 19)
    expect(store.count(habit: "spell:believe") == 1, "fixing a neighbor doesn't double count")
    type(tr, fixed + " and definately yes", caret: 999, at: 20); type(tr, fixed + " and definately yes", caret: 999, at: 29)
    expect(store.count(habit: "spell:definitely") == 2, "fixed, then made again: counts again")
    store.forget("spell:definitely"); store.forget("spell:believe")

    tr = Tracker(app: "Chat")
    type(tr, "", caret: 0, at: 0, first: true)
    for k in 0..<2 {
        type(tr, "its better then that", caret: 20, at: 100 + Double(k))
        let sent = tr.textChanged(to: "")
        expect(sent == "its better then that", "clearing the box counts as sending")
        tr.finish(slips: c.blocking(sent ?? ""), checked: sent ?? ""); tr.reset()
        tr.update(slips: [], checked: "", caret: 0, now: 101, first: false)
    }
    expect(store.count(habit: "mix:then") == 2, "quick sends are logged each time (\(store.count(habit: "mix:then")))")

    print("habits and practice")
    let s1 = c.blocking("I definately did").first { $0.isSpelling }!, s2 = c.blocking("I definatly did").first { $0.isSpelling }!
    store.record(s1, right: nil, sentence: "I definately did", offset: 2, app: "T"); store.record(s2, right: nil, sentence: "I definatly did", offset: 2, app: "T")
    expect(store.count(habit: "spell:definitely") == 2, "different misspellings of one word are one habit")
    for s in ["I have a apple.", "I waited a hour."] { let x = c.blocking(s).first { $0.rule == "AnA" }!; store.record(x, right: nil, sentence: s, offset: x.range.location, app: "T") }
    let due = store.due()
    expect(!due.contains { $0.key == "spell:received" }, "one-off slips aren't drilled")
    expect(Set(due.map(\.key)).isSuperset(of: ["mix:then", "spell:definitely", "rule:AnA"]), "repeats are due: \(due.map(\.key))")
    for h in due {
        let qs = Drill.questions(for: h)
        expect(!qs.isEmpty && qs.allSatisfy { Drill.grade($0, $0.answer) }, "\(h.key): \(qs.count) questions, right answers pass")
        expect(qs.allSatisfy { !Drill.grade($0, $0.original.isEmpty ? "zzz" : $0.original) }, "\(h.key): wrong answers fail")
        expect(qs.contains(where: \.own), "\(h.key): uses own writing")
    }
    store.graded("mix:then", passed: true, questions: 3, right: 3)
    expect(!store.due().contains { $0.key == "mix:then" }, "passing pushes it out")
    expect(store.due(now: Date().timeIntervalSince1970 + 1.1 * 86400).contains { $0.key == "mix:then" }, "and it comes back in a day")
    let x = c.blocking("more then that").first!
    let ev = store.record(x, right: nil, sentence: "more then that", offset: 5, app: "T")
    expect(store.due().contains { $0.key == "mix:then" }, "a real slip brings it straight back")
    store.retract(event: ev); expect(store.count(habit: "mix:then") == 2, "\"not a mistake\" takes it off the record")
    store.ignore("w:definately"); expect(store.count(habit: "spell:definitely") == 1, "adding to dictionary removes its slips")
    for m in mixups { expect(m.drills.count >= 5 && m.drills.allSatisfy { d in m.words.contains(d.1) && d.0.components(separatedBy: "___").count == 2 }, "bank: \(m.id)") }

    for (rule, qs) in fixBank { for (w, r) in qs {
        let h = Habit(key: "rule:" + rule, type: "rule", title: "", lesson: "", box: 0, due: 0, muted: false, total: 2, recent: 2, last: 0)
        let q = Question(habit: h, kind: .fix, prompt: "", answer: r, original: w, rule: rule)
        if !(Drill.grade(q, r) && !Drill.grade(q, w)) { expect(false, "drill \(rule): \(w)") }
        let hits = (c.blocking(w) + c.blocking(w + "\n")).map(\.rule), clean = c.blocking(r + "\n").filter { $0.rule == rule }
        expect(hits.contains(rule) && clean.isEmpty, "bank: \(rule) sentence is caught and its answer is clean: \(w) \(hits)")
    } }
    let splice = Question(habit: due[0], kind: .fix, prompt: "", answer: "The store was closed. We went home.", original: "The store was closed, we went home.", rule: "CommaSplice")
    expect(Drill.grade(splice, "The store was closed, so we went home.") && Drill.grade(splice, "The store was closed; we went home."), "other valid splice fixes pass")
    let cap = Question(habit: due[0], kind: .fix, prompt: "", answer: "We leave on Monday.", original: "We leave on monday.", rule: "ProperNoun")
    expect(!Drill.grade(cap, "we leave on monday."), "capitalization drills are case sensitive")

    print("speed")
    let para = "I definately think their going to loose the game tommorow, and its a shame because the team has been working to hard all season. "
    let doc = (0..<60).map { "Paragraph \($0). " + String(repeating: para, count: 4) }.joined(separator: "\n")
    var t0 = CFAbsoluteTimeGetCurrent(); _ = c.blocking(doc)
    print(String(format: "  %d-char document, cold: %.0f ms", doc.count, (CFAbsoluteTimeGetCurrent() - t0) * 1000))
    t0 = CFAbsoluteTimeGetCurrent(); _ = c.blocking(doc + "x")
    print(String(format: "  after one keystroke:    %.1f ms", (CFAbsoluteTimeGetCurrent() - t0) * 1000))
    print(failures == 0 ? "ALL PASSED" : "\(failures) FAILED")
    if failures > 0 { exit(1) }
}

func snapshots(_ dir: String) {
    _ = NSApplication.shared
    guard ProcessInfo.processInfo.environment["OPENCORRECT_DATA"] != nil else { print("set OPENCORRECT_DATA"); exit(2) }
    let store = Store.shared, now = Date().timeIntervalSince1970
    store.eraseAll()
    let sample = ["I ate a apple before practice", "I ate a orange too", "I definately think we can win", "their going to be late", "that was better then last week", "i recieved the form today", "I should of studied more",
                  "i think their mad at us", "this is way harder then I thought", "we definatly need a new battery", "I got a hour of sleep", "the dog hurt it's paw",
                  "there are to many wires", "it was a honest mistake", "I tried to loose weight", "its definately broken"]
    for w in (0..<8).reversed() {
        store.seedTyped(chars: 9000 + w * 700, at: now - Double(w) * 7 * 86400 - 3600)
        for (i, t) in sample.prefix(4 + w).enumerated() { for s in Checker.shared.blocking(t) where Prefs.on(s.group) && (i + w) % 2 == 0 {
            store.record(s, right: nil, sentence: t, offset: s.range.location, app: "T", at: now - Double(w) * 7 * 86400 - 3600) } }
    }
    store.graded("mix:have", passed: true, questions: 1, right: 1)
    func shoot<V: View>(_ root: V, _ size: NSSize, _ name: String) { shoot(NSHostingView(rootView: root.background(Color(nsColor: .windowBackgroundColor))), size, name) }
    func shoot(_ v: NSView, _ size: NSSize, _ name: String) {
        let w = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        w.contentView = v; v.frame = NSRect(origin: .zero, size: size); w.backgroundColor = .windowBackgroundColor
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!; v.cacheDisplay(in: v.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: dir + "/" + name + ".png"))
    }
    let size = NSSize(width: 540, height: 520)
    for (i, n) in ["practice", "slips", "settings"].enumerated() { shoot(MainView(tab: i), size, n) }
    for t in [false, true] { let v = NSHostingView(rootView: WelcomeView(trusted: t).background(Color(nsColor: .windowBackgroundColor))); shoot(v, v.fittingSize, t ? "welcome-done" : "welcome") }
    let due = Store.shared.due()
    for h in due {
        let s = Session(); s.begin([h])
        if let q = s.current { 
            shoot(QuestionView(s: s, q: q).padding(26).frame(width: 540, height: 400), NSSize(width: 540, height: 400), "q-" + h.type)
            s.answer("wrong"); shoot(QuestionView(s: s, q: q).padding(26).frame(width: 540, height: 400), NSSize(width: 540, height: 400), "a-" + h.type) }
    }
    let v = Card.shared.snapshotView(Checker.shared.blocking("It is better then before and I definately know."))
    shoot(v, v.fittingSize, "card")
}

/// Prints every punctuation/capitalization slip in the given files, with context.
func lintFiles(_ paths: [String]) {
    for p in paths {
        guard let t = try? String(contentsOfFile: p, encoding: .utf8) else { continue }
        let ns = t as NSString
        for s in Checker.shared.blocking(t) where s.group == .punctuation || s.group == .caps {
            let a = max(0, s.range.location - 60), b = min(ns.length, NSMaxRange(s.range) + 40)
            let r = ns.rangeOfComposedCharacterSequences(for: NSRange(location: a, length: b - a))
            print("\(s.rule)\t\(s.wrong) => \(s.fixes.first ?? "")\t…\(ns.substring(with: r).replacingOccurrences(of: "\n", with: "⏎"))…")
        }
    }
}
