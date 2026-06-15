//
//  AI_InterconnectTests.swift
//  AI InterconnectTests
//
//  Decoding tests against the verified AIOS hub contract, plus model-logic checks.
//

import XCTest
@testable import AI_Interconnect

@MainActor
final class AI_InterconnectTests: XCTestCase {

    private func decode<T: Decodable>(_ type: T.Type, _ json: String) throws -> T {
        try JSONDecoder().decode(T.self, from: Data(json.utf8))
    }

    // MARK: - Status

    func testStatusDecode() throws {
        let json = """
        {"ok": true, "name": "AIOS Hub", "allow_control": false, "dry_run": true, "auth_required": true, "issues": []}
        """
        let status = try decode(HubStatus.self, json)
        XCTAssertEqual(status.name, "AIOS Hub")
        XCTAssertFalse(status.allowControl)
        XCTAssertTrue(status.dryRun)
        XCTAssertTrue(status.authRequired)
        XCTAssertTrue(status.issues.isEmpty)
    }

    func testStatusDefaultsWhenFieldsMissing() throws {
        let status = try decode(HubStatus.self, "{}")
        XCTAssertEqual(status.name, "AIOS Hub")
        XCTAssertTrue(status.dryRun)            // defaults to dry-run = safe
        XCTAssertFalse(status.allowControl)
    }

    // MARK: - Devices

    func testDeviceDecodeFull() throws {
        let json = """
        {"devices": [{
          "id": "pc", "name": "Main PC", "type": "windows",
          "aliases": ["computer", "desktop"], "host": "192.168.1.50",
          "capabilities": ["wake", "screen"],
          "wake_on_lan": {"mac": "00:11:22:33:44:55", "broadcast": "192.168.1.255", "port": 9},
          "control": {"rdp_url": "rdp://192.168.1.50", "vnc_url": "vnc://192.168.1.50:5900"}
        }]}
        """
        let response = try decode(DevicesResponse.self, json)
        let device = try XCTUnwrap(response.devices.first)
        XCTAssertEqual(device.id, "pc")
        XCTAssertEqual(device.capabilities, ["wake", "screen"])
        XCTAssertEqual(device.wakeOnLAN?.mac, "00:11:22:33:44:55")
        XCTAssertEqual(device.wakeOnLAN?.port, 9)
        XCTAssertTrue(device.hasScreen)
        // VNC is listed before RDP in the labeled urls helper.
        XCTAssertEqual(device.control?.urls.first?.label, "VNC")
    }

