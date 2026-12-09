import SwiftUI

/// Drives the shared system color panel for one account at a time.
@MainActor
final class AccountColorPanel {
    private(set) var attachedAccountID: String?
    private var store: AccountStore?
    private var closeObserver: NSObjectProtocol?

    /// Shows the panel at the account's current color and sends its changes to that account.
    func present(accountID: String, store: AccountStore) {
        let panel = NSColorPanel.shared
        // Set the color before attaching, so the echo of this change cannot overwrite the stored color.
        detach()
        panel.showsAlpha = false
        if let current = store.color(for: accountID) { panel.color = NSColor(current.color) }
        attach(accountID: accountID, store: store)
        panel.setTarget(self)
        panel.setAction(#selector(panelChanged(_:)))
        closeObserver = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.detach() }
        }
        panel.orderFront(nil)
    }

    func attach(accountID: String, store: AccountStore) {
        attachedAccountID = accountID
        self.store = store
    }

    @objc private func panelChanged(_ sender: NSColorPanel) {
        colorChanged(AccountColor(.init(nsColor: sender.color)))
    }

    func colorChanged(_ color: AccountColor) {
        guard let id = attachedAccountID, let store else { return }
        store.setColor(color, for: id)
    }

    /// Stops sending panel changes to any account.
    func detach() {
        attachedAccountID = nil
        store = nil
        if let closeObserver { NotificationCenter.default.removeObserver(closeObserver) }
        closeObserver = nil
        let panel = NSColorPanel.shared
        panel.setTarget(nil)
        panel.setAction(nil)
    }

    /// A selection change keeps the panel only for its own account.
    func selectionChanged(to id: String?) {
        if id != attachedAccountID { detach() }
    }

    func closePanel() {
        detach()
        NSColorPanel.shared.close()
    }
}
