---
phase: 03
slug: llm-extraction-spatial-inference
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-04-05
---

# Phase 03 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Vitest 3.2.4 |
| **Config file** | `itemize-graphql/vitest.config.ts` |
| **Quick run command** | `cd itemize-graphql && npx vitest run tests/unit/services/extraction.test.ts tests/unit/repo/proposed-items.test.ts tests/unit/services/crop-service.test.ts tests/unit/services/context-builder.test.ts` |
| **Full suite command** | `cd itemize-graphql && npx vitest run` |
| **Estimated runtime** | ~15 seconds |

---

## Sampling Rate

- **After every task commit:** Run quick run command (phase-specific tests)
- **After every plan wave:** Run full suite command
- **Before `/gsd-verify-work`:** Full suite must be green
- **Max feedback latency:** 15 seconds

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|-----------|-------------------|-------------|--------|
| 03-00-01 | 00 | 0 | EXTR-01 | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "identifies multiple items"` | ❌ W0 | ⬜ pending |
| 03-00-02 | 00 | 0 | EXTR-02 | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "extracts item names"` | ❌ W0 | ⬜ pending |
| 03-00-03 | 00 | 0 | EXTR-03 | unit | `npx vitest run tests/unit/services/extraction.test.ts -t "matches existing categories"` | ❌ W0 | ⬜ pending |
| 03-00-04 | 00 | 0 | EXTR-05 | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "populates metadata"` | ❌ W0 | ⬜ pending |
| 03-00-05 | 00 | 0 | EXTR-06 | unit | `npx vitest run tests/unit/services/extraction.test.ts -t "confidence scores"` | ❌ W0 | ⬜ pending |
| 03-00-06 | 00 | 0 | EXTR-07 | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "suggests new categories"` | ❌ W0 | ⬜ pending |
| 03-00-07 | 00 | 0 | SPAT-01 | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "infers location"` | ❌ W0 | ⬜ pending |
| 03-00-08 | 00 | 0 | SPAT-03 | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "parent-child"` | ❌ W0 | ⬜ pending |
| 03-00-09 | 00 | 0 | D-01 | unit (DB) | `npx vitest run tests/unit/repo/proposed-items.test.ts` | ❌ W0 | ⬜ pending |
| 03-00-10 | 00 | 0 | D-10 | unit | `npx vitest run tests/unit/services/crop-service.test.ts` | ❌ W0 | ⬜ pending |
| 03-00-11 | 00 | 0 | D-15 | unit | `npx vitest run tests/unit/services/extraction.test.ts -t "completed_empty"` | ❌ W0 | ⬜ pending |
| 03-00-12 | 00 | 0 | D-16 | unit (mock LLM) | `npx vitest run tests/unit/services/extraction.test.ts -t "retry"` | ❌ W0 | ⬜ pending |
| 03-00-13 | 00 | 0 | D-18 | unit | `npx vitest run tests/unit/services/extraction.test.ts -t "token usage"` | ❌ W0 | ⬜ pending |
| 03-00-14 | 00 | 0 | D-05/09 | unit | `npx vitest run tests/unit/services/context-builder.test.ts` | ❌ W0 | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `tests/unit/services/extraction.test.ts` — it.todo() stubs for EXTR-01 through EXTR-07, SPAT-01, SPAT-03, D-15, D-16, D-18
- [ ] `tests/unit/services/crop-service.test.ts` — it.todo() stubs for D-10, D-14 (cropping with padding)
- [ ] `tests/unit/repo/proposed-items.test.ts` — it.todo() stubs for D-01, D-02, D-03 (CRUD + status lifecycle)
- [ ] `tests/unit/services/context-builder.test.ts` — it.todo() stubs for D-05 through D-09 (workspace context formatting)
- [ ] Update `tests/helpers/database.ts` — add `jsonb` → `text` in `pgToSqlite()`, add `proposedItems` to `clearTestDb()`
- [ ] `cd itemize-graphql && pnpm add ai @ai-sdk/google` — new dependencies

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| LLM produces reasonable item names/descriptions | EXTR-02, EXTR-04 | Quality of LLM output cannot be unit tested with mocks | Upload a test photo via /ingest, verify proposed items have sensible names |
| Bounding boxes visually align with items in photo | EXTR-01 | Visual accuracy requires human judgment | Upload a group photo, check crop thumbnails match expected items |
| Location inference matches visible room/context | SPAT-01 | Subjective spatial reasoning quality | Upload photo with visible room context, verify location suggestion |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 15s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
