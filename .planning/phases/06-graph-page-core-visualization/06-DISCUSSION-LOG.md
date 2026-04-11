# Phase 06: Graph Page & Core Visualization - Discussion Log

> **Audit trail only.** Do not use as input to planning, research, or execution agents.
> Decisions are captured in CONTEXT.md — this log preserves the alternatives considered.

**Date:** 2026-04-10
**Phase:** 06-graph-page-core-visualization
**Areas discussed:** Visual treatment, Page layout, Graph canvas defaults

---

## Visual Treatment

### Node colors
| Option | Selected |
|--------|----------|
| Muted/earthy tones matching Itemize's calm design | ✓ |
| Bold/vibrant colors for maximum contrast | |
| Monochrome with subtle hue shifts | |

### Edge differentiation
| Option | Selected |
|--------|----------|
| Subtle opacity/dash differences per type (solid, dashed, dotted) | ✓ |
| All edges identical | |
| Color-coded edges matching target node type | |

### Label visibility
| Option | Selected |
|--------|----------|
| Show labels on all nodes always | ✓ |
| Show labels only on hover | |
| Show labels on nodes with ≥3 connections only | |

### Node shape
| Option | Selected |
|--------|----------|
| Filled circles with subtle border (consistent) | ✓ |
| Different shapes per type (circle/square/triangle) | |
| Filled circles, no border | |

---

## Page Layout

### Header
| Option | Selected |
|--------|----------|
| No header — full viewport graph canvas (Obsidian-style) | ✓ |
| Minimal header with page title only | |
| Standard page header matching other pages | |

### Canvas background
| Option | Selected |
|--------|----------|
| Dark background (dark gray/near-black) — Obsidian-style | ✓ |
| Match app theme (light/dark mode) | |
| Light/white background | |

### Loading state
| Option | Selected |
|--------|----------|
| Centered Spinner with "Loading graph..." text | ✓ |
| Skeleton placeholder with faint graph outline | |
| Just the Spinner, no text | |

### Empty state
| Option | Selected |
|--------|----------|
| Friendly illustration/icon + "Add items to see your inventory graph" | ✓ |
| Empty canvas, no message | |
| Empty state with CTA button to items page | |

---

## Graph Canvas Defaults

### Initial zoom
| Option | Selected |
|--------|----------|
| Fit-to-content — auto-zoom so all nodes visible | ✓ |
| Fixed default zoom | |
| Start zoomed into center | |

### Simulation stabilization
| Option | Selected |
|--------|----------|
| Natural stabilization (~2-3 seconds organic drift) | ✓ |
| Freeze after 1 second | |
| Pre-compute layout server-side | |

### Physics tuning
| Option | Selected |
|--------|----------|
| Default d3-force — tune later if needed | ✓ |
| Stronger repulsion for more spacing | |
| Weaker repulsion for tighter clustering | |

### Zoom/pan controls
| Option | Selected |
|--------|----------|
| Scroll wheel zoom + click-drag pan (standard) | ✓ |
| Pinch zoom only | |
| Zoom buttons + drag pan | |

---

## Agent's Discretion

- react-force-graph-2d prop configuration
- Query key naming and invalidation wiring
- GraphQL query fragment structure
- Component file organization
- Node size scaling formula
- Label font size and truncation
- Exact muted color hex values
