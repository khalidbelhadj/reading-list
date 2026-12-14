import Foundation

#if DEBUG
    extension Library {
        /// Fills a user's database with a small believable library and makes
        /// that user the current one, so the widgets have something real to
        /// read. Debug builds only (`-screen widgets:seed`).
        public static func seedDemo(userId: String = "demo-widgets", state: SharedState = .app) throws {
            let store = try LocalStore(userId: userId)
            let now = Date()
            let hour: TimeInterval = 3600
            let items: [(String, String, Bool, Bool)] = [
                ("Spaced repetition and the forgetting curve", "https://gwern.net/spaced-repetition", true, false),
                ("How to build a calm interface", "https://maggieappleton.com/calm", false, false),
                ("Why we sleep", "https://aeon.co/essays/why-we-sleep", false, true),
                ("Ten things I have learned", "https://paulgraham.com/ten.html", true, false),
                ("Bartosz Ciechanowski: Lights and shadows", "https://ciechanow.ski/lights-and-shadows", false, false),
                ("Notes on the new Swift concurrency", "https://swift.org/blog/concurrency", false, false),
                ("A field guide to type design", "https://fonts.google.com/knowledge", false, true),
            ]
            try store.transaction { db in
                for (offset, entry) in items.enumerated() {
                    let created = now.addingTimeInterval(-Double(offset) * 5 * hour)
                    try Item(
                        id: "demo-\(offset)", title: entry.0, url: entry.1, starred: entry.2, read: entry.3,
                        createdAt: created, updatedAt: created
                    ).insert(db)
                }
                let cards: [(String, String, String, Double, Int)] = [
                    (
                        "What does the forgetting curve describe?",
                        "How memory retention decays roughly exponentially with time unless the material is reviewed.",
                        "demo-0", -2, 0
                    ),
                    (
                        "Why does review at expanding intervals work?", "Each recall flattens the curve.", "demo-0", -1,
                        0
                    ),
                    ("What is the spacing effect?", "Spread practice beats massed practice.", "demo-0", -3, 0),
                    ("What makes an interface calm?", "It asks for attention only when it must.", "demo-1", -1, 0),
                    ("What is a stable ordering?", "Equal elements keep their relative order.", "demo-5", -4, 0),
                    ("What is an actor?", "A type that isolates its state from concurrent access.", "demo-5", -1, 0),
                    ("Why serif for long text?", "Letter shapes guide the eye along a line.", "demo-6", -2, 0),
                    ("Later card", "Not due yet.", "demo-6", 30, 0),
                    ("Rated this morning", "Done.", "demo-3", 48, 1),
                    ("Rated earlier", "Done.", "demo-3", 70, 1),
                ]
                for (offset, entry) in cards.enumerated() {
                    try Card(
                        id: "democard\(offset)", itemId: entry.2, front: entry.0, back: entry.1, state: .review,
                        due: now.addingTimeInterval(entry.3 * hour), interval: 3, reps: 2,
                        lastReviewedAt: entry.4 == 1
                            ? now.addingTimeInterval(-hour) : now.addingTimeInterval(-96 * hour),
                        createdAt: now, updatedAt: now
                    ).insert(db)
                }
            }
            state.currentUserId = userId
            state.revealedCardId = nil
        }
    }
#endif
