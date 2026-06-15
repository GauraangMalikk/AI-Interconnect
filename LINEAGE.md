# Lineage — a credit trail for the people who built AI

> AI is not a machine you run. It is the largest collaboration in human history —
> thousands of people, across decades and continents, most of whom never met, each
> adding one idea the next person built on. When you send a message in this app, you
> are running the accumulated work of all of them.
>
> The **Lineage** library keeps that trail visible, so the credit doesn't disappear
> into the weights.

This is the part of AI Interconnect that answers a simple question: **who actually
built this?** Not the app — the *intelligence*. Every backend here (MLX, Apple
Intelligence, Core ML) stands on a chain of human breakthroughs. Lineage links each
feature → the works it stands on → the people who made them → their work, so you can
follow the credit by hand.

You reach it from the **Lineage** tab in the app.

---

## How it's structured

It's a small credit graph with three node types, defined in
[`LineageModels.swift`](AI%20Interconnect/Models/LineageModels.swift) and populated in
[`LineageLibrary.swift`](AI%20Interconnect/Lineage/LineageLibrary.swift):

| Node | What it is |
| --- | --- |
| **Person** | A human (or team) being credited — name, what they're known for, where they worked, and a link to learn more. |
| **Work** | A paper / technique / system / model they created. Credits one or more people, and records a citable source. |
| **Thread** | A capability in *this app*, told as an ordered trail of works — foundation to frontier. |

The app reads this in [`LineageStore.swift`](AI%20Interconnect/Store/LineageStore.swift),
which walks the graph in both directions: from a feature down to its people, and from
a person back up to everything here that stands on their work.

The whole library round-trips to JSON (`LineageLibraryData`), so it can be exported,
shared, or imported — it isn't locked inside the app.

---

## The trails today

- **How a model learns to talk** — the shared spine under every backend: the neuron
  (McCulloch & Pitts, 1943) → the perceptron (Rosenblatt, 1958) → backpropagation
  (Rumelhart, Hinton & Williams, 1986) → LSTM (Hochreiter & Schmidhuber, 1997) →
  attention (Bahdanau, Cho & Bengio, 2014) → the Transformer (Vaswani et al., 2017)
  → instruction following (Ouyang et al., 2022).
- **When you chat with the MLX backend** — Transformer + Chinchilla + GPTQ
  quantization + the Qwen / Llama open-model teams + Apple's MLX framework.
- **When you chat with Apple Intelligence** — Transformer + RLHF + InstructGPT +
  Apple's Foundation Models team.
- **The Core ML backend's roots** — the vision lineage: perceptron → LeNet → AlexNet.
- **Making training work**, **turning words into tokens**, **why models keep getting
  better and smaller** — the quiet load-bearing techniques.
- **This app, the collaboration continued** — the self-referential thread. The trail
  doesn't end at the frontier labs; it continues every time someone builds on the
  work and adds their thread. Including this one.

---

## Contribute — add yourself, or someone whose work was left out

This is a living library, and it is meant to be added to. The attribution here is
curated and **incomplete by nature** — author lists are deep, and someone is always
missing. That's not a flaw to hide; it's an open invitation.

To add a contribution, edit
[`LineageLibrary.swift`](AI%20Interconnect/Lineage/LineageLibrary.swift):

1. **Add the person** to `people` (skip if they're already there):
   ```swift
   LineagePerson(id: "lastname", name: "Full Name",
       knownFor: "One line on what they're most known for in this trail.",
       affiliation: "Where they did the work",
       link: u("https://en.wikipedia.org/wiki/Their_Page")) // only if you're sure it's right
   ```
2. **Add the work** to `works`, crediting them by id:
   ```swift
   LineageWork(id: "thing-year", title: "What they made",
       year: 2024, kind: .paper,
       summary: "What it contributed, in one or two plain sentences.",
       creditIDs: ["lastname"],
       source: "arXiv:XXXX.XXXXX or venue",
       link: u("https://arxiv.org/abs/XXXX.XXXXX"))
   ```
3. **Reference the work** from the relevant `thread` so it shows up in a trail.

### House rules

- **Real people, real works.** Don't invent credit.
- **Cite the source.** Keep `source` citable (paper + venue, repo, or model card).
- **Only link when you're sure.** A wrong link points credit at the wrong person —
  worse than no link. Leave `link` off if you're not confident.
- **Omissions aren't slights.** If you were left out, or you know someone who was,
  that's exactly the kind of PR this library is for.
- **The build enforces the graph.** Every id reference is checked by
  [`LineageTests.swift`](AI%20InterconnectTests/LineageTests.swift) — dangling or
  duplicate ids fail the tests, so the library can't quietly rot as it grows.

---

## Why this matters

You can't shake the hand of a model. But you can know whose hands built it. Keeping
that trail is a small act of remembering that intelligence didn't fall out of the
sky — people made it, one idea at a time, and they deserve to be named.

If you're reading this, you can be part of it too. Add a name. Pass the thread on.
