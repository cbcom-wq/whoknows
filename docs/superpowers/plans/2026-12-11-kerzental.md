# Kerzental, Kindl's Village, and Its Forest: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Kindl's forests become tall dark spruce over the whole moon, and Kerzental, a Bavarian
Christmas village on the dusk line with three streets, four open buildings and two states (restored,
under attack), stands on a valley site with a forest track running east into night.

**Architecture:** The forest change is `GroundCover`'s fir meshes, constants and hull, plus a new
`TerrainStamp.Kind.CLEAR` (an ellipse that changes no height and keeps cover off, optionally colouring
the ground), used for the forest track and the 40 m rings round landing pads. Kerzental is a
`PlaceDesign` on Kindl (`data/places/kerzental.json`, stamps in `data/systems/kesdra.json`), built by
`PlaceField` as Wadoo is: house shells from a new `TownHouse` builder, landmarks from `TownLandmarks`,
the Christmas dressing from `ChristmasLooks`, all in a new `KerzentalPalette`. A saved
`KerzentalState` (save part `"kerzental"`) picks the dressing's state. The four rooms are Blender
`.glb`s loaded by `KerzentalRooms`, after `WadooRooms`.

**Tech Stack:** Godot 4.5.1 mono, GDScript, GUT tests, headless and render probes, Blender for rooms
(`tools/blender/README.md`).

**Spec:** `docs/superpowers/specs/2026-12-11-kindl-village-design.md` (approved by the owner
2026-12-11). Read it first; this plan cites it as §n. The concept is
`D:/git/whoknows/docs/concepts/kindl-village/index.html` (untracked on main): the layout's and the
looks' numbers come from it (spec header). Serve it with `python -m http.server 8765 --directory
D:/git/whoknows/docs/concepts` to compare.

## Global Constraints

- Work in `D:/git/whoknows-kindl-village` on branch `kindl-village`; never in `D:/git/whoknows` (it
  stays on `main`). Merge or push only on the owner's word. Run Godot's `--import` once in the tree
  before the first test, and again after adding a `class_name`.
- Run tests from `D:/git/whoknows-kindl-village/who-knows` with `.\run_tests.ps1 -gselect=<file>`, one
  file per call, only the files a task names. Never the full suite unless the owner asks.
- Godot: `D:\Godot_v4.5.1-stable_mono_win64\Godot_v4.5.1-stable_mono_win64\Godot_v4.5.1-stable_mono_win64_console.exe`.
  Render probes run without `--headless`, at `--resolution 1280x720`. Check `tasklist` for another
  Godot before trusting fps; a reading under 80 is re-run alone.
- Every commit message ends with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Frame floor:** at least 80 fps at 1280 × 720 on the GTX 960 at every spot in §8, both states.
- **Style:** Kindl's sheet `docs/design/worlds/kindl.md` and the guide's §0 and §8 are binding. Colours
  only from palette classes (`SpacePalette` `snow` for the land and firs, `KerzentalPalette` for the
  town). Props from `(kit, frame, variety)`, never seeing the grid or the place. **No new shader**
  (§6.3): if emissive glass reads flat, stop and ask the owner.
- **Other worlds unchanged:** `test_terrain_golden.gd` passes; firs exist only on SNOW worlds; WADIS,
  Wadoo and space keep today's look to the bit.
- **Floating origin:** the place's node is in `Universe.EXTERIOR_SPACE` (PlaceField does this); every
  piece is a child of it, never a member; nothing remembers an engine position across a shift.
- **No `#` comments inside `[node]`, `[sub_resource]` or `[resource]` blocks** of a `.tscn`/`.tres`.
- **Bulb energy near 1.5;** iron rough and barely metallic; lamp-pool decals with `normal_fade` (the
  look test's lessons, Kindl's sheet).
- **Checkpoints A, B and C** end Parts A, B and C: stop, show the owner renders and numbers, wait for
  their word. D ends the plan.

## Review Focus

1. **A fir inside a house, on the track or beside a pad at any distance:** the far cones (`firs_of`
   with `far`) and the full firs both honour every CLEAR and FLATTEN stamp. Test in Task 1.
2. **Flipping the state while you stand in the village:** only the dressing is rebuilt; the shells and
   their solids are not touched, so you are never pushed or dropped. Test in Task 11.
3. **A save made before this branch** (no `"kerzental"` part) loads with the village under attack, and
   a saved `restored` survives a round-trip. Test in Task 11.
4. **Walking into an open building:** the doorway is open in the shell's solids, and the room's floor
   meets the threshold with no step over 0.3 m. Test in Task 12.
5. **A CLEAR stamp changes no height and no other world:** Kindl's heights at sample points are
   unchanged by adding the track's stamps; `test_terrain_golden.gd` still passes. Test in Task 1.

---

