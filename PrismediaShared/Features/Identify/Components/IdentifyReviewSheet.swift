import SwiftUI

#if os(iOS) || os(macOS)
    struct IdentifyReviewSheet: View {
        let session: IdentifySession

        var body: some View {
            NavigationStack {
                IdentifyReviewView(session: session)
            }
            .interactiveDismissDisabled(session.isMutatingQueue)
            #if os(iOS)
                .presentationSizing(.page)
            #endif
            .frame(minWidth: reviewSheetMinimumWidth, minHeight: reviewSheetMinimumHeight)
        }

        private var reviewSheetMinimumWidth: CGFloat? {
            #if os(macOS)
                760
            #else
                nil
            #endif
        }

        private var reviewSheetMinimumHeight: CGFloat? {
            #if os(macOS)
                640
            #else
                nil
            #endif
        }
    }


    #if DEBUG
        #Preview("Active review") {
            IdentifyReviewSheet(session: .init(
                service: AdministrativePreviewService(), browser: IdentifyPreviewEntityBrowser(),
                initialQueue: [IdentifyPreviewFixtures.reviewItem], initialProviders: [IdentifyPreviewFixtures.provider]
            ))
        }
    #endif
#endif
