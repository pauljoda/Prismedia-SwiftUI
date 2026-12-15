import Foundation

enum BulkEditError: LocalizedError {
    case invalidSelection, invalidChanges, invalidPreview, invalidResult

    var errorDescription: String? {
        switch self {
        case .invalidSelection: "Select at least one valid item."
        case .invalidChanges: "Choose up to \(BulkEditChanges.maxTags) distinct tags or mark items as organized."
        case .invalidPreview: "The selection or its changes couldn’t be verified. Preview again."
        case .invalidResult: "The server didn’t confirm this edit. Retry to check its result."
        }
    }
}
