# Carry/strike progression — 2026-12-06
- Source: user request, workshop_progress.gd and kitchen.gd.
- Existing discrepancy: pickup action began with one cookie but fixed inventory of 30 allowed stockpiling; grip mainly changed radius and windup, rhythm only recovery.
- Decision: a single dynamic capacity for held inventory, area pickup, sorter collection and group strike. Start at one; tools 1/3/6/12 plus grip bonus 0/1/3/6. Start cycle 0.90 s; higher tools shorten it. Rhythm affects both windup and recovery.
- Preserve source-based finds, upgrade purchases and saved progress; never discard carried overflow on load or tool switch.
- Validation: monotonic capacity/speed, purchase gating, save roundtrip, actual four-cookie pickup/strike and overflow protection. All passed; feel still awaits the user.
- No new engine APIs or external assets required.
