# Phase 6: Reconciliar Estado y Verificación - Research

**Researched:** 2026-04-03
**Domain:** Planning state reconciliation and verification artifact authoring (no new code)
**Confidence:** HIGH

---

<user_constraints>
## User Constraints (from CONTEXT.md)

### Locked Decisions

**Marker reconciliation rule:**
- If a plan has a SUMMARY artifact and its automated verify script exits 0, mark `[x]` in ROADMAP. Manual runtime checks are recorded in VERIFICATION.md but do not block the marker.
- Same rule applies to phase markers: all plans `[x]` + SUMMARY + green scripts = phase marked complete in both ROADMAP and STATE.md.
- ROADMAP and STATE.md are reconciled in the same operation (06-01). They are not separate steps.
- Concrete case: 03.1-02 is marked `[x]` in ROADMAP — it has a SUMMARY and `verify-multi-agent-sharing.ps1` exits 0.

**VERIFICATION.md structure:**
- Lightweight, one-page format: frontmatter (phase, status, verdict), phase goal, requirement list with individual status, explicit blockers.
- No task-by-task documentation. Granularity is at requirement level.
- Frontmatter MUST include `status:` with one of: `complete`, `partial`, `pending_human`.
  - `complete` — fully implemented and verified (SUMMARY + green script)
  - `partial` — implementation complete but runtime evidence is human-gated
  - `pending_human` — requires explicit human action before evaluation is possible
- Verdict field is global and mandatory in frontmatter.

**Phase 04 verdict:** `partial` — implementation complete, two items without runtime evidence.
- Each blocker item has a `blocker:` field naming what is missing and which plan closes it.
  - Tarea 4.1 → blocker: DAW checkpoint pending; closes in Phase 8 (08-01-PLAN.md)
  - Tarea 4.3 → blocker: no macOS machine available; closes in Phase 8 (08-03-PLAN.md)

**Phase 03.1 manual items:**
- Copilot restart skill discovery, Codex CLI skill resolution, Gemini instructions load are **waived** for milestone v1.0.
- Phase 03.1 verdict: `partial` — verify script exits 0, all SUMMARYs complete, but runtime UI not verified.
- Waived items go to milestone backlog (ROADMAP), NOT in VERIFICATION.md of 03.1.
- VERIFICATION.md of 03.1 does not mention the waived manual items.

### Claude's Discretion

- Exact order of sections within VERIFICATION.md
- Wording of individual status messages
- How to format the requirement list (table vs flat list)

### Deferred Ideas (OUT OF SCOPE)

- Runtime verification of Copilot skill discovery (restart test) — backlog milestone v1.0
- Runtime verification of Codex CLI skill resolution — backlog milestone v1.0
- Runtime verification of Gemini instructions load — backlog milestone v1.0

</user_constraints>

---

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|-----------------|
| MAL-01 | Codex skill sharing via NTFS junctions (setup-sharing.ps1) | SUMMARYs for 03.1-01 and 03.1-02 both claim this requirement. verify-multi-agent-sharing.ps1 exits 0 with 36 junctions live. Marker reconciliation in 06-01 closes the ROADMAP gap; VERIFICATION.md in 06-02 closes the orphan status. |
| MAL-02 | Copilot config.json skill_directories update (setup-sharing.ps1) | Claimed in 03.1-01-SUMMARY. verify-multi-agent-sharing.ps1 Check 2 covers Copilot config correctness. Runtime UI verification is waived; partial verdict covers it. |
| MAL-03 | verify-multi-agent-sharing.ps1 health-check script created | Claimed in 03.1-02-SUMMARY. Script exists and exits 0. VERIFICATION.md in 06-02 closes the orphan. |
| MAL-04 | .gemini/instructions.md placeholder created | Claimed in both 03.1-01 and 03.1-02 SUMMARYs. File exists at .gemini/instructions.md with full skill inventory. |
| MAL-05 | Convert-CommandsToSkills.ps1 converter + 20 command-derived skill dirs | Claimed in both SUMMARYs; 36 skills verified live by verify-multi-agent-sharing.ps1 Check 3 (SKILL.md spec compliance). |

