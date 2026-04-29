import Components
import ComposableArchitecture
import SwiftUI

public struct OneClickFeatureView: View {
    let store: StoreOf<OneClickFeature>

    @Environment(\.colorScheme)
    private var colorScheme

    @State private var staticBaseHeight: CGFloat = 0
    @State private var nerdSectionHeight: CGFloat = 0
    @State private var powerUserHeight: CGFloat = 0
    @State private var animatedDisplayMode: OneClickFeature.DisplayMode = .oneClick

    public init(store: StoreOf<OneClickFeature>) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Power-user section — always rendered; clipped above the card in oneClick mode
            VStack(spacing: NymSpacing.md) {
                speedModeToggle
                NymDivider()
            }
            .padding(.horizontal, NymSpacing.default)
            .padding(.top, NymSpacing.component)
            .padding(.bottom, NymSpacing.md)
            .background(
                GeometryReader { geo in
                    Color.clear
                        .onAppear { powerUserHeight = geo.size.height }
                        .onChange(of: geo.size.height) { _, newHeight in powerUserHeight = newHeight }
                }
            )
            .accessibilityHidden(store.displayMode == .oneClick)

            // Base section — always visible; its height drives the clip boundary
            VStack(spacing: NymSpacing.md) {
                VStack(alignment: .leading, spacing: 0) {
                    // "Nym exit node" label — clips in when entering nerd mode
                    Text("oneClick.exitNode.label".localizedString)
                        .nymTextStyle(.bodySmall)
                        .foregroundStyle(Color.Nym.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: animatedDisplayMode == .nerd ? Constants.ExitLabel.visibleHeight : 0)
                        .padding(.bottom, animatedDisplayMode == .nerd ? NymSpacing.sm : 0)
                        .opacity(animatedDisplayMode == .nerd ? 1 : 0)
                        .clipped()
                        .accessibilityHidden(store.displayMode != .nerd)
                    compactServerInfo
                    // Nerd entry section — clips in below the exit node rows
                    nerdEntrySection
                        .fixedSize(horizontal: false, vertical: true)
                        .background(
                            GeometryReader { geo in
                                Color.clear
                                    .onAppear { nerdSectionHeight = geo.size.height }
                                    .onChange(of: geo.size.height) { _, newHeight in nerdSectionHeight = newHeight }
                            }
                        )
                        .frame(height: animatedDisplayMode == .nerd ? nerdSectionHeight : 0, alignment: .top)
                        .clipped()
                        .accessibilityHidden(store.displayMode != .nerd)
                }
                connectButton
            }
            .padding(.horizontal, NymSpacing.default)
            .padding(.top, NymSpacing.md)
            .padding(.bottom, NymSpacing.component)
            .background(
                // Measures only the static content (no exit label, no nerd section) so the
                // outer frame height stays stable during nerd-mode animations.
                VStack(spacing: NymSpacing.md) {
                    compactServerInfo
                    connectButton
                }
                .padding(.horizontal, NymSpacing.default)
                .padding(.top, NymSpacing.md)
                .padding(.bottom, NymSpacing.component)
                .hidden()
                .accessibilityHidden(true)
                .background(
                    GeometryReader { geo in
                        Color.clear
                            .onAppear { staticBaseHeight = geo.size.height }
                            .onChange(of: geo.size.height) { _, newHeight in staticBaseHeight = newHeight }
                    }
                )
            )
        }
        .frame(
            height: staticBaseHeight > 0 && powerUserHeight > 0
                ? (animatedDisplayMode == .oneClick
                    ? staticBaseHeight
                    : staticBaseHeight + powerUserHeight
                        + (animatedDisplayMode == .nerd
                            ? Constants.ExitLabel.visibleHeight + nerdSectionHeight
                            : 0))
                : nil,
            alignment: .bottom
        )
        .clipped()
        .onAppear { animatedDisplayMode = store.displayMode }
        .onChange(of: store.displayMode) { _, newMode in
            withAnimation(Constants.Animation.spring) {
                animatedDisplayMode = newMode
            }
        }
        .task { await store.send(.task).finish() }
        #if os(iOS)
        .simultaneousGesture(
            DragGesture(minimumDistance: Constants.Gesture.dragThreshold)
                .onEnded { value in
                    if value.translation.height < 0 {
                        store.send(.upCaretTapped)
                    } else {
                        store.send(.downCaretTapped)
                    }
                }
        )
        #endif
    }
}

