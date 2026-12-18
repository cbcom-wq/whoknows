# The sky beyond: a painted nebula around the system

**Date:** 2026-12-10. **Status:** design, for the owner's approval.
**Concept:** https://claude.ai/artifact/7n9FejSePePoUuQv3mRRjr (source `docs/concepts/space-sky/index.html`,
throwaway three.js, committed with this design as the recipe's source; its colours are a mood
guide, not Godot's).

## 1. Why

The owner, 2026-12-10: "a static beautiful starry sky as like the universe around our system. Not
somewhere you can go, just for looks and something to pull lighting from." Two pictures came with
it: a magenta, violet and orange nebula with a blue heart, and a blue Milky Way band glowing pink.

Today space has no stars at all: the outside's sky is a near-black `ProceduralSkyMaterial`
gradient (`SpacePalette.SPACE_SKY_TOP` / `HORIZON` / `GROUND_BOTTOM`, `flight_test.tscn`), and
shade outside is one flat colour (`SpacePalette.AMBIENT` at `AirMood.SPACE_AMBIENT_ENERGY` 0.4,
`ambient_light_source` COLOR, `flight_test.gd:645`).

## 2. What the owner decided

- **The look: "Nebula clouds"** from the concept, at **sky brightness 0.25** (dim). Magenta and
  violet clouds with dark gaps, an orange edge where they are thickest, a blue heart, dust, and
  three layers of stars tinted warm, white and cool.
- **One fixed sky for the whole game.** We will probably stay in one system; the simplest wins. No
  per-system turn, no per-system sky.
- **Approach A** (below): a picture painted once, drawn by a small sky shader.
- It is part of the **space style** (style guide §1–§7): it is the universe, not a world's.
- **Built after `snow-moon` merges** (owner, 2026-12-10), on top of finished Kindl: no conflict in
  `AirMood`, and Kindl's approved look is re-rendered with the nebula once.
- **Planets take the sky's light too** (owner, 2026-12-10): everything in space is lit by the same
  sky, so a planet's night side seen from orbit gets the same faint tint as a rock's.

## 3. Goals, non-goals, anti-goals

**Goals**
- In space, in every view of the outside (the chase view and the canopy feed through the windows,
  guide §2.7), the nebula and stars sit behind everything, fixed to the universe: they never move
  with the ship, the floating origin or the sky's turn in air.
- The sky's light reaches shaded sides: a rock's night side and a ship's dark flank take a faint
  violet-blue tint from it instead of today's flat near-black.
- Coming down into a world's air stays as smooth as today: the nebula fades as the air thickens.
- At least 80 fps at 1280 × 720 on the GTX 960 in every view (guide §2.6), with the cost measured.

**Non-goals**
- Anything you can fly to; any change to the star, belts or dust, or to the planets beyond the
  sky's faint light on their night sides (§2).
- A sky per system, or a turn per system.
- A world's night sky showing the nebula through thick air. Worlds keep today's night until a
  world's sheet asks for it (guide §8); this design only gives sheets a way to (§5.3).

**Anti-goals** (a failure even if it works)
- A bright sky that does the lights' job: the space style's "outside is dark, so the lights
  uncover things" (guide §3.8) must still read. A rock's night side stays dark enough that the
  ship's floods visibly uncover it.
- A nebula that swims or slides as you turn, fly or cross into air.
- A visible jump or seam: at the edge of air, at the picture's wrap, or at its poles.
- Stars that shimmer or crawl as the camera turns.
- Touching the cabin: the interior camera keeps its own environment (`ship_interior.tres`).

## 4. Approaches (owner picked A)

- **A. A picture painted once plus a small sky shader.** Picked. A tool paints the nebula once into
  a high-resolution picture kept in the project; a sky shader draws it and blends in the same air
  colours `AirMood` uses today, so arrivals behave as now. Shade takes light from the sky in
  space. About one texture read per sky pixel. One new exterior shader, which the guide lets the
  owner allow (§8.1, `WORLD_SHADERS`).
- B. The same picture with the engine's `PanoramaSkyMaterial` in space, swapped for today's sky
  where the air begins. No shader, but a visible jump at the swap and two paths through `AirMood`.
- C. Paint the nebula live in a sky shader every frame. No picture, but six-octave noise on every
  sky pixel, an estimated few milliseconds on the GTX 960 against the 80 fps floor.

