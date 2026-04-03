# Features Research: Image Ingestion Pipeline

**Research Date:** 2026-04-03
**Domain:** Image-to-inventory ingestion for personal inventory management
**Confidence:** HIGH

## Table Stakes

Features users expect from any image-based inventory ingestion system. Missing these makes the feature feel broken.

### Image Capture & Upload

| Feature | Complexity | Dependencies |
|---------|-----------|--------------|
| Camera capture (mobile) | Low | Native `<input capture>`, no extra deps |
| File upload from device | Low | Standard file input + FormData |
| Image preview before processing | Low | Client-side URL.createObjectURL |
| Upload progress indicator | Low | XHR/fetch progress events |
| Image size/format validation | Low | Client + server-side checks |

**Notes:** Camera capture and file upload are both expected. Users on mobile default to camera; desktop users default to file picker. Both must work seamlessly.

### AI Extraction

| Feature | Complexity | Dependencies |
|---------|-----------|--------------|
| Single item identification from photo | Medium | Vision LLM API |
| Multi-item identification from group photo | Medium-High | Vision LLM + segmentation strategy |
| Item name extraction | Low | Part of LLM structured output |
| Category suggestion (from existing categories) | Medium | Requires passing category context to LLM |
| Description generation | Low | Part of LLM structured output |
| Confidence indicators per field | Low | LLM can output confidence scores |

**Notes:** Multi-item identification is table stakes because users will inevitably photograph shelves/drawers, not just individual items. If the system only handles one item per photo, it feels limited.

### Review & Confirmation

| Feature | Complexity | Dependencies |
|---------|-----------|--------------|
| Preview all proposed items before creation | Medium | Review UI component |
| Edit any field before accepting | Medium | Inline editing in review UI |
| Accept/reject individual items | Medium | Per-item action buttons |
| Accept all at once | Low | Batch action button |
| Cropped thumbnail per proposed item | Medium | Image processing (sharp) |
| Clear mapping to original photo region | Medium | Bounding box overlay or highlight |

**Notes:** The review step is the critical UX moment. It must be faster than manual entry or the feature has negative value. Card-based triage (accept/edit/reject per item) is the expected pattern.

### Image Storage

| Feature | Complexity | Dependencies |
|---------|-----------|--------------|
| Store cropped thumbnails with items | Medium | S3-compatible storage + DB schema |
| Display item images in inventory views | Medium | Frontend image components |
| Image serves via CDN/presigned URLs | Medium | Storage layer + URL generation |

**Notes:** Users expect to see images of their items after creation. This is a new capability for Itemize and foundational for the pipeline.

## Differentiators

Features that provide competitive advantage but aren't strictly required for v1.

### Smart Extraction

| Feature | Complexity | Dependencies |
|---------|-----------|--------------|
| Metadata field population from category schema | High | Category schema awareness in LLM prompt |
| Location inference from photo context | Medium | Passing existing locations to LLM |
| New category suggestion | Medium | LLM proposes, user confirms |
| New location suggestion | Medium | LLM proposes, user confirms |
| Parent-child relationship inference (container + contents) | High | Spatial reasoning in LLM prompt |
| Brand/model recognition | Medium | Part of LLM extraction |
| Condition assessment (new, used, damaged) | Low-Medium | Part of LLM extraction |

**Notes:** Metadata field population is the strongest differentiator — most inventory apps just extract name + category. Filling in custom metadata fields based on the category schema makes the extraction dramatically more useful. Parent-child inference (tote → items inside) is unique and high-value.

### Workflow Enhancement

| Feature | Complexity | Dependencies |
|---------|-----------|--------------|
| Processing progress indicator (segmenting → extracting → ready) | Medium | Pipeline state tracking + SSE/polling |
| Undo after creation (revert all items from a session) | Medium | Ingestion session tracking |
| Re-process with different settings | Medium | Session persistence |
| Extraction history (past ingestion sessions) | Low-Medium | DB table for sessions |

### Data Quality

| Feature | Complexity | Dependencies |
|---------|-----------|--------------|
| Duplicate detection (item already exists) | High | Fuzzy matching against existing items |
| EXIF data extraction (date, GPS) | Low | EXIF parser library |
| Image quality warning (blurry, dark) | Medium | Image analysis before LLM call |

## Anti-Features

Things to deliberately NOT build. These add complexity without proportional value.

| Anti-Feature | Reason |
|--------------|--------|
| Real-time camera stream analysis | Massively complex, battery-draining, poor UX on mobile. Capture-then-process is the right pattern. |
| Barcode/QR code scanning | Different problem domain, requires different libraries. Build as separate feature if needed. |
| Automatic background ingestion (no review) | Users explicitly want review-before-creation. Auto-creation would create trust issues and data quality problems. |
| Client-side ML models | Adds bundle size, requires model downloads, inconsistent across devices. Backend processing is simpler and more reliable. |
| Image editing/annotation | Out of scope — users can re-take photos. Annotation is a separate product category. |
| Social/sharing features for images | Not relevant for personal inventory management. |
| Multi-image batch processing | Good v2 feature, but adds significant complexity to pipeline state management and review UI. One image at a time for v1. |
| Video frame extraction | Different input modality, massively more complex. Photos only. |

## Feature Dependencies

```
Image Storage (foundation)
├── Image Upload (camera + file)
│   └── Image Preprocessing (resize, validate)
│       └── LLM Extraction (single + multi-item)
│           ├── Category Matching / Suggestion
│           ├── Location Inference / Suggestion  
│           ├── Metadata Population
│           └── Parent-Child Inference
│               └── Review UI (preview, edit, accept/reject)
│                   └── Item Creation (via existing mutations)
└── Entity Image Display (show images on items)
```

## Complexity Assessment

| Tier | Features | Estimated Effort |
|------|----------|-----------------|
| Foundation | Image storage, entity images schema, upload endpoint | Medium |
| Core Pipeline | LLM extraction, category/location matching, segmentation | High |
| Review UX | Triage UI, inline editing, batch actions | Medium-High |
| Polish | Progress indicators, error recovery, extraction history | Medium |

## v1 Recommendation

**Include (table stakes + key differentiators):**
- Camera capture + file upload
- Multi-item identification
- Name, category, description extraction
- Metadata field population (key differentiator)
- Location inference
- Parent-child inference (one level)
- New category/location suggestion
- Review/confirmation UI with edit capability
- Cropped thumbnails stored with items
- Entity image display

**Defer to v2:**
- Duplicate detection
- EXIF GPS for location
- Extraction history / undo
- Batch multi-image processing
- Image quality warnings
- Re-process with different settings

---
*Research date: 2026-04-03*
*Confidence: HIGH — based on analysis of existing inventory/cataloging tools and image-to-data pipeline patterns*
