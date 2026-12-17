import SwiftUI

/// Opens a shared parent editor only where the server grants edit access.
struct VisualFilterAction: View {
    @Environment(\.visualFilterService) private var service
    @State private var session = VisualFilterSession()
    @State private var presented = false
    #if os(iOS)
        @Environment(\.visualFilterPresentation) private var presentation
    #endif
    let id: UUID
    let title: String
    let scope: String
    var video: (any VideoPlaybackServicing)?
    var images: (any EntityImageSourceLoading)?

    var body: some View {
        ZStack {
            if session.state?.canEdit == true {
                Button {
                    session.edit()
                    #if os(iOS)
                        if let presentation {
                            presentation.wrappedValue = VisualFilterPresentation(
                                session: session, title: title, scope: scope, video: video, images: images
                            )
                            return
                        }
                    #endif
                    presented = true
                } label: {
                    #if os(tvOS)
                        Label(scope == "series" ? "Series Picture" : "Season Picture", systemImage: "slider.horizontal.3")
                    #else
                        Label("Picture Settings", systemImage: "slider.horizontal.3")
                    #endif
                }
                .accessibilityIdentifier("picture.edit")
                .pictureWorkspace(isPresented: $presented, session: session) {
                    VisualFilterEditor(session: session, title: title, scope: scope, video: video, images: images)
                }
            }
        }
        .task(id: id) { await session.load(service, for: id) }
    }
}

#Preview {
    VisualFilterAction(id: UUID(), title: "After Dusk", scope: "series")
}
