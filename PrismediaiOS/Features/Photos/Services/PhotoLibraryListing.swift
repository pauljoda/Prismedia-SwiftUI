/// Reads which libraries photos can come from.
protocol PhotoLibraryListing: Sendable {
    func libraries() async throws -> [PhotoLibrary]
}
