import SwiftUI

#if os(iOS) || os(macOS)
    struct ManualImportAssignments: View {
        @Environment(\.horizontalSizeClass) private var sizeClass
        @Environment(\.dynamicTypeSize) private var typeSize
        @State private var unassignedOnly = false
        let review: ManualImportReview
        let plan: ManualImportPlan
        @Binding var choices: [UUID: String]

        var body: some View {
            let visible = review.targets.filter { !unassignedOnly || choices[$0.id, default: ""].isEmpty }
            Section {
                if review.targets.count > 1 {
                    Toggle("Unassigned only", isOn: $unassignedOnly)
                }
                ForEach(visible) { target in
                    NavigationLink {
                        ManualImportFilePicker(
                            target: target, files: review.files, used: plan.used,
                            choice: Binding(
                                get: { choices[target.id, default: ""] },
                                set: { choices[target.id] = $0 }))
                    } label: {
                        row(target, path: choices[target.id, default: ""])
                    }
                }
                if visible.isEmpty {
                    Text(unassignedOnly ? "All items have a file. Turn off the filter to review them." : "No requested items.")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("\(plan.selections.count) of \(review.targets.count) mapped")
                    .monospacedDigit()
            } footer: {
                if !plan.conflicts.isEmpty {
                    Text("Each track needs a different file. Check the highlighted choices.")
                        .foregroundStyle(PrismediaColor.warning)
                } else if !plan.ready {
                    Text("Choose at least one file to import.")
                } else {
                    let selected = plan.used.count == 1 ? "1 file selected" : "\(plan.used.count) files selected"
                    Text("\(selected) · \(review.targets.count - plan.selections.count) unassigned")
                }
            }
        }

        private func row(_ target: ManualImportTarget, path: String) -> some View {
            let conflict = plan.conflicts.contains(path)
            let layout = sizeClass == .regular && !typeSize.isAccessibilitySize
                ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: PrismediaSpacing.medium))
                : AnyLayout(VStackLayout(alignment: .leading, spacing: PrismediaSpacing.small))
            return HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.medium) {
                Image(systemName: conflict ? "exclamationmark.triangle" : path.isEmpty ? "circle.dashed" : "checkmark.circle")
                    .foregroundStyle(conflict ? PrismediaColor.warning : PrismediaColor.textSecondary)
                    .accessibilityHidden(true)
                layout {
                    Text(target.label).font(.body.weight(.medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(path.isEmpty ? "Choose file" : path)
                        .font(.subheadline)
                        .foregroundStyle(conflict ? PrismediaColor.warning : PrismediaColor.textSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityValue(conflict ? "File already mapped to another track" : "")
            .padding(.vertical, PrismediaSpacing.extraSmall)
        }
    }
#endif
