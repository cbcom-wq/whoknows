# WADIS — world style sheet

**Status:** WADIS's sheet under the style guide's §8 (owner's call, 2026-12-10: each world has its
own style). The rules below were the guide's §3.9 and the Wadee bullets of its §3.6 until
2026-12-10, moved here as they stood; their approvals keep their dates.
**Section signs** (§) here are the style guide's (`docs/design/visual-style.md`), unless they name
another document. The guide's §0 binds here as everywhere.

## The look in one breath

WADIS keeps the space style's chunky, warm, dim look on its land: a warm orange desert world of
dunes, mesas, canyons and a flat sea, with a walled oasis town, Wadoo. Its people, the Wadees, are
its one departure: smooth and lifelike, in their own palette.

- **Palettes:** `SpacePalette.WORLDS` entry `desert` (the land, sea and sky), `OasisPalette` (the
  oasis's outside: palms, water, grass, brick, paths), `WadeePalette` (the people and their rooms).
- **Light and environment:** what every world shares (§8.2), unchanged.
- **Shaders:** `ground_ease.gdshader` only, shared by every world (§8.2). None of its own.
- **Tried and rejected:** see each part below.
- **Approvals:** phase 1 (air) 2026-11-07; the desert's land 2026-11-07 and 2026-11-08; the
  Wadees' look in the Wadoo design (2026-11-16); the rest as dated below; this sheet 2026-12-10.

## The Wadees

- **The Wadees are people, in their own palette** (`WadeePalette`;
  `docs/superpowers/specs/2026-11-16-wadoo-design.md` §11). They are the one exception to "no NPC palette of
  its own", because a person needs skin, hair and eyes no space palette has; the owner approved the look
  ("the Wadees style"). Each Wadee is one skinned mesh made in Blender from CC0 base meshes
  (`tools/blender/`). Its UVs point at a 16-texel strip that the game fills for each person from their seed
  and role:
  - warm brown skin and near-black hair;
  - cloth in cream, rust and teal and their kin;
  - leather, bronze, turquoise (the water stone) and glowing sunglass;
  - the queen in cream, deep teal and saffron with a royal cape.

  Flat colour, no texture detail, as everything else.
- **The Wadees' rooms are furnished in the same palette** (`WadeePalette.ROOM`, `WadooRooms`). Each room
  is a Blender model (`tools/blender/wadoo_rooms.py`) set inside a brick shell. Every surface is painted
  by its material's name, so no colour lives in the model. The materials:
  - pale stone and dark wood;
  - the people's cloths for bedrolls, cushions and hangings;
  - clay for pots and jars;
  - pale sea-green glass in the Glassworks.

  The rooms follow §2.3's warm, dim light. They are lit by a few sunglass lamps (`WadeePalette.LAMP`,
  energy 0.8, no shadows). In the Glassworks the kiln's ember mouth glows (`ember`) and casts one hotter,
  redder light (`WadeePalette.KILN`, energy 1.3). Light through the doorway does the rest: a home's
  doorway is open, its curtain tied back. Only the queen's hall has a door that shuts.

## The desert

Phase 2 of the desert world, "the desert style" (desert world spec §7, as built). The owner
approved the land at Checkpoint A (2026-11-07): warm orange sand, dunes 600 m apart and 40 m
high with a crisper crest, fewer and broader towers, more mesas and a cheaper ground. On
2026-11-08 the owner said the retuned land "looks good". Those are rules; the other numbers are
the builder's, tuned from renders.

- **A quarter of planets with air are deserts.** `WorldRecipe.DESERT_SHARE` 0.25, rolled on a
  sub-seed of its own (`&"desert"`), so every other world keeps the archetype and palette it
  always had. Moons and worlds with no air are never deserts. A desert is the `DUNES` archetype
  (`WorldRecipe.is_desert()`), which the terrain draw never picks (`DRAWN_ARCHETYPES` 4).
- **The desert palette.** `SpacePalette.WORLDS` has a ninth entry, `desert`
  (`DESERT_PALETTE` 8), which only the desert roll gives (`DRAWN_PALETTES` 8): warm orange sand,
  `ground_low` a14a1c; the dunes' lee faces `dust`, a little darker and redder; the mesa tops
  `ground_high`; risers, towers and steep ground `rock`; a peach horizon `sky_low` and a dusty
  lavender-blue `sky_high`. It also carries `boulder`, `grass` and `streak` (below), `pad` and
  `damp` (the oasis), and `sea_shallow` and `sea_deep` (the sea, below). The `sand` palette is
  untouched, so worlds that already rolled it keep their look. The hex looks deep because the
  ground's vertex colours are linear albedo: a14a1c renders as about c88050 in the sun.
