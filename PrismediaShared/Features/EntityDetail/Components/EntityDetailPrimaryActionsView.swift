import SwiftUI

struct EntityDetailPrimaryActionsView: View {
    @Environment(\.artworkPalette) private var artworkPalette
    #if os(tvOS)
        @FocusState private var focusedActionID: EntityDetailActionID?
    #endif
    let actions: [EntityDetailAction]
    let horizontalPadding: CGFloat
    let loadingActionID: EntityDetailActionID?
    let isEnabled: (EntityDetailAction) -> Bool
    let accessibilityHint: (EntityDetailAction) -> String
    let onAction: (EntityDetailAction) -> Void
    var fillsRow = false

    var body: some View {
        if !actions.isEmpty {
            #if os(tvOS)
                HStack(spacing: PrismediaSpacing.section) {
                    actionButtons
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, horizontalPadding)
                .prismediaFocusSection()
                .defaultFocus($focusedActionID, defaultActionID)
                .task(id: defaultActionID) {
                    guard let defaultActionID else { return }
                    await Task.yield()
                    focusedActionID = defaultActionID
                }
            #else
                if fillsRow {
                    GlassEffectContainer(spacing: PrismediaSpacing.small) {
                        HStack(spacing: PrismediaSpacing.small) {
                            actionButtons
                        }
                    }
                    .padding(.horizontal, horizontalPadding)
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: PrismediaSpacing.medium) {
                            actionButtons
                        }
                        .padding(.horizontal, horizontalPadding)
                    }
                }
            #endif
        }
    }

    @ViewBuilder
    private var actionButtons: some View {
        ForEach(actions) { action in
            let isTinted = action.id == EntityDetailPrimaryActionPolicy.tintedActionID(in: actions)
            PrismediaButton(
                action.title,
                systemImage: action.systemImage,
                variant: isTinted ? .prominent : .standard,
                form: fillsRow ? (isTinted ? .fill : .compactIcon) : actionForm,
                primaryTint: isTinted ? primaryTint : nil,
                isLoading: action.id == loadingActionID
            ) {
                onAction(action)
            }
            .disabled(!isEnabled(action))
            #if os(tvOS)
                .frame(maxWidth: 520)
                .focused($focusedActionID, equals: action.id)
            #endif
            .accessibilityLabel(action.title)
            .accessibilityHint(accessibilityHint(action))
            .accessibilityIdentifier("entity-detail.action.\(action.id.rawValue)")
        }
    }

    private var primaryTint: Color {
        artworkPalette?.primary.color ?? PrismediaColor.accent
    }

    private var actionForm: PrismediaButtonForm {
        #if os(tvOS)
            .fill
        #else
            .automatic
        #endif
    }

    #if os(tvOS)
        private var defaultActionID: EntityDetailActionID? {
            actions.first(where: { $0.id == .play })?.id
                ?? actions.first(where: { $0.id == .resume })?.id
                ?? actions.first?.id
        }
    #endif
}

#if DEBUG
    #Preview("Entity Detail · Primary Action") {
        EntityDetailPrimaryActionsView(
            actions: [
                EntityDetailAction(
                    id: .resume,
                    title: "Resume",
                    systemImage: "play.fill",
                    isSelected: false,
                    isPrimary: true
                )
            ],
            horizontalPadding: PrismediaSpacing.extraLarge,
            loadingActionID: .resume,
            isEnabled: { _ in true },
            accessibilityHint: { _ in "Resumes playback" },
            onAction: { _ in }
        )
        .padding(.vertical, PrismediaSpacing.extraLarge)
        .preferredColorScheme(.dark)
    }
#endif
