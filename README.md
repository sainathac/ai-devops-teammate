> An AI DevOps teammate that investigates Kubernetes issues — self-hosted, fully local, grounded in your own runbooks.

# AI DevOps Teammate

![Sim](https://img.shields.io/badge/Sim-self--hosted-3B3B3B?labelColor=1A1A1A)
![Ollama](https://img.shields.io/badge/Ollama-qwen3%3A4b-444444?logo=ollama&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-v1.33%2Fv1.34-326CE5?logo=kubernetes&logoColor=white)
![MCP](https://img.shields.io/badge/MCP-23--tools-6E7681)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-4169E1?logo=postgresql&logoColor=white)

A no-code agent built on **[Sim](https://github.com/simstudioai/sim)** that combines the three pillars of a useful ops assistant:

- **Skills** — a `kubernetes-skill` scoped to Kubernetes v1.33/v1.34, Helm v3, Argo CD, NGINX Ingress, and Prometheus & Grafana, so advice stays version-appropriate
- **MCP** — a live `kubectl`/Helm tool surface (23 tools) bridged into Sim, acting on a real cluster with policy-gated calls
- **RAG** — a `pod-investigation` knowledge base built from the official kubernetes.io debugging docs plus SRE investigation methodology, embedded locally and retrieved per question

Everything runs on your machine: Sim self-hosted in Docker, Ollama for the chat model (`qwen3:4b`) and embeddings (`embeddinggemma`), and an MCP bridge wiring Flux159's Kubernetes MCP server into the workflow.

## Architecture

```
User chat (Sim UI)
   │
   ▼
Workflow:  Start ──► knowledge (RAG search) ──► Agent (qwen3:4b)
                                                 │  skill: kubernetes-skill
                                                 │  prompt: SRE investigation method
                                                 ▼
                                   MCP bridge (supergateway :8080)
                                                 │
                                   mcp-server-kubernetes (kubectl + Helm)
                                                 │
                                          kind / any cluster
   Ollama (localhost:11434) ◄── chat model + KB embeddings (local, free)
```

## Quickstart

**Prerequisites:** Docker, Node.js 20+, [Ollama](https://ollama.com), kubectl + Helm v3

```bash
git clone https://github.com/sainathac/ai-devops-teammate.git
cd ai-devops-teammate

# 1. Start Sim
cd sim
cp .env.example .env        # fill the <...> secrets (openssl rand -hex 32)
docker compose up -d
open http://localhost:3000  # sign up, create your workspace

# 2. Local models (chat + embeddings)
ollama pull qwen3:4b
ollama pull embeddinggemma

# 3. MCP bridge (kubectl/Helm tools for the agent)
./mcp-bridge.sh             # serves Streamable HTTP on :8080
```

Then in Sim: register the MCP server (`Settings → MCP tools → http://host.docker.internal:8080/mcp`), create the `kubernetes-skill` from [prompt-section/](prompt-section/), upload [knowledge-base/pod-investigation-knowledge-base.md](knowledge-base/pod-investigation-knowledge-base.md) to a new knowledge base (`KB_EMBEDDING_MODEL=ollama/embeddinggemma`), and wire the workflow **Start → Knowledge → Agent** with the system prompt from [prompt-section/final-system-prompt.md](prompt-section/final-system-prompt.md).

## What's in the box

| Path | What it is |
|---|---|
| `sim/` | Docker Compose stack for self-hosted Sim + MCP bridge script + `.env.example` |
| `knowledge-base/` | The RAG document (official k8s debugging docs + investigation methodology), ready to upload |
| `prompt-section/` | The agent's final system prompt + the extracted SRE methodology it was built from |
| `docs/superpowers/specs/` | Design notes (incl. a parked frontend design) |

## Tech stack

| Layer | Choice |
|---|---|
| Agent platform | Sim (self-hosted, Apache-2.0 core) |
| Chat model | `qwen3:4b` via Ollama — local, tool-calling, ≤4 B for 16 GB Macs |
| Embeddings | `embeddinggemma` via Ollama — local, free, 768-dim |
| MCP server | [Flux159/mcp-server-kubernetes](https://github.com/Flux159/mcp-server-kubernetes) behind supergateway |
| Store | Postgres 17 + pgvector (inside the Sim stack) |

## Configuration

All configuration lives in `sim/.env` — see [sim/.env.example](sim/.env.example) for every variable and how to generate its secret. Notables: `KB_EMBEDDING_MODEL` (local embeddings), `EGRESS_ALLOWED_HOSTS=host.docker.internal` (lets Sim reach the MCP bridge), `OLLAMA_URL` (points Sim at local Ollama).

## Contributing

Issues and PRs welcome — see [CONTRIBUTING.md](CONTRIBUTING.md).

## Maintainers

[@sainathac](https://github.com/sainathac)
