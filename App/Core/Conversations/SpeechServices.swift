import Foundation

extension Workspace {
    func speechKey(for service: Transcription) throws -> String {
        if let store = service.credentialStore(profile: profile) {
            guard data.speechServices?.contains(service) == true else { throw Provider.Failure.changed }
            return service.requiresKey == false ? "" : try store.key()
        }
        guard let account = data.connections.first(where: { $0.endpoint == service.endpoint }) else {
            throw Provider.Failure.changed
        }
        return try account.key()
    }

    func saveSpeechService(_ service: Transcription, replacing previous: Transcription?, key: String) throws {
        guard let store = service.credentialStore(profile: profile), service.validModel,
              service.destination != nil, service.name?.isEmpty == false,
              !(data.speechServices ?? []).contains(where: { $0.serviceID == service.serviceID })
        else { throw Provider.Failure.configuration }
        let saved = data.speechServices
        let selected = data.transcription
        var services = saved ?? []
        if let previous {
            guard let index = services.firstIndex(of: previous) else { throw Provider.Failure.changed }
            services[index] = service
        } else { services.append(service) }
        try store.save(key)
        data.speechServices = services
        if previous == nil || selected == previous { data.transcription = service }
        guard save() else {
            data.speechServices = saved
            data.transcription = selected
            try store.save("")
            throw Provider.Failure.storage
        }
        try previous?.credentialStore(profile: profile)?.save("")
    }

    func removeSpeechService(_ service: Transcription) throws {
        guard let store = service.credentialStore(profile: profile),
              data.speechServices?.contains(service) == true else { return }
        let old = data.speechServices
        let selected = data.transcription
        data.speechServices?.removeAll { $0 == service }
        if selected == service { data.transcription = nil }
        guard save() else {
            data.speechServices = old
            data.transcription = selected
            throw Provider.Failure.storage
        }
        try store.save("")
    }
}
