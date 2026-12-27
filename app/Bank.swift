import Foundation

/// Word mix-ups with a one-line way to remember them and drill sentences.
struct Mixup {
    let id: String
    let words: [String]
    let lesson: String
    let drills: [(String, String)]   // "___" marks the blank
    var title: String { words.joined(separator: " / ") }
}

let mixups: [Mixup] = [
    Mixup(id: "there", words: ["there", "their", "they're"],
          lesson: "They're = they are. Their = belongs to them. There = a place (it has \"here\" in it).",
          drills: [("I left my bag over ___.", "there"), ("___ going to be late again.", "they're"), ("The twins lost ___ keys.", "their"),
                   ("Is ___ any pizza left?", "there"), ("I think ___ mad at me.", "they're"), ("The players grabbed ___ helmets.", "their"),
                   ("We parked ___ because ___ lot was full.", "their"), ("Tell me when ___ ready.", "they're")].filter { $0.0.components(separatedBy: "___").count == 2 }),
    Mixup(id: "your", words: ["your", "you're"],
          lesson: "Say \"you are\" out loud. If it still makes sense, it's you're.",
          drills: [("Is that ___ jacket?", "your"), ("Text me when ___ home.", "you're"), ("I can't believe ___ leaving.", "you're"),
                   ("What's ___ favorite class?", "your"), ("___ the only one who knows.", "you're"), ("Don't forget ___ charger.", "your")]),
    Mixup(id: "its", words: ["its", "it's"],
          lesson: "It's = it is or it has. Its = belongs to it. If \"it is\" doesn't fit, drop the apostrophe.",
          drills: [("The phone lost ___ signal.", "its"), ("___ been a long week.", "it's"), ("I think ___ going to rain.", "it's"),
                   ("The team played ___ best game.", "its"), ("The cat licked ___ paw.", "its"), ("Let me know if ___ broken.", "it's")]),
    Mixup(id: "then", words: ["then", "than"],
          lesson: "Than compares. Then is about time (then and when both have an e).",
          drills: [("She's taller ___ me.", "than"), ("Finish this, ___ we can go.", "then"), ("I'd rather walk ___ wait.", "than"),
                   ("Back ___ it was cheaper.", "then"), ("It took longer ___ I thought.", "than"), ("If it's open, ___ let's eat there.", "then")]),
    Mixup(id: "to", words: ["to", "too", "two"],
          lesson: "Too = also, or more than enough (it has too many o's). Two = 2. Everything else is to.",
          drills: [("This is ___ spicy for me.", "too"), ("I'm going ___ the gym.", "to"), ("We need ___ more chairs.", "two"),
                   ("Can I come ___?", "too"), ("I forgot ___ charge it.", "to"), ("You're driving ___ fast.", "too")]),
    Mixup(id: "affect", words: ["affect", "effect"],
          lesson: "Affect is the Action. Effect is the End result.",
          drills: [("Does caffeine ___ your sleep?", "affect"), ("The change had no ___ on the score.", "effect"), ("Don't let it ___ your mood.", "affect"),
                   ("One side ___ is drowsiness.", "effect"), ("How will this ___ my grade?", "affect"), ("The ___ was immediate.", "effect")]),
    Mixup(id: "lose", words: ["lose", "loose"],
          lesson: "Lose has lost an o. Loose rhymes with goose and means not tight.",
          drills: [("Don't ___ your ticket.", "lose"), ("This screw is ___.", "loose"), ("We can't ___ this game.", "lose"),
                   ("I like ___ jeans.", "loose"), ("Did you ___ your phone again?", "lose"), ("The dog got ___.", "loose")]),
    Mixup(id: "whose", words: ["whose", "who's"],
          lesson: "Who's = who is or who has. Whose asks who owns it.",
          drills: [("___ phone is ringing?", "whose"), ("___ coming tonight?", "who's"), ("I know someone ___ been there.", "who's"),
                   ("She's the one ___ car broke down.", "whose"), ("Guess ___ back.", "who's"), ("___ turn is it?", "whose")]),
    Mixup(id: "accept", words: ["accept", "except"],
          lesson: "Except = excluding (both start with ex). Accept = take or agree to.",
          drills: [("Everyone came ___ Sam.", "except"), ("I ___ your apology.", "accept"), ("Do they ___ cash?", "accept"),
                   ("It's open every day ___ Monday.", "except"), ("She didn't ___ the offer.", "accept"), ("All good, ___ for one typo.", "except")]),
    Mixup(id: "have", words: ["have", "of"],
          lesson: "It's should have, could have, would have. \"Should of\" is just how should've sounds.",
          drills: [("I should ___ left earlier.", "have"), ("You could ___ called.", "have"), ("It would ___ been fine.", "have"),
                   ("He's one ___ my friends.", "of"), ("We might ___ missed it.", "have"), ("I'm sick ___ waiting.", "of")]),
    Mixup(id: "were", words: ["were", "we're", "where"],
          lesson: "We're = we are. Where = a place (it has \"here\" in it). Were = past tense of are.",
          drills: [("___ almost there.", "we're"), ("___ did you park?", "where"), ("They ___ asleep already.", "were"),
                   ("I forgot ___ I put it.", "where"), ("You ___ right.", "were"), ("Tell him ___ outside.", "we're")]),
    Mixup(id: "fewer", words: ["fewer", "less"],
          lesson: "Fewer for things you can count (fewer games). Less for things you can't (less time).",
          drills: [("I made ___ mistakes this time.", "fewer"), ("We have ___ time than I thought.", "less"), ("___ people showed up.", "fewer"),
                   ("Use ___ salt.", "less"), ("There are ___ cars today.", "fewer"), ("It took ___ effort.", "less")]),
    Mixup(id: "number", words: ["number", "amount"],
          lesson: "Number for things you can count. Amount for things you can't.",
          drills: [("The ___ of students doubled.", "number"), ("That's a huge ___ of water.", "amount"), ("A large ___ of games were rained out.", "number"),
                   ("What ___ of money do you need?", "amount"), ("Cut the ___ of questions.", "number"), ("It takes a fair ___ of patience.", "amount")]),
    Mixup(id: "me", words: ["I", "me"],
          lesson: "Take the other person out and see which sounds right. \"Give it to me\", so \"give it to Sam and me\".",
          drills: [("She sent it to Alex and ___.", "me"), ("Alex and ___ are leaving.", "I"), ("Between you and ___, it was bad.", "me"),
                   ("My brother and ___ built it.", "I"), ("Come with Dana and ___.", "me"), ("You and ___ should talk.", "I")]),
    Mixup(id: "apart", words: ["a part", "apart"],
          lesson: "A part = a piece of something. Apart = separated. They're nearly opposites.",
          drills: [("I want to be ___ of the team.", "a part"), ("The toy fell ___.", "apart"), ("We live miles ___.", "apart"),
                   ("It's ___ of growing up.", "a part"), ("I took the laptop ___.", "apart"), ("She played ___ in it.", "a part")]),
    Mixup(id: "past", words: ["past", "passed"],
          lesson: "Passed is the verb (pass + ed). Past is everything else: time, place, direction.",
          drills: [("I ___ the test!", "passed"), ("We drove ___ your house.", "past"), ("It's ___ midnight.", "past"),
                   ("She ___ me the ball.", "passed"), ("In the ___, it was free.", "past"), ("Two weeks have ___.", "passed")]),
    Mixup(id: "weather", words: ["weather", "whether"],
          lesson: "Whether = if. Weather has \"eat\" in it, and you eat outside when it's nice.",
          drills: [("I don't know ___ to go.", "whether"), ("The ___ is awful.", "weather"), ("Ask him ___ it's done.", "whether"),
                   ("Check the ___ first.", "weather"), ("___ or not you agree, it's happening.", "whether"), ("Cold ___ kills my battery.", "weather")]),
    Mixup(id: "quite", words: ["quite", "quiet"],
          lesson: "Quiet has two syllables (qui-et). Quite means fairly or completely.",
          drills: [("The library is ___.", "quiet"), ("I'm ___ sure.", "quite"), ("It's not ___ done.", "quite"),
                   ("Be ___, they're sleeping.", "quiet"), ("That was ___ a game.", "quite"), ("A ___ night in.", "quiet")]),
    Mixup(id: "advice", words: ["advice", "advise"],
          lesson: "Advice is the thing you give (rhymes with ice). Advise is the verb (rhymes with wise).",
          drills: [("Can I get some ___?", "advice"), ("I'd ___ you to wait.", "advise"), ("Good ___ is free.", "advice"),
                   ("Doctors ___ more sleep.", "advise"), ("I took your ___.", "advice"), ("What would you ___?", "advise")]),
    Mixup(id: "breath", words: ["breath", "breathe"],
          lesson: "Breathe is the verb and has the extra e. Breath is the noun.",
          drills: [("Take a deep ___.", "breath"), ("I can't ___ in here.", "breathe"), ("Hold your ___.", "breath"),
                   ("Remember to ___.", "breathe"), ("I was out of ___.", "breath"), ("Let it ___ for a minute.", "breathe")]),
    Mixup(id: "principal", words: ["principal", "principle"],
          lesson: "The principal is your pal. A principle is a rule.",
          drills: [("The ___ cancelled the assembly.", "principal"), ("It's against my ___s.", "principle"), ("The ___ reason is cost.", "principal"),
                   ("I refuse on ___.", "principle"), ("She met with the ___.", "principal"), ("It's a basic ___ of physics.", "principle")]),
]

