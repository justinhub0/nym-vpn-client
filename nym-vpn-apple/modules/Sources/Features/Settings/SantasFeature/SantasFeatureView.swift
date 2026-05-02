import AppSettingsCore
import ComposableArchitecture
import Components
import ConfigurationManagerClient
import Sharing
import SwiftUI

public struct SantasFeatureView: View {
    @Bindable var store: StoreOf<SantasFeature>
    @Shared(.isLewesEnabled) var isLewesEnabled
    @Shared(.isMixnetTuningEnabled) var isMixnetTuningEnabled

    public init(store: StoreOf<SantasFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: NymSpacing.section) {
                environmentDetailsCard
                environmentSwitcherCard
                togglesCard
                logsCard
            }
            .padding(.horizontal, NymSpacing.component)
            .padding(.vertical, NymSpacing.section)
        }
        .scrollIndicators(.never)
        .background(Color.Nym.background.ignoresSafeArea())
        .navigationTitle("🎅 Santa's menu 🎅")
        .task { await store.send(.onTask).finish() }
    }
}

// MARK: - Cards

private extension SantasFeatureView {
    var environmentDetailsCard: some View {
        santasCard {
            VStack(alignment: .leading, spacing: NymSpacing.sm) {
                Text("Environment Details")
                    .nymTextStyle(.titleSmall)
                    .foregroundStyle(Color.Nym.primary)
                Text("App environment: \(store.currentAppEnv)")
                    .nymTextStyle(.bodyDefault)
                    .foregroundStyle(Color.Nym.textPrimary)
                Text("Daemon/lib environment: \(store.actualEnv)")
                    .nymTextStyle(.bodyDefault)
                    .foregroundStyle(Color.Nym.textPrimary)
                Text("Daemon/lib version: \(store.libVersion)")
                    .nymTextStyle(.bodyDefault)
                    .foregroundStyle(Color.Nym.textPrimary)
                #if os(macOS)
                Button("Refetch daemon info") {
                    store.send(.refreshDaemonInfoButtonTapped)
                }
                .buttonStyle(.bordered)
                #endif
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(NymSpacing.component)
        }
    }

    var environmentSwitcherCard: some View {
        santasCard {
            VStack(alignment: .leading, spacing: NymSpacing.sm) {
                Text("Environment")
                    .nymTextStyle(.titleSmall)
                    .foregroundStyle(Color.Nym.primary)
                #if os(macOS)
                Text("⚠️ Please restart daemon after switching the env ⚠️")
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.warning)
                #endif
                HStack(spacing: NymSpacing.sm) {
                    ForEach(store.envs, id: \.self) { env in
                        Button(env.rawValue) {
                            store.send(.envButtonTapped(env))
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(NymSpacing.component)
        }
    }

    var togglesCard: some View {
        santasCard {
            VStack(spacing: 0) {
                NymToggle(
                    "Lewes enabled",
                    isOn: Binding($isLewesEnabled)
                )
                .padding(NymSpacing.component)
                NymDivider()
                    .padding(.leading, NymSpacing.component)
                NymToggle(
                    "Mixnet tuning",
                    isOn: Binding($isMixnetTuningEnabled)
                )
                .padding(NymSpacing.component)
            }
        }
    }

    var logsCard: some View {
        santasCard {
            VStack(alignment: .leading, spacing: NymSpacing.sm) {
                Text("Logs")
                    .nymTextStyle(.titleSmall)
                    .foregroundStyle(Color.Nym.primary)
                Text("Logs size: \(store.logFilesSize)")
                    .nymTextStyle(.bodyDefault)
                    .foregroundStyle(Color.Nym.textPrimary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(NymSpacing.component)
        }
    }
}

// MARK: - Helpers

private extension SantasFeatureView {
    @ViewBuilder
    func santasCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(Color.Nym.backgroundCard)
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Preview

#Preview("Dark") {
    NavigationStack {
        SantasFeatureView(
            store: Store(initialState: SantasFeature.State(
                actualEnv: "mainnet",
                currentAppEnv: "mainnet",
                libVersion: "1.2.3",
                logFilesSize: "1.2 MB"
            )) {
                SantasFeature()
            }
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Light") {
    NavigationStack {
        SantasFeatureView(
            store: Store(initialState: SantasFeature.State(
                actualEnv: "sandbox",
                currentAppEnv: "sandbox",
                libVersion: "1.2.3",
                logFilesSize: "1.2 MB"
            )) {
                SantasFeature()
            }
        )
    }
    .preferredColorScheme(.light)
}
