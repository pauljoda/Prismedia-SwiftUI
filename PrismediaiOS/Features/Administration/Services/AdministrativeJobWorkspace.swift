import Foundation
import Observation

#if os(iOS)
    @MainActor @Observable
    final class AdministrativeJobWorkspace {
        var session: AdministrativeJobSession?
        var section: AdministrativeJobSection = .activity
        var filter: AdministrativeJobFilter = .all
        var query = ""
        var workflowQuery = ""
        var selected: AdministrativeJobRun?
        var workflow: AdministrativeJobGraph?
        var showsWeb = false
        var graphs: [AdministrativeJobGraph] = []
        var graphError: String?
        var alerts = AdministrativeJobAlerts()
        var pending: AdministrativeJobCommand?
        var refreshedAt: Date?
        private var observer: UUID?
        private var graphRequest: UUID?

        func refreshGraphs(_ client: any AdministrativeJobGraphServicing) async {
            let request = UUID()
            graphRequest = request
            do {
                let result = try await client.jobGraphs()
                guard !Task.isCancelled, graphRequest == request else { return }
                graphs = result
                graphError = nil
            } catch {
                if !Task.isCancelled && graphRequest == request { graphError = error.localizedDescription }
            }
        }

        /// Only the most recently mounted shell can report transitions during a fold.
        func monitor(service: any AdministrativeJobServicing, client: any AdministrativeJobGraphServicing) async {
            if session == nil { session = AdministrativeJobSession(service: service) }
            guard let session else { return }
            let token = UUID()
            observer = token
            var baseline = true
            while !Task.isCancelled && observer == token {
                await session.refresh()
                guard !Task.isCancelled, observer == token else { return }
                if session.hasLoaded && session.refreshError == nil && !session.isRefreshing {
                    alerts.observe(session.snapshot.items, baseline: baseline)
                    if section == .alerts { alerts.markRead() }
                    baseline = false
                    refreshedAt = .now
                }
                if section == .workflows { await refreshGraphs(client) }
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
            }
        }
    }
#endif
