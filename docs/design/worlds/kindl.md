# Kindl — world style sheet

**Status:** Kindl's sheet under the style guide's §8 (owner's call, 2026-12-10: each world has its
own style). Kindl is **being built on branch `snow-moon`**
(`docs/superpowers/specs/2026-11-29-snow-moon-design.md`, plan
`docs/superpowers/plans/2026-11-30-kindl.md`). This sheet records what the owner has settled; the
plan's last task writes the built rules here (the snow, Kindl's light, far worlds through air),
with what the owner approves from renders.
**When `snow-moon` merges** (it was branched before the split and writes into the old §3.9 of
the guide), resolve `docs/design/visual-style.md` by moving its additions, not keeping them in
§3.9: *The snow* and *Kindl's light* come here; *Far worlds through air* and the owner's
2026-12-06 rule that distant ground is smooth-shaded on every world go to the guide's §8.2; its
§7 look-test entry is dropped, since *Tried and rejected* below records it. The snow-moon spec's
own `§3.9` pointers then mean this sheet or §8.2.
**Section signs** (§) here are the style guide's (`docs/design/visual-style.md`), unless they name
another document. The guide's §0 binds here as everywhere.

## The look in one breath

WADIS's Christmas snow moon: a **cozy Christmas snowscape**, storybook more than polar wasteland.
Warm low sun on soft snow, blue shade, snow falling gently, evergreens dusted with snow. The land
is faceted and flat-coloured like WADIS's, lit by the **middle look**, which is Kindl's alone.

- **Palettes:** `SpacePalette.WORLDS` entry `snow` (index 9), for everything on Kindl. Every
  colour is the owner's to approve from renders.
- **Light and environment:** the middle look (below) wherever you are in Kindl's air; above it,
  and on every other world and in space, the outside keeps today's look. The cabin keeps its own.
- **Shaders:** none of its own yet. `ground_ease.gdshader` as every world (§8.2). The Christmas
  towns' window glow, when that design asks for it, is added here and to `WORLD_SHADERS`.
- **Approvals:** the feel, 2026-11-30 (snow-moon spec §1); the middle look, 2026-12-01.

## The middle look

Chosen by the owner on 2026-12-01 after a look test (snow-moon spec §7.6): one village street,
four looks, timed at 1280 × 720 on the GTX 960.

- **Light from the sky:** ambient from the sky, blended in with the air as the sky is, so shade
  takes the sky's colour (blue shade on snow) instead of one flat ambient.
- **Filmic tone:** ACES, with an exposure per light, so bright snow and lamps roll off.
- **HDR bloom:** additive glow above an HDR threshold of 1.0, so only true lights bloom.
- **Where it switches:** where Kindl's air begins, with the exposure set so mid-tones match on
  both sides.

## Tried and rejected

- **The full look** (middle plus textures, SSAO, volumetric fog, soft sun shadows, MSAA 2x). The
  owner liked it ("I do like full but am happy with middle if that is the performance balance"),
  but it ran at 78 fps on a bare street against middle's 135 and the floor of 80 (§2.6). If a later
  frame-budget pass frees the time, textures come first (1.6 ms), only on the owner's word.
- **Lean** (middle plus textures, very low SSAO, volumetric fog): 98 fps on the bare street; not
  chosen.
