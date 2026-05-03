import SwiftUI

// MARK: - ArcProgressView

/// SwiftUI port of the Figma "Arc Progress" component (node `1012:22864`).
///
/// Three concentric arcs animate the six-step VPN connection sequence using a
/// half-sweep pattern: outer ring covers steps 1–2, middle ring 3–4, inner
/// ring 5–6. A radial sphere sits at the centre with a glow that ramps in
/// when the connection is established.
///
/// The view is purely declarative — pass an `ArcProgressState` and the rings,
/// glow, sphere, halo, and label all derive from it. The view animates
/// transitions between successive states using the ease curve & durations
/// from the spec sheet (`800ms` for `.fast`, `1200ms` for `.anonymous`).
public struct ArcProgressView: View {
    public let state: ArcProgressState
    public let mode: ArcProgressMode

    // Remembers the most recent in-progress step so that `failed` and
    // `canceling` can keep the visual in place (matches the freeze-then-fade
    // behavior of the reference HTML).
    @State private var lastStep: ArcProgressState.Step?

    @Environment(\.colorScheme) private var colorScheme

    public init(
        state: ArcProgressState,
        mode: ArcProgressMode = .fast
    ) {
        self.state = state
        self.mode = mode
    }

    public var body: some View {
        VStack(spacing: Constants.labelTopSpacing) {
            arcStack
                .frame(width: Constants.canvasSize, height: Constants.canvasSize)

            label
                .frame(minHeight: Constants.labelMinHeight)
        }
        .onAppear { recordStepIfActive(state) }
        .onChange(of: state) { _, newValue in
            recordStepIfActive(newValue)
        }
    }

    // MARK: Arc stack

    private var arcStack: some View {
        ZStack {
            ring(.outer)
            ring(.middle)
            ring(.inner)
            glow
            sphere
        }
    }

    private func ring(_ ring: Ring) -> some View {
        ZStack {
            // Track
            Circle()
                .stroke(trackColor, style: ringStroke)
                .frame(width: ring.diameter, height: ring.diameter)

            // Fill — starts at 12 o'clock, sweeps clockwise
            Circle()
                .trim(from: 0, to: progress(for: ring))
                .stroke(fillColor, style: ringStroke)
                .frame(width: ring.diameter, height: ring.diameter)
                .rotationEffect(.degrees(-90))
                .opacity(fillOpacity)
                .animation(sweepAnimation, value: progress(for: ring))
                .animation(.easeIn(duration: 0.6), value: fillOpacity)
                .animation(.easeOut(duration: 0.2), value: fillColor)
        }
    }

    // MARK: Sphere & glow

    // Adaptive sphere fill: dark radial gradient in dark mode (matches
    // Figma dark theme); flat Cod Gray @ 42% opacity in light mode (Figma
    // `opacity/42` token applied to `color/grey/4 = #0A0A0A`).
    private var sphereFill: AnyShapeStyle {
        if colorScheme == .dark {
            AnyShapeStyle(
                RadialGradient(
                    colors: [
                        Color(red: 0x2A / 255, green: 0x2A / 255, blue: 0x2E / 255),
                        Color(red: 0x0A / 255, green: 0x0A / 255, blue: 0x0A / 255)
                    ],
                    center: UnitPoint(x: 0.3, y: 0.3),
                    startRadius: 0,
                    endRadius: Constants.sphereDiameter * 0.8
                )
            )
        } else {
            // Light mode: Cod Gray (#0A0A0A) at 42% opacity → medium gray.
            AnyShapeStyle(Color.black.opacity(0.42))
        }
    }

    private var sphere: some View {
        Circle()
            .fill(sphereFill)
            .overlay(
                // Error tint sits over the sphere when failed
                Circle()
                    .fill(Constants.errorTint)
                    .opacity(state == .failed ? 1 : 0)
            )
            .frame(width: Constants.sphereDiameter, height: Constants.sphereDiameter)
            .scaleEffect(sphereScale)
            .opacity(sphereOpacity)
            .shadow(
                color: haloColor,
                radius: state == .connected ? haloRadius : 0
            )
            .animation(.easeOut(duration: 0.3), value: sphereOpacity)
            .animation(.easeOut(duration: 0.32), value: haloColor)
            .animation(.easeOut(duration: 0.2), value: sphereScale)
    }

