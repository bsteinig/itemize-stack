---
phase: 05
slug: backend-graph-api
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2025-07-21
---

# Phase 05 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | Vitest 3.2.4 |
| **Config file** | `itemize-graphql/vitest.config.ts` |
| **Quick run command** | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts` |
| **Full suite command** | `cd itemize-graphql && npx vitest run` |
| **Estimated runtime** | ~10 seconds |

---

## Sampling Rate

- **After every task commit:** Run `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts`
- **After every plan wave:** Run `cd itemize-graphql && npx vitest run`
- **Before `/gsd-verify-work`:** Full suite must be green
- **Max feedback latency:** 15 seconds

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|-----------|-------------------|-------------|--------|
| 05-01-01 | 01 | 1 | GAPI-01 | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "returns nodes and edges"` | ❌ W0 | ⬜ pending |
| 05-01-02 | 01 | 1 | GAPI-01 | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "empty workspace"` | ❌ W0 | ⬜ pending |
| 05-01-03 | 01 | 1 | GAPI-01 | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "node types"` | ❌ W0 | ⬜ pending |
| 05-01-04 | 01 | 1 | GAPI-03 | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "soft-deleted"` | ❌ W0 | ⬜ pending |
| 05-01-05 | 01 | 1 | GAPI-03 | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "ghost edges"` | ❌ W0 | ⬜ pending |
| 05-01-06 | 01 | 1 | GAPI-04 | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "connectionCount"` | ❌ W0 | ⬜ pending |
| 05-01-07 | 01 | 1 | GAPI-04 | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "both directions"` | ❌ W0 | ⬜ pending |
| 05-02-01 | 02 | 1 | GAPI-02 | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "auth"` | ❌ W0 | ⬜ pending |
| 05-02-02 | 02 | 1 | GAPI-02 | unit | `cd itemize-graphql && npx vitest run tests/unit/repo/graph.test.ts -t "membership"` | ❌ W0 | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

---

## Wave 0 Requirements

- [ ] `tests/unit/repo/graph.test.ts` — stubs for GAPI-01, GAPI-02, GAPI-03, GAPI-04
- Framework install: Not needed — Vitest already configured and working

*Existing infrastructure covers all phase requirements.*

---

## Manual-Only Verifications

*All phase behaviors have automated verification.*

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 15s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
