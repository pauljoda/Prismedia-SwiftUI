import XCTest

@testable import PrismediaCore

final class AdministrativeSettingsCatalogTests: XCTestCase {
    func testSearchMatchesOnlyLabelsDescriptionsAndKeysWithoutReadingConfiguredValues() throws {
        let data = Data("""
            {"groups":[{"key":"scan","label":"Scanner","description":"Catalog","order":1,"settings":[
              {"key":"scan.location","groupKey":"scan","label":"Folder","description":"Where to look","type":"string",
               "value":"private-folder","defaultValue":"","isDefault":false,"order":1,"options":[]},
              {"key":"scan.interval","groupKey":"scan","label":"Frequency","description":"Minutes between checks","type":"integer",
               "value":10,"defaultValue":10,"isDefault":true,"order":2,"options":[]}
            ]}]}
            """.utf8)
        let catalog = try JSONDecoder().decode(AdministrativeSettingsCatalog.self, from: data)
        let section = try XCTUnwrap(AdministrativeSettingsSectionCatalog.sections(for: catalog).first { !$0.groups.isEmpty })
        XCTAssertEqual(section.matchingGroups("  MINUTES ").first?.settings.map(\.label), ["Frequency"])
        XCTAssertEqual(section.matchingGroups("scan.location").first?.settings.map(\.label), ["Folder"])
        XCTAssertTrue(section.matchingGroups("private-folder").isEmpty)
        XCTAssertEqual(section.matchingGroups("no match", keeping: ["scan.location"]).first?.settings.map(\.label), ["Folder"])
        XCTAssertEqual(section.matchingGroups("minutes", keeping: ["scan.location"]).first?.settings.count, 2)
        XCTAssertTrue(section.matchingGroups("no match").isEmpty)
        XCTAssertEqual(section.matchingGroups("Scanner").first?.settings.count, 2)
    }

    @MainActor
    func testSupportingReadFailuresDoNotDiscardSettingsAndCanRetryIndependently() async {
        let session = AdministrativeSettingsLoadSession()
        await session.load(service: AdministrativePreviewService(cacheUnavailable: true, pluginsUnavailable: true))
        XCTAssertTrue(session.catalog.isReady)
        XCTAssertFalse(session.catalog.items.isEmpty)
        XCTAssertNotNil(session.cache.errorMessage)
        XCTAssertNotNil(session.plugins.errorMessage)

        await session.loadCache(service: AdministrativePreviewService())
        XCTAssertTrue(session.cache.isReady)
        XCTAssertNotNil(session.plugins.errorMessage)
        XCTAssertTrue(session.catalog.isReady)
        await session.loadPlugins(service: AdministrativePreviewService())
        XCTAssertTrue(session.plugins.isReady)
    }

    @MainActor
    func testCatalogRefreshFailureRetainsCategoriesUntilSuccessfulRetry() async {
        let session = AdministrativeSettingsLoadSession()
        await session.load(service: AdministrativePreviewService())
        let groups = session.catalog.items.first?.groups
        await session.loadCatalog(service: AdministrativePreviewService(settingsUnavailable: true))
        XCTAssertEqual(session.catalog.items.first?.groups, groups)
        XCTAssertFalse(session.catalog.isReady)
        XCTAssertNotNil(session.catalog.errorMessage)
        XCTAssertTrue(session.cache.isReady)
        await session.loadCatalog(service: AdministrativePreviewService())
        XCTAssertTrue(session.catalog.isReady)
        XCTAssertNil(session.catalog.errorMessage)
    }

