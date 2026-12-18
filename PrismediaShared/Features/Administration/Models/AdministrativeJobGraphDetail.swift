import Foundation

struct AdministrativeJobGraphDetail: Decodable, Sendable {
    let graph: AdministrativeJobGraph
    let nodes: [AdministrativeJobRun]
}
