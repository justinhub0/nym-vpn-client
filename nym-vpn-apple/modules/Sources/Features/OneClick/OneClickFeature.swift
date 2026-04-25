import ComposableArchitecture

@Reducer
public struct OneClickFeature {
    // MARK: - ServerScore

    public enum ServerScore: Equatable {
        case high
        case medium
        case low
        case offline
    }

    // MARK: - ServerLocation

    public struct ServerLocation: Equatable {
        public var countryCode: String
        public var region: String
        public var city: String

        public init(countryCode: String, region: String, city: String) {
            self.countryCode = countryCode
            self.region = region
            self.city = city
        }
    }

    // MARK: - ServerInfo

    public struct ServerInfo: Equatable {
        public var location: ServerLocation
        public var ipAddress: String
        public var score: ServerScore
        public var supportsPostQuantum: Bool

        public init(
            location: ServerLocation,
            ipAddress: String,
            score: ServerScore,
            supportsPostQuantum: Bool
        ) {
            self.location = location
            self.ipAddress = ipAddress
            self.score = score
            self.supportsPostQuantum = supportsPostQuantum
        }
    }

    // MARK: - SelectionPhase

    @CasePathable
    public enum SelectionPhase: Equatable {
        case selecting
        case selected(ServerInfo)
    }

    // MARK: - State

    @ObservableState
    public struct State: Equatable {
        public var isConnected: Bool
        public var selectionPhase: SelectionPhase

        public init(
            isConnected: Bool = false,
            selectionPhase: SelectionPhase = .selecting
        ) {
            self.isConnected = isConnected
            self.selectionPhase = selectionPhase
        }
    }

    // MARK: - Action

    public enum Action {
        case caretButtonTapped
        case connectButtonTapped
        case serverSelectionCompleted(ServerInfo)
        case task
    }

    // MARK: - Dependencies

    @Dependency(\.continuousClock) var clock

    public init() {}

    // MARK: - Body

    private enum CancelID { case serverSelection }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .caretButtonTapped:
                return .none
            case .connectButtonTapped:
                state.isConnected.toggle()
                return .none
            case let .serverSelectionCompleted(info):
                state.selectionPhase = .selected(info)
                return .none
            case .task:
                guard state.selectionPhase == .selecting else { return .none }
                return .run { send in
                    try await clock.sleep(for: .seconds(2))
                    await send(.serverSelectionCompleted(ServerInfo(
                        location: ServerLocation(
                            countryCode: "FR",
                            region: "France",
                            city: "Paris"
                        ),
                        ipAddress: "169.128.6.93",
                        score: .high,
                        supportsPostQuantum: true
                    )))
                }
                .cancellable(id: CancelID.serverSelection)
            }
        }
    }
}