    @MainActor
    func testAcknowledgedSettingRemainsVisibleWhenFollowUpRefreshFails() async throws {
        let session = AdministrativeSettingsLoadSession()
        await session.load(service: AdministrativePreviewService())
        let confirmed = try JSONDecoder().decode(
            AdministrativeSetting.self,
            from: Data(
                #"{"key":"scan.intervalMinutes","groupKey":"library","label":"Scan interval","description":"Updated by server","type":"integer","value":90,"defaultValue":60,"isDefault":false,"order":0,"options":[]}"#
                    .utf8))
        session.accept(confirmed)
        await session.loadCatalog(service: AdministrativePreviewService(settingsUnavailable: true))
        XCTAssertEqual(session.catalog.items.first?.groups.first?.settings.first, confirmed)
        XCTAssertNotNil(session.catalog.errorMessage)
    }

    func testDecodesStringListsAndSettingConstraints() throws {
        let data = Data(
            #"{"groups":[{"key":"subtitles","label":"Subtitles","description":"Caption defaults","order":1,"settings":[{"key":"subtitles.preferredLanguages","groupKey":"subtitles","label":"Preferred languages","description":"Language priority","type":"stringList","value":["en","eng"],"defaultValue":["en"],"isDefault":false,"order":1,"constraints":{"minItems":1,"maxItems":3},"options":[],"inputKind":null,"applyHint":null}]}]}"#
                .utf8
        )

        let catalog = try JSONDecoder().decode(AdministrativeSettingsCatalog.self, from: data)
        let setting = try XCTUnwrap(catalog.groups.first?.settings.first)

        XCTAssertEqual(setting.value, .stringList(["en", "eng"]))
        XCTAssertEqual(setting.value.stringListValue, ["en", "eng"])
        XCTAssertEqual(setting.constraints?.minItems, 1)
        XCTAssertEqual(setting.constraints?.maxItems, 3)
        XCTAssertEqual(setting.controlKind, .stringList)
    }

    func testDecodesNumericConstraintsAndSelectControl() throws {
        let data = Data(
            #"{"key":"subtitles.style","groupKey":"subtitles","label":"Style","description":"Caption style","type":"select","value":"outline","defaultValue":"stylized","isDefault":false,"order":1,"constraints":{"min":0.5,"max":2,"step":0.05},"options":[{"value":"outline","label":"Outline","description":null}],"inputKind":null,"applyHint":null}"#
                .utf8
        )

        let setting = try JSONDecoder().decode(AdministrativeSetting.self, from: data)

        XCTAssertEqual(setting.constraints?.minimum, 0.5)
        XCTAssertEqual(setting.constraints?.maximum, 2)
        XCTAssertEqual(setting.constraints?.step, 0.05)
        XCTAssertEqual(setting.controlKind, .select)
        XCTAssertEqual(setting.value.stringValue, "outline")
    }

    func testDecodesWeightedSubtitleTermsAsAnEditableControl() throws {
        let data = Data(
            #"{"key":"subtitles.preferredLanguages","groupKey":"subtitles","label":"Preferred subtitle terms","description":"Matching terms add their weights.","type":"weightedTermList","value":[{"term":"Forced","weight":80},{"term":"English","weight":55}],"defaultValue":[{"term":"English","weight":100}],"isDefault":false,"order":20,"constraints":{"min":1,"max":100,"step":1,"minItems":0,"maxItems":32},"options":[],"inputKind":null,"applyHint":null}"#
                .utf8
        )

        let setting = try JSONDecoder().decode(AdministrativeSetting.self, from: data)

        XCTAssertEqual(
            setting.value.weightedTermListValue,
            [
                SubtitlePreferenceTerm(term: "Forced", weight: 80),
                SubtitlePreferenceTerm(term: "English", weight: 55),
            ]
        )
        XCTAssertEqual(setting.controlKind, .weightedTermList)
    }

    func testDecodesStringMapProviderDefaults() throws {
        let data = Data(
            #"{"key":"identify.defaultProviders","groupKey":"identify","label":"Default metadata providers","description":"Provider defaults by kind.","type":"stringMap","value":{"movie":"tmdb","book":"openlibrary"},"defaultValue":{},"isDefault":false,"order":10,"constraints":null,"options":[],"inputKind":null,"applyHint":null}"#
                .utf8
        )

        let setting = try JSONDecoder().decode(AdministrativeSetting.self, from: data)

        XCTAssertEqual(
            setting.value.stringMapValue,
            ["movie": "tmdb", "book": "openlibrary"]
        )
        XCTAssertEqual(setting.controlKind, .providerDefaults)
    }

