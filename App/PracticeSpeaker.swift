import KeyboardCore
import SwiftUI

/// Speaks in practice what the keyboard would speak when typing, with the same settings and the same
/// rules (SpeechPlanner), so a practice swipe or tap sounds like the real thing. It never types anything.
@MainActor
final class PracticeSpeaker {
    private let controller = SpeechController()
    private var planner = SpeechPlanner()

    /// A swiped word, as the keyboard says a swiped word.
    func swiped(_ word: String, settings: SpeechSettings) {
        prepare(settings)
        controller.speak(planner.insertedWord(word))
    }

    /// A tapped key, as the keyboard says it: a character through the same rules as typing, and any
    /// other key by its name when keys are spoken.
    func tapped(_ key: Key, settings: SpeechSettings) {
        prepare(settings)
        switch key.action {
        case .character(let text):
            controller.speak(planner.inserted(text, contextBefore: ""))
        default:
            guard settings.speaksCharacters else { return }
            controller.speak([Utterance(key.spokenName)])
        }
    }

    func stop() { controller.stop() }

    private func prepare(_ settings: SpeechSettings) {
        planner.settings = settings
        planner.reset()
        controller.settings = settings
    }
}
