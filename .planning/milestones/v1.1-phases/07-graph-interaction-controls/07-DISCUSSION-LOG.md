# Phase 07: Graph Interaction & Controls - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.

**Date:** 2026-04-12
**Phase:** 07-graph-interaction-controls
**Areas discussed:** Highlight & selection, Toggle controls UI, Legend design

---

## Highlight & Selection Behavior

| Decision | Options Considered | Selected |
|----------|-------------------|----------|
| Hover dimming | 20% opacity / gray out entirely / subtle glow only | 20% opacity ✓ |
| Edge highlight | thicken+brighten connected / hide unconnected / no edge change | thicken+brighten ✓ |
| Click select | subtle ring / sticky neighborhood / bold border+scale | subtle ring ✓ |
| Double-click | immediate navigate / transition animation / popover then navigate | immediate navigate ✓ |

## Toggle Controls UI

| Decision | Options Considered | Selected |
|----------|-------------------|----------|
| Position | top-right floating / collapsible sidebar / bottom toolbar | top-right floating ✓ |
| Style | toggle switches / checkboxes+color dots / pill buttons | toggle switches ✓ |
| Re-layout | smooth re-layout / instant removal / fade then re-layout | smooth re-layout ✓ |

## Legend Design

| Decision | Options Considered | Selected |
|----------|-------------------|----------|
| Position | bottom-left / inside toggle panel / bottom-right | bottom-left ✓ |
| Style | color dots+labels / colored squares / node-shaped circles | color dots+labels ✓ |
| Background | semi-transparent dark / solid dark / no background | semi-transparent dark ✓ |

## Agent's Discretion

- Overlay positioning, z-index, padding
- Event handler implementation details
- Toggle state management approach
- Re-layout strategy (reheat vs restart)
- Navigation method for double-click
- Legend behavior when types toggled off
