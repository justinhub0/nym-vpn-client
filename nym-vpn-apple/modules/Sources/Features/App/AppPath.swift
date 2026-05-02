import AccountAndDevicesFeature
import ComposableArchitecture
import SantasFeature
import SettingsListFeature

@Reducer
public enum AppPath {
    case accountAndDevices(AccountAndDevicesFeature)
    case santasMenu(SantasFeature)
    case settings(SettingsListFeature)
}
