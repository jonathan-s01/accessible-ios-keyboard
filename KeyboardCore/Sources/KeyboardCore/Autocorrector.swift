import CoreGraphics
import Foundation

/// Where the fingers landed for the letters of one word, so autocorrect can tell a tap that was nearly
/// on a neighbouring key from one that was clearly on the key typed. Kept in memory for the word being
/// typed only.
public struct TapEvidence: Sendable, Equatable {
    /// One point per typed letter, in the same space as `centers`.
    public var points: [CGPoint]
    /// The centre of each letter key.
    public var centers: [Character: CGPoint]
    /// A key width and a row height, the units distances are measured in.
    public var unit: CGSize

    public init(points: [CGPoint], centers: [Character: CGPoint], unit: CGSize) {
        self.points = points
        self.centers = centers
        self.unit = unit
    }

    /// How far a tap was from a key's centre, in key widths and row heights (1 is a whole key away).
    func distance(from index: Int, to letter: Character) -> Double? {
        guard points.indices.contains(index), let centre = centers[letter],
              unit.width > 0, unit.height > 0 else { return nil }
        return hypot((points[index].x - centre.x) / unit.width, (points[index].y - centre.y) / unit.height)
    }
}

/// Fixes likely typing mistakes in one finished word. It only looks one mistake away, so it
/// stays quick and rarely changes something the person meant.
public struct Autocorrector: Sendable {
    private enum CapitalPattern {
        case allCapitals
        case firstCapital
        case lower
    }

    /// Each word under its lowercased form, kept with the highest logCount for that form.
    private let entries: [String: (word: String, logCount: Double)]
    /// Lowercased words that are never offered as a correction. Typed in full, they are known
    /// words, so they are left alone.
    private let neverSuggest: Set<String>

    /// A three-letter typo may only gain a missing letter to become a word at least this common
    /// (about the 5,000 most used), so short typos don't land on rare words.
    private let commonCutoff: Double

    private static let commonRank = 5000

    /// Two slips in one word are only corrected when the best word beats the next best by this much
    /// (in ln of how common the words are), and every slip was a tap this close to the other key.
    static let twoSlipMargin = 2.0
    static let twoSlipMaxDistance = 0.9
    /// With tap positions, any correction needs to beat the next best word by this much, or the word is left alone.
    static let touchConfidence = 1.0
    static let touchCostBase = 0.25
    static let touchCostPerKey = 1.5

    private static let alphabet: [Character] = Array("abcdefghijklmnopqrstuvwxyz")

    /// - Parameter words: each word with the natural log of its count. Words are lowercase
    ///   unless they always have capitals, such as "I" and "I'm".
    /// - Parameter neverSuggest: words never offered as a correction, such as swear words.
    public init(words: [(word: String, logCount: Double)], neverSuggest: Set<String> = []) {
        self.neverSuggest = Set(neverSuggest.map { $0.lowercased() })
        var store: [String: (word: String, logCount: Double)] = [:]
        for entry in words {
            let key = entry.word.lowercased()
            if let existing = store[key], existing.logCount >= entry.logCount {
                continue
            }
            store[key] = entry
        }
        entries = store
        let counts = store.values.map(\.logCount).sorted(by: >)
        commonCutoff = counts.isEmpty ? .infinity : counts[min(Self.commonRank, counts.count) - 1]
    }

