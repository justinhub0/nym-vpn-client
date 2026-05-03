import Components
import ComposableArchitecture
import SwiftUI

public struct SettingsListFeatureView: View {
    @Bindable var store: StoreOf<SettingsListFeature>

    public init(store: StoreOf<SettingsListFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: NymSpacing.default) {
                if let banner = store.expiredSubscriptionBanner {
                    NymSnackbar(
                        item: banner,
                        onDismiss: { store.send(.renewNowTapped) }
                    )
                }
                accountCard
                supportCard
                networkCard
                appSettingsCard
                logsAndDataCard
                legalCard
                logOutCard
                quitCard
                footer
            }
            .padding(.horizontal, NymSpacing.component)
            .padding(.vertical, NymSpacing.section)
        }
        .scrollIndicators(.never)
        .background(Color.Nym.background.ignoresSafeArea())
        .navigationTitle("settings.list.title".localizedString)
        .nymAlert(store: $store.scope(state: \.$alert, action: \.alert)) {
            store.send(.logoutConfirmed)
        }
        .task { await store.send(.onTask).finish() }
    }
}

// MARK: - Preview

#Preview("Dark") {
    NavigationStack {
        SettingsListFeatureView(
            store: Store(initialState: SettingsListFeature.State(
                appVersion: "1.3.31",
                daemonVersion: "1.2.3"
            )) {
                SettingsListFeature()
            }
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Light") {
    NavigationStack {
        SettingsListFeatureView(
            store: Store(initialState: SettingsListFeature.State(
                appVersion: "1.3.31",
                daemonVersion: "1.2.3"
            )) {
                SettingsListFeature()
            }
        )
    }
    .preferredColorScheme(.light)
}

// MARK: - Cards

private extension SettingsListFeatureView {
    @ViewBuilder var accountCard: some View {
        if case .signedIn(let planStatus) = store.credentialState {
            settingsCard {
                navigationRow(
                    label: "settings.list.accountAndDevices".localizedString,
                    attributedSubtitle: accountRowAttributedSubtitle(for: planStatus),
                    systemImage: "person.crop.circle"
                ) {
                    store.send(.accountAndDevicesRowTapped)
                }
                NymDivider()
                    .padding(.leading, Constants.rowHorizontalPadding)
                navigationRow(
                    label: "settings.list.passphrase".localizedString,
                    systemImage: "key"
                ) {
                    store.send(.passphraseRowTapped)
                }
            }
        }
    }

    var supportCard: some View {
        settingsCard {
            navigationRow(
                label: "settings.list.supportAndFeedback".localizedString,
                systemImage: "bubble.left"
            ) {
                store.send(.supportAndFeedbackRowTapped)
            }
        }
    }

    var networkCard: some View {
        settingsCard {
            NymToggle(
                "settings.list.killSwitch".localizedString,
                isOn: $store.isKillSwitchEnabled,
                subtitle: "settings.list.killSwitch.subtitle".localizedString,
                systemImage: "wifi.slash"
            )
            .rowPadding()
            NymDivider()
                .padding(.leading, Constants.rowHorizontalPadding)
            NymToggle(
                "settings.list.ipv6Support".localizedString,
                isOn: $store.isIPv6SupportEnabled,
                subtitle: "settings.list.ipv6Support.subtitle".localizedString,
                systemImage: "globe"
            )
            .rowPadding()
            NymDivider()
                .padding(.leading, Constants.rowHorizontalPadding)
            NymToggle(
                "settings.list.lanBypass".localizedString,
                isOn: $store.isLANBypassEnabled,
                subtitle: "settings.list.lanBypass.subtitle".localizedString,
                systemImage: "network"
            )
            .rowPadding()
            NymDivider()
                .padding(.leading, Constants.rowHorizontalPadding)
            NymToggle(
                "settings.list.airporting".localizedString,
                isOn: $store.isAirportingEnabled,
                systemImage: "location"
            )
            .rowPadding()
            NymDivider()
                .padding(.leading, Constants.rowHorizontalPadding)
            navigationRow(
                label: "settings.list.splitTunneling".localizedString,
                subtitle: "settings.list.splitTunneling.subtitle".localizedString,
                systemImage: "arrow.branch"
            ) {
                store.send(.splitTunnelingRowTapped)
            }
            NymDivider()
                .padding(.leading, Constants.rowHorizontalPadding)
            navigationRow(
                label: "settings.list.antiCensorship".localizedString,
                systemImage: "antenna.radiowaves.left.and.right"
            ) {
                store.send(.antiCensorshipRowTapped)
            }
        }
    }

    var appSettingsCard: some View {
        settingsCard {
            NymToggle(
                "settings.list.launchAtStartup".localizedString,
                isOn: $store.isLaunchAtStartupEnabled,
                systemImage: "bolt"
            )
            .rowPadding()
            NymDivider()
                .padding(.leading, Constants.rowHorizontalPadding)
            NymToggle(
                "settings.list.appInSystemTray".localizedString,
                isOn: $store.isAppInSystemTrayEnabled,
                subtitle: "settings.list.appInSystemTray.subtitle".localizedString,
                systemImage: "menubar.dock.rectangle"
            )
            .rowPadding()
            NymDivider()
                .padding(.leading, Constants.rowHorizontalPadding)
            navigationRow(
                label: "settings.list.notifications".localizedString,
                systemImage: "bell"
            ) {
                store.send(.notificationsRowTapped)
            }
            NymDivider()
                .padding(.leading, Constants.rowHorizontalPadding)
            navigationRow(
                label: "settings.list.powerManagement".localizedString,
                systemImage: "battery.100"
            ) {
                store.send(.powerManagementRowTapped)
            }
            NymDivider()
                .padding(.leading, Constants.rowHorizontalPadding)
            navigationRow(
                label: "settings.list.appShortcuts".localizedString,
                systemImage: "command"
            ) {
                store.send(.appShortcutsRowTapped)
            }
        }
    }

    var logsAndDataCard: some View {
        settingsCard {
            navigationRow(
                label: "settings.list.logsAndData".localizedString,
                systemImage: "lock"
            ) {
                store.send(.logsAndDataRowTapped)
            }
        }
    }

    var legalCard: some View {
        settingsCard {
            navigationRow(
                label: "settings.list.legal".localizedString,
                systemImage: "doc.text"
            ) {
                store.send(.legalRowTapped)
            }
        }
    }

    @ViewBuilder var logOutCard: some View {
        if case .signedIn = store.credentialState {
            settingsCard {
                navigationRow(
                    label: "settings.list.logOut".localizedString,
                    systemImage: "rectangle.portrait.and.arrow.right"
                ) { store.send(.logOutRowTapped) }
            }
        }
    }

    var quitCard: some View {
        settingsCard {
            Button {
                store.send(.quitNymVPNTapped)
            } label: {
                HStack(spacing: NymSpacing.sm) {
                    GenericImage(systemImageName: "xmark")
                        .foregroundStyle(Color.Nym.error)
                        .frame(width: 20, height: 20)
                    Text("settings.list.quitNymVPN".localizedString)
                        .nymTextStyle(.titleSmall)
                        .foregroundStyle(Color.Nym.error)
                    Spacer()
                }
                .padding(.vertical, Constants.rowVerticalPadding)
                .padding(.horizontal, Constants.rowHorizontalPadding)
            }
            .buttonStyle(.plain)
        }
    }

    var footer: some View {
        VStack(alignment: .leading, spacing: NymSpacing.xxs) {
            if !store.appVersion.isEmpty {
                Text("\("settings.list.appVersion".localizedString): \(store.appVersion)")
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textSecondary)
            }
            if let daemonVersion = store.daemonVersion {
                Text("\("settings.list.daemonVersion".localizedString): \(daemonVersion)")
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, NymSpacing.component)
        .contentShape(Rectangle())
        .onTapGesture(count: 3) {
            guard store.isSantaClaus else { return }
            store.send(.appVersionTripleTapped)
        }
    }
}

// MARK: - Row helpers

private extension SettingsListFeatureView {
    func navigationRow(
        label: String,
        subtitle: String? = nil,
        systemImage: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: NymSpacing.sm) {
                if let systemImage {
                    GenericImage(systemImageName: systemImage)
                        .foregroundStyle(Color.Nym.textSecondary)
                        .frame(width: 20, height: 20)
                }
                VStack(alignment: .leading, spacing: NymSpacing.xxs) {
                    Text(verbatim: label)
                        .nymTextStyle(.titleSmall)
                        .foregroundStyle(Color.Nym.textPrimary)
                    if let subtitle {
                        Text(verbatim: subtitle)
                            .nymTextStyle(.bodySmall)
                            .foregroundStyle(Color.Nym.textSecondary)
                    }
                }
                Spacer()
                GenericImage(systemImageName: "chevron.right")
                    .foregroundStyle(Color.Nym.gray1)
                    .frame(width: 14, height: 14)
            }
            .padding(.vertical, Constants.rowVerticalPadding)
            .padding(.horizontal, Constants.rowHorizontalPadding)
        }
        .buttonStyle(.plain)
    }

    func navigationRow(
        label: String,
        attributedSubtitle: AttributedString?,
        systemImage: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: NymSpacing.sm) {
                if let systemImage {
                    GenericImage(systemImageName: systemImage)
                        .foregroundStyle(Color.Nym.textSecondary)
                        .frame(width: 20, height: 20)
                }
                VStack(alignment: .leading, spacing: NymSpacing.xxs) {
                    Text(verbatim: label)
                        .nymTextStyle(.titleSmall)
                        .foregroundStyle(Color.Nym.textPrimary)
                    if let attributedSubtitle {
                        Text(attributedSubtitle)
                            .nymTextStyle(.bodySmall)
                    }
                }
                Spacer()
                GenericImage(systemImageName: "chevron.right")
                    .foregroundStyle(Color.Nym.gray1)
                    .frame(width: 14, height: 14)
            }
            .padding(.vertical, Constants.rowVerticalPadding)
            .padding(.horizontal, Constants.rowHorizontalPadding)
        }
        .buttonStyle(.plain)
    }

    func accountRowAttributedSubtitle(for planStatus: PlanStatus) -> AttributedString? {
        switch planStatus {
        case .loading:
            var result = AttributedString("requestingZkNyms".localizedString)
            result.foregroundColor = Color.Nym.textSecondary
            return result
        case .pendingPayment:
            var result = AttributedString("confirmingPayment".localizedString)
            result.foregroundColor = Color.Nym.warning
            return result
        case .noActivePlan:
            var result = AttributedString("noActivePlan".localizedString)
            result.foregroundColor = Color.Nym.error
            return result
        case .active(let info):
            let isExpiring = info.urgency == .warning || info.urgency == .critical
            var result = AttributedString(planValidUntilText(date: info.validUntil, isExpiring: isExpiring))
            result.foregroundColor = info.urgency.color
            if info.renewsAutomatically && info.urgency == .healthy {
                var autoRenews = AttributedString("\n* \("autoRenews".localizedString)")
                autoRenews.foregroundColor = Color.Nym.gray1
                result += autoRenews
            }
            return result
        }
    }

    @ViewBuilder
    func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .background(Color.Nym.backgroundCard)
        .clipShape(RoundedRectangle(cornerRadius: Constants.cardCornerRadius))
    }

    enum Constants {
        static let cardCornerRadius: CGFloat = 12
        static let rowVerticalPadding: CGFloat = NymSpacing.component
        static let rowHorizontalPadding: CGFloat = NymSpacing.component
    }
}

// MARK: - Toggle row padding helper

private extension View {
    func rowPadding() -> some View {
        self
            .padding(.vertical, SettingsListFeatureView.Constants.rowVerticalPadding)
            .padding(.horizontal, SettingsListFeatureView.Constants.rowHorizontalPadding)
    }
}

// MARK: - PlanUrgency colour helper

private extension PlanUrgency {
    var color: Color {
        switch self {
        case .healthy:  Color.Nym.primary
        case .warning:  Color.Nym.warning
        case .critical: Color.Nym.orange
        }
    }
}
