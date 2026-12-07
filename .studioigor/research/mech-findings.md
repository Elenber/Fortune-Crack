# Findings feedback — 2026-12-06
- Existing bug: a grouped strike retains only the last research string, and supply overwrites/shares its toast.
- Scope: retain every part/page finding and new uncommon/rare/golden note in a saved recent journal; queue short notifications; keep loot chances unchanged.
- UI: Tab opens the existing workshop; journal uses the former idle note-preview area, golden card previews still display temporarily.
- Acceptance: mixed batch preserves research and supply separately; full note bodies can be reread; journal survives reload; older saves without journal still load.
- Limits: last 80 entries, up to 8 pending toasts; full text retained in journal when feed is busy.
- Sources: https://docs.godotengine.org/en/stable/classes/class_richtextlabel.html (built-in scrolling, wrapping and selection); https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html (persistent state).