// MARK: - View helpers

private extension OneClickFeatureView {
    @ViewBuilder var compactServerInfo: some View {
        switch store.selectionPhase {
        case .selecting:
            selectingRowCompact
        case let .selected(info):
            selectedRowCompact(info: info)
        }
    }

    var selectingRowCompact: some View {
        VStack(alignment: .leading, spacing: NymSpacing.xxs) {
            HStack(alignment: .center, spacing: NymSpacing.md) {
                scoreBarsView(score: .offline)
                Text("oneClick.server.bestForLocation".localizedString)
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textPrimary)
                Spacer()
                upCaretView
            }
            HStack(alignment: .center, spacing: NymSpacing.md) {
                scoreBarsView(score: .offline)
                    .hidden()
                    .accessibilityHidden(true)
                HStack(spacing: NymSpacing.xs) {
                    Image(systemName: "globe")
                        .font(.system(size: Constants.GlobeIcon.fontSize))
                        .foregroundStyle(Color.Nym.textSecondary)
                        .accessibilityHidden(true)
                    Text("oneClick.server.searching".localizedString)
                        .nymTextStyle(.bodySmall)
                        .foregroundStyle(Color.Nym.textSecondary)
                }
                Spacer()
                downCaretView
                    .opacity(animatedDisplayMode != .oneClick ? 1 : 0)
                    .accessibilityHidden(store.displayMode == .oneClick)
            }
        }
    }

    func selectedRowCompact(info: OneClickFeature.ServerInfo) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: NymSpacing.md) {
                scoreBarsView(score: info.score)
                GenericImage(imageName: info.location.countryCode.lowercased())
                    .frame(width: Constants.FlagImage.size, height: Constants.FlagImage.size)
                    .clipShape(Circle())
                    .accessibilityLabel(Text(info.location.region))
                Text(info.ipAddress)
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textPrimary)
                Spacer()
                if info.supportsPostQuantum {
                    Image(systemName: "atom")
                        .foregroundStyle(colorScheme == .dark ? Color.Nym.primary : Color.Nym.textPrimary)
                        .frame(width: 16, height: 16)
                        .accessibilityLabel(
                            Text(verbatim: "oneClick.server.postQuantum.accessibilityLabel".localizedString)
                        )
                }
                upCaretView
            }
            HStack(alignment: .center, spacing: NymSpacing.md) {
                scoreBarsView(score: info.score)
                    .hidden()
                    .accessibilityHidden(true)
                Color.clear
                    .frame(width: Constants.FlagImage.size, height: Constants.FlagImage.size)
                Text("\(info.location.city), \(info.location.region)")
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textSecondary)
                Spacer()
                downCaretView
                    .opacity(animatedDisplayMode != .oneClick ? 1 : 0)
                    .accessibilityHidden(store.displayMode == .oneClick)
            }
        }
    }

    func scoreBarsView(score: OneClickFeature.ServerScore) -> some View {
        Image(systemName: "cellularbars", variableValue: score.variableValue)
            .symbolRenderingMode(.palette)
            .foregroundStyle(score.activeColor, Color.Nym.icon.opacity(0.35))
            .font(.system(size: Constants.ScoreBars.iconSize))
            .frame(width: Constants.ScoreBars.frameSize, height: Constants.ScoreBars.frameSize)
            .accessibilityHidden(true)
    }

    var upCaretView: some View {
        ImageButton(
            systemImageName: "chevron.up",
            imageSize: Constants.CaretButton.imageSize,
            renderSize: Constants.CaretButton.renderSize,
            layoutSize: Constants.CaretButton.layoutSize,
            accessibilityLabel: "oneClick.upCaret.accessibilityLabel".localizedString,
            accessibilityHint: "oneClick.upCaret.accessibilityHint".localizedString
        ) {
            store.send(.upCaretTapped)
        }
        .foregroundStyle(Color.Nym.gray1)
        .opacity(animatedDisplayMode != .nerd ? 1 : 0)
    }

    var downCaretView: some View {
        ImageButton(
            systemImageName: "chevron.down",
            imageSize: Constants.CaretButton.imageSize,
            renderSize: Constants.CaretButton.renderSize,
            layoutSize: Constants.CaretButton.layoutSize,
            accessibilityLabel: "oneClick.downCaret.accessibilityLabel".localizedString,
            accessibilityHint: "oneClick.downCaret.accessibilityHint".localizedString
        ) {
            store.send(.downCaretTapped)
        }
        .foregroundStyle(Color.Nym.gray1)
    }

    @ViewBuilder var nerdEntrySection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("oneClick.entryNode.label".localizedString)
                .nymTextStyle(.bodySmall)
                .foregroundStyle(Color.Nym.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, animatedDisplayMode == .nerd ? NymSpacing.sm : 0)
                .padding(.top, NymSpacing.md)
            switch store.entrySelectionPhase {
            case .selecting:
                selectingEntryRowCompact
            case let .selected(info):
                selectedEntryRowCompact(info: info)
            }
        }
    }

    var selectingEntryRowCompact: some View {
        VStack(alignment: .leading, spacing: NymSpacing.xxs) {
            HStack(alignment: .center, spacing: NymSpacing.md) {
                scoreBarsView(score: .offline)
                Text("oneClick.server.bestForLocation".localizedString)
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textPrimary)
                Spacer()
            }
            HStack(alignment: .center, spacing: NymSpacing.md) {
                scoreBarsView(score: .offline)
                    .hidden()
                    .accessibilityHidden(true)
                HStack(spacing: NymSpacing.xs) {
                    Image(systemName: "globe")
                        .font(.system(size: Constants.GlobeIcon.fontSize))
                        .foregroundStyle(Color.Nym.textSecondary)
                        .accessibilityHidden(true)
                    Text("oneClick.server.searching".localizedString)
                        .nymTextStyle(.bodySmall)
                        .foregroundStyle(Color.Nym.textSecondary)
                }
                Spacer()
            }
        }
    }

    func selectedEntryRowCompact(info: OneClickFeature.ServerInfo) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: NymSpacing.md) {
                scoreBarsView(score: info.score)
                GenericImage(imageName: info.location.countryCode.lowercased())
                    .frame(width: Constants.FlagImage.size, height: Constants.FlagImage.size)
                    .clipShape(Circle())
                    .accessibilityLabel(Text(info.location.region))
                Text(info.ipAddress)
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textPrimary)
                Spacer()
            }
            HStack(alignment: .center, spacing: NymSpacing.md) {
                scoreBarsView(score: info.score)
                    .hidden()
                    .accessibilityHidden(true)
                Color.clear
                    .frame(width: Constants.FlagImage.size, height: Constants.FlagImage.size)
                Text("\(info.location.city), \(info.location.region)")
                    .nymTextStyle(.bodySmall)
                    .foregroundStyle(Color.Nym.textSecondary)
                Spacer()
            }
        }
    }

    var speedModeToggle: some View {
        SpeedModeToggle(speedMode: store.speedMode) { newMode in
            store.send(.speedModeChanged(newMode))
        }
    }

    var connectButton: some View {
        NymButton(
            connectButtonLabel,
            style: connectButtonStyle,
            cornerRadius: Constants.ConnectButton.cornerRadius
        ) {
            store.send(.connectButtonTapped)
        }
        .disabled(store.connectState == .connecting || store.selectionPhase == .selecting)
    }

    private var connectButtonLabel: String {
        switch store.connectState {
        case .disconnected:
            "oneClick.connectButton.disconnected".localizedString
        case .connecting:
            "oneClick.connectButton.connecting".localizedString
        case .connected:
            "oneClick.connectButton.connected".localizedString
        }
    }

    private var connectButtonStyle: NymButton.Style {
        switch store.connectState {
        case .disconnected:
            .primary
        case .connecting:
            .connecting
        case .connected:
            .connected
        }
    }

    private enum Constants {
        enum Animation {
            static let spring = SwiftUI.Animation.spring(response: 0.35, dampingFraction: 0.8)
        }
        enum Gesture {
            static let dragThreshold: CGFloat = 40
        }
        enum ExitLabel {
            static let visibleHeight: CGFloat = 20
        }
        enum ScoreBars {
            static let iconSize: CGFloat = 20
            static let frameSize: CGFloat = 24
        }
        enum FlagImage {
            static let size: CGFloat = 20
        }
        enum GlobeIcon {
            static let fontSize: CGFloat = 8
        }
        enum CaretButton {
            static let imageSize: CGFloat = 20
            static let renderSize: CGFloat = 10
            static let layoutSize: CGFloat = 24
        }
        enum ConnectButton {
            static let cornerRadius: CGFloat = 100
        }
    }
}

