#if os(iOS)
import Foundation

enum DetailMetadataAction {
    case edit(EntityDetailEditPresentation)
    case identify(IdentifyEntryPresentation)
}
#endif
