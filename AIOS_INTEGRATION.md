# AIOS Integration Reference

The single source of truth for how **AI Interconnect** (this app) talks to the **AIOS hub**, distilled from
the AIOS repo (`../AIOS`) so you don't have to read it all. Use this when building or extending any
hub-facing feature. Where something is **implemented** vs **planned** is called out — the app only talks to
implemented endpoints today; the planned model is context for future routing/privacy features.

> Provenance: `../AIOS/aios_hub/{server,router,actions,security}.py`, `config/devices.example.json`, and
> `docs/{ARCHITECTURE,PROJECT_CONTEXT,DEVICE_CONTROL,SHORTCUTS,HOME_BUILDING_CONNECTION,HARNESS_ARCHITECTURE}.md`.

---

## 1. HTTP API contract (implemented — what `AIOSClient` talks to)

Base URL default `http://127.0.0.1:8088`. Server header `AIOSHub/0.1`.

| Method | Path | Auth | Rate-limited | Returns |
| --- | --- | --- | --- | --- |
| GET | `/api/status` | optional | no | `{ok,name,allow_control,dry_run,auth_required,issues[]}` |
| GET | `/api/devices` | optional | no | `{devices[]}` |
| GET | `/api/scenes` | optional | no | `{scenes[]}` |
| GET | `/api/screens` | optional | no | `{screens[]}` (devices with a control URL) |
| GET | `/api/harnesses` | optional | no | `{harnesses[]}` |
| GET | `/api/topology` | optional | no | `{home_os,building_os,internet_ai,harnesses[],local_ai}` |
| POST | `/api/command` | **yes*** | yes | `{ok,mode,input,result}` |
| POST | `/api/action` | **yes*** | yes | action-result |
| POST | `/api/brightness` | **yes*** | yes | action-result |
| POST | `/api/scenes/{id}` | **yes*** | yes | `{scene,results[]}` |

\* Required only when the hub has a token set. Loopback dev mode needs none.

**action-result shape** (`actions.py` `as_dict()`): `{ok, action, device, dry_run, message, command:[]|null, data:{}}`.
On logical failure the hub returns **HTTP 200** with `{ok:false, error}` — decode it, don't throw.

**`/api/command` `mode`** ∈ `scene | action | screen | screens | wake | brightness | local_ai | unmatched`.
Decode leniently (the headline list omits `screens`/`brightness`); unknown → treat as informational.

---

## 2. Security model the client MUST honor (implemented)

These are enforced server-side (`security.py`); the Swift client already complies — keep it that way:

- **Bearer token**: `Authorization: Bearer <token>` on every POST when a token is set. Store in Keychain.
- **No `Origin` header**: the hub allows requests with *no* Origin (native clients); a present Origin gets
  same-origin-checked against Host. URLSession omits Origin — never add it.
- **POST-only state changes**: GET on `/api/command|action|brightness|scenes/{id}` → **405** (CSRF defense).
- **Host header**: only IP literals, `localhost`, or names in `server.allowed_hosts` are accepted → else **400**.
- **Rate limit**: 60 requests/min per client IP on POSTs → **429** `{ok:false,error:"Rate limit exceeded"}`.
  Back off (the client retries up to 3× with exponential backoff).
- **Body cap**: 1 MB (`MAX_BODY_BYTES`) → 400 if exceeded.
- **401** carries `WWW-Authenticate: Bearer realm="aios-hub"` → prompt for token, retry.
- **Raw actions** (`ssh`,`http`) are refused over the network API unless `server.allow_raw_actions:true`.
- **Dry-run by default**: real control needs both `allow_control:true` in config AND `AIOS_ALLOW_CONTROL=1`
  in the hub's env. Until then every action returns `dry_run:true` — surface that in the UI (already done).

**Audit log** (`server.audit_log`, JSONL) — every accepted state change appends one line:
```json
{"client":"127.0.0.1","dry_run":true,"ok":true,"path":"/api/command","request":{"text":"breakfast"},"ts":"2026-06-14T02:38:53-0400"}
```
`request` is sanitized (command text truncated to 200 chars; action logs `{device,action}`).

---

## 3. Device & capability model

A device declares `capabilities`; the hub only runs an action a device's capabilities (or `commands`) allow.
**Build UI controls strictly from the declared capabilities** (DeviceRow already does this):

