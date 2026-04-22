# Phase 05: Backend Graph API - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-04-06
**Phase:** 05-backend-graph-api
**Areas discussed:** Node metadata, Tag representation

---

## Node Metadata

| Option | Description | Selected |
|--------|-------------|----------|
| Minimal | id, label, type, connectionCount only. Fetch more later if needed. | ✓ |
| Include entity colors | add color field for categories and tags (items/locations use type-based color) | |
| Include colors + image URLs | add color for categories/tags + thumbnailUrl for items | |
| You decide | agent's discretion on what extra fields to include | |

**User's choice:** Minimal — keep the API lean for v1, extend later if Phase 06 needs more data.
**Notes:** User prefers a minimal approach, adding fields as needed rather than over-fetching from the start.

---

## Tag Representation

| Option | Description | Selected |
|--------|-------------|----------|
| Edges only | tags create edges between items, not visible as nodes | ✓ (initially) |
| Nodes + edges | tags appear as a 4th node type like categories/locations | |

**User's choice:** Initially selected "edges only" but after discussing the noise problem (n² edges for shared tags), chose to **skip tag edges entirely for v1**. Three edge types only: category, location, parent-child. Tags deferred to v1.2 as toggleable nodes.
**Notes:** Key insight: tag-based item-to-item edges create combinatorial explosion (10 items sharing a tag = 45 edges). Deferring entirely is cleaner than noisy edges.

---

## Agent's Discretion

- Query performance strategy (single vs multiple queries, join strategy)
- Edge validation (no edges referencing soft-deleted entities)
- connectionCount computation approach
- GraphQL type naming conventions

## Deferred Ideas

- Tag nodes and tag edges — deferred to v1.2 milestone
- Node metadata enrichment (colors, thumbnails) — add when needed
- Server-side graph filtering — add if client-side proves insufficient
