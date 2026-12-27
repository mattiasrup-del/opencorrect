import AppKit

/// One mistake found in a piece of text. `range` is in UTF-16 units, same as NSString and AX.
struct Slip: Equatable {
    var range: NSRange
    var rule: String
    var kind: String
    var message: String
    var wrong: String
    var fixes: [String]

    var group: CheckGroup { CheckGroup.of(kind: kind) }
    var isSpelling: Bool { rule == "SpellCheck" }
}

enum CheckGroup: String, CaseIterable {
    case spelling = "Spelling", grammar = "Grammar", words = "Wrong word"
    case punctuation = "Punctuation", caps = "Capitalization", style = "Style"

    static func of(kind: String) -> CheckGroup {
        switch kind {
        case "Spelling", "Typo": return .spelling
        case "Eggcorn", "Malapropism", "Usage", "WordChoice", "Nonstandard": return .words
        case "Punctuation", "Formatting": return .punctuation
        case "Capitalization": return .caps
        case "Enhancement", "Readability", "Redundancy", "Regionalism", "Style": return .style
        default: return .grammar
        }
    }
    var defaultOn: Bool { self != .style }
    var blurb: String {
        switch self {
        case .spelling: return "Misspelled words and typos"
        case .grammar: return "Verb agreement, tense, doubled words, a/an"
        case .words: return "their/there, then/than, should of"
        case .punctuation: return "Apostrophes, commas, comma splices, periods, question marks, spacing"
        case .caps: return "Sentence starts, i, names, days and months. Turn off if you text in lowercase"
        case .style: return "Wordiness and phrasing suggestions"
        }
    }
}

/// Extra rules for common mistakes Harper lets through. Kept narrow on purpose: a missed
/// mistake is better than a wrong underline that then gets drilled.
private struct ExtraRule {
    let name: String, kind: String, message: String
    let re: NSRegularExpression
    let fix: (String) -> [String]
    init(_ name: String, _ kind: String, _ pattern: String, _ message: String, _ fix: @escaping (String) -> [String]) {
        self.name = name; self.kind = kind; self.message = message; self.fix = fix
        re = try! NSRegularExpression(pattern: pattern, options: [.caseInsensitive])
    }
    init(_ name: String, _ kind: String, _ pattern: String, _ message: String, to: String) {
        self.init(name, kind, pattern, message) { [matchCase(to, like: $0)] }
    }
}

func matchCase(_ s: String, like t: String) -> String {
    guard let f = t.first, f.isUppercase, s.first?.isLowercase == true else { return s }
    return s.prefix(1).uppercased() + s.dropFirst()
}