func plainApostrophe(_ s: String) -> String { s.replacingOccurrences(of: "’", with: "'") }

/// What a slip gets filed under, so "definately" on Monday and "definatly" on Friday count as one habit.
struct HabitID {
    var key: String, type: String, title: String

    static func of(_ s: Slip, right: String?) -> HabitID {
        let right = plainApostrophe(right ?? s.fixes.first ?? "")
        // strip the words both sides share: "to loose" -> "to lose" is really loose -> lose
        var a = plainApostrophe(s.wrong).lowercased().split(separator: " ").map(String.init)
        var b = right.lowercased().split(separator: " ").map(String.init)
        while let x = a.first, let y = b.first, x == y, a.count > 1, b.count > 1 { a.removeFirst(); b.removeFirst() }
        while let x = a.last, let y = b.last, x == y, a.count > 1, b.count > 1 { a.removeLast(); b.removeLast() }
        func stem(_ w: String) -> [String] { [w, w.replacingOccurrences(of: "ffected", with: "ffect"), w.replacingOccurrences(of: "ffects", with: "ffect")] }
        let wa = a.joined(separator: " "), wb = b.joined(separator: " ")
        if s.rule != "MissingApostrophe", s.group != .caps, wa != wb, let m = mixups.first(where: { m in
            let set = m.words.map { $0.lowercased() }
            return stem(wa).contains(where: set.contains) && stem(wb).contains(where: set.contains) }) {
            return HabitID(key: "mix:" + m.id, type: "mix", title: m.title)
        }
        let byRule = ["APart": "apart", "ModalOf": "have", "AndIObject": "me", "MeAndSubject": "me"]
        if let id = byRule[s.rule], let m = mixups.first(where: { $0.id == id }) {
            return HabitID(key: "mix:" + m.id, type: "mix", title: m.title)
        }
        if (s.isSpelling || s.rule == "OpenCompounds" || s.group == .spelling), !right.isEmpty {
            let w = s.isSpelling && right.first?.isUppercase == true && s.wrong.first?.isLowercase == true ? right : right.lowercased()
            return HabitID(key: "spell:" + w.lowercased(), type: "spell", title: w)
        }
        return HabitID(key: "rule:" + s.rule, type: "rule", title: ruleTitle(s.rule))
    }
}