</phase_requirements>

---

## Summary

Phase 6 is a **planning-state repair phase** — no new implementation code is written. Its two outputs are:

1. **06-01:** Reconcile ROADMAP.md and STATE.md markers so they accurately reflect the actual completion state of phases 03.1 and 04 as evidenced by their SUMMARYs and scripts.
2. **06-02:** Author the missing VERIFICATION.md files for Phase 03.1 and Phase 04 — lightweight, frontmatter-driven documents that formally close the five orphaned MAL requirements and document the pending runtime blockers for Phase 04.

The research surfaces that all implementation evidence already exists. The gap is purely documentary: Phase 03.1 has two complete SUMMARYs, a passing verify script (exits 0 with 36 junctions live), and a VALIDATION.md, but no VERIFICATION.md. Phase 04 has four complete SUMMARYs and a VALIDATION.md, but no VERIFICATION.md, and two of its requirements have declared human-gated blockers. The existing VERIFICATION.md format from Phase 02 and Phase 05 gives a clear model to follow. The CONTEXT.md decisions are highly specific, reducing planning ambiguity to near zero.

**Primary recommendation:** Both plans are documentation-writing tasks. The planner should specify exact file content to be created (frontmatter fields + sections), ROADMAP/STATE marker diffs, and a mechanical criterion for done (file present + frontmatter parseable + no TODO placeholders).

---

## Standard Stack

### Core

| Tool | Version | Purpose | Why Standard |
|------|---------|---------|--------------|
| Markdown with YAML frontmatter | — | VERIFICATION.md authoring | Established pattern across all existing VERIFICATION/VALIDATION/SUMMARY files in this project |
| PowerShell | 7+ | Run existing verify scripts to confirm exit codes | Existing automation layer |
| Git | — | Commit reconciled artifacts | Version-control all planning files |

### Supporting

| Asset | Location | Purpose | When to Use |
|-------|----------|---------|-------------|
| `scripts/verify-multi-agent-sharing.ps1` | repo root | Evidence source for Phase 03.1 VERIFICATION.md | Run to confirm exit 0 before writing `complete` or `partial` verdict |
| `scripts/validate-gainknob-windows.ps1` | repo root | Evidence source for Phase 04 VERIFICATION.md | Confirms script-level automation is present even though DAW checkpoint is pending |
| `.planning/phases/03.1-multi-agent-symlinks/03.1-VALIDATION.md` | phase dir | Reference table: tasks → requirements | Use to map MAL-01..MAL-05 to artifact evidence in VERIFICATION.md |
| `.planning/phases/04-estabilizacion/04-VALIDATION.md` | phase dir | Reference table: tasks → requirements | Use to map Tarea 4.1/4.2/4.3 to artifact evidence in VERIFICATION.md |
| `.planning/v1.0-MILESTONE-AUDIT.md` | planning root | Exact orphaned-requirement list with evidence fields | Use verbatim for blocker fields — do not paraphrase |
| `.planning/phases/02-automatizacion/02-VERIFICATION.md` | phase dir | Canonical model for `status: passed` format | Style reference |
| `.planning/phases/05-crear-instalador/VERIFICATION.md` | phase dir | Canonical model for `status: human_needed` / blocker format | Style reference for partial/pending verdicts |

### No New Installation Required

This phase writes Markdown files and edits two existing Markdown files (ROADMAP.md, STATE.md). No `npm install`, `pip install`, or toolchain changes.

---

## Architecture Patterns

### Existing VERIFICATION.md Structure (from Phase 02)

```
---
phase: <phase-id>
status: passed | partial | pending_human
requirements: [REQ-ID, ...]
---

# Phase XX Verification

[One-paragraph narrative verdict]

## Requirement Coverage

- `REQ-ID`: [evidence statement with file links]

## Runtime Checks (if applicable)

- [what was run, what it confirmed]

## Residual Risks (if applicable)

- [what is NOT yet proven]
```

**Note:** Phase 05's VERIFICATION.md is longer (uses a table), but was flagged by the audit for overstating PH5-SCAFFOLD. The Phase 02 pattern is the gold standard for this project.

