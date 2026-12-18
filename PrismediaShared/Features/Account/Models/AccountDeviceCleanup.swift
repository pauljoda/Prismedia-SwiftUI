/// The account's idle-session policy. Disabling it preserves the last chosen interval.
public struct AccountDeviceCleanup: Codable, Equatable, Sendable {
    static let allowedDays = 1...90

    public var enabled: Bool
    public var days: Int

    public init(enabled: Bool, days: Int) {
        self.enabled = enabled
        self.days = days
    }

    /// A stricter policy also applies immediately to existing signed-in devices.
    func requiresConfirmation(from previous: Self) -> Bool {
        enabled && (!previous.enabled || days < previous.days)
    }
}
