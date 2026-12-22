# Design: AI DevOps Teammate — Frontend

**Date:** 2026-12-22
**Status:** awaiting approval
**Repo root:** `AI Devops Teammate/`

## Intent

A website where a user signs up, logs in, and chats with the Kubernetes-teammate workflow running in self-hosted Sim. The browser never talks to Sim with a credential it can see: a thin Node backend (BFF) owns the Sim API key and streams the workflow's answers through. The look is an abstract, monochrome deep-space theme — creative, not a realistic galaxy.

## Goals

- Real email/password **sign up and login** (JWT session in localStorage)
- **Chat page**: type a message → teammate answers with streamed output; knowledge/skill/MCP all reachable through the existing workflow
- **Settings page**: account info, logout, backend/workflow connection status
- **Monochrome space theme**: near-black canvas, starfield, grayscale UI, single glow accent, Space Grotesk type — full-bleed layout per the vault recipe
- Everything runs locally: Vite dev server + one Node process + existing Sim stack

## Non-goals

- OTP / email delivery / password-reset flows (no mail service; email+password only)
- Multi-conversation history, sync across devices, or a conversation sidebar (v1 keeps one live conversation, restored from localStorage)
- Deployment off localhost, HTTPS, domains
- Admin panel, user management UI
- Calling any Sim API other than workflow execute **plus two read-only status calls** (`GET /api/health`, `GET /api/workflows/{id}/deploy`) — *reviewer Q1 resolved: these power Settings' connection section; active model name comes from BFF env (`SIM_MODEL`), never fetched*

## Anti-goals

- **No fake login** — auth must be real, server-validated
- **No Sim API key in the browser bundle** — ever
- No heavyweight UI kit (no MUI/Chakra/Ant) — hand-rolled Tailwind, per vault
- No photorealistic galaxy art, no rainbow nebulae — monochrome discipline

## Constraints

- Stack per [[JS-TS Default Stack]]: Node 26 + npm + TypeScript; frontend Vite + React + Tailwind v3 + react-router (per [[Structured Frontend with Auth and Dynamic UI]])
- Sim execute endpoint: `POST http://localhost:3000/api/workflows/891d6480-457d-4e31-8c4a-28d3aae40dba/execute`, CORS `*`, accepts API-key auth (`X-API-Key` or `Authorization` — both CORS-allowed; builder verifies which Sim workspace keys use), supports `stream: true` (SSE)
- Local model ceiling ≤4 B (agent runs `qwen3:4b` — see project constraint); slow first tokens are acceptable, streaming matters
- Vault UI rules: full-bleed (`px-4…lg:px-10`, no narrow max-w), split-screen auth collapsing at `lg`, `h-11` control heights, code/text wraps never clips, verify UI with Playwright geometry not screenshots

## Approaches considered

| # | Approach | Verdict |
|---|---|---|
| 1 | **Own Node BFF + React client** — real JWT auth, Sim key server-side, SSE pass-through | **Chosen** — only option with real login *and* a hidden key, both halves match proven vault patterns |
| 2 | Static frontend calling Sim directly (mock login, key in bundle) | Rejected — fake auth + exposed key |
| 3 | Piggyback on Sim's better-auth | Rejected — Sim cookies are cross-origin blocked (`allow-credentials: false`), so a proxy is needed anyway; fragile coupling |

## Architecture (decided)

```
Browser  ── Vite/React (:5173)
   │  fetch: /api/auth/* , /api/chat   (JWT Bearer, same-origin via Vite proxy)
   ▼
BFF  ── Express + TS (:5174, Vite proxies /api → it)
   │  signup/login → users.json (scrypt hashes)
   │  /api/chat → SIM_API_KEY (server env only) → Sim /execute (stream) → SSE pass-through
   ▼
Sim (:3000) → workflow Kubernetes-teammate → Ollama qwen3:4b + k8s MCP + knowledge base
```

### Auth (decided)

