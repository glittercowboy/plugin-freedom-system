---
phase: 6
slug: reconciliar-estado-y-verificacion
status: draft
nyquist_compliant: false
wave_0_complete: false
created: 2026-04-03
---

# Phase 6 — Validation Strategy

> Per-phase validation contract for feedback sampling during execution.

---

## Test Infrastructure

| Property | Value |
|----------|-------|
| **Framework** | PowerShell native (existing verification scripts — no test framework) |
| **Config file** | none |
| **Quick run command** | `pwsh -File scripts/verify-multi-agent-sharing.ps1` |
| **Full suite command** | `pwsh -File scripts/verify-multi-agent-sharing.ps1 -Verbose` |
| **Estimated runtime** | ~5 seconds |

---

## Sampling Rate

- **After every task commit:** Visually inspect created/modified file — confirm frontmatter is valid YAML and required fields are present.
- **After every plan wave:** Confirm ROADMAP and STATE.md changes are internally consistent (no `[x]` marker on a plan that lacks a SUMMARY).
- **Before `/gsd:verify-work`:** Full suite must be green + phase gate checks pass.
- **Max feedback latency:** ~5 seconds (script) + visual inspection

---

## Per-Task Verification Map

| Task ID | Plan | Wave | Requirement | Test Type | Automated Command | File Exists | Status |
|---------|------|------|-------------|-----------|-------------------|-------------|--------|
| 6-01-01 | 01 | 1 | MAL-01, MAL-02, MAL-03, MAL-04, MAL-05 | static/inspection | `pwsh -File scripts/verify-multi-agent-sharing.ps1` | ✅ | ⬜ pending |
| 6-01-02 | 01 | 1 | MAL-01..05 | static/inspection | Inspect ROADMAP.md markers | ✅ | ⬜ pending |
| 6-02-01 | 02 | 1 | MAL-01, MAL-02, MAL-03, MAL-05 | static/inspection | Inspect 03.1 VERIFICATION.md frontmatter | ❌ W0 | ⬜ pending |
| 6-02-02 | 02 | 1 | MAL-04 | static/inspection | Inspect 04 VERIFICATION.md frontmatter | ❌ W0 | ⬜ pending |

*Status: ⬜ pending · ✅ green · ❌ red · ⚠️ flaky*

**Phase Gate (end of Phase 6):**
- ROADMAP `03.1-02` shows `[x]`
- Phase 03.1 status updated to `Partial` in ROADMAP
- `03.1-VERIFICATION.md` exists with `status: partial` in frontmatter
- `04-VERIFICATION.md` exists with `status: partial` in frontmatter
- Both VERIFICATION.md frontmatters parse without error

---

## Wave 0 Requirements

None — existing scripts and artifact files are the only infrastructure needed. No new test files required.

*Existing infrastructure covers all phase requirements.*

---

## Manual-Only Verifications

| Behavior | Requirement | Why Manual | Test Instructions |
|----------|-------------|------------|-------------------|
| ROADMAP/STATE marker consistency check | MAL-01..05 | No parser — visual diff needed | Review ROADMAP.md Phase 03.1 and Phase 04 sections; confirm `[x]` markers match plans that have SUMMARY + green script |
| VERIFICATION.md YAML frontmatter validity | MAL-01..05 | No YAML linter configured | Open file, confirm frontmatter fields: `phase`, `status`, `verdict` all present and values from constrained set |

---

## Validation Sign-Off

- [ ] All tasks have `<automated>` verify or Wave 0 dependencies
- [ ] Sampling continuity: no 3 consecutive tasks without automated verify
- [ ] Wave 0 covers all MISSING references
- [ ] No watch-mode flags
- [ ] Feedback latency < 30s
- [ ] `nyquist_compliant: true` set in frontmatter

**Approval:** pending
