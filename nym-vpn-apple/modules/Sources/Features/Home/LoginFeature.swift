import ComposableArchitecture

@Reducer
public struct LoginFeature {
    @ObservableState
    public struct State: Equatable {
        public init() {}
    }

    public enum Action {}

    public var body: some ReducerOf<Self> {
        Reduce { _, _ in .none }
    }
}
