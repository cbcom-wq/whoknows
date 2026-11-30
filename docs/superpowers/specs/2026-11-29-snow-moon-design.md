# Kindl, WADIS's snow moon

Status: **approved by the owner 2026-11-30** ("we can start with just the moon and terrain/environment"). Drafted 2026-11-29. Branch `snow-moon`, worktree `D:/git/whoknows-snow-moon`.

## 1. Why

The owner wants to try **a more compact game**: "things are smaller and closer and you can fly
between them more quickly and easily. Even if it comes with less realism it becomes more fun." The
first piece is a small snowy moon right beside WADIS, and it has to be **clearly visible from
WADIS**.

The owner's own numbers: from WADIS's surface directly below it, about **5 minutes** to fly to
the moon; flying along its surface, about **10 minutes** to circle it. "180 km is probably ok and
can replace an existing moon."

The snow **sets the scene**; it does not have to be fun in itself. "The other things we will build
on the moon will make it fun." Those things are later designs. This one makes the moon: where it
hangs, its size, its air, its snowy ground, and a quick trip there.

**What it is for** (the owner, 2026-11-30): the moon is named **Kindl** and has a **Christmas
theme**: many little Christmas towns, each themed on Christmas somewhere on Earth. The Overseers
(the main enemy faction) have made a kind of beast, **Krampus**, and the player goes to save the
towns from it. Each of those is a later design of its own (§3). This one must leave the land ready
for them.

**The feel to aim for** (the owner, 2026-11-30: "start with just the moon and terrain/environment
… keep that in mind as we design for what the feel will be"): a **cozy Christmas snowscape**, a
place that already feels like Christmas before any town is built. Warm low sun on soft snow, blue
shade, snow falling gently, evergreens dusted with snow; storybook more than polar wasteland,
inside the style guide's warm, dim look. Every tuning call from renders is judged against it.

## 2. What it is today

Sampled 2026-11-29 from seed 1337 (`SystemRecipe.from_seed`):

- **WADIS** (`p3`): radius 54.6 km, g 5.28, well to 109.2 km from its centre (54.6 km up), warp
  limit 123.2 km, neighbourhood 374 km, no ring. Its debris disc runs from the well's edge to
  inside the warp limit.
- **Its moons:** `p3.m1` "WADIS b", radius 5.3 km, 310 km from WADIS's centre; `p3.m2` "WADIS c",
  radius 4.5 km, 355 km out. Both bare (no air), drawn archetypes, drawn palettes.
- **Moon rules** (`SystemRecipe._make_moons`): radius 4–15 km, g 1–4, a moon's centre at least
  `MOON_NEAR` 180 km from its planet's and wholly outside the planet's warp limit, clear of the
  other moons' wells. Moons never roll thick air (`ATMOSPHERE_WEIGHTS`).
- **Nothing orbits.** Bodies and the sun are fixed, so a moon's place in a world's sky is fixed
  for ever, and so is which half of the moon is in day.
- **Speed** (`FlightComputer.speed_limit`): inside a well the assist's limit climbs 1 m/s per 40 m
  of altitude (to `LIMIT_CAP` 1500), eased back to 120 m/s over the well's top tenth; 70 m/s under
  50 m, blending up by 1000 m. **Outside every well it is `CRUISE_LIMIT_MPS` 120.** Boost adds
  thrust, not speed: the limit is a clamp.
- **The trip at 180 km, simulated** with the starter's thrust (forward 14.2 m/s², ×2.5 boosted),
  straight up from under the moon: **about 10.5 minutes**, boost or not: 1.5 min to climb out of
  WADIS's well, **8 min crossing the 57 km between the wells at 120 m/s**, 1 min down. That is
  twice the owner's 5.
- **Haze hides far bodies today.** `AirMood`'s exponential fog (0.00004 per m at the ground, more
  higher up) leaves under 1% of anything 125 km away. The star's material, `StarHalo` and
  `LimbGlow` (`limb_glow.gd:98`) set `disable_fog`, but no world's disc does: a far world with air
  can already show its glowing rim through haze without its disc. A moon in WADIS's sky would
  vanish, or show as a floating ring.
