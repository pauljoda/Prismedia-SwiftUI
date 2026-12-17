import SwiftUI

#if os(iOS) || os(macOS)
    struct MetadataSheetHost: ViewModifier {
        @Environment(PrismediaAppEnvironment.self) private var environment
        @State private var presenter = MetadataSheetPresenter()

        func body(content: Content) -> some View {
            #if os(iOS)
                @Bindable var sheets = presenter
            #endif
            content
                .environment(presenter)
                #if os(iOS)
                    .sheet(item: $sheets.detail) { presentation in
                        DetailMetadataSheet(presentation: presentation)
                    }
                #endif
                .onChange(of: environment.session) { old, new in
                    if old?.user.id != new?.user.id || old?.serverURL != new?.serverURL
                        || old?.accessToken != new?.accessToken || new?.user.isAdmin != true {
                        presenter = MetadataSheetPresenter()
                    }
                }
                .onChange(of: environment.allowsNsfwContent) { presenter = MetadataSheetPresenter() }
                .sheet(isPresented: Binding(
                    get: { presenter.session != nil },
                    set: { if !$0 { presenter.session = nil } }
                )) {
                    if let session = presenter.session { IdentifyReviewSheet(session: session) }
                }
        }
    }
#endif
