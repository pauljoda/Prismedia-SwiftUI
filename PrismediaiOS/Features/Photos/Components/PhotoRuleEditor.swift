#if os(iOS)
    import SwiftUI

    /// Changes what one rule of a smart album asks for.
    struct PhotoRuleEditor: View {
        @Binding var condition: PhotoRuleCondition
        let libraries: [PhotoLibrary]
        let service: any PhotosServicing

        var body: some View {
            Form {
                if let field = condition.field {
                    Section {
                        Picker(field.title, selection: $condition.comparison) {
                            ForEach(field.operators, id: \.self) { Text($0.title(for: field)).tag($0) }
                        }
                        .accessibilityIdentifier("photos.rule.comparison")
                    }
                    if !condition.comparison.isComplete { Section { values(field) } }
                }
            }
            .navigationTitle(condition.field?.title ?? "")
            .prismediaInlineNavigationTitle()
        }

        @ViewBuilder
        private func values(_ field: PhotoRuleField) -> some View {
            switch field.input {
            case .tags:
                names {
                    PhotoTagPicker(service: service, excluded: Set(condition.value.texts), add: addName)
                } label: {
                    Label("Add Tag", systemImage: "plus")
                }
            case .people:
                names {
                    PhotoPersonPicker(service: service, excluded: Set(condition.value.texts), add: addName)
                } label: {
                    Label("Add Person", systemImage: "plus")
                }
            case .library:
                Picker("Library", selection: library) {
                    ForEach(libraries) { Text($0.label).tag(UUID?.some($0.id)) }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            case .text:
                TextField(condition.comparison.takesList ? "Separated by Commas" : field.title, text: text)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .accessibilityIdentifier("photos.rule.text")
            case .day:
                ForEach(condition.value.days.indices, id: \.self) { index in
                    DatePicker(
                        rangeTitle(index, else: "Day"),
                        selection: Binding {
                            condition.value.days[index].date
                        } set: {
                            set(LocalDateTime(date: $0).day, at: index)
                        }, displayedComponents: .date
                    )
                    .environment(\.timeZone, LocalDateTime.timeZone)
                }
            case .stars:
                ForEach(condition.value.numbers.indices, id: \.self) { index in
                    LabeledContent(rangeTitle(index, else: "Stars")) {
                        EntityDetailStarRatingControl(value: Int(condition.value.numbers[index]), isDisabled: false) {
                            if let stars = $0 { set(Double(stars), at: index) }
                        }
                    }
                }
            case .number(let unit, let size):
                ForEach(0..<(condition.comparison == .between ? 2 : 1), id: \.self) { index in
                    LabeledContent(rangeTitle(index, else: "Value")) {
                        HStack(spacing: PrismediaSpacing.extraSmall) {
                            PhotoRuleNumberField(number: number(at: index, size))
                            Text(unit).foregroundStyle(PrismediaColor.textSecondary)
                        }
                    }
                }
            case .flag:
                EmptyView()
            }
        }

        private func names(
            @ViewBuilder picker: @escaping () -> some View, @ViewBuilder label: () -> some View
        ) -> some View {
            Group {
                ForEach(condition.value.texts, id: \.self) { Text($0) }
                    .onDelete { offsets in
                        var names = condition.value.texts
                        names.remove(atOffsets: offsets)
                        condition.value = .texts(names)
                    }
                NavigationLink(destination: picker, label: label)
                    .accessibilityIdentifier("photos.rule.add-name")
            }
        }

        private func rangeTitle(_ index: Int, else title: LocalizedStringKey) -> LocalizedStringKey {
            condition.comparison != .between ? title : index == 0 ? "From" : "To"
        }

        private func addName(_ name: String) {
            condition.value = .texts(condition.value.texts + [name])
        }

        // MARK: - Values

        private var library: Binding<UUID?> {
            Binding {
                condition.value.texts.first.flatMap(UUID.init)
            } set: {
                condition.value = $0.map { .text($0.uuidString.lowercased()) } ?? .none
            }
        }

        private var text: Binding<String> {
            Binding {
                condition.value.texts.joined(separator: ", ")
            } set: { text in
                condition.value =
                    condition.comparison.takesList
                    ? .texts(text.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) })
                    : .text(text)
            }
        }

        /// - Parameter size: How much of what the server stores makes up one shown unit.
        private func number(at index: Int, _ size: Double) -> Binding<Double?> {
            Binding {
                let numbers = condition.value.numbers
                return numbers.indices.contains(index) ? numbers[index] / size : nil
            } set: { number in
                guard condition.comparison == .between else {
                    condition.value = number.map { .number(($0 * size).rounded()) } ?? .none
                    return
                }
                var numbers = condition.value.numbers
                guard let number else { return }
                // The other end starts out the same until it is entered too.
                while numbers.count < 2 { numbers.append((number * size).rounded()) }
                numbers[index] = (number * size).rounded()
                condition.value = .numbers(numbers)
            }
        }

        private func set(_ day: LocalDay, at index: Int) {
            var days = condition.value.days.map(\.wireValue)
            days[index] = day.wireValue
            condition.value = condition.comparison == .between ? .texts(days.sorted()) : .text(days[0])
        }

        private func set(_ stars: Double, at index: Int) {
            var numbers = condition.value.numbers
            numbers[index] = stars
            condition.value = condition.comparison == .between ? .numbers(numbers.sorted()) : .number(stars)
        }
    }

    #if DEBUG
        #Preview("Photo Rule Editor") {
            @Previewable @State var condition = PhotoRuleCondition(.takenAt)
            PhotosPreview { PhotoRuleEditor(condition: $condition, libraries: [], service: $0.service) }
        }
    #endif
#endif
