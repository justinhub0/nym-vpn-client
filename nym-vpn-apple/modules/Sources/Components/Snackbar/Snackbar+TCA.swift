import ComposableArchitecture
import SwiftUI

// MARK: - Reducer

/// A minimal reducer that backs a presented `NymSnackbar`.
///
/// **Parent reducer:**
/// ```swift
/// @Reducer struct ParentFeature {
///     @ObservableState struct State {
///         @Presents var snackbar: NymSnackbarFeature.State?
///     }
///     enum Action {
///         case snackbar(PresentationAction<NymSnackbarFeature.Action>)
///     }
///     var body: some Reducer<State, Action> {
///         Reduce { state, action in
///             switch action {
///             case .snackbar(.presented(.actionButtonTapped)):
///                 // handle the action, e.g. navigate somewhere
///                 return .none
///             case .snackbar:
///                 return .none
///             }
///         }
///         .ifLet(\.$snackbar, action: \.snackbar) {
///             NymSnackbarFeature()
///         }
///     }
/// }
/// ```
///
/// **Parent view:**
/// ```swift
/// struct ParentView: View {
///     @Bindable var store: StoreOf<ParentFeature>
///     var body: some View {
///         ContentView()
///             .nymSnackbar(store: $store.scope(state: \.$snackbar, action: \.snackbar))
///     }
/// }
/// ```
@Reducer
public struct NymSnackbarFeature {
    /// Observable state for the snackbar. Titles are plain `String` so the
    /// struct can be `@ObservableState` and fully `Equatable`; callers pass
    /// localization keys as strings (resolved by SwiftUI at render time).
    @ObservableState
    public struct State: Equatable, Identifiable {
        public var id: UUID
        public var style: NymSnackbar.Style
        /// Localization key (or literal text) for the bold title line.
        public var title: String
        /// Localization key (or literal text) for the secondary message line. Optional.
        public var message: String?
        /// Localization key (or literal text) for the action button label. `nil` hides the button.
        public var actionTitle: String?

        public init(
            id: UUID = UUID(),
            style: NymSnackbar.Style,
            title: String,
            message: String? = nil,
            actionTitle: String? = nil
        ) {
            self.id = id
            self.style = style
            self.title = title
            self.message = message
            self.actionTitle = actionTitle
        }

        /// Converts to the plain-SwiftUI item type used by `NymSnackbar`.
        var snackbarItem: NymSnackbar.Item {
            NymSnackbar.Item(
                id: id,
                style: style,
                title: title,
                message: message,
                actionTitle: actionTitle
            )
        }
    }

    public enum Action: Sendable {
        /// The user tapped the action button.
        case actionButtonTapped
        /// The user tapped the close button or the snackbar auto-dismissed.
        case dismissButtonTapped
    }

    @Dependency(\.dismiss) var dismiss

    public init() {}

    public var body: some Reducer<State, Action> {
        Reduce { _, action in
            switch action {
            case .actionButtonTapped, .dismissButtonTapped:
                return .run { _ in await dismiss() }
            }
        }
    }
}

// MARK: - View modifier (TCA)

extension View {
    /// Presents a `NymSnackbar` driven by a TCA `@Presents` store.
    ///
    /// Pass the binding produced by `$store.scope(state:action:)`:
    /// ```swift
    /// @Bindable var store: StoreOf<ParentFeature>
    ///
    /// var body: some View {
    ///     ContentView()
    ///         .nymSnackbar(store: $store.scope(state: \.$snackbar, action: \.snackbar))
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - store: A binding to an optional scoped child store, as returned by
    ///     `$store.scope(state: \.$snackbar, action: \.snackbar)`.
    ///   - alignment: Whether the snackbar appears at the `.top` or `.bottom` of the view. Defaults to `.top`.
    ///   - autoDismissAfter: Seconds before auto-dismiss. Defaults to `4`.
    ///     Pass `nil` to disable.
    ///   - onAction: Optional side-effect called *before* TCA handles
    ///     `.actionButtonTapped` (e.g. to trigger parent-level navigation).
    public func nymSnackbar(
        store: Binding<Store<NymSnackbarFeature.State, NymSnackbarFeature.Action>?>,
        alignment: VerticalEdge = .top,
        autoDismissAfter interval: TimeInterval? = 4,
        onAction: (() -> Void)? = nil
    ) -> some View {
        modifier(
            NymSnackbarTCAModifier(
                store: store,
                alignment: alignment,
                autoDismissAfter: interval,
                onAction: onAction
            )
        )
    }
}

