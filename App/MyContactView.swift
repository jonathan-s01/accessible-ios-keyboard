import Contacts
import ContactsUI
import KeyboardCore
import SwiftUI

/// The person's own details, chosen from their contact card, for the keyboard to offer in fields that ask for them.
struct MyContactView: View {
    /// What the page edits. Blank slots are dropped when it is saved.
    private struct Draft: Equatable {
        var name = ""
        var givenName = ""
        var familyName = ""
        var emails = ["", "", ""]
        var phones = ["", "", ""]
        var address = ""

        init() {}

        init(_ contact: MyContact) {
            name = contact.name
            givenName = contact.givenName
            familyName = contact.familyName
            for (index, email) in contact.emails.prefix(3).enumerated() { emails[index] = email }
            for (index, phone) in contact.phones.prefix(3).enumerated() { phones[index] = phone }
            address = contact.address
        }

        var contact: MyContact {
            MyContact(name: name, givenName: givenName, familyName: familyName, emails: emails,
                      phones: phones, address: address)
        }
    }

    @State private var draft = Draft()
    @State private var loaded = false
    @State private var canSave = true
    @State private var notice: String?
    @State private var message: String?
    @State private var choosing = false
    @State private var choosingOther = false
    @State private var others = OtherContacts()
    @State private var canSaveOthers = true
    @State private var confirmingClear = false

    private var store: MyContactStore? { MyContactStore.shared() }

