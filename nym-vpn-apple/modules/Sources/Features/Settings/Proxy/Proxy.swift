import ComposableArchitecture
import MessageModels

@Reducer
public struct Proxy {
    @ObservableState
    public struct State {
        public enum Snackbar {
            case connectionFailed
            case proxyEnabled
        }
        
        public var proxyEnabled = false
        
        
        public var snackbar: Snackbar?
    }
    
    public enum Action: BindableAction {
        case binding(BindingAction<State>)
    }
    
    public var body: some ReducerOf<Self> {
        BindingReducer()
        
        Reduce { _, _ in
            .none
        }
    }
}
