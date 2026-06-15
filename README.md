# AI Interconnect

**The Apple-side node of [AIOS](../AIOS).** A SwiftUI multiplatform app (macOS + iOS) that does two things:

1. **Local on-device AI** — chat that runs entirely on-device through three pluggable backends behind one protocol: **MLX** (downloaded 4-bit model on the Apple-silicon GPU), **Apple Intelligence** (Foundation Models), and **Core ML**.
2. **AIOS hub client** — connects to your local AIOS Python hub to list devices/scenes/screens/harnesses/topology and run scenes, device actions, and natural-language commands.

It also carries a third thing it didn't have to: a **Lineage** library — a browsable credit trail from each AI capability in the app back to the people whose work made it possible. AI is the largest collaboration in human history; this keeps that collaboration legible. See **[LINEAGE.md](LINEAGE.md)**.

It is the concrete realization of the AIOS architecture's "Apple Silicon / MLX machine for local inference" node and the "phone as interface surface" role. Each local backend reports an AIOS backend-compatibility label (`mlx` / `cpu`) so the node's contribution is legible inside the wider `mlx` / `cuda` / `cpu` / `cloud_optional` routing model.

---

## Status

| Area | State |
| --- | --- |
| App shell, five tabs (Chat / Hub / Topology / Lineage / Settings) | ✅ Working |
| Lineage — credit trail (people → works → features) with integrity tests | ✅ Working ([LINEAGE.md](LINEAGE.md)) |
| AIOS hub client (all GET + POST endpoints, Keychain token, 401/403/405/429 handling) | ✅ Working, verified live against the Python hub |
| Apple Intelligence backend (Foundation Models) | ✅ Working (availability-gated). Uses `streamResponse(to:)` and diffs cumulative snapshots into deltas |
| MLX backend (download + run a 4-bit model) | ✅ Wired & compiles; runs on **Apple-silicon Mac / physical iPhone**. Gated off the iOS Simulator and Intel |
| Core ML backend | ⚠️ Placeholder — reports unavailable for chat (Core ML has no turnkey text-gen runtime); reserved for embeddings/classification |
| Unit/UI tests | ✅ 41 unit tests + 4 UI test executions passing |
| Builds | ✅ macOS + iOS Simulator both green |

---

## Requirements

- **Xcode 26.5** (Swift 5 language mode, deployment target 26.5).
- **Apple-silicon Mac** to actually run MLX inference (M1 or later). The Mac is the primary MLX test target.
- **Metal Toolchain** component — required because MLX ships Metal kernels. Install once with:
  ```bash
  xcodebuild -downloadComponent MetalToolchain
  ```
- For **Apple Intelligence**: a supported device with Apple Intelligence enabled in System Settings.
- The **AIOS Python hub** (in the sibling `AIOS/` repo) for the Hub/Topology tabs — pure stdlib, no dependencies.

---

## Architecture

### Layers

```
Views/            SwiftUI screens (Chat, Hub, Topology, Settings)
  │ read
Store/            @Observable view-models + AppState (the root, injected via .environment)
  │ uses
Inference/        InferenceEngine protocol + coordinator + 3 backends
Networking/       AIOSClient actor + typed errors
Models/           Codable hub types, chat types, inference value types
```

State management uses the **Observation framework** (`@Observable`), not `ObservableObject`. The project sets `SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`, so unannotated types are `@MainActor` by default; the only `actor` is `AIOSClient` (concurrent networking), and engines/stores are `@MainActor`.

### The inference abstraction

Every backend conforms to one protocol ([`InferenceEngine.swift`](AI%20Interconnect/Inference/InferenceEngine.swift)):

```swift
protocol InferenceEngine: AnyObject, Sendable {
    var backend: InferenceBackend { get }
    var modelInfo: ModelInfo { get }
    func availability() async -> BackendAvailability      // re-checked at send time
    func prepare(progress: @escaping @Sendable (Double) -> Void) async throws
    func generate(messages: [ChatMessage]) -> AsyncThrowingStream<String, Error>  // yields DELTAS
    func cancel()
}
```

**Streaming contract:** `generate(messages:)` yields incremental text **deltas** (new text since the last yield). MLX yields deltas natively; the Foundation Models adapter receives cumulative snapshots from `streamResponse(to:)` and diffs them before yielding.

[`InferenceCoordinator`](AI%20Interconnect/Inference/InferenceCoordinator.swift) holds all three engines, tracks availability, and `resolveEngine()` returns the user's selected backend if usable, else falls back in a platform-specific preference order (iPhone: Apple Intelligence → MLX → Core ML; Mac: MLX → Apple Intelligence → Core ML).

| Backend | File | AIOS label | Notes |
| --- | --- | --- | --- |
| `mlx` | [`MLXEngine.swift`](AI%20Interconnect/Inference/MLXEngine.swift) | `mlx` | Real impl behind `#if canImport(MLXLLM)…`; `ChatSession` + `loadContainer`. Gated off Simulator/Intel. |
| `foundationModels` | [`FoundationModelsEngine.swift`](AI%20Interconnect/Inference/FoundationModelsEngine.swift) | `mlx` | `SystemLanguageModel.availability` → `LanguageModelSession.streamResponse(to:)`. |
| `coreML` | [`CoreMLEngine.swift`](AI%20Interconnect/Inference/CoreMLEngine.swift) | `cpu` | Unavailable for chat; embeddings/classifier placeholder. |

