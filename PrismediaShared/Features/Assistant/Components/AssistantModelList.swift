import SwiftUI

/// Keeps subscription and API choices distinct even when they have the same model name.
struct AssistantModelList: View {
    @Bindable var session: AssistantSession
    let service: any AssistantServicing
    @State private var options: [AssistantModelOption]?
    @State private var query = ""
    @State private var failed = false

    private var selected: AssistantModelOption? {
        options?.first { option in
            guard let choice = session.choice else { return option.isDefault }
            return choice.providerId == option.providerId && choice.model == option.model
        }
    }

    var body: some View {
        List {
            if let options {
                if let selected, !selected.reasoningEfforts.isEmpty {
                    Picker("Reasoning", selection: Binding(
                        get: { session.choice?.reasoningEffort },
                        set: { effort in
                            var choice = selected.id
                            choice.reasoningEffort = effort
                            session.choice = choice
                        }
                    )) {
                        Text("Default").tag(String?.none)
                        ForEach(selected.reasoningEfforts, id: \.self) { effort in
                            Text(effort.capitalized).tag(Optional(effort))
                        }
                    }
                }
                if selected == nil && session.choice != nil { Text("Saved model unavailable. Choose another to continue.") }
                let filtered = options.filter { option in
                    query.isEmpty || [option.name, option.providerName, option.model].contains { $0.localizedCaseInsensitiveContains(query) }
                }
                if filtered.isEmpty { Text("No matching models") }
                let groups = Dictionary(grouping: filtered, by: \.providerId)
                ForEach(groups.keys.sorted(by: { $0.uuidString < $1.uuidString }), id: \.self) { id in
                    if let models = groups[id], let first = models.first {
                        Section(first.providerName) {
                            ForEach(models) { option in
                                Button {
                                    if option.id != selected?.id { session.choice = option.id }
                                } label: {
                                    HStack {
                                        VStack(alignment: .leading) {
                                            Text(option.name)
                                            if option.usesChatGptPlan == true {
                                                Text("ChatGPT plan").font(.caption)
                                            } else if let input = option.promptPricePerMillion, let output = option.completionPricePerMillion {
                                                let format = FloatingPointFormatStyle<Double>.Currency(code: "USD").precision(.fractionLength(2...5))
                                                Text("\(input.formatted(format)) in · \(output.formatted(format)) out per 1M tokens").font(.caption)
                                            } else {
                                                Text("API or local · Price unavailable").font(.caption)
                                            }
                                        }
                                        Spacer()
                                        if selected?.id == option.id { Image(systemName: "checkmark") }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                                }
                                .accessibilityAddTraits(selected?.id == option.id ? .isSelected : [])
                            }
                        }
                    }
                }
            } else if failed {
                Button("Couldn’t load models. Try again") { Task { await load() } }
            } else { ProgressView() }
        }
        .navigationTitle("Model")
        .searchable(text: $query, prompt: "Model or connection")
        .task { await load() }
    }

    private func load() async {
        failed = false
        do { options = try await service.modelMenu().options } catch { failed = true }
    }
}

#if DEBUG
    #Preview("Models") {
        NavigationStack { AssistantModelList(session: AssistantPreviewFixtures.session(), service: AssistantPreviewFixtures.Service()) }
    }
#endif
