import SwiftUI

enum SettingsKey {
    static let showsDockBadge = "showsDockBadge"
    static let messageTextSize = "messageTextSize"
    static let conversationListTextSize = "conversationListTextSize"
    static let pinnedLabels = "pinnedLabels"
}

struct SettingsView: View {
    let hub: MailHub

    var body: some View {
        TabView {
            Tab("Accounts", systemImage: "person.crop.circle") {
                AccountSettings(hub: hub)
            }
            Tab("General", systemImage: "gearshape") {
                GeneralSettings(hub: hub)
            }
        }
        .scenePadding()
        .frame(width: 480, height: 480)
    }
}

private struct AccountSettings: View {
    let hub: MailHub
    @State private var selection: String?
    @State private var removing: AccountStore.Entry?

    private var accounts: AccountStore { hub.accounts }
    private var selectedAccount: AccountStore.Entry? { accounts.accounts.first { $0.id == selection } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if accounts.accounts.isEmpty {
                ContentUnavailableView {
                    Label("No Accounts", systemImage: "person.crop.circle.badge.plus")
                } description: {
                    Text("Add a Gmail account to read and send mail.")
                }
                .frame(maxHeight: .infinity)
            } else {
                List(selection: $selection) {
                    ForEach(accounts.accounts) { account in
                        AccountRow(account: account, isDefault: account.id == accounts.defaultAccount?.id)
                            .tag(account.id)
                            .contextMenu { menu(for: account) }
                    }
                }
                .listStyle(.bordered)
                .alternatingRowBackgrounds()
                .frame(maxHeight: .infinity)
                .accessibilityLabel("Accounts")
            }

            if let message = accounts.error {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else if let issue = accounts.configurationIssue {
                Text(issue)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Button("Add Account…") { accounts.addAccount() }
                    .disabled(accounts.isBusy || accounts.configurationIssue != nil)
                if accounts.isBusy { ProgressView().controlSize(.small).accessibilityLabel("Connecting…") }
                Spacer()
                if let account = selectedAccount {
                    if account.needsReconnect {
                        Button("Reconnect") { accounts.reconnect(account.id) }
                            .disabled(accounts.isBusy)
                    }
                    Button("Make Default") { accounts.setDefault(account.id) }
                        .disabled(account.id == accounts.defaultAccount?.id)
                    Button("Remove…", role: .destructive) { removing = account }
                }
            }
        }
        .onChange(of: accounts.accounts) { _, current in
            if !current.contains(where: { $0.id == selection }) { selection = nil }
        }
        .confirmationDialog(
            removing.map { String(localized: "Remove \($0.email)?") } ?? "",
            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
            presenting: removing
        ) { account in
            Button("Remove Account", role: .destructive) { Task { await hub.removeAccount(account.id) } }
        } message: { _ in
            Text("Mail saved on this Mac for offline reading will be removed. Nothing is deleted from Gmail.")
        }
    }

    @ViewBuilder
    private func menu(for account: AccountStore.Entry) -> some View {
        Button("Make Default") { accounts.setDefault(account.id) }
            .disabled(account.id == accounts.defaultAccount?.id)
        if account.needsReconnect {
            Button("Reconnect") { accounts.reconnect(account.id) }
        }
        Divider()
        Button("Remove…", role: .destructive) { removing = account }
    }
}

private struct AccountRow: View {
    let account: AccountStore.Entry
    let isDefault: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(account.email)
                if let name = account.identity.name, !name.isEmpty {
                    Text(name)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            Spacer()
            if account.needsReconnect {
                Label("Needs sign-in", systemImage: "exclamationmark.triangle")
                    .font(.subheadline)
                    .foregroundStyle(.orange)
            }
            if isDefault {
                Text("Default")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: Capsule())
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

private struct GeneralSettings: View {
    let hub: MailHub
    @AppStorage(SettingsKey.showsDockBadge) private var showsDockBadge = true
    @AppStorage(SettingsKey.conversationListTextSize) private var listTextSize = ConversationListTextSize.defaultSize
    @Environment(UpdaterModel.self) private var updater

    var body: some View {
        @Bindable var updater = updater
        Form {
            Section {
                Picker("Message list text size", selection: $listTextSize) {
                    ForEach(ConversationListTextSize.range, id: \.self) { size in
                        if size == ConversationListTextSize.defaultSize {
                            Text("\(size) pt (Default)").tag(size)
                        } else {
                            Text("\(size) pt").tag(size)
                        }
                    }
                }
            } footer: {
                Text("Adjusts senders, subjects, previews, and metadata. Message body text size is controlled separately in View > Text Size.")
            }
            LabelFolderSettings(hub: hub)
            Toggle("Show unread count on the Dock icon", isOn: $showsDockBadge)
            Toggle("Check for updates automatically", isOn: $updater.checksAutomatically)
        }
        .formStyle(.grouped)
    }
}

/// Chooses which Gmail labels are sidebar folders. Every change goes through `hub.setPinnedLabels`.
private struct LabelFolderSettings: View {
    let hub: MailHub
    /// Read so the list redraws when the pins change; writes go through the hub.
    @AppStorage(SettingsKey.pinnedLabels) private var stored = PinnedLabels(names: PinnedLabels.defaultNames)

    /// The list shows every row so the whole Settings form scrolls, not the list inside it.
    private static let rowHeight: CGFloat = 28

    private var pinned: [String] { stored.names }
    private var unpinned: [String] {
        hub.availableLabels.filter { name in !pinned.contains(name) }
    }

    var body: some View {
        Section {
            List {
                ForEach(pinned, id: \.self) { name in
                    HStack {
                        Label(name, systemImage: Mailbox.label(name).symbol)
                        Spacer()
                        Button("Unpin") { change { $0.unpin(name) } }
                            .accessibilityLabel("Unpin \(name)")
                    }
                }
                .onMove { source, destination in
                    var names = pinned
                    names.move(fromOffsets: source, toOffset: destination)
                    save(PinnedLabels(names: names))
                }
                ForEach(unpinned, id: \.self) { name in
                    HStack {
                        Text(name).foregroundStyle(.secondary)
                        Spacer()
                        Button("Pin") { change { $0.pin(name) } }
                            .accessibilityLabel("Pin \(name)")
                    }
                }
            }
            .scrollDisabled(true)
            .frame(height: max(Self.rowHeight * 4, Self.rowHeight * CGFloat(pinned.count + unpinned.count)))
            .accessibilityLabel("Label folders")
        } header: {
            Text("Label folders")
        } footer: {
            Text("Pinned Gmail labels appear in the sidebar. Drag to reorder. Unpinning only removes the folder from Postie.")
        }
        .task { await hub.loadAvailableLabels() }
    }

    private func change(_ edit: (inout PinnedLabels) -> Void) {
        var labels = stored
        edit(&labels)
        save(labels)
    }

    private func save(_ labels: PinnedLabels) {
        Task { await hub.setPinnedLabels(labels) }
    }
}

#Preview("General settings") {
    GeneralSettings(hub: MailHub(accounts: AccountStore(vault: MemoryAccountVault()), persistsMail: false, syncsInBackground: false))
        .environment(UpdaterModel(startingUpdater: false))
        .scenePadding()
        .frame(width: 480, height: 290)
}
