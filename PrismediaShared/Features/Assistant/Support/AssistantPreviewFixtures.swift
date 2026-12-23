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

        static let correction = AssistantDetailsEdit(
            addTags: ["Cozy"], removeTags: ["Drama"],
            changes: [
                AssistantDetailChange(field: PrismediaContractCodes.MetadataPatchField.title, before: "First Lihgt", after: "First Light"),
                AssistantDetailChange(field: PrismediaContractCodes.MetadataPatchField.dates, before: "2001-09-09", after: "2002-04"),
            ]
        )

        static let correctionProposal = AssistantProposal(
            id: UUID(uuidString: "00000000-0000-0000-0000-0000000000B1")!, summary: "Correct the details of “First Lihgt”",
            status: PrismediaContractCodes.AssistantProposalStatus.pending,
            targets: [.object(["title": .string("First Lihgt"), "detail": .string("Film")])],
            values: .object(["details": .object([
                "addTags": .array(correction.addTags.map(JSONValue.string)), "removeTags": .array(correction.removeTags.map(JSONValue.string)),
                "changes": .array(correction.changes.map {
                    .object(["field": .string($0.field), "before": $0.before.map(JSONValue.string) ?? .null, "after": .string($0.after)])
                }),
            ])]), result: nil, canUndo: false
        )

        static let stats = AssistantStats(
            from: "2026-11-24", to: "2026-12-23",
            current: AssistantStatsPeriod(viewingSeconds: 59_800, listeningSeconds: 3_840, readingSeconds: 10_800,
                top: PrismediaPreviewData.allEntities.prefix(4).enumerated().map { index, item in
                    AssistantStatsEntry(id: item.id, kind: item.kind.rawValue, title: item.title, seconds: 28_000 / Double(index + 1))
                }),
            before: AssistantStatsPeriod(viewingSeconds: 19_400, listeningSeconds: 3_840, readingSeconds: 0, top: [])
        )

        /// A recommendation, activity totals and a correction, as a current server returns them.
        static var libraryReplies: [AssistantMessage] {
            typealias Tool = PrismediaContractCodes.AssistantToolKind
            let titles = PrismediaPreviewData.videos
            let period: (AssistantStatsPeriod) -> JSONValue = { period in
                .object([
                    "viewingSeconds": .number(period.viewingSeconds), "listeningSeconds": .number(period.listeningSeconds),
                    "readingSeconds": .number(period.readingSeconds),
                    "top": .array(period.top.map {
                        .object(["id": .string($0.id.uuidString), "kind": .string($0.kind), "title": .string($0.title), "seconds": .number($0.seconds)])
                    }),
                ])
            }
            return [
                AssistantMessage(id: "browse", role: .assistant, parts: [
                    .tool(AssistantToolStep(id: "b1", tool: Tool.browseLibrary, state: .done, output: .array(titles.map {
                        .object(["id": .string($0.id.uuidString), "kind": .string($0.kind.rawValue), "title": .string($0.title)])
                    }))),
                    .text(id: "b", text: "Try [\(titles[0].title)](entity:\(titles[0].id)) tonight."),
                ]),
                AssistantMessage(id: "stats", role: .assistant, parts: [
                    .tool(AssistantToolStep(id: "s1", tool: Tool.readStats, state: .done, output: .object([
                        "from": .string(stats.from), "to": .string(stats.to), "current": period(stats.current),
                        "before": stats.before.map(period) ?? .null,
                    ]))),
                    .text(id: "s", text: "You watched for 16 h 37 min, about three times as much as the month before."),
                ]),
                AssistantMessage(id: "edit", role: .assistant, parts: [
                    .tool(AssistantToolStep(id: "e1", tool: Tool.editDetails, state: .done)),
                    .proposal(correctionProposal),
                ]),
            ]
        }

        static func session() -> AssistantSession {
            let session = AssistantSession()
            session.present(context: AssistantContext(entityID: episodeID, title: "Pocket Critters", positionSeconds: nil))
            return session
        }

        struct Service: AssistantServicing {
            func thumbnails(ids: [UUID]) async throws -> [EntityThumbnail] {
                PrismediaPreviewData.allEntities.filter { ids.contains($0.id) }
            }
            func searchContext(_ term: String, cursor: String?) async throws -> EntityListResponse { EntityListResponse(items: []) }
            func upload(_ url: URL, progress: @escaping @MainActor @Sendable (Double) -> Void) async throws -> AssistantUpload {
                throw CancellationError()
            }
            func discardUpload(_ id: UUID) async {}
            func status() async throws -> AssistantServerStatus {
                AssistantServerStatus(modelConfigured: true, providerName: "Local", model: "preview", indexedSubtitleTracks: 4)
            }
            func conversations() async throws -> [AssistantConversationSummary] { [] }
            func conversation(id: UUID) async throws -> AssistantConversationDetail {
                AssistantConversationDetail(id: id, model: nil, title: "Preview", messages: [])
            }
            func modelMenu() async throws -> AssistantModelMenu {
                AssistantModelMenu(options: [AssistantModelOption(providerId: UUID(), providerName: "Home server", model: "sample",
                    name: "Sample model", reasoningEfforts: [], promptPricePerMillion: nil, completionPricePerMillion: nil,
                    isDefault: true, usesChatGptPlan: false)])
            }
            func tasks() async throws -> [AssistantTaskSummary] {
                [AssistantTaskSummary(runId: UUID(), conversationId: UUID(), title: "Find a scene",
                    status: PrismediaContractCodes.AssistantRunStatus.paused, pendingApprovals: 1, modelCalls: 2,
                    maxModelCalls: 12, maxToolCalls: 24, steps: [])]
            }
            func transition(_ action: AssistantTaskAction, runID: UUID) async throws {}
            func decide(_ decision: AssistantDecision, proposalID: UUID) async throws -> AssistantProposal {
                throw CancellationError()
            }
            func usage() async throws -> AssistantUsageReport {
                let total = AssistantConsumption(calls: 4, planCalls: 2, automationCalls: 1, unpricedCalls: 0, estimatedUsd: 0.02)
                return AssistantUsageReport(today: total, month: total)
            }
            func monitors(showsNsfw: Bool) async throws -> [AssistantSeriesMonitor] { [] }
            func deleteConversation(id: UUID) async throws {}
            func send(conversationID: UUID?, text: String, context: [AssistantContext], showsNsfw: Bool,
                      model: AssistantModelChoice?, extended: Bool, attachments: [AssistantAttachment]) async throws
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
