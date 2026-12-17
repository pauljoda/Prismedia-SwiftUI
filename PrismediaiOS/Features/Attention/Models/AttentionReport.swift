#if os(iOS)
    import Foundation

    /// Missing values indicate incomplete checks, distinct from an empty result.
    struct AttentionReport {
        let issues: [AttentionStorageIssue]?
        let work: AttentionWork?
        let unorganized: Int?
        let photos: PhotoReviewCounts?
        var checked = Date.now

        var unavailable: [String] {
            var labels = [String]()
            if issues == nil { labels.append(String(localized: "Storage")) }
            if work == nil { labels.append(String(localized: "Reviews")) }
            if unorganized == nil { labels.append(String(localized: "Organization")) }
            if photos == nil { labels.append(String(localized: "Photos")) }
            return labels
        }

        var hasReviews: Bool {
            guard let work else { return false }
            return [work.matches, work.identifyErrors, work.manualImports, work.failedDownloads]
                .contains { $0.count > 0 }
        }

        var hasCleanup: Bool {
            (unorganized ?? 0) > 0 || (photos?[.duplicates] ?? 0) > 0 || (photos?[.untagged] ?? 0) > 0
        }

        var hasWarnings: Bool { issues?.isEmpty == false || !unavailable.isEmpty }
    }
#endif
