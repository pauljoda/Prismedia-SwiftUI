import SwiftUI

/// The default is details only. Opting in pins the provider and model even for the server default.
struct AssistantFileTray: View {
    @Bindable var session: AssistantSession
    let service: any AssistantServicing
    @State private var options: [AssistantModelOption] = []

    private var model: AssistantModelOption? {
        options.first { option in
            guard let choice = session.choice else { return option.isDefault }
            return choice.providerId == option.providerId && choice.model == option.model
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PrismediaSpacing.small) {
            ForEach(session.files) { file in
                HStack {
                    VStack(alignment: .leading) {
                        Text(verbatim: file.name).lineLimit(1).truncationMode(.middle)
                        if file.failed {
                            Text("Transfer failed. Remove and attach again.").foregroundStyle(PrismediaColor.destructive)
                        } else if file.uploaded == nil {
                            ProgressView(value: file.progress)
                        } else if let model, file.allowsSharing(model) {
                            Toggle("Share contents with \(model.name) · \(model.providerName)", isOn: Binding(
                                get: { file.consent != nil && session.choice == file.consent },
                                set: { enabled in
                                    if enabled && session.choice == nil { session.choice = model.id }
                                    file.consent = enabled ? session.choice : nil
                                }
                            ))
                            .toggleStyle(.switch)
                        } else {
                            Text("File details only").foregroundStyle(PrismediaColor.textSecondary)
                        }
                    }
                    Spacer()
                    PrismediaButton(String(localized: "Remove file"), systemImage: "xmark", form: .actionIcon) {
                        session.removeFile(file)
                    }
                }
            }
            if let error = session.fileError {
                Text(error).foregroundStyle(PrismediaColor.destructive)
            }
        }
        .font(PrismediaTypography.caption)
        .task { options = (try? await service.modelMenu().options) ?? [] }
    }
}

#if DEBUG
    #Preview("Files") {
        AssistantFileTray(session: AssistantPreviewFixtures.session(), service: AssistantPreviewFixtures.Service())
    }
#endif
