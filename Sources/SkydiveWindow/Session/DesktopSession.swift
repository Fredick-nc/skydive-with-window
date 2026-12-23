import Combine
import CoreGraphics
import DesktopAccount
import DesktopLink
import Foundation

enum DesktopPhase: Equatable {
    case settingUp(next: SetupStep)
    case off
    case starting
    case running
    case failed(String)
}

private enum GuardError: Error {
    case notAllowed
}

/// The single owner of the connection to the agent's desktop. The window and the menus read `phase` and call
/// these actions.
@MainActor
final class DesktopSession: ObservableObject {
    private static let checkInterval = Duration.seconds(1)
    /// The first login of a new account takes macOS a while.
    private static let startLimit = Duration.seconds(300)
    private static let mostHangUps = 5
    private nonisolated static let mostSilences = 5

    @Published private(set) var phase = DesktopPhase.off
    @Published private(set) var screen: ScreenConnection?
    var onPictureChange: (() -> Void)?
    var onPointerMove: ((CGPoint) -> Void)?

    private var inputGuard: InputGuard?
    private var link: InputLink?
    private var isAside = false
    /// How often macOS has closed the connection since it last sent a picture.
    private var hangUps = 0
    /// Keeps App Nap from slowing the hand-over down while the window is minimized or covered.
    private var activity: NSObjectProtocol?

    // MARK: Setting up

    func perform(_ step: SetupStep) {
        do { try step.perform() } catch SetupError.cancelled {} catch { phase = .failed(describe(error)) }
    }

    func removeDesktop() async {
        await disconnect()
        do {
            try AccountSetup.remove(prompt: L("Skydive Window removes the agent's account and everything in it."))
            waitForSetup()
        } catch SetupError.cancelled {
            phase = .off
        } catch {
            phase = .failed(describe(error))
        }
    }

    /// The person does most steps in System Settings, so the only way to notice is to look.
    private func waitForSetup() {
        Task {
            while let step = SetupStep.allCases.first(where: { !$0.isDone }) {
                if phase != .settingUp(next: step) { phase = .settingUp(next: step) }
                try? await Task.sleep(for: Self.checkInterval)
                guard case .settingUp = phase else { return }
            }
            await powerOn()
        }
    }

    // MARK: Running

    func powerOn() async {
        guard phase != .starting, phase != .running else { return }
        guard SetupStep.allCases.allSatisfy(\.isDone), let userID = AgentAccount.userID else { return waitForSetup() }
        guard let password = AgentAccount.password else {
            phase = .failed(L("The app may not read the password of the agent's account from your keychain."))
            return
        }
        phase = .starting
        hangUps = 0
        activity = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "The agent is working")
        do {
            let screen = try await Self.logIn(password)
            guard phase == .starting else { return screen.close() }

            let link = InputLink(path: Installation.relaySocket, relayUserID: userID)
            let inputGuard = InputGuard(against: userID) { [weak self] event in
                link.send(event)
                guard event.isFromMouse else { return }
                let place = event.location
                DispatchQueue.main.async { self?.onPointerMove?(place) }
            }
            guard inputGuard.start() else { throw GuardError.notAllowed }
            self.link = link
            self.inputGuard = inputGuard
            try await open(link)

            // Not before: asked for pictures while the agent is still being logged in, macOS hangs up.
            show(screen, password)
            phase = .running
            watch(inputGuard)
        } catch is CancellationError {
            // Whoever ended it has said why in `phase`.
        } catch {
            await disconnect()
            phase = .failed(describe(error))
        }
    }

    /// The first time this starts the agent's login session, from then on it joins it.
    private static func logIn(_ password: String) async throws -> ScreenConnection {
        try await Task.detached {
            for _ in 1..<Self.mostSilences {
                do {
                    return try ScreenConnection(account: AgentAccount.name, password: password)
                } catch LinkError.silent {}
            }
            return try ScreenConnection(account: AgentAccount.name, password: password)
        }.value
    }

    private func show(_ screen: ScreenConnection, _ password: String) {
        self.screen = screen
        screen.start(
            onChange: { [weak self] in
                DispatchQueue.main.async {
                    self?.hangUps = 0
                    self?.onPictureChange?()
                }
            },
            onEnd: { [weak self] error in Task { @MainActor in await self?.showAgain(insteadOf: screen, error, password) } })
    }

    /// The agent does not need the picture, so it goes on working while the app looks for a new one.
    private func showAgain(insteadOf old: ScreenConnection, _ error: Error, _ password: String) async {
        while screen === old, hangUps < Self.mostHangUps {
            hangUps += 1
            try? await Task.sleep(for: Self.checkInterval)
            guard screen === old, let new = try? await Self.logIn(password) else { continue }
            return screen === old ? show(new, password) : new.close()
        }
        await ended(old, error)
    }

    /// The relay is among the first programs of the agent's login session, but the session has to be there first.
    private func open(_ link: InputLink) async throws {
        let deadline = ContinuousClock.now + Self.startLimit
        // Once the connection has been given up, opening the link would let the agent go on without a guard.
        while self.link === link {
            do {
                return try link.open { [weak self] in Task { @MainActor in await self?.ended(link, LinkError.closed) } }
            } catch LinkError.notListening where ContinuousClock.now < deadline {
                try await Task.sleep(for: Self.checkInterval)
            }
        }
        throw CancellationError()
    }

    /// Nothing tells the app when the person withdraws the permission.
    private func watch(_ inputGuard: InputGuard) {
        Task {
            while self.inputGuard === inputGuard {
                guard inputGuard.isStanding else { return await ended(inputGuard, GuardError.notAllowed) }
                try? await Task.sleep(for: Self.checkInterval)
            }
        }
    }

    /// For the time another person is at the Mac's own screen: the agent's events would reach them, because the
    /// guard only stands in this login session.
    func stepAside() async {
        guard phase == .running || phase == .starting else { return }
        isAside = true
        phase = .off
        await disconnect()
    }

    func comeBack() async {
        guard isAside else { return }
        isAside = false
        await powerOn()
    }

    /// Ends the agent's login session. Its programs are closed.
    func turnOff() async {
        link?.logOut()
        await disconnect()
        phase = .off
    }

    /// The agent's programs are stopped until there is a new link.
    func disconnect() async {
        // Connections that end on purpose are forgotten first, so that `ended` does not take it for a failure.
        let (link, inputGuard, screen) = (link, inputGuard, screen)
        (self.link, self.inputGuard, self.screen) = (nil, nil, nil)
        screen?.close()
        // The guard has to stand until the agent has stopped.
        await link?.close()
        inputGuard?.stop()
        activity.map(ProcessInfo.processInfo.endActivity)
        activity = nil
    }

    private func ended(_ connection: AnyObject, _ error: Error) async {
        guard connection === screen || connection === link || connection === inputGuard else { return }
        await disconnect()
        phase = .failed(describe(error))
    }

    func passOn(_ event: CGEvent) { link?.send(event) }

    private func describe(_ error: Error) -> String {
        switch error {
        case GuardError.notAllowed: L("The app is no longer allowed to use Accessibility.")
        case LinkError.notListening, LinkError.silent: L("The agent's desktop does not answer.")
        case LinkError.screenNotShared: L("macOS does not share the screen. Turn Screen Sharing off and on again in System Settings.")
        case LinkError.accessDenied: L("The agent's account may not use Screen Sharing.")
        case LinkError.closed: L("The connection to the agent's desktop has ended.")
        case LinkError.unexpected(let detail): L("This version of macOS answers in an unexpected way: %@", detail)
        case SetupError.failed(let message): message
        default: error.localizedDescription
        }
    }
}
