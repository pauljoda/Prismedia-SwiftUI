import SwiftUI

#if os(iOS) || os(macOS)
    /// Keep presentation above the adaptive shell so changing displays cannot dismiss a review.
    @Observable @MainActor
    final class MetadataSheetPresenter {
        var session: IdentifySession?
        #if os(iOS)
            var detail: DetailMetadataPresentation?
        #endif
    }
#endif
