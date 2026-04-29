import ComposableArchitecture

@Reducer
public struct OneClickFeature {
    // MARK: - ConnectState

    public enum ConnectState: Equatable {
        case connected
        case connecting
        case disconnected
    }

    // MARK: - DisplayMode

    public enum DisplayMode: Equatable {
        case nerd
        case oneClick
        case powerUser
    }

    // MARK: - SpeedMode

    public enum SpeedMode: Equatable {
        case fast
        case anonymous
    }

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
        public var connectState: ConnectState
        public var displayMode: DisplayMode
        public var entrySelectionPhase: SelectionPhase
        public var selectionPhase: SelectionPhase
        public var speedMode: SpeedMode

        public init(
            connectState: ConnectState = .disconnected,
            displayMode: DisplayMode = .oneClick,
            entrySelectionPhase: SelectionPhase = .selecting,
            selectionPhase: SelectionPhase = .selecting,
            speedMode: SpeedMode = .fast
        ) {
            self.connectState = connectState
            self.displayMode = displayMode
            self.entrySelectionPhase = entrySelectionPhase
            self.selectionPhase = selectionPhase
            self.speedMode = speedMode
        }
    }

    // MARK: - Action

    public enum Action {
        case connectButtonTapped
        case connectingCompleted
        case downCaretTapped
        case entryServerSelectionCompleted(ServerInfo)
        case serverSelectionCompleted(ServerInfo)
        case speedModeChanged(SpeedMode)
        case task
        case upCaretTapped
    }

    // MARK: - Dependencies

    @Dependency(\.continuousClock)
    var clock

    public init() {}

    // MARK: - Body

    private enum CancelID { case connecting, serverSelection }

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case .connectButtonTapped:
                switch state.connectState {
                case .disconnected:
                    state.connectState = .connecting
                    return .run { send in
                        try await clock.sleep(for: .seconds(3))
                        await send(.connectingCompleted)
                    }
                    .cancellable(id: CancelID.connecting)
                case .connecting:
                    return .none
                case .connected:
                    state.connectState = .disconnected
                    return .cancel(id: CancelID.connecting)
                }
            case .connectingCompleted:
                state.connectState = .connected
                return .none
            case .downCaretTapped:
                switch state.displayMode {
                case .nerd:
                    state.displayMode = .powerUser
                case .powerUser:
                    state.displayMode = .oneClick
                case .oneClick:
                    break
                }
                return .none
            case let .entryServerSelectionCompleted(info):
                state.entrySelectionPhase = .selected(info)
                return .none
            case let .serverSelectionCompleted(info):
                state.selectionPhase = .selected(info)
                return .none
            case let .speedModeChanged(mode):
                state.speedMode = mode
                return .none
            case .task:
                guard state.selectionPhase == .selecting else { return .none }
                return .run { send in
                    try await clock.sleep(for: .seconds(2))
                    await send(.serverSelectionCompleted(ServerInfo(
                        location: ServerLocation(
                            countryCode: "HU",
                            region: "Hungary",
                            city: "Budapest"
                        ),
                        ipAddress: "185.220.101.47",
                        score: .high,
                        supportsPostQuantum: true
                    )))
                    await send(.entryServerSelectionCompleted(ServerInfo(
                        location: ServerLocation(
                            countryCode: "PL",
                            region: "Poland",
                            city: "Warsaw"
                        ),
                        ipAddress: "185.129.61.3",
                        score: .medium,
                        supportsPostQuantum: false
                    )))
                }
                .cancellable(id: CancelID.serverSelection)
            case .upCaretTapped:
                switch state.displayMode {
                case .oneClick:
                    state.displayMode = .powerUser
                case .powerUser:
                    state.displayMode = .nerd
                case .nerd:
                    break
                }
                return .none
            }
        }
    }
}
