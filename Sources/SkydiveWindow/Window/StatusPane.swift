import DesktopCore
import SwiftUI

/// What the window shows while there is no desktop to look at.
struct StatusPane: View {
    @ObservedObject var session: DesktopSession
    @State private var microphone = false

    var body: some View {
        VStack(spacing: 20) {
            switch session.phase {
            case .notCreated: welcome
            case .creating(let stage): creating(stage)
            case .off: off
            case .starting: ProgressView(L("Starting the desktop…"))
            case .suspending: ProgressView(L("Saving the desktop…"))
            case .failed(let message): failed(message)
            case .running: EmptyView()
            }
        }
        .frame(maxWidth: 460)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(32)
    }

    private var welcome: some View {
        let host = session.host
        return Group {
            header("macwindow.on.rectangle", L("Give Skydive a desktop of its own"))
            Text(L("Skydive gets a second Mac inside this window, with its own mouse and keyboard. Yours stay yours."))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 8) {
                requirement(host.hasEnoughDisk, L("%@ of free disk space", size(HostResources.requiredDiskBytes)),
                            detail: L("%@ available", size(host.freeDiskBytes)))
                requirement(host.hasComfortableMemory, L("%@ of memory recommended", size(HostResources.comfortableMemoryBytes)),
                            detail: L("this Mac has %@", size(host.memoryBytes)))
            }
            Toggle(L("Let the desktop hear the microphone, for voice commands"), isOn: $microphone)
            Button(L("Create Desktop")) { session.create(microphone: microphone) }
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
                .disabled(!host.hasEnoughDisk)
            Text(L("Downloads macOS from Apple once, more than 10 GB."))
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func creating(_ stage: CreationStage) -> some View {
        Group {
            header("arrow.down.circle", L("Creating the desktop"))
            ProgressView(value: stage.fraction) { Text(title(of: stage)) }
            Text(L("This happens once. You can minimize the window and carry on with your work."))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            Button(L("Cancel")) { Task { await session.cancelCreation() } }
        }
    }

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
            Button(L("Try Again")) { Task { await session.retry() } }.controlSize(.large)
        }
    }

    private func header(_ symbol: String, _ title: String) -> some View {
        VStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 44)).foregroundStyle(.tint).accessibilityHidden(true)
            Text(title).font(.title2.bold())
        }
    }

    private func requirement(_ isMet: Bool, _ title: String, detail: String) -> some View {
        Label {
            Text(title) + Text(verbatim: "  ") + Text(detail).foregroundStyle(.secondary)
        } icon: {
            Image(systemName: isMet ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(isMet ? .green : .orange)
                .accessibilityLabel(isMet ? L("Met") : L("Not met"))
        }
    }

    private func title(of stage: CreationStage) -> String {
        switch stage {
        case .findingImage:
            return L("Looking for the right version of macOS…")
        case .downloading(let received, let total):
            return L("Downloading macOS from Apple: %@ of %@", size(UInt64(received)), size(UInt64(max(0, total))))
        case .installing(let fraction):
            return L("Installing macOS: %d%%", Int(fraction * 100))
        }
    }

    private func size(_ bytes: UInt64) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: bytes), countStyle: .memory)
    }
}
