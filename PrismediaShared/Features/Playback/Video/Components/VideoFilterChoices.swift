import SwiftUI

struct VideoFilterChoices: View {
    @Bindable var session: VisualFilterSession
    var onInteraction: () -> Void

    var body: some View {
        if let profile = session.state?.effective {
            Toggle(isOn: $session.enabled) {
                Label("Apply Picture Settings", systemImage: "camera.filters")
                Text(profile.title)
            }
            .onChange(of: session.enabled) { onInteraction() }
        }
        if session.state?.canEdit == true {
            Button("Edit Picture", systemImage: "slider.horizontal.3") {
                session.edit()
                onInteraction()
            }
        }
    }
}

#if DEBUG
    #Preview("Picture filter choices") {
        Menu("Picture Settings") {
            VideoFilterChoices(session: VisualFilterSession(), onInteraction: {})
        }
    }
#endif
