/// A consistent snapshot of the account's active devices and cleanup setting.
public struct AccountSessionsResponse: Decodable, Sendable {
    public let items: [AccountSession]
    /// Older servers only return the session list.
    public let deviceCleanup: AccountDeviceCleanup?

    public init(items: [AccountSession], deviceCleanup: AccountDeviceCleanup?) {
        self.items = items
        self.deviceCleanup = deviceCleanup
    }
}
