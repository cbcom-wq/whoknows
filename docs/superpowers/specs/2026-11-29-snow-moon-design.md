# Kindl, WADIS's snow moon

Status: **approved by the owner 2026-11-30** ("we can start with just the moon and terrain/environment"). Drafted 2026-11-29. Branch `snow-moon`, worktree `D:/git/whoknows-snow-moon`.
**Built 2026-12-06** on `snow-moon` (not yet merged): the moon pinned as WADIS's `p3.m1`, the faster open-space gap, far worlds
through air, the `SNOW` land with its ranges, frozen streams and lakes, volcanoes and drifts, the golden sun, WADIS-shine, the
middle look and Kindl's air (look D), capped stones, ice shards, firs and forests (dark bands from afar), falling
snow (blowing snow was built and removed, §7.4), and smooth-lit distant ground. The owner approved it at Checkpoints A (2026-12-05), B (2026-12-05) and C (2026-12-06);
§11 records C. What is left: the owner's tuning of the falling snow, and the later designs (the towns, the moon's other
places). Kindl's sheet, `docs/design/worlds/kindl.md` (*The snow*, *Kindl's light*, *Tried and rejected*), and the
style guide's §8.2 (*Far worlds through air*, smooth-lit distant ground) record the rules and the look test; written
into the guide's §3.9 on this branch, they moved there when it merged after the world-styles split (2026-12-11), and
this spec's other pointers to §3.9 mean them.

**Revised 2026-11-30 after concept renders** (a three.js page,
https://claude.ai/artifact/JyVLsRMa1MTMXen9CsZhBq, throwaway). The owner liked the golden afternoon
and the WADIS-lit night and asked for one on each side, for larger mountains with valleys where towns
can settle, and for denser forests ("Yes, update them"). Changed: §3, §5 (the light on Kindl),
§6a (day side and night side), §7.1 (mountains and valleys), §7.2, §7.3 (forests), §10, §11, §13,
§14 (calls 12–17).

**Revised 2026-12-01 after the look test** (a Godot spike, branch `kindl-look`, throwaway: one
street of the village in four looks, timed on the GTX 960). The owner liked the photoreal concept
(https://claude.ai/artifact/GsRCe1FJGwiN4AqMrtb6mV) and asked for that look on Kindl; of the
looks tested they liked *full* best, and chose *middle* for the frame rate ("I do like full but am
happy with middle if that is the performance balance"). Changed: §3, §7.5, new §7.6, §10, §11,
§12, §14 (calls 18–21).

**Re-checked 2026-12-05 after the smaller WADIS** (merged to main 7db0fa0: radius 27.5 km, was
54.6). WADIS's well (109.2 km from its centre), warp limit, neighbourhood, debris disc and both
moons are unchanged, so §5's pin and §9's gap stand. What moved: the well's top is 81.7 km over
the ground (§2 says 54.6), so the climb out takes longer; from Wadoo Kindl is about 158 km off and
**about 5° across** (§3, §5 say 6°); from Kindl WADIS fills **about 18° of the sky** (§5 says 37°)
and WADIS-shine starts weaker for its smaller disc (`SHINE` is tuned at Checkpoint B). The lit
shares and the lights' layout on Kindl do not depend on WADIS's size. Shown to the owner at
Checkpoint A with the pin (§14 call 12).

**Checkpoint A, 2026-12-05 (owner):** FAR_WASH 0.3 (pale slate by day, crisp at dusk and night);
the trip's mark is 4.5–6.5 min (measured 6.3: the climb out of WADIS's thick air is thrust-bound,
about 30 s over the simulation; the gap and descent match it); the faster gap stays for every
planet (§14 call 4); the pin stays (§14 call 12).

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
- **Two faces** (the owner, 2026-11-30): a **day side in golden afternoon light** and a **night
  side lit by WADIS**, with dusk between them (§6a).
- **Mountain ranges with valleys between them**, so towns can settle into valleys with snowy
  slopes rising close by: alpine, with broad winding ranges, rolling valley floors, streams,
  many lakes and two lone volcanoes (§7.1, revised at Checkpoint B).
- **Dense snowy forests** on the valley sides and lower slopes, up to a treeline (§7.3).
- **Kindl lit like the concept** (the owner, 2026-12-01): light from the sky, filmic tone and HDR
  bloom in Kindl's air, the *middle* look of the look test (§7.6).
- A good base for what will be built there later: **room for many little towns** spread round
  Kindl, each in a valley, in every light (§7.1).

**Non-goals**
- Gameplay on the moon: the Christmas towns, their people, Krampus, the rescue, items. Each is a
  later design, in about that order (towns and Krampus can run side by side).
- Snow that plays: sinking, sliding, footprints, deformation, cold. It is scenery.
- Water that moves, or that you swim or wade in: streams and lakes are flat ground coloured as
  water and ice (§7.1).
- Orbits, phases that change, day and night that move. The owner wants the moon to spin later,
  in a design of its own for every world (§6a).
- WADIS's region map (`WorldPlan`) on the moon.
- Changing WADIS's own size, or making the rest of the system compact. This is the trial.
- The towns' half of the middle look (rooms lit behind windows, pools of light on the ground,
  light spilling from shops): the Christmas towns design takes it up (§7.6).
- The *full* look's textures, SSAO, soft shadows and MSAA: too costly today (§7.6).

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
  rock on the steepest faces; since 2026-11-30, mountain ranges and valleys), a new `snow` palette (sun-warmed snow, blue shade), its own cover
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
- **WADIS is about half lit from everywhere on Kindl** (51%), by day or night. Kindl is 88.8°
  from the sun as seen from WADIS, so from Kindl the sun and WADIS are about 91° apart. (The
  concept page showed a nearly full WADIS over the night side; that was wrong.) A fuller WADIS
  would need Kindl moved round behind WADIS from the sun, and then Kindl would be a thin crescent
  from Wadoo: the two lit shares trade against each other. The pin keeps Kindl about 60% lit from
  Wadoo (§3), so WADIS stays half lit from Kindl (my call; the owner can trade them at
  Checkpoint A).