## Part A: the forest and the site

### Task 1: CLEAR stamps

**Files:**
- Modify: `who-knows/src/world/terrain_stamp.gd` (enum `Kind`, `reach`, `is_round`, `flat_radius`, `has_level`)
- Modify: `who-knows/src/world/world_terrain.gd` (height pass skips CLEAR; `stamp_clear` and `_stamp_ground` honour it)
- Modify: the stamp loader that reads `"kind"` strings from `data/systems/*.json` (find it with `grep -rn '"mesa"' who-knows/src`)
- Test: `who-knows/test/unit/test_terrain_stamps.gd`

**Interfaces:**
- Produces: `TerrainStamp.Kind.CLEAR`; JSON `{"kind": "clear", "place": <id>, "at": [e, n], "radius": <long half axis m>, "stretch": <long/short>, "heading": <deg>, "ground": <palette key or omitted>}`. A CLEAR is shaped like a stretched MESA's flat part (`flat_radius` uses the ellipse, no wobble), changes no height, keeps all cover off (`WorldTerrain.stamp_clear`), and paints its `ground` if given.

- [ ] **Step 1: Write the failing tests** in `test_terrain_stamps.gd`:
  - `test_a_clear_stamp_changes_no_height`: on Kindl's terrain (seed 1337, `p3.m1`, as `test_kindl.gd` builds it), `height_at` at 20 directions inside and round a CLEAR of radius 60, stretch 10, is equal (`is_equal_approx`) with and without the stamp.
  - `test_a_clear_stamp_keeps_cover_off`: `stamp_clear` is true at its centre and 50 m along its long axis, false 10 m off it across (short half axis 6 m + `CLEAR_MARGIN` 2).
  - `test_firs_keep_off_a_clear_stamp`: `GroundCover.firs_of` on the chunks under the stamp, near and `far`, returns no fir whose point is within the ellipse.
  - `test_a_clear_stamp_paints_its_ground`: with `ground: &"pad"`, `ground_at` inside is `pad`, outside is unchanged.
- [ ] **Step 2: Run** `.\run_tests.ps1 -gselect=test_terrain_stamps.gd`. Expected: the four new tests FAIL (no `CLEAR`).
- [ ] **Step 3: Implement** `Kind.CLEAR` (appended last, so saved ints of the others keep their values): `is_round()` false unless stretch is 1, `reach()` its long half axis, `has_level()` false, the height pass skips it, the loader maps `"clear"`.
- [ ] **Step 4: Run** `test_terrain_stamps.gd`, then `test_terrain_golden.gd` and `test_ground_cover.gd`. Expected: all PASS.
- [ ] **Step 5: Commit** `feat(world): CLEAR stamps keep cover off and change no height`.

### Task 2: The spruce

