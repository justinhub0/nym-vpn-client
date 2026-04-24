import ComposableArchitecture

@Reducer
public struct OneClickFeature {
    @ObservableState
    public struct State: Equatable {
        public init() {}
    }

    public enum Action {}

    public var body: some ReducerOf<Self> {
        Reduce { _, _ in .none }
    }
}