    func testAutoIdentifyKindsUseTheFixedNativeSelectionCatalog() throws {
        let setting = try decodeSetting(
            key: "autoIdentify.entityKinds",
            value: #"["video","book"]"#
        )

        let options = AdministrativeStringListOptionCatalog.options(for: setting, plugins: [])

        XCTAssertEqual(options.map(\.value), ["video", "gallery", "image", "audio", "book", "comic"])
        XCTAssertEqual(options.map(\.label), ["Videos", "Galleries", "Images", "Audio", "Books", "Comics"])
    }

    func testAutoIdentifyProviderOptionsIncludeOnlyInstalledEnabledPlugins() throws {
        let setting = try decodeSetting(
            key: "autoIdentify.providers",
            value: #"["tmdb"]"#
        )
        let plugins = [
            plugin(id: "disabled", name: "Disabled", installed: true, enabled: false),
            plugin(id: "missing", name: "Missing", installed: false, enabled: true),
            plugin(id: "tmdb", name: "The Movie Database", installed: true, enabled: true),
        ]

        let options = AdministrativeStringListOptionCatalog.options(for: setting, plugins: plugins)

        XCTAssertEqual(options.map(\.value), ["tmdb"])
        XCTAssertEqual(options.map(\.label), ["The Movie Database"])
    }

    func testAutoIdentifyProviderOptionsExcludeNsfwPluginsWhenContentIsHidden() throws {
        let setting = try decodeSetting(
            key: "autoIdentify.providers",
            value: #"["adult","tmdb"]"#
        )
        let plugins = [
            plugin(id: "adult", name: "Adult Provider", installed: true, enabled: true, isNsfw: true),
            plugin(id: "tmdb", name: "The Movie Database", installed: true, enabled: true),
        ]

        let hiddenOptions = AdministrativeStringListOptionCatalog.options(
            for: setting,
            plugins: plugins,
            hidesNsfw: true
        )
        let visibleOptions = AdministrativeStringListOptionCatalog.options(
            for: setting,
            plugins: plugins,
            hidesNsfw: false
        )

        XCTAssertEqual(hiddenOptions.map(\.value), ["tmdb"])
        XCTAssertEqual(visibleOptions.map(\.value), ["adult", "tmdb"])
        XCTAssertEqual(
            AdministrativeStringListOptionCatalog.selectedValues(for: setting, options: hiddenOptions),
            ["tmdb"]
        )
        XCTAssertEqual(
            AdministrativeStringListOptionCatalog.selectedValues(for: setting, options: visibleOptions),
            ["adult", "tmdb"]
        )
    }

    private func decodeSetting(key: String, value: String) throws -> AdministrativeSetting {
        let data = Data(
            """
            {"key":"\(key)","groupKey":"autoIdentify","label":"Selection","description":"Description","type":"stringList","value":\(value),"defaultValue":[],"isDefault":false,"order":1,"constraints":null,"options":[],"inputKind":null,"applyHint":null}
            """.utf8
        )
        return try JSONDecoder().decode(AdministrativeSetting.self, from: data)
    }

    private func plugin(
        id: String,
        name: String,
        installed: Bool,
        enabled: Bool,
        isNsfw: Bool = false
    ) -> AdministrativePlugin {
        AdministrativePlugin(
            id: id,
            name: name,
            version: "1.0.0",
            installed: installed,
            enabled: enabled,
            isNsfw: isNsfw,
            supports: [],
            missingAuthKeys: [],
            updateAvailable: false,
            availableVersion: nil
        )
    }
}