- **Dunes:** long parallel ridges, crests `WorldTerrain.DUNE_WAVE` 600 m apart, up to
  `DUNE_HEIGHT` 40 m, a soft windward side (about 5°) and a steep lee (about 20°,
  `DUNE_LEE` 0.18 of each wave), the crest eased over only about 7 m either side
  (`DUNE_CREST_EASE`): crisp, never a knife edge. Their height swells along the crest from half to
  full, so they read as a field, not corduroy. All run one way across a region, turning slowly
  across the world, along one wind axis per world (`wind_at`). Near that axis's poles they fade
  into flat sand sheets.
- **Mesas and towers.** Where the continent layer is high (`MESA_FROM` 0.10), the ground steps up
  in flat terraces with near-sheer rock risers. In a band below the mesa line stand towers:
  broad flat-topped buttes 60–164 m across with near-sheer walls (`TOWER_RADIUS`, `TOWER_FOOT`
  1.12), in cells 440 m apart, six cells in ten holding one (`TOWER_WAVE`, `TOWER_SHARE`): a fifth
  as many as first built, never a rash of cones.
- **Colour comes from `ground_at`,** as on every world, so the far mesh, the chunks and the
  cover agree: mesa tops `ground_high`, their risers and the towers `rock`, a standing dune's lee
  face from crest to trough `dust`, the rest of the sand `ground_low`, and anything over 35°
  `rock`. The colour changes along a ridge and at the foot of the slip face, where the ground
  folds, never across a slope. A desert's shade patches are twice as broad
  (`DESERT_PATCH`): on smooth sand narrower ones read as blotches.
- **The ground is one ground.** Dunes, mesas and towers live only in `WorldTerrain.height_at` and
  `ground_at`. Nothing else shapes it. The far mesh shows them, so a desert is orange from orbit.

## The sea

WADIS's sea (the wadis land spec §7, as built; Task 21). The owner chose opaque water and "more
green-blue, not icy" (2026-11-19). The numbers are the builder's, tuned from renders.

- **The sea is drawn by the ground's chunks** (`TerrainChunkData`): every quad with a corner under
  `WorldTerrain.sea_level` also gets two water triangles at sea level, in the same arrays and so
  the same surface, the same material and the same easing shader as the ground. One draw, no sorting,
  no seeing the seabed. Water vertices never ease (they stay at sea level while the ground eases
  up or down), and a skirt hangs from the sheet's edge where the chunk ends, as the ground's does.
  A chunk wholly more than `SEA_COLOUR_DEEP` under the sea draws its sheet and no seabed
  (`water_only`). The water's triangles are also `water_faces`, for collision.
- **Flat colour by depth, from the palette.** The desert palette carries `sea_shallow` (`2a7a66`, a
  warm green-blue) and `sea_deep` (`163f5c`, a blue-teal), terrain-family colours (§2.2: used raw as
  linear, so they render lighter than their hex; the orange light greys a duller one). A triangle takes
  one of `SpacePalette.SHADES`' three steps from `sea_shallow` to `sea_deep` over
  `WorldTerrain.SEA_COLOUR_DEEP` 40 m of water over the seabed (`WorldTerrain.sea_colour`): bands at
  the shore, never a gradient. The far mesh uses the same colours, by the depth under each face's
  middle.
- **No waves, no transparency, no specular, no shader of its own** (§8.2): the sheet is a flat
  facet of a sphere, so it is one colour wherever it is not changing depth.
- **No blowing sand over open water.** `BlowingSand` stays off while the ground under the focus is
  under the sea (altitude there is to the water): sand blows over land and beach alone.

## WADIS's land

The wadis land spec (`docs/superpowers/specs/2026-11-19-wadis-land-design.md`, as built). On a
planned desert (WADIS today) `WorldPlan` decides the big land and `WorldTerrain.height_at` and
`ground_at` add each kind's detail close up, so **the ground is still one ground** and the far mesh
shows all of it. Wadoo's disc (2,000 m, blending out over 1,500 m) keeps today's ground to the bit.
Every other world is unchanged to the bit (`test_terrain_golden.gd`). The owner saw renders at
four checkpoints; what they asked for is a rule here.