private let ruleTitles = ["AnA": "a vs. an", "RepeatedWords": "Doubled words", "PronounVerbAgreement": "Verb doesn't match the pronoun",
    "PronounInflectionBe": "was / were with the wrong pronoun", "SimplePastToPastParticiple": "have went → have gone",
    "DoubleNegative": "Double negatives", "CouldCareLess": "couldn't care less", "CapitalizePersonalPronouns": "Lowercase i",
    "SentenceCapitalization": "Capital at the start of a sentence"]

func ruleTitle(_ r: String) -> String {
    if let t = ruleTitles[r] ?? punctuationTitles[r] { return t }
    var out = ""
    for c in r { if c.isUppercase, !out.isEmpty { out += " " + c.lowercased() } else { out.append(c) } }
    return out
}

/// Plain-language versions of Harper's terser messages.
let ruleLessons = [
    "AnA": "Go by sound, not spelling. \"An\" before a vowel sound (an hour, an apple), \"a\" before a consonant sound (a unique idea).",
    "RepeatedWords": "The same word twice in a row. Easy to miss at a line break.",
    "PronounVerbAgreement": "He, she and it take doesn't / has / goes. I, you, we and they take don't / have / go.",
    "PronounInflectionBe": "I/he/she/it was. You/we/they were.",
    "SimplePastToPastParticiple": "After have/has/had, use the third form: gone, seen, done, eaten, written.",
    "CapitalizePersonalPronouns": "\"I\" is always a capital, wherever it is in the sentence.",
    "SentenceCapitalization": "Every sentence starts with a capital letter.",
    "DoubleNegative": "Two negatives cancel out. Use one: \"don't know anything\" or \"know nothing\".",
]
func lesson(for s: Slip, habit: HabitID) -> String {
    if let m = mixups.first(where: { "mix:" + $0.id == habit.key }) { return m.lesson }
    if habit.type == "spell" { return "" }
    return ruleLessons[s.rule] ?? s.message
}
