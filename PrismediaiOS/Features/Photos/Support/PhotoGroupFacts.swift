import Foundation

/// What sets the photos of a group apart.
enum PhotoGroupFacts {
    private static let unknown = "—"

    /// Facts about shots of one scene.
    static func shot(_ member: PhotoGroupMember, among members: [PhotoGroupMember]) -> [PhotoGroupFact] {
        [
            fact(String(localized: "Sharpness"), of: member, among: members, score: { Double($0.sharpness ?? 0) }) {
                $0.sharpness?.formatted()
            },
            fact(String(localized: "Time"), of: member) { $0.takenAt?.formatted(date: .omitted, time: .standard) },
            fact(String(localized: "Size"), of: member, value: size),
            fact(String(localized: "Rating"), of: member, among: members, score: { Double($0.photo.rating ?? 0) }) {
                $0.photo.rating?.formatted()
            },
        ]
    }

    /// Facts about copies of one photo.
    static func copy(_ member: PhotoGroupMember, among members: [PhotoGroupMember]) -> [PhotoGroupFact] {
        [
            fact(
                String(localized: "Pixels"), of: member, among: members,
                score: { Double(($0.width ?? 0) * ($0.height ?? 0)) }
            ) { member in
                guard let width = member.width, let height = member.height else { return nil }
                return "\(width) × \(height)"
            },
            fact(
                String(localized: "Size"), of: member, among: members, score: { Double($0.sizeBytes ?? 0) }, value: size
            ),
            fact(String(localized: "Date"), of: member, among: members, score: { $0.takenAt == nil ? 0 : 1 }) {
                ($0.takenAt?.day).map(PhotoDateText.date)
            },
            fact(String(localized: "Place"), of: member, among: members, score: { $0.hasPlace ? 1 : 0 }) {
                $0.hasPlace ? String(localized: "Yes") : nil
            },
            fact(String(localized: "Tags"), of: member, among: members, score: { Double($0.tagCount) }) {
                $0.tagCount.formatted()
            },
            fact(String(localized: "Folder"), of: member) { $0.folder },
        ]
    }

    /// Names a group, such as "3 Shots in 4 Seconds".
    static func title(of members: [PhotoGroupMember], areCopies: Bool) -> String {
        if areCopies { return String(localized: "\(members.count) Copies") }
        let times = members.compactMap(\.takenAt)
        guard let first = times.min(), let last = times.max() else {
            return String(localized: "\(members.count) Shots")
        }
        let seconds = Int(last.date.timeIntervalSince(first.date))
        guard seconds > 0 else { return String(localized: "\(members.count) Shots in the Same Second") }
        return String(
            localized: "\(members.count) Shots in \(Duration.seconds(seconds).formatted(.units(width: .abbreviated)))")
    }

    private static func size(_ member: PhotoGroupMember) -> String? {
        member.sizeBytes?.formatted(.byteCount(style: .file))
    }

    /// - Parameter score: How good the photo is in this respect. A higher one only counts when it can be seen in
    ///   the value, since files that differ by a few bytes read the same.
    private static func fact(
        _ title: String, of member: PhotoGroupMember, among members: [PhotoGroupMember] = [],
        score: (PhotoGroupMember) -> Double = { _ in 0 }, value: (PhotoGroupMember) -> String?
    ) -> PhotoGroupFact {
        let own = value(member)
        let others = members.filter { value($0) != own }.map(score)
        return PhotoGroupFact(
            title: title, value: own ?? unknown,
            isBest: others.contains { $0 < score(member) } && others.allSatisfy { $0 <= score(member) })
    }
}
