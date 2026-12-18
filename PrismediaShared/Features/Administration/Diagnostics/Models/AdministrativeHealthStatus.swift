enum AdministrativeHealthStatus: String, Sendable {
    case checking = "Checking"
    case unavailable = "Unavailable"
    case stale = "Stale"
    case attention = "Needs attention"
    case ready = "Ready"
}
