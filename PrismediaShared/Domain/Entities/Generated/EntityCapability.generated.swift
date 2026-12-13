// AUTO-GENERATED from Prismedia's backend capability manifest.
// Do not edit by hand. Run `python3 Scripts/generate-entity-capabilities.py`.

import Foundation

/// Discriminated capability envelope. Unknown kinds remain available as raw
/// JSON so a newer server does not make the entire detail document unreadable.
public enum EntityCapability: Decodable, Hashable, Sendable {
    case acquisitionAttribution(EntityAcquisitionAttributionCapability)
    case bookMetadata(EntityBookMetadataCapability)
    case classification(EntityClassificationCapability)
    case collectionConfiguration(EntityCollectionConfigurationCapability)
    case comicInstallmentMetadata(EntityComicInstallmentMetadataCapability)
    case consumption(EntityConsumptionCapability)
    case coverSelection(EntityCoverSelectionCapability)
    case credits(EntityCreditsCapability)
    case dates(EntityItemsCapability<EntityDate>)
    case description(EntityDescriptionCapability)
    case embeddedAudioMetadata(EntityEmbeddedAudioMetadataCapability)
    case externalLibraryProvenance(EntityExternalLibraryProvenanceCapability)
    case fileManagement(EntityFileManagementCapability)
    case files(EntityItemsCapability<EntityFile>)
    case fingerprints(EntityItemsCapability<EntityFingerprint>)
    case flags(EntityFlagsCapability)
    case galleryMetadata(EntityGalleryMetadataCapability)
    case images(EntityImagesCapability)
    case lifetime(EntityLifetimeCapability)
    case links(EntityLinksCapability)
    case markers(EntityItemsCapability<EntityMarker>)
    case orderedSequence(EntityOrderedSequenceCapability)
    case pageSequence(EntityPageSequenceCapability)
    case personProfile(EntityPersonProfileCapability)
    case photoMetadata(EntityPhotoMetadataCapability)
    case playableAudio(EntityPlayableAudioCapability)
    case playableVideo(EntityPlayableVideoCapability)
    case position(EntityItemsCapability<EntityPosition>)
    case progress(EntityProgressCapability)
    case providerIdentity(EntityProviderIdentityCapability)
    case rating(EntityRatingCapability)
    case seriesMetadata(EntitySeriesMetadataCapability)
    case source(EntityItemsCapability<EntitySource>)
    case stats(EntityItemsCapability<EntityStat>)
    case subtitles(EntitySubtitlesCapability)
    case tagPolicy(EntityTagPolicyCapability)
    case technical(EntityTechnicalCapability)
    case unknown(UnknownEntityCapability)

    private struct KindEnvelope: Decodable {
        let kind: EntityCapabilityKind
    }

    public init(from decoder: Decoder) throws {
        let kind = try KindEnvelope(from: decoder).kind

        switch kind {
        case .acquisitionAttribution: self = .acquisitionAttribution(try EntityAcquisitionAttributionCapability(from: decoder))
        case .bookMetadata: self = .bookMetadata(try EntityBookMetadataCapability(from: decoder))
        case .classification: self = .classification(try EntityClassificationCapability(from: decoder))
        case .collectionConfiguration: self = .collectionConfiguration(try EntityCollectionConfigurationCapability(from: decoder))
        case .comicInstallmentMetadata: self = .comicInstallmentMetadata(try EntityComicInstallmentMetadataCapability(from: decoder))
        case .consumption: self = .consumption(try EntityConsumptionCapability(from: decoder))
        case .coverSelection: self = .coverSelection(try EntityCoverSelectionCapability(from: decoder))
        case .credits: self = .credits(try EntityCreditsCapability(from: decoder))
        case .dates: self = .dates(try EntityItemsCapability<EntityDate>(from: decoder))
        case .description: self = .description(try EntityDescriptionCapability(from: decoder))
        case .embeddedAudioMetadata: self = .embeddedAudioMetadata(try EntityEmbeddedAudioMetadataCapability(from: decoder))
        case .externalLibraryProvenance: self = .externalLibraryProvenance(try EntityExternalLibraryProvenanceCapability(from: decoder))
        case .fileManagement: self = .fileManagement(try EntityFileManagementCapability(from: decoder))
        case .files: self = .files(try EntityItemsCapability<EntityFile>(from: decoder))
        case .fingerprints: self = .fingerprints(try EntityItemsCapability<EntityFingerprint>(from: decoder))
        case .flags: self = .flags(try EntityFlagsCapability(from: decoder))
        case .galleryMetadata: self = .galleryMetadata(try EntityGalleryMetadataCapability(from: decoder))
        case .images: self = .images(try EntityImagesCapability(from: decoder))
        case .lifetime: self = .lifetime(try EntityLifetimeCapability(from: decoder))
        case .links: self = .links(try EntityLinksCapability(from: decoder))
        case .markers: self = .markers(try EntityItemsCapability<EntityMarker>(from: decoder))
        case .orderedSequence: self = .orderedSequence(try EntityOrderedSequenceCapability(from: decoder))
        case .pageSequence: self = .pageSequence(try EntityPageSequenceCapability(from: decoder))
        case .personProfile: self = .personProfile(try EntityPersonProfileCapability(from: decoder))
        case .photoMetadata: self = .photoMetadata(try EntityPhotoMetadataCapability(from: decoder))
        case .playableAudio: self = .playableAudio(try EntityPlayableAudioCapability(from: decoder))
        case .playableVideo: self = .playableVideo(try EntityPlayableVideoCapability(from: decoder))
        case .position: self = .position(try EntityItemsCapability<EntityPosition>(from: decoder))
        case .progress: self = .progress(try EntityProgressCapability(from: decoder))
        case .providerIdentity: self = .providerIdentity(try EntityProviderIdentityCapability(from: decoder))
        case .rating: self = .rating(try EntityRatingCapability(from: decoder))
        case .seriesMetadata: self = .seriesMetadata(try EntitySeriesMetadataCapability(from: decoder))
        case .source: self = .source(try EntityItemsCapability<EntitySource>(from: decoder))
        case .stats: self = .stats(try EntityItemsCapability<EntityStat>(from: decoder))
        case .subtitles: self = .subtitles(try EntitySubtitlesCapability(from: decoder))
        case .tagPolicy: self = .tagPolicy(try EntityTagPolicyCapability(from: decoder))
        case .technical: self = .technical(try EntityTechnicalCapability(from: decoder))
        default: self = .unknown(try UnknownEntityCapability(from: decoder))
        }
    }

