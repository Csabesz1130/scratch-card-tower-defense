# Foilbound Strategy: Zero-to-Cheap Vibe-Coding

This document captures the intended **zero-to-cheap vibe-coding** strategy for building a small commercial-ready prototype like Foilbound. It is a practical plan, not a promise that every tool or price below will remain current.

> **Verification note (important):** Model names, free tiers, rate limits, licensing terms, prices, and product availability change frequently. Treat specific model versions, tiers, and dollar figures below as **examples to verify before relying on them**. Check official provider pages, license files, and platform pricing before spending money or shipping assets.

## 1. AI-Native Engine Stack

### Primary: LÖVE + Lua

Use **LÖVE (Love2D) + Lua** as the default stack for a small 2D game:

- **Fast iteration**: tiny runtime, simple file structure, quick launch.
- **AI-friendly code**: Lua is compact and easy for agents to modify in small files.
- **Portable builds**: desktop targets are straightforward; web demos are possible through love.js pipelines.
- **Testable core**: keep gameplay in pure Lua modules (`src/core`) with no engine calls, so balance sims and CI can run headless.

### Alternative: TypeScript + PixiJS / Kaplay

If web-first distribution matters more than native desktop packaging, a **TypeScript + PixiJS** or **TypeScript + Kaplay** stack is a reasonable alternative:

- **PixiJS**: strong 2D rendering control, good for custom UI/canvas effects.
- **Kaplay**: higher-level game framework, faster for arcade/prototype loops.
- **Tradeoff**: more tooling/build complexity than LÖVE; browser packaging is easier, but deterministic headless sim discipline must be designed intentionally.

**Rule of thumb:** pick LÖVE for fast native prototype + simple CI; pick TS/web when instant browser play is the primary product surface.

## 2. Free / Cheap Agentic Coding Stack

Use a split between **Architect** and **Workhorse** models.

| Role | Purpose | Typical Use | Cost Target |
|---|---|---|---|
| Architect | Planning, tricky bugs, design review, risky refactors | Specs, architecture checks, final review | Free tier or low occasional spend |
| Workhorse | Routine implementation, tests, boilerplate, data transforms | Small code edits, scripts, localization stubs | Sub-penny to low-cent per task |

### Tooling Examples (Verify Current Availability)

- **OpenCode / Cline / Kilo / Aider**: agentic coding interfaces/editors/workflows. Evaluate based on repo control, diff quality, and cost visibility.
- **Routing strategy**: send high-impact decisions to an Architect; send repetitive implementation to a Workhorse.
- **Free/cheap provider examples to verify**: Groq free/low-cost tiers, OpenRouter `:free` routes where available, Mistral free or trial tiers, Cloudflare AI offerings. Availability, quotas, and model quality vary by date and region.

### Operating Discipline

- Keep a written architecture contract before parallel agent work.
- Assign file ownership to avoid agents overwriting each other.
- Run cheap local checks first: syntax check, unit/sim tests, small balance run.
- Escalate to Architect only when Workhorse output is stuck or risky.

## 3. Zero-GPU Assets

The goal is to avoid buying GPUs by using free hosted compute and commercial-safe asset workflows.

### Image / Concept Generation

Use free GPU notebooks/services where available:

- **HF ZeroGPU / Kaggle free GPUs** - examples of places to run lightweight generation or post-processing. Verify quotas, queue times, and terms.

### Commercial-Safe Model Examples (Verify Licenses Before Shipping)

| Example Model | Why Consider | License / Status to Verify |
|---|---|---|
| FLUX.1 Schnell | Fast draft/concept generation | Commonly cited as Apache-2.0; verify exact checkpoint/license |
| Qwen-Image | Image generation/editing workflows | Commonly cited as Apache-2.0; verify exact model/version |
| HiDream | Open image generation option | Commonly cited as MIT; verify exact checkpoint/license |
| SDXL + CC0 pixel art | Base generation plus hand-curated/public-domain pixel art | Verify SDXL license and ensure pixel art sources are truly CC0 |

> **Do not assume "open" means "safe for Steam shipping".** Verify model license, training-data provenance where relevant, and any platform disclosure requirements.

### Post-Processing Pipeline

- **Pillow + rembg**: crop, clean edges, remove backgrounds, resize, and batch process.
- **Palette-lock pass**: quantize to a controlled palette for cohesive pixel/illustrated look.
- **Manual cleanup**: fix anatomy, text, UI readability, and silhouette clarity.

### Shaders / Polish

- Use simple **GLSL shaders** for foil shine, vignette, hit flashes, and UI juice.
- Prefer shader polish over expensive asset rerolls.

## 4. Audio

### Music

- **ACE-Step 1.5** - example of an MIT-licensed music generation option to evaluate. Verify exact model version, license, and output quality before use.

### SFX

- **Procedural SFX**: jsfxr/ChipTone-style generation for UI bleeps, hits, pickups, and scratch noises.
- **CC0 foley**: supplement with CC0 recordings where procedural sound is weak.
- **In-prototype synthesis**: Foilbound can also synthesize simple runtime SFX, keeping asset dependencies low.

### Audio Hygiene

- Keep source/provenance notes for every external sample.
- Normalize loudness and trim silence.
- Confirm license allows commercial use and redistribution in game bundles.

## 5. Shipping, QA, and Localization

### Headless Balance Sim

Run deterministic, headless simulations before tuning by feel:

```bash
lua sim/headless_sim.lua 10000
```

- Simulates thousands of runs without LÖVE.
- Outputs CSV for balancing relics, wave pacing, economy, and cash-out incentives.
- Catches degenerate strategies early.

### CI / Builds

- **GitHub Actions** for syntax checks, tests, and sim smoke runs on push/PR.
- **Multi-OS builds**: package Windows/macOS/Linux artifacts with makelove or equivalent.
- **love.js web demo**: optional browser build for easy playtests and marketing.

### Localization

- Keep strings in `locales/*.lua`.
- Generate stub locale files with `tools/localize.py`.
- Translate cheaply into ~12 languages using draft machine translation only as a starting point.
- **Human review required** for store text, UI labels, and culturally sensitive phrasing.

### Steam / Store Hygiene

- Be honest in **Steam AI disclosure**: describe what AI tools were used for and what was reviewed/modified by humans.
- Do not use paid services unless intentionally approved; the default plan is free/low-cost tooling.
- Keep receipts/licenses/asset provenance in dev notes.

## 6. End-to-End Budget (Example)

These are rough prototype-planning numbers, not quotes.

| Item | Example Cost | Notes |
|---:|---:|---|
| LÖVE / Lua / GitHub / local tooling | $0 | Open/free core tooling |
| Agentic coding (free tiers + occasional workhorse) | $0-15 | Verify quotas; keep paid usage optional |
| Asset generation compute | $0-10 | Prefer free tiers; small paid burst only if needed |
| Audio/tools/assets | $0-5 | Prefer procedural/CC0/MIT sources |
| Misc. domain/buffer | $0-5 | Optional |
| **Estimated build subtotal** | **~$15-35** | Before platform fees |
| Steam Direct fee | $100 | Paid to Steam; refunded after $1,000 USD sales (verify current policy) |

**Total planning estimate:** ~$15-35 in direct build costs, plus the $100 Steam fee which is typically refunded after reaching the sales threshold. Always verify current Steamworks fees and recoupment rules.