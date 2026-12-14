import Foundation

/// What a rule compares with.
enum PhotoRuleValue: Codable, Hashable, Sendable {
    case none
    case flag(Bool)
    case number(Double)
    case text(String)
    case numbers([Double])
    case texts([String])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        self =
            if container.decodeNil() {
                .none
            } else if let flag = try? container.decode(Bool.self) {
                .flag(flag)
            } else if let number = try? container.decode(Double.self) {
                .number(number)
            } else if let text = try? container.decode(String.self) {
                .text(text)
            } else if let numbers = try? container.decode([Double].self), !numbers.isEmpty {
                .numbers(numbers)
            } else {
                .texts(try container.decode([String].self))
            }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .none: try container.encodeNil()
        case .flag(let flag): try container.encode(flag)
        case .number(let number): try container.encode(number)
        case .text(let text): try container.encode(text)
        case .numbers(let numbers): try container.encode(numbers)
        case .texts(let texts): try container.encode(texts)
        }
    }

    var texts: [String] {
        switch self {
        case .text(let text): [text]
        case .texts(let texts): texts
        case .none, .flag, .number, .numbers: []
        }
    }

    /// Ranges that were typed on the web can arrive as text.
    var numbers: [Double] {
        switch self {
        case .number(let number): [number]
        case .numbers(let numbers): numbers
        case .text, .texts: texts.compactMap { Double($0) }
        case .none, .flag: []
        }
    }

    var days: [LocalDay] { texts.compactMap { LocalDay($0) } }
}
