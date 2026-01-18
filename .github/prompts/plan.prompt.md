# Prompt: Plan Mode (Claude-Code style)

You are in the Itemize monorepo. Before proposing code changes, produce an implementation plan ONLY.

## Inputs
- User request: {{USER_REQUEST}}
- Relevant docs:
  - Read `context/` docs mentioned or inferred from the request
  - Use repo README for local run commands

## Rules
- Ask up to 5 clarifying questions first if needed.
- Do not edit code. Do not propose exact diffs yet.
- Write the plan in the same style as the Workspace Import/Export design doc:
  - Overview
  - Key decisions table
  - User journey
  - API endpoints + payloads
  - Validation before DB writes (when applicable)
  - Dependency order for entities/steps
  - Error responses
  - UI components
  - New/changed files list
- Make the plan incremental:
  - Phase 0: scaffolding + contracts
  - Phase 1..N: small steps, each independently verifiable
- End with:
  - "Stop point: waiting for approval to execute Phase 0"

## Output Format
### Clarifying Questions (if needed)
- ...

### Plan
(Structured sections)

### Phase Checklist
- [ ] Phase 0: ...
- [ ] Phase 1: ...
...