### The AIOS client

[`AIOSClient`](AI%20Interconnect/Networking/AIOSClient.swift) is an `actor` wrapping `URLSession`. It mirrors the hub contract exactly and enforces its security model:

- Bearer token on every request when set (stored in the Keychain).
- **Never sends an `Origin` header** — the hub allows requests without one; browsers get same-origin-checked, native clients don't.
- Maps `401 → .unauthorized` (prompt for token), `403 → .forbidden`, `405 → .methodNotAllowed`, `429 → .rateLimited` (exponential backoff, bounded to 3 retries), with a 1 MB body cap.
- Logical failures (`HTTP 200` + `{ok:false,error}`) decode normally and are **not** thrown.

Codable models live in [`HubModels.swift`](AI%20Interconnect/Models/HubModels.swift) with a `JSONValue` enum for the hub's free-form fields (`params`, action `data`, topology layers). Every struct uses `decodeIfPresent` with defaults so a hub that omits optional fields still parses.

---

## Build, run, test

### From Xcode
Open `AI Interconnect.xcodeproj`, pick the **AI Interconnect** scheme, choose **My Mac** (or a device/simulator), and run. The MLX Swift package resolves automatically on first open.

### From the command line
```bash
# macOS
xcodebuild -scheme "AI Interconnect" -destination 'platform=macOS' build

# iOS Simulator
xcodebuild -scheme "AI Interconnect" -destination 'platform=iOS Simulator,name=iPhone 17' build

# Tests (macOS)
xcodebuild -scheme "AI Interconnect" -destination 'platform=macOS' -only-testing:"AI InterconnectTests" test
```

> **First MLX build is slow** — it compiles Metal kernels from source. Make sure the Metal Toolchain is installed (see Requirements) or you'll get `cannot execute tool 'metal'`.

---

## Running with the AIOS hub

1. Start the hub from the sibling repo (loopback dev mode needs no token):
   ```bash
   cd ../AIOS
   python3 -m aios_hub --config config/devices.example.json serve --host 127.0.0.1 --port 8088
   ```
2. In the app's **Settings** tab, set **Base URL** to `http://127.0.0.1:8088` and tap **Test Connection**.
3. The **Hub** tab populates with devices/scenes/screens; the **Topology** tab renders the three privacy zones + harnesses.
4. To exercise auth: set `AIOS_API_TOKEN=...` before starting the hub; the app gets a `401`, prompts for the token (stored in Keychain), and retries.

With `allow_control` off (the example default) every action returns `dry_run: true` — the UI shows a "dry-run" badge.

---

## MLX package notes

- Package: **`https://github.com/ml-explore/mlx-swift-lm`**, products **`MLXLLM`** + **`MLXLMCommon`**, pinned to the **2.x** line (`upToNextMajor` from `2.31.3`).
- Why 2.x, not 3.x: the 3.x line refactored the loader API (macro-based, requires an explicit `Downloader`/`HubClient`). The 2.x line keeps the stable `LLMModelFactory.shared.loadContainer(configuration:){ progress }` + `ChatSession(_:instructions:)` + `streamResponse(to:)` API the engine is written against. If you upgrade to 3.x, update `MLXEngine.swift` accordingly.
- Default models: Mac → `mlx-community/Qwen3-4B-4bit`, iPhone → `mlx-community/Llama-3.2-1B-Instruct-4bit` (changeable in Settings).
- The first chat with MLX downloads the model from Hugging Face (covered by the macOS outgoing-network sandbox entitlement and the model-download progress overlay).

---

## Project configuration changes (vs. the Xcode template)

- **Removed** the SwiftData `Item`/`ContentView` template and the unused CloudKit/push entitlements file.
- **Added** `ENABLE_OUTGOING_NETWORK_CONNECTIONS = YES` (build setting → `com.apple.security.network.client`) so the sandboxed macOS app can reach the hub and download models.
- **`Info.plist`**: dropped `UIBackgroundModes`; added `NSAppTransportSecurity → NSAllowsLocalNetworking` (plaintext HTTP to the local hub) and `NSLocalNetworkUsageDescription`.
- **Shared scheme**: `AI Interconnect.xcscheme` is checked in so command-line builds do not depend on user-local Xcode metadata.

---

## Reference docs

- **[model-library/](model-library/README.md)** — a browsable catalog of open-weight coding models you can self-host, with a plain-text "which model for my hardware / my work" guide. Pick what runs **privately, at home scale** (laptop ≤16 GB → workstation 24–64 GB), with frontier server-class models flagged as out of home reach. Interactive table in [`model-library/index.html`](model-library/index.html).
- **[AIOS_INTEGRATION.md](AIOS_INTEGRATION.md)** — the full hub contract distilled from the AIOS repo: API endpoints, the security rules the client must honor, the device/capability + brightness model, the audit format, and the bigger privacy-zone / routing model (point the Xcode assistant here for any hub-facing work).
- **[NEXT_STEPS.md](NEXT_STEPS.md)** — prioritized follow-ups and tips for continuing in Xcode's built-in coding assistant.
