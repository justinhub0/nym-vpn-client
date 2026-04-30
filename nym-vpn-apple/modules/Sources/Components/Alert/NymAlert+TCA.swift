import ComposableArchitecture
import SwiftUI

// MARK: - Reducer

/// A minimal reducer that backs a presented `NymAlert`.
///
/// **Parent reducer:**
/// ```swift
/// @Reducer struct ParentFeature {
///     @ObservableState struct State {
///         @Presents var alert: NymAlertFeature.State?
///     }
///     enum Action {
///         case alert(PresentationAction<NymAlertFeature.Action>)
///         case logoutConfirmed
///     }
///     var body: some Reducer<State, Action> {
///         Reduce { state, action in
///             switch action {
///             case .alert(.presented(.confirmTapped)):
///                 return .send(.logoutConfirmed)
///             case .alert:
///                 return .none
///             }
///         }
///         .ifLet(\.$alert, action: \.alert) {
///             NymAlertFeature()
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
///             .nymAlert(store: $store.scope(state: \.$alert, action: \.alert)) {
///                 store.send(.logoutConfirmed)
///             }
///     }
/// }
/// ```
@Reducer
public struct NymAlertFeature {
    @ObservableState
    public struct State: Equatable, Identifiable {
        public var id: UUID
        public var style: NymAlert.Style
        public var title: String
        public var message: String?
        public var cancelTitle: String
        public var confirmTitle: String

        public init(
            id: UUID = UUID(),
            style: NymAlert.Style,
            title: String,
            message: String? = nil,
            cancelTitle: String,
            confirmTitle: String
        ) {
            self.id = id
            self.style = style
            self.title = title
            self.message = message
            self.cancelTitle = cancelTitle
            self.confirmTitle = confirmTitle
        }

        var alertItem: NymAlert.Item {
            NymAlert.Item(
                id: id,
                style: style,
                title: title,
                message: message,
                cancelTitle: cancelTitle,
                confirmTitle: confirmTitle
            )
        }
    }

    public enum Action: Sendable {
        /// The user tapped the cancel button.
        case cancelTapped
        /// The user tapped the confirm button.
        case confirmTapped
    }

    @Dependency(\.dismiss)
    var dismiss

    public init() {}

    public var body: some Reducer<State, Action> {
        Reduce { _, action in
            switch action {
            case .cancelTapped, .confirmTapped:
                return .run { _ in await dismiss() }
            }
        }
    }
}

// MARK: - View modifier (TCA)

extension View {
    /// Presents a `NymAlert` driven by a TCA `@Presents` store.
    ///
    /// Pass the binding produced by `$store.scope(state:action:)`:
    /// ```swift
    /// @Bindable var store: StoreOf<ParentFeature>
    ///
    /// var body: some View {
    ///     ContentView()
    ///         .nymAlert(store: $store.scope(state: \.$alert, action: \.alert)) {
    ///             store.send(.logoutConfirmed)
    ///         }
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - store: A binding to an optional scoped child store.
    ///   - onConfirm: Optional side-effect called *before* TCA handles
    ///     `.confirmTapped` (e.g. to trigger parent-level side effects).
    public func nymAlert(
        store: Binding<Store<NymAlertFeature.State, NymAlertFeature.Action>?>,
        onConfirm: (() -> Void)? = nil
    ) -> some View {
        modifier(NymAlertTCAModifier(store: store, onConfirm: onConfirm))
    }
}

// MARK: - TCA presentation modifier

private struct NymAlertTCAModifier: ViewModifier {
    @Binding var store: Store<NymAlertFeature.State, NymAlertFeature.Action>?
    let onConfirm: (() -> Void)?

    func body(content: Content) -> some View {
        let alertItem = store?.alertItem
        content.nymAlert(
            item: Binding(
                get: { alertItem },
                set: { if $0 == nil { store = nil } }
            ),
            onCancel: { store?.send(.cancelTapped) },
            onConfirm: {
                onConfirm?()
                store?.send(.confirmTapped)
            }
        )
    }
}
