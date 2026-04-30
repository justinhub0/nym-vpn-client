import AccountAndDevicesFeature
import ComposableArchitecture
import SettingsListFeature

@Reducer
public enum AppPath {
    case accountAndDevices(AccountAndDevicesFeature)
    case settings(SettingsListFeature)
}