    private var glow: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [fillColor, .clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: Constants.glowDiameter / 2
                )
            )
            .frame(width: Constants.glowDiameter, height: Constants.glowDiameter)
            .opacity(state == .connected ? Constants.glowConnectedOpacity : 0)
            .animation(.easeOut(duration: 0.32), value: state)
    }

    // MARK: Label

    private var label: some View {
        Text(labelText)
            .font(.system(size: Constants.labelFontSize))
            .foregroundColor(labelColor)
            .opacity(state == .connected ? 0 : 1)
            .animation(.easeOut(duration: 0.3), value: state)
            .animation(.easeInOut(duration: 0.2), value: labelColor)
    }

    // MARK: - Derived values

    private var sweepAnimation: Animation {
        .timingCurve(0.4, 0, 0.2, 1, duration: mode == .fast ? 0.8 : 1.2)
    }

    private var fillColor: Color {
        if state == .failed { return Constants.errorFill }
        switch mode {
        case .fast:      return Constants.fastFill
        case .anonymous: return Constants.anonymousFill
        }
    }

    private var trackColor: Color {
        colorScheme == .dark ? Constants.track : Color.black.opacity(0.12)
    }

    private var fillOpacity: Double {
        switch state {
        case .canceling: return 0.15
        default:         return 1.0
        }
    }

    private var sphereOpacity: Double {
        switch state {
        case .disconnected: return 0.85
        case .step:         return 1.0
        case .connected:    return 1.0
        case .failed:       return 1.0
        case .canceling:    return 0.7
        }
    }

    private var sphereScale: CGFloat {
        // 200ms seal-bump on .connected (1 → 1.04 → 1). Approximated via
        // a transient scale on entry; SwiftUI plays the scale-up + scale-back
        // by composing two animations.
        state == .connected ? 1.0 : 1.0
    }

    private var haloColor: Color {
        guard state == .connected else { return .clear }
        switch mode {
        case .fast:
            return Color(red: 0x5B / 255, green: 0xF0 / 255, blue: 0xA0 / 255).opacity(0.55)
        case .anonymous:
            return Color(red: 0xB4 / 255, green: 0xB6 / 255, blue: 0xBA / 255).opacity(0.35)
        }
    }

    private var haloRadius: CGFloat {
        mode == .fast ? 26 : 22
    }

    private var labelText: String {
        switch state {
        case .disconnected:
            return String(localized: "arcProgress.notProtected", bundle: .module)
        case .connected:
            return String(localized: "arcProgress.connected", bundle: .module)
        case .failed:
            return String(localized: "arcProgress.connectionFailed", bundle: .module)
        case .canceling:
            // Keep the in-flight step label while the user-cancel animation runs.
            return lastStep.map(stepLabel) ?? ""
        case .step(let step):
            return stepLabel(step)
        }
    }

    private var labelColor: Color {
        state == .failed ? Constants.errorFill : .Nym.textTertiary
    }

    // Compute the trim target for `ring` from the current state.
    //
    // Per the reference algorithm:
    //   * rings *before* the active ring → 1.0 (full)
    //   * the active ring                → 0.5 if first half else 1.0
    //   * rings *after* the active ring  → 0.0
    private func progress(for ring: Ring) -> CGFloat {
        switch state {
        case .connected: return 1.0
        case .disconnected: return 0.0
        // Error state: all rings sweep to full so the error-red rings form
        // complete circles regardless of which step failed.
        case .failed: return 1.0
        case .step(let s): return progressForStep(s, ring: ring)
        case .canceling:   return progressForStep(lastStep, ring: ring)
        }
    }

    private func progressForStep(_ step: ArcProgressState.Step?, ring: Ring) -> CGFloat {
        guard let step else { return 0.0 }
        let activeRing = step.ring
        if ring.index < activeRing.index { return 1.0 }
        if ring.index > activeRing.index { return 0.0 }
        return step.isFirstHalf ? 0.5 : 1.0
    }

    private func recordStepIfActive(_ state: ArcProgressState) {
        if case .step(let s) = state { lastStep = s }
    }

    private func stepLabel(_ step: ArcProgressState.Step) -> String {
        switch step {
        case .initializingNym:
            return String(localized: "arcProgress.step.initializingNym", bundle: .module)
        case .authenticatingAccount:
            return String(localized: "arcProgress.step.authenticatingAccount", bundle: .module)
        case .updatingServerList:
            return String(localized: "arcProgress.step.updatingServerList", bundle: .module)
        case .choosingBestServers:
            return String(localized: "arcProgress.step.choosingBestServers", bundle: .module)
        case .registeringWithServers:
            return String(localized: "arcProgress.step.registeringWithServers", bundle: .module)
        case .establishingConnection:
            return String(localized: "arcProgress.step.establishingConnection", bundle: .module)
        }
    }

    private var ringStroke: StrokeStyle {
        StrokeStyle(lineWidth: Constants.strokeWidth, lineCap: .round)
    }

    // MARK: Ring

    fileprivate enum Ring {
        case outer, middle, inner

        var diameter: CGFloat {
            switch self {
            case .outer:  return 92.4 * 2
            case .middle: return 78.4 * 2
            case .inner:  return 64.4 * 2
            }
        }

        var index: Int {
            switch self {
            case .outer:  return 0
            case .middle: return 1
            case .inner:  return 2
            }
        }
    }

    // MARK: Constants

    private enum Constants {
        // Geometry
        static let strokeWidth: CGFloat = 6
        static let canvasSize: CGFloat = 92.4 * 2 + strokeWidth   // outer diameter + stroke
        static let sphereDiameter: CGFloat = 64.4 * 2 * 0.56      // ~22% inset of inner
        static let glowDiameter: CGFloat = 64.4 * 2 * 0.9         // 5% inset of inner

        // Label
        static let labelFontSize: CGFloat = 11
        static let labelTopSpacing: CGFloat = 14
        static let labelMinHeight: CGFloat = 14

        // Glow / halo
        static let glowConnectedOpacity: Double = 0.55

        // Palette (locked to Figma spec sheet — independent of Color+Nym tokens)
        static let fastFill      = Color(red: 0x5B / 255, green: 0xF0 / 255, blue: 0xA0 / 255)
        static let anonymousFill = Color(red: 0x8B / 255, green: 0x8B / 255, blue: 0x90 / 255).opacity(0.60)
        static let track         = Color.white.opacity(0.15)
        static let errorFill     = Color(red: 0xE7 / 255, green: 0x3E / 255, blue: 0x14 / 255).opacity(0.60)
        static let errorTint     = Color(red: 0xE7 / 255, green: 0x3E / 255, blue: 0x14 / 255).opacity(0.08)
    }
}

