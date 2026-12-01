# A Smaller WADIS Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Shrink WADIS to half across (radius 27.5 km). Make mountain country its feature. Raise a mountain with the lab's canyon about a 10-minute walk from Wadoo. Keep Wadoo exactly as it is.

**Architecture:** The plan (`WorldPlan`) already lays out any radius from dials and pins. This work:
- adds a radius tweak and a kept-ground frame, so Wadoo's ground survives the new size;
- adds an `open` dial;
- groups ranges, and gives them passes, analytic spurs and foothills;
- adds three pins near Wadoo (`mountain`, `lab_canyon`, `oasis`) and a `LAB` site;
- adds a save migration.

Every number is a starting value, tuned from renders at the checkpoints.

**Tech Stack:** Godot 4.5.1 mono, GDScript, GUT. Run tests with `.\run_tests.ps1 '-gselect=<file>'` from `who-knows/`. Render probes run non-headless with `--resolution 1280x720`.

**Spec:** `docs/superpowers/specs/2026-11-30-smaller-wadis-design.md`, below called *the design*. It builds on `docs/superpowers/specs/2026-11-19-wadis-land-design.md`, below called *the land design* (§L…).

## Global Constraints

- WADIS radius **27500 m**; Wadoo stays at lat -2.16, lon -171.97.
- **Wadoo looks exactly as it does today.** `test_terrain_golden.gd`'s Wadoo ground is checked two ways (the owner's choice B, 2026-12-01):
  - **exactly:** `height_at` at a point equals what an untweaked WADIS gives at the same metres east and north through the kept frame;
  - **within 1 mm** of the stored golden numbers. Bit-for-bit against them is impossible: the stored directions are 32-bit, so the round trip through metres misses by up to 0.32 mm.

  **Never re-make `terrain_golden.json`.**
- Kept disc: radius **2000 m**, blend **400 m**.
- Dials for WADIS:

  | Dial | Value |
  |---|---|
  | `sea` | 0.15 |
  | `seas` | 1 |
  | `mountains` | 0.35 |
  | `ranges` | 6 |
  | `peak` | 3000 |
  | `plateaus` | 0.10 |
  | `canyons` | 4, plus the lab's canyon |
  | `oases` | 10 |
  | `buttes` | 5.0 |
  | `open` | 0.40 |

- Pins:

  | Pin | Value |
  |---|---|
  | `sea_shore` | within [10000, 20000] |
  | `mountain` | foot 2400 (2.0–3.0 km); spine 6–8 km |
  | `lab_canyon` | within 5000 |
  | `oasis` | within 5000, else the best within 8000, reported |

- The lab's site:
  - a wall at least **60 m** long and **40 m** high;
  - open sky over a **60 m** circle beside it;
  - nothing placed within **100 m**;
  - no grove within **400 m**.
- Hidden: eye **1.6 m** over the pad. The floor's centreline is sampled every **25 m** for **1 km** from the head, at 1 m over the floor. Only ground blocks the view.
- Walkable: a **10 m** grid; no step steeper than **30°**; no canyon terrace or sheer face crossed; at most **2.5×** the straight line.
- Give-way order near Wadoo:
  1. the kept disc;
  2. the mountain's foot;
  3. the lab's canyon;
  4. the near oasis;
  5. the dune sea at ≥4 km, shrinking to 3 km;
  6. the sea at 10–20 km, stretching to 25 km;
  7. the coastal range rule.

  Each give is **reported, not failed**.
