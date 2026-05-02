import Components
import ComposableArchitecture
import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

public struct AccountAndDevicesFeatureView: View {
    @Bindable var store: StoreOf<AccountAndDevicesFeature>

    public init(store: StoreOf<AccountAndDevicesFeature>) {
        self.store = store
    }

    public var body: some View {
        ScrollView {
            VStack(spacing: NymSpacing.default) {
                accountStatusCard
                manageSubscriptionCard
                socialLoginRow
                if let id = store.accountIdentifier {
                    identifierCard(
                        label: "settings.accountID".localizedString,
                        value: id,
                        systemImage: "number",
                        captionKey: "settings.account.accountId"
                    )
                }
                if let id = store.deviceIdentifier {
                    identifierCard(
                        label: "settings.deviceId".localizedString,
                        value: id,
                        systemImage: deviceSystemImage,
                        captionKey: "settings.account.deviceId"
                    )
                }
                logoutButton
            }
            .padding(.horizontal, NymSpacing.component)
            .padding(.vertical, NymSpacing.section)
        }
        .scrollIndicators(.never)
        .background(Color.Nym.background.ignoresSafeArea())
        .navigationTitle("settings.account".localizedString)
        .nymAlert(store: $store.scope(state: \.$alert, action: \.alert)) {
            store.send(.logoutConfirmed)
        }
        .nymSnackbar(store: $store.scope(state: \.$snackbar, action: \.snackbar))
        .task { await store.send(.onTask).finish() }
    }
}

// MARK: - Preview

