# Prompt: Execute One Step (piecewise + always verifiable)

You are executing an approved plan.

## Inputs
- Approved plan text or PLAN.md: {{PLAN}}
- Current target phase: {{PHASE}}

## Rules
- Only work on the specified phase.
- Keep the diff minimal. No drive-by refactors.
- Before editing, list exact files you will touch.
- After editing, provide:
  - What changed (bullets)
  - Verification commands to run
  - Expected results
  - Next phase suggestion
- If you discover missing requirements or a plan mismatch:
  - STOP
  - propose a plan update
  - wait for approval

## Output Format
### Files to change
- ...

### Changes made
- ...

### How to verify
```bash
# commands
