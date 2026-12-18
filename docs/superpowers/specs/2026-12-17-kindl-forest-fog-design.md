# Kindl forest fog (weather, part 1) - design

Status: design approved by the owner 2026-12-17, built on branch `kindl-fog` and merged into main. **The owner approved the
tuned values, the night colour `SpacePalette.FOREST_FOG_NIGHT` (a departure from "never a hand-picked colour": the night sky
is near black, so no sky colour can glow) and the pad's and village's thicker mist on 2026-12-18** from the renders
(`docs/concepts/kindl-fog/renders_v4`). Kerzental's forest belt falls inside the 60 m ring, so the pad reads forest 0.57 and
the square 0.29, not 0; "keep today's thinner mist" in *The design* item 3 holds only where the whole ring is clear. The
renders predate the day/night merge and have not been re-seen on top of it. Small change, short design.

## Intent

The owner wants the game's simulated weather improved, Kindl first, reusable on any world. Part 1 is
**fog hanging heavy in Kindl's forests**, to the look and feel of the Krampus concept image
(`docs/concepts/krampus/Snowy Forest Showdown with Krampus.png`): a blue-grey wall of fog, trunks gone
by about 40 m, silhouettes in the thick of it, a few near trees, rocks and bushes sharp in front,
the mist lit from behind. It is **permanent** for now (the owner, 2026-12-17: "so we get the look
right cheaply"). A weather state that rolls in and out (clear to heavy, driven by a small system) is
part 2, a later design, and this part is built so it can drive the same numbers.

## Goals

- Standing in or looking through a Kindl forest reads like the concept image at eye height (1.6 m).
- No frame cost the 80 fps floor cannot bear: the forest range route already reads 78-84 fps on the
  GTX 960, so step A costs nothing on the GPU and step B is measured before it is kept.
- The fog's numbers are named constants beside `AirMood`'s, ready for part 2 to scale.

## Non-goals and anti-goals

- No weather state, clock or system yet (part 2).
- No other world's look changes: every world but Kindl keeps today's fog to the bit.
- No volumetric fog (dropped at Checkpoint C: murky, and 78 fps against 135 on a bare street).
- No new exterior shader, no new palette class, no change to falling snow.
- Not a veil so thick it hides the village, the pads or the wildlife the game needs you to see.

## Constraints

- `docs/design/visual-style.md` and `docs/design/worlds/kindl.md` are binding; the fog's colour comes
  from the sky's low colour via `AirMood.mood()`, never a hand-picked colour.
- Kindl is a sphere: world Y is not up, so Godot's height fog cannot be used.
- `AirMood` writes one fog for the whole view from the eye (`mood()` is static, with its tests in
  `test_air_mood.gd`); the forest test is `WorldTerrain.in_forest` (snow worlds only).
- Exterior nodes join `Universe.EXTERIOR_SPACE` or listen to `Universe.shifted` (step B).
- Verify by rendering the real scene at 1.6 m and showing the owner (`kindl_render.gd` is the probe to
  extend); green tests prove structure, not looks. The look is the owner's to approve.

## Approaches considered

- **A. Fog that follows the forest around the eye.** A smoothed "forest-ness" (0 to 1) from the forest
  test at the eye and a ring of points, sampled every 0.5 s, raises the existing exponential fog's
  density and aerial perspective and pulls its colour toward the concept's blue-grey. No GPU cost.
  Trades off: the fog is uniform across the view, so no billows and no thicker band at the ground, and
  the forest seen from a clearing is no foggier than the clearing.
- **B. A, plus drifting ground mist.** Large soft translucent mist sheets pooled near the ground within
  about 60 m, built like `FallingSnow` (one emitter, no shader). Gives the layered, billowy look;
  costs fill rate, so it is measured on the GTX 960 before it is kept.
- **C. Godot's volumetric fog.** Truly local with light shafts; ruled out above.

**Chosen (the owner, 2026-12-17): A first, then B only if the renders show A reads as a flat veil.**

## The design

1. **Forest-ness.** A small node or `AirMood` helper reads the terrain of the well the focus is in
   (as `KindlHerds` does: `in_forest(dir, slope_at(dir))` at the eye's direction and a ring of points,
   `FOREST_RING` metres out), every 0.5 s, and eases toward the result so walking out of a forest
   thins the fog over seconds, not in a snap. It is 0 on every world but a snow one.
2. **Fog numbers.** `AirMood.mood()` takes the forest-ness (default 0, so every existing call and
   test is unchanged) and, in Kindl's air only (`lit`), scales `fog_density` by up to
   `KINDL_FOREST_FOG`, raises `fog_aerial`, and moves `fog_colour` toward a blue-grey drawn from the
   sky (moonlit at night, pale slate by day). It joins `differs()` so the sky is not re-applied for
   nothing.
3. **Where it does not apply.** Cleared pads and the village (`clear` stamps) are not forest by
   `in_forest`, so they keep today's thinner mist.
4. **Step B (only if asked for by the renders).** A `ForestMist` emitter beside `FallingSnow`, in
   `Universe.EXTERIOR_SPACE`, local coordinates, a pool near the eye that fades with the forest-ness,
   never in the cabin, none under a roof; its one colour is the fog's.

## Tests and proof

- Unit: `mood()` with forest-ness 0 is today's mood exactly on every world; Kindl's at 1 is denser,
  bluer-grey and still finite; the easing is smooth and monotone; `differs()` sees a change.
- A render probe: Kindl forest at 1.6 m by day and by night beside the concept image; a clearing and
  the village for contrast; an fps reading on the forest range route (80 fps floor).
- On finishing: update `docs/design/worlds/kindl.md` (a *Weather* section: the fog) and note the
  new constants there.

## Left to the builder

The ring's size and sample count, the easing time, and the exact constants, tuned from renders against
the concept image. Marked here as the designer's calls, to be shown to the owner: the fog colour
follows the sky's low colour (blue-grey at night, pale slate by day); pads and the village keep
today's mist; falling snow is untouched.
