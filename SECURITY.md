# Security

AI Interconnect is **local-first by design**: inference runs on-device, private data
and credentials stay on the device, and the app itself sends nothing to a cloud
service. The hard, security-critical work is **delegated to Apple's platform
security** — designed and maintained by Apple's security engineering — rather than
re-implemented here. This app adds only thin, auditable glue on top.

## Trust model — who secures what

| Concern | Owned by | In this app |
| --- | --- | --- |
| Code signing, notarization, provisioning, distribution review | **Apple** (signing + App Review) | The project just carries a `DEVELOPMENT_TEAM`; integrity is Apple's pipeline. |
| App Sandbox enforcement | **Apple** (macOS/iOS kernel) | Requests only `com.apple.security.network.client` (outgoing connections). |
| Credential storage | **Apple Keychain / Secure Enclave** | The AIOS bearer token is stored via `KeychainStore.swift`, never in source or UserDefaults. |
| On-device model safety / guardrails (Apple Intelligence) | **Apple Foundation Models** | The app calls `SystemLanguageModel`; Apple owns the model and its safety behavior. |
| Transport security (TLS / ATS) | **Apple** (URLSession / App Transport Security) | Plain HTTP is permitted **only** to the local LAN hub via `NSAllowsLocalNetworking`. |
| Hardware key protection / attestation | **Apple Silicon (Secure Enclave)** | — |

**What the app is responsible for** (kept small and reviewable):

- Honoring the AIOS hub's security contract — bearer token on every POST, **never
  sending an `Origin` header**, and treating `{ok:false}` logical errors safely
  (`AIOSClient.swift`).
- **No hardcoded personal data** — real IPs, tokens, and model URLs live in the app UI
  and Keychain, never in source.
- **Dry-run by default** for any device control (real actions require the hub operator
  to opt in, hub-side).

## Reporting a vulnerability

- **In this app** (the AIOS client, a leaked secret, a logic flaw): please report it
  privately — open a private security advisory on this repository or contact the
  maintainer. Don't open a public issue for an unfixed vulnerability.
- **In an Apple framework or the platform** (Foundation Models / Apple Intelligence,
  Keychain, the App Sandbox, Secure Enclave, URLSession/ATS): report it to **Apple
  Security** at https://security.apple.com — that is Apple's domain to triage and fix,
  not something this project can patch.

## Local network exposure (read this if you self-host a model server)

If you run a local model server (e.g. Ollama) bound to `0.0.0.0:11434` so your phone
and other devices can reach it, that server is reachable by **anything on your LAN and
has no authentication**. Keep it on a trusted home network; never expose it to the
public internet (use a VPN/WireGuard for remote access). Treating a real machine
address as sensitive — and keeping it out of public repos — is good hygiene.
