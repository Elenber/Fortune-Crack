# Blank cookies — 2026-12-06
User request: add blank cookies so predictions feel special.
Existing Kind.EMPTY already existed at 7%; main change is frequency and feedback.
Decision: 70% without notes, 17% predictions, 13% unchanged effects. Preserve independent workshop loot and guaranteed quest notes.
Acceptance: blanks reward crumbs; mixed batch ranks an actual note above blanks; empty outcomes do not replace readable paper; saves and journal remain compatible.
Evidence: tests/run_findings_check.py, seed 771234, 20000 cookies: 14063 empty, 3333 predictions, 1600 buffs, 1004 curses; failures=0 including save roundtrips and golden-cookie checks.
Capture: .studioigor/checks/findings-6mb7yacb/blank-cookie.png.
No new engine APIs or external assets; research is the existing loot code and reproducible distribution measurement.
