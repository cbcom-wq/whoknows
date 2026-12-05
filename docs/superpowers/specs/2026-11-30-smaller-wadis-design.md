# A smaller WADIS, with mountains at Wadoo's door

**Date:** 2026-11-30
**Status:** approved by the owner 2026-11-30
**Builds on:**
- `docs/superpowers/specs/2026-11-19-wadis-land-design.md`, the WADIS land design, all merged as
  16cb01f. It is called *the land design* below, and its section numbers are written §L5.2 and so on.
- `docs/design/visual-style.md`, which is binding.
- `docs/superpowers/specs/2026-11-27-overseers-on-wadis-design.md`, on branch `overseers`, which is
  still being designed in another session. Its §6.7 describes the lab.

## 1. Why

The owner flew 32 km out from Wadoo on main and saw almost nothing: no mountain, no green canyon, no
oasis. Measured on 2026-11-30:

- WADIS has a radius of 55 km and 37,500 km² of surface. Going once around at 195 m/s takes about 30
  minutes.
- From Wadoo:
  - the nearest range's spine is 14.6 km away, and the other two ranges are 32 and 104 km away;
  - the nearest canyon and its groves are 38 km away;
  - the 6 wild oases are 24–82 km away;
  - for 10 km in every direction there is only dunes.
- The world curves sharply. From eye height, a 2 km peak 14.6 km away is almost all below the horizon
  (render `land_wadoo_pad_1.6m`).

The owner's ruling: **"such a huge empty desert planet it takes a long time just to fly around is not
fun."** WADIS should be about a quarter of its land, with most of the desolate desert cut out. Big
deserts stay, because Wadoo's style needs them. Mountains become the main feature: more of them,
larger, with valleys between. One mountain stands about a 10-minute walk from Wadoo, because the story
puts the Overseers' lab there: *"there will be a type of lab that creates a monster there."*

## 2. Goals, non-goals, anti-goals

**Goals**
- WADIS is **half as wide**: a radius of 27.5 km and a quarter of the surface. Once around takes about
  15 minutes.
- **Mountain country is the feature.** Ranges are more numerous and larger. They stand side by side in
  groups with valleys between them, foothills at their feet, spurs off their spines and passes where
  the spines dip. The land should read as real landforms in the game's chunky, flat-coloured style.
- **Wadoo's mountain** rises about 2.4 km from the town, a 10-minute walk at 4 m/s. It fills the
  town's skyline.
- **The lab's canyon** cuts into Wadoo's mountain. It is hidden from the town and reachable on foot. It
  leaves a place in its wall for the lab, which the Overseers design builds.
- **Filled near home:** the lab's canyon (green-floored, like every canyon) and a wild oasis within
  about 5 km of Wadoo, about 10 wild oases on the planet, and a big dune sea kept around the town.
- **Wadoo looks exactly as it does today:** its pool, ledge, courts, town, people and the dunes of its
  kept disc.

**Non-goals**
- The lab itself: its rooms, look, doors and fight belong to the Overseers design and its story phase.
- Turning the planet so the night side moves (the owner will handle it later).
- Other worlds. The dials and pins are general, but only WADIS's numbers change.
- New palette keys, new shaders or new kinds of ground beyond what the land design made.

**Anti-goals**
- A miniature of today's map (every feature shrunk with it). The empty stretches would stay the same
  share of the planet.
- Mountains that read as noise: bumpy ground with no spines, valleys or passes.
- Drifting toward realism in *look*: procedural rock detail, photographic colour, bright light (style
  guide §7). "Realistic" here means real landforms, not a real-looking render.
- Anything that moves or reshapes Wadoo, or puts the mountain inside its kept ground.
- Dropping under the frame-rate floor: 80 fps at 1280×720 on the GTX 960.

## 3. Approaches (the owner picked C, 2026-11-30)

| | What | Trade-off |
|---|---|---|
| A. Just shrink | Radius 27.5 km; halve the two distances pinned to Wadoo | Cheapest; the same counts become four times as dense, but nothing promises a feature near home |
| B. Shrink everything together | Halve every feature's size too | Today's map in miniature; the empty share does not drop. Rejected |
| **C. Shrink and fill** | A, plus pinned features near Wadoo, more oases, and (added by the owner) more and larger ranges with valleys and Wadoo's mountain | Most work; makes home worth flying out from |

## 4. Decisions