// MARK: - TCA presentation modifier

private struct NymSnackbarTCAModifier: ViewModifier {
    @Binding var store: Store<NymSnackbarFeature.State, NymSnackbarFeature.Action>?
    let alignment: VerticalEdge
    let autoDismissAfter: TimeInterval?
    let onAction: (() -> Void)?

    func body(content: Content) -> some View {
        // Mirror of TCA's built-in .alert(_ item:) pattern:
        // access state directly via @dynamicMemberLookup (Store forwards KeyPath
        // reads to @ObservableState, so SwiftUI tracks changes automatically).
        let snackbarItem = store?.snackbarItem
        content.nymSnackbar(
            item: Binding(
                get: { snackbarItem },
                set: { if $0 == nil { store = nil } }
            ),
            alignment: alignment,
            autoDismissAfter: autoDismissAfter,
            onAction: { _ in
                onAction?()
                store?.send(.actionButtonTapped)
            }
        )
    }
}

// MARK: - Interactive Preview

@Reducer
private struct SnackbarPreviewFeature {
    @ObservableState
    struct State {
        @Presents var snackbar: NymSnackbarFeature.State?
    }

    enum Action {
        case confirmationTapped
        case neutralTapped
        case warningTapped
        case negativeTapped
        case criticalTapped
        case snackbar(PresentationAction<NymSnackbarFeature.Action>)
    }

    var body: some Reducer<State, Action> {
        Reduce { state, action in
            switch action {
            case .confirmationTapped:
                state.snackbar = .init(
                    style: .confirmation,
                    title: "Connected successfully",
                    message: "You are now protected by Nym.",
                    actionTitle: "View details"
                )
                return .none
            case .neutralTapped:
                state.snackbar = .init(
                    style: .neutral,
                    title: "New servers available",
                    message: "Tap to update your gateway list.",
                    actionTitle: "Update"
                )
                return .none
            case .warningTapped:
                state.snackbar = .init(
                    style: .warning,
                    title: "High latency detected",
                    message: "Your connection may be slow."
                )
                return .none
            case .negativeTapped:
                state.snackbar = .init(
                    style: .negative,
                    title: "Connection failed",
                    message: "Could not reach the gateway.",
                    actionTitle: "Retry"
                )
                return .none
            case .criticalTapped:
                state.snackbar = .init(
                    style: .critical,
                    title: "Critical error",
                    message: "Your session has been terminated.",
                    actionTitle: "Reconnect"
                )
                return .none
            case .snackbar:
                return .none
            }
        }
        .ifLet(\.$snackbar, action: \.snackbar) {
            NymSnackbarFeature()
        }
    }
}

private struct SnackbarPreviewView: View {
    @Bindable var store: StoreOf<SnackbarPreviewFeature>

    var body: some View {
        ZStack {
            Color(red: 0.07, green: 0.07, blue: 0.1).ignoresSafeArea()

            VStack(spacing: NymSpacing.m) {
                Text("Tap a button to show a snackbar")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.5))

                Button("Show Confirmation") { store.send(.confirmationTapped) }
                Button("Show Neutral")      { store.send(.neutralTapped) }
                Button("Show Warning")      { store.send(.warningTapped) }
                Button("Show Negative")     { store.send(.negativeTapped) }
                Button("Show Critical")     { store.send(.criticalTapped) }
            }
        }
        .nymSnackbar(store: $store.scope(state: \.$snackbar, action: \.snackbar))
    }
}

#Preview("Interactive (TCA)") {
    SnackbarPreviewView(
        store: Store(initialState: SnackbarPreviewFeature.State()) {
            SnackbarPreviewFeature()
        }
    )
}
