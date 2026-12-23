import Darwin
import Foundation

/// The programs that run in the agent's account, without those that belong to macOS.
struct AgentPrograms {
    private static let systemFolders = ["/System/", "/usr/libexec/", "/usr/sbin/", "/usr/bin/", "/sbin/", "/bin/", "/Library/Apple/"]

    /// They keep everything they have open, and notice nothing but the clock.
    func stop() { signal(SIGSTOP) }

    func goOn() { signal(SIGCONT) }

    func logOut() {
        let launchctl = Process()
        launchctl.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        launchctl.arguments = ["bootout", "gui/\(getuid())"]
        try? launchctl.run()
    }

    private func signal(_ signal: Int32) {
        for process in processes() where process != getpid() {
            guard let path = path(of: process), !Self.systemFolders.contains(where: path.hasPrefix) else { continue }
            kill(process, signal)
        }
    }

    private func processes() -> [pid_t] {
        let size = proc_listpids(UInt32(PROC_UID_ONLY), getuid(), nil, 0)
        // Some more may start in the meantime.
        var processes = [pid_t](repeating: 0, count: Int(size) / MemoryLayout<pid_t>.size + 32)
        let filled = proc_listpids(UInt32(PROC_UID_ONLY), getuid(), &processes, Int32(processes.count * MemoryLayout<pid_t>.size))
        return Array(processes.prefix(Int(max(0, filled)) / MemoryLayout<pid_t>.size))
    }

    private func path(of process: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        return proc_pidpath(process, &buffer, UInt32(buffer.count)) > 0 ? String(cString: buffer) : nil
    }
}
