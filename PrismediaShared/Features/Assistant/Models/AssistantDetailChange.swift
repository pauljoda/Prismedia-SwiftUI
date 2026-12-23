import Foundation

/// The old and new value of one corrected field.
struct AssistantDetailChange: Decodable, Hashable {
    /// A `MetadataPatchField` code.
    let field: String
    let before: String?
    let after: String

    var label: String {
        switch field {
        case PrismediaContractCodes.MetadataPatchField.title: String(localized: "Title")
        case PrismediaContractCodes.MetadataPatchField.description: String(localized: "Description")
        case PrismediaContractCodes.MetadataPatchField.dates: String(localized: "Release date")
        default: field
        }
    }
}