- **Landforms, all in the same faceted flat colour, steep ground `rock`:** dune seas and plains
  (`ground_low`, gentle roll); plateau country (flat tops at their own heights, `ground_high`, sheer
  `rock` risers, wandering cliffs where it meets the sea, never a ruler-straight wall); mountain
  ranges in lines (sharp ridged peaks with talus at the foot); lone buttes and small mesas on open
  ground, 60-200 m, so that from 300 m something stands on the horizon (an owner anti-goal); canyons
  with stepped walls (`CANYON_WALL_STEP` 60 m, fewer and taller steps, because 30 m read as teeth)
  and a flat floor 150-600 m wide, every one wide enough to land the starter; and one sea basin
  (above) with beaches, a shelf and a deep floor. No new palette key was needed for the landforms.
- **The canyon floors are green, with no water** (the owner's pick, 2026-11-29): the ground key
  `WorldTerrain.CANYON_GREEN`, drawn as `OasisPalette.GREEN_PATCH.srgb_to_linear()`. **Ground
  palette values are used as linear, so an oasis colour on the ground must be linearised** (§2.2)
  or it renders paler and yellower than the oasis's own green. A 4 m strip of `ground_low`
  (`CANYON_FLOOR_SAND`) lies at each wall's foot so the green reads as a ribbon; the beach at a
  mouth stays `damp`. Grass tufts grow on it (`CoverField`). Palms stand in clusters along the
  floors (`CanyonGrove`, generated places loaded and freed with `PlaceField`, no beacon), thickest
  where a canyon widens, none where the floor is too narrow to stand a cluster clear of the walls.
- **Wild oases** (`WildOasis`): on the plan's best dry `oasis` sites, as many as the `oases` dial
  says (6 of the 10 sites on WADIS), each generated from its site's
  sub-seed, the same every visit, loaded like Wadoo with no beacon and no town. A shaped floor, a
  spring pool, the green ring and thick grass by the water, palm clusters, and in about one in
  three a few old brick walls half buried. **Wild pools are natural shapes**
  (the owner, 2026-11-30: "Make wild pools natural shapes. Keep Wadoo as is."): the basin is
  stretched and wobbled like a mesa (`TerrainStamp` `dig(m, dir)`), the water follows the shore
  by bearing (`OasisLooks.water_outline`), stands 0.12 m under the shore, and the green and tufts
  reach the water. A round basin only 8-25 m across leaves a bare `damp` bank that draws pale and
  reads as a concrete ring, so keep the bank out. Wadoo's pool stays round and unchanged.
  There are no reeds anywhere: no reed piece exists.
- **Left as they stand** (the owner accepted Checkpoint 4): a wild oasis is a small olive spot from
  2 km; a canyon wall's foot shows stair-stepped bands at 2 km; a canyon cannot be made out from 3
  world radii (green threads show from 1.5); canyon rims are saw-toothed from the air (one-quad
  averaging of sharp features, kept for the mean-error bound).
- **Haze thickens as you climb** (`AirMood`, the owner's pick, 2026-11-28): the same even fog,
  denser with altitude over the surface, going with the air at the edge of space, so ground,
  towns and ships haze alike. The ground shader paints nothing for it.
- **Colours** come from the palettes only: `SpacePalette` for the land and sea, `OasisPalette` for
  the oases' pieces and the canyon green; `test_visual_style_rules.gd` holds both.

## Ground cover

Boulders, grass and blowing sand (desert world spec §7.3, as built). At Checkpoint B
(2026-11-08) the owner said of the blowing sand "leave as is", asked for the boulder field's far
edge to be hidden and for fewer stones, in clusters, and then of the clusters: "looks good".
Those are rules.

- **Boulders on every world,** not only deserts (`GroundCover`, `src/world/ground_cover.gd`). They
  are the asteroids' stones (§3.5): `RockMesh`'s boulder and shard, chunky and faceted, a shade of
  the palette's `boulder` each (every `WORLDS` entry has one). 0.5–4 m across
  (`GroundCover.BOULDER_SIZE`), skewed small, a third sunk, none on ground over 30°.
- **Stones gather in clusters** with bare ground between: a slow noise of the world's own, about
  55 m across (`CLUSTER_WAVE`), so a cluster runs across chunk edges and is the same every visit.
  The big stones sit in a cluster's heart and the small round its rim. On a desert most lie in
  rockfalls on the talus at the feet of the mesas and towers (`WorldTerrain.in_talus`) and few on
  the dunes. Over a talus band that is about 4.4 stones a finest chunk, a third of the even
  scatter it replaced.
- **Grass on deserts only:** spiky tufts of thin dry blades, 0.3–0.7 m, in clumps, on sand
  (`ground_low` and `dust`) no steeper than 15°, a shade of the palette's `grass`, a straw set apart
  from the sand. Drawn out to 70 m (`CoverField.GRASS_REACH`), fading a finest chunk at a time.
  **Grass does not sway.**
- **Boulders are solid; grass is not.** A boulder's hull is in its finest chunk's collision, on
  `BodyProxy.LAYER`, so a ship lands on stones and you stand on them.
- **Drawn in blocks** (`CoverField`, `src/world/cover_field.gd`): two levels coarser than the
  finest chunks, a MultiMesh per shape and size tier. Stones of 1.4 m or more are drawn out to
  `BOULDER_REACH` 240 m, the rest to `SMALL_REACH` 140 m.
- **No line where the stones stop.** Each stone fades out by itself with the material's built-in
  distance dither, as the asteroids do (§3.5), never a new shader: the big over their last 100 m,
  the small over their last 60. The dither's stipple shows on the farthest stones if you look for
  it. The shadow pass measures that fade from the light, so near stones cast their shadows from an
  undithered twin, shadows only. Stones cast shadows only within `BOULDER_SHADOW_REACH` 100 m.
- **Blowing sand** (`BlowingSand`, `src/world/blowing_sand.gd`): thin pale streaks of the desert
  palette's `streak`, 1.5–3 m long and 0.05 m wide, faded by alpha alone, blowing along the wind
  near the ground. **By air and altitude:** only on a desert, only in air of 0.3 or more, full
  below 15 m over the ground, gone by 60 m. There is no sand in the air above low flight, and none
  at entry heat. Kept to 160 thin quads, faded out within 2 m of the eye: it is transparent and
  close to the camera (§2.6).
- **The sand is in `Universe.EXTERIOR_SPACE`, with `local_coords`, and never in
  `HOLDS_SHIFT`.** An emitter that never stops would hold the floating origin back until the
  forced shift at 4 km, as the hover puffs once did (§3.9's steady hold). The shift moves
  the node and its live streaks together.
- **No shader.** Boulders, grass and sand are `StandardMaterial3D`, MultiMeshes and particles.
- **Every cover block is a member of `Universe.EXTERIOR_SPACE`,** placed from its
  `UniversePoint`.

## Palms and the oasis

Desert world phase 3, Parts A and B (desert world spec §8.3, as built; `PlaceField`,
`OasisLooks`, `OasisPalette`). **What is a rule:** what the owner approved at Checkpoint A
(2026-11-14: the oasis floor keeping some of the dunes' roll, the sandstone pad, the green-blue
water, the world's name WADIS), and the reworked village the owner merged to `main` on 2026-11-15
without objection. The numbers beyond those are the builder's, tuned from renders.

- **A place is data and one node.** `data/places/oasis.json` is the layout, `[east, north]` metres
  from the pool, read by `PlaceDesign`; `PlaceField` builds it near the focus as one node in
  `Universe.EXTERIOR_SPACE`, its pieces children, and frees it far off. Every piece sits on the
  ground `WorldTerrain.height_at` gives, on a stamp's flat ground where it needs one, never on
  numbers of its own.
- **The ground is stamped and stays one ground** (`TerrainStamp`: FLATTEN, BASIN, MESA, in
  `data/systems/kesdra.json`). The floor is 120 m round with a 150 m blend and keeps 0.35 of the
  dunes' roll, so it is gently rolling and never a scar. Every piece that needs a level footing
  has a FLATTEN of its own, nested inside the town floor (`pool_bank`, `keep` 0.2) or apart from
  the others; `pool_shore` holds the ground round the water level so the green lies at least 0.1 m
  over it. The pad is a warm sandstone (`a0642c`, ground `pad`) and the wet ground round the pool
  `damp`, both keys of the desert palette in `SpacePalette`.
- **Water is one flat, faceted, opaque disc** at the water level (`OasisLooks.water`,
  `OasisPalette.WATER` `3f7664`, a green-blue, never icy or pool blue) and an `Area3D`
  (`PoolWater`) that slows you as you wade: `Avatar.wade_factor` is 1 on dry ground and
  `WADE_SPEED` 0.55 at `WADE_DEEP` 1 m. No swimming; it is never deeper than you can stand.
- **Palms are built from a kit and a frame** (`OasisLooks.palm(kit, f, variety)`): a trunk of
  seven tilted drums and seven fronds, `PALM_FROND` 5f7a35 with a dry straw for some, hand-placed
  round the pool. A palm has a capsule collider (`palm_collider`).
- **The green ring** is a flat, faceted carpet (`OasisLooks.green_patch`, `GREEN_PATCH`) laid on
  the ground's own triangles, with grass tufts on it. From the air it reads as one green field,
  not speckles. The tufts fade out by visibility range (`TUFT_REACH` 85 m, `TUFT_FADE` 20 m, in
  12 m tiles), so far off only the carpet shows. Its edge dries over `GREEN_FADE` 4.5 m, green to
  olive (`GRASS_OLIVE`) to straw (`GRASS_DRY_EDGE`), with tufts thinning and strays past it: the
  owner's "the grass just ends abruptly" is why. **Colour space:** these colours are linearised
  (§2.2); the desert's own cover grass keeps its raw-as-linear straw.
- **Gardens, the pump, the pipe and the path** (`garden`, `pump`, `pipe`, `path`): gardens on soil
  `GARDEN_SOIL` with `CROP_GREEN` rows, one dried to `CROP_DRY`; the path is flat stones in a warm
  sandstone grey `PATH`.
- **The ledge is a mesa, not a pile of rocks** (the owner called the first outcrop a weird rock
  wall): a MESA stamp, elliptical and wobbled, 6 m over the floor, in the world's own `ground_high`
  and rock by the slope rule. A stair of 9 stones is cut into its face (`ledge_stair`), with
  boulders and a talus of small stones at its foot in the world's `boulder` shades (`ledge_rocks`).
  It is climbable: no rise over 0.62 m.
- **The beast's tracks** (`OasisLooks.tracks`) are flat, darker prints laid on the ground's
  triangles in `TRACK`: a 3.6 m oval with three toe notches, a 10.5 m stride, fading into the dunes
  over 400 m. They were scaled up 1.5 times at Checkpoint B, when the smaller prints did not read from the seat.
- **No shader.** Meshes from the kit, `StandardMaterial3D`, a MultiMesh for tufts. The interior's
  three shaders stay the budget.
- **Every piece is in the place's node,** so the floating origin carries it
  (`test_floating_origin_scene.gd` passes with the oasis loaded and a ship landed on the pad).

## Brick

The oasis's buildings and walls (`BrickShell`, `src/world/brick_shell.gd`; the owner merged the
reworked village on 2026-11-15, after rejecting the first at Checkpoint B for huts "built into the
sand" with "no floors").

- **Adobe, from big blocks.** Sun-baked mud brick, lighter and warmer than the sand
  (`OasisPalette.BRICK` d29a6c, `BRICK_DARK` aa7850 for proud courses, copings and a quarter of
  the rubble), each block a shade of it, so a wall reads apart from the ground without going
  dark. Wooden roof beams (vigas, `WOOD`) poke out under a stepped parapet; doorways and windows
  are deep and dark (`REVEAL`) under wooden lintels. It was dark and uniform at first, and the
  owner asked for lighter.
- **A building stands on something.** A foundation course (`FOUNDATION`) 0.3 m high and 0.1 m
  proud of the walls, its foot sunk under the ground, with a floor slab at its top (`FLOOR`), a
  0.15 m stone threshold before every door, shut plank doors and shuttered windows. The ground
  meets a footing, never a wall. Walls, yard walls and the ring wall's gate piers have a footing
  course too.
- **Built from a kit, a frame and a variety alone** (like every reusable prop): `BrickShell`
  never sees a grid or a place, and each shape has a `_shapes` twin that gives its collision.
  Colours come from `OasisPalette`; `test_visual_style_rules.gd` keeps it off the grid (§5).
- **Not built yet (Part C):** the skin of the enterable buildings on `BaseExterior` (a brick copy
  of the hull's livery material) and the prefabs' weathered plate (today's drum shell, patched
  with brick), both with other parameter values of the same livery, never a new shader. Until
  then the four enterable buildings are plain `BrickShell` boxes flagged `"enterable"`.