- **On the moon, WADIS's surface would be up** (`BodyProxy.SURFACE_RADII` 10 radii, capped at
  `SURFACE_MOST` 300 km): at 180 km WADIS is drawn by its `WorldSurface`, not its far mesh. Today
  no moon is that close. Its chunks use `ground_ease.gdshader`, which is fogged, so the moon's own
  haze would hide it.
- **Rocks** (`AsteroidRecipe`, with the system's shapes) lie only in belts, rings and planets'
  debris discs: none in the open space between WADIS's debris disc and its moons.
  `AsteroidStream.TOP_SPEED` 300 is the fastest they stream for. WADIS's debris disc runs from
  its well's edge (109.2 km) to 122.2 km, ±3 km thick.
- **The sun at Wadoo is 30° up.**

## 3. Goals, non-goals, anti-goals

**Goals**
- A snowy moon, about 7 km in radius, that you can lap at low height in about 10 minutes.
- Hanging big and lit in Wadoo's sky: about 6° across, more than half lit.
- About 5 minutes from WADIS's ground directly under it to its surface, flown on assist.
- Thick air like WADIS's, with a sky of its own; falling and blowing snow.
- Ground that reads as snow at a glance, in the style guide's warm, dim look, from orbit to eye
  height.
- Landable and walkable everywhere a world is today, with a few flat places.
- A good base for what will be built there later: **room for many little towns** spread round
  Kindl, on gentle ground, with crags between them rather than everywhere (§7.1).

**Non-goals**
- Gameplay on the moon: the Christmas towns, their people, Krampus, the rescue, items. Each is a
  later design, in about that order (towns and Krampus can run side by side).
- Snow that plays: sinking, sliding, footprints, deformation, cold. It is scenery.
- Orbits, phases that change, day and night that move. The owner wants the moon to spin later,
  in a design of its own for every world (§6a).
- WADIS's region map (`WorldPlan`) on the moon.
- Changing WADIS's own size, or making the rest of the system compact. This is the trial.

**Anti-goals** (a failure even if it works)
- A moon that disappears in WADIS's haze, or looks pasted onto the sky.
- Pale rock instead of snow; or glaring white snow that breaks the warm, dim look (style guide §2.3).
- A trip that is mostly waiting.
- Any frame under the 80 fps floor (1280×720, GTX 960), on the moon or crossing to it.
- Any other world's seed changing what it is.

## 4. Approaches

The owner chose **B** on 2026-11-29.

- **A. Reuse what exists:** a drawn archetype (ROLLING or RIDGED) with the existing `ice`
  palette and thick air, all from the design file. Smallest; but `ice` is a cold blue-grey, so the
  moon reads as pale rock, and boulders are its only cover.
- **B. A snow archetype, the way the desert got one (chosen):** its own shape (soft drifts low,
  rock on steep faces and crags), a new `snow` palette (sun-warmed snow, blue shade), its own cover
  (snow-capped stones, ice shards) and weather (falling and blowing snow, from `BlowingSand`'s
  machinery). Hand-placed features use the stamps the oasis already uses. Reads as snow, and later
  work sits on real scenery.
- **C. B plus `WorldPlan` taught snow:** seas, ranges and canyons laid out by region. The most
  variety, but on a moon you lap in 10 minutes hand stamps control it better for far less work.
  Kept for a big snowy planet some day.

## 5. Where it hangs

- **It replaces `p3.m1`.** WADIS b's id stays (`p3.m1`), so nothing keyed by id breaks; its
  recipe and position become this moon's. WADIS c (`p3.m2`) stays where it is.
- **Pinned by the design file** (`data/systems/kesdra.json`), in a new body section that places a
  moon by how it looks from a place on its planet: from `oasis`, at about **50° elevation**,
  bearing **away from the sun**, centre **180 km** from WADIS's centre. *Starting values; tuned from
  renders at the pad.* The format is the builder's (a sibling of `places` and `stamps`, checked by
  `SystemDesign.problems`).
