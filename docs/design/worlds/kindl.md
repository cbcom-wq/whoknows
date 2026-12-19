# Kindl — world style sheet

**Status:** Kindl's sheet under the style guide's §8 (owner's call, 2026-12-10: each world has its
own style). Kindl was built on branch `snow-moon` and merged on 2026-12-11
(`docs/superpowers/specs/2026-11-29-snow-moon-design.md`, plan
`docs/superpowers/plans/2026-11-30-kindl.md`). The snow-moon spec's pointers to the guide's `§3.9`
(*The snow*, *Kindl's light*) mean this sheet; to *Far worlds through air* and distant ground's
smooth light, the guide's §8.2.
**Section signs** (§) here are the style guide's (`docs/design/visual-style.md`), unless they name
another document. The guide's §0 binds here as everywhere.

## The look in one breath

WADIS's Christmas snow moon: a **cozy Christmas snowscape**, storybook more than polar wasteland.
Warm low sun on soft snow, blue shade, snow falling gently, evergreens dusted with snow. The land
is faceted and flat-coloured near you and smooth-lit afar, lit by the **middle look**, which is Kindl's alone.

- **Palettes:** `SpacePalette.WORLDS` entry `snow` (index 9), for everything on Kindl. Every
  colour is the owner's to approve from renders.
- **Kerzental's palette:** `KerzentalPalette` (`src/world/kerzental_palette.gd`) is the town's palette: tile, timber, plaster, shutters, gold, copper, window and lamp glow, bulbs.
- **Light and environment:** the middle look (below) wherever you are in Kindl's air; above it,
  and on every other world and in space, the outside keeps today's look. The cabin keeps its own.
- **Shaders:** none of its own yet (Kerzental's windows are emissive materials). `ground_ease.gdshader` as every world (§8.2). A window glow
  shader, if a town ever asks for it, is added here and to `WORLD_SHADERS`.
- **Approvals:** the feel, 2026-11-30 (snow-moon spec §1); the middle look, 2026-12-01; the ground,
  colours, night light and middle look as built, Checkpoint B, 2026-12-05; air look D, smooth far
  ground and the forest bands, Checkpoint C, 2026-12-06; no blowing snow, 2026-12-10; Kerzental
  (`docs/superpowers/specs/2026-12-11-kindl-village-design.md`): the site, pad, stream crossing and the
  darker spruce with a forest belt round the village and its track, Checkpoint A, 2026-12-11; the village's
  look, lights and palette `KerzentalPalette`, Checkpoint B, 2026-12-11; under attack and the rooms,
  Checkpoint C, 2026-12-11, with the Gasthof and the Badehaus (spec §6.5a) asked for there; the
  whole walk from the pad into night, both states, with its frame rates, Checkpoint D, 2026-12-12; the day and night cycle
  (*Kindl's day*, below), Checkpoint E, 2026-12-13, **waiting for the owner**; the
  Krampus's look (concept B, built bulky, seen in the forest) and motion, 2026-12-17
  (`docs/superpowers/specs/2026-12-17-krampus-design.md`).

## The middle look

Chosen by the owner on 2026-12-01 after a look test (snow-moon spec §7.6): one village street,
four looks, timed at 1280 × 720 on the GTX 960.

- **Light from the sky:** ambient from the sky, blended in with the air as the sky is, so shade
  takes the sky's colour (blue shade on snow) instead of one flat ambient.
- **Filmic tone:** ACES, with an exposure per light, so bright snow and lamps roll off.
- **HDR bloom:** additive glow above an HDR threshold of 1.0, so only true lights bloom.
- **Where it switches:** where Kindl's air begins, with the exposure set so mid-tones match on
  both sides.

## The snow

Kindl, WADIS's snow moon (`docs/superpowers/specs/2026-11-29-snow-moon-design.md`, as built). The
owner approved the ground, the colours, the night light and the middle look at Checkpoint B
(2026-12-05: "Approve, go on") and the rest at Checkpoint C (2026-12-06, below). Its numbers are
the builder's, tuned from renders; what the owner decided is a rule.

- **A sixth archetype, `WorldRecipe.Archetype.SNOW`, and a tenth palette, `snow`**
  (`SpacePalette.SNOW_PALETTE` 9), given only by a design's tweak (`data/systems/kesdra.json`
  pins Kindl as WADIS's second moon, `p3.m1`); the terrain draw never picks either, so no other
  seed's world changed. Like the desert, **the ground is one ground:** ranges, valleys, streams,
  lakes and drifts live only in `WorldTerrain.height_at` and `ground_at`, so the far mesh, the
  chunks and the cover agree.
- **The land (the owner's pick at Checkpoint B: "broad and rolling... Bavarian and Swiss Alps").**
  Radius 7 km. Long winding ranges of peaks about 600 m high with flatter, rolling valley floors
  between them (about a fifth of the moon), two solitary volcanoes (cones about 640 m high, dark
  `basalt`, a crater each), 14 lakes and meandering streams, about 14 m wide, that start at a range's
  foot, and soft drifts on the low ground (60 m apart, up to 9 m). **Water is frozen** (the owner,
  2026-12-05): a lake or stream is flat `ice`, opaque, no transparency and no specular, drawn
  as the sea is, and you walk on it. At least 12 flat valley sites for towns, walled by higher ground, by
  water where they can (the towns design stamps them); the landing ground is one of them, in the
  afternoon light, by a frozen stream.
- **The colours** (`SpacePalette.WORLDS`, raw as linear, so the hex looks dimmer than it renders):
  `ground_low` c8c3bb, creamy snow held well under white so the warm sun reads as snow and not
  glare; `dust` 8c97b4, the drifts' cool lee faces; `ground_high` b6b5b8, wind-packed;
  `rock` 4a4a4e only on faces over 60° (35° and 50° turned the mountains brown); `basalt` 1e1e23;
  `ice` 6f9a9e; `forest` 030705 (below); `fir` 050b07 (black-green, darkened from 1f3a2a at Checkpoint A, 2026-12-11) and `fir_snow` c8c0b2; `flake` f0ece4,
  `grass` 9fc0c8 (the ice shards' tint); `sky_low` d6cdc4, `sky_high` 7a93bc.
  `SpacePalette.SNOW_SUN` fff2e2 is the sun's colour there.
- **The sun stays golden.** On snow `AirMood` holds the sun's colour at what it is 30° up
  (`WARM_CAP` 0.5) however high it climbs and turns the star's light 85% toward `SNOW_SUN`
  (`SNOW_SUN_SHARE`), so snow reads cream in the sun, not tan under an amber star. Out in space the share
  fades with the distance to a snow moon (full within 3 radii, gone by 8), so Kindl from orbit is cream too and
  every other body keeps the star's own light. Only the colour is held: the day, the dusk, the sky and the haze
  follow the true sun.
- **WADIS-shine.** On the night side the planet in the moon's sky lights the ground
  (`PlanetShine`, a second directional light in `Universe.EXTERIOR_SPACE`, `SKY_MODE_LIGHT_ONLY` so no
  second sun disc shows, no shadows: one shadowed sun is the budget). It points from the planet's
  centre, as strong as the planet's lit face, its height and how far the sun is down allow
  (`SNOW_SHINE` 0.8), and fades out by the edge of the surface's reach so it never lights a far mesh
  (its mask leaves out `BodyProxy.FAR_VISUAL_LAYER`) or the interior. Its colour is WADIS's ground,
  desaturated to 20% and turned 90% toward the moon's cool `dust`, so WADIS reads as dim moonlight on
  snow and not a red lamp (the first build, a rust-brown night, was not what the owner had liked).
  `planet_shine.gd` is held to the palette (§5).
- **Ground cover** (`GroundCover`, `CoverField`; boulders as on every world): 70% of the stones are capped
  with snow (`CAP_SHARE`), a cap mesh in the snow colour drawn with the stone's own transform (a capped
  stone turns only about the up, `SNOW_TILT` 10°, so the cap lies on its top); ice shards stand in clumps where
  the desert has grass (`RockMesh`'s shard, 0.3-1.2 m, tinted `grass`); stones gather at a range's foot;
  none on ice.
- **Firs and forests.** A fir is a **spruce**, tall and dark and closing over you (the owner, 2026-12-11:
  "taller, more foreboding"): 15-30 m (`FIR_HEIGHT`; about 41% under 22.5 m), a bare trunk to 0.37 of its height,
  seven narrow drooping tiers, each turned against the last, a thin spike at the crown, `fir_snow` only on each
  tier's top quarter (`FIR_SNOW_FROM` 0.74), in `fir` 050b07; a tree about every 6.5 m inside a forest, so
  the canopy overlaps. 215 triangles a tree. The collider is **the trunk only** (a 5-sided prism, about 0.36 m
  across on a 20 m tree): you walk under the branches. Concept v2's `firGeometry` is the look; Kerzental's market
  trees keep the older, friendlier fir (`KerzentalPalette.XFIR`). Forests have a noise of their own, about a third
  of the moon, thicker on the ranges' lower slopes than on the valley floors, up to a ragged treeline
  350 m over the valley floors, on slopes under 35°, never on rock, ice, a stream's banks, a lake's shore,
  a town site or a stamp. Open snowfields stay between them. **Three distances:** full spruce to 220 m
  (each tier a cone; near you the trunk's collider; shadows to 80 m), cones to 500 m, far cones (one tall narrow
  cone each, every 16 m) to 1.25 km, and beyond that the ground itself takes the `forest`
  colour (these reaches were measured again for the 15-30 m spruce, 2026-12-11: **none shrank**; the far spacing went from
  13 m to 16 m, and the range route reads 78-84 fps, 87.9 with the old trees: it straddles the 80 fps floor on the
  GTX 960, a thin margin the owner knows). The 80 fps floor set those reaches. **Pads are kept clear:** a `clear`
  stamp (no height change, no firs or cover) rings Kindl's landing (100 m) and the village's pad (66 m), so a 30 m tree
  never crowds a landed ship.
  **Kerzental's belt:** a FOREST stamp kind (changes no height; the forest noise test passes inside its ellipse, every other
  rule holds) plants a 450 m disc round the village and a 120 m wide band along the whole forest track (`kerzental_belt`,
  `kerzental_belt_<n>`), so the track runs into dense dark forest (the owner's "Sure", Checkpoint A, 2026-12-11, after the first render showed
  sparse patches on open snow and sage-green spruce in the dusk light; ice on the track stays bare). Spruce `fir` 050b07, `forest` 030705.
- **Forests from afar are dark bands** (the owner at Checkpoint C, 2026-12-06: "keep as is"). Far chunks and the far
  mesh blend forest into the ground per vertex, so the edge is soft, in `forest` 030705 (near the
  firs' green-black), on the ranges' lower slopes where conifers stand below the snow in the Alps
  (80% forest 50-100 m up a range, half at 200-250 m, a tenth on the valley floors, none over the
  treeline). One switch at about 2 km (`WorldTerrain.FOREST_AFAR_QUAD` (45, 85) m quads: a half-mix between
  two depths drew a third look), where the firs' forest ground and the far blend agree; ice, rock and
  stamps are never tinted. The first build, a sage camouflage over the whole moon from orbit, was dull.
- **Weather.** No blowing snow: it was built (`BlowingSand`'s streaks in a snow `streak`, Task 14) and
  removed at the owner's word on 2026-12-10, "just lines moving by does not look good and there's too
  much between that and the falling snow from the sky". `BlowingSand` blows on dunes only, and the
  snow palette has no `streak`.
  **Falling snow** (`FallingSnow`) is 400 flakes (`FALL_AMOUNT`: the plan said 160, and 160 looked empty), 4-6.5 cm,
  falling 0.6-1.2 m/s in a box (30 x 20 x 30 m) stood to the local up round the eye, in the `flake` colour, billboard
  quads and no shader, from air 0.3, thinning out between 30 and 60 m over the ground, faded
  within 7 m of the eye, none under a roof. It is in `Universe.EXTERIOR_SPACE` with local coordinates, never
  `HOLDS_SHIFT`, and never shows in the cabin. **The owner will tune the flakes' density and colour in a
  separate session**; they are hard to see against the snow in stills.
- **Forest fog** (built 2026-12-17, `docs/superpowers/specs/2026-12-17-kindl-forest-fog-design.md`; **the values, the
  night colour and the thicker mist at the pad and village were approved by the owner on 2026-12-18 ("Approve") from
  the renders**, `renders_v4` in `docs/concepts/kindl-fog/`; not yet re-seen on top of the day/night merge): fog hangs heavy in Kindl's forests, after the Krampus concept
  (`docs/concepts/krampus/`): a blue-grey wall, trunks gone by about 50 m, the nearest trees sharp. `ForestFog` takes the share of the
  eye's own point and a ring of 6 points 60 m round it that stand in forest (`WorldTerrain.in_forest`), every 0.5 s
  (`AirMood.FOREST_EVERY`); `AirMood` eases toward it over `ForestFog.EASE_SECONDS` 4 s (a `snap()`, a load or a
  teleport, takes it at once). In Kindl's air only, at the full forest: the haze is `1 + KINDL_FOREST_FOG` 20 times as thick
  (about 3e-2 a metre against the mist's 1.4e-3, capped at `KINDL_FOREST_DENSITY_CAP` 0.08), the aerial perspective comes up to
  `KINDL_FOREST_AERIAL` 1.0 by day, and the fog's colour moves `KINDL_FOREST_TINT` 0.8 of the way to the sky's high
  colour, and at night `KINDL_FOREST_NIGHT` 1.0 of the way to `SpacePalette.FOREST_FOG_NIGHT` (5a6d94, a moonlit blue-grey:
  the night sky is near black, so no colour taken from it could glow, and aerial perspective, which takes the fog's colour
  from the sky, gives way to the fog's own by night). It is gone by `KINDL_FOREST_TOP` 150 m over the ground, so a flight
  over a forest is not pea soup. **Cost: none.** `forest_seated` 92 fps with it, 91 without; `forest_200m_seated` 104 both
  (render GPU 3.8 ms both, the GTX 960, 1280 x 720). **Known limits:** the fog is uniform across the view (no billows, no
  thicker band at the ground), and a forest seen from a clearing is no foggier than the clearing; Kerzental's forest belt
  rings the village, so the pad reads forest 0.57 and the square 0.29 (a soft mist, nothing hidden); the night is darker
  overall than the concept's moonlit snow, which is Kindl's night light and not the fog. **Next:** ground-mist sheets (approach B) if the
  owner wants billows, and part 2, a weather state that moves these numbers (clear to heavy).
- **Checkpoint C (2026-12-06), what the owner decided:** Kindl's air, look D (*Kindl's light*, below); distant
  ground smooth-lit on every world design from now on (the guide's §8.2); forests from
  afar as dark bands (above). The stripes seen over a range under a low sun were the far slopes' flat
  facets, not shadows; smooth lighting fixed them. The dotted column sometimes seen through WADIS's
  disc from Kindl is the system's asteroid belt edge-on, not a bug.

## Kindl's light

The *middle* look (above; the snow moon spec §7.6), written by `AirMood` into the outside's
`WorldEnvironment` wherever `AirMood.mood()` is lit and the air is Kindl's; **every other world keeps
today's look to the bit** (space has its own sky since 2026-12-14, `docs/design/visual-style.md` §3.10), and the interior's camera keeps its own environment.

- **The middle look:** ambient from the sky (`LIT_SKY` 1.0, held in Kindl's air all the way down, so shade
  takes the sky's colour: blue on snow, warm where the sky is warm; from 2026-12-14 the sky's light in space is
  the nebula's, and `sky_light` stays `LIT_SKY` from space through Kindl's air, so the shade never dips at the edge of
  the air; Kindl's own air hides the nebula, `nebula_in_air` 0, `docs/design/visual-style.md` §3.10); ACES tone (`FILMIC_EXPOSURE` 0.75, white 6, so bright snow and
  lamps roll off and do not clip); HDR bloom, added over a threshold of 1.0 at levels 1-5 (`FILMIC_GLOW` 0.35),
  so only true lights bloom. Tone mapping cannot blend, so it flips where Kindl's air begins (air 0.001, about 1 km
  up), with the exposure chosen so mid-tones match across the switch (the pad's render is pixel-identical).
- **Look D: the air reads as air** (the owner, 2026-12-06, after playing Kindl airless: "not a huge
  difference but an improvement; we can think about other options later"). Kindl is small, so its air is
  thin to the eye and its horizon dips about 34° at the top of the air; these bring back what the size takes away:
  - **Haze to Kindl's scale:** `KINDL_HAZE` 10, ten times a big world's fog density per metre, so far
    hills fade.
  - **A low mist:** `KINDL_MIST` 2.5, a further 2.5 times as thick near the ground, thinning smoothly to nothing
    by `KINDL_MIST_TOP` 120 m, so valleys and lakes sit in a soft band.
    It thickens to `KINDL_MIST_NIGHT` 4.0 by the sun 12° down (the true sun, not the twilight sky's), so night
    comes in thick as you walk east (approved at Checkpoint A, 2026-12-11).
  - **A twilight sky:** the air overhead stays sunlit after the sun has left your horizon. The sky's
    day starts `TWILIGHT_DIP` 0.29 earlier (in sun elevation, sine) and ends `TWILIGHT_LATE` 0.15 later, and its dusk warmth
    is centred half a dip below the horizon, `TWILIGHT_DUSK_BAND` 0.55 wide. Only the sky's colours, ambient and
    sky light use it: the sun's own halo and its scatter in the haze keep the true day.
  - **Soft shade:** `KINDL_SOFT_SHADE` 1.8, the sky lights the shade 1.8 times as strongly, so shadows on snow stay
    blue and open, not black.
- **Volumetric fog was tried and dropped:** murky, and dearer. The haze is the plain exponential fog.
- **Kerzental's lights** (the village spec §6.3, as built): windows and lamp glass glow by **emissive
  `StandardMaterial3D`** (`KerzentalPalette.WINDOW_GLOW`, `LAMP_GLOW`), bulbs are instanced emissive spheres at energy 1.5
  (`ChristmasLooks.BULB_ENERGY`, so colour holds under ACES), and **no new shader** was needed. The town has **about 12 real omni
  lights outside** (no shadows) and each room up to 4 more, awake only for the nearest room within 20 m, so at most
  16 real lights ever shine. **The mist thickens toward night** (`KINDL_MIST_NIGHT`, above): the village stands
  on the dusk line (the sun 8.24° up there) and the track runs into night. The town's colours are `KerzentalPalette`
  (the owner approved them at Checkpoint B).
- **What other towns take later:** a window shader (a fake room behind the glass) would be a new exterior shader
  (§8.1) and needs the owner first, named here and in `WORLD_SHADERS`; the lessons from the look test are under *Tried and rejected*.

## The Krampus

Kindl's native creatures (`docs/superpowers/specs/2026-12-17-krampus-design.md`), kept by the owner on
2026-12-17 from concept B, "Folk tale", then built bulkier and shown in the forest.

- **Shape:** tall (about 2.9 m with horns), bulky, hunched, arms to the knee, reverse-knee legs and
  cloven hooves, a goat's long head with ram horns, a belt of four brass bells, a ragged fur loincloth.
  Thousands of small fur tufts on one mesh, rigid: no fur simulation.
- **Colour:** `KrampusPalette` (`src/npc/krampus_palette.gd`): near-black fur whose tips take a cold
  grey-blue sheen so they read in the mist, bone horns darkening to the base, brass bells, **amber
  eyes** as their own emissive surface driven above the bloom threshold (`EYE_ENERGY` 2.6) so they
  glow out of Kindl's mist. The look is lit by the middle look as everything is; it has no shader of
  its own.
- **Cost rules:** one mesh and two surfaces each, shadows within 25 m, far motion at 15 Hz.
  `KrampusLook` (`src/npc/krampus_look.gd`); the model is built by `tools/blender/krampus_base.py`.

## Kindl's day

Kindl's light is no longer fixed (`docs/superpowers/specs/2026-12-13-day-night-design.md`, plan
`docs/superpowers/plans/2026-12-13-day-night.md`). Nothing on or under the ground moves: **only the light turns.**

- **A day is 1200 s** (`day_seconds` 1200 on Kindl in `data/systems/kesdra.json`, `WorldClock`). **Clock zero is the
  old fixed light** (the landing in the afternoon, Kerzental on the dusk line), so a new game and every old save begin
  as the game always looked. The clock is saved as the optional part `clock`.
- **The apparent sun** (`SunClock`): inside Kindl's well the sun, its light, its disc and its halo are the true star's
  direction turned about Kindl's axis (perpendicular to the ways to WADIS and to the star) by the clock's angle.
  WADIS stays fixed in Kindl's sky (the moon is tidally locked) and its phase cycles with the day; WADIS-shine follows
  the apparent sun.
- **One sun that merges** (the owner, 2026-12-17, after the crossfade showed two suns on the climb and the planets
  round a sun that was not there): there is only ever one sun, one light and one disc. Leaving Kindl, the clock's
  turn unwinds with your height over the sphere, a smoothstep from the air's top (1066 m) to `SunClock.MERGE_TO`
  60 km, so the sun swings round onto the true star; the worst case is about 0.55°/s at cruise. Climbing at night
  you see it rise over Kindl's limb. While the merge is under `FAR_FROM` 0.9 only Kindl and WADIS are drawn of the
  system's bodies (the other planets, moons and the belts are hidden); they fade back in by its end, beside the sun.
  Past 60 km the sky is the true one. The HUD marks nothing in space on any world (inside its well) nor near Kindl
  until the far bodies are back; the world's own places stay marked. The merge reach stays clear of every other world's well (a test).
- **Kerzental's sun never climbs past about 30°** (it sits far from the sun's path round Kindl); the landing's
  reaches 60°. That is the geometry, not a setting.
- **Sleeping** (`Bed`, `Sleeper`, `SleepEvents`): a bed (a ship's bunk, one of the Gasthof's guest-room beds) passes
  8 game hours, a third of the day, 400 s of Kindl's clock, and heals in proportion. The view fades to black over
  1.5 s, stays black 3 s while the clock is moved once, and clears over 1 s. It is refused with a hostile (a species
  with `hostile_to_player`) within 40 m, while Kerzental is under attack, and while downed. A provider registered with
  `SleepEvents` (the Krampus's, later) may wake you early at a time of its own, with the share of healing the sleep
  had reached. A world with no clock heals but moves no time.
- **Measured** (`day_cycle.gd`, game closed, GTX 960 at 1280x720): Kerzental on foot 142, 145, 146 fps at morning,
  noon and dusk, 119 fps at night; seated at the landing 116, 1 km up 137, at Kerzental's pad at night 123.
- **Checkpoint E, the cycle's look (2026-12-13): waiting for the owner.** Renders: the landing and Kerzental at
  morning, noon, dusk and night at eye height, and the climb from the landing at dusk and at night
  (`test/probes/day_cycle.gd`, `test/probes/day_night_handoff.gd`: the climb to 70 km at night).

## Wildlife: the deer and the edelweiss

Built 2026-12-14 (`docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md`, branch
`claude/kindl-wildlife-5f22a2`). **The look is the owner's choice of 2026-12-13 ("B, smooth lifelike")
from the concept stills; the owner approved the deer colours in `DeerPalette` as rendered
(2026-12-14, relayed to this branch by the session that started it; the renders are the stag, doe, herd
and alert shots of the kindl-wildlife probe)** (`docs/design/visual-style.md` §8: a world's colours are
the owner's to approve). A change to them needs the owner again.

- **Deer** (stag 2.1 m, doe 1.7 m; `deer_stag`, `deer_doe`): two smooth, lifelike models from CC0 base
  meshes (CDmir's stag and doe, OpenGameArt), rigged and given a walk, a gallop, a graze, a lift of the
  head and a fall in `tools/blender/deer_rig.py`. One mesh and one material each, coloured from
  `DeerPalette` (`src/npc/deer_palette.gd`: coat, a paler belly and rump, dark legs and muzzle, antler
  bone). Like the Wadees (WADIS's sheet), not the chunky space style: this is a living animal
  seen close in a snowfield, and the snow's flat faceted ground is the contrast.
- **Where:** in the forests of Kindl (`WorldTerrain.in_forest`, and again round the herd's middle), herds of
  2 to 6 (a stag with does, or a lone stag), one chance in two per forested cell of `KindlHerds.CELL` 450 m,
  anywhere on the moon up to 84 deg of latitude. Shy: they lift their heads at 40 m (65 m if you move) and
  bolt at 12 m (28 m if you run), or at a shot, taking mates with them (`alert`, `bolt`, `forage`).
- **Edelweiss** (item `edelweiss`, look `edelweiss` in `ItemLooks`): small white woolly stars in
  patches of 3 to 7 on the high ground, near the summits (`EdelweissPlan`: above 0.72 of the relief,
  on slopes under 0.75), laid as frozen items by `EdelweissField` within 220 m of you and freed past
  360 m. A picked flower grows back 600 s of game time after. Items only: no new shader, no new colour
  (the flower's colours are the item look's, already in the palette classes).
- **Frame cost:** the deer cost 1.3 to 1.6 ms of CPU a frame for a herd of five in view and 4.8 to 5.2 ms of
  GPU, 111 to 139 fps at 1280 x 720 on the GTX 960 (the floor is 80). The field's reviews are
  every 0.5 s and free.

## Tried and rejected

- **The full look** (middle plus textures, SSAO, volumetric fog, soft sun shadows, MSAA 2x). The
  owner liked it ("I do like full but am happy with middle if that is the performance balance"),
  but it ran at 78 fps on a bare street against middle's 135 and the floor of 80 (§2.6). If a later
  frame-budget pass frees the time, textures come first (1.6 ms), only on the owner's word.
- **Lean** (middle plus textures, very low SSAO, volumetric fog): 98 fps on the bare street; not
  chosen.
- **Checkpoint C, 2026-12-06: what the air spike tried** (A, today's air, against D):
  - **Look D chosen** (haze at Kindl's scale, a low mist, a twilight sky, soft shade; *Kindl's light*):
    "not a huge difference but an improvement; we can think about other options later".
  - **E, volumetric fog, dropped:** murky.
  - **Flat-shaded far ground dropped, on every world:** the stripes were the far slopes' long thin facets flipping
    lit and unlit under a low sun (not shadow settings); the owner: "we don't want faceted, prefer smooth; that
    should be kept for all designs going forward". Distant ground is smooth-lit (the guide's §8.2); near ground keeps its facets.
  - **A forest that read as sage camouflage from orbit, dropped:** forests are dark bands on the ranges' lower
    slopes (*The snow*); the owner: "keep as is".
  - **Left for a later session:** the falling snow's density and flake colour (400 flakes today).
- **The look test's lessons** (for the towns): a light-pool decal needs `normal_fade` or it glows on posts and walls; saturated bulbs wash to white under filmic tone, so keep their energy near 1.5; metal reflects the sky, so keep iron rough and barely metallic; keep ground roughness near 0.95 against glare; planar-UV textures cost about a third less than triplanar.
