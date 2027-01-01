import Foundation

enum ProviderChecks {
    static func verify() throws {
        try ProviderAuthChecks.verify()
        var ctc = CTCDecoder(vocabulary: ["", "a", "ب"])
        for index in [0, 1, 1, 0, 1, 2, 2, 0] { try ctc.append(index) }
        precondition(ctc.text == "aaب")
        do {
            try ctc.append(-1)
            fatalError("Accepted invalid token")
        } catch Provider.Failure.incomplete {}
        try ctc.appendScores { [0.0, 0.1, 0.9][$0] }
        precondition(ctc.text == "aaبب")
        let unsafeCode = HubLogin.Code(device_code: "token", user_code: "code",
            verification_uri: URL(string: "https://huggingface.co.invalid/verify")!, expires_in: 300, interval: nil)
        precondition(!unsafeCode.valid)
        let groq = try ModelCatalog(provider: Provider(endpoint: ProviderService.groq.endpoint!))
        let groqRequest = try groq.request(token: "test", after: nil)
        precondition(groqRequest.url?.absoluteString == "https://api.groq.com/openai/v1/models")
        let catalogRows = #"{"data":[{"id":"old","active":false},{"id":"live","context_window":4096}]}"#
        let live = try groq.decode(Data(catalogRows.utf8)).models
        precondition(live.count == 1 && live.first?.id == "live" && live.first?.contextLimit == 4096)
        let mistral = try ModelCatalog(provider: Provider(endpoint: ProviderService.mistral.endpoint!))
        let sample = #"{"data":[{"id":"test","max_context_length":1234,"capabilities":{"completion_chat":true,"vision":false,"function_calling":true}}]}"#
        let info = try mistral.decode(Data(sample.utf8)).models.first
        precondition(info?.contextLimit == 1234 && info?.allowsImages == false && info?.allowsTools == true && info?.chatCompatible == true)
        let auth = OpenRouterLogin()
        let exchange = try auth.request(code: "example")
        precondition(exchange.url?.absoluteString == "https://openrouter.ai/api/v1/auth/keys")
        precondition(auth.start.host == "openrouter.ai" && auth.start.query?.contains("code_challenge_method=S256") == true)
        precondition(auth.start != OpenRouterLogin().start && !auth.start.absoluteString.contains("code_verifier"))
        precondition((try? auth.request(code: "x\ny")) == nil)
        let first = Provider(endpoint: "https://one.invalid/v1/chat/completions", name: "B")
        let second = Provider(endpoint: "https://two.invalid/v1/chat/completions", name: "A")
        let earlier = Date(timeIntervalSince1970: 1)
        let later = Date(timeIntervalSince1970: 2)
        let added = [first.endpoint: earlier, second.endpoint: later]
        let used = [first.endpoint: later, second.endpoint: earlier]
        precondition(ProviderOrder.newest.arrange([first, second], active: nil, added: [:], used: [:]) == [first, second])
        for order in ProviderOrder.allCases {
            let list = order.arrange([first, second], active: nil, added: added, used: used)
            precondition(list.first == (order == .recent || order == .oldest ? first : second))
            precondition(order.arrange(list, active: second.endpoint, added: added, used: used).first == second)
        }
        var chat = Conversation(agent: Agent())
        precondition(chat.threshold == 80 && Conversation.trigger(limit: 101, percent: chat.threshold) == 81)
        chat.compactPercent = 65
        precondition(Conversation.trigger(limit: 16000, percent: chat.threshold) == 10400)
        chat.compactPercent = 110
        precondition(chat.threshold == 80)
        let unconfirmed = ModelInfo(id: "first", allowsTools: true)
        let supported = ModelInfo(id: "second", chatCompatible: true)
        precondition(ModelInfo.suggestedChat(in: [unconfirmed]) == nil)
        precondition(ModelInfo.suggestedChat(in: [unconfirmed, supported]) == supported)
        let start = Date(timeIntervalSince1970: 100000)
        var scheduled = ScheduledPrompt(owner: UUID(), bot: true, instructions: "", endpoint: "test",
                                        model: "sample", prompt: "example", date: start)
        precondition(scheduled.next(after: start) == nil && !scheduled.eligible(at: start.addingTimeInterval(300)))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        scheduled.frequency = .daily
        let tomorrow = scheduled.next(after: start.addingTimeInterval(60), calendar: calendar)
        precondition(tomorrow?.date == start.addingTimeInterval(86400) && tomorrow?.id != scheduled.id)
        scheduled.frequency = .weekly
        let laterRun = scheduled.next(after: start.addingTimeInterval(8 * 86400), calendar: calendar)
        precondition(laterRun?.date == start.addingTimeInterval(14 * 86400))
        try routing()
        try capabilities()
        let choices = [ModelInfo(id: "a", contextLimit: 8192), ModelInfo(id: "b", contextLimit: 128000),
                       ModelInfo(id: "c", contextLimit: 8192), ModelInfo(id: "d"), ModelInfo(id: "e", contextLimit: 0)]
        precondition(ModelContextFilter.limits(in: choices) == [8192, 128000])
        precondition(choices.filter(ModelContextFilter.minimum(8192).matches).map(\.id) == ["a", "b", "c"])
        precondition(choices.filter(ModelContextFilter.minimum(9000).matches).map(\.id) == ["b"])
        precondition(choices.filter(ModelContextFilter.unknown.matches).map(\.id) == ["d", "e"])
        precondition(choices.allSatisfy(ModelContextFilter.all.matches))
        try options()
        try imagePayload()
        print("Provider routing, discovery, capability and request option checks passed")
    }