| Decision | Who | Date |
|---|---|---|
| WADIS half across: radius 27.5 km, a quarter of the land | owner | 2026-11-30 |
| Approach C, shrink and fill | owner | 2026-11-30 |
| Mountain ranges more numerous and larger, with valleys between; realistic landforms | owner | 2026-11-30 |
| A mountain about a 10-minute walk from Wadoo; the Overseers' lab is there | owner | 2026-11-30 |
| 40% of WADIS stays open desert (mountains 35%) | owner | 2026-11-30 |
| "Realistic" read as landforms in the style guide's look, not a realistic render | *my call*, stated to the owner | 2026-11-30 |
| The numbers in §5–§7 (counts, shares, heights, distances) | *my proposals*, to tune from renders at the checkpoints | 2026-11-30 |

## 5. The size

- `kesdra.json`'s WADIS tweak sets `"radius": 27500`. Today the radius is rolled from the seed, and
  `SystemDesign` already accepts a tweak.
- **Gravity, air and orbit stay as they are.** Surface gravity is rolled apart from the radius. The
  air's thickness, the haze band (200 m–3 km) and the low speed limit (70 m/s under 50 m) are all in
  metres over the ground.
- **The plan already fits any radius.** Its grid is a fixed number of cells per face, so a cell's edge
  halves to about 670 m. Its shares are of the surface, and its shapes are sized in metres.
  - Check every *cell-counted* rule for what halving the cell does. Examples are `KEEP_CLEAR_CELLS`,
    `PLATEAU_INLAND_CELLS`, `PLATEAU_EDGE_CELLS` and the sea's bay depth.
  - Rules meant in metres move to metres. Rules meant in cells stay, and say so.
- **The peak cap:** `PlanDials.PEAK_RADIUS_SHARE` 0.04 would hold peaks to 1,100 m on a 27.5 km
  world. It caps only *rolled* peaks. A design's pinned `peak` is kept as written. Say so in the code,
  and test it.
- **The streaming quadtree:**
  - The chunk sizes come from the radius, so the same depth is finer on a smaller world.
  - Pick the depths so the finest ground is no finer than today's, and the far ground is no coarser.
  - Measure with `stream_probe` (§9).
- **Saves:**
  - `WorldRecipe.GENERATOR_VERSION` goes from 4 to 5.
  - A save from version 4 on or over WADIS restarts at Wadoo's pad with its ship landed there, because
    its stored places no longer stand on WADIS's ground (*my call*).
  - Saves on other worlds and in space load as they are.

## 6. Mountain country

**WADIS's dials** (in `kesdra.json`; *my proposals*, tuned at Checkpoint 1):

| Dial | Today | New | Why |
|---|---|---|---|
| `mountains` | 0.10 | **0.35** | Mountains are the feature: about 3,300 km², so each group of 2–3 ranges is about 1,100 km², as broad as one of today's ranges and taller (owner: 40% desert, 2026-11-30) |
| `ranges` | 3 | **6** | More ranges, in groups |
| `peak` | 2000 | **3000** | Larger. A 3 km peak shows over the curve from 12.8 km at eye height |
| `plateaus` | 0.20 | **0.10** | Sea 0.15 + mountains 0.35 + plateaus 0.10 leaves 0.40 open desert |
| `open` (new) | – | **0.40** | The owner's share of open desert (2026-11-30). `PlanDials.OPEN_LEAST` (0.5) stays the default; a design may pin a lower `open`, which the normaliser keeps instead of 0.5. Valleys and foothills count as open ground |
| `sea` | 0.15 | 0.15 | Unchanged. It is a quarter of today's area |
| `canyons` | 4 | 4 | Plus the lab's canyon, which has its own pin and rules (§7) |
| `oases` | 6 | **10** | One within about 5 km of Wadoo |
| `buttes` | 5.0 | 5.0 | Per 1,000 km² of open desert, so about 23 on the smaller world |

**Ranges stand in groups with valleys between** (new in the plan):
- **Grouping:** the 6 ranges form **2 or 3 mountain countries**. Each holds 2 or 3 ranges running
  roughly side by side.
  - Their spines are about **2.2–3 half-widths apart**, so the flanks of neighbours meet low, or leave
    a strip of open ground.
  - Their headings differ by at most about 25°, so the valleys converge and widen like real ones,
    rather than running ruler-straight.
