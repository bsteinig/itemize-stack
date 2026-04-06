# Requirements: Itemize — Image Ingestion Pipeline

**Defined:** 2026-04-03
**Core Value:** A single photo turns into fully populated inventory entries — no manual data entry.

## v1 Requirements

Requirements for initial release. Each maps to roadmap phases.

### Image Storage

- [x] **IMGS-01**: System stores cropped thumbnail images associated with created items
- [x] **IMGS-02**: Item images display in existing inventory list and detail views
- [x] **IMGS-03**: Images served via presigned URLs (CDN-ready, not direct filesystem access)
- [x] **IMGS-04**: Entity images table supports items, categories, and locations (foundational schema)

### Image Upload

- [x] **UPLD-01**: User can capture image via device camera in the app
- [x] **UPLD-02**: User can upload image file from device storage
- [x] **UPLD-03**: User sees image preview before submitting for processing
- [x] **UPLD-04**: User sees upload progress indicator during image transfer
- [x] **UPLD-05**: Backend validates image format (JPEG, PNG, WebP, HEIC) and size limits

### AI Extraction

- [x] **EXTR-01**: LLM identifies and extracts multiple items from a single group photo
- [x] **EXTR-02**: LLM extracts item name for each identified item
- [x] **EXTR-03**: LLM suggests category for each item, matching existing workspace categories
- [x] **EXTR-04**: LLM generates description for each identified item
- [x] **EXTR-05**: LLM populates metadata fields based on the matched category's schema definition
- [x] **EXTR-06**: LLM provides confidence score per extracted field
- [x] **EXTR-07**: LLM suggests new categories when items don't match existing ones (user confirms during review)

### Spatial Inference

- [x] **SPAT-01**: LLM infers item location from photo context, matching existing workspace locations
- [x] **SPAT-02**: LLM suggests new locations when photo context doesn't match existing ones (user confirms during review)
- [x] **SPAT-03**: LLM infers one-level parent-child relationships (container + contents, e.g., tote → items inside)

### Review & Confirmation

- [x] **REVW-01**: User sees all proposed items with cropped thumbnails before any are created
- [x] **REVW-02**: User can edit any extracted field (name, category, description, metadata, location) before accepting
- [x] **REVW-03**: User can accept or reject individual proposed items
- [x] **REVW-04**: User can accept all proposed items at once (batch action)
- [x] **REVW-05**: User sees visual mapping of each proposed item to its region in the original photo

### Pipeline Experience

- [x] **PIPE-01**: User sees pipeline progress indicator (uploading → segmenting → extracting → ready for review)
- [x] **PIPE-02**: Backend processes entire pipeline (upload, segment, LLM extract) — no client-side ML
- [x] **PIPE-03**: Pipeline persists intermediate state so failures don't require full re-processing

## v2 Requirements

Deferred to future release. Tracked but not in current roadmap.

### Batch Processing

- **BTCH-01**: User can upload multiple images in a single ingestion session
- **BTCH-02**: User can process images of every room for bulk inventory setup

### Data Quality

- **QUAL-01**: System detects potential duplicate items against existing inventory
- **QUAL-02**: System extracts EXIF GPS data for automatic location inference
- **QUAL-03**: System warns user about low-quality images (blurry, dark) before processing

### Workflow

- **WKFL-01**: User can view history of past ingestion sessions
- **WKFL-02**: User can undo/revert all items created from a specific ingestion session
- **WKFL-03**: User can re-process an image with different settings or categories

## Out of Scope

| Feature | Reason |
|---------|--------|
| Real-time camera stream analysis | Massively complex, battery-draining. Capture-then-process is the right pattern. |
| Barcode/QR code scanning | Different problem domain, different libraries. Separate feature if needed. |
| Auto-creation without review | Users explicitly want review-before-creation. Trust and data quality require it. |
| Client-side ML models | Adds bundle size, inconsistent across devices. Backend processing is simpler. |
| Image editing/annotation | Out of scope — users can re-take photos. |
| Video frame extraction | Different input modality, massively more complex. Photos only. |
| Multi-level nesting inference | One level of container-contents only for v1. Deeper nesting adds ambiguity. |

## Traceability

Which phases cover which requirements. Updated during roadmap creation.

| Requirement | Phase | Status |
|-------------|-------|--------|
| IMGS-01 | Phase 1 | Complete |
| IMGS-02 | Phase 1 | Complete |
| IMGS-03 | Phase 1 | Complete |
| IMGS-04 | Phase 1 | Complete |
| UPLD-01 | Phase 2 | Complete |
| UPLD-02 | Phase 2 | Complete |
| UPLD-03 | Phase 2 | Complete |
| UPLD-04 | Phase 2 | Complete |
| UPLD-05 | Phase 2 | Complete |
| PIPE-02 | Phase 2 | Complete |
| PIPE-03 | Phase 2 | Complete |
| EXTR-01 | Phase 3 | Complete |
| EXTR-02 | Phase 3 | Complete |
| EXTR-03 | Phase 3 | Complete |
| EXTR-04 | Phase 3 | Complete |
| EXTR-05 | Phase 3 | Complete |
| EXTR-06 | Phase 3 | Complete |
| EXTR-07 | Phase 3 | Complete |
| SPAT-01 | Phase 3 | Complete |
| SPAT-02 | Phase 3 | Complete |
| SPAT-03 | Phase 3 | Complete |
| REVW-01 | Phase 4 | Complete |
| REVW-02 | Phase 4 | Complete |
| REVW-03 | Phase 4 | Complete |
| REVW-04 | Phase 4 | Complete |
| REVW-05 | Phase 4 | Complete |
| PIPE-01 | Phase 4 | Complete |

**Coverage:**
- v1 requirements: 27 total
- Mapped to phases: 27 ✓
- Unmapped: 0

---
*Requirements defined: 2026-04-03*
*Last updated: 2026-04-03 after initial definition*
