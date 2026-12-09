import Foundation
import Testing
@testable import Postie

/// Plays the sign-in sheet: approves immediately and echoes the request's state.
@MainActor
final class FakeWebSignIn: WebAuthenticating {
    var cancels = false
    private(set) var urls: [URL] = []

    func authenticate(url: URL, callbackScheme: String) async throws -> URL {
        urls.append(url)
        if cancels { throw GoogleAuthError.cancelled }
        let state = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "state" }?.value ?? ""
        return URL(string: "\(callbackScheme):/oauthredirect?code=code&state=\(state)")!
    }
}

@Suite("Connected accounts", .timeLimit(.minutes(1)))
@MainActor
struct AccountStoreTests {
    /// Signs in as whichever account `next` names; token refreshes succeed unless `refreshError` is set.
    final class Script: @unchecked Sendable {
        var next = (sub: "u1", email: "a@example.com")
        var scope = OAuthFixtures.allScopes
        var refreshError: String?
    }

    func makeStore(vault: any AccountVault = MemoryAccountVault(), script: Script = Script(),
                   web: FakeWebSignIn = FakeWebSignIn(),
                   defaults: UserDefaults = UserDefaults(suiteName: "postie-tests-\(UUID().uuidString)")!) -> (AccountStore, Script, FakeWebSignIn, TokenTransport) {
        let transport = TokenTransport { form in
            if form["grant_type"] == "refresh_token" {
                if let error = script.refreshError { return (400, #"{"error":"\#(error)"}"#) }
                return (200, OAuthFixtures.tokenBody(refreshToken: nil, accessToken: "refreshed"))
            }
            return (200, OAuthFixtures.tokenBody(sub: script.next.sub, email: script.next.email, scope: script.scope))
        }
        let store = AccountStore(
            vault: vault, oauth: GoogleOAuthClient(clientID: OAuthFixtures.clientID, transport: transport),
            webSignIn: web, defaults: defaults
        )
        return (store, script, web, transport)
    }

    func add(_ store: AccountStore, _ script: Script, sub: String, email: String) async {
        script.next = (sub, email)
        store.addAccount()
        while store.isBusy { await Task.yield() }
    }

    @Test("The first account added is the default until another is chosen")
    func defaults() async {
        let (store, script, _, _) = makeStore()
        await add(store, script, sub: "u1", email: "a@example.com")
        await add(store, script, sub: "u2", email: "b@example.com")
        #expect(store.accounts.map(\.email) == ["a@example.com", "b@example.com"])
        #expect(store.defaultAccount?.id == "u1")
        store.setDefault("u2")
        #expect(store.defaultAccount?.id == "u2")
        store.remove("u2")
        #expect(store.defaultAccount?.id == "u1")
        store.setDefault("missing")
        #expect(store.defaultAccount?.id == "u1")
    }

    @Test("Accounts and their order survive a relaunch")
    func persistence() async {
        let vault = MemoryAccountVault()
        let (first, script, _, _) = makeStore(vault: vault)
        await add(first, script, sub: "u1", email: "a@example.com")
        await add(first, script, sub: "u2", email: "b@example.com")
        let (second, _, _, _) = makeStore(vault: vault)
        second.restore()
        #expect(second.accounts.map(\.id) == ["u1", "u2"])
        #expect(second.accounts.allSatisfy { !$0.needsReconnect })
    }

    @Test("Signing in an existing account renews it without reordering")
    func reconnect() async {
        let (store, script, _, _) = makeStore()
        await add(store, script, sub: "u1", email: "a@example.com")
        await add(store, script, sub: "u2", email: "b@example.com")
        let added = store.accounts[0].addedAt
        await add(store, script, sub: "u1", email: "a@example.com")
        #expect(store.accounts.map(\.id) == ["u1", "u2"])
        #expect(store.accounts[0].addedAt == added)
    }

    @Test("Closing the sign-in sheet is not an error")
    func cancelling() async {
        let (store, script, web, _) = makeStore()
        web.cancels = true
        await add(store, script, sub: "u1", email: "a@example.com")
        #expect(store.accounts.isEmpty)
        #expect(store.error == nil)
    }

    @Test("An account that withheld a Gmail permission is not added")
    func missingScope() async {
        let (store, script, _, _) = makeStore()
        script.scope = "openid email profile \(GoogleOAuthClient.gmailModifyScope)"
        await add(store, script, sub: "u1", email: "a@example.com")
        #expect(store.accounts.isEmpty)
        #expect(store.error != nil)
    }

    @Test("Calendar permission upgrades only the selected account and survives restoring credentials")
    func calendarGrant() async throws {
        let vault = MemoryAccountVault()
        let (store, script, web, _) = makeStore(vault: vault)
        await add(store, script, sub: "u1", email: "a@example.com")
        let added = store.accounts[0].addedAt
        #expect(!store.hasCalendarAccess("u1"))
        #expect(!store.accounts[0].needsReconnect)
        script.scope += " https://www.googleapis.com/auth/calendar.events.readonly"
        store.enableCalendarAccess("u1")
        while store.isBusy { await Task.yield() }
        #expect(store.accounts.map(\.id) == ["u1"])
        #expect(store.accounts[0].addedAt == added)
        #expect(store.hasCalendarAccess("u1"))
        let url = try #require(web.urls.last)
        let query = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        #expect(query.first { $0.name == "login_hint" }?.value == "a@example.com")
        #expect(query.first { $0.name == "scope" }?.value?.contains("calendar.events.readonly") == true)
        let (restored, _, _, _) = makeStore(vault: vault)
        restored.restore()
        #expect(restored.hasCalendarAccess("u1"))
    }

    @Test("Declining optional Calendar access does not disconnect mail; cancelling leaves it unchanged")
    func calendarDenied() async throws {
        let (store, script, web, _) = makeStore()
        await add(store, script, sub: "u1", email: "a@example.com")
        store.enableCalendarAccess("u1")
        while store.isBusy { await Task.yield() }
        #expect(!store.hasCalendarAccess("u1"))
        #expect(store.error != nil)
        #expect(store.calendarConnectionErrors["u1"] != nil)
        #expect(!store.accounts[0].needsReconnect)
        #expect(try await store.accessToken(for: "u1") == "access-1")
        web.cancels = true
        store.enableCalendarAccess("u1")
        while store.isBusy { await Task.yield() }
        #expect(store.error == nil)
        #expect(store.calendarConnectionErrors["u1"] == nil)
        #expect(store.accounts.map(\.id) == ["u1"])
        #expect(try await store.accessToken(for: "u1") == "access-1")
    }

    @Test("Choosing a different Google account for Calendar never replaces or adds an account")
    func calendarWrongAccount() async throws {
        let vault = MemoryAccountVault()
        let (store, script, _, _) = makeStore(vault: vault)
        await add(store, script, sub: "u1", email: "a@example.com")
        script.next = ("u2", "b@example.com")
        script.scope += " https://www.googleapis.com/auth/calendar.events.readonly"
        store.enableCalendarAccess("u1")
        while store.isBusy { await Task.yield() }
        #expect(store.accounts.map(\.id) == ["u1"])
        #expect(try vault.loadAll().map(\.id) == ["u1"])
        #expect(store.calendarConnectionErrors["u1"] != nil)
        #expect(store.calendarConnectionErrors["u2"] == nil)
        #expect(!store.hasCalendarAccess("u1"))
        #expect(store.error != nil)
    }

    @Test("Successful Calendar reconnect invalidates a failed lookup even when the permission was already granted")
    func calendarReconnectReloadsStatus() async throws {
        let (store, script, web, _) = makeStore()
        script.scope += " https://www.googleapis.com/auth/calendar.events.readonly"
        await add(store, script, sub: "u1", email: "a@example.com")
        let mail = GmailConversation(id: "t", subject: "Invitation", messages: [CalendarFixtures.message("m")])
        let api = HubAPI([mail])
        await api.setCalendarResult(.failure(.http(403)))
        let hub = MailHub(accounts: store, persistsMail: false, syncsInBackground: false) { _ in api }
        await hub.reconcile()
        let model = CalendarConversationModel(hub: hub, key: ConversationKey(accountID: "u1", threadID: "t"))
        let invitation = try CalendarFixtures.parse()
        await model.load(mail)
        #expect(model.calendarStatusMessage(for: invitation) != nil)
        let before = model.loadRequest(for: mail)
        #expect(store.hasCalendarAccess("u1"))
        store.enableCalendarAccess("u1")
        while store.isBusy { await Task.yield() }
        #expect(store.hasCalendarAccess("u1"))
        #expect(model.loadRequest(for: mail) != before, "The view's task must rerun after successful same-scope sign-in")
        await api.setCalendarResult(.success(.accepted))
        await model.load(mail)
        #expect(model.calendarStatus(for: invitation) == .accepted)
        #expect(model.calendarStatusMessage(for: invitation) == nil)
        let renewed = model.loadRequest(for: mail)
        web.cancels = true
        store.enableCalendarAccess("u1")
        while store.isBusy { await Task.yield() }
        #expect(model.loadRequest(for: mail) == renewed, "Cancelling sign-in must not invalidate a working snapshot")
        web.cancels = false
        await add(store, script, sub: "u2", email: "b@example.com")
        store.enableCalendarAccess("u2")
        while store.isBusy { await Task.yield() }
        #expect(model.loadRequest(for: mail) == renewed, "Another account's reconnect must not reload this account's invitations")
    }

    @Test("Concurrent requests share one token refresh")
    func sharedRefresh() async throws {
        let stale = StoredAccount(
            identity: GoogleIdentity(id: "u1", email: "a@example.com", name: nil),
            credentials: GoogleCredentials(refreshToken: "r", accessToken: "old", expiresAt: .distantPast,
                                           scopes: Set(GoogleOAuthClient.requiredScopes)),
            addedAt: Date()
        )
        let vault = MemoryAccountVault([stale])
        let (store, _, _, transport) = makeStore(vault: vault)
        store.restore()
        async let one = store.accessToken(for: "u1")
        async let two = store.accessToken(for: "u1")
        #expect(try await [one, two] == ["refreshed", "refreshed"])
        #expect(await transport.forms.count == 1)
        #expect(try vault.loadAll().first?.credentials.accessToken == "refreshed")
        #expect(try await store.accessToken(for: "u1") == "refreshed")
        #expect(await transport.forms.count == 1)
    }

    @Test("A revoked account asks to reconnect and a removed one has no token")
    func revoked() async throws {
        let (store, script, _, _) = makeStore()
        await add(store, script, sub: "u1", email: "a@example.com")
        script.refreshError = "invalid_grant"
        // Force a refresh by replacing the credentials with expired ones.
        let vaultAccount = StoredAccount(
            identity: store.accounts[0].identity,
            credentials: GoogleCredentials(refreshToken: "r", accessToken: "old", expiresAt: .distantPast, scopes: Set(GoogleOAuthClient.requiredScopes)),
            addedAt: store.accounts[0].addedAt
        )
        let (restored, _, _, _) = makeStore(vault: MemoryAccountVault([vaultAccount]), script: script)
        restored.restore()
        await #expect(throws: GmailError.signInRequired) { try await restored.accessToken(for: "u1") }
        #expect(restored.accounts.first?.needsReconnect == true)
        restored.remove("u1")
        await #expect(throws: GmailError.signInRequired) { try await restored.accessToken(for: "u1") }
    }

    /// A vault whose Keychain delete fails, for the removal-failure case.
    final class FailingDeleteVault: AccountVault {
        let base: MemoryAccountVault
        init(_ base: MemoryAccountVault) { self.base = base }
        func loadAll() throws -> [StoredAccount] { try base.loadAll() }
        func save(_ account: StoredAccount) throws { try base.save(account) }
        func delete(id: String) throws { throw KeychainError(status: -1) }
    }

    func storedAccount(_ sub: String, addedAt: TimeInterval) -> StoredAccount {
        StoredAccount(
            identity: GoogleIdentity(id: sub, email: "\(sub)@example.com", name: nil),
            credentials: GoogleCredentials(refreshToken: "r", accessToken: "a", expiresAt: .distantFuture, scopes: Set(GoogleOAuthClient.requiredScopes)),
            addedAt: Date(timeIntervalSince1970: addedAt)
        )
    }

    func freshDefaults() -> UserDefaults { UserDefaults(suiteName: "postie-tests-\(UUID().uuidString)")! }

    @Test("Accounts get distinct palette colors in the order added, and keep them after a relaunch")
    func colorsAssignedDistinctAndPersisted() async {
        let palette = AccountColor.palette
        let vault = MemoryAccountVault([storedAccount("u3", addedAt: 3), storedAccount("u1", addedAt: 1), storedAccount("u2", addedAt: 2)])
        let defaults = freshDefaults()
        let (store, _, _, _) = makeStore(vault: vault, defaults: defaults)
        store.restore()
        #expect(store.color(for: "u1") == palette[0])
        #expect(store.color(for: "u2") == palette[1])
        #expect(store.color(for: "u3") == palette[2])
        let (again, _, _, _) = makeStore(vault: vault, defaults: defaults)
        #expect(again.color(for: "u2") == palette[1])
        again.restore()
        #expect(again.accounts.map { again.color(for: $0.id) } == Array(palette.prefix(3)))

        // A third account added through sign-in takes the first unused color.
        let twoVault = MemoryAccountVault([storedAccount("u1", addedAt: 1), storedAccount("u2", addedAt: 2)])
        let (added, script, _, _) = makeStore(vault: twoVault, defaults: freshDefaults())
        added.restore()
        await add(added, script, sub: "u9", email: "new@example.com")
        #expect(added.color(for: "u9") == palette[2])

        // A malformed stored value counts as missing and is reassigned.
        let broken = freshDefaults()
        broken.set(["u1": "not-a-color", "u2": palette[0].hex], forKey: "accountColors")
        let (repaired, _, _, _) = makeStore(vault: twoVault, defaults: broken)
        repaired.restore()
        #expect(repaired.color(for: "u2") == palette[0])
        #expect(repaired.color(for: "u1") == palette[1])
    }

    @Test("A chosen color is stored, survives a relaunch, and unknown accounts are ignored")
    func setColorPersists() {
        let vault = MemoryAccountVault([storedAccount("u1", addedAt: 1), storedAccount("u2", addedAt: 2)])
        let defaults = freshDefaults()
        let (store, _, _, _) = makeStore(vault: vault, defaults: defaults)
        store.restore()
        let custom = AccountColor(red: 0.1, green: 0.2, blue: 0.3)
        store.setColor(custom, for: "u2")
        #expect(store.color(for: "u2")?.hex == custom.hex)
        store.setColor(custom, for: "missing")
        #expect(store.color(for: "missing") == nil)
        let (again, _, _, _) = makeStore(vault: vault, defaults: defaults)
        again.restore()
        #expect(again.color(for: "u2")?.hex == custom.hex)
        #expect(again.color(for: "u1") == AccountColor.palette[0])
    }

    @Test("Removing an account clears its color, a failed removal and a reconnect keep it")
    func removeClearsColorReconnectKeepsIt() async {
        let custom = AccountColor(red: 0.9, green: 0.1, blue: 0.4)
        let memory = MemoryAccountVault([storedAccount("u1", addedAt: 1), storedAccount("u2", addedAt: 2)])
        let defaults = freshDefaults()
        let (store, script, _, _) = makeStore(vault: memory, defaults: defaults)
        store.restore()
        store.setColor(custom, for: "u2")

        // Reconnecting keeps the custom color.
        await add(store, script, sub: "u2", email: "u2@example.com")
        #expect(store.color(for: "u2")?.hex == custom.hex)

        // A failed Keychain delete keeps the account and its color.
        let (failing, _, _, _) = makeStore(vault: FailingDeleteVault(memory), defaults: defaults)
        failing.restore()
        failing.remove("u2")
        #expect(failing.accounts.contains { $0.id == "u2" })
        #expect(failing.color(for: "u2")?.hex == custom.hex)

        // A successful removal drops it, and a re-added account gets a fresh color.
        store.remove("u2")
        #expect(store.color(for: "u2") == nil)
        await add(store, script, sub: "u2", email: "u2@example.com")
        #expect(store.color(for: "u2") == AccountColor.palette[1])
    }
}
