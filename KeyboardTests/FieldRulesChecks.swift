import KeyboardCore
import Testing

@Suite struct FieldRulesChecks {
    @Test func emailAndWebFieldsGetAddressKeysAndNoHelpers() {
        for (requested, kind) in [(RequestedKeyboard.email, FieldRules.Kind.email), (.url, .web), (.webSearch, .web)] {
            let rules = FieldRules(requested)
            #expect(rules.kind == kind)
            #expect(rules.blocksAutocorrect)
            #expect(!rules.allowsAutomaticCapitals)
            #expect(!rules.allowsDoubleSpacePeriod)
            #expect(!rules.allowsSwipeTyping)
            #expect(!rules.usesNumberPad)
            #expect(rules.adapting(.letters) != .letters)
        }
    }

    @Test func numberFieldsGetThePad() {
        for requested in [RequestedKeyboard.numberPad, .asciiNumberPad, .decimalPad, .phonePad] {
            let rules = FieldRules(requested)
            #expect(rules.usesNumberPad)
            #expect(rules.blocksAutocorrect)
            #expect(!rules.allowsSwipeTyping)
            #expect(rules.numberPad(showsGlobe: true)?.rows.count == 4)
        }
        #expect(FieldRules(.decimalPad).numberPad(showsGlobe: false)?.rows.joined().contains { $0.id == "." } == true)
        #expect(FieldRules(.phonePad).numberPad(showsGlobe: false)?.rows.joined().contains { $0.id == "#" } == true)
    }

    @Test func ordinaryFieldsAreUntouched() {
        let rules = FieldRules(.standard)
        #expect(rules.kind == .standard)
        #expect(!rules.blocksAutocorrect)
        #expect(rules.allowsAutomaticCapitals && rules.allowsDoubleSpacePeriod && rules.allowsSwipeTyping)
        #expect(rules.adapting(.letters) == .letters)
        #expect(rules.numberPad(showsGlobe: true) == nil)
    }

    @Test func nameAndHandleFieldsKeepLettersButStillBlockAutocorrect() {
        // As before this change: these fields never had autocorrect.
        for requested in [RequestedKeyboard.namePhonePad, .twitter] {
            let rules = FieldRules(requested)
            #expect(rules.kind == .standard)
            #expect(rules.blocksAutocorrect)
            #expect(!rules.usesNumberPad)
            #expect(rules.adapting(.letters) == .letters)
        }
    }

    @Test func quickFillFollowsWhatTheFieldSaysThenItsKeyboard() {
        #expect(QuickFillRules.kind(for: .name, fields: FieldRules(.standard)) == .name)
        #expect(QuickFillRules.kind(for: .address, fields: FieldRules(.standard)) == .address)
        #expect(QuickFillRules.kind(for: .none, fields: FieldRules(.email)) == .email)
        #expect(QuickFillRules.kind(for: .none, fields: FieldRules(.phonePad)) == .phone)
        #expect(QuickFillRules.kind(for: .none, fields: FieldRules(.standard)) == nil)
        #expect(QuickFillRules.kind(for: .none, fields: FieldRules(.url)) == nil)
        #expect(QuickFillRules.kind(for: .email, fields: FieldRules(.url)) == .email)
    }

    @Test func offersOnlyInAnEmptyNonSecureField() {
        let card = MyContact(emails: ["a@b.c"])
        #expect(QuickFillRules.offers(kind: .email, contact: card, textBefore: "", isSecure: false) == ["a@b.c"])
        #expect(QuickFillRules.offers(kind: .email, contact: card, textBefore: "a", isSecure: false).isEmpty)
        #expect(QuickFillRules.offers(kind: .email, contact: card, textBefore: "", isSecure: true).isEmpty)
        #expect(QuickFillRules.offers(kind: nil, contact: card, textBefore: "", isSecure: false).isEmpty)
        #expect(QuickFillRules.offers(kind: .phone, contact: card, textBefore: "", isSecure: false).isEmpty)
    }
}

@Suite struct SavedTextEntriesChecks {
    @Test func namesEachDetailAndNumbersRepeats() {
        let card = MyContact(name: "Jon Smith", emails: ["a@b.c", "d@e.f"], phones: ["123"], address: "1 Road")
        let entries = QuickFillRules.savedTextEntries(for: card)
        #expect(entries.map(\.title) == ["My name", "My email 1", "My email 2", "My phone", "My address"])
        #expect(entries.map(\.text) == ["Jon Smith", "a@b.c", "d@e.f", "123", "1 Road"])
    }

    @Test func anEmptyCardOffersNothing() {
        #expect(QuickFillRules.savedTextEntries(for: MyContact()).isEmpty)
    }
}