### CONTEXT.md-Specified VERIFICATION.md Structure (Phase 6 variant)

The CONTEXT.md decisions add a blocker pattern on top of the Phase 02 base. For `partial` verdicts:

```yaml
---
phase: 03.1-multi-agent-symlinks
status: partial
slug: multi-agent-symlinks
requirements: [MAL-01, MAL-02, MAL-03, MAL-04, MAL-05]
---
```

Per-requirement entries use one of:
- `status: complete` — implementation + automated evidence exists
- `status: partial; blocker: <what is missing>; closes_in: <plan>` — human-gated

### ROADMAP.md Marker Reconciliation Pattern

ROADMAP.md uses `[ ]` / `[x]` Markdown task list syntax. The diff for 06-01 is:

| Current state | Target state | Rule applied |
|--------------|-------------|--------------|
| `- [ ] 03.1-02-PLAN.md` | `- [x] 03.1-02-PLAN.md` | SUMMARY exists + verify script exits 0 |
| Phase 03.1 `**Status:** In progress` | `**Status:** Complete (2026-04-03)` | All plans `[x]` after above fix |
| Phase 04 plans listed as `[ ]` | As-is (plans stay `[ ]` per audit) | Plans have SUMMARYs but phase itself is `partial` — plan markers need audit |
| Phase 04 `**Status:** Planned` | `**Status:** Partial (2026-04-03)` | Implementation done, blockers declared |

**Important:** The audit notes the ROADMAP says Phase 4 is "Planned" while STATE.md says Phase 4 is "complete" — both are wrong. The reconciled truth is `partial`: all plans have SUMMARYs, but Tarea 4.1 and 4.3 have runtime blockers. The plan for 06-01 must determine the correct per-plan marker state for Phase 04 by checking each SUMMARY.

### STATE.md Reconciliation Pattern

STATE.md uses the same `[x]`/`[ ]` pattern in `## Hitos` plus a `## Progress` section. Changes needed:

- `## Hitos`: `[ ] Fase 3.1` → `[x] Fase 3.1` (if full phase gets `partial` verdict — see note below)
- `## Hitos`: `[ ] Fase 4` — remains `[ ]` or changes to `[x]` based on reconciliation rule
- `## Progress`: Update Phase 03.1 and Phase 04 lines to reflect actual plan completion counts

**Reconciliation rule ambiguity to resolve in planning:** The CONTEXT.md says "If all plans of a phase have SUMMARY + green scripts, mark phase complete." Phase 04's Tarea 4.1 and 4.3 do NOT have green automated scripts for the DAW checkpoint — they have partial evidence. The plan should address whether Phase 4 gets `[x]` in STATE.md or stays `[ ]`. Given the `partial` verdict chosen in CONTEXT.md, the safest interpretation is that STATE.md `## Hitos` keeps `[ ] Fase 4` until blockers close in Phase 8.

### Anti-Patterns to Avoid

- **Over-citing Phase 05 VERIFICATION.md as style reference:** That file was flagged by the audit for overstating PH5-SCAFFOLD. Use Phase 02 as the primary style reference.
- **Putting waived manual items in Phase 03.1 VERIFICATION.md:** They go to the milestone backlog in ROADMAP, not in the verification artifact.
- **Writing narrative blockers:** Blocker fields must point to a specific plan ID (e.g., `08-01-PLAN.md`) for mechanical traceability.
- **Separate ROADMAP/STATE operations:** Both must be reconciled atomically in 06-01.

---

## Don't Hand-Roll

| Problem | Don't Build | Use Instead | Why |
|---------|-------------|-------------|-----|
| Verify script exit code | Don't write a new health check | `pwsh -File scripts/verify-multi-agent-sharing.ps1` already exits 0/1 | Re-running existing script is the evidence; creating a new one wastes effort |
| Requirement → evidence mapping | Don't invent new evidence | Cite existing SUMMARY `requirements-completed:` entries directly | The SUMMARYs already record which requirements each plan completed |
| ROADMAP marker logic | Don't write a script to auto-update | Edit ROADMAP.md directly using the reconciliation rule | The rule is simple and the phase count is small |