- **Every moon rule still holds** for a pinned moon: at least `MOON_NEAR`, wholly outside the
  planet's warp limit, clear of the other moons. `problems()` reports a pin that breaks one.
- **A pin must not move WADIS c.** `_make_moons` draws the same numbers whether a try fits or not;
  a pinned moon still consumes its draws, so `p3.m2` and every other body keep their places. A test
  pins `p3.m2`'s position.
- **What that gives** (worked from the numbers above): the point on WADIS directly under the moon
  is about 28 km from Wadoo. From Wadoo the moon's centre is about 135 km off, about **6° across**,
  some 12 times our full Moon. With the sun 30° up opposite it, it is **about 60% lit**. From WADIS's
  centre it is 88.8° from the sun, so never in WADIS's shadow. The pin as placed is about 8 km clear
  of WADIS's debris disc; a retuned pin must stay clear of it (`problems()` checks).
- **Day and night on the moon are fixed, and the light depends on where you stand** (checked by the
  builder review): the point directly under WADIS lies on the terminator, just inside night; the
  spot facing Wadoo has the sun about 10° up for ever, with WADIS about 79° up; going round toward
  the sun, the sun climbs and WADIS sinks, by about a degree each per degree of arc. WADIS fills
  about **37° of the sky** and is about half lit. **Where the landing ground and later work go:**
  §6a (the owner's choice).
- **Saves:** a ship saved near the old WADIS b (310 km out) is left in empty space, as any ship
  far from a world is. No `GENERATOR_VERSION` bump: no seed's world changes, only the design file.

## 6. The moon

- **Radius 7.0 km.** A lap at 100 m takes about 10.6 min at the near-ground limit (70 m/s);
  at 300 m, about 9.5 min. *Builder's starting value; the lap probe (§10) confirms it.*
- **Gravity 3.0 m/s²** (my call: lighter than WADIS's 5.28 so it feels like a small world, well
  inside every library ship's lift). Well to 14 km from its centre (7 km up).
- **Thick air** (`Atmosphere.THICK`, set by the design's tweak: the generator never rolls it for
  a moon). Air top 1.4 km (20% of radius). Everything `AirMood` does on WADIS it does here, with the
  snow palette's sky.
- **A close horizon.** On a 7 km world the horizon is about 150 m away at eye height and 1.2 km
  from 100 m up. That is part of the small-world feel, not a bug. Relief and landmarks are tuned
  for it (§7).
- **The name is Kindl** (the owner, 2026-11-30), set by the design's tweak.

## 6a. Where you land: the light there

**Afternoon** (the owner, 2026-11-30). The landing ground, the moon's first stamp and where later
work will go, lies about 20° of arc (about 2.5 km) round from the spot facing Wadoo toward the sun:
the sun about **30° up**, as at Wadoo, and WADIS about **60° up**, huge and half lit, seen without
looking straight up. The snow palette is tuned under this light. *The exact spot is the builder's,
from renders.*

Rejected: the spot facing Wadoo (permanent golden dusk, sun 10° up, WADIS nearly overhead) and
a high sun (WADIS low or out of sight).

**The moon will spin later** (the owner, 2026-11-30: "fix for now but we will spin later"). Days
and orbits get a design of their own, for every world, WADIS included. Until then nothing moves.
Nothing here may make that harder: the landing light is fixed only because the sun is.

**Towns will sit in every light.** Until Kindl spins, towns spread round it stand in fixed light:
afternoon, dusk along the terminator, and permanent night on the far half, where only their own
Christmas lights show them. Which town goes where is the towns design's call; this one only keeps
gentle ground in all three.

## 7. The snow style

A sixth archetype, **`SNOW`**, after `DUNES` in `WorldRecipe.Archetype`. Like DUNES, **the
terrain draw never picks it** (`DRAWN_ARCHETYPES` stays 4, `DRAWN_PALETTES` stays 8), and nothing
rolls it: only a design's tweak gives it. So every existing seed keeps its archetype and palette
(the test that pins today's seeds stays green).

### 7.1 Terrain

All of it lives in `WorldTerrain.height_at` / `ground_at`, as the desert's does. Nothing else
shapes the ground, and the far mesh shows it.

- **Drifts on the low ground:** long, soft, rounded swells along one wind per world (`wind_at`
  returns it for SNOW too), much softer than dunes, never a sharp crest. *Starting point:* 60–120 m
  apart, up to 6 m high.
- **Crags and ridges:** ridged noise rising out of the snow, steep enough that rock shows on their
  faces (§7.2). *Starting point:* a few hundred metres of relief at most, so a crag reads on the
  near horizon without walling it off. `RELIEF` and `RELIEF_MAX` may need a SNOW override; the
  builder's call.
- **Room for towns:** crags gather in bands and clumps with wide gentle snowfields between, so
  many little towns (a later design) can each find a basin or shelf a few hundred metres across,
  in day, dusk and night alike. *Starting point:* at least 12 such snowfields spread round Kindl,
  counted by a probe (gentle = under 8° over 300 m across). The towns design stamps them.
- **Detail by level:** like every archetype, its height must have a mean over a quad
  (`quad_m`), as the dunes' and stairs' do, so coarse chunks and the easing shader draw it without
  shimmer or pops (wadis land spec §8.2, §8.6).
- **Hand-placed features, from stamps** (`TerrainStamp`, the existing FLATTEN, BASIN and MESA in
  `kesdra.json`): at least one flat landing ground in the afternoon light (§6a), and a frozen lake (a
  BASIN whose floor takes ground `ice`). *Which others, and where, are the builder's, chosen from
  renders.* Each flat place is a designed `place` on the moon, so `problems()` checks its stamp.

### 7.2 Colour

A new `SpacePalette.WORLDS` entry, **`snow`** (index 9), given only by the design. Colour comes
from `ground_at` as on every world, so the far mesh, chunks and cover agree:

- `ground_low`: the snow. Creamy, warm-lit white, **held well under full white**, so the warm sun
  makes it read as snow without glare or bloom (raw-as-linear, style guide §2.2: the hex looks
  dimmer than it renders).
- `dust`: the drifts' lee faces, a cool blue-lavender shade.
- `ground_high`: wind-packed snow on high ground, a little greyer.
- `rock`: dark warm grey-brown on faces over about 35°, where snow does not lie.
- `ice`: the frozen lake, a pale grey-teal, opaque, flat facets (as the sea: no transparency, no
  specular).
- `sky_low` / `sky_high`: a pale warm horizon over a soft steel-blue top. *Builder's from renders.*
- `boulder`, `grass` (ice shards' tint), `streak` (blowing snow), `flake` (falling snow).

**Every colour is the owner's to approve from renders** (Checkpoint B). The style guide gets a
*The snow* subsection under §3.9 with what is approved.

### 7.3 Ground cover

- **Boulders as on every world**, clustered as today (`GroundCover`), many **capped with snow**
  on their upward faces. A cap cannot be vertex colour on today's shared stone meshes: each stone
  gets a random full turn and an uneven stretch (`ground_cover.gd:196`), and the instance colour
  multiplies the vertex colour (`cover_field.gd:643, 686`). So capped stones turn only about their
  up axis (with a small tilt), and the cap is drawn in the snow colour, for example as a cap mesh
  of its own in the same MultiMesh blocks with the stone's transform. *The method is the
  builder's*; no new material kind, no shader.
- **Ice shards** where the desert has grass: small clusters of `RockMesh` shards, tinted `grass`,
  standing out of the snow. Solid or not is the builder's call (grass is not).
- **Snow-dusted firs** (my call, for the Christmas feel, §1): chunky low-poly evergreens built from
  a kit and a frame like the oasis's palms (`OasisLooks.palm`): a short trunk and three to five
  stacked tiers of cones, dark green with a snow-coloured top face on each tier. In copses and
  scattered stands on gentle ground, none on crags; a capsule collider each. Drawn and faded like
  the boulders (MultiMesh blocks, distance dither). Colours in the snow palette (`fir`,
  `fir_snow`). *Sizes, counts and reach are the builder's, from renders and the 80 fps floor.*
- `GroundCover.scatter` branches on SNOW as it does on DUNES. The talus rule (`in_talus`) has a
  SNOW form at the feet of crags.

### 7.4 Weather

- **Blowing snow:** `BlowingSand`'s streaks in `streak`, along the wind, near the ground, by air
  and altitude as on the desert. Extend `BlowingSand` (or a sibling) to SNOW; do not fork it.
- **Falling snow:** a slow fall of small flakes (`flake`) in a box round the eye, on foot and in
  low flight, thinning out by 60 m up. *Starting point:* the same budget as blowing sand, 160
  quads, faded within 2 m of the eye (style guide §2.6). Particles, `StandardMaterial3D`.
- **Both are in `Universe.EXTERIOR_SPACE` with `local_coords`, never in `HOLDS_SHIFT`** (an
  emitter that never stops; style guide §3.9, *Ground cover*).
- Neither shows inside the cabin.

### 7.5 No new shader

Everything is engine materials, vertex colours, MultiMeshes and particles. The one exterior
shader (`ground_ease.gdshader`) draws the moon's ground unchanged.

## 8. Seeing it from WADIS

- **The moon must not vanish in WADIS's haze.** Its far mesh sets `disable_fog`, as the star's
  does, and instead **takes on the sky** while seen through air: by day its colours blend toward
  the viewer's `sky_low` by how much air lies along the line of sight (`Whereabouts`/`AirMood`
  already know the air at your height), so it reads as a pale, slightly washed disc in the day
  sky and crisp from space or at night. It is still lit by the sun, so its phase shows.
  The blend is a material colour set from script, not a shader. *How much wash: from renders,
  the owner's call at Checkpoint A.*
- **The same for every far body seen through air** (the other moon, other planets), since it is
  the same code path: they were fogged out before, and now show faintly. If that crowds the sky,
  the builder may limit it to bodies within a planet's neighbourhood; flag it at Checkpoint A.
- **Its rim:** with thick air it gets a `LimbGlow` in its own sky colours, as WADIS does from space.
  The rim and the disc show or fade together through air, never the rim alone (today's floating
  ring, §2).
- **WADIS from the moon (and any world from inside another's well):** while you are inside a
  world's well, every other world is drawn by its far mesh, never its `WorldSurface`, whatever
  `SURFACE_RADII` says. So WADIS in the moon's sky gets the same unfogged, sky-washed far look, the
  ground shader stays as the owner set it, and the moon's frame does not pay for WADIS's chunks
  (my call). The hand-over back to WADIS's surface happens as you enter its well, which is far
  outside its surface's detail anyway.

## 9. The trip

- **Outside every well, inside a planet's neighbourhood, the limit climbs again:**
  `120 + d / 40`, to `LIMIT_CAP`, where `d` is the distance to the nearest of: a well's edge, the
  edge of a rock field (a debris disc, a ring, a belt or cluster), and the neighbourhood's own edge.
  So it is 120 m/s at every well's edge (the hand-off into or out of a well is unchanged), 120
  inside and at the edge of every rock field (rocks never stream faster than today), and 120 at the
  neighbourhood's edge (no step where the rule ends). Outside every neighbourhood it stays 120.
  (My calls, settling the builder review's questions on the limit's shape and on rocks.)
- **What it gives:** the 57 km gap's middle is reached at about 830 m/s, and the trip from under
  the moon is **about 5.3 minutes** (simulated: 2.0 min out of WADIS's well, 2.6 across, 0.7 down).
  Boost changes little, since the limit sets the pace.
- **For every planet's neighbourhood, not only WADIS's** (my call: one rule is simpler than a
  special case, and quick trips to any moon fit the compact trial). Trips to other moons get
  faster too. The owner can narrow it to WADIS at Checkpoint A.
- **The same `speed_limit` function** gains the distance outside wells; `Whereabouts` provides it.
  The HUD's `limit_raised` already shows a raised limit.
- **No rocks to keep up with:** the climb is measured from rock fields too, so no rock ever
  streams past today's speeds. The frame probe (§10) still flies the whole gap at its peak, for the
  floating origin's shifts and the far bodies.

## 10. Verification and budgets

- **Renders shown to the owner** (CLAUDE.md, style guide §6), at each checkpoint:
  - the moon from Wadoo's pad at eye height (1.6 m), by day, at dusk and at night; from 10 km up
    over WADIS; from the edge of WADIS's well;
  - the moon from orbit; at 2 km; at 300 m over drifts and over a crag; at eye height on the
    landing ground, on drifts, by a crag, on the frozen lake; WADIS in its sky from the moon.
- **A trip probe** (`test/probes/`): flies the starter on assist from the ground under the moon to
  its surface and reports the time. Target about 5 min. Also from Wadoo's pad.
- **A lap probe:** flies the moon's equator at 100 m and reports the time. Target about 10 min.
- **Frame rate, 80 fps floor at 1280×720 on the GTX 960** (lowered from 120 by the owner on 2026-11-16): seated on the
  moon's landing ground (WADIS's surface is up too, §2); on foot in falling snow; flown low at the
  limit across drifts and crags; across the gap at peak speed; at Wadoo's pad with the moon in the
  sky. Another session's Godot skews readings: check `tasklist` first.
- **Tests:**
  - the design pins `p3.m1` where §5 says, and `p3.m2` and every other body where they were;
  - `SystemDesign.problems` is empty for `kesdra.json`, and reports a pinned moon that breaks a
    moon rule;
  - today's seeds keep their archetypes and palettes; SNOW is never drawn;
  - the speed limit: 120 at every well's edge, climbing outside wells only inside a
    neighbourhood, 120 outside;
  - `test_visual_style_rules.gd` with the new palette entries; `test_floating_origin_scene.gd`
    with the moon's cover and weather loaded;
  - the far moon is not fogged through air.
  Run only the covering test files; ask the owner before a full-suite run.

## 11. Checkpoints

Built in three parts, each ending with renders for the owner:

- **A. Placement, air and the trip:** the pin, radius, gravity, thick air (on a drawn archetype
  for now), the far body through haze, the faster gap. Renders of the moon from Wadoo, the trip
  and lap times, frame rates.
- **B. The snow land:** the SNOW archetype, the palette, the stamps. Renders from orbit to eye
  height.
- **C. Cover and weather:** capped stones, ice shards, firs, blowing and falling snow, then docs.

## 12. Documents to update in the same branch

- `docs/design/visual-style.md` §3.9: *The snow*, the far body through air, with what the owner
  approves.
- `CLAUDE.md`'s palette line, if the snow palette needs naming there (it lives in `SpacePalette`,
  which is already named).
- The world-scale and system-skeleton specs' moon rules: a moon may be pinned.
- No ship or NPC skill changes: the trip uses the existing flight model, and the moon has no NPCs.

## 13. Left to the builder

Every number marked *starting point* or *from renders*; the pin's file format; how the far
body's sky wash is computed; whether ice shards are solid; which extra stamps make the moon
interesting to fly over; whether `RELIEF` needs a SNOW override.

## 14. The designer's calls

For the owner to check while reading:

1. The moon replaces `p3.m1` and keeps its id.
2. Pinned at about 50° up from Wadoo, away from the sun, 180 km out: about 6° across, 60% lit.
3. Radius 7.0 km, gravity 3.0 m/s².
4. The faster gap applies in every planet's neighbourhood, not only WADIS's.
5. Far bodies seen through air are washed by the sky instead of fogged out, which also makes the
   other moon and planets faintly visible.
6. The snow is held well under white so the warm, dim look holds.
7. A frozen lake and the landing ground (afternoon light, §6a) as the first stamps.
8. While you are inside a world's well, every other world is drawn by its far mesh (§8).
9. The faster gap drops back to 120 at well edges, rock fields and the neighbourhood's edge (§9).
10. Capped stones turn only about their up axis (§7.3).
11. Snow-dusted fir copses as part of the cover, for the Christmas feel (§7.3).
