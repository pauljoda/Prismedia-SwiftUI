enum AdministrativeFileTransferPhase: Equatable {
    case idle, working, review, ready, completed, cancelled, failed
}
