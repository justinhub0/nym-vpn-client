import Sharing

extension SharedKey where Self == AppStorageKey<OneClickFeature.DisplayMode>.Default {
    public static var oneClickDisplayMode: Self {
        Self[
            .appStorage(OneClickAppSettingKey.oneClickDisplayMode.rawValue),
            default: .oneClick
        ]
    }
}

extension SharedKey where Self == AppStorageKey<OneClickFeature.SpeedMode>.Default {
    public static var oneClickSpeedMode: Self {
        Self[
            .appStorage(OneClickAppSettingKey.oneClickSpeedMode.rawValue),
            default: .fast
        ]
    }
}