- `PLAN_DEPTH` stays **6**. The plan builds in under **800 ms** (the land design's limit).
- Frame-rate floor: **80 fps** at 1280×720 on the GTX 960.
- The style guide (`docs/design/visual-style.md`) is binding:
  - the land design's ground keys only;
  - no new palette keys or shaders;
  - shapes come from the height field, never from surface noise detail.
- **Floating origin** (CLAUDE.md): anything outside the ship joins `Universe.EXTERIOR_SPACE` or listens to `Universe.shifted`.
- **Never** put `#` comments inside `.tscn`/`.tres` blocks.
- Commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Work in `D:/git/whoknows-wadis-small` on branch `wadis-small`. Never merge or push; that is the owner's word.
- **One Godot at a time.** Run each probe in the background under a watchdog that kills it when its log stops growing for 5 minutes.
- Targeted tests only, one file per run.
- Known failures that are not this plan's to fix:
  - `test_world_terrain`'s `test_a_desert_looks_sandy_from_afar`;
  - `desert_render`'s boulder-landing hang;
  - `world_probe`'s exit crash;
  - wadoo_play's 3 hall checks;
  - stream_probe `canyon assist_off`'s fps_min.

## Review Focus

1. **A new game, or a game loaded at Wadoo, puts the starter on the pad.** It must not sit inside a mountain, and its spawn spot must still be on the kept ground. Pinned in Task 7 (`test_spawn_spot.gd` with Wadoo's mountain in place).
2. **No valley floor or foothill dips under the sea's level** and floods as a lake inland, cut off from the sea. Pinned in Task 6.
3. **A wild oasis, grove, butte or ruin can land on a steep flank or inside the lab's clear zone.** Pinned in Tasks 6 and 10.
4. **An old save landed somewhere on WADIS other than Wadoo loads into rock or mid-air.** Pinned in Task 13.
5. **Low flight along a valley or over a pass outruns the streaming or drops under 80 fps** on the new steeper ground. Pinned in Task 14 (new stream_probe route).

---

## Part 1: the size and the mountains

### Task 1: WADIS at 27.5 km, with Wadoo's ground kept

**Files:**
- Modify: `who-knows/data/systems/kesdra.json` (WADIS `tweak`, `keep` blend, `pins`)
- Modify: `who-knows/src/world/world_recipe.gd`, `who-knows/src/world/system_design.gd` (`apply_to`)
- Modify: `who-knows/src/world/world_terrain.gd` (the kept disc's base ground)
- Modify: `who-knows/test/unit/test_terrain_golden.gd` (sample placement only)
- Test: `test_terrain_golden.gd`, `test_system_design.gd`, `test_world_recipe.gd`

**Interfaces:**
- Produces:
  - `WorldRecipe.ground_radius_m: float`: the radius the seed rolled, before any tweak. It is set by `SystemDesign.apply_to` before `"radius"` overrides `radius_m`, and equals `radius_m` when nothing overrides it.
  - `WorldTerrain` evaluates a kept disc's base ground (`_desert_height` and its colour) at the point the same metres east and north of the keep's place on a world of `ground_radius_m`, read with every radius-scaled noise at `ground_radius_m`.

- [ ] **Step 1: Rewrite the Wadoo golden test's sample placement.**
  - Today each stored sample is a direction `d` on a 55 km WADIS. Convert each stored direction, using `ground_radius_m`, into metres east and north of Wadoo's direction (`SystemDesign.frame_at(oasis_dir, 0.0)`).
  - Then place that offset on today's recipe (radius_m 27500).
  - Assert `height_at` there **equals exactly** an untweaked WADIS's `height_at` at the same metres offset (the kept frame's own direction), and is **within 1 mm** of the stored height (the owner's choice B, 2026-12-01).
  - The stored values and `terrain_golden.json` do not change.
  - Add `test_wadis_is_half_across`: `assert_eq(recipe.radius_m, 27500.0)` and `assert_ne(recipe.ground_radius_m, 27500.0)`.
- [ ] **Step 2: Run them and watch them fail.**
  `.\run_tests.ps1 '-gselect=test_terrain_golden.gd'`. Expected: FAIL (radius still 55 km).
- [ ] **Step 3: Implement.** Set the `"radius": 27500` tweak and the blend of 400 in `kesdra.json`. Make these interim pins, which Tasks 7 and 11 replace:
  - `sea_shore` within [10000, 20000];
  - `range` within 7500.

  Then add `ground_radius_m` and the kept frame in `WorldTerrain`. The blend eases from the kept ground to the plan's over the 400 m blend, as it does today over 1500 m.
- [ ] **Step 4: Run `test_terrain_golden.gd`, `test_system_design.gd` and `test_world_recipe.gd`.** Expected: PASS. Update only the numbers that pinned 55 km or the old pins; list each in the report.
- [ ] **Step 5: Commit.** `feat(world): WADIS is half across, Wadoo's ground kept to the bit`

### Task 2: The `open` dial, the peak pin and WADIS's dials

**Files:**
- Modify: `who-knows/src/world/plan/plan_dials.gd`, `who-knows/data/systems/kesdra.json`
- Test: `who-knows/test/unit/test_world_plan.gd` (or the dials' own test file if one exists)

**Interfaces:**
- Produces:
  - `PlanDials.open: float`. Its default is `OPEN_LEAST` (0.5). A design may pin a lower value. `_normalise` keeps `sea + mountains + plateaus <= 1.0 - open`.
  - `"open"` is appended to `NAMES` (at the end, so other dials' sub-seeds never move).
  - A pinned `peak` is kept as written. `PEAK_RADIUS_SHARE` caps only a rolled peak.

- [ ] **Step 1: Write the failing tests.**
  - `test_a_pinned_open_share_is_kept`: pin `{"sea":0.15,"mountains":0.35,"plateaus":0.10,"open":0.40}` and assert the shares come back unchanged and `open_share()` is 0.40 within 1e-9.
  - `test_a_pinned_peak_passes_the_radius_cap`: roll with radius 27500, pin peak 3000, and assert 3000.
  - `test_wadis_dials`: assert WADIS's plan has ranges 6, oases 10, canyons 4, peak 3000.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.** Set WADIS's dials in `kesdra.json` to the Global Constraints' values.
- [ ] **Step 4: Run the dials' tests, `test_world_plan.gd` and `test_system_design.gd`.** Expected: PASS. Tests that pinned the old dial values are updated and listed.
- [ ] **Step 5: Commit.** `feat(world): a design may pin the open share; WADIS's new dials`

### Task 3: Rules in cells, on a half-size world

**Files:**
- Modify: `who-knows/src/world/plan/world_plan.gd`, `plan_canyons.gd`, `plan_sites.gd`, `plan_bounds.gd` (wherever a `*_CELLS` constant or `edge`-multiplied rule lives)
- Test: `test_world_plan.gd`

**Interfaces:**
- Produces: each cell-counted rule says in its doc comment whether it is meant in cells or in metres. Those meant in metres are written in metres, with the value they had at 55 km (cell edge about 1340 m).

- [ ] **Step 1: List every cell-counted rule.**
  - Include `KEEP_CLEAR_CELLS`, `PLATEAU_INLAND_CELLS`, `PLATEAU_EDGE_CELLS`, the sea's bay depth (`WorldTerrain.bay_depth`), `OASIS_SPACING` and `SHORE_SPACING` if counted in cells, and any `edge *` threshold. Grep `_CELLS` and `edge` in `src/world/plan/`.
  - For each, decide which it is meant in and write the reason in the report.
- [ ] **Step 2: Write a test that each rule meant in metres gives the same metres** on a recipe at 27500 and one at 55000 (build both from the same seed with the radius tweak changed). Run it and see it fail.
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run `test_world_plan.gd`.** Expected: PASS, with the known failures unchanged.
- [ ] **Step 5: Commit.** `fix(world): the plan's rules keep their metres on a smaller world`

### Task 4: Ranges in groups, with passes

**Files:**
- Modify: `who-knows/src/world/plan/world_plan.gd` (`_ranges`, `_range_miss`, `_spine_heights`)
- Test: `test_world_plan.gd`

**Interfaces:**
- Produces:
  - Each record in `shapes.ranges` gains `"group": int` and `"passes": PackedInt32Array`, the spine indices of its pass lows.
  - `WorldPlan.RANGE_GROUPS := Vector2i(2, 3)` groups, and `GROUP_APART := Vector2(2.2, 3.0)` half-widths between neighbouring spines in a group.
  - `GROUP_TURN := deg_to_rad(25.0)` is the most a group's headings differ.
  - `PASS_DEPTH := Vector2(0.4, 0.6)` of the spine's height at a pass, and `PASS_ALIGN := 2000.0` m.

- [ ] **Step 1: Write the failing tests on WADIS's plan.**
  - The 6 ranges form 2–3 groups of 2–3 ranges each.
  - Within a group, the nearest spines stand `GROUP_APART` half-widths apart (the mean half-width of the pair), over at least half their length, and headings differ by no more than `GROUP_TURN`.
  - Every range has 1–2 passes. A pass's height is 0.4–0.6 of the spine's height either side of it (the higher of the summits within 3 km each way).
  - In each group, at least one pass on one range lies within `PASS_ALIGN` of a pass on its neighbour, measured across the valley.
  - The same seed always gives the same groups.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.**
  - Draw a group's first range by today's rules.
  - Draw its neighbours parallel to it: offset along its normal by `GROUP_APART` half-widths, turned by up to `GROUP_TURN`, and bent by their own noise.
  - Dip passes into `_spine_heights` as a smooth notch about 2 km wide.
  - Keep the existing rules: off the sea, clear of other groups' flanks, and clear of kept discs except where Task 7's pin says otherwise.
- [ ] **Step 4: Run `test_world_plan.gd` and `test_world_terrain.gd`.** Expected: PASS, with the known failures unchanged.
- [ ] **Step 5: Commit.** `feat(world): ranges stand in groups with passes`

### Task 5: Spurs and side valleys

**Files:**
- Modify: `who-knows/src/world/plan/plan_shapes.gd` (spur records, near lists, a height query), `who-knows/src/world/plan/world_plan.gd` (making spurs), `who-knows/src/world/world_terrain.gd` (`_planned_height`'s mountain branch)
- Test: `test_world_plan.gd`, `test_world_terrain.gd`

**Interfaces:**
- Produces:
  - `PlanShapes.spurs: Array[Dictionary]`, each `{"range": int, "from": int (spine index), "path": PackedVector3Array, "height": PackedFloat32Array}`.
  - `PlanShapes.spur_m(d: Vector3, cell: Vector4i) -> Vector2`: `(metres to the nearest spur's centreline, its height there)` in the same shape as `ridge_m`, or `Vector2(INF, 0)`. It runs on any thread and allocates nothing.
  - Constants: `SPUR_EVERY := Vector2(2000, 5000)` m along a spine, `SPUR_LENGTH := Vector2(1000, 3000)` m, `SPUR_HEIGHT := Vector2(0.3, 0.6)` of the spine's height where it leaves.
  - Spurs are listed near cells, as ranges and buttes are (`add_near`, a new kind bit).

- [ ] **Step 1: Write the failing tests.**
  - Every range has spurs on both flanks, spaced within `SPUR_EVERY`, each within `SPUR_LENGTH`, starting at `SPUR_HEIGHT` of the spine and falling toward the flank's foot.
  - **A cross-section along a flank at half its half-width shows the flank as ridges and hollows:** at least one local maximum per 5 km, with at least 80 m between a spur's crest and the hollow beside it.
  - `spur_m` agrees with a brute-force nearest search at 200 random points near a range (within 1 m).
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.** In the mountain branch, the ground is the higher of the flank and the spur's ridge profile (a ridge falling at the flank's own slope either side of the spur's line). Keep the land design's coarse-chunk rule: a quad of `q` m averages detail it cannot show.
- [ ] **Step 4: Run `test_world_plan.gd`, `test_world_terrain.gd` and `test_terrain_chunks.gd`.** Expected: PASS. Report the plan's build time (must stay under 800 ms) and a 20,000-call `height_at` timing on WADIS against main.
- [ ] **Step 5: Commit.** `feat(world): spurs cut a range's flanks into ridges and side valleys`

### Task 6: Foothills and valley floors

**Files:**
- Modify: `who-knows/src/world/world_terrain.gd` (`_planned_height`'s open-ground branch, where `FAN` is today), `who-knows/src/world/plan/world_plan.gd` (if a field is needed)
- Test: `test_world_terrain.gd`, `test_world_plan.gd`, `test_wild_oasis.gd`, `test_canyon_grove.gd`

**Interfaces:**
- Produces: `WorldTerrain.FOOTHILL_BAND := Vector2(1000, 3000)` m outside a group's outer flanks, and `FOOTHILL_MOST := 0.15` of the nearest spine's height. Inner flanks (the valley side) get no foothills.

- [ ] **Step 1: Write the failing tests.**
  - Outside each group's outer flank, the ground within the band rises above the open ground's base by up to `FOOTHILL_MOST` of the spine's height, and eases to nothing at the band's far edge.
  - **Valley floors:** between two ranges of a group, the lowest ground across the valley at 20 stations is open ground (`plains` or `dunes` key), with a floor 500–3000 m wide. **It stands above `plan.sea_level` + `LAND_ABOVE`** (Review Focus 2).
  - **No wild oasis, grove or butte stands on ground steeper than its own rule allows on the new flanks** (Review Focus 3): re-run `test_wild_oasis.gd` and `test_canyon_grove.gd` on the new plan.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the four files.** Expected: PASS.
- [ ] **Step 5: Commit.** `feat(world): foothills ring the mountain groups, valleys lie between`

### Task 7: Wadoo's mountain

**Files:**
- Modify: `who-knows/src/world/plan/world_plan.gd` (a `_mountain_pin` reader beside `_range_pin`, `_ranges`, `_range_miss`, `_clearance`), `who-knows/src/world/world_terrain.gd` (Task 6's foothills skip the escarpment side), `who-knows/data/systems/kesdra.json` (`pins.mountain` replaces `pins.range`)
- Test: `test_world_plan.gd`, `test_spawn_spot.gd`, `test_landing_save.gd`

**Interfaces:**
- Consumes: Task 4's groups.
- Produces:
  - `pins.mountain: {"place": "oasis", "foot": 2400, "toward": null}`.
  - `WorldPlan.mountain_range: int` is the index of Wadoo's range. Its group's first range is aimed so that its flank's foot (spine minus half-width) is `foot` ±600 m from the place, its half-width is 4000–5000 m, and on the place's side it has no foothill band (`"escarpment_toward": Vector3`, the place's direction, on the record).
  - `toward` null means the side whose opposite bearing has the most dune ground out to 10 km.
  - The old `pins.range` reader stays for other worlds.

- [ ] **Step 1: Write the failing tests.**
  - The ground first rises out of the kept blend toward the mountain at 2.0–3.0 km from Wadoo's middle. Measure where height over the disc's edge level first passes 20 m, along the bearing to the nearest spine.
  - The nearest spine is 6–8 km off.
  - The summit seen from the pad stands 15–25° over the horizon. Account for the curve: angle from the eye 1.6 m over the pad to the highest spine point within 12 km.
  - The kept disc is untouched (golden passes).
  - `test_spawn_spot.gd` and `test_landing_save.gd` pass: the starter's spot stays on the pad (Review Focus 1).
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run `test_world_plan.gd`, `test_terrain_golden.gd`, `test_spawn_spot.gd`, `test_landing_save.gd` and `test_place_contacts.gd`.** Expected: PASS.
- [ ] **Step 5: Commit.** `feat(world): Wadoo's mountain rises a ten-minute walk away`

### Task 8: Checkpoint 1 renders

**Files:**
- Modify: `who-knows/test/probes/land_render.gd` (a new set `mountains`)

- [ ] **Step 1: Add set `mountains`, with these views:**
  - `wadoo_pad_mountain_1.6m` (toward the mountain) and `wadoo_pad_dunes_1.6m` (the other way);
  - `group_2km`: over a group, looking along its valley;
  - `pass_2km`: at a pass, looking through it;
  - `spurs_2km`: a flank's spurs from the side;
  - `valley_floor_1.6m`;
  - `orbit_3r`;
  - `wadoo_low_orbit`: 8 km over Wadoo.

  Each prints its fps over 3 s and fails under 80.
- [ ] **Step 2: Run it** under the watchdog: `land_render.gd -- <abs out dir> mountains`. Expected: `land    ALL OK`.
- [ ] **Step 3: Commit the probe.** `test(world): renders of WADIS's mountain country`
- [ ] **Step 4: STOP: Checkpoint 1.** Show the owner the contact sheet and the pad views, with:
  - the fps;
  - the plan build time;
  - the distances from Wadoo (the measurement script from the design's §1, re-run).

  Wait for their word before Part 2.

## Part 2: the lab's canyon and the near oasis

### Task 9: The lab's canyon

**Files:**
- Modify: `who-knows/src/world/plan/plan_canyons.gd` (a pinned search), `who-knows/src/world/plan/world_plan.gd` (`_canyons`, a `_lab_canyon_pin` reader), `who-knows/src/world/plan/canyon_grove.gd` (a canyon with no beach), `who-knows/data/systems/kesdra.json`
- Test: `test_world_plan.gd`, `test_canyon_grove.gd`

**Interfaces:**
- Consumes: Task 7's `mountain_range`.
- Produces:
  - `pins.lab_canyon: {"place": "oasis", "within": 5000}`.
  - `PlanCanyons.lab_canyon(pin: Dictionary) -> Dictionary`, a canyon record as `canyon()` makes, with `"mouth": &"basin"` and `"lab": true`.
  - `WorldPlan.lab_canyon: int` is its index in `shapes.canyons`, or -1.
  - The canyon is exempt from `CANYON_KEEP_CLEAR`, the beach rule, the plateau or flank head rule and the least length. It takes no branches.
  - Its head is cut into Wadoo's mountain's flank, between two spurs (or in a fold).
  - Its floor falls at most `tan(30°)` per metre from the head.
  - Its path is chosen from at least 200 candidate bearings and lengths by the fewest rule misses.

- [ ] **Step 1: Write the failing tests.**
  - Its head is within 5000 m of Wadoo's middle.
  - Its mouth is a basin, never at sea level, and never within the kept disc plus its blend.
  - Its floor never climbs toward the mouth and never falls steeper than 30°.
  - `CanyonGrove.make` runs on it.
  - The same seed always gives the same canyon.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run `test_world_plan.gd`, `test_canyon_grove.gd` and `test_world_terrain.gd`.** Expected: PASS.
- [ ] **Step 5: Commit.** `feat(world): the lab's canyon cuts into Wadoo's mountain`

### Task 10: The lab's site: hidden, walkable, kept clear

**Files:**
- Create: `who-knows/src/world/plan/plan_reach.gd` (`class_name PlanReach`: line of sight and walk routes over a `WorldTerrain`)
- Modify: `who-knows/src/world/plan/plan_site.gd` (`Kind.LAB`, appended last), `who-knows/src/world/plan/plan_sites.gd`, `who-knows/src/world/plan/world_plan.gd` (`lab_site`), and the code that places palms, ruins, boulders, wild oases and groves (`wild_oasis.gd`, `canyon_grove.gd`, `ground_cover.gd`), which keeps clear of it
- Test: Create `who-knows/test/unit/test_lab_site.gd`

**Interfaces:**
- Consumes: Task 9's `lab_canyon`.
- Produces:
  - `PlanSite.Kind.LAB`.
  - `WorldPlan.lab_site: PlanSite` (or null). Its `dir` is the middle of the wall stretch, and it carries `wall_from`/`wall_to: Vector3`, `wall_height: float` and `sky_centre: Vector3`.
  - `PlanReach.seen(terrain: WorldTerrain, eye: Vector3, eye_height: float, at: Vector3, at_height: float) -> bool`: ground only, sampled every 10 m along the great circle, with the curve.
  - `PlanReach.walk(terrain: WorldTerrain, from: Vector3, to: Vector3, grid := 10.0, steepest := deg_to_rad(30.0)) -> PackedVector3Array`: an A* path over `height_at`, empty if there is none. It refuses a step across a canyon terrace or a face (a rise over 2 m in one cell).
  - The lab canyon's search (Task 9) uses both to pick a candidate that is hidden and walkable.

- [ ] **Step 1: Write the failing tests in `test_lab_site.gd`.**
  - `test_the_lab_site_has_its_wall_and_sky`: the wall is ≥ 60 m long and ≥ 40 m high, and nothing in the plan rises into the 60 m circle beside it.
  - `test_the_lab_canyon_is_hidden_from_the_pad`: the floor's centreline every 25 m for 1 km from the head, at 1 m over the floor, is never `seen` from the pad at 1.6 m.
  - `test_the_lab_is_a_walk_from_wadoo`: `walk` from the kept disc's edge (on the bearing to the site) to the site is non-empty and no more than 2.5× the straight line.
  - `test_nothing_is_placed_within_100_m_of_the_lab`: no palm, ruin, boulder or wild oasis within 100 m, and no grove within 400 m (Review Focus 3).
  - `test_the_lab_site_is_the_same_every_time`.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.** Make Task 9's `lab_canyon` search reject a candidate that is not hidden and walkable (by `PlanReach`), before it counts its other misses.
- [ ] **Step 4: Run `test_lab_site.gd`, `test_world_plan.gd`, `test_wild_oasis.gd`, `test_canyon_grove.gd` and `test_cover_field.gd`.** Expected: PASS. Report the plan build time (< 800 ms; the A* runs only during the lab canyon's search).
- [ ] **Step 5: Commit.** `feat(world): the lab's site, hidden from Wadoo and a walk away`

### Task 11: The near oasis, the dune sea, and the give-way order

**Files:**
- Modify: `who-knows/src/world/plan/world_plan.gd` (`_wild_oases`, an `_oasis_pin` reader, `gives`), `who-knows/data/systems/kesdra.json`
- Test: `test_wild_oasis.gd`, `test_world_plan.gd`

**Interfaces:**
- Produces:
  - `pins.oasis: {"place": "oasis", "within": 5000}`. The first wild oasis is the best dry oasis site within 5000 m, outside the kept disc and blend and off the mountain's flank. Failing that, it is the best within 8000 m, with a give recorded.
  - `WorldPlan.gives: PackedStringArray` holds one line per rule that gave way, naming the rule and by how much. These lines replace `push_error` for the seven ordered rules near a pinned place.

- [ ] **Step 1: Write the failing tests.**
  - A wild oasis lies within 5000 m of Wadoo, or within 8000 m with a `gives` line.
  - Dune ground (S_DUNES past `DUNES_FROM`) runs at least 4000 m from the disc's edge on the bearing opposite the mountain, or 3000 m with a `gives` line.
  - The sea's nearest shore lies 10–20 km off, or ≤ 25 km with a `gives` line.
  - WADIS's `gives` is empty, or lists only rules 4–7.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run `test_wild_oasis.gd`, `test_world_plan.gd` and `test_place_contacts.gd`.** Expected: PASS.
- [ ] **Step 5: Commit.** `feat(world): an oasis near Wadoo, and the rules near it give way in order`

### Task 12: Checkpoint 2 renders

**Files:**
- Modify: `who-knows/test/probes/land_render.gd` (a new set `lab`)

- [ ] **Step 1: Add set `lab`, with these views:**
  - `walk_<n>m_1.6m`: stills every 500 m along `PlanReach.walk` from the pad's disc edge to the lab site, facing along the path;
  - `lab_head_1.6m`: at the canyon head, facing the lab's wall;
  - `lab_300m`: the canyon from 300 m;
  - `near_oasis_300m` and `near_oasis_1.6m`.

  Each prints fps and fails under 80.
- [ ] **Step 2: Run it under the watchdog.** Expected: `land    ALL OK`.
- [ ] **Step 3: Commit.** `test(world): renders of the walk to the lab's canyon`
- [ ] **Step 4: STOP: Checkpoint 2.** Show the owner:
  - the walk sheet and the lab wall;
  - the walk's length in metres and minutes at 4 m/s;
  - the `gives`.

  Wait for their word.

## Part 3: streaming and saves

### Task 13: Generator version 5 and old saves

**Files:**
- Modify: `who-knows/src/world/world_recipe.gd` (`GENERATOR_VERSION := 5`), `who-knows/src/save/save_game.gd` (`migrate`)
- Test: `who-knows/test/unit/test_landing_save.gd` (or the save tests' own file)

**Interfaces:**
- Produces: `SaveGame.migrate` handles a save whose `generators.world` is below 5:
  - the aboard ship, if it is within WADIS's air, is placed as a new game places the starter (landed on Wadoo's pad);
  - the avatar goes aboard it;
  - every other ship within WADIS's air hovers 1000 m over the pad, spaced 300 m apart along the pad's east axis.

  Saves on other worlds and in space load unchanged.

- [ ] **Step 1: Write the failing tests.**
  - A version-4 save landed 20 km from Wadoo on WADIS loads with the aboard ship on the pad (Review Focus 4).
  - A version-4 save with a second ship parked on WADIS loads with it hovering over the pad.
  - A version-4 save in space far from WADIS loads with its positions unchanged.
  - A version-5 save is untouched.
- [ ] **Step 2: Run and see them fail.**
- [ ] **Step 3: Implement.**
- [ ] **Step 4: Run the save test files and `test_landing_save.gd`.** Expected: PASS.
- [ ] **Step 5: Commit.** `feat(save): saves from the old WADIS restart at Wadoo's pad`

### Task 14: Streaming, the frame rate and the probes

**Files:**
- Modify: `who-knows/test/probes/stream_probe.gd` (a new route `valley`)
- Modify: whatever the measurements show needs it, limited to streaming and terrain cost

- [ ] **Step 1: Add route `valley`.** It flies at the low limit (70 m/s, 30 m over the ground) along a group's valley floor for 6 km, then over its aligned pass. It reports the same columns as the other routes.
- [ ] **Step 2: Run stream_probe:**
  - the routes `valley`, `range_off`, `sea`, `canyon` and the default, each twice, alone under the watchdog;
  - then `landing_play`, `descent_render` and `fleet_play` (with an out dir);
  - then `land_render -- <dir> oases`.

  Expected:
  - fps_min ≥ 80;
  - lag 0 and pops 0;
  - every probe ALL OK, except the known failures.
- [ ] **Step 3: Fix any regression.** Fix any route under 80 or any lag found on this branch. Compare with main at `D:/git/whoknows` in a temporary worktree removed afterwards. Each fix gets a test or a probe line.
- [ ] **Step 4: Commit.** `perf(world): the smaller WADIS streams within the floor`
- [ ] **Step 5: STOP: Checkpoint 3.** Show the owner every number: fps by route, build time, height_at timing. Wait for their word.

## Part 4: docs and skills

### Task 15: Docs and skills in the same branch

**Files:**
- Modify:
  - `docs/superpowers/specs/2026-11-19-wadis-land-design.md`: pointers at §5.3, §5.6 and §12 to the design;
  - `docs/design/visual-style.md`: the WADIS land section, the landforms (groups, valleys, spurs, passes, foothills) and §2.6's frame rates;
  - `.claude/skills/building-a-ship/SKILL.md`, `reference.md` and `ship_probe.gd`: WADIS's radius, Wadoo's mountain beside the pad, the new pins;
  - `.claude/skills/building-an-npc/reference.md`: the walk to the mountain, the lab's site and `PlanReach`.

- [ ] **Step 1: Make the edits.** Check every name each skill mentions still exists. Lessons learned while building go in each skill's *Mistakes already made*.
- [ ] **Step 2: Run `test_visual_style_rules.gd`, `test_ship_catalog.gd`, `test_npc_catalog.gd` and `.claude/skills/building-a-ship/ship_check.gd` on the starter.** Expected: PASS.
- [ ] **Step 3: Commit.** `docs: the smaller WADIS in the land design, the style guide and the skills`

Then report to the owner what was built, the numbers, what was not verified, and that the branch waits for their word to merge.
