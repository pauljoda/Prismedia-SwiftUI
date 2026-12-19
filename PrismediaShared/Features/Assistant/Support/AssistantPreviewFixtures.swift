#if DEBUG
    import Foundation

    /// In-memory content for assistant previews.
    @MainActor
    enum AssistantPreviewFixtures {
        static let episodeID = UUID(uuidString: "00000000-0000-0000-0000-0000000000A1")!

        static let moment = AssistantMomentCandidate(
            entityId: episodeID, kind: PrismediaContractCodes.EntityKind.videoEpisode, title: "Pikachu's Fever",
            seriesId: nil, seriesTitle: "Pocket Critters", seasonNumber: 1, episodeNumber: 3, owned: true,
            confidence: PrismediaContractCodes.AssistantEvidenceConfidence.strong, bestMomentSeconds: 55,
            evidence: [
                AssistantEvidence(ref: "e1", kind: PrismediaContractCodes.AssistantEvidenceKind.subtitleCue, entityId: episodeID,
                    text: "He has a fever. We need Nurse Joy.", startSeconds: 60),
            ]
        )

        static let missingEpisode = AssistantProviderEpisode(
            seriesId: UUID(), seriesTitle: "Pocket Critters", seasonNumber: 2, episodeNumber: 7, title: "A Cold Snap",
            overview: "Pikachu catches a cold during a blizzard.", airDate: "1999-02-11", localEntityId: nil,
            request: AssistantProviderRequestTarget(kind: PrismediaContractCodes.RequestMediaKind.season, pluginId: "tmdb",
                namespace: "tmdbseason", value: "2")
        )

        static var reply: AssistantMessage {
            AssistantMessage(id: "reply", role: .assistant, parts: [
                .tool(AssistantToolStep(id: "t1", tool: PrismediaContractCodes.AssistantToolKind.searchMoments, state: .done,
                    input: .object(["terms": .array([.string("pikachu"), .string("fever")])]),
                    output: .object(["candidates": .array([])]))),
                .evidence(moment.evidence[0]),
                .text(id: "a", text: "That is **Pikachu's Fever** [e1]."),
            ])
        }

        static func session() -> AssistantSession {
            let session = AssistantSession()
            session.present(context: AssistantContext(entityID: episodeID, title: "Pocket Critters", positionSeconds: nil))
            return session
        }

        struct Service: AssistantServicing {
            func status() async throws -> AssistantServerStatus {
                AssistantServerStatus(modelConfigured: true, providerName: "Local", model: "preview", indexedSubtitleTracks: 4)
            }
            func conversations() async throws -> [AssistantConversationSummary] { [] }
            func conversation(id: UUID) async throws -> [AssistantMessage] { [reply] }
            func deleteConversation(id: UUID) async throws {}
            func send(conversationID: UUID?, text: String, context: AssistantContext?, showsNsfw: Bool) async throws
                -> AsyncThrowingStream<AssistantStreamChunk, Error> {
                AsyncThrowingStream { continuation in
                    continuation.yield(.textStart(id: "a"))
                    continuation.yield(.textDelta(id: "a", delta: "Nothing to show in a preview."))
                    continuation.finish()
                }
            }
            func resume(runID: UUID) async throws -> AsyncThrowingStream<AssistantStreamChunk, Error> {
                AsyncThrowingStream { $0.finish() }
            }
            func cancel(runID: UUID) async throws {}
            func requestWanted(entityID: UUID) async throws {}
        }
    }
#endif
