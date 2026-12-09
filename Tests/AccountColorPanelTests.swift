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
}