- **Sign up / sign in only** — one `AuthPage` component with `mode: 'sign-in' | 'sign-up'` (the vault's four-mode machine trimmed to two; no otp/forgot)
- Passwords: **scrypt** via `node:crypto` (salted, timing-safe compare) — zero native deps
- Session: **HS256 JWT** hand-rolled with `node:crypto` (~30 lines, no jsonwebtoken dep), 7-day expiry, secret from env
- User store: **`server/data/users.json`** — {id, email, passwordHash, createdAt}; atomic write; fine at demo scale (swap to SQLite later if needed)
- Contract: `POST /api/auth/signup` · `POST /api/auth/login` → `{token, email}`; `GET /api/me` → identity; errors `{detail}` parsed by api.ts per vault

### Chat (decided)

- `POST /api/chat` **{message, history}** with JWT → BFF:
  1. **Stateless** — *reviewer Q3 resolved: the client owns conversation state* (restored from localStorage). The BFF keeps no server-side Map, so a dev-server restart can never silently desync the UI from the model's context. History = last ~6 turns, `[{role, content}]`, capped in size (~8 KB) and validated by the server
  2. Calls Sim execute with `{input: "<history as context>\n\nUser: <message>", ...}` (verified-working object-input shape: `{input: string, conversationId}`) + API key
  3. **Passes Sim's SSE frames through** as SSE to the browser (`text/event-stream`); browser reads with fetch-reader and appends tokens live
- Conversation threading: the object input carries a `conversationId` (uuid per browser conversation, from localStorage). Builder checks whether execute threads on it and trims the inline history if so — enhancement, not blocker
- Fallback: if the stream errors mid-run, BFF returns what it has plus an error event; UI shows a retry affordance
- Timeout: 180 s (local model + tools can be slow); UI shows a "thinking / calling tools" status line from tool frames when present

### Settings (decided)

- Sections: **Account** (email, member-since, logout) · **Connection** (BFF health, Sim reachable?, workflow id + deployed version, active model name) — read from `GET /api/status` aggregated by BFF
- No editable knobs in v1 (theme is fixed monochrome; model changes happen in Sim)

## UI system (decided)

- **Theme "monochrome galaxy"**: `#050507` base; grayscale scale for surfaces (`white/5` panels, `white/10` borders); **one accent: cold white glow** (no hue, or at most a whisper of ice-blue). Starfield = lightweight canvas of static/twinkling dots; fixed radial glow behind content; faint orbital arc lines as the only "galaxy" abstraction
- **Type**: Space Grotesk (Google Fonts) for UI, JetBrains Mono for code/inputs-that-are-mono; uppercase `text-xs tracking-wide` section labels
- **Layout**: full-bleed; auth = split-screen (brand panel with starfield + feature list | form), chat = header bar + message column (max-w-3xl centered *inside* full-bleed shell) + sticky composer; settings = 2-col grid collapsing to 1
- **Messages**: user = right-aligned subtle panel; assistant = left, wider, with `whitespace-pre-wrap break-words`; tool/thinking activity collapses into a small status chip row above the streaming bubble
- **Motion**: minimal — fade/slide-in on message mount, spinner states, star twinkle; respect `prefers-reduced-motion`

## File layout (decided)

```
AI Devops Teammate/frontend/
├── package.json  ·  vite.config.ts  ·  tailwind.config.js  ·  tsconfig.json
├── .env.example              # SIM_BASE_URL, SIM_WORKFLOW_ID, SIM_API_KEY, JWT_SECRET, PORT
├── server/
│   ├── index.ts              # Express app: auth routes, /api/chat, /api/status, static in prod
│   ├── auth.ts               # scrypt + JWT + users.json store
│   ├── sim.ts                # execute client + SSE pass-through
│   └── data/users.json       # gitignored
└── src/
    ├── api.ts                # choke point: token helpers, api<T>(), SSE chat call, ApiError
    ├── App.tsx               # routes: /login /signup open; / and /settings inside <Protected>
    ├── pages/                # AuthPage.tsx · Chat.tsx · Settings.tsx
    └── components/           # Navbar.tsx · AuthLayout.tsx · Starfield.tsx · MessageBubble.tsx
```

Rule from the vault stays: **one file per screen, one file per shared shell, zero business logic in components that `api.ts` (client) / `sim.ts` (server) can own.**

## Verification (decided)

- **Server**: `node:test` — auth (signup→login→401s, wrong password, duplicate email), JWT round-trip, chat proxy against a mocked Sim (stream re-emission, Sim-down error path)
- **UI**: Playwright — geometry checks per vault (`getBoundingClientRect` for split-screen collapse, `scrollWidth === clientWidth` on message bubbles, mobile display toggles); snapshot before judging (data-load races)
- **E2E smoke**: one scripted login → send "hi" → assert a streamed reply arrives from the real workflow

## Prerequisites / open items for the builder

1. **Sim workspace API key** — create in Sim (Settings → API keys) or mint backend-side; goes in `frontend/.env` (gitignored). *Not yet created.*
2. Verify Sim's exact API-key header (`X-API-Key` vs `Authorization: Bearer`) against a live call; both are CORS-allowed
3. Confirm `qwen3:4b` model flip + redeploy in Sim happened before E2E (background task at time of writing)
4. `SIM_WORKFLOW_ID=891d6480-457d-4e31-8c4a-28d3aae40dba`

## What's left to the builder

Everything implementation-side: scaffolding, all files above, tests, the Playwright geometry pass, and the two verification items (API-key header format, conversationId threading). Design decisions are settled; surprise the builder should expect: Sim's SSE frame shapes (parse defensively — pass through unknown frame types untouched rather than dropping them).