## 5. The design

### 5.1 The picture

- **Painted by a tool, once:** `tools/space_sky/paint_space_sky.gd` (a Godot script run with the
  real renderer, as the probes are; headless cannot render) draws the concept's nebula, using a
  paint shader that lives with the tool (`tools/space_sky/paint_space_sky.gdshader`, not a game
  shader), into an equirectangular picture, and saves it as
  `data/sky/space_sky.exr`. Re-running it gives the same picture (a fixed seed).
- **The recipe is the concept's "Nebula clouds"** (`MOODS.nebula` in the concept page: band
  normal, band width, cloud amount and scale, dust, core direction and strengths, three star
  layers). Its colours become `SpacePalette` constants (`NEBULA_BASE`, `NEBULA_A`, `NEBULA_B`,
  `NEBULA_C`, `NEBULA_CORE`), fed to the paint shader as uniforms; the tool is in
  `PAINTING_FILES`. The picture is painted at full strength; the 0.25 lives in the sky shader
  (§5.2) so it can be tuned without repainting.
- **Size and format:** *starting* 4096 × 2048, HDR, VRAM-compressed (BC6H) on import. The builder
  checks from renders that the stars stay crisp and nothing bands, and may go to 8192 × 4096 if
  stars smear; the memory cost goes in the report.
- **Stars:** the brightest layer is a pixel or two across at 1280 × 720, never sub-pixel points
  that shimmer. The picture's stars are pre-filtered (soft Gaussians, as in the concept), and the
  texture has mipmaps.

### 5.2 The sky shader

`data/materials/exterior/space_sky.gdshader` (`shader_type sky`) replaces the outside
environment's `ProceduralSkyMaterial` everywhere `flight_test` builds it.

- **The air part** is today's sky, value for value: the same top, horizon, ground-horizon and
  ground-bottom colours and curves (`sky_curve` / `ground_curve` 0.15) that `AirMood.apply`
  writes, now as shader parameters, drawn as `ProceduralSkyMaterial` draws them.
- **The sun:** with no air the star's own glow stays in the sky (`SKY_MODE_LIGHT_AND_SKY`,
  `sun_angle_max` = `halo_deg`), drawn as `ProceduralSkyMaterial` draws its sun, so space keeps
  today's 1° glow; in air it is out of the sky and `StarHalo` glows, as today.
