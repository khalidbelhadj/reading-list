#if DEBUG
    import Foundation
    import ReadingCore

    extension AppModel {
        /// `-screen flow`: runs the main write paths through the same model
        /// calls the screens use (create, notes with a card, rate), so the
        /// result can be checked against the server's database.
        func runDebugFlow() {
            guard let library else { return }
            let stamp = Int(Date().timeIntervalSince1970)
            guard let id = createItem(url: "https://example.org/flow-\(stamp)") else { return }
            rename(id, to: "Flow test \(stamp)")
            library.setNotes(
                id, "Notes written by the flow.\n\n```card\nWhat does the flow test?\n---\nThe write path.\n```\n")
            Self.logger.info("flow item \(id, privacy: .public)")
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1))
                guard let card = library.cards.first(where: { $0.itemId == id }) else { return }
                startReview(scope: .new)
                review?.reveal()
                library.rate(cardId: card.id, rating: .good, affectsSchedule: true)
                Self.logger.info("flow card \(card.id, privacy: .public)")
            }
        }
    }
#endif
