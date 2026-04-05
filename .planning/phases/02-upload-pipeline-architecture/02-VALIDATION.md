---
phase: 02
slug: upload-pipeline-architecture
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-04-05
---

# Phase 02 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Vitest 3.2.4 (backend), Vitest 3.0.5 (frontend) |
| **Config file** | `itemize-graphql/vitest.config.ts` |
| **Quick run command** | `cd itemize-graphql && pnpm test:unit` |
| **Full suite command** | `cd itemize-graphql && pnpm test` |
| **Estimated runtime** | ~20 seconds |

---

## Sampling Rate

- **After every task commit:** Run `cd itemize-graphql && pnpm test:unit`
- **After every plan wave:** Run `cd itemize-graphql && pnpm test`
- **Before `/gsd-verify-work`:** Full suite must be green
- **Max feedback latency:** 20 seconds

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|-----------|-------------------|-------------|--------|
| 02-00-01 | 00 | 0 | UPLD-02/05, PIPE-02/03 | scaffold | `cd itemize-graphql && pnpm vitest run tests/integration/routes/ingest.test.ts tests/unit/pipeline.test.ts` | ❌ W0 | ⬜ pending |
| 02-01-01 | 01 | 1 | PIPE-03 | unit | `cd itemize-graphql && pnpm vitest run tests/unit/pipeline.test.ts` | ❌ W0 | ⬜ pending |
| 02-01-02 | 01 | 1 | UPLD-05, PIPE-02 | integration | `cd itemize-graphql && pnpm vitest run tests/integration/routes/ingest.test.ts` | ❌ W0 | ⬜ pending |
| 02-02-01 | 02 | 2 | UPLD-01/02/03 | manual-only | Visual verification in browser | N/A | ⬜ pending |
| 02-02-02 | 02 | 2 | UPLD-04 | unit | `cd itemize-web && pnpm vitest run src/lib/upload-with-progress.test.ts` | ❌ W0 | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `tests/integration/routes/ingest.test.ts` — stubs for UPLD-02/05, PIPE-02 (upload route auth, validation, pipeline)
- [ ] `tests/unit/pipeline.test.ts` — stubs for PIPE-03 (pipeline state persistence, failure recovery)
- [ ] `itemize-web/src/lib/upload-with-progress.test.ts` — stubs for UPLD-04 (XHR progress wrapper)

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Camera capture opens device camera | UPLD-01 | Requires mobile device hardware | 1. Open /ingest on mobile 2. Tap "Take Photo" 3. Camera should open |
| Image preview displays after selection | UPLD-03 | Visual UI behavior | 1. Select image 2. Preview replaces upload area 3. Submit button visible |
| Upload progress shows percentage | UPLD-04 | Visual progress indicator | 1. Upload large image 2. Spinner shows "Uploading... N%" |
| Pipeline progress shows inline | PIPE-02 | Visual pipeline status | 1. Submit image 2. See "Processing..." status on page |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 20s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
