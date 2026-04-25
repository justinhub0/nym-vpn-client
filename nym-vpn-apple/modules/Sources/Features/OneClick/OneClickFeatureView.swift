import Components
import ComposableArchitecture
import SwiftUI

public struct OneClickFeatureView: View {
    let store: StoreOf<OneClickFeature>

    public init(store: StoreOf<OneClickFeature>) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: NymSpacing.m) {
            serverInfo
            connectButton
        }
        .padding(NymSpacing.default)
        .task { await store.send(.task).finish() }
    }
}

// MARK: - View helpers

private extension OneClickFeatureView {
    @ViewBuilder
    var serverInfo: some View {
        switch store.selectionPhase {
        case .selecting:
            selectingRow
        case let .selected(info):
            selectedRow(info: info)
        }
    }

    var selectingRow: some View {
        HStack(alignment: .center, spacing: NymSpacing.l) {
            scoreBarsView(score: .offline)
            VStack(alignment: .leading, spacing: NymSpacing.xxs) {
                Text("Best server for my location")
                    .nymTextStyle(.bodyLarge)
                    .foregroundStyle(Color.Nym.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: NymSpacing.s) {
                    Image(systemName: "globe")
                        .font(.system(size: 10))
                        .foregroundStyle(Color.Nym.textSecondary)
                        .accessibilityHidden(true)
                    Text("Searching best location")
                        .nymTextStyle(.bodySmall)
                        .foregroundStyle(Color.Nym.textSecondary)
                }
            }
            caretButton
        }
    }

    func selectedRow(info: OneClickFeature.ServerInfo) -> some View {
        VStack(alignment: .leading, spacing: NymSpacing.xxs) {
            HStack(spacing: NymSpacing.l) {
                scoreBarsView(score: info.score)
                GenericImage(imageName: info.location.countryCode.lowercased())
                    .frame(width: 24, height: 24)
                    .clipShape(Circle())
                    .accessibilityLabel(Text(info.location.region))
                Text(info.ipAddress)
                    .nymTextStyle(.bodyLarge)
                    .foregroundStyle(Color.Nym.textPrimary)
                Spacer()
                if info.supportsPostQuantum {
                    Image(systemName: "atom")
                        .foregroundStyle(Color.Nym.primary)
                        .frame(width: 20, height: 20)
                        .accessibilityLabel(Text("Post-quantum"))
                }
                caretButton
            }
            Text("\(info.location.city), \(info.location.region)")
                .nymTextStyle(.bodySmall)
                .foregroundStyle(Color.Nym.textSecondary)
                .padding(.leading, Constants.serverInfoIndent)
        }
    }

    func scoreBarsView(score: OneClickFeature.ServerScore) -> some View {
        Image(systemName: "cellularbars", variableValue: score.variableValue)
            .symbolRenderingMode(.palette)
            .foregroundStyle(score.activeColor, Color.Nym.icon.opacity(0.35))
            .font(.system(size: 20))
            .frame(width: 24, height: 24)
            .accessibilityHidden(true)
    }

    var caretButton: some View {
        ImageButton(
            systemImageName: "chevron.up",
            imageSize: 16,
            accessibilityLabel: "Expand",
            accessibilityHint: "Reveals additional server options"
        ) {
            store.send(.caretButtonTapped)
        }
    }

    var connectButton: some View {
        NymButton(
            store.isConnected ? "Disconnect" : "Tap to connect",
            style: .primary,
            cornerRadius: 100
        ) {
            store.send(.connectButtonTapped)
        }
        .disabled(store.selectionPhase == .selecting)
    }

    enum Constants {
        static let serverInfoIndent: CGFloat = 24 + NymSpacing.l
    }
}

// MARK: - ServerScore rendering

private extension OneClickFeature.ServerScore {
    var variableValue: Double {
        switch self {
        case .offline: 0.0
        case .low:     0.25
        case .medium:  0.75
        case .high:    1.0
        }
    }

    var activeColor: Color {
        switch self {
        case .high:    .green
        case .medium:  .yellow
        case .low:     .red
        case .offline: Color.Nym.icon
        }
    }
}

// MARK: - Preview

#Preview("Selecting") {
    OneClickFeatureView(
        store: Store(initialState: OneClickFeature.State()) {
            OneClickFeature()
        }
    )
    .background(Color.Nym.backgroundCard)
}

#Preview("Selected") {
    OneClickFeatureView(
        store: Store(initialState: OneClickFeature.State(
            selectionPhase: .selected(OneClickFeature.ServerInfo(
                location: OneClickFeature.ServerLocation(
                    countryCode: "FR",
                    region: "France",
                    city: "Paris"
                ),
                ipAddress: "169.128.6.93",
                score: .high,
                supportsPostQuantum: true
            ))
        )) {
            OneClickFeature()
        }
    )
    .background(Color.Nym.backgroundCard)
}

#Preview("Connected") {
    OneClickFeatureView(
        store: Store(initialState: OneClickFeature.State(
            isConnected: true,
            selectionPhase: .selected(OneClickFeature.ServerInfo(
                location: OneClickFeature.ServerLocation(
                    countryCode: "FR",
                    region: "France",
                    city: "Paris"
                ),
                ipAddress: "169.128.6.93",
                score: .high,
                supportsPostQuantum: true
            ))
        )) {
            OneClickFeature()
        }
    )
    .background(Color.Nym.backgroundCard)
}
