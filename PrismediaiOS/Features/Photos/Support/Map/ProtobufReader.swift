import Foundation

/// Reads a protocol buffer message one field after the other.
struct ProtobufReader {
    private let bytes: [UInt8]
    private var index: Int
    private let end: Int

    init(_ data: Data) {
        bytes = [UInt8](data)
        index = 0
        end = bytes.count
    }

    private init(bytes: [UInt8], index: Int, end: Int) {
        self.bytes = bytes
        self.index = index
        self.end = end
    }

    var isAtEnd: Bool { index >= end }

    /// The number of the next field and how its value is stored.
    mutating func field() throws -> (number: Int, type: Int)? {
        guard !isAtEnd else { return nil }
        let key = try integer()
        return (Int(key >> 3), Int(key & 7))
    }

    mutating func integer() throws -> UInt64 {
        var value: UInt64 = 0
        var shift: UInt64 = 0
        while index < end, shift < 64 {
            let byte = bytes[index]
            index += 1
            value |= UInt64(byte & 0x7f) << shift
            if byte & 0x80 == 0 { return value }
            shift += 7
        }
        throw CocoaError(.fileReadCorruptFile)
    }

    /// A value that has its own fields, or a packed list of numbers.
    mutating func message() throws -> ProtobufReader {
        let length = try integer()
        guard length <= UInt64(end - index) else { throw CocoaError(.fileReadCorruptFile) }
        defer { index += Int(length) }
        return ProtobufReader(bytes: bytes, index: index, end: index + Int(length))
    }

    mutating func text() throws -> String {
        let content = try message()
        return String(decoding: bytes[content.index..<content.end], as: UTF8.self)
    }

    /// Every number of a packed list.
    mutating func integers() throws -> [UInt64] {
        var list = try message()
        var values: [UInt64] = []
        while !list.isAtEnd { values.append(try list.integer()) }
        return values
    }

    /// A number with a fixed size.
    ///
    /// - Parameter size: Its size in bytes.
    mutating func fixed(_ size: Int) throws -> UInt64 {
        guard end - index >= size else { throw CocoaError(.fileReadCorruptFile) }
        defer { index += size }
        return (0..<size).reduce(0) { $0 | UInt64(bytes[index + $1]) << (8 * UInt64($1)) }
    }

    mutating func skip(_ type: Int) throws {
        switch type {
        case 0: _ = try integer()
        case 1: _ = try fixed(8)
        case 2: _ = try message()
        case 5: _ = try fixed(4)
        default: throw CocoaError(.fileReadCorruptFile)
        }
    }
}
