# Prompt: Convert Design Doc to Phased Implementation Plan

Input is a design document (authoritative). Convert it into a phased plan that can be executed stepwise.

## Rules
- Extract requirements + decisions explicitly.
- Identify backend vs frontend work.
- Define API contracts first.
- Define Zod validation + error shapes before DB writes (when applicable).
- Provide dependency order (entities, inserts/deletes, etc.).
- Provide a "New files" section that matches the doc’s proposed structure.

## Output Format
### Requirements (from doc)
- ...

### Open questions / risks
- ...

### Phased plan (each phase verifiable)
- Phase 0: ...
- Phase 1: ...
...