// MARK: - ServerScore rendering

private extension OneClickFeature.ServerScore {
    var variableValue: Double {
        switch self {
        case .offline:
            0.0
        case .low:
            0.25
        case .medium:
            0.75
        case .high:
            1.0
        }
    }

    var activeColor: Color {
        switch self {
        case .high:
            .green
        case .medium:
            .yellow
        case .low:
            .red
        case .offline:
            Color.Nym.icon
        }
    }
}

// MARK: - SpeedModeToggle

/// A horizontal pill-style toggle that switches between Fast and Anonymous speed modes.
/// Labels on each side update their colour and weight to reflect the active mode.
private struct SpeedModeToggle: View {
    let speedMode: OneClickFeature.SpeedMode
    let onToggle: (OneClickFeature.SpeedMode) -> Void

    @Environment(\.colorScheme)
    private var colorScheme
    @State private var isPillHovered = false

    var body: some View {
        HStack(spacing: NymSpacing.lg) {
            Button { onToggle(.fast) } label: {
                Text("oneClick.speedMode.fast".localizedString)
                    .nymTextStyle(speedMode == .fast ? .bodyDefaultBold : .bodyDefault)
                    .foregroundStyle(speedMode == .fast ? Color.Nym.primary : Color.Nym.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .buttonStyle(.plain)
            .animation(.easeInOut(duration: Constants.speedModeToggleDuration), value: speedMode)

            Button { onToggle(speedMode == .fast ? .anonymous : .fast) } label: {
                ZStack {
                    Capsule()
                        .fill(Color.Nym.background)
                    ZStack {
                        Circle()
                            .fill(thumbFill)
                            .overlay(
                                colorScheme == .light
                                    ? Circle().stroke(Color.Nym.divider, lineWidth: 1)
                                    : nil
                            )
                        thumbIcon
                            .accessibilityHidden(true)
                    }
                    .shadow(
                        color: speedMode == .fast ? Color.Nym.primary.opacity(1.0) : Color.clear,
                        radius: Constants.thumbShadowRadius,
                        x: 0,
                        y: 0
                    )
                    .clipShape(Circle())
                    .frame(width: Constants.thumbSize, height: Constants.thumbSize)
                    .offset(x: speedMode == .fast ? -Constants.thumbOffset : Constants.thumbOffset)
                    .animation(.easeInOut(duration: Constants.speedModeToggleDuration), value: speedMode)
                    if isPillHovered {
                        Capsule()
                            .fill(Color.Nym.white8)
                    }
                }
                .frame(width: Constants.pillWidth, height: Constants.pillHeight)
            }
            .buttonStyle(.plain)
            .onHover { isPillHovered = $0 }
            .accessibilityLabel("oneClick.speedMode.accessibilityLabel".localizedString)
            .accessibilityValue(speedMode == .fast
                ? "oneClick.speedMode.fast".localizedString
                : "oneClick.speedMode.anonymous".localizedString)
            .accessibilityHint("oneClick.speedMode.accessibilityHint".localizedString)

            Button { onToggle(.anonymous) } label: {
                Text("oneClick.speedMode.anonymous".localizedString)
                    .nymTextStyle(speedMode == .anonymous ? .bodyDefaultBold : .bodyDefault)
                    .foregroundStyle(speedMode == .anonymous ? Color.Nym.primary : Color.Nym.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .animation(.easeInOut(duration: Constants.speedModeToggleDuration), value: speedMode)
        }
    }

    @ViewBuilder private var thumbIcon: some View {
        if speedMode == .fast {
            Image(systemName: "bolt.fill")
                .font(.system(size: Constants.thumbIconSize, weight: .semibold))
                .foregroundStyle(Color.Nym.primary)
        } else {
            Image(systemName: "eye.slash.fill")
                .font(.system(size: Constants.thumbIconSize, weight: .semibold))
                .foregroundStyle(Color.Nym.primary)
        }
    }

    private var thumbFill: Color {
        switch (speedMode, colorScheme) {
        case (.fast, .dark):
            Color.Nym.background
        case (.anonymous, .dark):
            Color.Nym.gray12
        default:
            Color.Nym.white
        }
    }

    private enum Constants {
        static let thumbSize: CGFloat = 28
        static let thumbOffset: CGFloat = 20
        static let thumbShadowRadius: CGFloat = 8
        static let thumbIconSize: CGFloat = 14
        static let pillWidth: CGFloat = 80
        static let pillHeight: CGFloat = 44
        static let speedModeToggleDuration: Double = 0.2
    }
}

// MARK: - Preview

#Preview("Selecting - OneClick") {
    OneClickFeatureView(
        store: Store(initialState: OneClickFeature.State()) {
            OneClickFeature()
        }
    )
    .padding()
    .background(Color.Nym.backgroundCard)
}

#Preview("Selected - OneClick") {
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
    .padding()
    .background(Color.Nym.backgroundCard)
}

#Preview("Connected - OneClick") {
    OneClickFeatureView(
        store: Store(initialState: OneClickFeature.State(
            connectState: .connected,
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
    .padding()
    .background(Color.Nym.backgroundCard)
}

#Preview("Connecting - OneClick") {
    OneClickFeatureView(
        store: Store(initialState: OneClickFeature.State(
            connectState: .connecting,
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
    .padding()
    .background(Color.Nym.backgroundCard)
}

#Preview("Nerd Mode") {
    OneClickFeatureView(
        store: Store(initialState: OneClickFeature.State(
            displayMode: .nerd,
            entrySelectionPhase: .selected(OneClickFeature.ServerInfo(
                location: OneClickFeature.ServerLocation(
                    countryCode: "PL",
                    region: "Poland",
                    city: "Warsaw"
                ),
                ipAddress: "185.129.61.3",
                score: .medium,
                supportsPostQuantum: false
            )),
            selectionPhase: .selected(OneClickFeature.ServerInfo(
                location: OneClickFeature.ServerLocation(
                    countryCode: "HU",
                    region: "Hungary",
                    city: "Budapest"
                ),
                ipAddress: "185.220.101.47",
                score: .high,
                supportsPostQuantum: true
            ))
        )) {
            OneClickFeature()
        }
    )
    .padding()
    .background(Color.Nym.backgroundCard)
}

#Preview("PowerUser Mode") {
    OneClickFeatureView(
        store: Store(initialState: OneClickFeature.State(
            displayMode: .powerUser,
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
    .padding()
    .background(Color.Nym.backgroundCard)
}