- **Valleys:** the ground between two ranges of a group.
  - The floor is about 0.5–3 km wide, and lies where the flanks meet.
  - The floor is `plains` or `dunes` ground at the group's base, with the land design's talus at the
    flanks' feet. It is never the plateau's flat top.
  - A canyon may run along a valley, and canyons prefer to (`CANYON_FROM_RANGE` already starts them
    near ranges).
- **Spurs:** short side ridges off a spine, about every 2–5 km.
  - Each is 1–3 km long and about 0.3–0.6 of the spine's height where it leaves it, falling to the
    foothills.
  - Between spurs, the flank is cut into side valleys, so a flank reads as ridges and hollows, not one
    smooth ramp.
- **Passes:** each range's spine dips to about 0.4–0.6 of its height in one or two places. A pass
  between two ranges of a group lines up across the valley, so a path through the mountains exists.
- **Foothills:** a band of low hills, about 1–3 km wide, outside each group's outer flanks. They stand
  up to about 15% of the nearest spine's height and ease into the open ground. Mountains no longer rise
  straight out of the dunes.
- **Look:** the land design's ground keys and talus only (style guide §3.9 and the land section). The
  shapes come from the plan's height field, never from surface noise detail. Faceted, chunky, flat
  colour.
- **Seas and ranges:** the land design's rule that one range runs inland from the coast stays. Cliffs
  where a range meets the sea stay too.

## 7. Wadoo's mountain and the lab's canyon

**Wadoo stays where it is** (lat -2.16, lon -171.97). The mountain comes to it.

- **The kept disc:**
  - It shrinks its blend from 1500 m to about **400 m**, so the mountain's foot can stand about 2.4 km
    from the town.
  - Its radius stays **2000 m**, holding Wadoo's dunes as they are.
  - Nothing the plan places comes within radius + blend, as before (§L5.6), except Wadoo's mountain's
    flank from 2.4 km and the lab's canyon (below).
