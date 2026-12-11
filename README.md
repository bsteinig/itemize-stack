# Itemize

**Know what you own, where it belongs, and what is checked out.**

**Status:** Closed Beta — Invite Only · **Hosted instance:** [itemize.oceanus.sh](https://itemize.oceanus.sh) *(invite-only access; a public demo sandbox is planned)*

Itemize is a workspace-scoped personal inventory application built around three
core node types — **Items**, **Categories**, and **Locations** — linking
physical spaces and portable containers to structured digital records, QR scan
labels, AI photo ingestion, and checkout tracking.

![Itemize dashboard showing the Home Workshop workspace, inventory metrics, alerts, favorites, and top categories](docs/assets/dashboard.png)

---

## Core Workflow

1. **Photograph it** — Upload a photo of a shelf, drawer, or storage bin.
   Google Gemini extracts structured item proposals with bounding-box crop
   previews, automatic unit grouping, per-item regeneration with reviewer
   notes, and a *Check with photo* mode that reconciles a location or container
   against what is actually there.
2. **Organize and nest it** — Assign items to **Categories** (which define
   per-category typed metadata schemas and can suggest properties with AI) and
   **Locations**. Nest items inside portable containers up to 5 levels deep —
   contained items inherit their parent's location automatically and stay in
   sync when a container moves.
3. **Label it** — Generate printable QR labels encoding `<origin>/t/<code>` for
   items and locations. Scanning jumps directly to a place's scan view to
   confirm items are still present, flag missing items, or relocate items in
   one tap.
4. **Find and track it** — Locate anything with BM25 full-text search, the
   keyboard command menu (`⌘K`), location freshness states, an interactive
   inventory relationship graph, and item checkouts with optional Web Push
   return reminders.

---

## Inside Itemize

### Inventory List & Filtering
Filter and sort workspace items by condition, quantity, category, location,
tags, or freshness, with bulk add and one-click photo ingestion.

![Items list view showing Home Workshop inventory with condition badges, quantities, and Add from photo action](docs/assets/items.png)

### Typed Category Schemas & Location Freshness
Each category defines typed custom properties (`text`, `number`, `checkbox`,
`date`, `json`, `select`, `multi-select`, `user`) rendered inline on item
detail pages alongside parent containment, checkout controls, and location
verification.

![Item detail page for 16 oz claw hammer showing Tools category typed properties, location freshness controls, and checkout action](docs/assets/item-detail.png)

### Interactive Inventory Graph
Explore relationships across items, nested containers, categories, and storage
locations in a force-directed graph with layer toggles and zoom controls.

![Interactive inventory graph showing connected items, categories, and storage locations in Home Workshop](docs/assets/graph.png)

---

## Architecture & Stack

Production deploys as a single unified application container serving both the
GraphQL/REST API and the built React SPA on the same origin behind Traefik,
paired with PostgreSQL 16.

```mermaid
flowchart LR
  Web["React Web SPA (PWA)"] --> Traefik["Traefik (TLS & Routing)"]
  iOS["SwiftUI iOS Client (in progress)"] --> Traefik

  subgraph Container["Unified App Container (itemize-stack)"]
    Fastify["Fastify 5 + Static SPA"]
    GQL["Mercurius GraphQL + DataLoaders"]
    Auth["Better Auth (Cookies + Bearer)"]
    Fastify --> GQL
    Fastify --> Auth
  end

  Traefik --> Fastify
  GQL --> PG["PostgreSQL 16 (Drizzle ORM + BM25)"]
  Fastify --> Media["Media Volume (historical assets)"]
  Fastify --> Gemini["Google Gemini AI (stateless photo ingestion)"]
  PG -.-> Azure["Azure Blob Storage (DB + Media Backups)"]
  Media -.-> Azure
```

| Layer | Technologies |
| --- | --- |
| Backend | Node.js 24 LTS, TypeScript, Fastify 5, Mercurius GraphQL, DataLoader, Drizzle ORM, Zod |
| Frontend | React 19, TypeScript, Vite, TanStack Router & Query, Tailwind CSS v4, Radix UI / shadcn, Recharts, `react-force-graph-2d` |
| Native Mobile | SwiftUI iOS client *(in active specification and development, outside V1.0)* |
| Database & Search | PostgreSQL 16, Drizzle append-only migrations, BM25 full-text search |
| Authentication | Better Auth (HttpOnly cookies + signed bearer tokens), Google, GitHub, generic OIDC, PKCE-style native handoff |
| AI Ingestion | Vercel AI SDK (`@ai-sdk/google`), Google Gemini multimodal extraction, per-user monthly quotas |
| Packaging & Ops | Multi-stage Docker image, Docker Compose, Traefik TLS, Web Push (VAPID), automated Azure Blob backups |

---

## Engineering Highlights

- **Processor-only Gemini photo ingestion:** Uploads are analyzed in
  application memory rather than written to persistent storage. Active reviews
  use creator-bound, tab-held review keys with 24-hour expiry cleanup,
  transactional single-item and *Accept All* commits, and per-user UTC monthly
  AI operation quotas.
- **Multi-tenant RBAC & Better Auth:** All reads, writes, nested containers,
  bulk operations, and media endpoints enforce workspace membership and role
  checks at API boundaries. Production supports Google, GitHub, and generic
  OIDC sign-in, an invite-only allowlist policy, and short-lived single-use
  code exchange for native iOS bearer sessions.
- **Typed category schemas & inherited container locations:** Category property
  definitions enforce types and select option resolution transactionally across
  inline edits, bulk imports, and photo review. Assigning or moving a container
  cascades its location across nested contents (up to 5 levels) with explicit
  history entries.
- **Responsive web & 11" iPad UX:** Online-first installable PWA with adaptive
  desktop, tablet, and mobile layouts, Golos Text + OKLCH light/dark tokens,
  keyboard-first navigation (`⌘K`), location freshness confirmation, and
  PostgreSQL-backed Web Push return reminders.
- **Single-container packaging & coupled backups:** One multi-stage Docker
  image serves the API and content-hashed SPA assets same-origin with no nginx
  in production. Automated Azure backups quiesce the app briefly to capture
  matching PostgreSQL dumps and media archives with SHA-256 verification.

---

## Repository Note

`itemize-stack` is the public project home, deployment and orchestration layer,
and documentation hub for Itemize. While Itemize is in active development
toward V1.0, the application submodules (`itemize-web`, `itemize-graphql`,
`itemize-iOS`) and GHCR container images remain private.

---

## Documentation

| Document | Scope |
| --- | --- |
| [Feature behavior](docs/features.md) | Cross-cutting product behavior: auth transports, onboarding tour, container locations, photo ingestion, checkouts & Web Push, PWA, workspace ZIP transfer |
| [Production deployment](docs/deployment.md) | Unified container architecture, Traefik routing, environment variables, identity providers, AI quotas, upgrades, and rollback |
| [Automated Azure backups](docs/azure-backups.md) | Coupled PostgreSQL + media snapshots, cron scheduling, SHA-256 verification, and restore runbook |
| [Local development runbook](docs/development.md) | Contributor setup, `./dev.sh` workflows, LAN testing, fixtures, quality gates, and documentation map *(requires private submodule access)* |
| [Product & design context](docs/context/) | Product vision, v2 conceptual design document, and brand identity guide |
| [Development proxy](gateway/README.md) | Local same-origin nginx proxy configuration |
| [Scripts reference](scripts/README.md) | Development, quality-check, and Azure backup scripts |

