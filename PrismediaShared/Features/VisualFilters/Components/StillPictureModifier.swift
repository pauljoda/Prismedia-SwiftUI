import SwiftUI

/// The original remains the source for sharing and export.
struct StillPictureModifier: ViewModifier {
    @Environment(\.visualFilterService) private var service
    @State private var session = VisualFilterSession()
    @State private var presented = false
    let id: UUID
    let title: String
    let image: Image
    let active: Bool
    let showsControls: Bool

    func body(content: Content) -> some View {
        @Bindable var session = session
        content
            .visualAdjustments(session.applied)
            .task(id: active ? id : nil) {
                if active { await session.load(service, for: id) }
            }
            .toolbar {
                if active && showsControls && session.available {
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            if session.state?.effective != nil {
                                Toggle("Apply Picture Settings", isOn: $session.enabled)
                            }
                            if session.state?.canEdit == true {
                                Button("Edit Picture") {
                                    session.edit()
                                    presented = true
                                }
                            }
                        } label: {
                            Label("Picture Settings", systemImage: "slider.horizontal.3")
                        }
                    }
                }
            }
            .pictureWorkspace(isPresented: $presented, session: session) {
                VisualFilterEditor(session: session, title: title, scope: "image", still: image)
            }
    }
}
