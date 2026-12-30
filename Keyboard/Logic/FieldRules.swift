import KeyboardCore

/// The keyboard a text field asks for, without depending on UIKit.
enum RequestedKeyboard: Equatable {
    case standard, email, url, webSearch, numberPad, asciiNumberPad, decimalPad, phonePad, namePhonePad, twitter
}

/// What the keyboard does for a field: the layout, and which helpers stay out of the way.
struct FieldRules: Equatable {
    enum Kind: Equatable {
        case standard, email, web, digits, decimal, phone
    }

    let kind: Kind
    /// Autocorrect, suggestions and the correction chime stay off: the text is not ordinary words.
    let blocksAutocorrect: Bool

    init(_ requested: RequestedKeyboard) {
        switch requested {
        case .email: kind = .email
        case .url, .webSearch: kind = .web
        case .numberPad, .asciiNumberPad: kind = .digits
        case .decimalPad: kind = .decimal
        case .phonePad: kind = .phone
        // A name or a handle is still typed with letters, so these keep the letters page.
        case .standard, .namePhonePad, .twitter: kind = .standard
        }
        switch requested {
        case .standard: blocksAutocorrect = false
        default: blocksAutocorrect = true
        }
    }

    /// Nothing capitalises for itself in an address or a number, whatever the field asked for.
    var allowsAutomaticCapitals: Bool { kind == .standard }

    /// Two spaces do not become a full stop and a space in an address.
    var allowsDoubleSpacePeriod: Bool { !blocksAutocorrect }

    /// A swiped path would type a word and a space, which no address or number wants.
    var allowsSwipeTyping: Bool { !blocksAutocorrect }

    /// The characters-only pad for number fields, or nil when the field takes the letters page.
    func numberPad(showsGlobe: Bool) -> KeyboardLayout? {
        switch kind {
        case .digits: .numberPad(.digits, showsGlobe: showsGlobe)
        case .decimal: .numberPad(.decimal, showsGlobe: showsGlobe)
        case .phone: .numberPad(.phone, showsGlobe: showsGlobe)
        case .standard, .email, .web: nil
        }
    }

    /// A letters, numbers or symbols page with the address keys the field wants.
    func adapting(_ page: KeyboardLayout) -> KeyboardLayout {
        switch kind {
        case .email: page.addingFieldKeys(.email)
        case .web: page.addingFieldKeys(.web)
        default: page
        }
    }

    /// True when the field wants the pad instead of the letters page.
    var usesNumberPad: Bool { numberPad(showsGlobe: true) != nil }
}

/// The details of the person's own card that suit a field, from what the field says it is.
enum QuickFillRules {
    /// What the field says about its content, without depending on UIKit.
    enum ContentHint: Equatable {
        case none, name, givenName, familyName, email, phone, address
    }

    /// The detail a field wants, or nil. What the field says about itself wins over its keyboard.
    static func kind(for hint: ContentHint, fields: FieldRules) -> QuickFillKind? {
        switch hint {
        case .name: return .name
        case .givenName: return .givenName
        case .familyName: return .familyName
        case .email: return .email
        case .phone: return .phone
        case .address: return .address
        case .none: break
        }
        switch fields.kind {
        case .email: return .email
        case .phone: return .phone
        default: return nil
        }
    }

    /// The values to offer: only in a field that is empty before the cursor, so they are never in the way
    /// of typing. A secure field is never offered anything.
    static func offers(kind: QuickFillKind?, contact: MyContact, textBefore: String, isSecure: Bool) -> [String] {
        guard let kind, !isSecure, textBefore.isEmpty else { return [] }
        return contact.values(for: kind)
    }
}

extension QuickFillRules {
    /// The person's details as buttons for the saved text page: "My email" and what it types.
    /// A detail with more than one value gets a number, so each button has its own name.
    static func savedTextEntries(for contact: MyContact) -> [(title: String, text: String)] {
        var entries: [(title: String, text: String)] = []
        for kind in [QuickFillKind.name, .email, .phone, .address] {
            let values = contact.values(for: kind)
            for (index, value) in values.enumerated() {
                entries.append((values.count > 1 ? "\(kind.title) \(index + 1)" : kind.title, value))
            }
        }
        return entries
    }
}