- **Kindl's four lights**, fixed while nothing moves (shares of its surface):
  - **day**, the sun up (half of Kindl); its **afternoon belt**, the sun 15–45° up, is about a
    fifth of Kindl. Toward the point under the sun the sun stands high and WADIS is low or set;
  - **dusk**, a band along the terminator, the sun within about 15° of the horizon;
  - **WADIS-lit night**, the sun down and WADIS up: about a quarter of Kindl, the quarter facing
    WADIS. The higher WADIS stands, the deeper the sun is below the horizon (the two heights add
    to about 91° along the line between them);
  - **dark night**, the sun and WADIS both down: the last quarter, lit only by the night sky.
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

## 6a. Day side and night side

> **Since 2026-12-13 Kindl's light turns** (`docs/superpowers/specs/2026-12-13-day-night-design.md`, Kindl's sheet's
> *Kindl's day*): the afternoon below is **clock zero**, where a new game and every old save begin, and the
> day and night sides here are the apparent sun's two ends. Nothing about the ground moves.

**Where you land: afternoon** (the owner, 2026-11-30). The landing ground, the moon's first stamp
and where later work will go, lies about 20° of arc (about 2.5 km) round from the spot facing Wadoo
toward the sun: the sun about **30° up**, as at Wadoo, and WADIS about **60° up**, huge and half
lit, seen without looking straight up. The snow palette is tuned under this light. *The exact spot
is the builder's, from renders.*

Rejected: the spot facing Wadoo (permanent golden dusk, sun 10° up, WADIS nearly overhead) and
a high sun (WADIS low or out of sight).

**The day side is a golden afternoon** (the owner, 2026-11-30). On a snow world the sun's colour
stays as warm as it is at 30° up wherever it stands higher: `AirMood` reddens the sun by how low it
is, and on SNOW it reads the sun's height as at most 30° for that. Its direction, strength and
shadows stay true, so under a high sun shadows are short. Day towns go in the afternoon belt (§5),
where shadows are long too. (My call: a warm sun everywhere is the simplest way to make the whole
day side golden; the high-sun ground near the point under the sun is left as wild land.)

**The night side is lit by WADIS** (the owner, 2026-11-30). A new light, **WADIS-shine**, shines
from WADIS onto Kindl wherever WADIS is above the horizon:
- one `DirectionalLight3D`, aimed from WADIS's centre at you, beside the sun's light;
- coloured from WADIS's own palette (its sand) times the star's light; *starting:* WADIS's
  `ground_low`, warm orange as in the concepts;
- its strength grows with how much of WADIS's lit half you see (about half, §5), fades in as
  WADIS rises off the horizon, and is only noticed once the sun is down (by day the sun drowns it).
  *Starting:* about half the sun's strength at full, so night is plainly lit but dimmer than day;
