---
phase: 02-automatizacion
plan: "01"
subsystem: infra
tags: [powershell, windows, validation-cache, vswhere, pluginval]
requires: []
provides:
  - Shared PowerShell automation primitives for logging, native command execution, tool discovery, and elevation checks.
  - PowerShell validation cache helpers that preserve the existing JSON cache contract.
  - Documentation for calling the cache helpers from future wrappers and hooks.
affects: [02-02-PLAN.md, 02-03-PLAN.md]
tech-stack:
  added: [PowerShell 7, Get-FileHash, ConvertFrom-Json, ConvertTo-Json]
  patterns: [strict-mode bootstrap, structured native invocation, config-backed tool discovery, JSON cache round-trip normalization]
key-files:
  created: [scripts/lib/windows-automation.psm1, .claude/utils/validation-cache.ps1, .planning/phases/02-automatizacion/02-01-SUMMARY.md]
  modified: [.claude/utils/validation-cache.md, .planning/STATE.md, .planning/ROADMAP.md]
key-decisions:
  - "Keep the Windows automation layer additive and leave scripts/build-and-install.sh untouched to protect the macOS workflow."
  - "Use vswhere.exe for Visual Studio and MSBuild discovery rather than registry scraping or PATH assumptions."
  - "Normalize validation cache expiry values as DateTimeOffset before comparison so ConvertFrom-Json date coercion does not break cache hits."
patterns-established:
  - "Pattern 1: strict-mode PowerShell module bootstrap with reusable helper exports."
  - "Pattern 2: cache entries written as JSON but compared through normalized PowerShell primitives."
requirements-completed: [Tarea 2.2, R2.2, R2.3, R4.1]
duration: 50min
completed: 2026-04-02
---

# Phase 02-automatizacion Plan 01: Windows Automation Helpers Summary

**Windows PowerShell automation primitives plus JSON validation cache parity for future build and hook wrappers**

## Performance

- **Duration:** 50 min
- **Started:** 2026-04-02T16:58:00Z
- **Completed:** 2026-04-02T17:47:44Z
- **Tasks:** 2
- **Files modified:** 6

## Accomplishments
- Added `scripts/lib/windows-automation.psm1` with reusable logging, native invocation, tool discovery, Visual Studio/MSBuild lookup, install-path helpers, and elevation checks.
- Ported `.claude/utils/validation-cache.sh` to `.claude/utils/validation-cache.ps1` while preserving the JSON cache contract under `.claude/cache/validation-results.json`.
- Documented the PowerShell cache API in `.claude/utils/validation-cache.md` for future wrappers and hooks.

## Task Commits

Each task was committed atomically:

1. **Task 1: Create shared Windows automation helpers** - `7bc31c0` (feat)
2. **Task 2: Port validation cache behavior to PowerShell** - `5a4b949` (feat)
3. **Task 2 follow-up: normalize validation cache timestamps** - `3bf803f` (fix)

## Files Created/Modified
- `scripts/lib/windows-automation.psm1` - Shared PowerShell helper module for Windows automation.
- `.claude/utils/validation-cache.ps1` - PowerShell cache API with checksum, hit, write, cleanup, and expiry handling.
- `.claude/utils/validation-cache.md` - PowerShell usage contract for the cache helpers.
- `.planning/STATE.md` - Updated execution state for Phase 2 progress.
- `.planning/ROADMAP.md` - Marked plan 02-01 progress in the roadmap.

## Decisions Made
- Kept the Windows automation layer additive so macOS shell scripts remain untouched.
- Used `vswhere.exe` for VS/MSBuild discovery to avoid brittle registry or PATH assumptions.
- Normalized cache expiry values to `DateTimeOffset` before comparison so JSON date coercion does not create false cache misses.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] Validation cache hit checks failed after JSON date coercion**
- **Found during:** Task 2 (Port validation cache behavior to PowerShell)
- **Issue:** `ConvertFrom-Json` materialized `expires_at` as a date object, and the initial string parsing path produced false misses in `Test-ValidationCacheHit`.
- **Fix:** Added `ConvertTo-ValidationDateTimeOffset` and used it in hit and cleanup comparisons.
- **Files modified:** `.claude/utils/validation-cache.ps1`
- **Verification:** Cache write + hit smoke test passed with a 24-hour TTL.
- **Committed in:** `3bf803f` (follow-up fix commit)

**Total deviations:** 1 auto-fixed (1 bug)
**Impact on plan:** Necessary correctness fix. No scope creep.

## Issues Encountered
- The first cache-hit smoke test used a 1-hour TTL and was too close to the current clock state for a reliable verification. Re-running with a 24-hour TTL confirmed the hit path after the timestamp normalization fix.

## User Setup Required
None - no external service configuration required.

## Next Phase Readiness
- Shared PowerShell helpers are ready for the Windows build/install wrapper in 02-02.
- Validation cache callers can now rely on stable hit/miss behavior across date coercion and locale differences.

---
*Phase: 02-automatizacion*
*Completed: 2026-04-02*
