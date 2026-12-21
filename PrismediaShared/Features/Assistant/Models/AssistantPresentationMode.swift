import Foundation

/// How the assistant is showing: not at all, beside the page (a sheet on compact width), or across
/// the whole window.
enum AssistantPresentationMode: Equatable {
    case hidden
    case sheet
    case besidePage
    case fullPage
}
