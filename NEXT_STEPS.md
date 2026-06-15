# Next Steps — AI Interconnect

A prioritized list of follow-ups, plus tips for continuing in **Xcode's built-in coding assistant**. The app builds green (macOS + iOS) and passes its tests today; everything below is enhancement or hardening, not a blocker.

---

## Continuing in Xcode's coding assistant

Xcode 26's assistant reads the open project, so it already has the code. To give it the *intent*, start a session by pointing it at the two docs:

> "Read `README.md` and `NEXT_STEPS.md` in this project for context, then help me with **\<task\>**."

Good first tasks to ask it for (each maps to a section below):

- "Extract the cumulative-snapshot-to-delta logic from `FoundationModelsEngine.generate` into a small helper and unit-test it."
- "Add SwiftData persistence for chat history in `ChatStore`/`Conversation`."
- "Replace the flatten-to-one-prompt approach in `MLXEngine`/`FoundationModelsEngine` with proper multi-turn chat history."

Keep changes scoped per file — the codebase is organized so each concern (a backend, a view, the client) lives in its own file.

---

## High value

### 1. Harden Apple Intelligence streaming
`FoundationModelsEngine.generate` already uses `session.streamResponse(to:)`. The streaming element is a **cumulative snapshot**, so the adapter diffs it against the last emitted string before yielding (the protocol expects deltas):
```swift
var previous = ""
for try await partial in session.streamResponse(to: prompt) {
    let snapshot = /* partial's String content */
    continuation.yield(String(snapshot.dropFirst(previous.count)))
    previous = snapshot
}
```
The remaining hardening is to extract that diff into a tiny pure helper and unit-test it. If a future Xcode beta changes the partial-snapshot type, Option-click `streamResponse` in Xcode and update the `snapshot.content` access in one place.

### 2. Test MLX end-to-end on real hardware
MLX is wired and compiles, but it **cannot run in the iOS Simulator** (no Metal GPU) — it's gated to `.unavailable` there. Verify on:
- **Apple-silicon Mac** (primary): select MLX in Settings, send a message, watch the model download (progress overlay) then stream.
- **Physical iPhone** (secondary): expect a smaller model; keep `GPU.set(cacheLimit:)` low (already 20 MB on iOS).

### 3. Multi-turn quality
Both MLX and Foundation Models currently flatten the conversation into a single prompt string (`flatten(_:)`). For better multi-turn behavior, switch to:
- **MLX**: the `ChatSession(_:instructions:history:)` initializer with `[Chat.Message]`, or hold one long-lived `ChatSession` per conversation to avoid re-prefill.
- **Foundation Models**: keep one `LanguageModelSession` alive per conversation (it tracks its own transcript).

---

## Medium value

### 4. Persist chat history
Conversations live in memory in `ChatStore`. Add SwiftData (a `@Model ChatMessageEntity`) and restore on launch. The plan deliberately dropped SwiftData for v1 simplicity — re-add it here.

### 5. Core ML backend — decide its role
`CoreMLEngine` is an honest placeholder (reports unavailable for chat). Either:
- bundle a real Core ML model for **embeddings/classification** (e.g. a sentence-embedding model) and wire a RAG/search feature, or
- hide Core ML from the backend picker until it does something.

### 6. Hub discovery
The base URL is fixed in Settings. Add Bonjour/mDNS discovery (`NSBonjourServices`) so the app finds the hub automatically on the LAN.

---

## Lower value / future

- **Voice input** — wire Whisper (the AIOS `speech_to_text` config block exists hub-side) for spoken commands.
- **Screen viewer** — embed noVNC/Guacamole instead of just opening `vnc://`/`rdp://` URLs from the Hub tab.
- **visionOS** — `SUPPORTED_PLATFORMS` still lists `xros`; either test/support it or drop it.
- **Report node capability to the hub** — surface the active backend's `aiosCompatibility` (`mlx`/`cpu`) back to AIOS so the hub's router can account for this node.
- **Non-local hub over HTTP** — if you point the base URL at a non-loopback IP over plain HTTP, add an `NSExceptionDomains` entry (today only `NSAllowsLocalNetworking` is set).

---

## Automated review

A multi-agent adversarial review (networking contract, concurrency/memory, inference logic, SwiftUI/cross-platform, security/privacy) was run against the new code. Any confirmed findings are listed below.

<!-- REVIEW_FINDINGS -->
Current repo audit on 2026-06-14:

- `xcodebuild -scheme "AI Interconnect" -project "AI Interconnect.xcodeproj" -configuration Debug -destination "platform=macOS" build` succeeded.
- `xcodebuild -scheme "AI Interconnect" -project "AI Interconnect.xcodeproj" -configuration Debug -destination "platform=macOS" test` succeeded: 41 app/unit tests plus 4 UI launch/performance executions.
- `xcodebuild -scheme "AI Interconnect" -project "AI Interconnect.xcodeproj" -configuration Debug -destination "generic/platform=iOS Simulator" build` succeeded.
- Repo portability gaps fixed after the audit: checked in a shared Xcode scheme and added `.gitignore` entries for local Xcode/user state.
- Remaining non-blocking items: MLX still needs runtime validation on Apple-silicon hardware/physical iPhone after first model download; Core ML is still a placeholder for chat; `SUPPORTED_PLATFORMS` still lists visionOS even though this pass only verified macOS and iOS Simulator.
