---
applyTo: "nym-vpn-apple/**"
---

# The Point-Free Way — `nym-vpn-apple`

This document describes the preferred architecture and coding conventions for the `nym-vpn-apple` codebase. The goal is to move the codebase toward the Point-Free ecosystem of libraries for concise, testable, and composable Swift. When performing any task in this directory, consult the relevant `pfw-*` skills — they contain authoritative guidance on how code here should be written. Start with the `pfw` skill to identify which specific skills apply.

---

## Architecture

### Composable Architecture (TCA)

Use the [Composable Architecture](https://github.com/pointfreeco/swift-composable-architecture) for all features.

- Annotate reducers with `@Reducer`. Do **not** append a `Reducer` suffix to the type name (_e.g._ `HomeFeature`, not `HomeFeatureReducer`).
- Use `@ObservableState` on `State`.
- Name `Action` cases after what the user did or what data an effect returned (_e.g._ `connectButtonTapped`, `tunnelStatusResponse`). Never name them after what the app should do (_e.g._ not `connect`).
- Do **not** conform `Action` to `Equatable`.
- Use `body` + `Reduce` — never the legacy `reduce(into:)` method.
- Do **not** use legacy `ViewStore` or `WithViewStore` APIs.
- Use `@Presents` for optional child state. Do **not** use `@PresentationState`.
- Use `IdentifiedArrayOf<Child.State>` for collections of child features.
- Use enum reducers (`@Reducer enum Path`) for stack navigation destinations. Do **not** nest `Path` inside its parent reducer.
- Use `CombineReducers` only when applying a modifier (`ifLet`, `forEach`, etc.) to the group. Do **not** use it otherwise.

```swift
@Reducer struct ConnectFeature {
  @ObservableState struct State {
    var isConnected = false
  }
  enum Action {
    case connectButtonTapped
    case disconnectButtonTapped
    case tunnelStatusResponse(TunnelStatus)
  }
  @Dependency(\.tunnelManager) var tunnelManager
  var body: some Reducer<State, Action> {
    Reduce { state, action in
      switch action {
      case .connectButtonTapped:
        return .run { send in
          await send(.tunnelStatusResponse(try await tunnelManager.connect()))
        }
      case .disconnectButtonTapped:
        return .run { _ in try await tunnelManager.disconnect() }
      case .tunnelStatusResponse(let status):
        state.isConnected = status == .connected
        return .none
      }
    }
  }
}
```

### Observable Models

For non-TCA contexts, use `@Observable @MainActor` classes.

- Keep all logic in the model — not the view.
- Name methods after what the user did, not what the app will do.
- Make methods `async` if they perform async work; create `Task` in the view.
- Never perform heavy work in `init`. Use a `task()` method called from the view's `.task` modifier.
- Annotate `@Dependency` with `@ObservationIgnored`.

```swift
@Observable @MainActor final class SettingsModel {
  var theme: Theme = .system

  @ObservationIgnored @Dependency(\.settingsClient) var settingsClient

  func task() async {
    await withErrorReporting { theme = try await settingsClient.loadTheme() }
  }

  func themePickerChanged(to theme: Theme) {
    self.theme = theme
    withErrorReporting { try settingsClient.saveTheme(theme) }
  }
}
```

---

## Dependencies

Use the [Dependencies](https://github.com/pointfreeco/swift-dependencies) library throughout.

- Access dependencies with `@Dependency(\.key)` or `@Dependency(Type.self)`.
- Register live implementations via `DependencyKey.liveValue`; provide `testValue` via `TestDependencyKey`.
- Override at app entry point with `prepareDependencies`.
- Prefer controlled dependencies over uncontrolled equivalents:
  - `@Dependency(\.date.now) var now` instead of `Date()`
  - `@Dependency(\.uuid) var uuid` instead of `UUID()`
- Do **not** link `Dependencies` to test targets — only `DependenciesTestSupport`.
- In `+Live.swift` files, do **not** import the module the file belongs to — the file is already part of that module and Swift will warn "File is part of module; ignoring import".

---

## SwiftUI

Follow modern SwiftUI best practices.

- Extract multiline action closure logic to named `private` methods on the view.
- Name methods after the user's action (_e.g._ `connectButtonTapped`, not `startTunnel`).
- Use `async` methods with `Task { await … }` in the action closure for async work.
- Derive custom bindings via extensions on the binding's `Value` type using dynamic member lookup. **Never** use `Binding.init(get:set:)`.
- `@Bindable var store: StoreOf<Feature>` to derive TCA bindings.

```swift
struct ConnectView: View {
  let store: StoreOf<ConnectFeature>

  var body: some View {
    Button("Connect") { store.send(.connectButtonTapped) }
  }
}
```

---

## Enums & CasePaths

Use the [CasePaths](https://github.com/pointfreeco/swift-case-paths) library for ergonomic enum work.

- Annotate all enums whose associated values need to be accessed with `@CasePathable`.
- Add `@dynamicMemberLookup` alongside `@CasePathable` when dot-syntax access to associated values is needed.
- Use `is`, `modify`, and `[case:]` subscript instead of verbose `switch`/`if case let` blocks.
- Prefer `fileprivate` over `private` for `@CasePathable` enums nested in a type (avoids inaccessibility errors).

---

## Collections

Use [IdentifiedCollections](https://github.com/pointfreeco/swift-identified-collections) for collections of `Identifiable` elements.

- Use `IdentifiedArrayOf<Element>` instead of `[Element]` wherever elements are `Identifiable` and need O(1) lookup by id.
- Access elements with the `[id:]` subscript.

---

## Shared & Persisted State

Use the [Sharing](https://github.com/pointfreeco/swift-sharing) library for values shared across the app.

- Use `@Shared(.appStorage("key"))` for user defaults.
- Use `@Shared(.fileStorage(url))` for file-backed persistence.
- Define type-safe key extensions on `SharedKey` for all app storage keys.
- In `@Observable` models, annotate `@Shared` with `@ObservationIgnored`.
- To bind a `@Shared` value to a SwiftUI control: `Binding($sharedValue)`.

---

## Navigation

Use [SwiftNavigation](https://github.com/pointfreeco/swift-navigation) for state-driven navigation.

- Model navigation destinations as enums with `@CasePathable`.
- In TCA, use `@Presents` + `ifLet` for optional/sheet presentation; use `StackState`/`StackAction` + `forEach` for push navigation.
- Scope stores to child features: `.sheet(item: $store.scope(state: \.child, action: \.child))`.
- Do **not** use the legacy `sheet(store:)` overloads.

---

## Error Handling

Use [IssueReporting](https://github.com/pointfreeco/xctest-dynamic-overlay) (`IssueReporting` product) for runtime error reporting.

- Use `reportIssue("…")` to flag programmer errors that should not crash the app.
- Use `withErrorReporting { try … }` to catch and surface thrown errors without crashing.
- Continue to use `assertionFailure`/`preconditionFailure` for catastrophic logic failures.
- Do **not** silently swallow errors.

---

## Perception (back-deployment)

If targeting platforms older than iOS 17 / macOS 14, use [Perception](https://github.com/pointfreeco/swift-perception) to back-port `@Observable`.

- Replace `@Observable` with `@Perceptible`, `@ObservationIgnored` with `@PerceptionIgnored`.
- Wrap view bodies (and escaping closures like `ForEach`) in `WithPerceptionTracking`.
- Use `@Perception.Bindable` to derive bindings.

---

## Testing

### Structure

- Use Swift Testing (`@Suite`, `@Test`).
- Define a `BaseSuite` with shared traits (serialization, dependency overrides, etc.) and extend it for each feature.
- `@MainActor` is **not** inherited by nested suites — annotate individually as needed.

### TCA features

- Use `TestStore` to exhaustively assert on state changes and effects.
- Override dependencies on `TestStore` using `.dependencies` closure or `withDependencies`.

### Assertions

- Use `expectNoDifference` and `expectDifference` from [CustomDump](https://github.com/pointfreeco/swift-custom-dump) instead of `XCTAssertEqual`.
- Use `@CasePathable` + `modify` for ergonomic mutation of enum associated values in tests.

### Snapshot testing

- Use [SnapshotTesting](https://github.com/pointfreeco/swift-snapshot-testing) for UI and output snapshots.
- Use inline snapshots where appropriate; run in record mode to generate — do **not** write snapshot strings by hand.

### Dependencies in tests

- Only link `DependenciesTestSupport` to test targets, not `Dependencies` directly (it comes transitively).
- Use `withDependencies { $0.date.now = … }` to override dependencies in individual tests.

---

## Swift Package Manager

- Use `pfw-spm` conventions when editing `Package.swift` files.
- Declare `platforms` immediately after `name`.
- Use `static var` (not `static let`) for `DependencyKey.liveValue` and `testValue`.
- Test targets must **not** re-link products already available transitively through the target being tested.

---

## General Conventions

- Do **not** add explanatory comments to code that is self-explanatory.
- Do **not** use `self.` when it is not required.
- Do **not** create unstructured `Task`s in models — push them to the view.
- Alphabetize and group `State` properties, `Action` cases, dependencies, and `@Dependency` declarations.
- Always add `import Foundation` explicitly to any file that uses Foundation types (`URL`, `UUID`, `Date`, `Data`, `Bundle`, `Timer`, `TimeInterval`, `NSLocalizedString`, etc.). Do **not** rely on transitive imports from `SwiftUI`, `UserNotifications`, or other frameworks to make Foundation types available.
