import Foundation

// Punctuation and capitalization rules on top of Harper. Same policy as the other extra rules:
// skip anything ambiguous, because a wrong underline would end up being drilled.

private func rx(_ p: String, _ o: NSRegularExpression.Options = [.caseInsensitive]) -> NSRegularExpression { try! NSRegularExpression(pattern: p, options: o) }

private let contractions: [String: String] = [
    "dont": "don't", "cant": "can't", "wont": "won't", "didnt": "didn't", "doesnt": "doesn't", "isnt": "isn't", "arent": "aren't",
    "wasnt": "wasn't", "werent": "weren't", "hasnt": "hasn't", "havent": "haven't", "hadnt": "hadn't", "wouldnt": "wouldn't",
    "couldnt": "couldn't", "shouldnt": "shouldn't", "aint": "ain't", "im": "I'm", "ive": "I've", "youre": "you're", "youve": "you've",
    "youll": "you'll", "youd": "you'd", "theyre": "they're", "theyve": "they've", "theyll": "they'll", "weve": "we've", "hes": "he's",
    "shes": "she's", "thats": "that's", "whats": "what's", "wheres": "where's", "heres": "here's", "theres": "there's", "whos": "who's",
    "hows": "how's", "itll": "it'll", "thatll": "that'll", "yall": "y'all", "oclock": "o'clock"]
