# Room stock — 2026-12-06
- Request: fill the room with more cookies.
- Existing system: MultiMesh, spatial support slots and simplified pile colliders; preserve these rather than add 300000 rigid bodies.
- Footprint: superellipse with wall margins and reserved interaction corridors. Layout version increased to reject old slot coordinates while retaining cookie IDs and progression.
- Measured baseline: 300000 IDs serialize in ~37 ms. Batch frequent autosaves to once per second, flush on menu/focus loss/window close; test the flush.
- Acceptance: scene loads; pile remains under ceiling and spans room; old 72000 save expands without duplicating carried cookies; loot and findings regressions pass.
- Evidence: .studioigor/checks/findings-ilq9qfql/check.log and blank-cookie.png; model/tests/findings_check.gd exercises old-layout loading.
- Full-frame profiling and a long user playtest remain pending.