    var body: some View {
        Form {
            if let notice {
                Section {
                    NoticeRow(systemImage: "exclamationmark.triangle", title: "About this page", text: notice)
                }
            }
            Section {
                Button { choosing = true } label: {
                    Label(draft.contact.isEmpty ? "Choose my contact card" : "Choose a different card",
                          systemImage: "person.crop.circle").frame(minHeight: 44)
                }
                NoticeRow(systemImage: "lock", title: "Only what you choose, kept on this phone",
                          text: "You pick one card in Apple's own contact list, and the app is given only that card. It does not ask to see all your contacts. Its name, emails, phones and address are kept in the keyboard's private storage on this phone, and nothing is sent anywhere. Like your settings, they are part of an iCloud or computer backup of the phone.")
            } header: {
                Text("My card")
            } footer: {
                Text("In a field that asks for an email, phone, name or address, the keyboard shows your own detail above the keys. Tap it to type it. The same details are the first buttons on the saved text page.")
            }

            Section {
                field("Full name", text: $draft.name, content: .name)
                field("First name", text: $draft.givenName, content: .givenName)
                field("Last name", text: $draft.familyName, content: .familyName)
            } header: {
                Text("Name")
            }

            Section {
                ForEach(0..<3, id: \.self) { index in
                    field("Email \(index + 1)", text: $draft.emails[index], content: .emailAddress, keyboard: .emailAddress)
                }
            } header: {
                Text("Email")
            }

            Section {
                ForEach(0..<3, id: \.self) { index in
                    field("Phone \(index + 1)", text: $draft.phones[index], content: .telephoneNumber, keyboard: .phonePad)
                }
            } header: {
                Text("Phone")
            }

            Section {
                field("Address, on one line", text: $draft.address, content: .fullStreetAddress)
            } header: {
                Text("Address")
            }

            Section {
                ForEach(Array(others.people.enumerated()), id: \.offset) { index, person in
                    Text(person.name).frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .accessibilityAction(named: "Delete") { removeOther(index) }
                        .swipeActions {
                            Button(role: .destructive) { removeOther(index) } label: { Label("Delete", systemImage: "trash") }
                        }
                }
                if others.people.count < OtherContacts.maxPeople {
                    Button { choosingOther = true } label: {
                        Label("Add another person", systemImage: "person.badge.plus").frame(minHeight: 44)
                    }
                }
            } header: {
                Text("Other people")
            } footer: {
                Text("Up to \(OtherContacts.maxPeople). In the keyboard, the small person button on the bar beside your details lets you switch to one of them for a while, for example to type a partner's phone number. Swipe a name to delete it.")
            }

            if !draft.contact.isEmpty {
                Section {
                    Button(role: .destructive) { confirmingClear = true } label: {
                        Label("Remove my details", systemImage: "trash").frame(minHeight: 44)
                    }
                }
            }
        }
        .navigationTitle("My contact")
        .onAppear {
            guard !loaded else { return }
            let opened = ListOpening.contact(store)
            draft = Draft(opened.value)
            canSave = opened.canSave
            notice = opened.notice
            let otherStore = OtherContactsStore.shared()
            switch otherStore?.read() {
            case .loaded(let value): others = value
            case .damaged, .unavailable: canSaveOthers = false
            default: break
            }
            loaded = true
        }
        .onChange(of: draft) { save() }
        .sheet(isPresented: $choosing) {
            ContactPicker { contact in
                draft = Draft(Self.card(from: contact))
                choosing = false
                message = "Kept the details from this card. Open the keyboard again to use them. Check them below."
            } onCancel: {
                choosing = false
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $choosingOther) {
            ContactPicker { contact in
                choosingOther = false
                if others.add(Self.card(from: contact)) { saveOthers() } else {
                    message = "That card could not be added. It needs a name, and the same name cannot be added twice."
                }
            } onCancel: {
                choosingOther = false
            }
            .ignoresSafeArea()
        }
        .confirmationDialog("Remove your details?", isPresented: $confirmingClear, titleVisibility: .visible) {
            Button("Remove", role: .destructive) { draft = Draft() }
            Button("Cancel", role: .cancel) {}
        }
        .alert("My contact", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") { message = nil }
        } message: {
            Text(message ?? "")
        }
    }

    private func field(_ title: String, text: Binding<String>, content: UITextContentType,
                       keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.footnote).foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(title, text: text)
                .textContentType(content)
                .keyboardType(keyboard)
                .textInputAutocapitalization(keyboard == .emailAddress ? .never : .words)
                .autocorrectionDisabled()
                .frame(minHeight: 44)
        }
    }

    private func save() {
        guard loaded else { return }
        guard store != nil else { message = ListOpening.noStorage("My contact"); return }
        guard canSave else {
            message = "Changes are switched off, see the note at the top of the page. Nothing was saved."
            return
        }
        do { try store?.save(draft.contact) } catch { message = "Your details could not be saved on this device." }
    }

    private func removeOther(_ index: Int) {
        others.remove(at: index)
        saveOthers()
    }

    private func saveOthers() {
        guard canSaveOthers, let store = OtherContactsStore.shared() else {
            message = "The list of other people could not be saved. Nothing was changed on the keyboard."
            return
        }
        do { try store.save(others) } catch { message = "The list of other people could not be saved on this device." }
    }

    /// Only the fields the keyboard offers are taken from the card.
    private static func card(from contact: CNContact) -> MyContact {
        let address = contact.postalAddresses.first.map {
            CNPostalAddressFormatter.string(from: $0.value, style: .mailingAddress)
        } ?? ""
        return MyContact(name: CNContactFormatter.string(from: contact, style: .fullName) ?? "",
                         givenName: contact.givenName, familyName: contact.familyName,
                         emails: contact.emailAddresses.map { $0.value as String },
                         phones: contact.phoneNumbers.map { $0.value.stringValue },
                         address: address)
    }
}

/// Apple's contact list, to pick one card. It runs apart from the app, so no permission is asked.
private struct ContactPicker: UIViewControllerRepresentable {
    let onPick: (CNContact) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: CNContactPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick, onCancel: onCancel) }

    final class Coordinator: NSObject, CNContactPickerDelegate {
        let onPick: (CNContact) -> Void
        let onCancel: () -> Void

        init(onPick: @escaping (CNContact) -> Void, onCancel: @escaping () -> Void) {
            self.onPick = onPick
            self.onCancel = onCancel
        }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) { onPick(contact) }
        func contactPickerDidCancel(_ picker: CNContactPickerViewController) { onCancel() }
    }
}
