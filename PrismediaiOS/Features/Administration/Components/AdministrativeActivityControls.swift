import SwiftUI

#if os(iOS)
    struct AdministrativeActivityControls: View {
        @Environment(\.dynamicTypeSize) private var typeSize
        @Bindable var workspace: AdministrativeJobWorkspace
        let snapshot: AdministrativeJobListResponse

        var body: some View {
            VStack(alignment: .leading, spacing: PrismediaSpacing.medium) {
                if typeSize.isAccessibilitySize { tabs.pickerStyle(.menu) }
                else { tabs.pickerStyle(.segmented) }
                if workspace.section == .activity {
                    let layout = typeSize.isAccessibilitySize
                        ? AnyLayout(VStackLayout(spacing: PrismediaSpacing.small))
                        : AnyLayout(HStackLayout(spacing: PrismediaSpacing.small))
                    layout {
                        counter(.active, count: snapshot.activeCount)
                        counter(.queued, count: snapshot.queuedCount)
                        counter(.failed, count: snapshot.failedCount)
                    }
                    PrismediaFilterField(label: "Filter jobs", prompt: "Find a job, target or message", text: $workspace.query)
                    HStack {
                        Menu {
                            Picker("Status", selection: $workspace.filter) {
                                ForEach(AdministrativeJobFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                            }
                        } label: {
                            Label(workspace.filter.rawValue, systemImage: "line.3.horizontal.decrease.circle")
                        }
                        Spacer()
                        if let last = workspace.refreshedAt {
                            Text("Updated \(last.formatted(date: .omitted, time: .shortened))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                } else if workspace.section == .workflows {
                    PrismediaFilterField(label: "Filter workflows", prompt: "Find a workflow or step", text: $workspace.workflowQuery)
                }
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .onChange(of: workspace.section) { if workspace.section == .alerts { workspace.alerts.markRead() } }
        }

        private var tabs: some View {
            Picker("Jobs", selection: $workspace.section) {
                ForEach(AdministrativeJobSection.allCases, id: \.self) { section in
                    Text(section.rawValue).tag(section)
                }
            }
        }

        private func counter(_ filter: AdministrativeJobFilter, count: Int) -> some View {
            let selected = workspace.filter == filter
            return Button {
                workspace.filter = selected ? .all : filter
            } label: {
                VStack(alignment: .leading, spacing: PrismediaSpacing.extraSmall) {
                    Text(count.formatted()).font(.title2.bold().monospacedDigit())
                        .foregroundStyle(filter == .failed && count > 0 ? PrismediaColor.warning : PrismediaColor.textPrimary)
                    Text(filter.rawValue).font(.subheadline).foregroundStyle(.secondary)
                }
                .padding(PrismediaSpacing.medium)
                .frame(maxWidth: .infinity, alignment: .leading)
                .prismediaPanel()
                .overlay {
                    if selected {
                        PrismediaStableRoundedRectangle(cornerRadius: PrismediaRadius.panel)
                            .stroke(PrismediaColor.textPrimary)
                    }
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }
#endif
