import Foundation
import Testing
@testable import Postie

@MainActor
struct AccountColorPanelTests {
    func makeStore() -> AccountStore {
        let vault = MemoryAccountVault([stored("a", addedAt: 1), stored("b", addedAt: 2)])
        let store = AccountStore(vault: vault, oauth: nil, webSignIn: nil, defaults: UserDefaults(suiteName: "postie-tests-\(UUID().uuidString)")!)
        store.restore()
        return store
    }

    func stored(_ sub: String, addedAt: TimeInterval) -> StoredAccount {
        StoredAccount(
            identity: GoogleIdentity(id: sub, email: "\(sub)@example.com", name: nil),
            credentials: GoogleCredentials(refreshToken: "r", accessToken: "a", expiresAt: .distantFuture, scopes: Set(GoogleOAuthClient.requiredScopes)),
            addedAt: Date(timeIntervalSince1970: addedAt)
        )
    }

    @Test("A panel color change updates only the attached account")
    func changesOnlyAttachedAccount() {
        let store = makeStore()
        let before = store.color(for: "b")
        let panel = AccountColorPanel()
        panel.attach(accountID: "a", store: store)
        let picked = AccountColor(red: 0.1, green: 0.2, blue: 0.3)
        panel.colorChanged(picked)
        #expect(store.color(for: "a")?.hex == picked.hex)
        #expect(store.color(for: "b") == before)
    }

    @Test("Detaching stops changes; a selection of the attached account keeps it attached")
    func detachRules() {
        let store = makeStore()
        let panel = AccountColorPanel()
        let first = AccountColor(red: 0.1, green: 0.2, blue: 0.3)
        let second = AccountColor(red: 0.7, green: 0.6, blue: 0.5)
        let aBefore = store.color(for: "a"), bBefore = store.color(for: "b")

        // Selection moves to another account: detached, nothing changes.
        panel.attach(accountID: "a", store: store)
        panel.selectionChanged(to: "b")
        #expect(panel.attachedAccountID == nil)
        panel.colorChanged(first)
        #expect(store.color(for: "a") == aBefore)
        #expect(store.color(for: "b") == bBefore)

        // Settings closed (explicit detach): nothing changes.
        panel.attach(accountID: "a", store: store)
        panel.detach()
        panel.colorChanged(first)
        #expect(store.color(for: "a") == aBefore)
        #expect(store.color(for: "b") == bBefore)

        // Selection equals the attached account: stays attached.
        panel.attach(accountID: "a", store: store)
        panel.selectionChanged(to: "a")
        #expect(panel.attachedAccountID == "a")
        panel.colorChanged(second)
        #expect(store.color(for: "a")?.hex == second.hex)
        #expect(store.color(for: "b") == bBefore)
    }
}
