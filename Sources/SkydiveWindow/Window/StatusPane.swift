import SwiftUI

/// What the window shows while there is no desktop to look at.
struct StatusPane: View {
    @ObservedObject var session: DesktopSession

    var body: some View {
        VStack(spacing: 20) {
            switch session.phase {
            case .settingUp(let next): setup(next)
            case .off: off
            case .starting: ProgressView(L("Starting the desktop…"))
            case .failed(let message): failed(message)
            case .running: EmptyView()
            }
        }
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    // MARK: Setting up

    private func setup(_ next: SetupStep) -> some View {
        Group {
            header("macwindow.on.rectangle", L("Give Skydive a desktop of its own"))
            Text(L("Skydive works in this window, with its own mouse and keyboard. Yours stay yours."))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(SetupStep.allCases.enumerated()), id: \.element) { index, step in
                    row(index + 1, step, isNext: step == next, isDone: step.isDone)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func row(_ number: Int, _ step: SetupStep, isNext: Bool, isDone: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: isDone ? "checkmark.circle.fill" : "\(number).circle")
                .font(.title2)
                .foregroundStyle(isDone ? .green : isNext ? .accentColor : .secondary)
                .accessibilityLabel(isDone ? L("Done") : L("Not done yet"))
            VStack(alignment: .leading, spacing: 8) {
                Text(step.title).font(.headline).foregroundStyle(isNext || isDone ? .primary : .secondary)
                if isNext {
                    Text(step.explanation).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Button(step.action) { session.perform(step) }.buttonStyle(.borderedProminent)
                }
            }
        }
    }

    // MARK: Other states

    private var off: some View {
        Group {
            header("power", L("The desktop is off"))
            Button(L("Turn On")) { Task { await session.powerOn() } }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
        }
    }

    private func failed(_ message: String) -> some View {
        Group {
            header("exclamationmark.triangle", L("Something went wrong"))
            Text(message).multilineTextAlignment(.center).textSelection(.enabled)
            Button(L("Try Again")) { Task { await session.powerOn() } }.controlSize(.large)
        }
    }

    private func header(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 44)).foregroundStyle(.tint).accessibilityHidden(true)
            Text(title).font(.title2.bold())
        }
    }
}

extension SetupStep {
    fileprivate var title: String {
        switch self {
        case .moveToApplications: L("Put the app in the Applications folder")
        case .createAccount: L("Create the agent's account")
        case .allowControl: L("Allow Accessibility")
        case .turnOnScreenSharing: L("Turn on Screen Sharing")
        }
    }

    fileprivate var explanation: String {
        switch self {
        case .moveToApplications: L("Both accounts have to be able to open it. Move it there, then open it again.")
        case .createAccount: L("An ordinary account without administrator rights. macOS asks for your password once.")
        case .allowControl: L("So the app can keep the agent's mouse and keyboard away from yours.")
        case .turnOnScreenSharing: L("It brings the agent's desktop into this window. Other computers cannot reach it.")
        }
    }

    fileprivate var action: String {
        switch self {
        case .moveToApplications: L("Show in Finder")
        case .createAccount: L("Create Account…")
        case .allowControl, .turnOnScreenSharing: L("Open System Settings")
        }
    }
}
