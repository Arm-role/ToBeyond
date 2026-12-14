# Evidence-driven delivery standard
Owner request: every completed change must be reviewable without launching the game personally. Evidence is a deliverable, not an optional follow-up.

## Definition of done
1. Identify the requested behavior, acceptance criteria, and exact branch, version, commit, and CI run. Record any choices made without explicit guidance.
2. Run applicable native checks and browser playtest. Report expected and actual values, input/fixture, pass/fail, and regressions. Do not lower a gate to hide a failure. Distinguish QA fixtures from ordinary play.
3. Capture actual runtime evidence of the changed feature on that exact build. Use existing CI Chromium PNGs, new targeted screenshots, video/GIF or frame sheets as needed. Include before/after if a comparable earlier capture exists. Label diagrams, analytical predictions, static renders, and mockups as such; never substitute them for runtime evidence. Never invent screenshots or test results.
4. Inspect the captured evidence for visual correctness (alignment, clipping, readability, timing, state changes) and report unresolved flaws. Provide images inline where accessible or direct evidence artifact links; if unable to retrieve or inspect a file, state so. A playable URL is supplementary, not the evidence itself.
5. Report the scope of changes, remaining issues, and status. Implemented = committed only; Verified = applicable tests and runtime evidence reviewed; Ready for Review = evidence delivered; Approved = user approves. CI or deployment pending/failed is not finished. No fabricated background completion promises.

## Evidence by change
| Change | Minimum appropriate evidence |
|---|---|
| UI / UX | Real before/after screenshots, relevant interaction states, resolution and checks |
| Animation / VFX | Actual frame sequence or GIF/video, loop/timing or pivot metrics and relevant regression |
| Gameplay | Reproducible input and actual step-by-step runtime screenshots, state changes and test results |
| Logic | Flow and input/expected/actual table from deterministic test; runtime images for visible behavior |
| Balance | Real simulation output, sample count, seed/assumptions, graph/table, limitations |
| Bug fix | Failure evidence and actual passing retest, no unrelated changes |
| Architecture | Diagram of real code and relevant execution checks |

## CI evidence
Use GitHub Actions run artifacts (currently vfx-web-evidence) and logs. Preserve the version/commit and scenario with captures. Add feature-specific evidence when existing captures do not demonstrate the requested behavior. If output is unavailable, provide the exact blocker and any available logs instead of asking the owner to test to establish basic correctness. Human playtesting remains a separate design approval gate.
