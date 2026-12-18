import Foundation

/// An explicit worker operation, separate from read-only activity refreshes.
enum AdministrativeJobCommand: Sendable {
    case run(type: String)
    case cancel(id: UUID)
    case stop(type: String?)
    case clearFailures(type: String?)

    var isDestructive: Bool {
        if case .run = self { return false }
        return true
    }

    var confirmationTitle: String {
        switch self {
        case .run: "Run Job?"
        case .cancel: "Stop This Job?"
        case .stop(let type): type == nil ? "Stop All Jobs?" : "Stop These Jobs?"
        case .clearFailures(let type): type == nil ? "Clear All Failures?" : "Clear These Failures?"
        }
    }

    var actionTitle: String {
        switch self {
        case .run: "Run"
        case .cancel: "Stop Job"
        case .stop: "Stop Jobs"
        case .clearFailures: "Clear Failures"
        }
    }

    var confirmationMessage: String {
        switch self {
        case .run(let type): "Queue a new \(type.replacingOccurrences(of: "-", with: " ")) job across applicable libraries?"
        case .cancel: "The worker will cancel this job."
        case .stop(let type):
            if let type {
                "Cancel every running or queued \(type.replacingOccurrences(of: "-", with: " ")) job across the server."
            } else {
                "Cancel all running and queued work across the server, including jobs hidden by filters."
            }
        case .clearFailures(let type):
            if let type {
                "Mark all failed \(type.replacingOccurrences(of: "-", with: " ")) jobs on the server as cancelled and replace their error messages. No work is retried."
            } else {
                "Mark all failed jobs on the server as cancelled and replace their error messages, including those hidden by filters. No work is retried."
            }
        }
    }
}
