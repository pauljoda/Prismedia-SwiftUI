#if os(iOS)
    import SwiftUI

    /// Changes the rules of one group. What comes before and after them belongs to the host.
    struct PhotoRuleGroupForm<Leading: View, Trailing: View>: View {
        /// The rule that was just added, whose value comes next.
        @State private var addedID: UUID?
        @Binding var group: PhotoRuleGroup
        let libraries: [PhotoLibrary]
        let service: any PhotosServicing
        @ViewBuilder let leading: Leading
        @ViewBuilder let trailing: Trailing

        var body: some View {
            Form {
                leading
                Section("Rules") {
                    if group.rules.count > 1 || group.match != .all {
                        Picker("Match", selection: $group.match) {
                            ForEach(PhotoRuleMatch.allCases, id: \.self) { Text($0.title).tag($0) }
                        }
                        .accessibilityIdentifier("photos.rules.match")
                    }
                    ForEach($group.rules) { $rule in row($rule) }
                        .onDelete { group.rules.remove(atOffsets: $0) }
                    Menu {
                        ForEach(PhotoRuleField.allCases, id: \.self) { field in
                            Button(field.title, systemImage: field.symbol) {
                                add(.condition(PhotoRuleCondition(field)), opens: field.input != .flag)
                            }
                        }
                        Divider()
                        Button("Group", systemImage: "square.stack.3d.up") {
                            add(.group(PhotoRuleGroup()), opens: true)
                        }
                    } label: {
                        Label("Add Rule", systemImage: "plus")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(.rect)
                    }
                    .accessibilityIdentifier("photos.rules.add")
                }
                trailing
            }
            .navigationDestination(item: $addedID) { id in
                if let rule = $group.rules.first(where: { $0.id == id }) { editor(rule) }
            }
        }

        @ViewBuilder
        private func row(_ rule: Binding<PhotoRule>) -> some View {
            if case .condition(let condition) = rule.wrappedValue, condition.field == nil {
                PhotoRuleRow(rule: rule.wrappedValue, libraries: libraries)
            } else {
                NavigationLink {
                    editor(rule)
                } label: {
                    PhotoRuleRow(rule: rule.wrappedValue, libraries: libraries)
                }
            }
        }

        @ViewBuilder
        private func editor(_ rule: Binding<PhotoRule>) -> some View {
            switch rule.wrappedValue {
            case .condition(let shown):
                PhotoRuleEditor(
                    condition: Binding {
                        if case .condition(let condition) = rule.wrappedValue { condition } else { shown }
                    } set: {
                        rule.wrappedValue = .condition($0)
                    },
                    libraries: libraries, service: service)
            case .group(let shown):
                PhotoRuleGroupForm<EmptyView, EmptyView>(
                    group: Binding {
                        if case .group(let group) = rule.wrappedValue { group } else { shown }
                    } set: {
                        rule.wrappedValue = .group($0)
                    },
                    libraries: libraries, service: service, leading: { EmptyView() }, trailing: { EmptyView() }
                )
                .navigationTitle("Group")
                .prismediaInlineNavigationTitle()
            }
        }

        private func add(_ rule: PhotoRule, opens: Bool) {
            withAnimation { group.rules.append(rule) }
            if opens { addedID = rule.id }
        }
    }

    #if DEBUG
        #Preview("Photo Rule Group") {
            @Previewable @State var group = PhotoRuleGroup()
            PhotosPreview { photos in
                PhotoRuleGroupForm(group: $group, libraries: PhotosPreviewLibrary.libraries, service: photos.service) {
                } trailing: {
                }
            }
        }
    #endif
#endif