---

## Common Pitfalls

### Pitfall 1: Phase 04 Plan Markers in ROADMAP

**What goes wrong:** ROADMAP currently shows all Phase 04 plans as `[ ]` even though all four have SUMMARYs. A planner might mark all four `[x]` without checking whether the individual SUMMARY exit codes support the rule.
**Why it happens:** Phase 04 plans had SUMMARYs written but the ROADMAP was never updated post-execution.
**How to avoid:** For each plan, verify: (1) SUMMARY exists, (2) automated check from VALIDATION.md passes. Plans 04-01, 04-03, 04-04 have static-check evidence (rg commands). Plan 04-02 has a pending DAW checkpoint — the automated `validate-gainknob-windows.ps1` can be checked for existence and exit code, but the human DAW checkpoint is still open.
**Warning signs:** If the plan marks all four Phase 04 plans `[x]` in ROADMAP but the phase VERIFICATION.md says `partial`, that is internally consistent — the rule allows `[x]` for plans where the SUMMARY is complete and the script exits 0, while the phase-level verdict is `partial` because one requirement has a runtime blocker.

### Pitfall 2: Confusing VALIDATION.md with VERIFICATION.md

**What goes wrong:** Both phases have VALIDATION.md files. A planner might think these already serve as verification artifacts.
**Why it happens:** VALIDATION.md is the per-phase test strategy document (created before execution, like a test plan). VERIFICATION.md is the post-execution closure document (created after work is done, summarizing what was verified).
**How to avoid:** The new VERIFICATION.md files must be created as new files. Do not rename or repurpose the existing VALIDATION.md files.

### Pitfall 3: Blocker Field Points to Wrong Plan

**What goes wrong:** Tarea 4.1 blocker might be written pointing to Phase 8 generically instead of the specific plan.
**Why it happens:** ROADMAP lists three Phase 8 plans; it is easy to reference the phase number without the plan ID.
**How to avoid:** CONTEXT.md is explicit: Tarea 4.1 closes in `08-01-PLAN.md`, Tarea 4.3 closes in `08-03-PLAN.md`. Use the exact plan file name.

### Pitfall 4: STATE.md Hitos Marker for Phase 03.1

**What goes wrong:** Phase 03.1 has verdict `partial` (runtime UI not verified), but the reconciliation rule says "if all plans have SUMMARY + green scripts, mark complete." These might appear contradictory.
**Why it happens:** The CONTEXT.md decisions use `partial` as the VERIFICATION.md verdict while the reconciliation rule could technically allow `[x]` in STATE.md for the phase.
**How to avoid:** The reconciliation rule in CONTEXT.md covers plan-level markers. Phase-level markers in STATE.md `## Hitos` should reflect the VERIFICATION.md verdict. Since 03.1's verdict is `partial`, STATE.md `## Hitos` should mark `[ ] Fase 3.1` → `[x] Fase 3.1` only if the planner decides `partial` counts as "done enough." The CONTEXT.md says: verify script exits 0, all SUMMARYs complete → these are the criteria used. The planner should make this explicit in the plan.

### Pitfall 5: Including Phase 4 Plans that Were Never Executed

**What goes wrong:** ROADMAP lists Phase 4 plan markers but the audit shows the phase was "Planned" in ROADMAP while "complete" in STATE. The actual situation is: all four plans WERE drafted and have SUMMARYs.
**Why it happens:** The contradiction in ROADMAP (showing "Planned") vs STATE (showing "complete") needs resolution, not perpetuation.
**How to avoid:** Check each SUMMARY exists, then apply the rule. Do not assume ROADMAP is ground truth.

---

## Code Examples

### Verified VERIFICATION.md frontmatter pattern (from Phase 02)

```yaml
# Source: .planning/phases/02-automatizacion/02-VERIFICATION.md
---
phase: 02-automatizacion
status: passed
verified_at: 2026-04-02
requirements:
  - Tarea 2.1
  - Tarea 2.2
  - Tarea 2.3
  - R2.1
  - R2.2
  - R2.3
  - R4.1
---
```