- **A new pin, `pins.mountain`:** `{"place": "oasis", "foot": 2400, "toward": <bearing or null>}`.
  - It replaces today's `pins.range` (within 15 km).
  - **The mountain proper begins `foot` metres from Wadoo's middle** (*my call*, reading the owner's "a
    10-minute walk to a mountain"):
    - The range's own flank starts rising there: about **2.0–3.0 km**, a 10-minute walk at 4 m/s.
    - On the side facing Wadoo, this range has **no foothill band**. Its flank rises straight out of the
      dunes, like an escarpment.
    - Its nearest spine stands one half-width beyond the foot. With a half-width of 4–5 km, that is
      about **6–8 km** from Wadoo, so a 2.5–3 km summit stands about 20–25° above the town's horizon.
  - The pin overrides the plan's clearance rule for this range alone. Today that rule is the kept
    disc's radius and blend, plus a half-width, plus `KEEP_CLEAR_CELLS`.
  - `toward` picks the side. Leave it null and the plan chooses one that keeps the sea and the dune
    sea in view the other way (*my call*: the pad's view should still look out over open dunes).
- **The lab's canyon:** a new pin, `pins.lab_canyon: {"place": "oasis", "within": 5000}`.
  - **It is a canyon of its own, besides the `canyons` dial's**, with its own rules (*my call*):
    - It is exempt from `CANYON_KEEP_CLEAR` (4 km past the kept disc), and from the main canyons' rules
      that they open on a beach, start in plateau country and reach a least length.
    - It takes no branches.
    - It is drawn by its own search (head pinned, path chosen among a few hundred candidate bearings).
      It is not drawn by the main canyons' seeded tries.
  - **Its head** is cut into the flank of Wadoo's mountain, between two spurs or into a fold of the
    flank. The head point, where the canyon starts, is within `within` metres of Wadoo's middle. With
    the foot at 2.4 km, the head sits 0.6–2.6 km up a flank that already stands hundreds of metres, so
    walls of 40 m and more are there to cut.
  - **Its floor** falls from the head at no more than the walkable slope below. It is wide enough for
    the lab's site (60 m beside the wall).
  - **Its mouth:**
    - it runs out to a dry basin (`mouth` &"basin") on the dunes, or along the mountain's foot;
    - it does not reach the sea, or open toward the town within sight of the pad.
  - **Groves:** `canyon_grove.gd` must handle a canyon with no beach.
  - **Hidden from Wadoo** (*my call* for the test):
    - **Eye:** 1.6 m over the ground at Wadoo's pad.
    - **What blocks:** ground only, meaning the plan's heights with Wadoo's stamps. Not palms,
      buildings or boulders.
    - **Test:** sample the floor's centreline every 25 m for its first 1 km from the head. No sample, at
      1 m over the floor, may be in line of sight. A spur, a fold or a bend stands between.
  - **Reachable on foot** (*my call* for the test):
    - **Route:** a path over `height_at` on a 10 m grid runs from the kept disc's edge to the lab's
      site.
    - **Steepness:** no step is steeper than **30°**. The avatar's `CharacterBody3D` stops at 45°;
      30° keeps the walk comfortable.
    - **What it may not cross:** a canyon wall's 60 m terraces, or a sheer face.
    - **Length:** no more than 2.5× the straight line, so the walk stays about 10–15 minutes.
    - It may climb the flank and drop in over a saddle, or enter by the mouth.

**When the pins near Wadoo collide** (*my call*). The rules hold in this order: a later rule gives way
to an earlier one, and each give is reported, not failed.
1. Wadoo's kept disc, untouched.
2. Wadoo's mountain's foot at 2.0–3.0 km.
3. The lab's canyon: its head within 5 km, hidden, walkable.
4. The near oasis within 5 km, or the best within 8 km.
5. A dune sea at least 4 km deep away from the mountain. It may shrink to 3 km.
6. The sea's shore 10–20 km off. It may stretch to 25 km, and may lie on any side.
7. The land design's rule that one range runs inland from the coast. It may be any range, Wadoo's
   included, and may be dropped on WADIS if nothing fits.
  - **Its floor is green**, as every canyon's (§L9.1). It has groves, but none within 400 m of the
    lab's site, so the lab's ground stays bare rock and sand.
- **The lab's site:** the plan records `lab_site` on WADIS, a `PlanSite` of a new kind `LAB`.
  - **Where:** a stretch of the canyon's wall near its head, at least 60 m long, with its walls at least
    40 m high.
  - **Above it:** open sky over a circle at least 60 m across beside the wall, room for the landing well
    of a 45 × 14 × 10 m ship.
  - **Kept clear:** nothing the plan or a place puts down (palms, ruins, boulders, a wild oasis) comes
    within 100 m of it.
  - This design makes only the ground and the empty site. The Overseers design places the lab there,
    sunk into that wall.
- **Owner's note for the Overseers design** (another session, branch `overseers`):
  - Its §9 says the lab is rendered in "one of WADIS's real canyons".
  - Once this design merges, the lab's canyon is `PlanSite.Kind.LAB` near Wadoo.
  - The owner decides when that spec changes. This design does not touch that branch.

## 8. Filling the rest

- **A wild oasis near home:** `pins.oasis: {"place": "oasis", "within": 5000}`. One wild oasis's
  middle lies within 5 km of Wadoo, outside the kept disc and the mountain's foothills, on dunes or
  plains. If no good site lies within 5 km, take the best within 8 km and report it.
- **The dune sea around Wadoo:** the plan's dunes keep a dune sea round the kept disc on the sides
  away from the mountain. It is at least 4 km deep, so flying out the other way still crosses big
  desert first.
- **The sea:** the pin `sea_shore` goes from 20–40 km to **10–20 km** of Wadoo.
- **Wild oases (10) and groves:** made as in §L9. Their counts and spacing follow the plan. With a
  quarter of the area, they lie on average about 4× closer together.

## 9. Verification and budgets

- **Tests (headless; run only the files the change touches):**
  - **`test_terrain_golden.gd` keeps passing:** Wadoo's kept ground stays the same to the bit, in
    metres east and north of the place and metres over the radius.
    - Today's `_desert_height` reads some noise by direction and some by metres, so a new radius moves
      it.
    - The kept disc evaluates its base ground as it does today, in a frame that holds today's metres.
      The builder picks how.
    - If bit-for-bit proves impossible, ask the owner before loosening it. Never re-make the golden on
      your own.
    - **It did prove impossible (2026-12-01).** The stored golden directions are 32-bit, so the round
      trip through metres misses them by up to 0.32 mm. **The owner chose B:**
      - the kept ground equals an untweaked WADIS **exactly** at the same metres offset;
      - it is **within 1 mm** of the stored golden numbers.
  - The plan: WADIS's radius is 27.5 km. The checks are:
    - its six ranges form groups;
    - neighbour spines in a group stand 2.2–3 half-widths apart;
    - each range has at least one pass, and a group's passes line up within 2 km across its valley;
    - spurs stand on every range;
    - foothills ring every group.
  - Wadoo's mountain: the nearest foothill is 2.0–3.0 km from Wadoo's middle, and the nearest spine
    6–10 km. The kept disc is untouched inside 2 km.
  - The lab's canyon:
    - its head is within 5 km;
    - its floor near the head cannot be seen from the pad;
    - a walkable route reaches it;
    - the `LAB` site meets §7's wall, sky and keep-clear sizes;
    - the same seed always gives the same site.
  - The near oasis is within 5 km, or 8 km reported.
  - Old saves: a version-4 save on WADIS restarts at Wadoo's pad.
  - `test_world_plan.gd`, `test_world_terrain.gd`, `test_system_design.gd`, `test_wild_oasis.gd`,
    `test_canyon_grove.gd`, `test_landing_save.gd`, `test_spawn_spot.gd`, `test_place_contacts.gd`,
    `test_floating_origin_scene.gd` and `test_visual_style_rules.gd` stay green, with their numbers
    updated where they pin today's size.
- **Renders, shown to the owner** (non-headless, 1280×720):
  - **From Wadoo's pad, at eye height:** toward the mountain, and the other way over the dunes.
  - **The walk:** stills every 500 m from the pad to the foothills, then at the lab canyon's head,
    looking at the lab's wall.
  - **Mountain country from 2 km up:** a group with its valley, a pass, and spurs on a flank.
  - **A valley floor at eye height:** looking along it.
  - **The planet from 3 radii,** and from low orbit over Wadoo.
  - **The near oasis** from 300 m and on foot.
- **Frame rate:**
  - at least 80 fps in every render;
  - `stream_probe` on its routes, plus a new low route along a valley and over a pass;
  - `landing_play`, `descent_render` and `fleet_play` pass;
  - the build of the plan stays under the land design's 800 ms limit.
- **Known problems that are not this design's to fix:**
  - `desert_render`'s boulder-landing hang;
  - `world_probe`'s exit crash;
  - `test_a_desert_looks_sandy_from_afar`, which may change with the size;
  - the frame-rate dips to about 54 fps in some `land_render` views on 2026-11-30, not yet explained.
  - If any of these block a check, report it.

## 10. Phases and checkpoints

1. **The size and the mountains:**
   - radius, dials, cell rules, peak cap, groups, valleys, spurs, passes, foothills, Wadoo's mountain;
   - Wadoo's golden test;
   - then **Checkpoint 1**: renders of the mountains, Wadoo's skyline and the planet.
2. **The lab's canyon and the near oasis:**
   - the pins, the `LAB` site, hidden-from-the-pad and walkable;
   - then **Checkpoint 2**: the walk and the lab canyon's renders.
3. **Streaming and saves:**
   - quadtree depths, `stream_probe`, generator version 5 and old saves;
   - then **Checkpoint 3**: the numbers.
4. **Docs and skills:**
   - the land design (a pointer at §L5.3, §L5.6 and §L12 to this design);
   - the style guide's WADIS land section (§2.6 frame rates, the new landforms);
   - `building-a-ship` (Wadoo's landing, the size) and `building-an-npc` (the walk to the mountain), in
     the same branch.

The work is on branch `wadis-small`, in worktree `D:/git/whoknows-wadis-small`. It merges and pushes
only on the owner's word.

## 11. Left to the builder

- **How groups, spurs, passes and foothills are drawn.** They are 1–5 plan cells across, too fine for
  the plan's corner fields. So they are **analytic shapes**, as `PlanShapes.ridge_m` and the buttes
  are, listed near the cells they touch. `PLAN_DEPTH` stays 6 (*my call*: a depth of 7 would quadruple
  the map against the 800 ms build limit).
- **Retuning the mountain's look constants.** `MOUNTAIN_ROUGH_MOST`, `MOUNTAIN_WAVE`, `SPINE_CREST`,
  talus and `CANYON_RIM_LOOKS` were tuned for 2 km peaks. They may be retuned for 3 km peaks and
  steeper flanks, within the style guide and the land design's tests.
- How Wadoo's kept ground keeps today's metres under a new radius.
- The streaming depths.
- The exact numbers in §6–§8, tuned from renders. Every change from them goes in the report.
- Whether the old `pins.range` reader stays for other worlds, or is replaced.
