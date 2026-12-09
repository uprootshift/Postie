import SwiftUI

enum SettingsKey {
    static let showsDockBadge = "showsDockBadge"
    static let lightMessagePanels = "lightMessagePanels"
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
    @State private var colorPanel = AccountColorPanel()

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
                        AccountRow(account: account, color: accounts.color(for: account.id), isDefault: account.id == accounts.defaultAccount?.id)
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
                    Button("Color…") { colorPanel.present(accountID: account.id, store: accounts) }
                    Button("Make Default") { accounts.setDefault(account.id) }
                        .disabled(account.id == accounts.defaultAccount?.id)
                    Button("Remove…", role: .destructive) { removing = account }
                }
            }
        }
        .onChange(of: selection) { _, current in colorPanel.selectionChanged(to: current) }
        .onDisappear { colorPanel.closePanel() }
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
        Button("Color…") {
            selection = account.id
            colorPanel.present(accountID: account.id, store: accounts)
        }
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
    let color: AccountColor?
    let isDefault: Bool

    var body: some View {
        HStack {
            if let color {
                Circle()
                    .fill(color.color)
                    .frame(width: 12, height: 12)
                    .accessibilityHidden(true)
            }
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
    @AppStorage(SettingsKey.lightMessagePanels) private var lightMessagePanels = false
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
            Toggle("Always show message list and messages in light mode", isOn: $lightMessagePanels)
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

    private var pinned: [String] { stored.names }
    private var unpinned: [String] {
        hub.availableLabels.filter { name in !pinned.contains(name) }
    }

    var body: some View {
        Section {
            ForEach(Array(pinned.enumerated()), id: \.element) { index, name in
                HStack {
                    Label(name, systemImage: Mailbox.label(name).symbol)
                    Spacer()
                    Button("Move \(name) Up", systemImage: "chevron.up") { swap(index, index - 1) }
                        .disabled(index == 0)
                    Button("Move \(name) Down", systemImage: "chevron.down") { swap(index, index + 1) }
                        .disabled(index == pinned.count - 1)
                    Button("Unpin \(name)", systemImage: "minus.circle") { change { $0.unpin(name) } }
                }
                .buttonStyle(.borderless)
                .labelStyle(.iconOnly)
            }
            ForEach(unpinned, id: \.self) { name in
                HStack {
                    Text(name).foregroundStyle(.secondary)
                    Spacer()
                    Button("Pin") { change { $0.pin(name) } }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Pin \(name)")
                }
            }
        } header: {
            Text("Label folders")
        } footer: {
            Text("Pinned Gmail labels appear in the sidebar. Unpinning only removes the folder from Postie.")
        }
        .task { await hub.loadAvailableLabels() }
    }

    private func swap(_ i: Int, _ j: Int) {
        guard pinned.indices.contains(i), pinned.indices.contains(j) else { return }
        var names = pinned
        names.swapAt(i, j)
        save(PinnedLabels(names: names))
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
