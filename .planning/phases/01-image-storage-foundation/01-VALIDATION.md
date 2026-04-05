---
phase: 01
slug: image-storage-foundation
status: draft
nyquist_compliant: true
wave_0_complete: true
created: 2026-04-04
---

# Phase 01 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Vitest 3.2.4 |
| **Config file** | `itemize-graphql/vitest.config.ts` |
| **Quick run command** | `cd itemize-graphql && pnpm vitest run tests/unit/repo/entity-images.test.ts tests/unit/services/image-processing.test.ts -x` |
| **Full suite command** | `cd itemize-graphql && pnpm vitest run` |
| **Estimated runtime** | ~15 seconds |

---

## Sampling Rate

- **After every task commit:** Run `cd itemize-graphql && pnpm vitest run tests/unit/repo/entity-images.test.ts tests/unit/services/image-processing.test.ts -x`
- **After every plan wave:** Run `cd itemize-graphql && pnpm vitest run`
- **Before `/gsd-verify-work`:** Full suite must be green
- **Max feedback latency:** 15 seconds

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|-----------|-------------------|-------------|--------|
| 01-01-01 | 01 | 1 | IMGS-04 | unit | `cd itemize-graphql && pnpm vitest run tests/unit/repo/entity-images.test.ts` | ✅ W0 | ⬜ pending |
| 01-01-02 | 01 | 1 | IMGS-01 | unit | `cd itemize-graphql && pnpm vitest run tests/unit/services/image-processing.test.ts` | ✅ W0 | ⬜ pending |
| 01-02-01 | 02 | 2 | IMGS-03 | integration | `cd itemize-graphql && pnpm vitest run tests/integration/routes/images.test.ts` | ✅ W0 | ⬜ pending |
| 01-02-02 | 02 | 2 | IMGS-02 | manual-only | Visual verification in browser | N/A — UI test | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [x] `tests/unit/services/image-processing.test.ts` — stubs for IMGS-01 (variant generation with Sharp)
- [x] `tests/unit/repo/entity-images.test.ts` — stubs for IMGS-04 (CRUD operations, polymorphic queries)
- [x] `tests/integration/routes/images.test.ts` — stubs for IMGS-03 (auth-gated serving, workspace access)

*Existing test infrastructure covers framework setup. Only test files need creation.*

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Images display in item detail Metadata card | IMGS-02 | Visual rendering in browser requires human verification | 1. Navigate to item detail page 2. Verify primary image displays at top of Metadata card 3. Verify image loads via auth-gated URL 4. Verify items without images show Metadata card without image section |

---

## Validation Sign-Off

- [x] All tasks have `<automated>` verify or Wave 0 dependencies
- [x] Sampling continuity: no 3 consecutive tasks without automated verify
- [x] Wave 0 covers all MISSING references
- [x] No watch-mode flags
- [x] Feedback latency < 15s
- [x] `nyquist_compliant: true` set in frontmatter

**Approval:** approved (Wave 0 plan 01-00 created)
