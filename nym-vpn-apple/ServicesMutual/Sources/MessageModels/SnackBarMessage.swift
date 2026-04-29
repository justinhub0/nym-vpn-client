public struct SnackBarMessage: Sendable {
    public let text: String
    public let subtitle: String?
    public let ctaText: String?
    public let ctaAction: (@Sendable () -> Void)?
    public let closeAction: (@Sendable () -> Void)?
    public let style: SnackbarStyle
    public let priority: BannerPriority

    public init(
        text: String,
        style: SnackbarStyle,
        subtitle: String? = nil,
        ctaText: String? = nil,
        ctaAction: (@Sendable () -> Void)? = nil,
        closeAction: (@Sendable () -> Void)? = nil,
        priority: BannerPriority = .normal
    ) {
        self.text = text
        self.style = style
        self.subtitle = subtitle
        self.ctaText = ctaText
        self.ctaAction = ctaAction
        self.closeAction = closeAction
        self.priority = priority
    }
}