| Capability | Action sent | Notes |
| --- | --- | --- |
| `wake` | `wake` | Wake-on-LAN; needs `wake_on_lan.{mac,broadcast,port}`. Broadcast is config-pinned (can't be overridden by request). |
| `brightness` | `set_brightness` (value 0–100) | per-OS scaling below |
| `screen` | `show_screen` | returns control URLs |
| `open` | `open` (target) | param must match `^[A-Za-z0-9._:/?=&%+#@,-]*$` |
| `ssh` | `ssh` (command) | raw — gated by `allow_raw_actions` |
| `http` | `http` (url/method/body) | raw — gated by `allow_raw_actions` |
| `lights`/`smart_home`/`building` | `home_assistant` (service `domain/service` + body) | Home Assistant token stays in hub env, not config |

**Brightness is always sent as 0–100**; the hub scales per device `type` (so the app stays simple):
- **macOS** → `0.0–1.0` float (`value/100`) via the `brightness` CLI over SSH.
- **Linux** → `brightnessctl set <value>%`.
- **Android** → `round(value*255/100)` written with `settings put system screen_brightness` (note: auto-brightness
  overrides it unless `screen_brightness_mode=0`).

**Screen control URLs** (`control` block): `vnc_url`, `rdp_url`, `spice_url`, `web_url` (+ `ssh_user`). The app
opens these via the system (`vnc://`, `rdp://`). iPhone is treated as an **interface only** — iOS won't let a
hub control the iPhone's own screen/brightness.

**Scene** = `{id, name, triggers[], steps[]}`, each step `{device, action, params}`. A `wait` step uses
`params.seconds` and needs no device. Steps run sequentially; a failed step doesn't abort the scene.

---

## 4. The bigger model (planned — context for future app features)

The app already reports each local backend's AIOS **backend-compatibility label** (`mlx`/`cpu`) in the
Topology tab. The full model the hub is built around:

**Three privacy zones** (the Topology tab colors map to these):
- 🟢 **Lab/Home OS (intranet)** — private; raw data + PII stay here. This app is a node in this zone.
- 🟠 **Building OS (extranet)** — shared GPU; data crossing outward must be PII-stripped first.
- 🔴 **Internet AI** — external/cloud; fully anonymized, treated as untrusted.

**Backend labels** every route/skill declares: `mlx` (Apple silicon), `cuda` (NVIDIA), `cpu` (cheap node),
`cloud_optional` (approved external). The app does local `mlx`/`cpu` only; `cuda`/`cloud` are hub concerns.

**Routing priority** (planned in `router.py`): `local CPU → local GPU (mlx/cuda) → building GPU → cloud`,
skipping hot/saturated nodes (thermal-aware) and only reaching cloud when approved + redacted.

**Data classification** (planned classifier, default-deny → `secret`): `secret` (never leaves) ·
`private` (local only, per-request approval) · `derived` (summaries/redacted — may go to building w/ approval) ·
`approved-shared` (cleared docs/synthetic) · `public` (web, when approved).

**Building broker contract** (planned `aios.broker.request.v0`) — what a future "offload to building GPU"
feature would send (mTLS/WireGuard, single-use approval token, schema-validated, size-capped):
```json
{"schema":"aios.broker.request.v0","request_id":"uuid","project_id":"...","task":"embeddings|rag_query|llm_answer|building_model|train_job","privacy_class":"derived|approved-shared","approved_by":"<single-use token>","payload":{...minimized...},"constraints":{"max_latency_ms":8000,"no_retain":true,"backend":"cuda"}}
```
→ If this app ever adds "send to building GPU", it must go through an **approval gate** that shows the user
the exact bytes that will cross and refuses `secret`/`private`. (See `../AIOS/docs/HOME_BUILDING_CONNECTION.md`.)

---

## 5. This app's place in AIOS

AI Interconnect is the **Apple-side trigger surface + local compute node**. The same `POST /api/command`
that a Stream Deck or iPhone Shortcut would call is what the Hub tab's command bar and scene buttons call —
no surface is privileged. The differentiators vs. a thin Shortcut: it also *runs models locally* (MLX / Apple
Intelligence) and shows the routing/topology, making the `mlx`/`cpu` node legible in the wider system.

Natural future surfaces (see `NEXT_STEPS.md`): **App Intents / Siri** (native equivalent of the Shortcut
pattern), **Whisper voice input**, and an **approval gate** before any building-GPU offload.

---

## 6. Deeper detail in the AIOS repo

| Topic | Doc |
| --- | --- |
| System design, layers, command flow | `../AIOS/docs/ARCHITECTURE.md` |
| Thesis, constraints, routing rationale | `../AIOS/docs/PROJECT_CONTEXT.md` |
| Per-device control + brightness scales | `../AIOS/docs/DEVICE_CONTROL.md` |
| Threat model + the security baseline | `../AIOS/docs/SECURITY_REVIEW.md` |
| Privacy boundary + broker contract | `../AIOS/docs/HOME_BUILDING_CONNECTION.md` |
| Harnesses + MLX/CUDA backends | `../AIOS/docs/HARNESS_ARCHITECTURE.md` |
| Shortcuts / Stream Deck trigger surfaces | `../AIOS/docs/SHORTCUTS.md`, `SKILL_STREAMDECK_WIRELESS.md` |