// Group 1 of each pattern is the part that gets underlined and replaced.
private let extraRules: [ExtraRule] = [
    ExtraRule("YourToYoure", "WordChoice",
              #"\b(your)\s+(?:going|gonna|welcome|right|wrong|not|so|too|really|very|being|doing|getting|making|coming|trying|kidding|joking|supposed|allowed|invited|the (?:best|worst|one))\b(?!\s+(?:hand|side|arm|leg|foot|eye|answer|now|mat)|-)"#,
              "\"Your\" shows ownership. You mean \"you are\" here.", to: "you're"),
    ExtraRule("YoureToYour", "WordChoice",
              #"\b(you're|you’re)\s+(?:own|email|name|phone|house|car|mom|dad|friend|friends|turn|fault|job|homework|essay|message|text|address|password|account|team|room|dog|cat|brother|sister|parents|opinion|life)\b"#,
              "\"You're\" means \"you are\". Use \"your\" for something that belongs to you.", to: "your"),
    ExtraRule("WhoseToWhos", "WordChoice", #"\b(whose)\s+(?:going|coming|doing|there|ready|that|this|gonna|playing|in charge)\b"#,
              "\"Whose\" asks who owns something. You mean \"who is\".", to: "who's"),
    ExtraRule("WhosToWhose", "WordChoice", #"\b(who's|who’s)\s+(?:car|house|phone|turn|idea|fault|job|bag|book|dog|cat|shoes|keys|jacket|seat|name)\b"#,
              "\"Who's\" means \"who is\". Use \"whose\" to ask who owns it.", to: "whose"),
    ExtraRule("ToToToo", "WordChoice",
              #"(?<!\bup )(?<!\bdue )\b(to)\s+(?:many|much|late|early|hard|easy|big|small|fast|slow|long|short|expensive|tired|busy|far|loud|bad)\b(?=\s*(?:[.,!?;:]|$|to\b|for\b|of\b|that\b|and\b|but\b|people\b|things\b|time\b|work\b|money\b))"#,
              "\"Too\" means \"more than enough\" or \"also\".", to: "too"),
    ExtraRule("ToAtEnd", "WordChoice", #"(?:(?:^|[.!?]\s+)(?:me|you)|love you|miss you)\s+(to)(?=\s*(?:[.!?]|$))"#,
              "Did you mean \"too\", as in \"also\"?", to: "too"),
    ExtraRule("ThenToThan", "WordChoice", #"\b(?:better|worse|more|less|fewer|rather|bigger|smaller|faster|slower|taller|shorter|older|younger|easier|harder|higher|lower|stronger|weaker|cheaper|longer|earlier|sooner|greater|nicer|smarter|louder|cooler|hotter|colder|closer|further|farther|different|other)\s+(then)\b(?=\s+\w)(?!\s+(?:again|just|on|go|come|just|you should|we can|you can|i'll|we'll))"#,
              "\"Than\" compares. \"Then\" is about time.", to: "than"),
    ExtraRule("ItsToIts", "WordChoice", #"\b(its)\s+(?:(?:a|an|the|not|been|going|gonna|so|too|really|just|like|always|never|still|already|because|about|my|your|his|her|our)\b(?!-)|(?:better|worse|fine|ok|okay|great|good|bad|cool|hard|easy|broken|done|over|late|early|cold|hot|fun|weird|free|true|possible|important)(?=\s*[.,!?]|\s*$|\s+(?:than|then|to|that|if|when|for|but|and|now|today|here|out)\b))"#,
              "\"It's\" means \"it is\". \"Its\" means \"belonging to it\".", to: "it's"),
    ExtraRule("EffectToAffect", "WordChoice",
              #"\b(?:really|will|would|could|can|might|may|didn't|doesn't|not|to|it|this|that|which|never|also|has|have|had)\s+(effect(?:ed|s)?)\s+(?:my|your|his|her|our|their|me|you|him|us|them|how|the way|everyone|people)\b"#,
              "\"Affect\" is the verb (to change something). \"Effect\" is usually the result.") {
        [matchCase("a" + $0.lowercased().dropFirst(), like: $0)] },
    ExtraRule("AffectToEffect", "WordChoice", #"\b(?:an|the|big|huge|bad|good|positive|negative|side|no|any|this|that|major|lasting)\s+(affects?)\b(?=\s+(?:on|of|is|was|are|were|that)\b|\s*[.,!?])"#,
              "\"Effect\" is the noun (the result). \"Affect\" is the verb.") {
        [matchCase("e" + $0.lowercased().dropFirst(), like: $0)] },
    ExtraRule("AcceptToExcept", "WordChoice", #"\b(?:everyone|everybody|everything|anyone|anything|nobody|no one|nothing|all|every day|always)\s+(accept)\b(?=\s+(?:for|me|you|him|her|us|them|the|my|that|when|one|on)\b)"#,
              "\"Except\" means \"not including\". \"Accept\" means \"to take or agree\".", to: "except"),
    ExtraRule("LessToFewer", "Usage", #"\b(less)\s+(?:people|students|things|items|cars|friends|mistakes|problems|games|words|hours|classes|kids|players|points than|options|questions|errors|bugs)\b"#,
              "Use \"fewer\" for things you can count.", to: "fewer"),
    ExtraRule("AmountToNumber", "Usage", #"\b(amount)\s+of\s+(?:people|students|things|items|cars|friends|mistakes|problems|games|words|classes|kids|players|questions|errors|bugs)\b"#,
              "Use \"number\" for things you can count and \"amount\" for things you can't.", to: "number"),
    ExtraRule("AndIObject", "Grammar", #"\b(?:to|for|with|between|from|at|about)\s+(?:\w+|my \w+)\s+and\s+(I)\b(?=\s*[.,!?]|\s*$|\s+(?:to|for|at|in|on|about)\b)"#,
              "Drop the other person: you'd say \"to me\", not \"to I\". So it's \"me\" here.") { _ in ["me"] },
    ExtraRule("MeAndSubject", "Grammar", #"(?:^|[.!?]\s+)(me and (?:him|her|them|you|my \w+|[A-Z]\w+))(?=\s+(?:went|are|were|go|got|have|had|will|was|did|do|made|saw|play|played|want|wanted|like|need)\b)"#,
              "As the subject of a sentence, use \"I\" and put yourself last.") { w in
        var o = String(w.dropFirst(7))
        o = ["him": "he", "her": "she", "them": "they"][o.lowercased()] ?? o
        return [matchCase(o, like: w) + " and I"] },
    ExtraRule("CouldCareLess", "Eggcorn", #"\b(could care less)\b"#,
              "If you could care less, you still care. The phrase is \"couldn't care less\".", to: "couldn't care less"),
    ExtraRule("DoubleNegative", "Grammar", #"\b(?:don't|doesn't|didn't|can't|won't|ain't|never)\s+(?:\w+\s+)?(?:know|need|want|do|did|have|got|see|saw|say|said)\s+(nothing|nobody|no one|nowhere|none)\b"#,
              "Two negatives cancel out.") { w in
        [["nothing": "anything", "nobody": "anybody", "no one": "anyone", "nowhere": "anywhere", "none": "any"][w.lowercased()] ?? w] },
]

