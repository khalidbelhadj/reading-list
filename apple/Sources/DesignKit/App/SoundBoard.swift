import SwiftUI

public struct SoundEntry: Identifiable {
    public let label: String
    /// What the sound marks, in a few words.
    public let moment: String
    public let play: () -> Void
    public var id: String { label }

    public init(label: String, moment: String, play: @escaping () -> Void) {
        self.label = label
        self.moment = moment
        self.play = play
    }
}

/// The app's sounds laid out to audition: one button per moment.
public struct SoundBoard: View {
    let sounds: [SoundEntry]

    public init(sounds: [SoundEntry]) { self.sounds = sounds }

    public var body: some View {
        VStack(spacing: 2) {
            ForEach(sounds) { sound in
                HStack(spacing: 12) {
                    Button(action: sound.play) {
                        Text(sound.label).frame(width: 72, alignment: .leading)
                    }
                    .buttonStyle(.kit(.secondary, .sm))
                    Text(sound.moment)
                        .textStyle(.small)
                        .foregroundStyle(Theme.mutedForeground)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8)
                .frame(height: Theme.isPhone ? 40 : Theme.rowHeight)
            }
        }
    }
}
