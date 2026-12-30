# Decisions

Newest last. Each entry: date, decision, reason, alternatives considered, source. Add an entry when a design decision is settled.

## 2026-12-14: Write our own swipe decoder
- **Reason:** It compares the finger's path with the shape of each word. No ready-made Swift option was found, and the GPL licence of HeliBoard and CleverKeys doesn't suit a closed App Store app.
- **Alternatives:** HeliBoard, CleverKeys (GPL), the FUTO swipe model (kept as a possible later option).
- **Source:** notes/research-swipe.md, notes/spec.md (Release plan).

## 2026-12-15: Do not use KeyboardKit
- **Reason:** It is now closed source, and its emoji and theme features are paid.
- **Alternatives:** KeyboardKit.
- **Source:** notes/spec.md ("Who builds what"; spec draft dated 2026-12-15).

## 2026-12-15: Emoji is a separate keyboard, and the main keyboard has no emoji key
- **Reason:** The repo records what was done (commit dbc0148 added the Accessible Emoji keyboard and shared code in `Shared/`; commit 66b5c69 removed the emoji key and gave its width to space). The reason is not written down; add it if known.
- **Alternatives:** Not recorded.
- **Source:** commits dbc0148, 66b5c69; notes/spec.md (Parts); notes/install-on-iphone.md.

## 2026-12-16: Edit project.yml, never the generated .xcodeproj
- **Reason:** The Xcode project is generated from `project.yml` by XcodeGen and is not committed (`.gitignore`). The repo gives no further reason.
- **Alternatives:** Not recorded.
- **Source:** AGENTS.md (added in commit 9e498c7), .gitignore.

## 2026-12-17: Swipe typing and autocorrect never suggest swear words or slurs; the person's own words are never filtered
- **Reason:** Prepare for the App Store. The blocked list (`blocked.txt`) stops suggestions only. Words can still be typed letter by letter, and adding a word to My words turns it back on.
- **Alternatives:** Not recorded.
- **Source:** commit 9c75fe5 (2026-12-17), commit 46752c7 (2026-12-20, own words never filtered), notes/app-store.md, THIRD_PARTY.md.

## 2026-12-30: The keyboard follows the field type, and offers the person's own contact details
- **Reason:** Email and web fields need `@`, `.`, `/` and `.com` without a trip to the numbers page, number and phone fields are easier with big digit keys, and typing the same email, phone or address again and again is slow for a low vision user. The owner approved all of it (2026-12-30).
- **Choices:** Email and web fields get extra keys beside the space bar on the letters, numbers and symbols pages (the same count on each, so 123 and ABC stay put). Their ids start with `field.` because the numbers page already has keys for the same characters. Number, decimal and phone fields get a four column pad. The globe is left out of the pad when iOS does not want it, so rows still add up to four columns. `namePhonePad` and `twitter` keep letters, because names and handles need them. Automatic capitals, two spaces for a full stop, swipe typing and autocorrect stay off in address and number fields. My contact is chosen in Apple's contact picker (no Contacts permission), and only name, emails, phones and address are kept, in the app group, never sent anywhere. Details are offered in the strip only in an empty field that asks for them (by keyboard type or text content type), never in a secure field, and are always the first buttons on the saved text page.
- **Alternatives:** Reading the Contacts database (needs a permission prompt and more data than wanted). A `.com` key only for web fields (kept for email too, as email addresses end the same way).
- **Source:** owner's messages 2026-12-30; `Keyboard/Logic/FieldRules.swift`, `KeyboardCore/Sources/KeyboardCore/FieldLayouts.swift`, `MyContact.swift`.