private let slang: Set<String> = Set("""
lol lmao lmfao idk idc tbh ngl imo imho btw brb omg omw rn fr ong nvm smh ikr wdym wyd hbu ty tysm thx pls plz ppl bc cuz \
gonna wanna gotta kinda sorta dunno lemme gimme yall ya yea yeah yep yup nah nope hmm hm mhm uh um ugh oof bruh bro sus lowkey highkey \
haha hahaha hehe ok okay k kk np gg irl dm dms tmr tmrw rly srsly def prob probs obv obvs tho thru u ur r n w ig og vs etc app apps emoji emojis
""".split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init))

final class Checker {
    static let shared = Checker()
    let queue = DispatchQueue(label: "opencorrect.engine", qos: .userInitiated)
    private var engine: OpaquePointer?
    private var cache: [String: [Slip]] = [:]

    /// Call on `queue`. Returns everything, before the user's filters.
    private func raw(paragraph p: String) -> [Slip] {
        if let hit = cache[p] { return hit }
        if engine == nil { engine = slip_new(""); DispatchQueue.global().asyncAfter(deadline: .now() + 2) { malloc_zone_pressure_relief(nil, 0) } }
        struct R: Decodable { let start: Int, end: Int, rule: String, kind: String, message: String, wrong: String, fixes: [String] }
        var out: [Slip] = []
        if let c = slip_lint(engine, p.replacingOccurrences(of: "\0", with: " ")) {
            let data = Data(bytes: c, count: strlen(c)); slip_free_str(c)
            out = ((try? JSONDecoder().decode([R].self, from: data)) ?? []).map {
                var seen = Set<String>()
                let fixes = $0.fixes.map { $0.trimmingCharacters(in: .whitespaces) }.filter { seen.insert($0).inserted }
                return Slip(range: NSRange(location: $0.start, length: $0.end - $0.start), rule: $0.rule, kind: $0.kind,
                            message: $0.message, wrong: $0.wrong, fixes: fixes)
            }
        }
        let ns = p as NSString
        // whitespace-only fixes get handled by our own spacing rules, which show the words involved
        out.removeAll { x in ["Spaces", "CommaFixes"].contains(x.rule) || (!x.fixes.isEmpty && x.fixes.allSatisfy { $0 == x.wrong }) }
        for i in out.indices {
            // "monday" isn't misspelled, it's uncapitalized
            if out[i].isSpelling, let f = out[i].fixes.first(where: { $0.lowercased() == out[i].wrong.lowercased() && $0 != out[i].wrong }) {
                out[i].rule = "ProperNoun"; out[i].kind = "Capitalization"; out[i].fixes = [f]
                out[i].message = "Names, places, languages, days and months are capitalized."
            } else if out[i].rule == "OrthographicConsistency" { out[i].rule = "ProperNoun" }
            else if out[i].rule == "DiscourseMarkers" { out[i].rule = "CommaAfterIntro" }
        }
        out.removeAll { x in
            let before = ns.substring(to: x.range.location)
            switch x.rule {
            case "EllipsisLength": return x.wrong != ".."
            case "UseEllipsisCharacter", "NumericRangeEnDash", "Dashes", "NoFrenchSpaces": return true      // typography, not mistakes
            case "UnclosedQuotes":   // inches, or a quote that's still being typed
                return before.last?.isNumber == true || !p.hasSuffix("\n") || x.wrong != "\""   // curly: likely a multi-paragraph quote
            case "SentenceCapitalization":
                let prev = before.split(whereSeparator: \.isWhitespace).last.map { $0.lowercased() } ?? ""
                return ["jr.", "sr.", "ft.", "inc.", "vs.", "etc.", "e.g.", "i.e.", "approx.", "st.", "mt.", "no.", "dept.", "co.", "ltd.", "mr.", "mrs.", "ms.", "dr.", "a.m.", "p.m.", "min.", "max.", "lb.", "oz.", "in."].contains(prev)
                    || prev.hasSuffix("...") || prev.hasSuffix("??")
            case "ProperNoun":
                let f = x.fixes.first ?? "", caps = { (t: String) in t.filter(\.isUppercase).count }
                if caps(f) < caps(x.wrong) || x.wrong.contains(where: \.isUppercase) && x.wrong.count <= 3 { return true }   // EPCOT, GPa
                return x.wrong.count <= 3 && !["fbi", "cia", "usa", "nba", "nfl", "mlb", "nhl", "ufc", "bbc", "cnn", "ibm", "bmw", "cpu", "gpu", "usb", "pdf", "dna", "gpa", "ceo"].contains(x.wrong)
            case "CommaAfterIntro":
                let next = ns.substring(from: min(NSMaxRange(x.range), ns.length)).split(separator: " ").first?.lowercased() ?? ""
                if next == "to" || next == "of" || next == "that" { return true }
                if x.wrong.lowercased() == "however", ["you", "much", "many", "long", "hard", "far", "often"].contains(next) { return true }    // "In addition to"
                let head = before.trimmingCharacters(in: .whitespaces)
                return !(head.isEmpty || ".!?\"”)".contains(head.last!))               // "In a Silent Way I just"
            default: break
            }
            return false
        }
        for s in punctuationSlips(p) {
            // ours beats a generic spelling guess ("dont" -> "dent"), otherwise first come first served
            let clash = out.filter { NSIntersectionRange($0.range, s.range).length > 0 }
            if clash.isEmpty { out.append(s) }
            else if ["MissingApostrophe", "PluralApostrophe", "PossessiveApostrophe", "TitleCapital"].contains(s.rule), clash.allSatisfy({ $0.isSpelling || $0.rule == "MergeWords" || s.rule == "MissingApostrophe" }) { out.removeAll { NSIntersectionRange($0.range, s.range).length > 0 }; out.append(s) }
        }
        for r in extraRules {
            for m in r.re.matches(in: p, range: NSRange(location: 0, length: ns.length)) {
                let g = m.range(at: 1)
                guard g.location != NSNotFound, !out.contains(where: { NSIntersectionRange($0.range, g).length > 0 }) else { continue }
                let w = ns.substring(with: g)
                out.append(Slip(range: g, rule: r.name, kind: r.kind, message: r.message, wrong: w, fixes: r.fix(w)))
            }
        }
        out.removeAll { Checker.looksIntentional($0, in: ns) }
        out = out.compactMap { $0.isSpelling ? secondOpinion($0) : $0 }
        for i in out.indices where HabitID.of(out[i], right: nil).type == "mix" { out[i].kind = "WordChoice" }
        out.sort { $0.range.location < $1.range.location }
        if cache.count > 600 { cache.removeAll(keepingCapacity: true) }
        cache[p] = out
        return out
    }