- **The nebula:** the picture, read along the view direction turned back by the sky's turn (a
  `universe_turn` basis parameter `AirMood` writes with `sky_rotation`), so it stays fixed to the
  universe however the sky turns in air. It is added to the air part times `nebula_energy`
  times `nebula_show` (§5.3). **What the first renders must match is the look the owner picked**,
  not the number: the concept showed 0.25 through ACES tone mapping, and space in the game is
  linear, where the same number reads two to three times brighter. The builder sets the starting
  `nebula_energy` so a render matches the concept at 0.25 side by side (*builder's call*), and the
  owner settles the final value at the checkpoint.
- **Shade from the sky.** The outside environment's `ambient_light_source` becomes SKY, and
  `ambient_light_sky_contribution` comes from the mood: 1 in space (shade lit by the sky's light,
  nebula included), falling with the air to whatever the world asks (0 on a default world, so its
  shade is today's colour ambient). `ambient_light_energy` stays `SPACE_AMBIENT_ENERGY` in space
  (*starting*; tuned so a rock's night side is faintly tinted and still dark, the anti-goal above).
  The concept's "sky's light on ship and rock" slider was left at its default 0.6, not picked; it
  is a starting point only.
  Reflections stay as the engine gives them; the materials are rough.
- **The cost:** one texture read and a few multiplies per sky pixel; the radiance is re-made only
  when `AirMood` writes (as today; `Sky.PROCESS_MODE_INCREMENTAL`). Measured, not assumed (§6).
- **Allowed** in `WORLD_SHADERS` against `docs/design/visual-style.md`, which names it (§7).

### 5.3 Air, and what a world can ask for

- `AirMood.mood()` gains `&"nebula_show"`: 1 with no air, falling to 0 by `TOP_FULL_AT` (0.6) on a
  default world, by the same `smoothstep(0, TOP_FULL_AT, air)` the top's colour uses, so the
  nebula leaves with the black of space. Night or day makes no difference on a default world.
- It also gains `&"sky_light"`, the ambient's sky contribution: `lerp(1.0, world, t)` with `t` the
  top's air as above, where `world` is what the world asks in its air: 0 on a default world (today's
  colour ambient on the ground), `LIT_SKY` on Kindl (`snow-moon`'s key, which means the same thing).
  So Kindl's shade stays lit by the sky all the way down, never dipping at the edge of air (*designer's
  call*, from the builder check). `ambient_light_source` is SKY everywhere; a contribution of 0 gives
  today's colour ambient.
- A world's sheet may ask for the nebula in its night sky; that is a later world design, not this
  one. `AirMood.mood()` takes it as an optional argument, unused here.
- `AirMood.apply()` writes the shader's parameters where it wrote the material's properties.
  `setup()` takes the sky as a `ShaderMaterial`.

### 5.4 What does not change

The star (`StarSystem`, `StarHalo`), planets, belts, dust, the floating origin (the sky is not a
node), the cabin's environment, the bridge computer's map, every world's look in thick air, and
bloom, tone and fog everywhere.

## 6. Verification

- **Unit tests** (`test_air_mood.gd`): no air gives `nebula_show` 1 and `sky_light` 1; thick air
  at noon and at night on a default world gives 0 and 0; both fall smoothly with the air and never
  jump; `apply()` writes the shader parameters and reads them back; the sky turn writes
  `universe_turn` as `AirMood.sky_basis(up)` itself (built: the engine reads the sky with the inverse of its turn, so the shader turns EYEDIR back by it). Existing tests that pin "no air is today's
  space" change to pin the new space values, with the guide.
- **Style rules** (`test_visual_style_rules.gd`): `space_sky.gdshader` in `WORLD_SHADERS`; the tool
  in `PAINTING_FILES`; the picture's colours only from `SpacePalette`.
- **Renders shown to the owner** (guide §6), at 1280 × 720:
  - the chase view in open space, four directions, the blue heart in one;
  - the canopy feed from the pilot's seat and from standing;
  - a big rock's night side with the floods off, then on (the lights still uncover it);
  - the starter's dark flank, sky light on and off;
  - coming down into WADIS's air: from orbit, at the edge of air, halfway, on the ground by day
    and by night (no jump, no nebula on the ground); the same into Kindl's air, where its filmic
    tone begins;
  - WADIS's and Kindl's night sides from orbit, sky light on and off (the planets' faint tint);
  - a turn on the spot in space: the nebula stays put (two frames, compared).
- **Frame time** in the views above against §2.6, before and after, with the sky's cost stated.
- **Compile on a real renderer** (headless never compiles shaders; guide §6): no `SHADER ERROR`.
- **Checkpoint:** the owner approves the renders, and the final `nebula_energy` and ambient, before
  the guide records them as rules.

## 7. Documents

- Style guide: §3.8's "Outside is dark" bullet says space now has a dim painted nebula whose light
  faintly tints shade, and the lights still uncover things; a new **§3.10 The sky beyond** (the
  one fixed sky, the owner's choice and brightness, the picture and its tool, the shader and what
  it may do, how it leaves in air); §8.2's "No air, no change" bullet says what changed; §5 and
  `WORLD_SHADERS` name `space_sky.gdshader`.
- `docs/superpowers/specs/2026-11-03-desert-world-design.md` is history and is not edited.
- No ship or NPC skill changes; `building-a-ship`'s render checklist gains "the sky's light on the
  dark flank" only if the renders show it matters.

## 8. Risks

- **`snow-moon` also changes `AirMood`** (Kindl's lit air, a `sky_light` key, filmic tone in Kindl's
  air, far wash) and `flight_test.gd`. This is built after it merges (§2), so §5.3 extends its
  `sky_light` rather than adding a second one. Near Kindl's edge of air the fading nebula and
  Kindl's filmic tone meet: the renders cover that crossing.
- **The picture's memory:** 4096 × 2048 BC6H is about 8 MB with mipmaps; 8192 × 4096 about 32 MB.
- **Seams:** an equirectangular picture pinches at its poles. The paint tool samples by direction,
  so the picture itself has none; the builder checks the poles in a render.

## 9. Left to the builder

The paint tool's internals; the picture's final size; the starting ambient energy before the
owner's checkpoint; where the shader's parameters are named; and the exact sun drawing, as long as
space's sun reads as today's.
