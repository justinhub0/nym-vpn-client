import AppSettingsCore
import ComposableArchitecture
import ConfigurationManagerClient
import Foundation
import NymLogger
#if os(iOS)
import AppVersionProvider
#endif
#if os(macOS)
import GRPCManagerClient
#endif

@Reducer
public struct SantasFeature {
    @ObservableState
    public struct State: Equatable {
        var actualEnv: String
        var currentAppEnv: String
        var libVersion: String
        var logFilesSize: String

        var envs: [Env] { Env.allCases }

        public init(
            actualEnv: String = "",
            currentAppEnv: String = "",
            libVersion: String = "",
            logFilesSize: String = ""
        ) {
            self.actualEnv = actualEnv
            self.currentAppEnv = currentAppEnv
            self.libVersion = libVersion
            self.logFilesSize = logFilesSize
        }
    }

    public enum Action {
        case currentAppEnvLoaded(String)
        case daemonVersionLoaded(String)
        case envButtonTapped(Env)
        case logFilesSizeLoaded(String)
        case networkNameLoaded(String?)
        case onTask
        case refreshDaemonInfoButtonTapped
    }

    @Dependency(\.configurationManager)
    var configurationManager
    #if os(macOS)
    @Dependency(\.grpcManager)
    var grpcManager
    #endif

    public init() {}

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .currentAppEnvLoaded(env):
                state.currentAppEnv = env
                return .none

            case let .daemonVersionLoaded(version):
                state.libVersion = version
                return .none

            case let .envButtonTapped(env):
                state.currentAppEnv = env.rawValue
                return .run { _ in
                    await configurationManager.updateEnv(env)
                }

            case let .logFilesSizeLoaded(size):
                state.logFilesSize = size
                return .none

            case let .networkNameLoaded(name):
                if let name { state.actualEnv = name }
                return .none

            case .onTask:
                #if os(iOS)
                return .merge(
                    .run { send in
                        let env = await MainActor.run { configurationManager.currentEnv().rawValue }
                        await send(.currentAppEnvLoaded(env))
                        let actual = await MainActor.run {
                            configurationManager.networkEnv()?.current().nymNetwork.networkName ?? "unknown"
                        }
                        await send(.networkNameLoaded(actual))
                        await send(.daemonVersionLoaded(AppVersionProvider.libVersion))
                    },
                    .run { send in
                        await send(.logFilesSizeLoaded(currentLogFilesSize()))
                    }
                )
                #elseif os(macOS)
                return .merge(
                    .run { send in
                        let env = await MainActor.run { configurationManager.currentEnv().rawValue }
                        await send(.currentAppEnvLoaded(env))
                    },
                    .run { send in
                        await send(.logFilesSizeLoaded(currentLogFilesSize()))
                    },
                    .run { send in
                        for await event in grpcManager.observe() {
                            switch event {
                            case let .networkNameChanged(name):
                                await send(.networkNameLoaded(name))
                            case let .daemonVersionChanged(version):
                                await send(.daemonVersionLoaded(version))
                            default:
                                break
                            }
                        }
                    },
                    .run { _ in
                        try? await grpcManager.version()
                    }
                )
                #endif

            case .refreshDaemonInfoButtonTapped:
                #if os(macOS)
                return .run { _ in
                    try? await grpcManager.version()
                }
                #else
                return .none
                #endif
            }
        }
    }
}

// MARK: - Helpers

private func currentLogFilesSize() -> String {
    let fm = FileManager.default
    var totalSize: UInt64 = 0
    for type in LogFileType.allCases {
        guard let url = LogFileManager.logFileURL(logFileType: type),
              let attrs = try? fm.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? UInt64
        else { continue }
        totalSize += size
    }
    return ByteCountFormatter.string(fromByteCount: Int64(totalSize), countStyle: .file)
}
