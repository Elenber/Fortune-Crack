# Free construction — 2026-12-07
User request: place conveyors, content sorters, cookie destroyers and storage freely; provide floor space.
Godot stable references:
- https://docs.godotengine.org/en/stable/classes/class_physicsdirectspacestate3d.html
- https://docs.godotengine.org/en/stable/classes/class_plane.html
Use floor-plane aim, 2m snapping and four rotations; intersect_shape checks existing obstacles/pile.
Each module owns saved physical cookie IDs. Fixed step moves one edge; blocked output retains stock.
Sort scanner reads deterministic content seeds without discovering/rewarding cookies.
Legacy fixed machinery and its saved queues remain available for existing purchases.
Development commands use separate save path; ordinary slot remains untouched after switching.
