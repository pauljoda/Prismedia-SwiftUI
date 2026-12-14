#if os(iOS)
    import SwiftUI

    /// Enters a number. An empty field is no number instead of a zero.
    struct PhotoRuleNumberField: View {
        @Binding var number: Double?

        var body: some View {
            TextField("0", value: $number, format: .number.precision(.fractionLength(0...2)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .accessibilityIdentifier("photos.rule.number")
        }
    }

    #if DEBUG
        #Preview("Photo Rule Number") {
            @Previewable @State var number: Double? = 1_920
            PhotosPreview { _ in
                Form { PhotoRuleNumberField(number: $number) }
            }
        }
    #endif
#endif
