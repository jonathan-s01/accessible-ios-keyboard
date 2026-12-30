# Handoff

Last updated: 2026-12-30.

## Current goal
Make the keyboard adapt to the text field, and offer the owner's own contact details. Branch `field-aware-keyboard`, built on `practice-speech` (the version on the owner's phone). Not merged to `main`.

## Done
- Email and web fields: `@` or `/`, `.` and `.com` keys beside the space bar on the letters, numbers and symbols pages. Automatic capitals, double space full stop, swipe typing, suggestions and autocorrect are off there.
- Number, decimal, ASCII number and phone fields: a four column pad of big keys (delete, return and More or `+` on the right).
- Return key label follows the field (Go, Search, Done and so on) on every layout, through `ReturnKeyLabel` as before.
- My contact: app page "My contact" (Spelling and capitals, under My words), picked with `CNContactPickerViewController`, no Contacts permission. Kept in `my-contact.json` in the app group. Offered as strip buttons in empty fields that ask for email, phone, name or address, and as the first buttons on the saved text page.
- Other people: the app's My contact page can hold up to 5 other cards (`other-contacts.json`). A small person button on the strip (only in a field that takes quick-fill) lists "Me" and them, big; the choice lasts until changed. The keyboard cannot open the contact picker itself, so people are added in the app.
- Tests: KeyboardCore 276+ and Checks (field rules, saved text entries) pass. Debug build for generic iOS device, signed with the Personal Team, succeeds.

## Not verified (needs the phone)
- Look and feel of the new pads and bottom row on a real iPhone, with Zoom, Larger Text and VoiceOver (every new key has a spoken name; the order and speech were not heard).
- Whether the strip buttons are comfortable for long emails, and the picker sheet in the app.
- The iPhone was offline from the Mac, so nothing was installed.

## Next steps
- Install on the iPhone and try an email, web, number and phone field (Safari address bar, Mail, Contacts, a login form).
- Decide whether My contact belongs in the backup file (not included now).

## Open questions
- `namePhonePad` keeps letters; confirm that suits.
- Strip must be on (Preview strip setting) for quick-fill buttons; the saved text page works either way.

## Files touched
Keyboard/Logic/FieldRules.swift, Keyboard/TextController.swift, Keyboard/KeyboardViewController.swift, KeyboardCore/Sources/KeyboardCore/{FieldLayouts,MyContact,CharacterNames}.swift, App/{MyContactView,Navigation,SpellingView}.swift, App/Logic/ListOpening.swift, tests in KeyboardTests/FieldRulesChecks.swift and KeyboardCore/Tests/KeyboardCoreTests/FieldLayoutsTests.swift, docs.

- With the preview strip off, email/phone/name/address fields still get a thin bar with only the quick-fill buttons and 👤 (no word preview, no suggestions). Installed on the iPhone; not looked at on the screen yet.
