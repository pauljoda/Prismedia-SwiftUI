struct PhotoGroupsResponse: Decodable, Sendable {
    struct Group: Decodable, Sendable {
        let photos: [PhotoGroupMember]
    }

    let groups: [Group]
    let totalCount: Int
}
