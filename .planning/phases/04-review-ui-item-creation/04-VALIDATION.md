---
phase: 04
slug: review-ui-item-creation
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-04-06
---

# Phase 04 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Vitest 3.2.4 (backend) / 3.0.5 (frontend) |
| **Config file** | `itemize-graphql/vitest.config.ts`, `itemize-web/vite.config.ts` |
| **Quick run command** | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` |
| **Full suite command** | `cd itemize-graphql && pnpm vitest run && cd ../itemize-web && pnpm vitest run` |
| **Estimated runtime** | ~15 seconds |

---

## Sampling Rate

- **After every task commit:** Run `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x`
- **After every plan wave:** Run `cd itemize-graphql && pnpm vitest run && cd ../itemize-web && pnpm vitest run`
- **Before `/gsd-verify-work`:** Full suite must be green
- **Max feedback latency:** 15 seconds

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|-----------|-------------------|-------------|--------|
| 04-00-01 | 00 | 0 | REVW-01 | unit (resolver) | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` | ❌ W0 | ⬜ pending |
| 04-00-02 | 00 | 0 | REVW-02 | unit (resolver) | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` | ❌ W0 | ⬜ pending |
| 04-00-03 | 00 | 0 | REVW-03 | unit (resolver) | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` | ❌ W0 | ⬜ pending |
| 04-00-04 | 00 | 0 | REVW-04 | unit (resolver) | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` | ❌ W0 | ⬜ pending |
| 04-00-05 | 00 | 0 | REVW-05 | unit (resolver) | `cd itemize-graphql && pnpm vitest run tests/unit/services/review.test.ts -x` | ❌ W0 | ⬜ pending |
| 04-00-06 | 00 | 0 | PIPE-01 | unit | `cd itemize-graphql && pnpm vitest run tests/unit/services/pipeline.test.ts -x` | ✅ (partial) | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `tests/unit/services/review.test.ts` — stubs for REVW-01 through REVW-05 (accept flow, reject, batch, edits, crop URLs)
- [ ] Test fixtures: proposed items with various states (pending, with/without suggested categories, with/without bounding boxes)

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| Bounding box overlay highlights on hover | REVW-05 | Visual CSS interaction | Hover each box on source photo, verify highlight and card correspondence |
| Card collapse animation smooth | REVW-03 | Visual CSS transition | Accept/reject items, verify smooth collapse |
| Stepper shows correct pipeline stages | PIPE-01 | Visual component rendering | Upload an image, verify stepper stages update |
| Sticky bar always visible during scroll | REVW-04 | Layout/scroll behavior | Scroll through 6+ proposed items, verify bar stays visible |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 15s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