private let contractionRx = rx("(?<![\\w'’@#/._-])(" + contractions.keys.joined(separator: "|") + ")(?![\\w'’@/_-]|\\.\\w)")
// real words on their own, so only with the right word after them
private let guardedContractions: [(NSRegularExpression, String)] = [
    (rx(#"\b(ill)\s+(?:be|go|do|see|get|try|call|text|send|take|make|let|come|bring|check|have|just|probably|never|always|tell|ask|give|put|need|pay|meet|pick|find|show|think|work|start|finish)\b"#), "I'll"),
    (rx(#"\b(id)\s+(?:like|love|say|rather|be|go|do|have|never|probably|really|guess|prefer|want|hate)\b"#), "I'd"),
    (rx(#"(?:^|[.!?]\s+|\b(?:ok|okay|so|then|yeah|and|but)\s+)(lets)\s+(?:go|see|do|get|try|play|make|start|talk|meet|eat|just|not|say|hope|call|use|take|keep|stop|move|run|find|be)\b"#), "let's"),
]

private let subj = "(?:I|he|she|we|they|you|it)"
private let verbish = "(?:am|is|are|was|were|will|would|can|could|should|have|has|had|do|does|did|don't|didn't|doesn't|can't|couldn't|won't|wasn't|isn't|aren't|weren't|went|got|made|said|took|came|saw|left|ran|felt|knew|wanted|needed|had|lost|won|tried|decided|stayed|started|stopped|forgot|found|gave|told|asked|liked|loved|hated|need|want|like|love|hate|got|kept|fell|broke|bought|worked|played|looked|thought|called|finished|missed|\\w{3,}ed)"
private let contr = "(?:I'm|I've|I'll|I'd|he's|she's|it's|we're|we've|we'll|they're|they've|they'll|you're|you've|you'll|he'll|she'll|it'll)"
private let subordinators: Set<String> = ["if", "when", "because", "although", "though", "since", "while", "after", "before", "as", "once", "unless",
    "until", "till", "whenever", "wherever", "whether", "that", "who", "which", "what", "where", "why", "how", "whatever", "than", "like",
    "think", "thought", "know", "knew", "said", "say", "says", "guess", "hope", "believe", "mean", "wish", "told", "tell", "asked", "ask",
    "feel", "felt", "saw", "see", "realized", "heard", "swear", "bet", "sure", "glad", "sorry", "afraid", "figured", "doubt", "either", "neither", "both", "between"]
private let verbWord = rx("^(?:" + verbish + "|\\w{3,}ed)$")
private let startsIndependent = rx("^(?:" + subj + "|" + contr + "|this|that|these|those|my \\w+|the \\w+|our \\w+)\\s")

private let spliceRx = rx("(\\w+,\\s+(?:" + subj + "\\s+" + verbish + "|" + contr + "|(?:my|the|our|his|her|their)\\s+[\\w']+\\s+(?:\\w+\\s+)?(?:is|are|was|were|will|would|can|can't|won't|didn't|doesn't|isn't|wasn't|has|had)))\\b(?!\\s+(?:know|think|guess|mean|suppose|believe|hope|tell|assure|promise|swear|bet)\\b)")
private let conjRx = rx("(\\w+)\\s+(?:but|so|and|or)\\s+(?:" + subj + "\\s+" + verbish + "|" + contr + ")\\b")
private let introClauseRx = rx("^(?:if|when|because|although|since|while|after|before|once|unless|whenever|even though)\\s+(?:I|he|she|we|they|you|it|my \\w+|the \\w+)\\s+(?:\\w+\\s+){0,5}?(\\w+)\\s+(?:(?:I|he|she|we|they|you)\\s+(?:will|would|can|could|should|am|is|are|was|were|went|felt|had to|got|left|started|decided|need|want|just|always|never|usually)|I'm|I'll|I'd|we'll|we're|you'll|they'll|he'll|she'll)\\b")
private let introWordRx = rx("^(Unfortunately|Fortunately|Luckily|Sadly|Meanwhile|Afterwards|Eventually|Obviously|Apparently|Honestly|Actually|Basically|Personally|Overall|In fact|In addition|As a result|By the way|Yes|No|Yeah|Well|Oh)\\s+(?:" + subj + "|" + contr + "|the|this|that|there|my|our)\\b")
private let questionRx = rx("^(?:(?:do|does|did|are|is|can|could|would|will|has|was|don't|didn't|isn't|aren't|can't|won't)\\s+(?:you|he|she|it|we|they|I|there|this|that|anyone|someone|your \\w+|the \\w+)\\b|(?:what|where|when|why|how|who)(?:'s|\\s+(?:is|are|do|does|did|can|could|would|will|should|was|were|time|kind|about|much|many|long|far|often))\\b)")
private let states = "Alabama|Alaska|Arizona|Arkansas|California|Colorado|Connecticut|Delaware|Florida|Georgia|Hawaii|Idaho|Illinois|Indiana|Iowa|Kansas|Kentucky|Louisiana|Maine|Maryland|Massachusetts|Michigan|Minnesota|Mississippi|Missouri|Montana|Nebraska|Nevada|New Hampshire|New Jersey|New Mexico|New York|North Carolina|North Dakota|Ohio|Oklahoma|Oregon|Pennsylvania|Rhode Island|South Carolina|South Dakota|Tennessee|Texas|Utah|Vermont|Virginia|Washington|West Virginia|Wisconsin|Wyoming"
private let days = "Monday|Tuesday|Wednesday|Thursday|Friday|Saturday|Sunday"
private let months = "January|February|March|April|May|June|July|August|September|October|November|December"
private let people = "mom|dad|mother|father|brother|sister|friend|teacher|coach|grandma|grandpa|uncle|aunt|cousin|boss|neighbor|roommate|girlfriend|boyfriend|wife|husband|son|daughter|dog|cat"
private let things = "car|house|phone|room|laptop|computer|birthday|name|job|truck|bike|office|class|place|apartment|dog|cat|friend|advice|idea|fault|turn|number|food|bed|toy|bowl|account|email|wallet|keys|shoes|jacket|team"

private struct Simple {
    let rule: String, kind: String, re: NSRegularExpression, message: String, fix: (String) -> [String]
}
private let simple: [Simple] = [
    Simple(rule: "SpaceBeforePunctuation", kind: "Punctuation", re: rx(#"(\w+[ ]+[,.!?])(?![.,:;()\-\w])"#), message: "No space before punctuation.") {
        [$0.replacingOccurrences(of: " ", with: "")] },
    Simple(rule: "SpaceAfterPunctuation", kind: "Punctuation", re: rx(#"(?<![\w.@/:,-])([A-Za-z]{2,},[A-Za-z]{2,})(?![\w@/])"#), message: "Put a space after a comma.") {
        [$0.replacingOccurrences(of: ",", with: ", ")] },
    Simple(rule: "SpaceAfterPunctuation", kind: "Punctuation", re: rx(#"(?<![\w.@/:-])([a-z]{2,}[.!?][A-Z][a-z]+)(?![\w@/.(])"#, []), message: "Put a space between sentences.") { w in
        var o = ""; for c in w { o.append(c); if ".!?".contains(c) { o.append(" ") } }; return [o] },
    Simple(rule: "DoubledPunctuation", kind: "Punctuation", re: rx(#"(\w+(?:,,+|;;+|,\.))(?=\s|$)"#), message: "One punctuation mark is enough here.") { w in
        let word = w.prefix { $0.isLetter || $0.isNumber || $0 == "_" }; return [word + (w.hasSuffix(".") ? "." : w.contains(";") ? ";" : ",")] },
    Simple(rule: "CommaBeforeQuote", kind: "Punctuation", re: rx(#"\b(?:I|[Hh]e|[Ss]he|[Ww]e|[Tt]hey|[A-Z][a-z]+)\s+(said|asked|replied|yelled|whispered|answered)\s+["“](?:[A-Z]|(?:are|is|do|did|can|what|where|why|how|i|we|you|no|yes|hey|stop|go)\b)"#, []), message: "Put a comma between \"said\" and the quote.") { [$0 + ","] },
    Simple(rule: "CityStateComma", kind: "Punctuation", re: rx("\\b(?:in|from|to|near|of)\\s+(?!North|South|East|West|Northern|Southern|Eastern|Western|Central|Upstate|Downtown|The|New|Rural|Coastal)([A-Z][a-z]+)\\s+(?:" + states + ")\\b(?!\\s+(?:University|State|County|Avenue|Street|Ave|St|City))", []),
           message: "Comma between a city and its state.") { [$0 + ","] },
    Simple(rule: "DateComma", kind: "Punctuation", re: rx("\\b(" + days + ")\\s+(?:" + months + ")\\s+\\d", []), message: "Comma between the day and the date.") { [$0 + ","] },
    Simple(rule: "DateComma", kind: "Punctuation", re: rx("\\b((?:" + months + ")\\s+\\d{1,2})\\s+(?:19|20)\\d\\d\\b", []), message: "Comma between the day and the year.") { [$0 + ","] },
    Simple(rule: "PossessiveApostrophe", kind: "Punctuation", re: rx("\\b(?:my|your|his|her|our|their)\\s+((?:" + people + ")s)\\s+(?:\\w+\\s+)?(?:" + things + ")\\b(?=\\s*[.,!?]|\\s*$|\\s+(?:is|was|and|to|in|at|for|broke|died|today|again|yesterday|because)\\b)"),
           message: "Something belongs to them, so it needs an apostrophe.") { w in [String(w.dropLast()) + "'s", w + "'"] },
    Simple(rule: "PluralApostrophe", kind: "Punctuation", re: rx(#"\b(?:two|three|four|five|six|seven|eight|nine|ten|many|several|these|those|few|some|\d{1,2})\s+([a-z]{3,}['’]s)(?=\s*[.,!?;]|\s*$)"#, []), message: "Plurals don't take an apostrophe.") {
        [plainApostrophe($0).replacingOccurrences(of: "'s", with: "s")] },
    Simple(rule: "PluralApostrophe", kind: "Punctuation", re: rx(#"\b(?:the|in the)\s+((?:1[5-9]|20)\d0['’]s)\b"#), message: "Decades don't take an apostrophe.") {
        [plainApostrophe($0).replacingOccurrences(of: "'s", with: "s")] },
    Simple(rule: "TitleCapital", kind: "Capitalization", re: rx(#"\b((?:mr|mrs|ms|dr)\.)\s+[A-Za-z]{2,}"#, []), message: "Titles before a name are capitalized.") { [$0.prefix(1).uppercased() + $0.dropFirst()] },
    Simple(rule: "FamilyLowercase", kind: "Capitalization", re: rx(#"\b(?:[Mm]y|[Yy]our|[Hh]is|[Hh]er|[Oo]ur|[Tt]heir)\s+(Mom|Dad|Mother|Father|Brother|Sister|Grandma|Grandpa|Uncle|Aunt|Cousin|Friend|Teacher|Coach)\b(?!\s+[A-Z])"#, []),
           message: "After my, your, his or her it's a regular noun, so lowercase. Capitalize it when it stands in for a name: \"I asked Dad.\"") { [$0.lowercased()] },
    Simple(rule: "ProperNoun", kind: "Capitalization", re: rx(#"\b(?:on|in|at|use|used|using|from|via|watched|watching|play|played|playing|download|downloaded)\s+(google|netflix|instagram|snapchat|discord|spotify|reddit|twitter|facebook|tiktok|amazon|minecraft|roblox|fortnite)\b"#, []), message: "Names of companies and products are capitalized.") {
        [$0 == "tiktok" ? "TikTok" : $0.capitalized] },
]

private let sentenceRx = rx(#"(?:[^.!?\n]|[.!?]+(?=[^\s.!?"”')]))+(?:[.!?]+|$|\n)"#, [])

func punctuationSlips(_ p: String) -> [Slip] {
    let ns = p as NSString, all = NSRange(location: 0, length: ns.length)
    var out: [Slip] = []
    func add(_ r: NSRange, _ rule: String, _ kind: String, _ msg: String, _ fixes: [String]) {
        guard r.location != NSNotFound, r.length > 0, !out.contains(where: { NSIntersectionRange($0.range, r).length > 0 }) else { return }
        let w = ns.substring(with: r)
        let f = fixes.filter { $0 != w }
        if !f.isEmpty { out.append(Slip(range: r, rule: rule, kind: kind, message: msg, wrong: w, fixes: f)) }
    }
    let apostrophe = "Contractions need an apostrophe where the letters dropped out."
    for m in contractionRx.matches(in: p, range: all) {
        let w = ns.substring(with: m.range(at: 1))
        if w.count > 2, w == w.uppercased() { continue }     // WONT, IVE: shouting or an acronym
        if w == "IM" || w == "HES" { continue }
        add(m.range(at: 1), "MissingApostrophe", "Punctuation", apostrophe, [matchCase(contractions[w.lowercased()]!, like: w)])
    }
    for (re, fix) in guardedContractions { for m in re.matches(in: p, range: all) {
        add(m.range(at: 1), "MissingApostrophe", "Punctuation", apostrophe, [matchCase(fix, like: ns.substring(with: m.range(at: 1)))]) } }
    for s in simple { for m in s.re.matches(in: p, range: all) { add(m.range(at: 1), s.rule, s.kind, s.message, s.fix(ns.substring(with: m.range(at: 1)))) } }

    for m in sentenceRx.matches(in: p, range: all) {
        // trim to the sentence itself
        var a = m.range.location, b = NSMaxRange(m.range)
        while a < b, [32, 9, 10, 13].contains(ns.character(at: a)) { a += 1 }
        while b > a, [32, 9, 10, 13].contains(ns.character(at: b - 1)) { b -= 1 }
        guard b - a > 5 else { continue }
        let sr = NSRange(location: a, length: b - a)
        let raw = ns.substring(with: sr), s = plainApostrophe(raw), sns = s as NSString, full = NSRange(location: 0, length: sns.length)
        guard sns.length == sr.length, !s.contains("\""), !s.contains("“"), !s.contains("("), !s.contains(":") else { continue }
        func shift(_ r: NSRange) -> NSRange { NSRange(location: r.location + a, length: r.length) }
        func words(_ t: String) -> [String] { t.lowercased().split { !($0.isLetter || $0 == "'") }.map(String.init) }
        /// The text before `at` reads as a complete sentence of its own.
        func independent(before at: Int, min: Int) -> Bool {
            let head = sns.substring(to: at), w = words(head)
            // "The only Whig in the delegation, he was…" has no verb yet, so it isn't a sentence
            let hasVerb = w.dropFirst().contains { verbWord.firstMatch(in: $0, range: NSRange(location: 0, length: ($0 as NSString).length)) != nil } || (w.first ?? "").contains("'")
            let pronounStart = ["i", "he", "she", "we", "they", "you", "it"].contains(w.first ?? "")
            return (hasVerb || pronounStart) && w.count >= min && !head.contains(",") && !head.contains(";") && startsIndependent.firstMatch(in: head, range: NSRange(location: 0, length: (head as NSString).length)) != nil
                && !w.contains(where: subordinators.contains)
        }

        if let m = spliceRx.firstMatch(in: s, range: full) {
            let r = m.range(at: 1), t = sns.substring(with: r), comma = (t as NSString).range(of: ",").location
            if independent(before: r.location + comma, min: 3), !sns.substring(from: NSMaxRange(r)).contains(",") {
                let first = (t as NSString).substring(to: comma), rest = (t as NSString).substring(from: comma + 1).trimmingCharacters(in: .whitespaces)
                add(shift(r), "CommaSplice", "Punctuation", "Two full sentences joined by only a comma. Use a period, a semicolon, or add a word like \"and\".",
                    [first + ". " + rest.prefix(1).uppercased() + rest.dropFirst(), first + "; " + rest, first + ", and " + rest])
            }
        }
        if let m = conjRx.firstMatch(in: s, range: full) {
            let r = m.range(at: 1), word = sns.substring(with: r).lowercased()
            let joiner = words(sns.substring(with: m.range)).dropFirst().first ?? ""
            let pronoun = ["i", "he", "she", "we", "they", "you", "it", "me", "him", "her", "them"].contains(word)
            // "it and" or "she and I": can't tell a joined subject from a new sentence
            let risky = (joiner == "and" || joiner == "or") && (pronoun || sns.substring(with: r).first?.isUppercase == true)
            // "so they could follow" means "so that", no comma
            let soThat = joiner == "so" && ["could", "can", "will", "would", "won't", "can't", "couldn't", "wouldn't", "don't", "didn't"].contains(words(sns.substring(with: m.range)).last ?? "")
            if !risky, !soThat, independent(before: NSMaxRange(r), min: joiner == "and" || joiner == "or" ? 4 : 3) {
                add(shift(r), "CommaBeforeConjunction", "Punctuation", "Both halves could be their own sentence, so put a comma before \"\(joiner)\".", [ns.substring(with: shift(r)) + ","])
            }
        }
        if !s.contains(","), let m = introClauseRx.firstMatch(in: s, range: full) {
            let r = m.range(at: 1), head = words(sns.substring(to: NSMaxRange(r)))
            if !head.dropFirst().contains(where: subordinators.contains), !["and", "or", "but", "to", "the", "a", "an", "of", "than"].contains(head.last ?? "") {
                add(shift(r), "CommaAfterIntro", "Punctuation", "When a sentence opens with an if / when / because part, put a comma where the main part starts.", [ns.substring(with: shift(r)) + ","])
            }
        }
        if let m = introWordRx.firstMatch(in: s, range: full) {
            add(shift(m.range(at: 1)), "CommaAfterIntro", "Punctuation", "Put a comma after an opening word or phrase like this.", [ns.substring(with: shift(m.range(at: 1))) + ","])
        }
        if s.hasSuffix("."), !s.hasSuffix(".."), !s.contains(","), !s.contains(";"), questionRx.firstMatch(in: s, range: full) != nil, words(s).count <= 14 {
            let last = sns.range(of: #"[\w']+\.$"#, options: .regularExpression)
            let w = words(s)
            // "What is done is done." / "How it works." are statements
            let looksLikeStatement = ["what", "who", "how", "where", "when", "why"].contains(w[0].replacingOccurrences(of: "'s", with: ""))
                && w.dropFirst(3).contains { ["is", "are", "was", "were", "matters", "depends", "counts"].contains($0) }
            let abbreviations: Set<String> = ["etc", "vs", "mr", "mrs", "dr", "st", "inc", "jr", "sr", "no", "ave", "dept", "approx"]
            let token = s.split(separator: " ").last.map { $0.dropLast().lowercased() } ?? ""
            if last.location != NSNotFound, !looksLikeStatement, !token.contains("."), !abbreviations.contains(token), token.count > 1 {
                add(shift(last), "QuestionMark", "Punctuation", "This is a question.", [String(ns.substring(with: shift(last)).dropLast()) + "?"])
            }
        }
        // A question with nothing after it, once the line is finished
        if b < ns.length, let c = s.last, c.isLetter, words(s).count >= 4, words(s).count <= 14, !s.contains(","),
           sns.length > 0, ns.substring(from: b).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, [10, 13].contains(ns.character(at: ns.length - 1)),
           let qm = questionRx.firstMatch(in: s, range: full), ["can", "could", "would", "will", "do", "does", "did", "are", "is"].contains(words(sns.substring(with: qm.range)).first ?? "") {
            let last = sns.range(of: #"[\w']+$"#, options: .regularExpression)
            add(shift(last), "QuestionMark", "Punctuation", "This is a question.", [ns.substring(with: shift(last)) + "?"])
        }
        // A finished paragraph (there's a line after it) that just stops
        if b < ns.length, [10, 13].contains(ns.character(at: ns.length - 1)), ns.substring(from: b).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let lastCh = s.last, lastCh.isLetter, a > 0, let lw = s.split(separator: " ").last, lw.first?.isLowercase == true, s.first?.isUppercase == true,
           !["in", "the", "a", "an", "of", "to", "and", "or", "but", "for", "with", "at", "on", "by", "from", "is", "was", "are", "that", "than", "as"].contains(String(lw)), words(s).count >= 4, words(s).count < 60, s.first?.isLetter == true {
            let last = sns.range(of: #"[\w']+$"#, options: .regularExpression)
            let w = ns.substring(with: shift(last))
            add(shift(last), "MissingPeriod", "Punctuation", "The sentence needs something to end it.", [w + ".", w + "?", w + "!"])
        }
    }
    return out
}

let punctuationTitles = [
    "MissingApostrophe": "Missing apostrophes (dont, im)", "CommaSplice": "Comma splices", "CommaBeforeConjunction": "Comma before but / so / and",
    "CommaAfterIntro": "Comma after an opener", "DiscourseMarkers": "Comma after an opener", "QuestionMark": "Question marks", "MissingPeriod": "Missing period",
    "SpaceBeforePunctuation": "Space before punctuation", "SpaceAfterPunctuation": "No space after punctuation", "DoubledPunctuation": "Doubled punctuation",
    "CommaBeforeQuote": "Comma before a quote", "CityStateComma": "Comma between city and state", "DateComma": "Commas in dates",
    "PossessiveApostrophe": "Possessive apostrophes (my mom's car)", "PluralApostrophe": "Apostrophes in plurals",
    "ProperNoun": "Capitalizing names", "TitleCapital": "Capitalizing Mr. / Dr.", "FamilyLowercase": "my dad vs. Dad", "OrthographicConsistency": "Capitalizing names"]

/// Sentences to fix, so these can be practiced even without saved writing.
let fixBank: [String: [(String, String)]] = [
    "MissingApostrophe": [("I dont know where it is.", "I don't know where it is."), ("Im almost done.", "I'm almost done."), ("We cant find the remote.", "We can't find the remote."), ("Thats what she said.", "That's what she said.")],
    "CommaSplice": [("The store was closed, we went home.", "The store was closed. We went home."), ("I finished the lab, it took two hours.", "I finished the lab. It took two hours."), ("She called me, I didn't hear it.", "She called me. I didn't hear it.")],
    "CommaBeforeConjunction": [("I wanted to go but I had homework.", "I wanted to go, but I had homework."), ("The bus was late so we walked.", "The bus was late, so we walked."), ("He fixed the robot and we won the match.", "He fixed the robot, and we won the match.")],
    "CommaAfterIntro": [("If it rains we will stay inside.", "If it rains, we will stay inside."), ("When I got home I was exhausted.", "When I got home, I was exhausted."), ("Unfortunately we lost.", "Unfortunately, we lost.")],
    "QuestionMark": [("Are you coming tonight.", "Are you coming tonight?"), ("What time is it.", "What time is it?"), ("Did you finish the lab.", "Did you finish the lab?")],
    "MissingPeriod": [("The test went well. I think I passed", "The test went well. I think I passed."), ("We left early. It was getting dark", "We left early. It was getting dark.")],
    "SpaceBeforePunctuation": [("That was fun !", "That was fun!"), ("Bring water , snacks and a hat.", "Bring water, snacks and a hat.")],
    "SpaceAfterPunctuation": [("We won,then we left.", "We won, then we left."), ("It's done.Now we wait.", "It's done. Now we wait.")],
    "DoubledPunctuation": [("First,, plug it in.", "First, plug it in."), ("Stop,, look and listen.", "Stop, look and listen.")],
    "CommaBeforeQuote": [("She said \"Hurry up.\"", "She said, \"Hurry up.\""), ("He asked \"Where to?\"", "He asked, \"Where to?\"")],
    "CityStateComma": [("We flew to Austin Texas.", "We flew to Austin, Texas."), ("She's from Portland Oregon.", "She's from Portland, Oregon.")],
    "DateComma": [("It's due Friday March 6.", "It's due Friday, March 6."), ("It opened on June 4 2021.", "It opened on June 4, 2021.")],
    "PossessiveApostrophe": [("I borrowed my moms car.", "I borrowed my mom's car."), ("That's my brothers room.", "That's my brother's room.")],
    "PluralApostrophe": [("We have three dog's.", "We have three dogs."), ("Music from the 1990's is great.", "Music from the 1990s is great.")],
    "ProperNoun": [("We leave on monday.", "We leave on Monday."), ("I'm taking english next year.", "I'm taking English next year."), ("She moved to texas in january.", "She moved to Texas in January.")],
    "TitleCapital": [("I have dr. Lee for chemistry.", "I have Dr. Lee for chemistry."), ("Ask mr. Brown.", "Ask Mr. Brown.")],
    "FamilyLowercase": [("My Dad drove us.", "My dad drove us."), ("I called my Mom.", "I called my mom.")],
    "CapitalizePersonalPronouns": [("She and i are partners.", "She and I are partners."), ("Then i left.", "Then I left.")],
    "SentenceCapitalization": [("It worked. then it broke.", "It worked. Then it broke."), ("we should test it again.", "We should test it again.")],
    "AnA": [("I waited a hour.", "I waited an hour."), ("It's an unique idea.", "It's a unique idea.")],
]
let caseSensitiveRules: Set<String> = ["ProperNoun", "TitleCapital", "FamilyLowercase", "CapitalizePersonalPronouns", "SentenceCapitalization", "OrthographicConsistency"]
