import AppIntents

/// What an intent says when it cannot do its job.
enum IntentFailure: Error, CustomLocalizedStringResourceConvertible {
    case signedOut
    case nothingToSave
    case itemNotFound
    case cardNotFound

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .signedOut: "Open Reading List and sign in first."
        case .nothingToSave: "There was no link or note to save."
        case .itemNotFound: "That item is not in your reading list any more."
        case .cardNotFound: "That card is not in your deck any more."
        }
    }
}
