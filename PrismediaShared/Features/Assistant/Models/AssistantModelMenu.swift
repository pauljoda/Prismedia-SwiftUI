import Foundation

/// The server filters choices by account and permission.
public struct AssistantModelMenu: Decodable, Sendable {
    public let options: [AssistantModelOption]
}