- **no shadows** at first (the GTX 960's budget: one shadowed light at a time). If the frame rate
  allows, the builder may hand the one shadow to WADIS-shine while the sun is down;
- it must not light the far bodies (their phases stay the sun's): for example a render layer of
  their own that WADIS-shine's `light_cull_mask` leaves out. *The method is the builder's.*
- **One rule for every moon** (my call): near any moon, while its surface is drawn (out to
  `SURFACE_RADII`, 70 km for Kindl), its planet shines on it this way, fading out with distance
  so the night side does not go dark at once at the hand-over to the far mesh. Kindl is the one
  that matters; WADIS c and others get it for free.

**The dark quarter stays dark**: the sun and WADIS both down, only the night sky and the towns'
own lights (a later design). It may suit somewhere like Krampus's lair; that is the Krampus
design's call.

**The moon will spin later** (the owner, 2026-11-30: "fix for now but we will spin later"). Days
and orbits get a design of their own, for every world, WADIS included. Until then nothing moves.
Nothing here may make that harder: the landing light is fixed only because the sun is.

**Towns will sit in every light.** Until Kindl spins, towns spread round it stand in fixed light:
afternoon, dusk along the terminator, night under WADIS, and dark night, where only their own
Christmas lights show them. Which town goes where is the towns design's call; this one only keeps
valleys for them in every light (§7.1).

## 7. The snow style

A sixth archetype, **`SNOW`**, after `DUNES` in `WorldRecipe.Archetype`. Like DUNES, **the
terrain draw never picks it** (`DRAWN_ARCHETYPES` stays 4, `DRAWN_PALETTES` stays 8), and nothing
rolls it: only a design's tweak gives it. So every existing seed keeps its archetype and palette
(the test that pins today's seeds stays green).

### 7.1 Terrain

All of it lives in `WorldTerrain.height_at` / `ground_at`, as the desert's does. Nothing else
shapes the ground, and the far mesh shows it.

**Revised at Checkpoint B (2026-12-05).** The first build (peaks to about 790 m from ridged noise
under a blob mask) read as random bumps: a tan, spiky burr from orbit, ranges of brown rock. The
owner asked for peaks of about **600 m** and **patterning**: ranges of mountains with flatter
valleys between them, icy lakes, a couple of solitary volcanic mountains. From the second concept
(https://claude.ai/artifact/2U3SXHcf2mmtmUAfQeUXAd; its source is
`docs/concepts/kindl-ranges/index.html` on this branch) they chose **broad ranges and rolling
valley floors**, and asked for **more lakes and small streams: think the Bavarian and Swiss
Alps** (their photos: the Watzmann over Berchtesgaden, Ramsau's church by its river, Weggis on
Lake Lucerne). Bumpy and unrealistic from space is fine; Kindl is not a smooth ball.

What the concepts showed, which shapes the rest:
- **Far things sink fast.** At eye height the horizon is about 150 m away, and a point 2 km off is
  about 290 m below the line of sight; a 640 m cone barely clears the horizon from 2.7 km. Ranges
  stay in view because one rises on each side of every valley.
- **Drifts alone read flat.** At 4 m high and 90 m apart the snow looked like a featureless
  field; even 6 m drifts shade only faintly. Nearby slopes, trees, streams and their banks carry
  the look.
- **Streams need fine ground.** A 14 m stream is a fraction of a coarse chunk's quad: near you the
  finest chunks draw its banks; from far off only its colour can show it.

The shape is the concept's, which the builder ports (`ground()` in its page). Its numbers are
*starting*, and its widths, given there in noise units, are metres here (the concept's noise
rose about 0.00072 per metre at its median):
- **Ranges: long, winding chains.** The range mask is `1 - smoothstep(0, RANGE_WIDTH, |n|)` of a
  2-octave noise at a wave of about 5.6 km, its domain warped about 600 m by a noise at 3 km, so
  ranges follow the noise's zero lines round the moon and the valleys fill the rest.
  *Starting:* `RANGE_WIDTH` 0.46 (the owner's "broad"); about a fifth of the moon is valley floor.
- **Peaks and saddles along a chain:** height `PEAK * vary * m^1.3 * (0.5 + 0.5 * ridge^2)`, with
  `m` the mask, `ridge = 1 - |fbm|` (4 octaves at about 950 m) and `vary` 0.62 to 1.0 (a noise at
  2.2 km). *Starting:* `PEAK` 600 m, the design's `relief` tweak. The ridge's round bowls read as
  cirques; keep them shallow.
- **Rolling valley floors** (the owner chose rolling over flat): about ±14 m at a wave of 520 m,
  fading out up the ranges (times `1 - m`), and ±3 m at 160 m everywhere.
- **Streams:** the zero line of a noise at a wave of about 4.2 km (3 octaves), its domain warped
  about 320 m by a noise at 1.1 km so they meander. They run only on valley floors (fading out as
  the mask rises from 0.03 to 0.2, so a stream starts at the foot of a range) and only where a
  gate noise (3.5 km) lets them, so some valleys have one and some do not. *Starting:* about
  **14 m** wide with banks about 25 m, the water 3 m under the valley floors' datum (the radius);
  within about 250 m of a stream the rolling floor flattens into a flood plain. Streams are
  **frozen** (the owner, 2026-12-05: easier, and fits the theme): their channel is flat `ice`,
  opaque and still, drawn as the sea is (§7.2). You walk on it (§3).
- **Lakes strung on streams:** where a lake noise (1.4 km) is high, a stream widens into a lake up
  to about 350 m across, at the stream's level, frozen (`ice`).
- **Lakes of their own:** *starting* 14, picked by seed on valley floors, 140 to 400 m across and
  at least 1.5 km apart, each at its own level (1.5 m under the lowest ground round its rim, so
  none stands in a pit or on a shelf), frozen (`ice`), with a shore eased over about 110 m.
- **Two solitary volcanoes**, picked by seed on valley floors at least 9 km apart: cones about
  640 m high and 1.5 km in radius (profile `(1 - u)^1.15`), each with a crater 190 m across and
  95 m deep. Dark `basalt` on their slopes, packed snow on their high, gentler ground. No stream
  or lake on them. From the ground they stand out only within about 2 km.
- **Drifts on the low ground:** long, soft, rounded swells along one wind per world (`wind_at`
  returns it for SNOW too), much softer than dunes, never a sharp crest, fading out up the
  slopes and on the flood plains. *Starting point:* about 80 m apart, up to 6 m high, with low
  hummocks of a few metres among them.
- **Room for towns:** *starting point:* at least **12 valley sites** spread round Kindl, counted by
  a probe. A site is gentle (under 8° over 300 m across) and walled (ground at least 150 m higher
  within 600 m of its edge). At least 3 in the afternoon belt, 2 in dusk, 3 under WADIS at night
  and 1 in the dark quarter (§5). Towns like water, as in the owner's photos: the probe also
  reports which sites lie by a stream or lake. The towns design stamps them.
- **Detail by level:** like every archetype, its height must have a mean over a quad
  (`quad_m`), as the dunes' and stairs' do, so coarse chunks and the easing shader draw it without
  shimmer or pops (wadis land spec §8.2, §8.6). A stream's carve averages away on coarse chunks,
  but its colour must still read as an unbroken line from 2 km up and from orbit (the concept
  widens the stream's colour with the quad), without shimmer as chunks change level.
- **Hand-placed features, from stamps** (`TerrainStamp`, the existing FLATTEN, BASIN and MESA in
  `kesdra.json`): the flat landing ground in a valley in the afternoon light (§6a), beside a stream
  or lake, with a forested slope rising close by. The seeded lakes and volcanoes are the
  terrain's own, not stamps. Each flat place is a designed `place` on the moon, so `problems()`
  checks its stamp. *Which other stamps, and where, are the builder's, chosen from renders.*

### 7.2 Colour

A new `SpacePalette.WORLDS` entry, **`snow`** (index 9), given only by the design. Colour comes
from `ground_at` as on every world, so the far mesh, chunks and cover agree:

- `ground_low`: the snow. Creamy, warm-lit white, **held well under full white**, so the warm sun
  makes it read as snow without glare or bloom (raw-as-linear, style guide §2.2: the hex looks
  dimmer than it renders).
- `dust`: the drifts' lee faces, a cool blue-lavender shade.
- `ground_high`: wind-packed snow on high ground, a little greyer.
- `rock`: dark warm grey on faces over about **60°**, where snow does not lie. (35° turned the
  first concepts' mountains brown; 50° still did in the game at Checkpoint B, 2026-12-05.)
- `basalt`: the volcanoes' dark slopes, darker and cooler than `rock`.
- `forest`: a dark green-grey, the colour a forest's ground takes from far off, where single trees
  are no longer drawn (§7.3).
- `ice`: the frozen lakes and streams, a pale grey-teal, opaque, flat facets (as the sea: no transparency, no
  specular).
- `sky_low` / `sky_high`: a pale warm horizon over a soft steel-blue top. *Builder's from renders.*
- `boulder`, `grass` (ice shards' tint), `flake` (falling snow). (`streak`, for blowing snow, was
  removed with it: §7.4.)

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
- **Snow-dusted firs in dense forests** (the owner asked for denser forests, 2026-11-30). The tree:
  a chunky low-poly evergreen built from the idea of the oasis's palms (`OasisLooks.palm`), a
  short trunk and three to five stacked tiers of cones, dark green with a snow-coloured top face on
  each tier, in the snow palette (`fir`, `fir_snow`); a capsule collider each near you.
  - **Superseded in part, 2026-12-11:** the owner asked for taller, darker, more foreboding forests over all
    of Kindl and the Kerzental village in them. The fir became a 15-30 m spruce (seven tiers, a bare trunk,
    trunk-only collision, `fir` 050b07), and a forest belt grows round Kerzental and its track; the sizes,
    reaches (full spruce to 220 m, cones to 500 m, far cones every 16 m to 1.25 km) and numbers here are the
    first build's, the village spec's §5 and Kindl's sheet are as built:
    `docs/superpowers/specs/2026-12-11-kindl-village-design.md`.
  - **Where:** forests by a noise of their own, more on the ranges' lower slopes than on the
    valley floors (*starting:* about a third of the moon), **up to a treeline** (*starting:* about
    350 m over the valley floor, ragged; revised from 400 m with the 600 m peaks), on slopes under
    about 35°, none on rock, on water, within a stream's banks or on a lake's shore. Open
    snowfields are left between them: valley floors and flood plains stay mostly open, town sites
    and every stamp's flat clear, so the forest edges the valleys rather than filling them. *Starting:*
    a tree every 6–7 m inside a forest (the concepts' density).
  - **Three distances**, so a forest reads from eye height to orbit:
    near trees drawn in full (MultiMesh blocks, faded by distance dither like the boulders;
    *starting* to about 650 m);
    far trees as one simple low-poly cone each (*starting* to about 1.8 km, every 10–12 m);
    beyond that the ground itself takes the `forest` colour where the forest is (§7.2).
    *The hand-over from far trees to `forest` ground is the builder's (by chunk level or by
    distance); it must not pop.*
  - **The 80 fps floor rules the counts.** The concepts drew up to 14,000 near and 20,000 far trees;
    on the GTX 960 the builder cuts reach, density or shadows (only near trees cast them) before
    the look.
- `GroundCover.scatter` branches on SNOW as it does on DUNES. The talus rule (`in_talus`) has a
  SNOW form at the feet of steep rock.

### 7.4 Weather

- **Blowing snow:** `BlowingSand`'s streaks in `streak`, along the wind, near the ground, by air
  and altitude as on the desert. Extend `BlowingSand` (or a sibling) to SNOW; do not fork it.
  *Built in Task 14, then removed at the owner's word on 2026-12-10:* "The 'blowing snow' just
  lines moving by does not look good and there's too much between that and the falling snow from
  the sky. So I say we just remove the blowing lines." `BlowingSand` is the desert's alone again;
  falling snow stays as built.
- **Falling snow:** a slow fall of small flakes (`flake`) in a box round the eye, on foot and in
  low flight, thinning out by 60 m up. *Starting point:* the same budget as blowing sand, 160
  quads, faded within 2 m of the eye (style guide §2.6). Particles, `StandardMaterial3D`.
- **Both are in `Universe.EXTERIOR_SPACE` with `local_coords`, never in `HOLDS_SHIFT`** (an
  emitter that never stops; style guide §3.9, *Ground cover*).
- Neither shows inside the cabin.

### 7.5 No new shader

Everything is engine materials, vertex colours, MultiMeshes and particles. The one exterior
shader (`ground_ease.gdshader`) draws the moon's ground unchanged. The middle look (§7.6) is
environment settings, not a shader.

### 7.6 The middle look: Kindl lit like the concept

**What was tested** (2026-12-01, `test/probes/kindl_look.gd` on branch `kindl-look`, throwaway):
one street of a Bavarian village and its square, built from the game's kind of bevelled blocks,
shown in four looks and timed down the street at 1280 × 720 on the GTX 960, vsync off. The street
alone, with no terrain streaming, NPCs, ship or HUD:

| Look | What it adds | fps | over today |
|---|---|---|---|
| today | flat colour, flat ambient, linear tone, screen glow | 191 | — |
| **middle** | sky light, ACES tone, HDR bloom, lit rooms behind windows, light pools (decals), shop spill lights | **135** | +2.2 ms |
| lean | middle + textures (noise albedo, normal, roughness on planar UVs), SSAO very low, volumetric fog, falling snow | 98 | +5.0 ms |
| full | lean + SSAO medium, soft sun shadows (PCSS), MSAA 2x | 78 | +7.6 ms |

Full, piece by piece (ms saved by taking each away, dusk): SSAO 1.95, textures 1.6 (2.2 if
triplanar), MSAA 1.4, soft shadows 1.3, volumetric fog 0.75, falling snow 0.2. Most of what made
the concept warm is the lighting, which is the cheap part; textures show mostly up close. Full is
under the floor on a bare street, and a real Kindl scene costs more than the spike's.

**What Kindl takes** (the owner's choice): the middle look's **environment** wherever you are in
Kindl's air, outside (the chase view and the canopy feed; the cabin keeps its own environment):
- **Light from the sky:** ambient from the sky (`ambient_light_sky_contribution`), blended in with
  the air as the sky itself is (AirMood's `t`), so shade is lit by the sky's colour (blue shade on
  snow, warm light where the sky is warm) instead of one flat ambient colour.
- **Filmic tone:** ACES with an exposure per light (*starting:* 1.0, white 6), so bright snow and
  lamps roll off instead of clipping.
- **HDR bloom:** glow added (additive) above an HDR threshold of 1.0 over levels 1 to 5
  (*starting:* intensity 0.35), so only true lights bloom, softly and wide.
- **Where it switches:** tone mapping cannot blend, so the tone and the glow's mode flip where
  Kindl's air begins (where `AirMood` already flips the fog on), with the exposure there set so
  mid-tones match on both sides; the sky light blends in smoothly after. Every other world, and
  space, keep today's look exactly. *Whether the flip shows, from renders at Checkpoint B; if it
  does, the builder may move it lower or ease the exposure across it.*

**What the towns take later:** the middle look's practical lights: rooms lit behind windows (a
glow material with a room-like falloff), pools of light on the ground under lamps and windows
(emissive decals that skip walls, `normal_fade`), light spilling from shops (unshadowed omni
lights), coloured bulbs that bloom. Those are the Christmas towns design's; that design asks for
the style guide's changes they need (a window shader is a new exterior shader, §3.9).

**Lessons from the test** (for that design and this one):
- Light-pool decals project on every face in their box: posts and walls glowed orange until
  `normal_fade` kept them to the ground.
- Under filmic tone, bright saturated bulbs wash to white: keep their energy near 1.5.
- A metal surface reflects the sky: under a warm horizon a "black iron" post read copper; keep
  iron rough and barely metallic.
- Smooth cobbles glare from a light behind what you look at: keep ground roughness near 0.95.
- Textures on planar UVs in metres cost about a third less than world triplanar.

**Not now, maybe later:** the full look's textures, SSAO, soft shadows and MSAA (about 5.4 ms on
top of middle). If a later frame-budget pass frees the time, textures first (best seen up close,
1.6 ms), and only with the owner's word.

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
  - the moon from orbit, showing both the day side and the WADIS-lit night side; at 2 km; at
    300 m over a valley and along a range; at eye height on the landing ground, in a forest, on
    drifts, under a mountain face, on the frozen lake; WADIS in its sky from the moon;
  - at eye height in a valley site in each of Kindl's four lights (§5): afternoon, dusk, under
    WADIS at night, and in the dark quarter.
- **A trip probe** (`test/probes/`): flies the starter on assist from the ground under the moon to
  its surface and reports the time. Target about 5 min. Also from Wadoo's pad.
- **A lap probe:** flies the moon's equator at 100 m and reports the time. Target about 10 min.
- **Frame rate, 80 fps floor at 1280×720 on the GTX 960** (lowered from 120 by the owner on 2026-11-16): seated on the
  moon's landing ground (WADIS's surface is up too, §2); on foot in falling snow in the densest
  forest; flown low at the limit along a forested valley and over a range; on the night side
  under WADIS-shine; across the gap at peak speed; at Wadoo's pad with the moon in the sky.
  Another session's Godot skews readings: check `tasklist` first.
- **Tests:**
  - the design pins `p3.m1` where §5 says, and `p3.m2` and every other body where they were;
  - `SystemDesign.problems` is empty for `kesdra.json`, and reports a pinned moon that breaks a
    moon rule;
  - today's seeds keep their archetypes and palettes; SNOW is never drawn;
  - the speed limit: 120 at every well's edge, climbing outside wells only inside a
    neighbourhood, 120 outside;
  - `test_visual_style_rules.gd` with the new palette entries; `test_floating_origin_scene.gd`
    with the moon's cover and weather loaded;
  - the far moon is not fogged through air;
  - on SNOW the sun's colour is the same at 30° up and at 80° up; on other worlds it is not;
  - WADIS-shine is off where WADIS is below the horizon and on (by the sun's light down) under it,
    and leaves the far bodies unlit;
  - Kindl's valley sites, by the probe (§7.1);
  - in Kindl's air the outside takes the middle look (sky light, ACES, HDR bloom); in space and on
    every other world the outside's environment is today's, value for value (§7.6).
  Run only the covering test files; ask the owner before a full-suite run.

## 11. Checkpoints

Built in three parts, each ending with renders for the owner:

- **A. Placement, air and the trip:** the pin, radius, gravity, thick air (on a drawn archetype
  for now), the far body through haze, the faster gap. Renders of the moon from Wadoo, the trip
  and lap times, frame rates.
- **B. The snow land and its light:** the SNOW archetype (ranges, valleys, streams, lakes,
  volcanoes, drifts), the palette,
  the stamps, the golden day sun, WADIS-shine and the middle look (§7.6). Renders from orbit to
  eye height in every light, and either side of the look's switch on the way down; the owner
  picks the peak height and approves the colours and the look.
- **C. Cover and weather:** capped stones, ice shards, the forests, blowing and falling snow, then
  docs.

### 11.1 Checkpoint C, 2026-12-06 (owner)

1. **Kindl's air, look D** (`babf7bf`). The owner held the forest and snow calls until the air read as air, and then
   chose D: haze to Kindl's scale (`KINDL_HAZE` 10, ten times the fog per metre), a low mist (`KINDL_MIST` 2.5,
   thinning by `KINDL_MIST_TOP` 120 m), a twilight sky (the air overhead stays sunlit after your sunset:
   `TWILIGHT_DIP` 0.29, `TWILIGHT_LATE` 0.15, `TWILIGHT_DUSK_BAND` 0.55; the sun's own halo and scatter keep the true
   day) and soft shade (`KINDL_SOFT_SHADE` 1.8). "Not a huge difference but an improvement; we can think about other
   options later." Volumetric fog was tried and dropped: murky.
2. **Distant ground is smooth-lit, on every world design from now on; near ground stays flat-shaded** (the owner:
   "we don't want faceted, prefer smooth; that should be kept for all designs going forward"). Built for SNOW in
   `0576817` (`TerrainChunkData.SMOOTH_FROM_QUAD`, smooth lighting normals on coarse chunks, the ease blends to the
   parent's light; colour still one per triangle). WADIS and the other archetypes are still faceted afar: a later
   change. This changed a rule in the style guide's §3.9 (the ground shader no longer draws "the given flat normals").
3. **Forests from afar are dark bands** on the ranges' lower slopes (`9559ab3`, `cee74a7`, `e67e878`): far chunks and
   the far mesh blend forest per vertex (soft edges), forest key `0e1812`, one switch at about 2 km
   (`FOREST_AFAR_QUAD` (45, 85)), ice, rock and stamps never tinted; the firs and the forest ground agree where they
   hand over. "Keep as is."
4. **The stripes under a low sun** were the faceted far slopes, not shadows; item 2 fixed them.
5. **Falling snow is 400 flakes** (§7.4 and the plan said 160; 160 looked empty). The flakes' density and colour are
   the owner's to tune in a separate session.
6. **The dotted column** sometimes seen through WADIS's disc from Kindl is the system's asteroid belt seen edge-on, not
   a bug.
7. **No blowing snow** (the owner, 2026-12-10, after Checkpoint C): the blowing lines were removed, as they did not
   look good and crowded the falling snow (§7.4). `BlowingSand` blows on deserts only; falling snow is unchanged.

Frame rates on the GTX 960 after the last of these changes (`kindl_trip.gd`, `kindl_render.gd`, one Godot on a quiet GPU):
seated on the landing ground and in the firs 103 to 125 fps; flown at the assist's limit about 100 m over the highest
ground, the valley 103, the range 81.5 (the thinnest route, a sub-80 reading is re-run alone), the night side 98 and a
forested valley 98. Before look D and the smooth far ground the seated readings ran 105 to 184 and the trip and lap legs
86 to 97.

After the final review's fix wave (2026-12-10: cover and root jobs reuse their terrains, far chunks keep each point's
forest ground from its height, no blowing snow), one Godot on the GTX 960: the range route alone 85.7, 87.3 and 81.1
(the same code before the wave, five runs: 49.2, 66.7, 81.8, 81.7, 86.2; the first two with the machine busy, so the
wave's gain is inside the spread); the trip from under Kindl 379 s, 90.1 fps at the least, its crossings' worst frame
15.5 ms out of WADIS's well and 17.4 ms into Kindl's (a first run, 91.7 and an 89.7 ms GPU frame on the way in, did
not repeat); back 373 s, 112.8 fps, crossings 32.6 ms (a first run's 69 fps with GPU-side hitches did not repeat, and
the code before the wave read 84); seated on Wadoo's pad with Kindl in the sky, 125 fps.

## 12. Documents to update in the same branch

- `docs/design/visual-style.md` §3.9: *The snow* (with the golden sun, WADIS-shine and the
  forests), the far body through air, with what the owner approves; *Kindl's light* (the middle
  look's environment, §7.6), and §7 records the look test: full photoreal liked but too costly,
  middle chosen (2026-12-01).
- `CLAUDE.md`'s palette line, if the snow palette needs naming there (it lives in `SpacePalette`,
  which is already named).
- The world-scale and system-skeleton specs' moon rules: a moon may be pinned.
- No ship or NPC skill changes: the trip uses the existing flight model, and the moon has no NPCs.

## 13. Left to the builder

Every number marked *starting point* or *from renders*; the pin's file format; how the far
body's sky wash is computed; whether ice shards are solid; which extra stamps make the moon
interesting to fly over; how WADIS-shine leaves the far bodies out, and whether it may take the
shadow at night; where far trees hand over to `forest` ground.

## 14. The designer's calls

For the owner to check while reading:

1. The moon replaces `p3.m1` and keeps its id.
2. Pinned at about 50° up from Wadoo, away from the sun, 180 km out: about 6° across, 60% lit.
3. Radius 7.0 km, gravity 3.0 m/s².
4. The faster gap applies in every planet's neighbourhood, not only WADIS's.
5. Far bodies seen through air are washed by the sky instead of fogged out, which also makes the
   other moon and planets faintly visible.
6. The snow is held well under white so the warm, dim look holds.
7. A frozen lake and the landing ground, in one valley in afternoon light (§6a), as the first
   stamps.
8. While you are inside a world's well, every other world is drawn by its far mesh (§8).
9. The faster gap drops back to 120 at well edges, rock fields and the neighbourhood's edge (§9).
10. Capped stones turn only about their up axis (§7.3).
11. Snow-dusted firs as part of the cover, for the Christmas feel (§7.3); since 2026-11-30 in
    dense forests, at the owner's word.

Added 2026-11-30 with the concepts:

12. The pin stays, so WADIS is about half lit from Kindl (not nearly full, as the concepts showed),
    and Kindl about 60% lit from Wadoo (§5).
13. On a snow world the sun keeps its 30° warmth at any height: the whole day side is golden (§6a).
14. WADIS-shine is a light for every moon under its planet, without shadows at first (§6a).
15. The dark quarter is left dark (§6a).
16. *(Superseded by 22.)* Peaks about 800 m over narrow valleys.
17. *(Superseded by 26.)* Rock only on faces over about 50°.

Added 2026-12-01 with the look test:

18. The middle look on Kindl is its environment only (sky light, filmic tone, HDR bloom); its
    practical lights wait for the towns, which have the windows and lamps (§7.6).
19. Only Kindl, not every world in air: WADIS and space keep today's look until the owner says
    otherwise (§7.6).
20. Tone and glow flip where Kindl's air begins, with the exposure matched there (§7.6).
21. Falling snow (§7.4) stays: it is in the full look and costs 0.2 ms.

Added 2026-12-05 at Checkpoint B, with the second concept:

22. Peaks about 600 m on broad, winding ranges, with rolling valley floors (the owner's words and
    picks; §7.1).
23. Streams are frozen like the lakes (the owner's pick, 2026-12-05, over the concept's open
    water).
24. The lakes (about 14 by seed, plus those strung on streams) and the two volcanoes are the
    terrain's own, picked by seed, not stamps; only the landing is stamped.
25. Streams and lakes are flat ground you walk on, no water surface of their own (§3).
26. Rock only on faces over about 60°, so the ranges read white (§7.2).
27. Forests favour the ranges' lower slopes over the valley floors, about a third of the moon,
    treeline about 350 m (§7.3).
