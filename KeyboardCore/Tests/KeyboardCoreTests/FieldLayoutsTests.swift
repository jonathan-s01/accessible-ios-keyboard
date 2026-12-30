import Foundation
import Testing
@testable import KeyboardCore

@Suite struct FieldLayoutsTests {
    private func bottom(_ layout: KeyboardLayout) -> [Key] { layout.rows.last ?? [] }

    @Test func emailKeysSitBesideTheSpaceBar() {
        let layout = KeyboardLayout.letters.addingFieldKeys(.email)
        let ids = bottom(layout).map(\.id)
        #expect(ids == ["page.numbers", "nextKeyboard", "field.at", "space", "field.dot", "field.dotcom",
                        "page.tools", "return"])
        #expect(layout.rows.dropLast() == KeyboardLayout.letters.rows.dropLast())
    }

    @Test func webKeysHaveASlashInsteadOfAt() {
        let ids = bottom(KeyboardLayout.letters.addingFieldKeys(.web)).map(\.id)
        #expect(ids.contains("field.slash"))
        #expect(!ids.contains("field.at"))
    }

    @Test func everyNewKeyTypesItsTextAndHasASpokenName() {
        let keys = bottom(KeyboardLayout.letters.addingFieldKeys(.email)).filter { $0.id.hasPrefix("field.") }
        let typed = keys.compactMap { key -> String? in
            if case .character(let text) = key.action { return text }
            return nil
        }
        #expect(typed == ["@", ".", ".com"])
        #expect(keys.map(\.spokenName) == ["at", "dot", "dot com"])
    }

    @Test func spaceBarStaysBigEnough() {
        let space = bottom(KeyboardLayout.letters.addingFieldKeys(.email)).first { $0.action == .space }
        #expect((space?.width ?? 0) >= 1.5)
    }

    @Test func idsStayUniqueOnEveryPage() {
        for page in [KeyboardLayout.letters, .wideLetters, .numbers, .symbols] {
            for style in [FieldKeyStyle.email, .web] {
                let ids = page.addingFieldKeys(style).rows.joined().map(\.id)
                #expect(Set(ids).count == ids.count)
            }
        }
    }

    @Test func addingTwiceChangesNothing() {
        let once = KeyboardLayout.letters.addingFieldKeys(.email)
        #expect(once.addingFieldKeys(.email) == once)
    }

    @Test func aPageWithoutASpaceBarIsLeftAlone() {
        let page = KeyboardLayout(page: .letters, rows: [KeyboardLayout.letters.rows[0]])
        #expect(page.addingFieldKeys(.email) == page)
    }

    @Test func emailPagesLineUpBecauseTheirBottomRowsHaveTheSameKeyCount() {
        let letters = bottom(KeyboardLayout.letters.addingFieldKeys(.email))
        #expect(letters.count == bottom(KeyboardLayout.numbers.addingFieldKeys(.email)).count)
        #expect(letters.count == bottom(KeyboardLayout.symbols.addingFieldKeys(.email)).count)
    }

    @Test func numberPadRowsAddUpToFourColumns() {
        for style in [NumberPadStyle.digits, .decimal, .phone] {
            for globe in [true, false] {
                let layout = KeyboardLayout.numberPad(style, showsGlobe: globe)
                #expect(layout.rows.count == 4)
                for row in layout.rows { #expect(row.map(\.width).reduce(0, +) == 4) }
                let ids = layout.rows.joined().map(\.id)
                #expect(Set(ids).count == ids.count)
                #expect(ids.contains("backspace") && ids.contains("return"))
                #expect(ids.contains("nextKeyboard") == globe)
            }
        }
    }

    @Test func everyDigitIsOnEveryPad() {
        for style in [NumberPadStyle.digits, .decimal, .phone] {
            let ids = Set(KeyboardLayout.numberPad(style, showsGlobe: true).rows.joined().map(\.id))
            #expect(Set("0123456789".map(String.init)).isSubset(of: ids))
        }
    }

    @Test func decimalAndPhoneKeysAreOnlyWhereTheyBelong() {
        func ids(_ style: NumberPadStyle) -> Set<String> {
            Set(KeyboardLayout.numberPad(style, showsGlobe: true).rows.joined().map(\.id))
        }
        #expect(ids(.decimal).contains("."))
        #expect(!ids(.digits).contains("."))
        #expect(["*", "#", "+"].allSatisfy(ids(.phone).contains))
        #expect(!ids(.phone).contains("page.tools"))
        #expect(ids(.digits).contains("page.tools"))
    }

    @Test func padKeysHaveSpokenNames() {
        let keys = KeyboardLayout.numberPad(.phone, showsGlobe: true).rows.joined()
        #expect(keys.allSatisfy { !$0.spokenName.isEmpty })
        #expect(keys.first { $0.id == "#" }?.spokenName == "hash")
        #expect(keys.first { $0.id == "*" }?.spokenName == "asterisk")
    }
}

