import SwiftUI

/// Every kit component, browsable: Foundations, Base, App and iPhone. On the
/// Mac a sidebar of demos beside the detail; on iPhone a list that pushes
/// each demo. `DesignBoard(selection: "button")` shows one demo on its own
/// (the apps' `-screen design:button`).
public struct DesignBoard: View {
    private let fixedSelection: String?
    @State private var selection: String?

    public init(selection: String? = nil) {
        fixedSelection = selection
        _selection = State(initialValue: selection ?? Demo.all.first?.id)
    }

    public var body: some View {
        Group {
            if let fixedSelection, let demo = Demo.all.first(where: { $0.id == fixedSelection }) {
                #if os(iOS)
                    NavigationStack { DemoDetail(demo: demo) }
                #else
                    DemoDetail(demo: demo)
                #endif
            } else {
                browser
            }
        }
        .background(Theme.background)
        .foregroundStyle(Theme.foreground)
        .tint(Theme.primary)
        .onAppear { Typography.register() }
    }

    @ViewBuilder
    private var browser: some View {
        #if os(macOS)
            HStack(spacing: 0) {
                KitSidebar(defaultWidth: 220, minWidth: 180, maxWidth: 320) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 2) {
                            ForEach(Demo.Section.allCases, id: \.self) { section in
                                Text(section.rawValue)
                                    .textStyle(.micro, .medium)
                                    .foregroundStyle(Theme.mutedForeground)
                                    .padding(.horizontal, 8)
                                    .padding(.top, 12)
                                    .padding(.bottom, 2)
                                ForEach(Demo.all.filter { $0.section == section }) { demo in
                                    SidebarRow(label: demo.title, active: selection == demo.id) { selection = demo.id }
                                }
                            }
                        }
                        .padding(8)
                        .padding(.top, 28)
                    }
                }
                if let demo = Demo.all.first(where: { $0.id == selection }) {
                    DemoDetail(demo: demo).id(demo.id)
                } else {
                    Spacer()
                }
            }
        #else
            NavigationStack {
                List {
                    ForEach(Demo.Section.allCases, id: \.self) { section in
                        Section(section.rawValue) {
                            ForEach(Demo.all.filter { $0.section == section }) { demo in
                                NavigationLink(value: demo.id) {
                                    Text(demo.title).textStyle(.body)
                                }
                            }
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .navigationTitle("Design")
                .navigationDestination(for: String.self) { id in
                    if let demo = Demo.all.first(where: { $0.id == id }) { DemoDetail(demo: demo) }
                }
            }
        #endif
    }
}

private struct DemoDetail: View {
    let demo: Demo

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(demo.title).textStyle(.heading, .semibold)
                    Text(demo.description)
                        .textStyle(.body)
                        .foregroundStyle(Theme.mutedForeground)
                }
                demo.content()
            }
            .padding(Theme.isPhone ? 20 : 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
        #endif
        .overlay { NotificationHost() }
    }
}
