import Foundation
import Testing
@testable import Postie

@Suite("Gmail label folders in the REST client", .timeLimit(.minutes(1)))
struct GmailLabelAPITests {
    @Test("A label missing from labels.list lists as empty without a threads request")
    func missingLabelMakesNoThreadsRequest() async throws {
        let transport = FixtureTransport()
        let api = GmailAPI(transport: transport) { "fixture-token" }
        let page = try await api.mailbox(.label("Notes"), pageToken: nil)
        #expect(page.conversations.isEmpty)
        #expect(page.nextPageToken == nil)
        let paths = await transport.requests.compactMap { $0.url?.path }
        #expect(paths.contains { $0.hasSuffix("/labels") })
        #expect(!paths.contains { $0.hasSuffix("/threads") })
    }
}