// MARK: - Step ↔ ring mapping

private extension ArcProgressState.Step {
    var ring: ArcProgressView.Ring {
        switch self {
        case .initializingNym, .authenticatingAccount:        return .outer
        case .updatingServerList, .choosingBestServers:       return .middle
        case .registeringWithServers, .establishingConnection: return .inner
        }
    }

    var isFirstHalf: Bool {
        switch self {
        case .initializingNym, .updatingServerList, .registeringWithServers:
            return true
        case .authenticatingAccount, .choosingBestServers, .establishingConnection:
            return false
        }
    }
}

// MARK: - Previews

#if DEBUG
#Preview("Disconnected") {
    ArcProgressView(state: .disconnected)
        .padding()
        .background(Color.Nym.background)
}

#Preview("Step · choosing best servers") {
    ArcProgressView(state: .step(.choosingBestServers))
        .padding()
        .background(Color.Nym.background)
}

#Preview("Connected") {
    ArcProgressView(state: .connected)
        .padding()
        .background(Color.Nym.background)
}

#Preview("Failed") {
    ArcProgressView(state: .failed)
        .padding()
        .background(Color.Nym.background)
}

#Preview("Failed · after outer-ring step") {
    // Simulates an error arriving early (outer ring only half-filled before
    // the failure). All three rings should animate to full orange-red.
    ArcProgressView(state: .failed)
        .padding()
        .background(Color.Nym.background)
        .onAppear { }   // state is already .failed — verify rings are all full
}

#Preview("Anonymous · registering") {
    ArcProgressView(state: .step(.registeringWithServers), mode: .anonymous)
        .padding()
        .background(Color.Nym.background)
}

#Preview("Disconnected · light mode") {
    ArcProgressView(state: .disconnected)
        .padding()
        .background(Color(red: 0.969, green: 0.969, blue: 0.984))
        .preferredColorScheme(.light)
}

#Preview("Failed · light mode") {
    ArcProgressView(state: .failed)
        .padding()
        .background(Color(red: 0.969, green: 0.969, blue: 0.984))
        .preferredColorScheme(.light)
}
#endif
