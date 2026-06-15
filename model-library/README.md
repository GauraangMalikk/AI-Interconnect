# Coding Model Library — in a nutshell

A browsable catalog of **open-weight coding models you can run yourself**, sorted by what
actually matters when you self-host: parameter size, context window, recommended RAM, and
what each one is best at. The full interactive version is [`index.html`](index.html) — open
it in any browser to search, filter by what your machine can run, and sort by newest / lowest
RAM / largest context. This page is the readable summary.

> **Why local, why "home scale"?** Every model here runs **on your own machine** — your code,
> prompts, and data never leave the device. That is the privacy guarantee a cloud API can't give
> you: nothing is sent to a third party, logged, or used for training. The catch is hardware. A
> 16–64 GB Mac or PC is genuinely "home scale" and runs excellent coders. The frontier
> 200B–1T models need a server or GPU cluster — so for most people they're *not* a private,
> home-scale option, and they're flagged as such below.

**RAM figures** assume a ~4-bit (`Q4_K_M`) quant with headroom for context. On Apple Silicon
this is unified memory; on a discrete GPU read it as VRAM. Bigger context = more RAM.

---

## TL;DR — what should I run?

| Your machine | Run this first | Why |
| --- | --- | --- |
| **8 GB laptop** | Qwen2.5-Coder-7B or CodeGemma-7B | Fast inline autocomplete / fill-in-the-middle |
| **16 GB laptop** | ⭐ **gpt-oss-20b** (or Qwen2.5-Coder-14B) | Reasoning + coding on one laptop; adjustable effort |
| **24–32 GB Mac/PC** | ⭐ **Qwen3-Coder-30B-A3B** | The local-harness sweet spot — agentic, tool use, fast MoE |
| **32–48 GB** | ⭐ Qwen2.5-Coder-32B / Devstral Small 2 | Strongest all-round dense coders, long context |
| **64 GB** | ⭐ **gpt-oss-120b** | Near-frontier reasoning that still fits a home box |
| **Server / cluster only** | GLM-4.6, Qwen3-Coder-480B, DeepSeek-V3, Kimi K2 | Frontier-class, but **not home scale** |

⭐ = top pick.

---

## Pick by your hardware (home scale)

### 💻 Laptop — ≤ 16 GB unified / VRAM
The realistic everyday tier for most people. Great for autocomplete, single-file work, and
light agentic tasks.

| Model | Params | Context | Rec. RAM | Best for |
| --- | --- | --- | --- | --- |
| ⭐ **gpt-oss-20b** | 20.9B / 3.6B MoE | 128K | 16 GB | Reasoning + coding on one 16 GB machine, adjustable effort |
| Qwen2.5-Coder-14B | 14B dense | 128K | 16 GB | Most of 32B's quality at half the RAM |
| Qwen2.5-Coder-7B | 7B dense | 128K | 8 GB | Fast autocomplete / FIM, editor inline |
| DeepSeek-Coder-V2-Lite | 16B / 2.4B MoE | 128K | 16 GB | Fast MoE coding on modest hardware |
| Phi-4 (14B) | 14B dense | 16K | 16 GB | Reasoning-heavy logic, punches above its size |
| StarCoder2-15B | 15B dense | 16K | 16 GB | Completion / FIM across 600+ languages |
| CodeGemma-7B | 7B dense | 8K | 8 GB | Lightweight completion + FIM on minimal hardware |
| Codestral 22B | 22B dense | 32K | 16 GB | Completion / FIM, 80+ languages (⚠️ non-prod license) |

### 🖥️ Workstation — 24–64 GB
The strongest *home-scale* tier: a 32–64 GB Mac or a 24 GB+ GPU. This is where serious
agentic coding becomes practical.

