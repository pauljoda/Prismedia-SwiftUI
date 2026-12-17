#if DEBUG
    import Foundation

    /// Supplies an isolated mock session to post-authentication UI tests without
    /// coupling feature smoke tests to keyboard or sign-in automation.
    enum PrismediaUITestBootstrap {
        static func session(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> AuthSession? {
            guard arguments.contains("-prismedia-ui-testing"),
                let serverValue = environment["PRISMEDIA_UI_TEST_SESSION_SERVER"],
                let serverURL = URL(string: serverValue),
                let token = environment["PRISMEDIA_UI_TEST_SESSION_TOKEN"],
                !token.isEmpty
            else { return nil }

            return AuthSession(
                serverURL: serverURL,
                accessToken: token,
                user: UserAccount(
                    // A real server answers with its own user, and a different one starts navigation over.
                    id: environment["PRISMEDIA_UI_TEST_SESSION_USER_ID"].flatMap(UUID.init(uuidString:))
                        ?? UUID(uuidString: "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa")!,
                    username: "test",
                    displayName: "Test User",
                    role: .admin,
                    allowNsfw: true,
                    canCreateLibraries: true
                )
            )
        }

        @MainActor
        static func router(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> PrismediaAppRouter? {
            guard arguments.contains("-prismedia-ui-testing") else { return nil }

            if environment["PRISMEDIA_UI_TEST_SEARCH"] == "1" {
                let router = PrismediaAppRouter(initialSearchSelected: true)
                router.searchText = environment["PRISMEDIA_UI_TEST_SEARCH_TEXT"] ?? ""
                return router
            }

            if let modeID = environment["PRISMEDIA_UI_TEST_MODE_ID"],
                let mode = ModeCatalog.all.first(where: { $0.id == modeID })
            {
                let destinationID = environment["PRISMEDIA_UI_TEST_DESTINATION_ID"]
                return PrismediaAppRouter(
                    initialMode: mode,
                    initialDestinationID: destinationID
                )
            }

            guard
                let idValue = environment["PRISMEDIA_UI_TEST_ENTITY_ID"],
                let entityID = UUID(uuidString: idValue),
                let kindValue = environment["PRISMEDIA_UI_TEST_ENTITY_KIND"]
            else { return nil }

            let kind = EntityKind(rawValue: kindValue)
            let mode: AppMode
            let destinationID: String
            switch kind {
            case .collection:
                #if os(tvOS)
                    // Exercise drill-in navigation without a dedicated Collections tab.
                    mode = ModeCatalog.video
                    destinationID = "movies"
                #else
                    mode = ModeCatalog.browse
                    destinationID = "collections"
                #endif
            case .movie:
                mode = ModeCatalog.video
                destinationID = "movies"
            case .video, .videoEpisode:
                mode = ModeCatalog.video
                destinationID = "videos"
            case .videoSeries, .videoSeason:
                mode = ModeCatalog.video
                destinationID = "series"
            case .book:
                mode = ModeCatalog.books
                destinationID = "books"
            case .gallery, .image:
                mode = ModeCatalog.images
                destinationID = "images"
            case .audioLibrary:
                mode = ModeCatalog.audio
                destinationID = "albums"
            case .musicArtist:
                mode = ModeCatalog.audio
                destinationID = "artists"
            case .audioTrack:
                mode = ModeCatalog.audio
                destinationID = "tracks"
            default:
                return nil
            }

            let router = PrismediaAppRouter(
                initialMode: mode,
                initialDestinationID: destinationID
            )
            let intent: EntityNavigationIntent =
                environment["PRISMEDIA_UI_TEST_START_VIDEO"] == "1"
                ? .playback
                : .detail
            router.setPath(
                [EntityLink(entityID: entityID, kind: kind, intent: intent)],
                for: destinationID
            )
            return router
        }

        static func startsVideoAutomatically(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Bool {
            arguments.contains("-prismedia-ui-testing")
                && environment["PRISMEDIA_UI_TEST_START_VIDEO"] == "1"
        }

        static func pausesVideoPlayback(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Bool {
            arguments.contains("-prismedia-ui-testing")
                && environment["PRISMEDIA_UI_TEST_AUTOPLAY"] == "0"
        }

        static func startsVideoInFullscreen(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Bool {
            arguments.contains("-prismedia-ui-testing")
                && environment["PRISMEDIA_UI_TEST_START_FULLSCREEN"] == "1"
        }

        static func videoSubtitleChoiceID(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> String? {
            guard arguments.contains("-prismedia-ui-testing"),
                let subtitleID = environment["PRISMEDIA_UI_TEST_SUBTITLE_ID"],
                !subtitleID.isEmpty
            else { return nil }

            return "sidecar-\(subtitleID)"
        }

        static func videoResumeSeconds(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Double? {
            guard arguments.contains("-prismedia-ui-testing"),
                let value = environment["PRISMEDIA_UI_TEST_VIDEO_RESUME_SECONDS"],
                let seconds = Double(value),
                seconds >= 0
            else { return nil }

            return seconds
        }

        static func videoControlsAutoHideDelay(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Duration? {
            guard arguments.contains("-prismedia-ui-testing"),
                let value = environment["PRISMEDIA_UI_TEST_VIDEO_CONTROLS_TIMEOUT"],
                let seconds = Double(value),
                seconds >= 0
            else { return nil }
            return .seconds(seconds)
        }

        static func videoScanSettleDelay(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Duration? {
            guard arguments.contains("-prismedia-ui-testing"),
                let value = environment["PRISMEDIA_UI_TEST_VIDEO_SCAN_SETTLE_SECONDS"],
                let seconds = Double(value),
                seconds >= 0
            else { return nil }
            return .seconds(seconds)
        }

        static func videoPlaybackEngine(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> VideoPlaybackEngine? {
            guard arguments.contains("-prismedia-ui-testing"),
                let value = environment["PRISMEDIA_UI_TEST_VIDEO_ENGINE"]
            else { return nil }
            return VideoPlaybackEngine(rawValue: value)
        }

        static func tvTabID(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> String? {
            guard arguments.contains("-prismedia-ui-testing"),
                let tabID = environment["PRISMEDIA_UI_TEST_TV_TAB_ID"],
                TVAppCatalog.tabs.contains(where: { $0.id == tabID })
            else { return nil }

            return tabID
        }

        #if os(tvOS)
            static func tvSettingsDestination(
                arguments: [String] = CommandLine.arguments,
                environment: [String: String] = ProcessInfo.processInfo.environment
            ) -> TVSettingsDestination? {
                guard arguments.contains("-prismedia-ui-testing"),
                    let value = environment["PRISMEDIA_UI_TEST_TV_SETTINGS_DESTINATION"]
                else { return nil }

                return TVSettingsDestination(rawValue: value)
            }
        #endif

        static func startsEntityDetailAtBottom(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Bool {
            arguments.contains("-prismedia-ui-testing")
                && environment["PRISMEDIA_UI_TEST_DETAIL_SCROLL_BOTTOM"] == "1"
        }

        static func presentsNowPlaying(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Bool {
            arguments.contains("-prismedia-ui-testing")
                && environment["PRISMEDIA_UI_TEST_SHOW_NOW_PLAYING"] == "1"
        }

        static func opensReader(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Bool {
            arguments.contains("-prismedia-ui-testing")
                && environment["PRISMEDIA_UI_TEST_OPEN_READER"] == "1"
        }

        static func hidesSidebar(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Bool {
            arguments.contains("-prismedia-ui-testing")
                && environment["PRISMEDIA_UI_TEST_HIDE_SIDEBAR"] == "1"
        }

        static func collapsesMiniPlayer(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Bool {
            arguments.contains("-prismedia-ui-testing")
                && environment["PRISMEDIA_UI_TEST_COLLAPSE_MINI_PLAYER"] == "1"
        }

        static func disablesDashboardHeroAutoAdvance(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Bool {
            arguments.contains("-prismedia-ui-testing")
                && environment["PRISMEDIA_UI_TEST_DISABLE_HERO_AUTO_ADVANCE"] == "1"
        }

        static func usesStep4AdministrationFixtures(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> Bool {
            arguments.contains("-prismedia-ui-testing")
                && environment["PRISMEDIA_UI_TEST_STEP4_FIXTURES"] == "1"
        }

        static func musicTracks(
            arguments: [String] = CommandLine.arguments,
            environment: [String: String] = ProcessInfo.processInfo.environment
        ) -> [MusicTrack] {
            guard arguments.contains("-prismedia-ui-testing") else { return [] }

            if let value = environment["PRISMEDIA_UI_TEST_MUSIC_TRACKS_JSON"],
                let data = value.data(using: .utf8),
                let tracks = try? JSONDecoder().decode([MusicTrack].self, from: data),
                !tracks.isEmpty
            {
                return tracks
            }

            guard
                let idValue = environment["PRISMEDIA_UI_TEST_MUSIC_TRACK_ID"],
                let id = UUID(uuidString: idValue),
                let title = environment["PRISMEDIA_UI_TEST_MUSIC_TRACK_TITLE"],
                !title.isEmpty
            else { return [] }

            return [MusicTrack(
                id: id,
                title: title,
                artist: environment["PRISMEDIA_UI_TEST_MUSIC_TRACK_ARTIST"],
                album: environment["PRISMEDIA_UI_TEST_MUSIC_TRACK_ALBUM"],
                artworkPath: environment["PRISMEDIA_UI_TEST_MUSIC_TRACK_ARTWORK_PATH"],
                duration: environment["PRISMEDIA_UI_TEST_MUSIC_TRACK_DURATION"].flatMap(Double.init)
            )]
        }
    }
#endif
