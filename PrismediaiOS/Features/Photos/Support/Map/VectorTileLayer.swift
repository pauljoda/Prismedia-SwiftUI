import CoreGraphics
import Foundation

/// One layer of a vector tile, such as its land or its borders.
struct VectorTileLayer {
    enum Value: Hashable {
        case text(String)
        case number(Double)
        case flag(Bool)
    }

    struct Feature {
        /// Pairs of positions in the names and values of the layer.
        fileprivate var tags: [UInt64] = []
        fileprivate var geometry: [UInt64] = []
    }

    private(set) var name = ""
    private(set) var features: [Feature] = []
    private var keys: [String] = []
    private var values: [Value] = []
    /// Width of the tile in the units of its geometry.
    private var extent = 4096.0

    init(_ content: ProtobufReader) throws {
        var reader = content
        while let (field, type) = try reader.field() {
            switch field {
            case 1: name = try reader.text()
            case 2: features.append(try Self.feature(reader.message()))
            case 3: keys.append(try reader.text())
            case 4: values.append(try Self.value(reader.message()))
            case 5: extent = Double(try reader.integer())
            default: try reader.skip(type)
            }
        }
    }

    func values(of feature: Feature) -> [String: Value] {
        var found: [String: Value] = [:]
        for index in stride(from: 0, to: feature.tags.count - 1, by: 2) {
            let (key, value) = (Int(feature.tags[index]), Int(feature.tags[index + 1]))
            if keys.indices.contains(key), values.indices.contains(value) { found[keys[key]] = values[value] }
        }
        return found
    }

    /// The lines or surfaces of all features that qualify.
    func path(where qualifies: (([String: Value]) -> Bool)? = nil) throws -> CGPath {
        let path = CGMutablePath()
        for feature in features where qualifies?(values(of: feature)) ?? true {
            try read(feature) { command, point in
                switch command {
                case .move: path.move(to: point)
                case .line: path.addLine(to: point)
                case .close: path.closeSubpath()
                }
            }
        }
        return path
    }

    func points(of feature: Feature) throws -> [CGPoint] {
        var points: [CGPoint] = []
        try read(feature) { command, point in if command == .move { points.append(point) } }
        return points
    }

    private enum Command: UInt64 {
        case move = 1
        case line = 2
        case close = 7
    }

    /// Goes through what draws a feature. Every position is relative to the one before.
    private func read(_ feature: Feature, _ draw: (Command, CGPoint) -> Void) throws {
        let geometry = feature.geometry
        var index = 0
        var (x, y) = (0.0, 0.0)
        while index < geometry.count {
            guard let command = Command(rawValue: geometry[index] & 7) else { throw CocoaError(.fileReadCorruptFile) }
            let count = Int(geometry[index] >> 3)
            index += 1
            guard command != .close else {
                draw(.close, .zero)
                continue
            }
            guard count <= (geometry.count - index) / 2 else { throw CocoaError(.fileReadCorruptFile) }
            for _ in 0..<count {
                x += Self.signed(geometry[index])
                y += Self.signed(geometry[index + 1])
                index += 2
                draw(command, CGPoint(x: x / extent, y: y / extent))
            }
        }
    }

    /// Small negative numbers are stored as small positive ones.
    private static func signed(_ value: UInt64) -> Double {
        Double(Int64(bitPattern: value >> 1) ^ -Int64(bitPattern: value & 1))
    }

    private static func feature(_ content: ProtobufReader) throws -> Feature {
        var reader = content
        var feature = Feature()
        while let (field, type) = try reader.field() {
            switch field {
            case 2: feature.tags = try reader.integers()
            case 4: feature.geometry = try reader.integers()
            default: try reader.skip(type)
            }
        }
        return feature
    }

    private static func value(_ content: ProtobufReader) throws -> Value {
        var reader = content
        var value = Value.number(0)
        while let (field, type) = try reader.field() {
            switch field {
            case 1: value = .text(try reader.text())
            case 2: value = .number(Double(Float(bitPattern: UInt32(try reader.fixed(4)))))
            case 3: value = .number(Double(bitPattern: try reader.fixed(8)))
            case 4, 5: value = .number(Double(try reader.integer()))
            case 6: value = .number(signed(try reader.integer()))
            case 7: value = .flag(try reader.integer() != 0)
            default: try reader.skip(type)
            }
        }
        return value
    }
}
