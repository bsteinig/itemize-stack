# Requirements: Itemize v1.1 Graph Visualizer

**Defined:** 2026-04-06
**Core Value:** Know what you own, where it is, and how it connects — with minimal effort.

## v1.1 Requirements

Requirements for graph visualization milestone. Each maps to roadmap phases.

### Graph API

- [x] **GAPI-01**: Backend serves graph data via dedicated GraphQL query returning nodes and edges in a single response
- [x] **GAPI-02**: Graph query enforces authentication and workspace membership
- [x] **GAPI-03**: Graph query filters out soft-deleted entities and validates edges against filtered node set
- [x] **GAPI-04**: Each node includes a precomputed total connection count

### Core Visualization

- [x] **GVIZ-01**: Graph renders with force-directed layout producing organic clustering
- [x] **GVIZ-02**: Nodes are color-coded by entity type (item, category, location)
- [x] **GVIZ-03**: Node size scales with connection count — more connections = larger node
- [x] **GVIZ-04**: Edges are visually differentiated by relationship type (category, location, parent-child, tag)
- [x] **GVIZ-05**: Node labels display entity names with truncation for long names
- [x] **GVIZ-06**: User can zoom and pan the graph canvas
- [x] **GVIZ-07**: Graph canvas is responsive and fills available space
- [x] **GVIZ-08**: Loading state displayed while graph data is fetched

### Interaction & Controls

- [x] **GINT-01**: Hovering a node highlights its neighborhood and dims unrelated nodes/edges
- [x] **GINT-02**: Clicking a node selects it with persistent highlight
- [x] **GINT-03**: Double-clicking a node navigates to the entity detail page
- [x] **GINT-04**: User can toggle visibility of category nodes on/off
- [x] **GINT-05**: User can toggle visibility of location nodes on/off
- [x] **GINT-06**: A legend/color key shows entity type → color mapping
- [x] **GINT-07**: Graph page is accessible from sidebar navigation

## v1.2 Requirements

Deferred to next release. Tracked but not in current roadmap.

### Enhancements

- **GENH-01**: User can search for a node by name, highlighting and centering the graph on the match
- **GENH-02**: Item nodes display entity thumbnail images from the existing image system
- **GENH-03**: User can drag nodes to manually reposition them in the graph
- **GENH-04**: Fit-to-screen button resets zoom/pan to show all nodes
- **GENH-05**: Sidebar detail panel shows entity properties when a node is selected
- **GENH-06**: Local graph mode showing N-hop neighborhood of a selected node
- **GENH-07**: Tag nodes as a toggleable node type (in addition to edges)

## Out of Scope

Explicitly excluded. Documented to prevent scope creep.

| Feature | Reason |
|---------|--------|
| 3D graph visualization | Terrible UX: occlusion, disorientation, accessibility issues. Every production 3D graph experiment abandoned. |
| Graph editing (create relationships from graph) | Duplicates existing CRUD UX, requires undo/redo, conflicting edit paths. Graph is for discovery. |
| Multiple layout algorithms (hierarchical, radial, circular) | Inventory data doesn't benefit. Force-directed produces the best structure naturally. |
| Real-time graph updates via WebSocket | Personal inventory changes slowly. Refetch on page focus via TanStack Query is sufficient. |
| Advanced graph analytics (centrality, PageRank, community detection) | Over-engineering for personal inventory. Connection count is the only metric that matters. |
| Configurable force parameter UI | Inventory graphs are small and consistent. Defaults tuned during development suffice. |
| Minimap | Inventory graphs fit in viewport with moderate zoom. Adds permanent UI clutter. |
| Export graph as image/SVG | Niche use case. Screenshots exist. |

## Traceability

Which phases cover which requirements. Updated during roadmap creation.

| Requirement | Phase | Status |
|-------------|-------|--------|
| GAPI-01 | Phase 05 | Complete |
| GAPI-02 | Phase 05 | Complete |
| GAPI-03 | Phase 05 | Complete |
| GAPI-04 | Phase 05 | Complete |
| GVIZ-01 | Phase 06 | Complete |
| GVIZ-02 | Phase 06 | Complete |
| GVIZ-03 | Phase 06 | Complete |
| GVIZ-04 | Phase 06 | Complete |
| GVIZ-05 | Phase 06 | Complete |
| GVIZ-06 | Phase 06 | Complete |
| GVIZ-07 | Phase 06 | Complete |
| GVIZ-08 | Phase 06 | Complete |
| GINT-01 | Phase 07 | Complete |
| GINT-02 | Phase 07 | Complete |
| GINT-03 | Phase 07 | Complete |
| GINT-04 | Phase 07 | Complete |
| GINT-05 | Phase 07 | Complete |
| GINT-06 | Phase 07 | Complete |
| GINT-07 | Phase 06 | Complete |

**Coverage:**
- v1.1 requirements: 19 total
- Mapped to phases: 19
- Unmapped: 0 ✓

---
*Requirements defined: 2026-04-06*
*Last updated: 2026-04-06 after initial definition*
