import Foundation
import ReadingCore

extension AppModel {
    /// Opens the screen the launch arguments ask for (`DebugRoute`).
    func applyRoute() {
        switch route.name {
        case "item":
            if let target = route.argument, target != "first" { openItem(target) }
        case "review": startDebugReview(revealed: route.argument == "revealed")
        case "deck": destination = .deck
        case "items": destination = .items
        case "list-drag": if route.argument == "page" { destination = .items }
        case "capture": isCapturing = true
        case "new-menu":
            isPanelOpen = true
        case "new-note": createNote()
        case "new-list": newList()
        case "edit-link":
            if let target = route.argument {
                editLink(target)
            } else if case .item(let id) = mostRecentDestination {
                editLink(id)
            }
        case "panel":
            isPanelOpen = true
            #if DEBUG
                if route.argument == "autoplay" { Task { await autoplayPanel() } }
            #endif
        case "search":
            searchQuery = route.argument ?? ""
            isPanelOpen = true
        case "settings":
            settingsTab = SettingsTab(rawValue: route.argument ?? "") ?? .general
            isShowingSettings = true
        case "reveal":
            // What picking the first result of a notes search does.
            if let query = route.argument, let result = library?.search(query).first, let itemId = result.itemId {
                openItem(itemId, revealing: result.matchedQuery)
            }
        case "palette": palette = PaletteRequest(route: route.argument)
        case "list": if let id = routeList?.id { openItem(id) }
        case "list-picker":
            // For the item last opened, or the first of a list named after the colon.
            if let list = routeList, let member = itemsShown(inList: list.id).first { openItem(member.id) }
            if let id = currentItem?.id { chooseLists(for: [id]) }
        case "reorder-lists":
            isPanelOpen = true
            isReorderingLists = true
        #if DEBUG && os(macOS)
            case "window": openDebugWindow()
        #endif
        #if DEBUG
            case "flow": runDebugFlow()
            case "linked":
                // What a click on a link to the item named after the colon does.
                Task {
                    try? await Task.sleep(for: .milliseconds(600))
                    if let target = route.argument { followLink(to: target) }
                }
            case "delete":
                Task {
                    // The item's page comes first, as it does for a person.
                    try? await Task.sleep(for: .milliseconds(600))
                    deleteRequest = currentItem?.id
                }
        #endif
        default: break
        }
    }

    /// The list the route names by its title, else the first.
    private var routeList: Item? {
        library?.lists.first { $0.title.lowercased() == route.argument?.lowercased() } ?? library?.lists.first
    }
}

#if DEBUG
    extension AppModel {
        /// `-screen panel:autoplay`: opens and closes the panel slowly, for recording its motion.
        func autoplayPanel() async {
            while !Task.isCancelled {
                isPanelOpen = false
                try? await Task.sleep(for: .seconds(2))
                isPanelOpen = true
                try? await Task.sleep(for: .seconds(4))
            }
        }
    }
#endif