    private static func routing() throws {
        let legacy = Data(#"{"endpoint":"https://server.invalid/proxy/v1/chat/completions","model":"saved"}"#.utf8)
        let custom = try JSONDecoder().decode(Provider.self, from: legacy)
        precondition(Provider().model.isEmpty && custom.model == "saved" && custom.contextLimit == nil)
        precondition(Provider.chatEndpoint(" https://SERVER.invalid:443/proxy/v1/ ") == custom.endpoint)
        precondition(Provider.chatEndpoint(custom.endpoint) == custom.endpoint)
        for address in ["http://server.invalid", "https://user@server.invalid", "https://server.invalid?key=secret",
                        "https://server.invalid/#secret", "https://server.invalid/../test"] {
            precondition(Provider.chatEndpoint(address) == nil)
        }
        for preset in Provider.presetEndpoints {
            let account = Provider(endpoint: preset.endpoint)
            precondition(account.displayName == preset.name && account.service != .custom)
        }
        let spoof = Provider(endpoint: "https://api.openai.com.invalid/v1/chat/completions")
        precondition(spoof.service == .custom)
        let audio = Transcription(endpoint: custom.endpoint, model: "fixture")
        let upload = try audio.request(audio: Data([1, 2]), token: "test-key")
        precondition(upload.url?.absoluteString == "https://server.invalid/proxy/v1/audio/transcriptions")
        precondition(upload.value(forHTTPHeaderField: "Authorization") == "Bearer test-key")
        precondition(upload.httpMethod == "POST" && upload.httpBody?.isEmpty == false)
        precondition(Transcription(endpoint: "http://server.invalid/chat/completions", model: "fixture").destination == nil)
        let speech = Transcription(endpoint: "https://audio.example.org:9443/recognize", model: "user-model",
                                   serviceID: UUID(), name: "Home", requiresKey: false)
        let anonymous = try speech.request(audio: Data([1]), token: "")
        precondition(anonymous.url?.absoluteString == speech.endpoint)
        precondition(anonymous.value(forHTTPHeaderField: "Authorization") == nil)
        precondition((try? speech.request(audio: Data([1]), token: "bad\nkey")) == nil)
        precondition((try? audio.request(audio: Data([1]), token: "")) == nil)
        let old = try JSONDecoder().decode(Transcription.self, from: Data(#"{"endpoint":"https://test.invalid/v1/chat/completions","model":"m"}"#.utf8))
        precondition(old.serviceID == nil && old.destination?.path == "/v1/audio/transcriptions")
        let catalog = try ModelCatalog(provider: custom)
        let request = try catalog.request(token: "fixture", after: "https://other.invalid?x=1&key=2")
        precondition(request.url?.host == "server.invalid" && request.url?.path == "/proxy/v1/models")
        precondition(request.value(forHTTPHeaderField: "Authorization") == "Bearer fixture")
        precondition(request.url?.absoluteString.contains("fixture") == false)
        do {
            _ = try catalog.decode(Data(#"{"data":[],"has_more":true}"#.utf8))
            fatalError("Missing catalog cursor accepted")
        } catch Provider.Failure.incomplete {}
    }

    private static func capabilities() throws {
        let google = try ModelCatalog(provider: Provider(endpoint: ProviderService.gemini.endpoint!))
        let request = try google.request(token: "fixture", after: "next")
        precondition(request.url?.path == "/v1beta/models" && request.url?.query == "pageToken=next")
        precondition(request.value(forHTTPHeaderField: "x-goog-api-key") == "fixture")
        precondition(request.value(forHTTPHeaderField: "Authorization") == nil)
        let page = try google.decode(Data("""
        {"models":[{"name":"models/text","supportedGenerationMethods":["generateContent"],
          "thinking":true,"inputTokenLimit":9000},{"name":"models/other","supportedGenerationMethods":["embedContent"]}],
          "nextPageToken":"cursor"}
        """.utf8))
        precondition(page.models.map(\.id) == ["text"] && page.next == "cursor")
        precondition(page.models.first?.contextLimit == 9000 && page.models.first?.efforts.isEmpty == true)
        var claude = Provider(endpoint: ProviderService.anthropic.endpoint!)
        let catalog = try ModelCatalog(provider: claude)
        let next = try catalog.request(token: "fixture", after: "next")
        precondition(next.url?.query == "after_id=next")
        let entries = try catalog.decode(Data("""
        {"data":[{"id":"text","max_input_tokens":12345,"capabilities":{"image_input":{"supported":true},
          "effort":{"supported":true}}},{"id":"old","lifecycle":"retired"}],"has_more":true,"last_id":"old"}
        """.utf8))
        precondition(entries.next == "old" && entries.models.count == 1)
        claude.select(entries.models[0])
        precondition(claude.selectedModel?.allowsImages == true && claude.contextLimit == 12345)
        precondition(claude.availableEfforts.isEmpty)
    }

    private static func imagePayload() throws {
        var provider = Provider(model: "fixture")
        let history = [["role": "system", "content": "test"], ["role": "user", "content": "look"]]
        let images = [ImageAttachment(jpeg: Data([1, 2]))]
        let state = RunRecovery(endpoint: provider.endpoint, exchanges: [
            .init(content: "", actions: [.init(id: "a", operation: "list_files", input: "{}", output: "ok")])
        ])
        let bytes = try provider.payload(history: history, images: images, recovery: state)
        guard let body = try JSONSerialization.jsonObject(with: bytes) as? [String: Any],
              let messages = body["messages"] as? [[String: Any]], messages.count == 4,
              let parts = messages[1]["content"] as? [[String: Any]], parts.count == 2,
              let photo = parts[1]["image_url"] as? [String: String] else { fatalError("Missing image") }
        precondition(parts[0]["text"] as? String == "look" && photo["url"] == "data:image/jpeg;base64,AQI=")
        precondition(messages.last?["role"] as? String == "tool")
        provider.select(ModelInfo(id: "plain", allowsImages: false))
        do {
            _ = try provider.payload(history: history, images: images)
            fatalError("Unsupported image was included")
        } catch Provider.Failure.configuration {}
    }

    private static func options() throws {
        var provider = Provider(endpoint: ProviderService.openRouter.endpoint!)
        let catalog = try ModelCatalog(provider: provider)
        let request = try catalog.request(token: "fixture", after: nil)
        precondition(request.url?.path == "/api/v1/models/user")
        let page = try catalog.decode(Data("""
        {"data":[{"id":"other","endpoints":["/api/v1/batches"]},{"id":"test","context_length":1000,
          "supported_parameters":["reasoning","tools"],"architecture":{"input_modalities":["text"]},
          "reasoning":{"mandatory":true,"supported_efforts":["high","low","none"]}}]}
        """.utf8))
        precondition(page.models.count == 1 && page.models[0].id == "test")
        provider.select(page.models[0])
        precondition(provider.selectedModel?.allowsImages == false && provider.selectedModel?.allowsTools == true)
        precondition(provider.availableEfforts == ["low", "high"])
        provider.effort = "high"
        var requestBody: [String: Any] = ["model": provider.model, "stream": true]
        provider.applyOptions(to: &requestBody)
        precondition((requestBody["reasoning"] as? [String: String])?["effort"] == "high")
        precondition(requestBody["reasoning_effort"] == nil && requestBody["stream_options"] == nil)
        provider.endpoint = "https://example.invalid/chat/completions"
        precondition(provider.effort == nil && provider.selection == nil)
        let compatible = try ModelCatalog(provider: provider)
        let models = try compatible.decode(Data("""
        {"data":[{"id":"unknown","supported_parameters":["reasoning_effort"]},
                 {"id":"sample","context_window_size":4000,"supported_reasoning_efforts":["medium","medium"]}]}
        """.utf8)).models
        provider.select(models[0])
        precondition(provider.contextLimit == nil && provider.availableEfforts.isEmpty)
        provider.select(models[1])
        precondition(provider.contextLimit == 4000 && provider.availableEfforts == ["medium"])
        provider.effort = "medium"
        var custom: [String: Any] = ["model": provider.model, "stream": true]
        provider.applyOptions(to: &custom)
        precondition(custom["reasoning_effort"] as? String == "medium" && custom["stream_options"] == nil)
        let nested = try compatible.decode(Data("""
        {"data":[{"id":"nested","supported_parameters":["reasoning"],
                  "reasoning":{"supported_efforts":["adaptive"]}}]}
        """.utf8))
        provider.select(nested.models[0])
        provider.effort = "adaptive"
        var nestedBody: [String: Any] = ["model": provider.model]
        provider.applyOptions(to: &nestedBody)
        precondition((nestedBody["reasoning"] as? [String: String])?["effort"] == "adaptive")
        precondition(nestedBody["reasoning_effort"] == nil)
        provider.select(ModelInfo(id: "changed"))
        precondition(provider.contextLimit == nil && provider.effort == nil)
        var direct = Provider(model: "fixture")
        var body: [String: Any] = ["model": direct.model, "stream": true]
        direct.effort = "high"
        direct.applyOptions(to: &body)
        precondition((body["stream_options"] as? [String: Bool])?["include_usage"] == true)
        precondition(body["reasoning_effort"] == nil)
    }
}
