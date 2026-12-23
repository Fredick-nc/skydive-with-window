import AppKit
import Combine
import SwiftUI

/// Shows the desktop while it runs and the status pane otherwise, and makes the input mode visible.
@MainActor
final class DesktopWindowController: NSWindowController, NSWindowDelegate, NSToolbarDelegate {
    /// Room around the desktop's screen for the mode border, and for grabbing the window edge to resize.
    private static let margin: CGFloat = 4

    private let session: DesktopSession
    private let desktopScreen = DesktopScreen(frame: .zero)
    private let desktopWindow: DesktopWindow
    private let statusPane: NSView
    private let controlItem = NSToolbarItem(itemIdentifier: .control)
    private var phaseObservation: AnyCancellable?

    init(session: DesktopSession) {
        self.session = session
        statusPane = NSHostingView(rootView: StatusPane(session: session))
        desktopWindow = DesktopWindow(desktopScreen: desktopScreen, contentRect: NSRect(x: 0, y: 0, width: 1120, height: 630))
        super.init(window: desktopWindow)
        configureWindow()
        configureContent()
        desktopScreen.onInput = { [session] event in session.passOn(event) }
        session.onPictureChange = { [desktopScreen] in desktopScreen.pictureChanged() }
        phaseObservation = session.$phase.sink { [weak self] phase in self?.show(phase) }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    var inputMode: InputMode { desktopWindow.inputMode }

    func toggleControl() {
        if inputMode == .watching {
            show()
            desktopWindow.takeControl()
        } else {
            desktopWindow.releaseControl()
        }
    }

    /// Brings the window back from the Dock or from being closed.
    func show() {
        NSApp.comeForward()
        desktopWindow.deminiaturize(nil)
        desktopWindow.makeKeyAndOrderFront(nil)
    }

    // MARK: Setup

    private func configureWindow() {
        desktopWindow.title = L("Skydive's Desktop")
        desktopWindow.contentAspectRatio = NSSize(width: 16, height: 9)
        desktopWindow.contentMinSize = NSSize(width: 800, height: 450)
        desktopWindow.collectionBehavior = .fullScreenPrimary
        desktopWindow.delegate = self
        desktopWindow.center()
        desktopWindow.setFrameAutosaveName("Desktop")
        desktopWindow.onControlRequest = { [weak self] in self?.desktopWindow.takeControl() }
        desktopWindow.onInputModeChange = { [weak self] _ in
            self?.showInputMode()
            self?.announceInputMode()
        }

        let toolbar = NSToolbar(identifier: "Desktop")
        toolbar.delegate = self
        toolbar.displayMode = .iconAndLabel
        desktopWindow.toolbar = toolbar
        controlItem.autovalidates = false // the phase decides, see show(_:)
        controlItem.target = self
        controlItem.action = #selector(controlItemClicked)
    }

    private func configureContent() {
        guard let content = desktopWindow.contentView else { return }
        content.wantsLayer = true
        for (view, margin) in [(desktopScreen, Self.margin), (statusPane, 0)] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
            NSLayoutConstraint.activate([
                view.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: margin),
                view.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -margin),
                view.topAnchor.constraint(equalTo: content.topAnchor, constant: margin),
                view.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -margin),
            ])
        }
    }

    // MARK: Showing state

    private func show(_ phase: DesktopPhase) {
        let isRunning = phase == .running
        if !isRunning { desktopWindow.releaseControl() }
        desktopScreen.show(isRunning ? session.screen : nil)
        desktopScreen.isHidden = !isRunning
        statusPane.isHidden = isRunning
        controlItem.isEnabled = isRunning
        if isRunning { pauseWhileNobodyLooks() }
        showInputMode()
    }

    private func showInputMode() {
        let isControlling = inputMode == .controlling
        desktopWindow.contentView?.layer?.backgroundColor = (isControlling ? NSColor.controlAccentColor : .windowBackgroundColor).cgColor
        controlItem.label = isControlling ? L("Hand Back") : L("Take Control")
        controlItem.image = NSImage(
            systemSymbolName: isControlling ? "eye" : "cursorarrow.click", accessibilityDescription: controlItem.label)
        desktopWindow.subtitle = desktopScreen.isHidden ? "" : isControlling
            ? L("You are in control. Click outside or press ⌃⌥⌘H to hand back.") : L("Watching. Double-click to take control.")
    }

    /// The border and the subtitle change silently for someone who listens to the screen.
    private func announceInputMode() {
        NSAccessibility.post(element: desktopWindow, notification: .announcementRequested, userInfo: [
            .announcement: desktopWindow.subtitle, .priority: NSAccessibilityPriorityLevel.high.rawValue,
        ])
    }

    @objc private func controlItemClicked() { toggleControl() }

    // MARK: Delegates

    /// Closing only hides: the agent keeps working and the menu bar icon brings the window back.
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }

    func windowDidChangeOcclusionState(_ notification: Notification) { pauseWhileNobodyLooks() }

    /// The picture of a minimized or covered window costs nothing. The agent goes on working.
    private func pauseWhileNobodyLooks() {
        session.screen?.setPaused(!desktopWindow.occlusionState.contains(.visible))
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { [.flexibleSpace, .control] }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] { toolbarDefaultItemIdentifiers(toolbar) }

    func toolbar(
        _ toolbar: NSToolbar, itemForItemIdentifier identifier: NSToolbarItem.Identifier, willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        identifier == .control ? controlItem : nil
    }
}

extension NSToolbarItem.Identifier {
    fileprivate static let control = NSToolbarItem.Identifier("control")
}