**Files:**
- Modify: `who-knows/src/world/ground_cover.gd` (fir constants, `fir_mesh`, `fir_shadow_mesh`, `far_fir_mesh`, `fir_hull`, `_FirParts.trunk`)
- Modify: `who-knows/src/world/space_palette.gd` (the `snow` entry's `fir`)
- Test: `who-knows/test/unit/test_ground_cover.gd`

**Interfaces:**
- Produces: the new constants below; `fir_hull()` is now the trunk's: a `FIR_HULL_SIDES`-sided prism of radius `FIR_TRUNK.x` from 0 to `FIR_TRUNK.y`, no base. Signatures unchanged.

Values (spec §5, from the concept's `firGeometry` at unit height):
`FIR_HEIGHT := Vector2(15.0, 30.0)`, height drawn as `lerpf(x, y, pow(_unit(h, 2), 1.25))` (weighted low, as the concept's `h^0.8` on the scale);
`FIR_WIDTH := Vector2(0.9, 1.0)`; `FIR_TIERS := 7` (varieties give 6-8);
`FIR_TRUNK := Vector2(0.018, 0.37)` (radius, top: the bare trunk reaches 2.3/11.4 under the lowest tier, the trunk runs into the tiers);
`FIR_LOW_TIER := Vector3(0.136, 0.22, 0.20)`, `FIR_TOP_TIER := Vector3(0.04, 0.14, 0.86)`;
a crown spike: one more cone, radius 0.02, from 0.93 to 1.0, all `fir`;
`FIR_SNOW_FROM := 0.74`; `FAR_FIR_RADIUS := 0.12`, `FAR_FIR_SNOW_FROM := 0.88`;
the `snow` palette's `fir` `16281e` (*starting*; the owner sees it at A), `fir_snow` unchanged.

- [ ] **Step 1: Update the failing tests** in `test_ground_cover.gd`:
  - `test_firs_are_15_to_30_m`: every fir from `firs_of` on ten Kindl forest chunks has a basis height (`basis.y.length()`) in [15, 30], and at least 60% are under 22.5.
  - `test_a_fir_is_bare_below`: `fir_mesh(palette, 1)` has no vertex with radius over `FIR_TRUNK.x * 1.01` below height 0.19.
  - `test_a_fir_has_snow_only_on_tier_tops`: snow-coloured vertices all lie in the top 26% of some tier's span.
  - `test_fir_hull_is_the_trunk`: every `fir_hull()` point has horizontal radius ≤ `FIR_TRUNK.x` + 1e-6.
  - Adjust `test_a_fir_is_fir_green_with_snow_on_its_tiers` to the new tier count.
- [ ] **Step 2: Run** `test_ground_cover.gd`. Expected: the new tests FAIL.
- [ ] **Step 3: Implement** the constants, the spike, the trunk hull and the palette colour.
- [ ] **Step 4: Run** `test_ground_cover.gd`, `test_cover_field.gd`, `test_kindl.gd`, `test_visual_style_rules.gd`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(world): Kindl's firs are tall dark spruce`.

### Task 3: The forest's reaches, re-measured

**Files:**
- Modify: `who-knows/src/world/cover_field.gd` (`FIR_REACH`, `FIR_SHADOW_REACH`, `FAR_FIR_REACH`, spacings, only if the floor needs it)
- Modify: `who-knows/test/probes/kindl_forest_cost.gd` (print the new tree's triangle counts)

- [ ] **Step 1: Run** `kindl_forest_cost.gd` and the range route of `kindl_trip.gd` (render mode, 1280x720), and record fps at each of their spots.
- [ ] **Step 2: If any spot is under 80,** cut in the sheet's order: `FAR_FIR_REACH`, then the spacings, then `FIR_SHADOW_REACH`; re-run after each. Record before and after.
- [ ] **Step 3: Check the far seam:** from 2 km up over a forested range, the far firs and the `forest` blend still agree in tone (render `kindl_render.gd`'s range shot). If the darker `fir` leaves a seam, darken `forest` toward it and record the value.
- [ ] **Step 4: Run** `test_cover_field.gd`. Expected: PASS.
- [ ] **Step 5: Commit** `perf(world): the spruce forest's reaches for 80 fps` with the numbers in the message.

### Task 4: Mist toward night

**Files:**
- Modify: `who-knows/src/world/air_mood.gd` (Kindl's mist factor)
- Test: `who-knows/test/unit/test_air_mood.gd`

**Interfaces:**
- Produces: `const KINDL_MIST_NIGHT := 4.0` and `static func kindl_mist(sun_elevation_deg: float) -> float`: `KINDL_MIST` at 0° and above, easing (smoothstep) to `KINDL_MIST_NIGHT` at -12°, held below. The mist's density uses it where it used `KINDL_MIST`.

- [ ] **Step 1: Write the failing tests:** `test_kindl_mist_thickens_toward_night`: `kindl_mist(10) == 2.5`, `kindl_mist(0) == 2.5`, `kindl_mist(-12) == 4.0`, `kindl_mist(-30) == 4.0`, and it rises monotonically between 0 and -12.
- [ ] **Step 2: Run** `test_air_mood.gd`. Expected: FAIL.
- [ ] **Step 3: Implement** it and use it in the mist.
- [ ] **Step 4: Run** `test_air_mood.gd`. Expected: PASS (other worlds' tests unchanged).
- [ ] **Step 5: Commit** `feat(world): Kindl's mist thickens toward night`.

### Task 5: The site, the place and its stamps

**Files:**
- Modify: `who-knows/data/systems/kesdra.json` (Kindl's `places` and `stamps`)
- Create: `who-knows/data/places/kerzental.json` (a stub now: `{"pad": {...}, "track": {...}}`; Task 10 fills the town)
- Test: `who-knows/test/unit/test_kindl.gd`, `who-knows/test/unit/test_place_contacts.gd`

**Interfaces:**
- Produces: place `{"id": "kerzental", "name": "KERZENTAL", "lat": <site>, "lon": <site>, "heading": <so the main street runs south to north as the concept's -z>, "beacon": true}`; stamps `kerzental_floor` (flatten, radius 141, edge 60, `keep` *starting* 0.3), `kerzental_pad` (flatten, at the south gate outside the ring, radius 26, edge 4, raise 0.15, ground `pad`), `kerzental_pad_clear` and `landing_clear` (CLEAR discs, the pad's radius + 40), `kerzental_track_<n>` (CLEAR, ground `track`, consecutive stretched ellipses about 100 m long and 3.2 m half wide, overlapping 5 m, following the chosen line). The layout's `"track": {"from": [e, n], "bearing": <deg>, "length": <m>}` records the line.
- If the snow palette has no `track` ground key, add one (`dust` lightened, *starting* `b9bcc8`) in `SpacePalette`'s snow entry.

- [ ] **Step 1: Pick the site.** Run `kindl_fields.gd` in `near=` mode for dusk sites (sun 5-12° up): `-- near=<the landing's lat,lon> sun=8 sun_tol=4`. Choose a gentle field at least 300 m across, by ice on one side, with forest-able slopes to the east. Record its lat, lon, sun elevation, wall and ice in the task report.
- [ ] **Step 2: Pick the track's line:** from Seestraße's end (concept (96, -60) round the place), the bearing within 35° of the anti-sun bearing whose 1.5 km stays gentlest (the concept's `choosePath`), long enough that the sun is under -5° at its end (1-2 km).
- [ ] **Step 3: Write the failing tests:** in `test_kindl.gd`, `test_kerzental_stands_on_the_dusk_line` (the sun 0-15° up at the place), `test_kerzental_floor_is_gentle` (slope under 8° within 135 m), `test_no_fir_on_kerzental_or_its_track` (no `firs_of` fir within 141 m of the place or within 3.2 m of the track's line), `test_firs_keep_40_m_off_the_pads`; in `test_place_contacts.gd`, `test_kerzental_has_a_beacon`.
- [ ] **Step 4: Run** both files. Expected: the new tests FAIL.
- [ ] **Step 5: Add** the place, the stamps and the stub layout.
- [ ] **Step 6: Run** both files, then `test_terrain_golden.gd`. Expected: PASS.
- [ ] **Step 7: Commit** `feat(world): Kerzental's site, pad and forest track on Kindl`.

### Task 6: The Kerzental probe, and Checkpoint A

**Files:**
- Create: `who-knows/test/probes/kerzental.gd`

**Interfaces:**
- Produces: a render probe `-- spot=<name> state=<restored|attack> shot=<path>` and `-- sweep` (every spot, fps over 5 s each). Spots (§8), round the place, eye 1.6 m: `square` (looking at the tree), `main`, `back`, `see` (Seestraße), `hover` (60 m over the square), `hill` (the concept's hillside), `track_0`, `track_300`, `track_700`, `track_end`, and from Task 12 `church`, `inn`, `rathaus`, `home`. Plus `orbit` and `range` for the forest.

- [ ] **Step 1: Write the probe**, reusing `kindl_render.gd`'s set-up.
- [ ] **Step 2: Run** the sweep and render `track_0`, `track_300`, `track_700`, `track_end`, `hill`, `range`, `orbit`.
- [ ] **Step 3: Checkpoint A.** Show the owner: the spruce from the ground, from the air and from orbit; the empty site at dusk; the track into night with the mist; the fps table. **Stop until they approve.**
- [ ] **Step 4: Commit** the probe and any tuning, `test(probe): Kerzental's spots`.

## Part B: the village, restored

### Task 7: KerzentalPalette

**Files:**
- Create: `who-knows/src/world/kerzental_palette.gd`
- Modify: `who-knows/test/unit/test_visual_style_rules.gd` (allowed palette classes; painting files as later tasks add them)
- Test: `who-knows/test/unit/test_kerzental_palette.gd`

**Interfaces:**
- Produces: `class_name KerzentalPalette` with `const` colours, sRGB, from the concept's `VILLAGE_HEX` and `MULTI`: `TILE`, `TIMBER`, `STONE`, `PLASTER` (an array: ochre, cream, salmon, sage, white, sky), `WOOD`, `SHUTTER` (green, red), `GOLD`, `COPPER`, `COBBLE`, `DARK`, `IRON`, `WINDOW_GLOW`, `LAMP_GLOW`, `BULBS` (red, gold, green, blue, pink, teal, orange), `DEAD_GLASS` (0c0f1c); and `static func plaster(variety: float) -> Color`.

- [ ] **Step 1: Write the failing test:** `test_bulbs_are_seven_saturated_colours` (7 entries, each saturation over 0.6) and `test_plaster_picks_from_the_six` (`plaster(v)` is one of `PLASTER` for v in 0..1).
- [ ] **Step 2: Run** it. Expected: FAIL.
- [ ] **Step 3: Implement** the class; add it to the style test's allowed palettes, with a line in Kindl's sheet naming it.
- [ ] **Step 4: Run** `test_kerzental_palette.gd`, `test_visual_style_rules.gd`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(world): Kerzental's palette`.

### Task 8: TownHouse

**Files:**
- Create: `who-knows/src/world/town_house.gd`
- Test: `who-knows/test/unit/test_town_house.gd`

**Interfaces:**
- Consumes: `KerzentalPalette`; `InteriorKit` as `BrickShell` uses it.
- Produces: `class_name TownHouse` with
  - `static func house(kit: InteriorKit, f: Transform3D, size: Vector3, variety: float, opts: Dictionary) -> void` — `size` (width, wall height to the eaves, depth), frame at the front's foot centre, front toward -z (as `BrickShell`). `opts`: `storeys: int`, `timber: bool`, `shop: bool`, `plaster: Color`, `open: bool` (the door ajar onto a lit inside, the doorway open), `dark: bool` (dark glass), `boarded: float` (share of dark windows boarded), `door_marks: StringName` (`&""`, `&"claws"`, `&"planks"`). Builds the concept's `house()`: walls, steep roof with snow, chimneys, eaves' snow, windows (lit glass or `DEAD_GLASS`, frames, shutters, boxes), door, half-timbering, shop front.
  - `static func house_shapes(f: Transform3D, size: Vector3, variety: float, opts: Dictionary) -> Array[CollisionShape3D]` — boxes for the walls (one per wall, the door's wall split round an open doorway), one for the roof.
  - `static func gate_tower(kit, f, variety, opts) -> void` and `gate_tower_shapes(...)`.

- [ ] **Step 1: Write the failing tests:** `test_a_house_paints_only_from_the_palette` (every vertex colour is a `KerzentalPalette` colour or a `SpacePalette.shade` of one); `test_a_closed_house_is_solid_at_its_door` (a ray from 2 m in front at 1 m height into the door hits a shape); `test_an_open_house_lets_you_in` (the same ray passes); `test_a_dark_house_has_no_lit_glass`; `test_the_same_variety_builds_the_same_house` (vertex arrays equal twice).
- [ ] **Step 2: Run** it. Expected: FAIL.
- [ ] **Step 3: Implement**, porting the concept's `house()`, `win()`, `door()`, `claws()` numbers.
- [ ] **Step 4: Run** `test_town_house.gd`; add `town_house.gd` to the style test's painting files and run `test_visual_style_rules.gd`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(world): Kerzental's houses`.

### Task 9: Landmarks and Christmas dressing

**Files:**
- Create: `who-knows/src/world/town_landmarks.gd`, `who-knows/src/world/christmas_looks.gd`
- Test: `who-knows/test/unit/test_christmas_looks.gd`

**Interfaces:**
- Produces `TownLandmarks` (each `(kit, f, variety, opts)` plus a `_shapes` twin): `church` (tower, onion dome, nave, open double door), `inn` (salmon, gold star sign), `rathaus` (white, clock, balcony, flags, lattice mast; returns the mast-top's local position for the beacon light), `barricade`.
- Produces `ChristmasLooks`: `bulbs(points: PackedVector3Array, colours: PackedColorArray) -> MultiMeshInstance3D` (emissive spheres, radius 0.06, energy 1.5); `roofline(...)`, `strand(a: Vector3, b: Vector3, sag: float, variety: float) -> PackedVector3Array` (bulb points), `wreath`, `arch`, `lantern(kit, f, variety, lit: bool, spiral: Color)`, `stall(kit, f, variety, smashed: bool)`, `market_tree(kit, f, scale: float, bulbs: int, down: bool)` (the old 4-9 m fir from `fir_mesh`'s former tiers, kept here as `ChristmasLooks.FRIENDLY_FIR_*` constants), `snowman(kit, f, broken: bool)`, `hoof_trail(kit, from: Vector3, to: Vector3, variety)`.
- Every choice that differs by state takes a bool, never reads a state.

- [ ] **Step 1: Write the failing tests:** `test_a_strand_sags_between_its_ends` (middle point lowest, ends exact); `test_bulb_energy_is_near_1_5`; `test_the_market_tree_is_the_friendly_fir` (its height at scale 1.0 is 9.6 m ± 0.5, not a spruce); `test_a_fallen_tree_has_no_bulbs`; `test_dressing_paints_only_from_the_palette`.
- [ ] **Step 2: Run** it. Expected: FAIL.
- [ ] **Step 3: Implement**, from the concept's `church`, `inn`, `rathaus`, `barricade`, `bigTree`, `strand`, `stall`, lantern, snowman and `hoofTrail` code.
- [ ] **Step 4: Run** `test_christmas_looks.gd` and `test_visual_style_rules.gd` (both files added to its painting list). Expected: PASS.
- [ ] **Step 5: Commit** `feat(world): Kerzental's landmarks and Christmas dressing`.

### Task 10: The layout, built; Checkpoint B

**Files:**
- Modify: `who-knows/data/places/kerzental.json` (the town)
- Modify: `who-knows/src/world/place_field.gd` (`_build` dispatches a layout with `"town"` to `_build_town`)
- Create: `who-knows/src/world/kerzental_build.gd` (the town from its layout: `static func build(node: Node3D, terrain: WorldTerrain, place: PlaceDesign, layout: Dictionary, attack: bool) -> void` and `static func rebuild_dressing(node: Node3D, terrain, place, layout, attack: bool) -> void`)
- Test: `who-knows/test/unit/test_kerzental_build.gd`

**Interfaces:**
- Layout keys (metres round the place, re-centred from the concept's `V` (-40, 50); north is the concept's -z): `"town": true`, `"streets": [[x0, z0, x1, z1, width], ...]`, `"rows": [{"from", "to", "side", "depth", "s0", "s1", "seed", "shops", "first": {...}}]` as the concept's `row()`, `"houses"` for one-offs, `"church"`, `"inn"`, `"rathaus"`, `"gates"`, `"tree"`, `"stalls"`, `"lanterns"`, `"strands"`, `"arches"`, `"lights"` (≤ 12: `{"at", "colour": "warm"|"red"|"green"|"blue", "energy", "range"}`), `"barricades"`, `"hoof_trails"`, `"track"` (Task 5's, plus `"posts": 28`, `"lanterns_for": 140`).
- The node's children: `Shells` (houses, landmarks, one `StaticBody3D` with every `_shapes` twin, `BodyProxy.LAYER`), `Dressing` (everything `rebuild_dressing` replaces), `Lights`, `Beacon` (the mast's red light, blinking on a 1.6 s cycle).
- Shells are stood on the lowest ground under their footprint (as `PlaceField`'s `FOOT_STEP`).

- [ ] **Step 1: Port the layout:** translate the concept's `buildVillage` rows, streets and one-offs into `kerzental.json`.
- [ ] **Step 2: Write the failing tests:** `test_kerzental_has_three_streets_and_four_open_buildings`; `test_houses_number_30_to_40`; `test_lights_are_at_most_12`; `test_every_piece_is_a_child_never_a_member` (no descendant of the node is in `Universe.EXTERIOR_SPACE`); `test_no_house_stands_on_the_track_or_the_pad`.
- [ ] **Step 3: Run** it. Expected: FAIL.
- [ ] **Step 4: Implement** `KerzentalBuild` and the dispatch, building restored for now.
- [ ] **Step 5: Run** `test_kerzental_build.gd`, `test_place_field.gd`, `test_floating_origin_scene.gd`. Expected: PASS.
- [ ] **Step 6: Render** every outdoor spot (Task 6) beside the concept's same views, and run the sweep. If any spot is under 80 fps, batch dressing per kind into MultiMeshes first.
- [ ] **Step 7: Checkpoint B.** Show the owner the side-by-sides and the fps table. **Stop until they approve.**
- [ ] **Step 8: Commit** `feat(world): Kerzental stands on Kindl`.

## Part C: under attack, and the rooms

### Task 11: KerzentalState and the attack

**Files:**
- Create: `who-knows/src/world/kerzental_state.gd`
- Modify: `who-knows/src/world/kerzental_build.gd` (the attack's seeded choices), `who-knows/scenes/flight_test.gd` (load, save, flip)
- Test: `who-knows/test/unit/test_kerzental_state.gd`, `who-knows/test/unit/test_kerzental_build.gd`

**Interfaces:**
- Produces: `class_name KerzentalState extends RefCounted`, `signal changed`, `var attack := true`, `func set_attack(on: bool) -> void` (emits `changed` when it changes), `func to_dict() -> Dictionary`, `static func from_dict(d: Dictionary) -> KerzentalState` (missing key → under attack). Saved as part `"kerzental"` beside `"wadoo"`. `flight_test.gd` connects `changed` to `KerzentalBuild.rebuild_dressing` on the loaded node; a debug key (F9, unless taken; check the scene's input map) flips it.
- The attack's shares (§6.4), each from the piece's own seed: strings dead 0.7; bulbs out on the rest 0.18; stalls smashed 0.7; houses dark 0.6; boarded 0.3 of their windows; door claws 0.45, planks 0.25; lanterns dark 0.55; warm lights off 0.5, coloured 0.9; the tree down; the snowman broken; barricades and hoof trails only under attack.

- [ ] **Step 1: Write the failing tests:** `test_an_old_save_starts_under_attack` (`from_dict({})`); `test_restored_round_trips`; `test_flipping_rebuilds_only_the_dressing` (the `Shells` node and its `StaticBody3D` are the same instances, by `get_instance_id`, before and after); `test_under_attack_the_tree_is_down_and_dark`; `test_attack_shares_hold` (over the village, dark houses 50-70%, dead strings 60-80%).
- [ ] **Step 2: Run** both files. Expected: FAIL.
- [ ] **Step 3: Implement** the state, the save part, the flip and the attack dressing.
- [ ] **Step 4: Run** `test_kerzental_state.gd`, `test_kerzental_build.gd`, `test_save_game.gd`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(world): Kerzental under attack, saved`.

### Task 12: The four rooms; Checkpoint C

**Files:**
- Create: `tools/blender/kerzental_rooms.py`, `who-knows/assets/kindl/church.glb`, `inn.glb`, `rathaus.glb`, `home.glb`
- Create: `who-knows/src/world/kerzental_rooms.gd`
- Modify: `who-knows/src/world/kerzental_build.gd` (put each room in its open building's frame)
- Test: `who-knows/test/unit/test_kerzental_rooms.gd`

**Interfaces:**
- Produces: `class_name KerzentalRooms` after `WadooRooms`: `SCENES` for the four, the same empties (`lamp_<n>`, `col_<name>`, `floor_<name>`), painted from `KerzentalPalette` by material name, `static func put(room: StringName, holder: Node3D, f: Transform3D, attack: bool) -> Node3D`. Lamps warm, no shadows, `LAMP_ENERGY` 0.8 as Wadoo's. Each room's contents per §6.5; under attack an `attack_<name>` collection is shown and its twin hidden (made in the same `.glb`).
- Follow `tools/blender/README.md`: CC0 only, the room script regenerates the `.glb`.

- [ ] **Step 1: Model** the four rooms with the script, sized to the open buildings' inner walls from Task 8/9.
- [ ] **Step 2: Write the failing tests:** `test_each_room_loads_and_is_lit`; `test_each_room_paints_from_the_palette`; `test_you_can_walk_in` (from 2 m outside the door at 1 m to the room's middle, a shape cast of the avatar's capsule meets no wall, and the floor step is ≤ 0.3 m); `test_attack_shows_the_attack_set`.
- [ ] **Step 3: Run** it. Expected: FAIL.
- [ ] **Step 4: Implement** `KerzentalRooms` and put the rooms in.
- [ ] **Step 5: Run** `test_kerzental_rooms.gd`, `test_visual_style_rules.gd`. Expected: PASS.
- [ ] **Step 6: Render** every spot in both states, the four rooms included, and run the sweep in both states.
- [ ] **Step 7: Checkpoint C.** Show the owner under attack beside the concept, the rooms and the fps table. **Stop until they approve.**
- [ ] **Step 8: Commit** `feat(world): Kerzental's church, inn, town hall and home`.

### Task 12a: The Gasthof and the Badehaus (the owner, Checkpoint C, 2026-12-11)

Spec §6.5a. Concept: `D:/git/whoknows/docs/concepts/kindl-village/bar-and-spa.html` (pool option B, plus two round tubs from option A).

**Files:**
- Modify: `tools/blender/kerzental_rooms.py` (two more rooms), create `who-knows/assets/kindl/gasthof.glb`, `badehaus.glb`
- Modify: `who-knows/src/world/kerzental_rooms.gd` (`SCENES` gains `gasthof`, `badehaus`), `who-knows/src/world/kerzental_build.gd` and `who-knows/data/places/kerzental.json` (the Gasthof replaces one front-only house; the Badehaus and its deck on the lake shore by Seestraße), `who-knows/data/systems/kesdra.json` (a flatten stamp if the shore needs one), `who-knows/test/probes/kerzental.gd` (spots: gasthof_hall, gasthof_room, badehaus_out, sauna, quiet, massage, deck)
- Test: `who-knows/test/unit/test_kerzental_rooms.gd`, `who-knows/test/unit/test_kerzental_build.gd`

**Interfaces:**
- Consumes: `KerzentalRooms.put(room, holder, f, attack)`, `MAX_LAMPS` 4, `wake_nearest` (20 m), the async build's slices (Task 11), `TownHouse` for the Gasthof's shell (open, storeys 3) or a landmark builder of its own.
- Produces: rooms `&"gasthof"` (with an upstairs reached by a stair) and `&"badehaus"` (sauna, quiet room, massage room, deck with the long pool and two tubs); steam `GPUParticles3D` children of the room, `local_coords` true.

- [ ] **Step 1: Model** both in the room script, sized to their shells.
- [ ] **Step 2: Write the failing tests:** the four rooms' tests extended to six (`test_each_room_loads_and_is_lit`, `test_each_room_paints_from_the_palette`, `test_you_can_walk_in` including the Gasthof's stair to each guest room and the Badehaus's door to the deck, `test_attack_shows_the_attack_set`, the real-terrain floor and door test); `test_the_spa_steams_less_under_attack`; `test_houses_are_the_concepts_seventy_six` becomes 75 front-only houses plus the Gasthof; the ≤ 16 active real lights test covers the new spots.
- [ ] **Step 3: Run** them. Expected: FAIL.
- [ ] **Step 4: Implement** the rooms, their places and the steam.
- [ ] **Step 5: Run** `test_kerzental_rooms.gd`, `test_kerzental_build.gd`, `test_kerzental_state.gd`, `test_system_design.gd`, `test_visual_style_rules.gd`, `test_floating_origin_scene.gd`. Expected: PASS (known failures aside).
- [ ] **Step 6: Render** the new spots in both states and the sweep in both states; every reading at least 80.
- [ ] **Step 7: Commit** `feat(world): Kerzental's Gasthof and Badehaus`, then show the owner the renders.

### Task 13: Documents; Checkpoint D

**Files:**
- Modify: `docs/design/worlds/kindl.md` (*Firs and forests*: the spruce, heights, colour, trunk collision, the measured reaches, CLEAR rings round pads; *Kindl's light*: the mist toward night, the town's lights and emissive windows; `KerzentalPalette`; approvals with dates)
- Modify: `docs/superpowers/specs/2026-11-29-snow-moon-design.md` (*Firs*: a pointer to the village spec)
- Modify: `docs/superpowers/specs/2026-12-11-kindl-village-design.md` (as built: the site, the track, the reaches, any calls changed)

- [ ] **Step 1: Write** the documents from what was built and measured.
- [ ] **Step 2: Run** `test_visual_style_rules.gd` (the sheet names what the code uses). Expected: PASS.
- [ ] **Step 3: Checkpoint D.** Walk with the owner, or render for them, from the pad to the square, through the town and down the track into night, both states, with the final fps table.
- [ ] **Step 4: Commit** `docs: Kerzental and Kindl's spruce as built`.

### Task 6a: The forest belt and darker spruce (owner, Checkpoint A, 2026-12-11)

At Checkpoint A the owner agreed to two changes: the spruce read sage-green at dusk (darken them toward black-green), and Kerzental's valley has only scattered stands on open snow, so the track crosses open fields instead of plunging into dense forest as in the concept. A forest belt is planted round the village and along the whole track.

**Files:**
- Modify: `who-knows/src/world/terrain_stamp.gd` (`Kind.FOREST`, appended after CLEAR), `who-knows/src/world/world_terrain.gd` (`may_be_forest`, `in_forest`/`_forest`, `_forest_share` honour FOREST stamps), `who-knows/src/world/system_design.gd` (loader `"forest"`; may overlap any stamp, as CLEAR)
- Modify: `who-knows/data/systems/kesdra.json` (Kerzental's belt), `who-knows/src/world/space_palette.gd` (snow `fir`, `forest`)
- Test: `who-knows/test/unit/test_terrain_stamps.gd`, `who-knows/test/unit/test_kindl.gd`

**Interfaces:**
- Produces: `TerrainStamp.Kind.FOREST`, JSON as CLEAR's (`at`, `radius`, `stretch`, `heading`; no `ground`). Inside its ellipse the forest's noise test passes (forest stands there whatever the noise says); every other forest rule still holds (slope under the forest slope, under the treeline, never on rock, ice, a stream's banks, a lake's shore, or any other stamp's flat or CLEAR). Changes no height. The far forest blend (`forest_share`) treats it as forest too, so the belt reads as a dark band from afar.
- Belt stamps: `kerzental_belt` (a disc round the place, radius 450 m: the village floor's FLATTEN and the pads' CLEARs keep it off their own ground), and `kerzental_belt_<n>` (ellipses along the track as Task 5's `kerzental_track_<n>`, 60 m half wide, the same centres and headings).
- Colours (*starting*, from renders): snow `fir` toward `0e1a14`, `forest` toward `0a120d`, so a spruce at dusk at 30 m reads black-green. `fir_snow` unchanged.

- [ ] **Step 1: Write the failing tests:** `test_a_forest_stamp_plants_forest` (on Kindl, a FOREST disc where `may_be_forest` was false: inside, `in_forest` is true on gentle snow and `firs_of` returns firs; outside unchanged); `test_a_forest_stamp_keeps_other_rules` (no fir on ice or another stamp's flat inside it); `test_a_forest_stamp_changes_no_height`; `test_kerzental_is_ringed_by_forest` (at least 70% of gentle, non-ice sample points 160-400 m from the place, and within 40 m of the track's line from 50 m on, are `in_forest`).
- [ ] **Step 2: Run** `test_terrain_stamps.gd` and `test_kindl.gd`. Expected: the new tests FAIL.
- [ ] **Step 3: Implement** `Kind.FOREST`, the belt stamps and the colours.
- [ ] **Step 4: Run** `test_terrain_stamps.gd`, `test_kindl.gd`, `test_ground_cover.gd`, `test_cover_field.gd`, `test_terrain_golden.gd`, `test_visual_style_rules.gd`. Expected: PASS (known pre-existing failure `test_the_same_chunk_gives_the_same_cover` aside).
- [ ] **Step 5: Re-render** Checkpoint A with `kerzental.gd` (every spot, the sweep) and `kindl_trip.gd` range route; every reading at least 80.
- [ ] **Step 6: Commit** `feat(world): a forest belt round Kerzental, darker spruce`.
