import Foundation
import Observation
import SwiftUI

@Observable
@MainActor
final class MusicMiniPlayerVisibility {
    private var suppressingSurfaceIDs: Set<UUID> = []
    private var isHiddenByUser = false

    /// Regular width only: the bar collapsed to floating artwork in a bottom corner.
    var isCollapsed = false
    var collapsedEdge = HorizontalEdge.trailing

    var isSuppressed: Bool {
        isHiddenByUser || !suppressingSurfaceIDs.isEmpty
    }

    func shows(_ track: MusicTrack?) -> Bool {
        track != nil && !isSuppressed
    }

    func suppress(id: UUID) {
        suppressingSurfaceIDs.insert(id)
    }

    func restore(id: UUID) {
        suppressingSurfaceIDs.remove(id)
    }

    func hideByUser() {
        isHiddenByUser = true
    }

    func revealForPlaybackActivity() {
        isHiddenByUser = false
    }
}