    func testDeviceMinimalDefaults() throws {
        let device = try decode(Device.self, #"{"id": "x", "name": "X", "type": "macos"}"#)
        XCTAssertEqual(device.aliases, [])
        XCTAssertEqual(device.capabilities, [])
        XCTAssertNil(device.wakeOnLAN)
        XCTAssertFalse(device.hasScreen)
    }

    // MARK: - Scenes

    func testSceneDecode() throws {
        let json = """
        {"scenes": [{"id": "breakfast", "name": "Breakfast",
          "triggers": ["breakfast", "ready for breakfast"],
          "steps": [{"device": "pc", "action": "wake", "params": {}}]}]}
        """
        let response = try decode(ScenesResponse.self, json)
        let scene = try XCTUnwrap(response.scenes.first)
        XCTAssertEqual(scene.id, "breakfast")
        XCTAssertEqual(scene.triggers.count, 2)
        XCTAssertEqual(scene.steps.first?.action, "wake")
        XCTAssertEqual(scene.steps.first?.device, "pc")
    }

    // MARK: - Harnesses / Topology

    func testHarnessDecode() throws {
        let json = """
        {"harnesses": [{"id": "mlx_lm_phone", "name": "MLX-LM Phone Server",
          "role": "small local model server", "default_models": ["mlx_lm"],
          "privacy_boundary": "local model serving where hardware permits"}]}
        """
        let response = try decode(HarnessesResponse.self, json)
        let harness = try XCTUnwrap(response.harnesses.first)
        XCTAssertEqual(harness.defaultModels, ["mlx_lm"])
        XCTAssertEqual(harness.privacyBoundary, "local model serving where hardware permits")
    }

    func testTopologyDecode() throws {
        let json = """
        {"home_os": {"label": "Lab/Home OS", "role": "private router"},
         "building_os": {"role": "shared GPU"},
         "internet_ai": {"role": "external"},
         "harnesses": [],
         "local_ai": {"llm": {"enabled": true, "provider": "mlx_lm", "base_url": "http://127.0.0.1:11434", "model": "llama3.1:8b"},
                      "speech_to_text": {"enabled": false, "provider": "whisper.cpp", "command": "x"}}}
        """
        let topology = try decode(Topology.self, json)
        XCTAssertEqual(topology.localAI?.llm?.provider, "mlx_lm")
        XCTAssertTrue(topology.localAI?.llm?.enabled ?? false)
        XCTAssertEqual(topology.localAI?.speechToText?.enabled, false)
        // Free-form layer renders its raw keys (no snake_case mangling).
        let lines = topology.homeOS?.displayLines() ?? []
        XCTAssertTrue(lines.contains(where: { $0.contains("label") }))
    }

    // MARK: - Action / Command / Scene run

    func testActionResultDecode() throws {
        let json = """
        {"ok": true, "action": "wake", "device": "pc", "dry_run": false,
         "message": "Wake-on-LAN sent", "command": null,
         "data": {"broadcast": "192.168.1.255", "port": 9}}
        """
        let result = try decode(ActionResult.self, json)
        XCTAssertTrue(result.ok)
        XCTAssertEqual(result.action, "wake")
        XCTAssertFalse(result.dryRun)
        XCTAssertNil(result.command)
        XCTAssertEqual(result.data?.asObject?["port"]?.asString, "9")
    }

    func testActionResultLogicalError() throws {
        // Hub returns HTTP 200 with ok:false for logical failures.
        let result = try decode(ActionResult.self, #"{"ok": false, "error": "Unknown device"}"#)
        XCTAssertFalse(result.ok)
        XCTAssertEqual(result.error, "Unknown device")
    }

    func testCommandResponseModes() throws {
        let scene = try decode(CommandResponse.self, #"{"ok": true, "mode": "scene", "input": "breakfast", "result": {}}"#)
        XCTAssertEqual(scene.mode, .scene)

        let local = try decode(CommandResponse.self, #"{"ok": true, "mode": "local_ai", "input": "hi"}"#)
        XCTAssertEqual(local.mode, .localAI)
        XCTAssertEqual(local.mode.label, "local AI")

        let unmatched = try decode(CommandResponse.self, #"{"ok": false, "mode": "unmatched", "input": "?"}"#)
        XCTAssertEqual(unmatched.mode, .unmatched)

        // Modes the server can emit that weren't in the headline list still decode.
        let screens = try decode(CommandResponse.self, #"{"ok": true, "mode": "screens"}"#)
        XCTAssertEqual(screens.mode, .screens)

        // An unknown mode falls back to .unknown rather than throwing.
        let weird = try decode(CommandResponse.self, #"{"ok": true, "mode": "teleport"}"#)
        XCTAssertEqual(weird.mode, .unknown)
    }

    func testSceneRunResponseDecode() throws {
        let json = """
        {"scene": "breakfast", "results": [
          {"ok": true, "action": "wake", "device": "pc", "dry_run": true, "message": "ok"},
          {"ok": false, "action": "set_brightness", "device": "mac", "dry_run": true, "error": "nope"}
        ]}
        """
        let response = try decode(SceneRunResponse.self, json)
        XCTAssertEqual(response.scene, "breakfast")
        XCTAssertEqual(response.results.count, 2)
        XCTAssertTrue(response.results[0].ok)
        XCTAssertFalse(response.results[1].ok)
    }

    // MARK: - JSONValue

    func testJSONValueTypes() throws {
        let value = try decode(JSONValue.self, #"{"a": 1, "b": "x", "c": true, "d": [1, 2], "e": null}"#)
        let object = try XCTUnwrap(value.asObject)
        XCTAssertEqual(object["a"]?.asString, "1")
        XCTAssertEqual(object["b"]?.asString, "x")
        XCTAssertEqual(object["c"]?.asString, "true")
        XCTAssertEqual(object["d"]?.asArray?.count, 2)
    }

    // MARK: - Inference model logic

    func testBackendCompatibilityLabels() {
        XCTAssertEqual(InferenceBackend.mlx.aiosCompatibility, "mlx")
        XCTAssertEqual(InferenceBackend.foundationModels.aiosCompatibility, "mlx")
        XCTAssertEqual(InferenceBackend.coreML.aiosCompatibility, "cpu")
    }

    func testBackendAvailabilitySemantics() {
        XCTAssertTrue(BackendAvailability.available.isReady)
        XCTAssertFalse(BackendAvailability.requiresDownload.isReady)
        XCTAssertTrue(BackendAvailability.requiresDownload.needsDownload)
        XCTAssertEqual(BackendAvailability.unavailable(reason: "x").reason, "x")
        XCTAssertNil(BackendAvailability.available.reason)
    }

    func testConversationPromptMessagesIncludesSystemAndExcludesStreaming() {
        var conversation = Conversation(systemPrompt: "SYS")
        conversation.messages = [
            ChatMessage(role: .user, text: "hello"),
            ChatMessage(role: .assistant, text: "", isStreaming: true),
        ]
        let prompt = conversation.promptMessages
        XCTAssertEqual(prompt.first?.role, .system)
        XCTAssertEqual(prompt.first?.text, "SYS")
        XCTAssertFalse(prompt.contains(where: { $0.isStreaming }))
        XCTAssertEqual(prompt.filter { $0.role == .user }.count, 1)
    }

    func testAIOSErrorMapping() {
        XCTAssertTrue(AIOSError.rateLimited.isRetryable)
        XCTAssertFalse(AIOSError.forbidden(message: nil).isRetryable)
        XCTAssertTrue(AIOSError.unauthorized(realm: nil).requiresToken)
        XCTAssertFalse(AIOSError.notFound(message: nil).requiresToken)
    }

    // MARK: - AIOSError descriptions

    func testAIOSErrorDescriptionsAreNonNil() {
        let errors: [AIOSError] = [
            .invalidBaseURL,
            .unauthorized(realm: nil),
            .unauthorized(realm: "Bearer realm=\"hub\""),
            .forbidden(message: nil),
            .forbidden(message: "Custom forbidden"),
            .notFound(message: nil),
            .notFound(message: "Not here"),
            .methodNotAllowed,
            .rateLimited,
            .server(status: 500, message: nil),
            .server(status: 503, message: "Down for maintenance"),
            .bodyTooLarge,
            .decoding("bad JSON"),
            .transport("connection refused"),
        ]
        for error in errors {
            XCTAssertNotNil(error.errorDescription, "errorDescription nil for \(error)")
            XCTAssertFalse(error.errorDescription!.isEmpty, "errorDescription empty for \(error)")
        }
    }

    func testAIOSErrorForbiddenUsesCustomMessageWhenPresent() {
        XCTAssertEqual(AIOSError.forbidden(message: "No access").errorDescription, "No access")
        XCTAssertEqual(AIOSError.notFound(message: "Gone").errorDescription, "Gone")
        XCTAssertEqual(AIOSError.server(status: 502, message: "Bad gateway").errorDescription, "Bad gateway")
    }

    // MARK: - InferenceError descriptions

    func testInferenceErrorDescriptionsAreNonNil() {
        let errors: [InferenceError] = [
            .backendUnavailable(reason: "no hardware"),
            .notPrepared,
            .cancelled,
            .underlying("something broke"),
        ]
        for error in errors {
            XCTAssertNotNil(error.errorDescription, "errorDescription nil for \(error)")
        }
        XCTAssertEqual(InferenceError.backendUnavailable(reason: "x").errorDescription, "x")
        XCTAssertEqual(InferenceError.underlying("boom").errorDescription, "boom")
    }

    // MARK: - Backend metadata

    func testBackendDisplayNamesAndImagesAreNonEmpty() {
        for backend in InferenceBackend.allCases {
            XCTAssertFalse(backend.displayName.isEmpty, "\(backend).displayName is empty")
            XCTAssertFalse(backend.systemImage.isEmpty, "\(backend).systemImage is empty")
        }
    }

    func testBackendRawValuesAreStable() {
        XCTAssertEqual(InferenceBackend(rawValue: "mlx"), .mlx)
        XCTAssertEqual(InferenceBackend(rawValue: "foundationModels"), .foundationModels)
        XCTAssertEqual(InferenceBackend(rawValue: "coreML"), .coreML)
        XCTAssertNil(InferenceBackend(rawValue: "cuda"))
    }

    // MARK: - MLXModelChoice

    func testMLXModelChoicePresetsNotEmpty() {
        XCTAssertFalse(MLXModelChoice.presets.isEmpty)
        let ids = MLXModelChoice.presets.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count, "preset IDs must be unique")
    }

    func testMLXModelChoicePlatformDefaultIsInPresetsOrValid() {
        let def = MLXModelChoice.platformDefault
        XCTAssertFalse(def.id.isEmpty)
        XCTAssertFalse(def.displayName.isEmpty)
        XCTAssertGreaterThan(def.approxSizeMB, 0)
    }

    // MARK: - Conversation edge cases

    func testConversationStartsEmpty() {
        let c = Conversation(systemPrompt: "Hello")
        XCTAssertTrue(c.messages.isEmpty)
        XCTAssertEqual(c.title, "New Chat")
    }

    func testConversationPromptMessagesOmitsEmptySystemPrompt() {
        var conversation = Conversation(systemPrompt: "")
        conversation.messages = [ChatMessage(role: .user, text: "hi")]
        let prompt = conversation.promptMessages
        XCTAssertFalse(prompt.contains(where: { $0.role == .system }))
        XCTAssertEqual(prompt.count, 1)
    }

    func testConversationPromptMessagesWithNoUserMessages() {
        let conversation = Conversation(systemPrompt: "SYS")
        let prompt = conversation.promptMessages
        XCTAssertEqual(prompt.count, 1)
        XCTAssertEqual(prompt.first?.role, .system)
    }

    func testConversationDefaultSystemPromptNotEmpty() {
        XCTAssertFalse(Conversation.defaultSystemPrompt.isEmpty)
    }

    // MARK: - ModelInfo

    func testModelInfoDefaults() {
        let info = ModelInfo(id: "test", displayName: "Test Model", backend: .mlx)
        XCTAssertTrue(info.isDownloaded)
        XCTAssertNil(info.approxSizeMB)
    }

    func testModelInfoWithSize() {
        let info = ModelInfo(id: "big", displayName: "Big", backend: .mlx, approxSizeMB: 4096, isDownloaded: false)
        XCTAssertEqual(info.approxSizeMB, 4096)
        XCTAssertFalse(info.isDownloaded)
    }

    // MARK: - DeviceControl URL ordering

    func testDeviceControlURLOrderingVNCBeforeRDP() throws {
        let json = #"{"vnc_url": "vnc://host", "rdp_url": "rdp://host", "spice_url": "spice://host"}"#
        let control = try decode(DeviceControl.self, json)
        let labels = control.urls.map(\.label)
        XCTAssertEqual(labels, ["VNC", "RDP", "SPICE"])
    }

    func testDeviceControlEmptyWhenNoURLs() throws {
        let control = try decode(DeviceControl.self, "{}")
        XCTAssertTrue(control.urls.isEmpty)
    }

    func testDeviceHasScreenOnlyWhenControlURLsExist() throws {
        let withControl = try decode(Device.self, #"{"id":"a","name":"A","type":"linux","control":{"vnc_url":"vnc://a"}}"#)
        XCTAssertTrue(withControl.hasScreen)

        let withEmptyControl = try decode(Device.self, #"{"id":"b","name":"B","type":"linux","control":{}}"#)
        XCTAssertFalse(withEmptyControl.hasScreen)
    }

    // MARK: - JSONValue extras

    func testJSONValueNullDecodes() throws {
        let value = try decode(JSONValue.self, "null")
        XCTAssertNil(value.asString)
        XCTAssertNil(value.asObject)
        XCTAssertNil(value.asArray)
    }

    func testJSONValueDisplayLinesForObject() throws {
        let value = try decode(JSONValue.self, #"{"role": "router", "label": "Home OS"}"#)
        let lines = value.displayLines()
        XCTAssertTrue(lines.contains(where: { $0.contains("role") && $0.contains("router") }))
        XCTAssertTrue(lines.contains(where: { $0.contains("label") && $0.contains("Home OS") }))
    }

    func testJSONValueNumberFormatting() throws {
        let integer = try decode(JSONValue.self, "42")
        XCTAssertEqual(integer.asString, "42")

        let float = try decode(JSONValue.self, "3.14")
        XCTAssertEqual(float.asString, "3.14")
    }

    // MARK: - Topology edge cases

    func testTopologyEmptyJSONProducesDefaults() throws {
        let topology = try decode(Topology.self, "{}")
        XCTAssertNil(topology.homeOS)
        XCTAssertNil(topology.buildingOS)
        XCTAssertNil(topology.internetAI)
        XCTAssertTrue(topology.harnesses.isEmpty)
        XCTAssertNil(topology.localAI)
    }

    func testTopologyLocalAIDisabledLLM() throws {
        let json = #"{"local_ai": {"llm": {"enabled": false}}}"#
        let topology = try decode(Topology.self, json)
        XCTAssertEqual(topology.localAI?.llm?.enabled, false)
        XCTAssertNil(topology.localAI?.llm?.provider)
    }

    // MARK: - SettingsStore URL parsing

    func testSettingsStoreValidURL() {
        let suiteName = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.set("http://127.0.0.1:8088", forKey: "aios.baseURL")
        let store = SettingsStore(defaults: defaults)
        XCTAssertNotNil(store.baseURL)
        XCTAssertEqual(store.baseURL?.host, "127.0.0.1")
        XCTAssertEqual(store.baseURL?.port, 8088)
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testSettingsStoreInvalidURLReturnsNil() {
        let suiteName = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.set("not a url !!!", forKey: "aios.baseURL")
        let store = SettingsStore(defaults: defaults)
        XCTAssertNil(store.baseURL)
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testSettingsStoreHasToken() {
        let suiteName = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let store = SettingsStore(defaults: defaults)
        store.token = ""
        XCTAssertFalse(store.hasToken)
        store.token = "  "
        XCTAssertFalse(store.hasToken)
        store.token = "secret"
        XCTAssertTrue(store.hasToken)
        defaults.removePersistentDomain(forName: suiteName)
    }

    func testSettingsStoreMLXModelChoiceFallsBackToPlatformDefault() {
        let suiteName = "test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.set("nonexistent-model-id", forKey: "inference.mlxModelID")
        let store = SettingsStore(defaults: defaults)
        let choice = store.mlxModelChoice
        XCTAssertEqual(choice.id, MLXModelChoice.platformDefault.id)
        defaults.removePersistentDomain(forName: suiteName)
    }
}