### Target frontmatter for Phase 03.1 VERIFICATION.md

```yaml
---
phase: 03.1-multi-agent-symlinks
status: partial
verified_at: 2026-04-03
requirements:
  - MAL-01
  - MAL-02
  - MAL-03
  - MAL-04
  - MAL-05
---
```

### Target frontmatter for Phase 04 VERIFICATION.md

```yaml
---
phase: 04-estabilizacion
status: partial
verified_at: 2026-04-03
requirements:
  - Tarea 4.1
  - Tarea 4.2
  - Tarea 4.3
---
```

### Blocker field pattern (from CONTEXT.md decisions)

```markdown
- `Tarea 4.1`: partial
  - blocker: DAW load not tested; closes in Phase 8 (08-01-PLAN.md)
- `Tarea 4.3`: partial
  - blocker: no macOS machine available; closes in Phase 8 (08-03-PLAN.md)
```

### ROADMAP marker diff for 03.1-02 (source of truth: CONTEXT.md)

```diff
-  - [ ] 03.1-02-PLAN.md — Junction verification script + README Multi-Agent section + .gemini placeholder
+  - [x] 03.1-02-PLAN.md — Junction verification script + README Multi-Agent section + .gemini placeholder
```

And the phase status line:

```diff
- **Status:** In progress (1/2 plans complete, 2026-04-02)
+ **Status:** Partial (2026-04-03)
```

---

## State of the Art

| Old Approach | Current Approach | When Changed | Impact |
|--------------|-----------------|--------------|--------|
| No VERIFICATION.md for a phase | VERIFICATION.md with structured frontmatter required for milestone gate | Established in Phase 02 | Audit can mechanically evaluate phases without reading full narrative |
| VALIDATION.md as test strategy only | VALIDATION.md (test strategy, pre-execution) + VERIFICATION.md (closure, post-execution) | Phase 02 onwards | Clear separation of "what will be tested" vs "what was verified" |
| Free-form status in ROADMAP | `status:` frontmatter field with constrained values (complete/partial/pending_human) | Phase 6 formalization | Audit-parseable without fuzzy reading |

---

## Open Questions

1. **Should Phase 04 plan markers in ROADMAP go to `[x]`?**
   - What we know: All four Phase 04 plans have SUMMARYs. The reconciliation rule says SUMMARY + script-exits-0 = `[x]`.
   - What's unclear: Plans 04-01, 04-03, 04-04 have rg-based static checks. Plan 04-02 has a pending DAW checkpoint. The validate script *exists* (exits 0 for script-level checks), but the DAW step is manual-only.
   - Recommendation: The planner should resolve this in 06-01 by checking whether `validate-gainknob-windows.ps1` exits 0 in the current repo state. If it does, the automated portion is green, and 04-02 can be `[x]` with the VERIFICATION.md recording the DAW blocker. If it doesn't run cleanly in this environment, keep `[ ]` and note why.

2. **Should STATE.md `## Hitos` mark `[x] Fase 3.1` given `partial` verdict?**
   - What we know: CONTEXT.md says verify script exits 0 + all SUMMARYs = phase marked complete in ROADMAP and STATE.md.
   - What's unclear: The VERIFICATION.md verdict is `partial` (runtime UI not verified), but the reconciliation rule's trigger conditions (SUMMARY + green script) ARE met.
   - Recommendation: The rule as written in CONTEXT.md applies — Phase 03.1 satisfies the trigger conditions, so STATE.md `## Hitos` should update to `[x] Fase 3.1`. The `partial` VERIFICATION.md verdict is the nuanced record; the Hito marker is the binary gate. The planner should state this explicitly in 06-01.

---

## Validation Architecture

### Test Framework

| Property | Value |
|----------|-------|
| Framework | PowerShell native (no test framework — existing verification scripts) |
| Config file | none |
| Quick run command | `pwsh -File scripts/verify-multi-agent-sharing.ps1` |
| Full suite command | `pwsh -File scripts/verify-multi-agent-sharing.ps1 -Verbose` |