    /// Manifest-backed discriminator for matching and mutation ownership.
    public var kind: EntityCapabilityKind {
        switch self {
        case .acquisitionAttribution: .acquisitionAttribution
        case .bookMetadata: .bookMetadata
        case .classification: .classification
        case .collectionConfiguration: .collectionConfiguration
        case .comicInstallmentMetadata: .comicInstallmentMetadata
        case .consumption: .consumption
        case .coverSelection: .coverSelection
        case .credits: .credits
        case .dates: .dates
        case .description: .description
        case .embeddedAudioMetadata: .embeddedAudioMetadata
        case .externalLibraryProvenance: .externalLibraryProvenance
        case .fileManagement: .fileManagement
        case .files: .files
        case .fingerprints: .fingerprints
        case .flags: .flags
        case .galleryMetadata: .galleryMetadata
        case .images: .images
        case .lifetime: .lifetime
        case .links: .links
        case .markers: .markers
        case .orderedSequence: .orderedSequence
        case .pageSequence: .pageSequence
        case .personProfile: .personProfile
        case .photoMetadata: .photoMetadata
        case .playableAudio: .playableAudio
        case .playableVideo: .playableVideo
        case .position: .position
        case .progress: .progress
        case .providerIdentity: .providerIdentity
        case .rating: .rating
        case .seriesMetadata: .seriesMetadata
        case .source: .source
        case .stats: .stats
        case .subtitles: .subtitles
        case .tagPolicy: .tagPolicy
        case .technical: .technical
        case .unknown(let value): EntityCapabilityKind(rawValue: value.kind)
        }
    }

    /// Concrete payload used by EntityDetail's generic typed accessor.
    public var payload: Any {
        switch self {
        case .acquisitionAttribution(let value): value
        case .bookMetadata(let value): value
        case .classification(let value): value
        case .collectionConfiguration(let value): value
        case .comicInstallmentMetadata(let value): value
        case .consumption(let value): value
        case .coverSelection(let value): value
        case .credits(let value): value
        case .dates(let value): value
        case .description(let value): value
        case .embeddedAudioMetadata(let value): value
        case .externalLibraryProvenance(let value): value
        case .fileManagement(let value): value
        case .files(let value): value
        case .fingerprints(let value): value
        case .flags(let value): value
        case .galleryMetadata(let value): value
        case .images(let value): value
        case .lifetime(let value): value
        case .links(let value): value
        case .markers(let value): value
        case .orderedSequence(let value): value
        case .pageSequence(let value): value
        case .personProfile(let value): value
        case .photoMetadata(let value): value
        case .playableAudio(let value): value
        case .playableVideo(let value): value
        case .position(let value): value
        case .progress(let value): value
        case .providerIdentity(let value): value
        case .rating(let value): value
        case .seriesMetadata(let value): value
        case .source(let value): value
        case .stats(let value): value
        case .subtitles(let value): value
        case .tagPolicy(let value): value
        case .technical(let value): value
        case .unknown(let value): value
        }
    }
}
