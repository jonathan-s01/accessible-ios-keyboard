# Field-aware keyboard and My contact

Approved by the owner in chat on 2026-12-30 ("do all"). Built on top of `practice-speech`.

1. Email and web fields: `@` or `/`, `.` and `.com` beside the space bar. No automatic capitals, double space full stop, swipe typing, suggestions or autocorrect.
2. Number, decimal and phone fields: a large four column pad, with delete, return (keeps Go, Search, Done) and More.
3. My contact: chosen in the app with Apple's contact picker, kept in the app group, offered in the strip in matching empty fields and on the saved text page.
4. Logic lives in `Keyboard/Logic/FieldRules.swift` and `KeyboardCore`, with tests in `KeyboardTests` and `KeyboardCoreTests`.
