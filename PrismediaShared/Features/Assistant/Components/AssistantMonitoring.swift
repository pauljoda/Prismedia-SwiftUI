import SwiftUI

/// Read-only administrator overview. No provider requests are made by this screen.
struct AssistantMonitoring: View {
    let service: any AssistantServicing
    let showsNsfw: Bool
    @State private var report: AssistantUsageReport?
    @State private var monitors: [AssistantSeriesMonitor]?
    @State private var loading = true

    var body: some View {
        List {
            if let report {
                Section("Today · UTC") { totals(report.today) }
                Section("This month · UTC") { totals(report.month) }
            } else if !loading { Text("Usage unavailable") }
            Section("AI Upgrade") {
                if let monitors {
                    if monitors.isEmpty { Text("No monitored series") }
                    ForEach(monitors) { series in
                        VStack(alignment: .leading) {
                            Text(series.title)
                            if series.caughtUp { Text("Caught up") }
                            else if series.running { Text("Checking") }
                            else if series.preferences?["enabled"] == .bool(false) { Text("Paused") }
                            else { Text("Scheduled") }
                            if let last = series.history.first?["description"]?.stringValue { Text(last).font(.caption) }
                        }
                    }
                } else if !loading { Text("Monitoring unavailable") }
            }
            if loading { ProgressView() }
        }
        .navigationTitle("Monitoring")
        .task {
            report = try? await service.usage()
            monitors = try? await service.monitors(showsNsfw: showsNsfw)
            loading = false
        }
    }

    @ViewBuilder private func totals(_ usage: AssistantConsumption) -> some View {
        LabeledContent("Model calls", value: usage.calls.formatted())
        LabeledContent("Automation", value: usage.automationCalls.formatted())
        LabeledContent("ChatGPT plan", value: usage.planCalls.formatted())
        LabeledContent("Estimated API cost", value: usage.estimatedUsd.formatted(.currency(code: "USD").precision(.fractionLength(2...4))))
        if usage.unpricedCalls > 0 { Text("\(usage.unpricedCalls) unpriced calls excluded").font(.caption) }
    }
}

#if DEBUG
    #Preview("Monitoring") {
        NavigationStack { AssistantMonitoring(service: AssistantPreviewFixtures.Service(), showsNsfw: false) }
    }
#endif
