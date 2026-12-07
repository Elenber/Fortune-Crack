# Fortune Crack — cozy cookie asset pass
Requested: Tripo model + Suno destruction sound. Status: prompts prepared; both websites currently require user sign-in. No provider output or integration claimed.

## Look
Whole fortune cookie: rounded folded wafer silhouette, central pinch, honey-gold crust, cream highlights, restrained caramel edges, sparse baked freckles, matte fine pores. No face, glossy plastic, exposed fortune, or noisy detail. Ordinary and golden cookies must remain visually distinguishable only where gameplay intends.

## Delivery
- Tripo: one whole closed cookie as textured GLB; hero target 800–1500 triangles (ceiling 2000), one material, 1024px base-color/roughness/normal as needed. Inspect underside, wafer thickness, holes, UVs and normals.
- Derive matching left/right broken shells from the accepted mesh in Blender; do not generate mismatched halves separately. Match existing cookie dimensions, pivot and lower/upper bounds before replacing gameplay mesh.
- Dense pile: separate simplified silhouette mesh, target 20–40 triangles, one shared 256px texture/material. Profile before adoption: 275000 instances make hero meshes unsuitable for the entire heap.
- No changes to cookie IDs, pile support, collisions, loot, saves or rarity for this asset pass.

## Sound
Suno Sounds / One-Shot: short dry wafer snap + soft crumb decay. Produce pairs for main/soft/strong variants, choose 3–5 takes. Source samples may be longer than prompt; trim after audition.
Final target 0.2–0.45s, mono WAV, 48kHz, 16-bit, peak <= -3dBFS, no silence/reverb/music/voice.
Keep current synthesized sound as fallback until generated takes are accepted and tested.

## Validation
Preview whole/halves in hand, edge of heap and full-room view. Compare current performance before switching pile mesh.
Listen to isolated crack, repeated hand cracks and overlapping automated destroyers. Similar loudness across takes, avoid sharp spikes and fatigue.
Verify provider plan/export rights against the actual generation account; record task IDs, download originals and provenance before importing.

## Files
tripo_prompt.txt — model request.
suno_sounds_prompts.txt — three one-shot sound directions.
Reference image generated separately as visual direction, not a Tripo mesh.


## Generation result — 2026-12-07
- Tripo generated task 6c4eeb09-1de4-4293-b030-126a55da1167; source GLB downloaded and retained (29452 triangles).
- Prepared whole model (1500 triangles), two fracture halves, and a 40-triangle pile proxy. Files: assets/cookies/.
- Source preparation script, Blender scene, report and original GLB retained here. Preview scene: assets/cookies/cookie_preview.tscn (F6).
- Current sound provider is SYNTX.AI, superseding Suno. Its documented SFX generator is in the Telegram bot; browser permission for Telegram was declined. No audio generated or charged. Prompt: syntx_sfx_prompt.txt.
- Gameplay mesh/sound replacements pending; preview and physical scale require review before applying to the huge pile.
