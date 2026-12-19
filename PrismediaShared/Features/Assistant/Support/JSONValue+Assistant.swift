import Foundation

extension JSONValue {
    /// The member named `key` when this is an object.
    subscript(_ key: String) -> JSONValue? {
        if case .object(let members) = self { return members[key] }
        return nil
    }

    /// The value when this is a string.
    var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    /// Decodes this value as `type` through the app's JSON settings, or nil when it does not fit.
    func decoded<T: Decodable>(as type: T.Type) -> T? {
        guard let data = try? PrismediaJSON.encoder().encode(self) else { return nil }
        return try? PrismediaJSON.decoder().decode(type, from: data)
    }
}
