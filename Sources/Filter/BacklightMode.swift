public enum BacklightMode: Equatable, Sendable {
    case off, paused, fixed

    public init(requested: Bool, filterActive: Bool, onAC: Bool) {
        guard requested && filterActive else {
            self = .off
            return
        }
        self = onAC ? .fixed : .paused
    }
}
