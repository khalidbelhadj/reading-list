#if os(macOS)
    import Foundation
    import Testing

    @testable import Features

    @MainActor
    struct TransparencyTests {
        private let domain = "TransparencyTests-\(UUID().uuidString)"

        private func make(_ defaults: UserDefaults, systemTint: Double?) -> Transparency {
            Transparency(defaults: defaults, domain: domain, systemTint: { systemTint })
        }

        @Test func matchesTheSystemUntilSet() throws {
            let defaults = try #require(UserDefaults(suiteName: domain))
            defer { defaults.removePersistentDomain(forName: domain) }
            let transparency = make(defaults, systemTint: 0.25)
            #expect(transparency.amount == 0.75)
            #expect(!transparency.isOverridden)
            #expect(make(defaults, systemTint: nil).amount == 0.5)
        }

        @Test func overrideOutlivesTheLaunchAndTheSystemsChanges() throws {
            let defaults = try #require(UserDefaults(suiteName: domain))
            defer { defaults.removePersistentDomain(forName: domain) }
            make(defaults, systemTint: 0.25).set(0.1)
            // Stored as the tint AppKit reads.
            #expect(abs(defaults.double(forKey: Transparency.tintKey) - 0.9) < 0.001)
            let relaunched = make(defaults, systemTint: 0.6)
            #expect(relaunched.isOverridden)
            #expect(abs(relaunched.amount - 0.1) < 0.001)
        }

        @Test func sidebarTurnsSolidOnlyBelowTheSystemsSetting() throws {
            let defaults = try #require(UserDefaults(suiteName: domain))
            defer { defaults.removePersistentDomain(forName: domain) }
            let transparency = make(defaults, systemTint: 0.5)
            #expect(transparency.sidebarSolidity == 0)
            transparency.set(0.25)
            #expect(transparency.sidebarSolidity == 0.5)
            transparency.set(0)
            #expect(transparency.sidebarSolidity == 1)
            #expect(transparency.sidebarPage == 1)
        }

        @Test func sidebarEndsWithNoPageBehindIt() throws {
            let defaults = try #require(UserDefaults(suiteName: domain))
            defer { defaults.removePersistentDomain(forName: domain) }
            // The clear end is clear whatever the system is set to.
            for tint in [0, 0.5, 1] {
                let transparency = make(defaults, systemTint: tint)
                transparency.set(1)
                #expect(transparency.sidebarSolidity == 0)
                #expect(transparency.sidebarPage == 0)
                transparency.matchSystem()
                #expect(transparency.sidebarSolidity == 0)
                #expect(transparency.sidebarPage == 1)
            }
        }

        @Test func canGoBackToTheSystem() throws {
            let defaults = try #require(UserDefaults(suiteName: domain))
            defer { defaults.removePersistentDomain(forName: domain) }
            let transparency = make(defaults, systemTint: 0.25)
            transparency.set(1)
            transparency.matchSystem()
            #expect(!transparency.isOverridden)
            #expect(transparency.amount == 0.75)
            #expect(defaults.persistentDomain(forName: domain)?[Transparency.tintKey] == nil)
        }
    }
#endif
