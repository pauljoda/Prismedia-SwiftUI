import SwiftUI

struct PrismediaButton: View {
    let title: String
    let systemImage: String?
    let variant: PrismediaButtonVariant
    let form: PrismediaButtonForm
    let primaryTint: Color?
    let isLoading: Bool
    let loadingTitle: String?
    let action: () -> Void
    private let menuContent: (() -> AnyView)?

    init(
        _ title: String,
        systemImage: String? = nil,
        variant: PrismediaButtonVariant = .standard,
        form: PrismediaButtonForm = .automatic,
        primaryTint: Color? = nil,
        isLoading: Bool = false,
        loadingTitle: String? = nil,
        action: @escaping () -> Void
    ) {
        precondition(
            !form.requiresSystemImage || systemImage != nil,
            "An icon-only button requires a system image."
        )
        self.title = title
        self.systemImage = systemImage
        self.variant = variant
        self.form = form
        self.primaryTint = primaryTint
        self.isLoading = isLoading
        self.loadingTitle = loadingTitle
        self.action = action
        menuContent = nil
    }

    init<MenuContent: View>(
        _ title: String,
        systemImage: String,
        variant: PrismediaButtonVariant = .standard,
        form: PrismediaButtonForm = .automatic,
        primaryTint: Color? = nil,
        @ViewBuilder menuContent: @escaping () -> MenuContent
    ) {
        precondition(
            !form.requiresSystemImage || !systemImage.isEmpty,
            "An icon-only menu requires a system image."
        )
        self.title = title
        self.systemImage = systemImage
        self.variant = variant
        self.form = form
        self.primaryTint = primaryTint
        isLoading = false
        loadingTitle = nil
        action = {}
        self.menuContent = { AnyView(menuContent()) }
    }

    var body: some View {
        styledButton
            .disabled(isLoading)
            .accessibilityLabel(title)
            .accessibilityValue(isLoading ? "In progress" : "")
            .help(title)
    }

    @ViewBuilder
    private var styledButton: some View {
        switch variant {
        case .standard:
            standardGlassButton
        case .prominent:
            if let primaryTint {
                configuredButton
                    .buttonStyle(.glassProminent)
                    .tint(primaryTint)
                    .foregroundStyle(PrismediaColor.onAccent)
            } else {
                standardGlassButton
            }
        case .destructive:
            standardGlassButton
                .foregroundStyle(PrismediaColor.destructive)
        }
    }

    private var standardGlassButton: some View {
        configuredButton
            .buttonStyle(.glass)
    }

    private var configuredButton: some View {
        button
            .buttonBorderShape(form.buttonBorderShape)
    }

    @ViewBuilder
    private var button: some View {
        if let menuContent {
            Menu {
                menuContent()
            } label: {
                paddedButtonLabel
            }
        } else {
            Button(role: variant.buttonRole, action: action) {
                paddedButtonLabel
            }
        }
    }

    private var paddedButtonLabel: some View {
        buttonLabel
            .padding(.horizontal, form == .splitLabel || form == .actionIcon ? 0 : PrismediaSpacing.small)
            .padding(
                .vertical,
                form == .compactIcon
                    ? PrismediaSpacing.small
                    : PrismediaSpacing.extraSmall
            )
    }

    @ViewBuilder
    private var buttonLabel: some View {
        switch form {
        case .automatic:
            standardLabel
        case .fill:
            standardLabel
                .font(.headline.weight(.bold))
                .multilineTextAlignment(.center)
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity)
        case .inlineAction:
            standardLabel
                .font(PrismediaTypography.cardTitle)
                .fixedSize(horizontal: false, vertical: true)
        case .splitLabel:
            standardLabel
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, minHeight: PrismediaLayout.splitLabelHeight)
        case .fillIcon:
            compactIconLabel
                .font(.headline.weight(.bold))
                .frame(maxWidth: .infinity)
        case .actionIcon:
            compactIconLabel
                .font(.body.weight(.medium))
                .frame(minWidth: PrismediaLayout.actionIconLabelSide, minHeight: PrismediaLayout.actionIconLabelSide)
        case .compactIcon:
            compactIconLabel
        }
    }

    private var standardLabel: some View {
        Group {
            if isLoading {
                if let loadingTitle {
                    HStack(spacing: PrismediaSpacing.small) {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityHidden(true)
                        Text(loadingTitle)
                    }
                } else {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityHidden(true)
                }
            } else if let systemImage {
                if form == .fill {
                    HStack(alignment: .firstTextBaseline, spacing: PrismediaSpacing.small) {
                        Image(systemName: systemImage).accessibilityHidden(true)
                        Text(title)
                            .lineLimit(nil)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Label(title, systemImage: systemImage)
                }
            } else {
                Text(title)
            }
        }
    }

    @ViewBuilder
    private var compactIconLabel: some View {
        if isLoading {
            ProgressView()
                .controlSize(.small)
                .accessibilityHidden(true)
        } else if let systemImage {
            Label(title, systemImage: systemImage)
                .labelStyle(.iconOnly)
        }
    }
}

#if DEBUG
    #Preview("Prismedia Buttons") {
        ZStack {
            PrismediaBackdrop()

            VStack(spacing: PrismediaSpacing.large) {
                PrismediaButton("Standard", systemImage: "sparkles") {}

                PrismediaButton(
                    "Continue",
                    systemImage: "arrow.right",
                    variant: .prominent,
                    form: .fill,
                    primaryTint: PrismediaColor.accent
                ) {}

                PrismediaButton(
                    "Remove",
                    systemImage: "trash",
                    variant: .destructive
                ) {}

                PrismediaButton(
                    "Reader settings",
                    systemImage: "ellipsis",
                    form: .compactIcon
                ) {}

                PrismediaButton(
                    "Continue Reading",
                    systemImage: "book.fill",
                    form: .fillIcon
                ) {}

                PrismediaButton(
                    "Signing In",
                    variant: .prominent,
                    form: .fill,
                    isLoading: true
                ) {}
            }
            .padding(PrismediaSpacing.extraLarge)
        }
        .preferredColorScheme(.dark)
    }

    #Preview("Prismedia Buttons · Accessibility") {
        PrismediaButton(
            "Continue with a deliberately long action title",
            systemImage: "arrow.right",
            variant: .prominent,
            form: .fill
        ) {}
        .padding(PrismediaSpacing.extraLarge)
        .environment(\.dynamicTypeSize, .accessibility4)
        .preferredColorScheme(.dark)
    }

    #Preview("Prismedia Buttons · Stable Side by Side") {
        ZStack {
            PrismediaBackdrop()
            HStack(spacing: PrismediaSpacing.small) {
                PrismediaButton("Replace Files", systemImage: "doc.badge.plus", form: .fill) {}
                PrismediaButton("Remove All", systemImage: "xmark", form: .fill) {}
            }
            .padding(PrismediaSpacing.extraLarge)
        }
        .frame(width: 390)
        .preferredColorScheme(.dark)
    }
#endif
