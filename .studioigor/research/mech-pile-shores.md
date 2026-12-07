# Pile shores — 2026-12-06
Source: user's screenshot and cookie_support.gd _fill_mound.
Root cause: occupied support columns end abruptly at the rectangle exclusions; only the front aisle had an existing taper.
Fix: shared distance to all cleared zones drives the layer score; narrow islands are lowered too. Layout version 4 invalidates old slot relocations without discarding IDs or collected progression.
Validation: near-shore height check, ceiling bound, room span, save/load, 72000 expansion and 300000 reduction; failures=0. Three actual rendered views inspected.
Evidence: .studioigor/checks/findings-ixor7hk_/check.log and shore PNGs.
Limits: simplified support-grid simulation remains; no claim of fully rigid-body-correct stacking.