    /// macOS's own spellchecker (also offline) knows words the user has taught the Mac and
    /// ranks guesses better. Only asked about words Harper already flagged.
    private var opinions: [String: [String]?] = [:]
    private func secondOpinion(_ s: Slip) -> Slip? {
        if opinions[s.wrong] == nil {
            let sc = NSSpellChecker.shared
            let miss = sc.checkSpelling(of: s.wrong, startingAt: 0, language: "en_US", wrap: false, inSpellDocumentWithTag: 0, wordCount: nil)
            let full = NSRange(location: 0, length: s.wrong.utf16.count)
            opinions[s.wrong] = .some(miss.length == 0 ? nil : (sc.guesses(forWordRange: full, in: s.wrong, language: "en_US", inSpellDocumentWithTag: 0) ?? []))
        }
        guard let guesses = opinions[s.wrong]! else { return nil }
        var out = s, seen = Set<String>()
        // agreement between the two goes first, then macOS, then Harper
        let both = guesses.filter(s.fixes.contains)
        let ranked: [String] = Array(both.prefix(1)) + Array(guesses.prefix(3)) + s.fixes
        out.fixes = Array(ranked.filter { seen.insert($0).inserted }.prefix(4))
        if let g = guesses.first, both.first != g { out.fixes.removeAll { $0 == g }; out.fixes.insert(g, at: 0) }
        // lookalike guesses where the rare word tends to win
        for (rare, usual) in ["defiantly": "definitely", "fiend": "friend"] where out.fixes.first == rare {
            if (guesses + s.fixes).contains(usual) { out.fixes.removeAll { $0 == usual }; out.fixes.insert(usual, at: 0) }
        }
        return out
    }

