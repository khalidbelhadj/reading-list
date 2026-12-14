import DesignKit
import ReadingCore
import SwiftUI
import WidgetKit

/// The capture widget: a quiet invitation to write something down.
struct CaptureView: View {
    let family: WidgetFamily
    private let link = DeepLink.capture.url(scheme: AppConfig.urlScheme())

    var body: some View {
        Group {
            switch family {
            #if os(iOS)
                case .accessoryCircular:
                    ZStack {
                        Circle().stroke(.tertiary, lineWidth: 4)
                        Icon(.plus, size: 24).widgetAccentable()
                    }
                case .accessoryRectangular:
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Icon(.plus, size: 12)
                            Text("New item").font(Typography.sans(13, .semibold))
                        }
                        .widgetAccentable()
                        Text("Save a link or a note").font(Typography.sans(13, .regular)).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
            #endif
            default:
                small
            }
        }
        .widgetURL(link)
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Capture").textStyle(.small, .medium).foregroundStyle(Theme.mutedForeground)
            Spacer(minLength: 0)
            ZStack {
                Circle().fill(Theme.primary)
                Icon(.plus, size: 22).foregroundStyle(Theme.primaryForeground)
            }
            .frame(width: 52, height: 52)
            .widgetAccentable()
            Text("New item").font(Typography.sans(22, .regular)).tracking(-0.4)
                .foregroundStyle(Theme.foreground).padding(.top, 12)
            Text("Link or note").textStyle(.micro).foregroundStyle(Theme.mutedForeground).padding(.top, 1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(16)
    }
}
