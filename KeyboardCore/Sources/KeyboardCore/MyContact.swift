import Foundation

/// The person's own details, chosen from their contact card in the app, for the keyboard to offer in
/// fields that ask for them. Only these fields are kept, on the phone, in the shared container.
/// Nothing is read from the keyboard's typing and nothing is sent anywhere.
public struct MyContact: Codable, Hashable, Sendable {
    public static let maxValues = 3
    public static let maxLength = 200
    public static let maxBytes = 16 * 1024

    public var name: String
    public var givenName: String
    public var familyName: String
    public var emails: [String]
    public var phones: [String]
    /// The whole address on one line, with commas between its parts.
    public var address: String

    public init(name: String = "", givenName: String = "", familyName: String = "",
                emails: [String] = [], phones: [String] = [], address: String = "") {
        self.name = Self.clean(name)
        self.givenName = Self.clean(givenName)
        self.familyName = Self.clean(familyName)
        self.emails = Self.cleanList(emails)
        self.phones = Self.cleanList(phones)
        self.address = Self.clean(address)
    }

    private enum CodingKeys: String, CodingKey { case name, givenName, familyName, emails, phones, address }

    /// A file missing any field still reads: the missing field is empty.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(name: try container.decodeIfPresent(String.self, forKey: .name) ?? "",
                  givenName: try container.decodeIfPresent(String.self, forKey: .givenName) ?? "",
                  familyName: try container.decodeIfPresent(String.self, forKey: .familyName) ?? "",
                  emails: try container.decodeIfPresent([String].self, forKey: .emails) ?? [],
                  phones: try container.decodeIfPresent([String].self, forKey: .phones) ?? [],
                  address: try container.decodeIfPresent(String.self, forKey: .address) ?? "")
    }

    public var isEmpty: Bool {
        name.isEmpty && givenName.isEmpty && familyName.isEmpty && emails.isEmpty && phones.isEmpty && address.isEmpty
    }

    /// What a field can be offered from the card, most useful first. At most `maxValues`.
    public func values(for kind: QuickFillKind) -> [String] {
        switch kind {
        case .name: return name.isEmpty ? [] : [name]
        case .givenName: return givenName.isEmpty ? [] : [givenName]
        case .familyName: return familyName.isEmpty ? [] : [familyName]
        case .email: return emails
        case .phone: return phones
        case .address: return address.isEmpty ? [] : [address]
        }
    }

    /// One line of the person's own words, without line breaks or stray spaces, cut at `maxLength`.
    public static func clean(_ text: String) -> String {
        let flat = text.split(whereSeparator: \.isNewline).joined(separator: ", ")
        let trimmed = flat.trimmingCharacters(in: .whitespacesAndNewlines)
        return String(trimmed.prefix(maxLength))
    }

    private static func cleanList(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return Array(values.map(clean).filter { !$0.isEmpty && seen.insert($0.lowercased()).inserted }.prefix(maxValues))
    }
}

/// Which of the person's details a field asks for.
public enum QuickFillKind: String, Codable, Sendable, CaseIterable {
    case name, givenName, familyName, email, phone, address

    /// How the saved text page and VoiceOver name it: "My email".
    public var title: String {
        switch self {
        case .name: "My name"
        case .givenName: "My first name"
        case .familyName: "My last name"
        case .email: "My email"
        case .phone: "My phone"
        case .address: "My address"
        }
    }
}

public struct MyContactStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    /// Nil when the app group isn't available to this build.
    public static func shared() -> MyContactStore? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SettingsStore.appGroup)
            .map { MyContactStore(fileURL: $0.appendingPathComponent("my-contact.json")) }
    }

    /// Empty when nothing is saved or the file can't be read.
    public func load() -> MyContact { read().value ?? MyContact() }

    public func read() -> ListFile<MyContact> {
        ListFileReading.read(fileURL, maxBytes: MyContact.maxBytes) {
            try? JSONDecoder().decode(MyContact.self, from: $0)
        }
    }

    /// Keeps a copy of a damaged file. Returns the copy's name, or nil when it could not be copied.
    public func keepCopyOfDamagedFile() -> String? {
        ListFileReading.keepCopy(of: fileURL, called: "my-contact")
    }

    /// Saving an empty card removes the file.
    public func save(_ contact: MyContact) throws {
        if contact.isEmpty {
            if FileManager.default.fileExists(atPath: fileURL.path) { try FileManager.default.removeItem(at: fileURL) }
            return
        }
        try ListFileReading.write(JSONEncoder().encode(contact), to: fileURL)
    }
}

/// Other people the person can switch the quick-fill buttons to, such as a partner or a carer.
/// Each has a name, so the keyboard can list them. Kept like the person's own card.
public struct OtherContacts: Codable, Hashable, Sendable {
    public static let maxPeople = 5

    public private(set) var people: [MyContact]

    public init(_ people: [MyContact] = []) {
        var seen = Set<String>()
        self.people = Array(people.filter { !$0.isEmpty && !$0.name.isEmpty && seen.insert($0.name.lowercased()).inserted }
            .prefix(Self.maxPeople))
    }

    private enum CodingKeys: String, CodingKey { case people }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(try container.decodeIfPresent([MyContact].self, forKey: .people) ?? [])
    }

    public var isEmpty: Bool { people.isEmpty }

    /// False when the list is full or the card has no name or nothing to offer.
    @discardableResult
    public mutating func add(_ person: MyContact) -> Bool {
        let before = people
        self = OtherContacts(people + [person])
        return people.count > before.count
    }

    public mutating func remove(at index: Int) {
        guard people.indices.contains(index) else { return }
        people.remove(at: index)
    }
}

public struct OtherContactsStore: Sendable {
    public let fileURL: URL

    public init(fileURL: URL) { self.fileURL = fileURL }

    public static func shared() -> OtherContactsStore? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: SettingsStore.appGroup)
            .map { OtherContactsStore(fileURL: $0.appendingPathComponent("other-contacts.json")) }
    }

    public func load() -> OtherContacts { read().value ?? OtherContacts() }

    public func read() -> ListFile<OtherContacts> {
        ListFileReading.read(fileURL, maxBytes: MyContact.maxBytes * OtherContacts.maxPeople) {
            try? JSONDecoder().decode(OtherContacts.self, from: $0)
        }
    }

    public func keepCopyOfDamagedFile() -> String? {
        ListFileReading.keepCopy(of: fileURL, called: "other-contacts")
    }

    public func save(_ others: OtherContacts) throws {
        if others.isEmpty {
            if FileManager.default.fileExists(atPath: fileURL.path) { try FileManager.default.removeItem(at: fileURL) }
            return
        }
        try ListFileReading.write(JSONEncoder().encode(others), to: fileURL)
    }
}
