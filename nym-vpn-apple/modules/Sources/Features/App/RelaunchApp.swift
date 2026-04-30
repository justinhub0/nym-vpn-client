import Dependencies
import Foundation
#if os(macOS)
import AppKit
#endif

// MARK: - DependencyKey

private enum RelaunchAppKey: DependencyKey {
    static let liveValue: @Sendable () async -> Void = {
        #if os(macOS)
        await MainActor.run {
            let bundlePath = Bundle.main.bundlePath
            let task = Process()
            task.launchPath = "/bin/sh"
            task.arguments = ["-c", "sleep 1 && open '\(bundlePath)'"]
            try? task.run()
            NSApplication.shared.terminate(nil)
        }
        #endif
    }
    static let testValue: @Sendable () async -> Void = {}
}

// MARK: - DependencyValues

extension DependencyValues {
    var relaunchApp: @Sendable () async -> Void {
        get { self[RelaunchAppKey.self] }
        set { self[RelaunchAppKey.self] = newValue }
    }
}
