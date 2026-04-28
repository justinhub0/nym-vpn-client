import ComposableArchitecture
import SettingsListFeature

@Reducer
public enum AppPath {
    case settings(SettingsListFeature)
}