| Model | Params | Context | Rec. RAM | Best for |
| --- | --- | --- | --- | --- |
| ⭐ **Qwen3-Coder-30B-A3B** | 30.5B / 3.3B MoE | 256K → 1M | 24 GB (32 comfy) | Agentic coding + tool use, fast MoE — the sweet spot |
| ⭐ Qwen2.5-Coder-32B | 32B dense | 32K → 128K | 24 GB | Strongest all-round 32B coder, refactors, FIM |
| ⭐ Devstral Small 2 (24B) | 24B dense | 256K | 24 GB | Latest local SWE agent, built for tool-driven coding |
| Devstral Small 1.1 (24B) | 24B dense | 128K | 24 GB | Proven open SWE-agent, strong SWE-bench |
| Llama-3.3-70B | 70B dense | 128K | 48 GB (64 comfy) | One model for everything — general + code |
| ⭐ gpt-oss-120b | 116.8B / 5.1B MoE | 128K | 64 GB | Near-frontier reasoning/coding on a 64 GB box |

### 🗄️ Server / cluster — > 64 GB · **not home scale**
Frontier-class open weights. Listed for completeness, but they need a server, a multi-GPU rig,
or a 256 GB+ machine — so they're **not a realistic private, home-scale option** for most people.

| Model | Params | Context | Rec. RAM | Best for |
| --- | --- | --- | --- | --- |
| ⭐ GLM-4.6 | 355B / 32B MoE | 200K | 256 GB+ | Agentic heavyweight, Claude-competitive SWE-bench |
| ⭐ Qwen3-Coder-480B | 480B / 35B MoE | 256K → 1M | 512 GB / multi-GPU | Frontier open agentic coder, repo-scale |
| DeepSeek-Coder-V2 (236B) | 236B / 21B MoE | 128K | 192 GB+ | High-end open coder rivaling closed models |
| DeepSeek-V3 | 671B / 37B MoE | 128K | 512 GB+ / cluster | Frontier general + coding generalist |
| Kimi K2 | 1T / 32B MoE | 128K | Cluster | Trillion-param agentic, top-tier tool use |

---

## Pick by your work

- **Agentic coding & tool use** (an AI that plans, calls tools, edits across files): ⭐ Qwen3-Coder-30B-A3B → ⭐ Devstral Small 2 → ⭐ gpt-oss-120b. *(Server: GLM-4.6, Qwen3-Coder-480B, Kimi K2.)*
- **Everyday code generation & refactors**: ⭐ Qwen2.5-Coder-32B → Qwen2.5-Coder-14B.
- **Editor autocomplete / fill-in-the-middle**: Qwen2.5-Coder-7B, CodeGemma-7B, StarCoder2-15B, Codestral 22B.
- **Reasoning-heavy problems** (algorithms, tricky logic): ⭐ gpt-oss-20b → Phi-4 → gpt-oss-120b.
- **One model for code + general chat**: Llama-3.3-70B. *(Server: DeepSeek-V3.)*
- **Smallest footprint that's still useful**: gpt-oss-20b (16 GB) and DeepSeek-Coder-V2-Lite (16 GB) punch well above their RAM thanks to MoE.

---

## Privacy & licensing notes

- **Local = private.** Nothing leaves your machine. That's the entire reason to prefer these over
  a cloud API for sensitive code or data.
- **Don't undo it by mis-hosting.** If you run a model server (e.g. Ollama) bound to
  `0.0.0.0`, it's reachable by **anything on your LAN with no auth**. Keep it on a trusted home
  network and never expose it to the public internet — use a VPN/WireGuard for remote access.
  See [../SECURITY.md](../SECURITY.md).
- **"Truly open" ≠ everything here.** Most models are Apache 2.0 / MIT. A few have caveats:
  Codestral 22B is **non-production** (Mistral MNPL), Llama-3.3-70B is the Llama Community license,
  and CodeGemma is under the Gemma Terms. Use the 🔓 *Truly open license* filter in
  [`index.html`](index.html) if license freedom matters for your use.

---

## The data / how to extend

The catalog lives in the `MODELS` array at the top of the `<script>` in [`index.html`](index.html) —
one object per model, with a commented field guide. Add an object and it auto-sorts, filters, and
tiers itself. Specs come from model cards and provider docs (Hugging Face, Qwen, Mistral, DeepSeek,
OpenAI, Z.ai, Moonshot, Meta, Microsoft, Google, BigCode); RAM figures are practical estimates,
not guarantees — verify against your own runtime.

*Currently cataloged: 19 models across 9 families. 8 run on ≤16 GB.*
