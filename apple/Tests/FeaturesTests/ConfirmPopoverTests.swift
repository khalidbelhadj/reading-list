#if os(macOS)
    import AppKit
    import SwiftUI
    import Testing

    @testable import DesignKit

    @MainActor
    struct ConfirmPopoverTests {
        private let window = CGSize(width: 1000, height: 700)
        private let content = CGSize(width: 216, height: 98)

        private func place(_ anchor: CGRect, _ edge: Edge) -> ConfirmPlacement {
            ConfirmPlacement(anchor: anchor, content: content, window: window, preferred: edge)
        }

        @Test func staysInTheWindowUnderAButtonAtItsEdge() {
            let button = CGRect(x: 960, y: 12, width: 28, height: 28)
            let placement = place(button, .bottom)
            #expect(CGRect(origin: .zero, size: window).contains(placement.frame))
            // The arrow is still on the button.
            #expect(abs(placement.frame.minX + placement.arrow - button.midX) < button.width / 2)
        }

        @Test func goesBesideASidebarRowAndStaysInTheWindowAtItsBottom() {
            let placement = place(CGRect(x: 8, y: 670, width: 260, height: 26), .trailing)
            #expect(placement.edge == .trailing)
            #expect(CGRect(origin: .zero, size: window).contains(placement.frame))
        }

        @Test func goesUnderOrOverARowWithNoRoomBesideIt() {
            #expect(place(CGRect(x: 300, y: 100, width: 690, height: 60), .trailing).edge == .bottom)
            let last = place(CGRect(x: 300, y: 660, width: 690, height: 60), .trailing)
            #expect(last.edge == .top)
            #expect(CGRect(origin: .zero, size: window).contains(last.frame))
        }

        @Test func returnConfirmsEscapeCancelsAndOtherKeysWait() throws {
            let host = NSWindow(
                contentRect: CGRect(origin: .zero, size: window), styleMask: [.titled], backing: .buffered,
                defer: false)
            host.isReleasedWhenClosed = false
            let anchor = ConfirmAnchorView(frame: CGRect(x: 900, y: 600, width: 28, height: 28))
            host.contentView?.addSubview(anchor)
            var answers: [String] = []
            anchor.question = ConfirmQuestion(
                title: "Delete this item?", detail: nil, icon: nil, actionTitle: "Delete", edge: .bottom,
                onCancel: { answers.append("cancel") }, onConfirm: { answers.append("confirm") })

            func press(_ keyCode: UInt16, _ modifiers: NSEvent.ModifierFlags = [], isRepeat: Bool = false) throws
                -> Bool
            {
                let event = try #require(
                    NSEvent.keyEvent(
                        with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0,
                        windowNumber: host.windowNumber, context: nil, characters: "", charactersIgnoringModifiers: "",
                        isARepeat: isRepeat, keyCode: keyCode))
                return anchor.takes(event)
            }
            #expect(try press(49))
            #expect(try press(36, isRepeat: true))
            #expect(answers.isEmpty)
            #expect(try press(36))
            #expect(try press(53))
            // A shortcut cancels, and goes on to do its own work.
            #expect(try !press(40, .command))
            #expect(answers == ["confirm", "cancel", "cancel"])
            anchor.question = nil
            #expect(try !press(36))
        }
    }
#endif
