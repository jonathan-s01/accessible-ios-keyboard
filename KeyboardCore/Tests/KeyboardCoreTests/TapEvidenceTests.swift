import CoreGraphics
import Testing
@testable import KeyboardCore

/// Autocorrect that reads where the finger landed, with the word list that ships.
struct TapEvidenceTests {
    private static let corrector: Autocorrector = {
        let decoder = try! TemplateSwipeDecoder.bundled()
        return Autocorrector(words: zip(decoder.words, decoder.logCounts).map { (word: $0, logCount: Double($1)) },
                             neverSuggest: decoder.neverSuggest)
    }()
    private static let geometry = KeyboardGeometry(layout: .letters, size: CGSize(width: 430, height: 320), spacing: 4)
    private static let centers = geometry.letterCenters
    private static let neighbors: [Character: Set<Character>] = centers.mapValues { center in
        Set(centers.filter { $0.value != center && hypot(($0.value.x - center.x) / 43, ($0.value.y - center.y) / 80) < 1.3 }.keys)
    }

    /// Taps meant for `intended`, each pulled `pull` of the way toward the key of the same position in `typed`.
    private func evidence(intended: String, typed: String, pull: Double) -> TapEvidence {
        let points = zip(intended, typed).map { want, got -> CGPoint in
            let a = Self.centers[want]!, b = Self.centers[got]!
            return CGPoint(x: a.x + (b.x - a.x) * pull, y: a.y + (b.y - a.y) * pull)
        }
        return TapEvidence(points: points, centers: Self.centers, unit: CGSize(width: 43, height: 80))
    }

    private func fix(_ typed: String, taps: TapEvidence? = nil) -> String? {
        Self.corrector.correction(for: typed, neighbors: Self.neighbors, taps: taps)
    }

    @Test func tapsAtTheCentresChangeNothingForOtherMistakes() {
        for typo in ["teh", "recieve", "becuase", "helllo", "goign"] {
            let taps = evidence(intended: typo, typed: typo, pull: 0)
            #expect(fix(typo, taps: taps) == fix(typo), "\(typo)")
        }
    }

    @Test func aTapNearTheNextKeyIsReadAsThatKey() {
        // "people" typed with the p nearly on the o's key: the tap says it was a slip.
        #expect(fix("oeople", taps: evidence(intended: "people", typed: "oeople", pull: 0.45)) == "people")
    }

    @Test func twoSlipsAreFixedWhenBothTapsWereNearTheRightKeys() {
        let typed = "jiuse"
        let taps = evidence(intended: "house", typed: typed, pull: 0.45)
        #expect(fix(typed, taps: taps) == "house")
        #expect(fix(typed) != "house")
    }

    @Test func twoSlipsAreLeftWhenTheTapsWereClearlyOnTheTypedKeys() {
        let typed = "jiuse"
        let taps = evidence(intended: typed, typed: typed, pull: 0)
        #expect(fix(typed, taps: taps) != "house")
    }

    @Test func tapsOfTheWrongLengthAreIgnored() {
        let taps = evidence(intended: "hous", typed: "hous", pull: 0)
        #expect(fix("teh", taps: taps) == fix("teh"))
    }

    @Test func realWordsAreNeverChanged() {
        for word in ["hello", "keyboard", "house", "people", "well", "were"] {
            let taps = evidence(intended: word, typed: word, pull: 0.5)
            #expect(fix(word, taps: taps) == nil, "\(word)")
        }
    }
}