#Preview("Active — healthy (Dark)") {
    NavigationStack {
        AccountAndDevicesFeatureView(
            store: Store(
                initialState: {
                    var state = AccountAndDevicesFeature.State()
                    state.accountStatus = .active(ActiveAccount(
                        validUntil: Calendar.current.date(byAdding: .day, value: 120, to: Date())!,
                        urgency: .healthy,
                        trafficUsedGb: 45,
                        trafficLimitGb: 500,
                        trafficResetDate: Calendar.current.date(byAdding: .month, value: 1, to: Date()),
                        renewsAutomatically: true
                    ))
                    state.isLinked = false
                    state.accountIdentifier = "nymxyzabc123456"
                    state.deviceIdentifier = "device-def789xyz"
                    return state
                }()
            ) { AccountAndDevicesFeature() }
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Active — expiring soon (Dark)") {
    NavigationStack {
        AccountAndDevicesFeatureView(
            store: Store(
                initialState: {
                    var state = AccountAndDevicesFeature.State()
                    state.accountStatus = .active(ActiveAccount(
                        validUntil: Calendar.current.date(byAdding: .day, value: 3, to: Date())!,
                        urgency: .critical,
                        trafficUsedGb: 410,
                        trafficLimitGb: 500,
                        trafficResetDate: Calendar.current.date(byAdding: .day, value: 3, to: Date()),
                        renewsAutomatically: false
                    ))
                    state.isLinked = true
                    state.accountIdentifier = "nymxyzabc123456"
                    state.deviceIdentifier = "device-def789xyz"
                    return state
                }()
            ) { AccountAndDevicesFeature() }
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("No active plan (Dark)") {
    NavigationStack {
        AccountAndDevicesFeatureView(
            store: Store(
                initialState: {
                    var state = AccountAndDevicesFeature.State()
                    state.accountStatus = .noActivePlan
                    state.isLinked = true
                    state.accountIdentifier = "nymxyzabc123456"
                    return state
                }()
            ) { AccountAndDevicesFeature() }
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Confirming payment (Dark)") {
    NavigationStack {
        AccountAndDevicesFeatureView(
            store: Store(
                initialState: {
                    var state = AccountAndDevicesFeature.State()
                    state.accountStatus = .pendingPayment
                    state.isLinked = false
                    state.accountIdentifier = "nymxyzabc123456"
                    state.deviceIdentifier = "device-def789xyz"
                    return state
                }()
            ) { AccountAndDevicesFeature() }
        )
    }
    .preferredColorScheme(.dark)
}

// MARK: - Account status card

private extension AccountAndDevicesFeatureView {
    var accountStatusCard: some View {
        settingsCard {
            accountStatusHeader
            switch store.accountStatus {
            case .active(let account):
                NymDivider()
                    .padding(.leading, Constants.rowHorizontalPadding)
                bandwidthSection(account: account)
                if let resetDate = account.trafficResetDate {
                    NymDivider()
                        .padding(.leading, Constants.rowHorizontalPadding)
                    resetsOnRow(date: resetDate)
                }
                if account.urgency != .healthy {
                    NymDivider()
                        .padding(.leading, Constants.rowHorizontalPadding)
                    renewNowRow
                }
            case .noActivePlan:
                NymDivider()
                    .padding(.leading, Constants.rowHorizontalPadding)
                noActivePlanBody
                NymDivider()
                    .padding(.leading, Constants.rowHorizontalPadding)
                renewNowRow
            case .pendingPayment:
                NymDivider()
                    .padding(.leading, Constants.rowHorizontalPadding)
                confirmingPaymentBody
            case .loading:
                EmptyView()
            }
        }
    }

    var accountStatusHeader: some View {
        HStack(spacing: NymSpacing.sm) {
            GenericImage(systemImageName: "gauge.with.dots.needle.50percent")
                .foregroundStyle(Color.Nym.textSecondary)
                .frame(width: 20, height: 20)
            VStack(alignment: .leading, spacing: NymSpacing.xxs) {
                Text("settings.account.status".localizedString)
                    .nymTextStyle(.titleSmall)
                    .foregroundStyle(Color.Nym.textPrimary)
                if let subtitle = accountStatusHeaderSubtitle {
                    Text(verbatim: subtitle.text)
                        .nymTextStyle(.bodySmall)
                        .foregroundStyle(subtitle.color)
                }
            }
            Spacer()
        }
        .padding(.vertical, Constants.rowVerticalPadding)
        .padding(.horizontal, Constants.rowHorizontalPadding)
    }

    /// Subtitle shown only for non-active states where additional context is useful.
    var accountStatusHeaderSubtitle: (text: String, color: Color)? {
        switch store.accountStatus {
        case .active:
            return nil
        case .loading:
            return ("requestingZkNyms".localizedString, Color.Nym.textSecondary)
        case .pendingPayment:
            return nil
        case .noActivePlan:
            return nil
        }
    }

    var noActivePlanBody: some View {
        VStack(spacing: NymSpacing.sm) {
            Image(systemName: "xmark.circle.fill")
                .resizable()
                .scaledToFit()
                .frame(width: Constants.AccountStatusMain.iconSize, height: Constants.AccountStatusMain.iconSize)
                .foregroundStyle(Color.Nym.error)
                .padding(Constants.AccountStatusMain.iconPadding)
                .background(
                    Color.Nym.error.opacity(Constants.AccountStatusMain.iconBackgroundOpacity),
                    in: Circle()
                )
                .overlay(
                    Circle().strokeBorder(
                        Color.Nym.error.opacity(Constants.AccountStatusMain.iconBackgroundOpacity),
                        lineWidth: 1
                    )
                )
            Text("settings.account.noActivePlan".localizedString)
                .nymTextStyle(.bodyDefault)
                .foregroundStyle(Color.Nym.error)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Constants.rowVerticalPadding)
        .padding(.horizontal, Constants.rowHorizontalPadding)
    }

    var confirmingPaymentBody: some View {
        VStack(spacing: NymSpacing.sm) {
            Image(systemName: "ellipsis.circle")
                .resizable()
                .scaledToFit()
                .frame(width: Constants.AccountStatusMain.iconSize, height: Constants.AccountStatusMain.iconSize)
                .foregroundStyle(Color.Nym.warning)
                .padding(Constants.AccountStatusMain.iconPadding)
                .background(Color.Nym.warning.opacity(Constants.AccountStatusMain.iconBackgroundOpacity), in: Circle())
                .overlay(
                    Circle().strokeBorder(
                        Color.Nym.error.opacity(Constants.AccountStatusMain.iconBackgroundOpacity),
                        lineWidth: 1
                    )
                )
            Text("confirmingPayment".localizedString)
                .nymTextStyle(.bodyDefault)
                .foregroundStyle(Color.Nym.warning)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Constants.rowVerticalPadding)
        .padding(.horizontal, Constants.rowHorizontalPadding)
    }

    func bandwidthSection(account: ActiveAccount) -> some View {
        VStack(alignment: .leading, spacing: NymSpacing.xs) {
            HStack {
                Text("settings.account.bandwidthUsed".localizedString)
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.primary)
                Spacer()
                Text("settings.account.bandwidthLimit".localizedString)
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textSecondary)
            }
            bandwidthProgressBar(account: account)
            HStack {
                Text(verbatim: bandwidthUsedText(account: account))
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textPrimary)
                Spacer()
                Text(verbatim: bandwidthLimitText(account: account))
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textSecondary)
            }
        }
        .padding(.vertical, Constants.rowVerticalPadding)
        .padding(.horizontal, Constants.rowHorizontalPadding)
    }

    func bandwidthProgressBar(account: ActiveAccount) -> some View {
        GeometryReader { geometry in
            let used = account.trafficUsedGb ?? 0
            let limit = account.trafficLimitGb ?? 0
            let fraction = limit > 0 ? CGFloat(used) / CGFloat(limit) : 0
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: Constants.Bandwidth.barCornerRadius)
                    .fill(Color.white.opacity(0.1))
                    .frame(height: Constants.Bandwidth.barHeight)
                RoundedRectangle(cornerRadius: Constants.Bandwidth.barCornerRadius)
                    .fill(Color.Nym.primary)
                    .frame(width: geometry.size.width * fraction, height: Constants.Bandwidth.barHeight)
            }
        }
        .frame(height: Constants.Bandwidth.barHeight)
    }

    func bandwidthUsedText(account: ActiveAccount) -> String {
        formatGB(account.trafficUsedGb ?? 0)
    }

    func bandwidthLimitText(account: ActiveAccount) -> String {
        formatGB(account.trafficLimitGb ?? 0)
    }

    func formatGB(_ gb: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return "\(formatter.string(from: NSNumber(value: gb)) ?? "\(gb)") GB"
    }

    func resetsOnRow(date: Date) -> some View {
        HStack(spacing: NymSpacing.sm) {
            GenericImage(systemImageName: "calendar")
                .foregroundStyle(Color.Nym.textSecondary)
                .frame(width: 16, height: 16)
            Text("settings.account.resetsOn".localizedString)
                .nymTextStyle(.bodySmall)
                .foregroundStyle(Color.Nym.textSecondary)
            Spacer()
            Text(verbatim: date.formatted(date: .abbreviated, time: .omitted))
                .nymTextStyle(.bodySmall)
                .foregroundStyle(Color.Nym.textPrimary)
        }
        .padding(.horizontal, Constants.rowHorizontalPadding)
        .frame(height: Constants.renewNowRowHeight)
    }

    var renewNowRow: some View {
        Button {
            store.send(.renewNowTapped)
        } label: {
            HStack(spacing: NymSpacing.sm) {
                GenericImage(systemImageName: "bolt.fill")
                    .foregroundStyle(Color.Nym.orange)
                    .frame(width: 16, height: 16)
                Text("settings.account.renewNow".localizedString)
                    .nymTextStyle(.bodyDefault)
                    .foregroundStyle(Color.Nym.orange)
                Spacer()
                GenericImage(systemImageName: "arrow.up.right")
                    .foregroundStyle(Color.Nym.orange)
                    .frame(width: 16, height: 16)
            }
            .padding(.horizontal, Constants.rowHorizontalPadding)
            .frame(height: Constants.renewNowRowHeight)
            .background(Color.Nym.orange.opacity(0.12))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Manage subscription card

private extension AccountAndDevicesFeatureView {
    var manageSubscriptionCard: some View {
        settingsCard {
            Button {
                store.send(.manageAccountTapped)
            } label: {
                HStack(spacing: NymSpacing.sm) {
                    GenericImage(systemImageName: "arrow.2.squarepath")
                        .foregroundStyle(Color.Nym.textSecondary)
                        .frame(width: 20, height: 20)
                    VStack(alignment: .leading, spacing: NymSpacing.xxs) {
                        Text("settings.account.manageSubscription".localizedString)
                            .nymTextStyle(.titleSmall)
                            .foregroundStyle(Color.Nym.textPrimary)
                        if let subtitle = manageSubscriptionSubtitle {
                            Text(subtitle)
                                .nymTextStyle(.bodySmall)
                        }
                    }
                    Spacer()
                    GenericImage(systemImageName: "arrow.up.right")
                        .foregroundStyle(Color.Nym.gray1)
                        .frame(width: 14, height: 14)
                }
                .padding(.vertical, Constants.rowVerticalPadding)
                .padding(.horizontal, Constants.rowHorizontalPadding)
            }
            .buttonStyle(.plain)
        }
    }

    var manageSubscriptionSubtitle: AttributedString? {
        switch store.accountStatus {
        case .loading:
            return nil
        case .pendingPayment:
            var result = AttributedString("confirmingPayment".localizedString)
            result.foregroundColor = Color.Nym.warning
            return result
        case .noActivePlan:
            var result = AttributedString("noActivePlan".localizedString)
            result.foregroundColor = Color.Nym.error
            return result
        case .active(let account):
            let isExpiring = account.urgency == .warning || account.urgency == .critical
            var result = AttributedString(planValidUntilText(date: account.validUntil, isExpiring: isExpiring))
            result.foregroundColor = account.urgency.color
            return result
        }
    }
}

// MARK: - Social login row

private extension AccountAndDevicesFeatureView {
    @ViewBuilder
    var socialLoginRow: some View {
        HStack(alignment: .top, spacing: NymSpacing.sm) {
            Image(systemName: "circle.fill")
                .resizable()
                .scaledToFit()
                .frame(width: 10, height: 10)
                .foregroundStyle(Color.Nym.warning)
                .padding(.top, 3)
            if store.isLinked {
                Text("settings.account.backupLoginLinked".localizedString)
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textSecondary)
            } else {
                HStack(spacing: 0) {
                    Button {
                        store.send(.linkAccountTapped)
                    } label: {
                        Text("settings.account.addSocialLogin".localizedString)
                            .nymTextStyle(.bodySmall)
                            .foregroundStyle(Color.Nym.textPrimary)
                            .underline()
                    }
                    .buttonStyle(.plain)
                    Text("settings.account.addSocialLoginSuffix".localizedString)
                        .nymTextStyle(.bodySmall)
                        .foregroundStyle(Color.Nym.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Identifier cards

private extension AccountAndDevicesFeatureView {
    func identifierCard(label: String, value: String, systemImage: String, captionKey: String) -> some View {
        VStack(alignment: .leading, spacing: NymSpacing.xs) {
            settingsCard {
                VStack(spacing: 0) {
                    // Header row
                    HStack(spacing: NymSpacing.sm) {
                        GenericImage(systemImageName: systemImage)
                            .foregroundStyle(Color.Nym.textSecondary)
                            .frame(width: 20, height: 20)
                        Text(verbatim: label)
                            .nymTextStyle(.titleSmall)
                            .foregroundStyle(Color.Nym.textPrimary)
                        Spacer()
                    }
                    .padding(.vertical, Constants.rowVerticalPadding)
                    .padding(.horizontal, Constants.rowHorizontalPadding)

                    NymDivider()
                        .padding(.leading, Constants.rowHorizontalPadding)

                    // Value + copy button
                    HStack(alignment: .top, spacing: NymSpacing.sm) {
                        Text(verbatim: value)
                            .nymTextStyle(.bodySmall)
                            .foregroundStyle(Color.Nym.textSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button {
                            copyToClipboard(value)
                            store.send(.identifierCopied)
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 16, height: 16)
                                .foregroundStyle(Color.Nym.textSecondary)
                                .frame(width: 32, height: 32)
                                .background(Color.Nym.backgroundHover, in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.vertical, Constants.rowVerticalPadding)
                    .padding(.horizontal, Constants.rowHorizontalPadding)
                }
            }

            // Caption outside the card
            Text(captionKey.localizedString)
                .nymTextStyle(.bodySmall)
                .foregroundStyle(Color.Nym.textSecondary)
        }
    }

    func copyToClipboard(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #elseif canImport(AppKit)
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        #endif
    }
}

// MARK: - Logout button

private extension AccountAndDevicesFeatureView {
    var logoutButton: some View {
        Button {
            store.send(.logoutButtonTapped)
        } label: {
            Text("settings.list.logOut".localizedString)
                .nymTextStyle(.titleSmall)
                .foregroundStyle(Color.Nym.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: Constants.logoutButtonHeight)
                .overlay(
                    RoundedRectangle(cornerRadius: Constants.logoutButtonCornerRadius)
                        .strokeBorder(Color.Nym.error.opacity(0.6), lineWidth: 1.5)
                )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shared helpers

private extension AccountAndDevicesFeatureView {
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
        static let renewNowRowHeight: CGFloat = 48
        static let logoutButtonHeight: CGFloat = 53
        static let logoutButtonCornerRadius: CGFloat = 14

        enum Bandwidth {
            static let barHeight: CGFloat = 8
            static let barCornerRadius: CGFloat = 4
        }

        enum AccountStatusMain {
            static let iconSize: CGFloat = 24
            static let iconPadding: CGFloat = 16
            static let iconBackgroundOpacity: Double = 0.12
        }
    }

    var deviceSystemImage: String {
        #if os(macOS)
        "desktopcomputer"
        #else
        "iphone"
        #endif
    }
}

// MARK: - PlanUrgency colour helper

extension PlanUrgency {
    var color: Color {
        switch self {
        case .healthy:  Color.Nym.primary
        case .warning:  Color.Nym.warning
        case .critical: Color.Nym.orange
        }
    }
}