    /// The word to use instead of `typed`, or nil to leave it alone.
    /// - Parameter neighbors: the letters next to each letter on the keyboard, all lowercase.
    /// - Parameter personal: the person's own pairs, checked first. A pair never overrides a word
    ///   in the dictionary unless the person marked it to.
    public func correction(for typed: String, neighbors: [Character: Set<Character>],
                           personal: PersonalCorrections? = nil, taps: TapEvidence? = nil) -> String? {
        guard !typed.isEmpty else { return nil }
        let typedChars = Array(typed)
        for ch in typedChars {
            guard ch == "'" || Self.isLetter(ch) else { return nil }
        }

        guard let pattern = Self.capitalPattern(of: typedChars) else { return nil }

        let key = typed.lowercased()
        if let pair = personal?.pair(for: key), entries[key] == nil || pair.overridesDictionary {
            let corrected = Self.applying(pattern, to: pair.intended)
            return corrected == typed ? nil : corrected
        }
        if let entry = entries[key] {
            let corrected = Self.applying(pattern, to: entry.word)
            let hasCapital = entry.word.contains { Self.isLetter($0) && $0.isUppercase }
            return corrected != typed && hasCapital ? corrected : nil
        }

        let keyChars = Array(key)
        let keyLetterCount = keyChars.filter(Self.isLetter).count
        if keyLetterCount == 1 { return nil }

        // Build every word one edit away from the key, keeping the cheapest way to reach each.
        var costs: [String: Double] = [:]
        func consider(_ candidate: String, _ cost: Double) {
            if let existing = costs[candidate] {
                costs[candidate] = min(existing, cost)
            } else {
                costs[candidate] = cost
            }
        }

        // Tap positions are used only when there is one for every letter of a word made of letters.
        let usableTaps: TapEvidence? = {
            guard let taps, taps.points.count == keyChars.count, keyChars.allSatisfy(Self.isLetter) else { return nil }
            return taps
        }()

        let onlyApostrophe = keyLetterCount == 2
        let noAddRemove = onlyApostrophe || keyLetterCount == 3
        let threeLetters = keyLetterCount == 3

        // Insert an apostrophe at any position.
        for i in 0...keyChars.count {
            var chars = keyChars
            chars.insert("'", at: i)
            consider(String(chars), 0.5)
        }

        if !onlyApostrophe {
            // Swap two letters that are side by side.
            for i in 0..<(keyChars.count - 1) {
                guard Self.isLetter(keyChars[i]), Self.isLetter(keyChars[i + 1]) else { continue }
                var chars = keyChars
                chars.swapAt(i, i + 1)
                consider(String(chars), 1.5)
            }

            // Replace a letter with one of its neighbors. With tap positions, a neighbor the finger
            // landed near costs less than one it landed far from.
            for (i, ch) in keyChars.enumerated() where Self.isLetter(ch) {
                for next in neighbors[ch] ?? [] {
                    var chars = keyChars
                    chars[i] = next
                    consider(String(chars), usableTaps.flatMap { Self.touchCost($0.distance(from: i, to: next)) } ?? 2)
                }
            }
        }

        if !noAddRemove {
            // Remove one letter.
            for (i, ch) in keyChars.enumerated() where Self.isLetter(ch) {
                var chars = keyChars
                chars.remove(at: i)
                let doubled = (i > 0 && keyChars[i - 1] == ch)
                    || (i + 1 < keyChars.count && keyChars[i + 1] == ch)
                consider(String(chars), doubled ? 2 : 3)
            }

            // Insert a letter a-z.
            for i in 0...keyChars.count {
                for letter in Self.alphabet {
                    var chars = keyChars
                    chars.insert(letter, at: i)
                    consider(String(chars), 2.5)
                }
            }

            // Replace a letter with any other letter a-z.
            for (i, ch) in keyChars.enumerated() where Self.isLetter(ch) {
                for letter in Self.alphabet where letter != ch {
                    var chars = keyChars
                    chars[i] = letter
                    consider(String(chars), 4.5)
                }
            }
        }

        if threeLetters {
            // A missing letter in a short word: only common words can be the answer.
            for i in 0...keyChars.count {
                for letter in Self.alphabet {
                    var chars = keyChars
                    chars.insert(letter, at: i)
                    let candidate = String(chars)
                    if let entry = entries[candidate], entry.logCount >= commonCutoff { consider(candidate, 2.5) }
                }
            }
        }

        // Score each known word and pick the highest, breaking ties alphabetically.
        var best: (word: String, key: String, score: Double)?
        var runnerUp = -Double.infinity
        for (candidate, cost) in costs {
            guard let entry = entries[candidate], !neverSuggest.contains(candidate) else { continue }
            let score = entry.logCount - 2 * cost
            if let current = best {
                if score > current.score || (score == current.score && candidate < current.key) {
                    runnerUp = max(runnerUp, current.score)
                    best = (entry.word, candidate, score)
                } else {
                    runnerUp = max(runnerUp, score)
                }
            } else {
                best = (entry.word, candidate, score)
            }
        }

        // Two neighbouring-key slips in one word, found only by tap position and only when sure.
        if let taps = usableTaps, keyChars.count >= 4, keyChars.count <= 15 {
            var doubleBest: (word: String, key: String, score: Double)?
            var second = -Double.infinity
            let options: [[(letter: Character, cost: Double)]] = keyChars.indices.map { i in
                (neighbors[keyChars[i]] ?? []).compactMap { next in
                    guard let d = taps.distance(from: i, to: next), d <= Self.twoSlipMaxDistance else { return nil }
                    return (next, Self.touchCost(d) ?? 2)
                }
            }
            for i in keyChars.indices {
                for a in options[i] {
                    for j in (i + 1)..<max(keyChars.count, i + 1) {
                        for b in options[j] {
                            var chars = keyChars
                            chars[i] = a.letter
                            chars[j] = b.letter
                            let candidate = String(chars)
                            guard let entry = entries[candidate], !neverSuggest.contains(candidate) else { continue }
                            let score = entry.logCount - 2 * (a.cost + b.cost)
                            if let current = doubleBest, candidate != current.key {
                                if score > current.score { second = max(second, current.score); doubleBest = (entry.word, candidate, score) }
                                else { second = max(second, score) }
                            } else if doubleBest == nil {
                                doubleBest = (entry.word, candidate, score)
                            }
                        }
                    }
                }
            }
            if let doubleBest, best == nil || doubleBest.score > best!.score {
                let rival = max(second, runnerUp, best?.score ?? -.infinity)
                if doubleBest.score - rival >= Self.twoSlipMargin {
                    return Self.applying(pattern, to: doubleBest.word)
                }
            }
        }

        guard let best else { return nil }
        if usableTaps != nil, best.score - runnerUp < Self.touchConfidence { return nil }
        return Self.applying(pattern, to: best.word)
    }

    /// The cost of reading a tap as a neighbouring key, by how far from that key's centre the tap was.
    private static func touchCost(_ distance: Double?) -> Double? {
        distance.map { touchCostBase + touchCostPerKey * $0 }
    }

    private static func isLetter(_ ch: Character) -> Bool {
        ("a"..."z").contains(ch) || ("A"..."Z").contains(ch)
    }

    private static func capitalPattern(of chars: [Character]) -> CapitalPattern? {
        let letters = chars.filter(isLetter)
        if letters.count >= 2 && !letters.contains(where: { $0.isLowercase }) {
            return .allCapitals
        }
        let anyUpper = chars.contains { isLetter($0) && $0.isUppercase }
        if let first = chars.first, isLetter(first), first.isUppercase,
           !chars.dropFirst().contains(where: { isLetter($0) && $0.isUppercase }) {
            return .firstCapital
        }
        return anyUpper ? nil : .lower
    }

    private static func applying(_ pattern: CapitalPattern, to word: String) -> String {
        switch pattern {
        case .allCapitals:
            return word.uppercased()
        case .firstCapital:
            return word.prefix(1).uppercased() + String(word.dropFirst())
        case .lower:
            return word
        }
    }
}