### Phase Requirements → Test Map

| Req ID | Behavior | Test Type | Automated Command | File Exists? |
|--------|----------|-----------|-------------------|-------------|
| MAL-01 | Codex NTFS junctions are live | integration | `pwsh -File scripts/verify-multi-agent-sharing.ps1` | ✅ |
| MAL-02 | Copilot config.json has skill_directories | integration | `pwsh -File scripts/verify-multi-agent-sharing.ps1` | ✅ |
| MAL-03 | verify-multi-agent-sharing.ps1 exists and exits 0 | smoke | `pwsh -File scripts/verify-multi-agent-sharing.ps1` | ✅ |
| MAL-04 | .gemini/instructions.md exists with skill inventory | static | `Test-Path .gemini/instructions.md` | ✅ |
| MAL-05 | All SKILL.md files are spec-compliant | integration | `pwsh -File scripts/verify-multi-agent-sharing.ps1` | ✅ |

**Note:** Phase 6 itself produces only documentation artifacts. The "tests" for Phase 6 are structural checks: does the VERIFICATION.md exist, is the frontmatter parseable YAML, are ROADMAP/STATE markers updated correctly. These are verified by inspection at the end of each plan.

### Sampling Rate

- **Per task commit:** Visually inspect created/modified file — confirm frontmatter is valid YAML and required fields are present.
- **Per wave merge:** Confirm ROADMAP and STATE.md changes are internally consistent (no `[x]` marker on a plan that lacks a SUMMARY).
- **Phase gate:** ROADMAP 03.1-02 shows `[x]`, Phase 03.1 status updated, Phase 03.1 VERIFICATION.md exists with `status: partial`, Phase 04 VERIFICATION.md exists with `status: partial`, both VERIFICATION.md frontmatters parse without error.

### Wave 0 Gaps

None — existing scripts and artifact files are the only infrastructure needed. No new test files required.

---

## Sources

### Primary (HIGH confidence)

- `.planning/phases/06-reconciliar-estado-y-verificacion/06-CONTEXT.md` — all locked decisions, verdict values, blocker format, waived items
- `.planning/v1.0-MILESTONE-AUDIT.md` — exact gap list, evidence fields, orphaned requirement details
- `.planning/phases/02-automatizacion/02-VERIFICATION.md` — gold-standard VERIFICATION.md format
- `.planning/phases/03.1-multi-agent-symlinks/03.1-01-SUMMARY.md` — requirements-completed: [MAL-01, MAL-02, MAL-04, MAL-05]
- `.planning/phases/03.1-multi-agent-symlinks/03.1-02-SUMMARY.md` — requirements-completed: [MAL-03, MAL-04, MAL-05]
- `.planning/phases/04-estabilizacion/04-VALIDATION.md` — per-task requirement map, manual-only items
- `.planning/ROADMAP.md` — current marker states, phase status lines
- `.planning/STATE.md` — current Hitos and Progress section

### Secondary (MEDIUM confidence)

- `.planning/phases/05-crear-instalador/VERIFICATION.md` — style reference for `partial`/`human_needed` verdicts (note: audit flagged this file for overstating PH5-SCAFFOLD; use cautiously as style, not as a faithfulness model)
- `.planning/phases/03.1-multi-agent-symlinks/03.1-VALIDATION.md` — task → requirement mapping for Phase 03.1

### Tertiary (LOW confidence)

None — all claims are grounded in existing project files.

---

## Metadata

**Confidence breakdown:**
- User constraints / locked decisions: HIGH — verbatim from CONTEXT.md
- Standard stack: HIGH — no new tools, all existing project artifacts
- Architecture patterns: HIGH — based on existing VERIFICATION.md files in the project
- Pitfalls: HIGH — based on explicit contradictions catalogued in the audit file
- Open questions: MEDIUM — interpretations of reconciliation rule edge cases; one of two questions has a clear answer from CONTEXT.md wording

**Research date:** 2026-04-03
**Valid until:** 2026-05-03 (stable domain — planning artifacts only, no external API changes)