    private static let properWords: Set<String> = ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday", "sunday", "january",
        "february", "march", "april", "june", "july", "august", "september", "october", "november", "december", "english", "spanish",
        "french", "german", "american", "christmas", "thanksgiving", "halloween", "easter", "internet"]

    /// Names, handles, URLs, code and slang aren't mistakes.
    private static func looksIntentional(_ s: Slip, in ns: NSString) -> Bool {
        let w = s.wrong
        if slang.contains(w.lowercased()) { return true }
        // look at what it's glued to: foo.com, @name, path/thing, snake_case
        let glue = CharacterSet(charactersIn: "@/\\_#:.=~$<>")
        if s.range.length > 0, s.range.location > 0, let u = Unicode.Scalar(ns.character(at: s.range.location - 1)), glue.contains(u) { return true }
        let end = NSMaxRange(s.range)
        if end + 1 < ns.length, let u = Unicode.Scalar(ns.character(at: end)), glue.contains(u),
           let v = Unicode.Scalar(ns.character(at: end + 1)), CharacterSet.alphanumerics.contains(v) { return true }
        if s.rule == "ThenThan", let next = ns.substring(from: min(end, ns.length)).split(separator: " ").first,
           ["just", "again", "on", "go", "went", "left", "came", "come"].contains(next.lowercased()) { return true }   // "better then just went home"
        guard s.isSpelling else { return false }
        if w.count < 3 || w.contains(where: { $0.isNumber || "_@/\\#.:".contains($0) }) { return true }
        if w.dropFirst().contains(where: \.isUppercase) { return true }
        // a capitalized unknown word mid-sentence is a name, unless it's close to Wednesday and friends
        if w.first!.isUppercase {
            let before = ns.substring(to: s.range.location).trimmingCharacters(in: .whitespaces)
            let startsSentence = before.isEmpty || ".!?".contains(before.last!)
            if !startsSentence, !properWords.contains(s.fixes.first?.lowercased() ?? "") { return true }
        }
        return false
    }

    /// Call on `queue`.
    func checkSync(_ text: String) -> [Slip] {
        var out: [Slip] = []
        let ns = text as NSString
        var pos = 0
        while pos < ns.length {
            let para = ns.paragraphRange(for: NSRange(location: pos, length: 0))
            let s = ns.substring(with: para)
            if s.count > 2 {
                for var slip in raw(paragraph: s) { slip.range.location += para.location; out.append(slip) }
            }
            pos = NSMaxRange(para)
        }
        return out
    }

    func check(_ text: String, done: @escaping ([Slip]) -> Void) {
        queue.async { let r = self.checkSync(text); DispatchQueue.main.async { done(r) } }
    }
    func blocking(_ text: String) -> [Slip] { queue.sync { checkSync(text) } }
    func warmUp() { queue.async { _ = self.raw(paragraph: "Warm up teh engine.") } }
}
