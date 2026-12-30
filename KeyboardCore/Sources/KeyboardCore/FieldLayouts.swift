import Foundation

/// Extra keys for fields that want an email address or a web address.
public enum FieldKeyStyle: Sendable, Hashable {
    case email
    case web
}

/// The big number pad for fields that want only digits.
public enum NumberPadStyle: Sendable, Hashable {
    /// Digits only.
    case digits
    /// Digits and a decimal point.
    case decimal
    /// Digits, star, hash and plus.
    case phone
}

extension KeyboardLayout {
    /// The same page with the keys an address needs beside the space bar: `@` for email or `/` for web
    /// before it, then `.` and `.com` after it. Only the last row that has a space bar changes, so a
    /// custom layout keeps its other rows, and a page with no space bar is returned as it was.
    /// The space bar gives up some width, and the keys are wider than a letter key where they can be.
    public func addingFieldKeys(_ style: FieldKeyStyle) -> KeyboardLayout {
        guard let rowIndex = rows.lastIndex(where: { $0.contains { $0.action == .space } }),
              let spaceIndex = rows[rowIndex].firstIndex(where: { $0.action == .space }) else { return self }
        var row = rows[rowIndex]
        // Never add the same key twice, for example when the layout was already adapted.
        let ids = Set(row.map(\.id))
        let lead = style == .email ? Self.fieldKey("@", spoken: "at") : Self.fieldKey("/", spoken: "slash")
        let trail = [Self.fieldKey(".", spoken: "dot"), Self.fieldKey(".com", spoken: "dot com", width: 1.5)]
        guard ids.isDisjoint(with: ([lead] + trail).map(\.id)) else { return self }
        let space = row[spaceIndex]
        let extra = lead.width + trail.reduce(0) { $0 + $1.width }
        // Takes back about half of what the new keys add, so the row grows less than they do.
        let narrowed = Key(id: space.id, label: space.label, spokenName: space.spokenName, action: space.action,
                           category: space.category, width: max(space.width - extra / 2, 1.5))
        row.replaceSubrange(spaceIndex...spaceIndex, with: [lead, narrowed] + trail)
        var copy = rows
        copy[rowIndex] = row
        return KeyboardLayout(page: page, rows: copy)
    }

    /// A four column pad: three columns of digits and, on the right, delete, return and More.
    /// Every row adds up to four keys' width, so the columns line up whether or not the globe is there.
    /// The phone pad has a plus key where the others have More, because a phone number may need it.
    public static func numberPad(_ style: NumberPadStyle, showsGlobe: Bool) -> KeyboardLayout {
        func digit(_ character: Character, width: Double = 1) -> Key { padKey(character, width: width) }
        let delete = Key(id: "backspace", label: "⌫", spokenName: "delete", action: .backspace, category: .action)
        let `return` = Key(id: "return", label: "⏎", spokenName: "return", action: .returnKey, category: .action)
        let more = Key(id: "page.tools", label: moreLabel, spokenName: "more", action: .page(.tools), category: .action)
        let globe = Key(id: "nextKeyboard", label: "🌐", spokenName: "next keyboard", action: .nextKeyboard,
                        category: .action)
        let third = style == .phone ? padKey("+") : more
        let bottom: [Key]
        switch (style, showsGlobe) {
        case (.digits, true): bottom = [digit("0", width: 3), globe]
        case (.digits, false): bottom = [digit("0", width: 4)]
        case (.decimal, true): bottom = [padKey("."), digit("0", width: 2), globe]
        case (.decimal, false): bottom = [padKey("."), digit("0", width: 3)]
        case (.phone, true): bottom = [padKey("*"), digit("0"), padKey("#"), globe]
        case (.phone, false): bottom = [padKey("*"), digit("0", width: 2), padKey("#")]
        }
        return KeyboardLayout(page: .numbers, rows: [
            "123".map { digit($0) } + [delete],
            "456".map { digit($0) } + [`return`],
            "789".map { digit($0) } + [third],
            bottom,
        ])
    }

    private static func fieldKey(_ text: String, spoken: String, width: Double = 1) -> Key {
        // The numbers page already has a key for these characters, and an id must be one key's only.
        Key(id: "field.\(spoken.replacingOccurrences(of: " ", with: ""))", label: text, spokenName: spoken,
            action: .character(text), category: .punctuation, width: width)
    }

    private static func padKey(_ character: Character, width: Double = 1) -> Key {
        let text = String(character)
        return Key(id: text, label: text, spokenName: CharacterNames.spokenName(for: text),
                   action: .character(text), category: character.isNumber ? .number : .punctuation, width: width)
    }
}