@Suite struct MyContactTests {
    @Test func cleansAndLimitsValues() {
        let card = MyContact(name: "  Jon\nSmith ", emails: ["a@b.c", "A@B.C", "", "d@e.f", "g@h.i", "j@k.l"],
                             phones: ["123"], address: "1 Road\nTown\n")
        #expect(card.name == "Jon, Smith")
        #expect(card.emails == ["a@b.c", "d@e.f", "g@h.i"])
        #expect(card.address == "1 Road, Town")
    }

    @Test func valuesFollowTheKind() {
        let card = MyContact(name: "Jon Smith", givenName: "Jon", familyName: "Smith",
                             emails: ["a@b.c"], phones: ["123"], address: "1 Road")
        #expect(card.values(for: .name) == ["Jon Smith"])
        #expect(card.values(for: .givenName) == ["Jon"])
        #expect(card.values(for: .familyName) == ["Smith"])
        #expect(card.values(for: .email) == ["a@b.c"])
        #expect(card.values(for: .phone) == ["123"])
        #expect(card.values(for: .address) == ["1 Road"])
        #expect(MyContact().values(for: .email).isEmpty)
    }

    @Test func anOlderOrPartialFileStillLoads() throws {
        let card = try JSONDecoder().decode(MyContact.self, from: Data(#"{"emails":["a@b.c"]}"#.utf8))
        #expect(card.emails == ["a@b.c"])
        #expect(card.name.isEmpty)
    }

    @Test func storeRoundTripsAndRemovesAnEmptyCard() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("my-contact-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = MyContactStore(fileURL: url)
        #expect(store.load().isEmpty)
        try store.save(MyContact(name: "Jon", emails: ["a@b.c"]))
        #expect(store.load().emails == ["a@b.c"])
        try store.save(MyContact())
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }

    @Test func aDamagedFileReadsAsDamagedNotEmpty() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("my-contact-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("nope".utf8).write(to: url)
        if case .damaged = MyContactStore(fileURL: url).read() {} else { Issue.record("should be damaged") }
    }
}

@Suite struct OtherContactsTests {
    @Test func keepsNamedCardsUpToTheLimitWithoutRepeats() {
        var others = OtherContacts()
        let results = [others.add(MyContact(name: "Sam", emails: ["s@x.y"])),
                       others.add(MyContact(name: "sam", emails: ["t@x.y"])),
                       others.add(MyContact(emails: ["no@name.y"])),
                       others.add(MyContact(name: "Empty"))]
        #expect(results == [true, false, false, true])
        for index in 0..<10 { others.add(MyContact(name: "P\(index)", phones: ["1"])) }
        #expect(others.people.count == OtherContacts.maxPeople)
        others.remove(at: 0)
        #expect(others.people.first?.name == "Empty")
    }

    @Test func storeRoundTrips() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("other-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = OtherContactsStore(fileURL: url)
        try store.save(OtherContacts([MyContact(name: "Sam", emails: ["s@x.y"])]))
        #expect(store.load().people.first?.emails == ["s@x.y"])
        try store.save(OtherContacts())
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}
