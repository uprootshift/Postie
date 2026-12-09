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

    @Test("Listing and search in a label folder carry its ID")
    func listingAndSearchUseTheLabelID() async throws {
        let transport = FixtureTransport()
        let api = GmailAPI(transport: transport) { "fixture-token" }
        _ = try await api.mailbox(.label("services"), pageToken: nil)
        _ = try await api.search("invoice", in: .label("Services"), pageToken: nil)
        let threads = await transport.requests.filter { $0.url?.path.hasSuffix("/threads") == true }
        #expect(threads.count == 2)
        let listing = Self.items(threads[0])
        #expect(listing["labelIds"] == "Label_7")
        #expect(listing["q"] == nil)
        let search = Self.items(threads[1])
        #expect(search["labelIds"] == "Label_7")
        #expect(search["q"] == "invoice")
    }

    @Test("Searching an unresolved label returns nothing and never searches all mail")
    func unresolvedLabelSearchIsEmpty() async throws {
        let transport = FixtureTransport()
        let api = GmailAPI(transport: transport) { "fixture-token" }
        let page = try await api.search("invoice", in: .label("Notes"), pageToken: nil)
        #expect(page.conversations.isEmpty)
        let paths = await transport.requests.compactMap { $0.url?.path }
        #expect(!paths.contains { $0.hasSuffix("/threads") })
    }

    @Test("userLabels asks for a field mask and keeps only user labels")
    func userLabelsExcludeSystemLabels() async throws {
        let transport = FixtureTransport()
        let api = GmailAPI(transport: transport) { "fixture-token" }
        let labels = try await api.userLabels()
        #expect(labels.map(\.name) == ["Services", "Projects/Archive"])
        #expect(try await api.labelIDs() == ["services": "Label_7", "projects/archive": "Label_9"])
        let requests = await transport.requests
        #expect(requests.count == 1)
        #expect(Self.items(requests[0])["fields"] == "labels(id,name,type)")
    }

    @Test("A label ID Gmail rejects reloads labels.list once and then lists as empty")
    func staleLabelReloadsOnce() async throws {
        let transport = StaleLabelTransport()
        let api = GmailAPI(transport: transport) { "fixture-token" }
        let page = try await api.mailbox(.label("Services"), pageToken: nil)
        #expect(page.conversations.isEmpty)
        let paths = await transport.requests.compactMap { $0.url?.path }
        #expect(paths.filter { $0.hasSuffix("/labels") }.count == 2)
        #expect(paths.filter { $0.hasSuffix("/threads") }.count == 1)
    }

    @Test("modifyMessages makes one batchModify POST with the IDs and label lists")
    func batchModifyRequest() async throws {
        let transport = FixtureTransport()
        let api = GmailAPI(transport: transport) { "fixture-token" }
        try await api.modifyMessages(ids: ["m1", "m2"], add: ["Label_7"], remove: ["INBOX", "UNREAD"])
        let requests = await transport.requests
        #expect(requests.count == 1)
        let request = try #require(requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.path.hasSuffix("/messages/batchModify") == true)
        let body = try #require(request.httpBody)
        let json = try #require(try JSONSerialization.jsonObject(with: body) as? [String: [String]])
        #expect(json["ids"] == ["m1", "m2"])
        #expect(json["addLabelIds"] == ["Label_7"])
        #expect(Set(json["removeLabelIds"] ?? []) == ["INBOX", "UNREAD"])
    }

    private static func items(_ request: URLRequest) -> [String: String] {
        let items = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)?.queryItems ?? []
        return Dictionary(items.map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { first, _ in first })
    }
}

/// The first labels.list has the label; the second does not, and threads rejects the old ID.
private actor StaleLabelTransport: GmailTransport {
    private(set) var requests: [URLRequest] = []
    private var labelCalls = 0

    func send(_ request: URLRequest) async throws -> GmailHTTPResponse {
        requests.append(request)
        let path = request.url!.path
        if path.hasSuffix("/labels") {
            labelCalls += 1
            let body = labelCalls == 1 ? GmailFixtures.labelList : #"{"labels":[]}"#
            return GmailHTTPResponse(data: Data(body.utf8), statusCode: 200)
        }
        return GmailHTTPResponse(data: Data(), statusCode: 400)
    }
}
