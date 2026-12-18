# Kindl forest fog Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fog hangs heavy in Kindl's forests, to the look of the Krampus concept image, at no GPU cost.

**Architecture:** A smoothed "forest-ness" (0 to 1) is sampled every 0.5 s from the forest test at the eye and a ring of points round it. `AirMood.mood()` takes it as a last, defaulted argument and, in Kindl's air only (`lit`), thickens the existing exponential fog, raises its aerial perspective and pulls its colour toward the sky's high colour. The look is then tuned from real renders at 1.6 m beside the concept image.

**Tech Stack:** Godot 4.5.1, GDScript, GUT. Godot: `D:\Godot_v4.5.1-stable_mono_win64\Godot_v4.5.1-stable_mono_win64\Godot_v4.5.1-stable_mono_win64_console.exe` (below `<godot>`).

**Spec:** `docs/superpowers/specs/2026-12-17-kindl-forest-fog-design.md`. Work in the worktree `D:\git\whoknows-kindl-fog` (branch `kindl-fog`); never in `D:\git\whoknows`.

## Global Constraints

- Every world but Kindl keeps today's fog **to the bit**: `mood()` with `forest` 0 (the default) returns what it returns today, and `forest` has no effect where `lit` is false.
- Colours come only from palettes: no colour literal in `air_mood.gd` or `forest_fog.gd` (`test_visual_style_rules.gd` enforces it; if it fails, fix the code).
- No new shader, no new palette class, no volumetric fog, no change to falling snow.
- No new node outside the interior, so nothing new for the floating origin (`test_floating_origin_scene.gd` must stay green).
- The 80 fps floor at 1280x720 on the GTX 960; the forest range route already reads 78-84.
- Tests: run only the files that cover the change, from `who-knows`, in PowerShell: `.\run_tests.ps1 '-gselect=test_air_mood.gd'`. Read the summary's `Tests` count (GUT exits 0 on a file that fails to parse). After adding a `class_name`: `<godot> --headless --path who-knows --import`. Do not run the full suite; ask the owner first.
- The look is the owner's to approve from renders; green tests prove structure, not looks.

## Review Focus

1. Walking out of a forest, or across its edge, must thin the fog over seconds, never snap (test: `ForestFog.ease` is monotone, bounded, and never overshoots).
2. Loading or teleporting into a forest must show the fog at once (test: `snap()` takes the sampled value without easing).
3. A flight over the forest (300 m up) must not be pea soup (test: the fog's forest share is 0 by `KINDL_FOREST_TOP` m over the ground).
4. A bare world, space, or a snow world's no-air edge must neither sample the terrain nor change (tests: `lit` false ignores `forest`; the sampler is never called with no air or off snow).
5. The fog must never reach a density that hides everything (test: `fog_density` at `forest` 1 on the ground, at night, stays at or under `KINDL_FOREST_DENSITY_CAP`).

---

### Task 1: ForestFog, the sampler and the easing

**Files:**
- Create: `who-knows/src/world/forest_fog.gd`
- Test: `who-knows/test/unit/test_forest_fog.gd`

**Interfaces:**
- Produces: `class_name ForestFog` (`extends RefCounted`) with
  - `const RING := 60.0` (metres), `const RING_POINTS := 6`, `const EASE_SECONDS := 4.0`;
  - `static func share(inside: Callable, up: Vector3, radius: float) -> float`: the fraction, 0 to 1, of the eye's own direction plus `RING_POINTS` points `RING` m away round it (on a sphere of `radius`) for which `inside.call(dir: Vector3) -> bool` is true;
  - `static func ease_toward(current: float, target: float, delta: float) -> float`: moves `current` toward `target` by the share `1 - exp(-delta / EASE_SECONDS)` of the gap.

- [ ] **Step 1: Write the failing tests** in `test_forest_fog.gd` (`extends GutTest`):
  - `test_all_inside_is_one`: `share(func(_d): return true, Vector3.RIGHT, 1000.0)` equals 1.0.
  - `test_none_inside_is_zero`: the same with `false` equals 0.0.
  - `test_half_space_is_between`: `share(func(d): return d.y > 0.0, Vector3.RIGHT, 1000.0)` is `> 0.0` and `< 1.0` (the ring straddles the plane through the eye).
  - `test_a_pole_gives_a_finite_share` (Review Focus, poles): `share(func(_d): return true, Vector3.UP, 1000.0)` is 1.0, and so is `Vector3.DOWN`.
  - `test_only_the_eye_inside_is_one_over_the_points`: an `inside` that is true only for `dir.is_equal_approx(Vector3.RIGHT)` gives `1.0 / float(ForestFog.RING_POINTS + 1)` within 1e-6.
  - `test_ease_never_overshoots_and_is_monotone` (Review Focus 1): from 0 toward 1 with delta 0.1, 100 steps, each value is `>=` the last and `<= 1.0`; and from 1 toward 0 each is `<=` the last and `>= 0.0`.
  - `test_ease_takes_about_the_ease_time`: after `EASE_SECONDS` of 0.1 steps from 0 toward 1 the value is within 0.01 of `1 - exp(-1.0)`.
  - `test_ease_with_zero_delta_stays`: `ease_toward(0.3, 1.0, 0.0)` equals 0.3.

- [ ] **Step 2: Run to verify it fails**

Run (PowerShell, in `D:\git\whoknows-kindl-fog\who-knows`): `.\run_tests.ps1 '-gselect=test_forest_fog.gd'`
Expected: fails to parse or "ForestFog not declared"; `Tests` count 0 or all failing.

- [ ] **Step 3: Implement `ForestFog` in `forest_fog.gd`.** The ring points: take the tangent frame the way `KindlHerds.herd` does (`SystemDesign.frame_at(dir, 0.0)`, then `frame * Vector3(cos(TAU * k / n), 0.0, sin(TAU * k / n))`, the point `(dir * cos(a) + way * sin(a)).normalized()` with `a = RING / radius`). Normalise `up` first. Doc comment on the file in the project's `##` style saying what it is and that it is pure.

- [ ] **Step 4: Import the new class, run the tests**

Run: `<godot> --headless --path who-knows --import`, then `.\run_tests.ps1 '-gselect=test_forest_fog.gd'`
Expected: all 8 tests pass.

- [ ] **Step 5: Commit**

```bash
git add who-knows/src/world/forest_fog.gd who-knows/test/unit/test_forest_fog.gd
git commit -m "feat(kindl): ForestFog, the forest-ness sampler and its easing"
```

---

### Task 2: `AirMood.mood()` takes the forest-ness

**Files:**
- Modify: `who-knows/src/world/air_mood.gd` (constants near `KINDL_MIST`, line ~110; `mood()` at line ~251)
- Test: `who-knows/test/unit/test_air_mood.gd`

**Interfaces:**
- Consumes: nothing from Task 1 (the value is passed in).
- Produces: `AirMood.mood(air, sun_up, palette, star, altitude := 0.0, warm_up := INF, lit := false, snow_sun := -1.0, nebula_in_air := 0.0, forest := 0.0) -> Dictionary`; same keys as today. New constants, documented in the file's `##` style beside Kindl's:
  - `KINDL_FOREST_FOG := 20.0` (a first guess: the haze at the ground in a forest is about `1 + 20` times Kindl's low-mist haze, trunks gone by roughly 50 m), `KINDL_FOREST_AERIAL := 1.0` (the aerial perspective at full forest), `KINDL_FOREST_TINT := 0.5` (how far the fog colour moves toward the sky's high colour), `KINDL_FOREST_TOP := 150.0` (metres over the ground by which the forest share is gone), `KINDL_FOREST_DENSITY_CAP := 0.08`.
  - All first guesses, tuned in Task 4.

- [ ] **Step 1: Write the failing tests** in `test_air_mood.gd` (palette `P`, star `S`, Kindl's air is `mood(1.0, sun_up, P, S, 0.0, INF, true, 1.0, 0.0, forest)`; `lit` true):
  - `test_forest_zero_is_todays_mood_everywhere`: for `lit` false and true, with air 1.0, sun_up 0.5 and altitude 0 and 500, `mood(..., 0.0)` equals `mood(...)` with no `forest` argument, key by key (`assert_eq(a, b)` on the dictionaries).
  - `test_forest_does_nothing_off_kindl_air` (Review Focus 4): with `lit` false, `mood(..., forest=1.0)` equals `mood(..., forest=0.0)`.
  - `test_forest_thickens_fog_in_kindl_air`: `lit` true, altitude 0: `fog_density` at forest 1.0 is greater than at 0.0 by at least `KINDL_FOREST_FOG * 0.5` times; at 0.5 it is between the two.
  - `test_forest_raises_aerial_and_tints_toward_the_sky`: at forest 1.0, `fog_aerial` is `>=` its value at 0.0, and `fog_colour` is nearer `sky_high` (compare `fog_colour.distance_to`-style on rgb to `P[&"sky_high"]`) than at forest 0.0, by day (`sun_up` 0.8).
  - `test_forest_fades_with_altitude` (Review Focus 3): `fog_density` at forest 1.0 and altitude `KINDL_FOREST_TOP` equals that at forest 0.0 (`assert_almost_eq`, 1e-9 relative: use `fog_density` values); at altitude `KINDL_FOREST_TOP * 0.5` it is between.
  - `test_forest_fog_never_hides_everything` (Review Focus 5): for `sun_up` in [-0.5, 0.0, 0.5, 1.0], altitude 0, forest 1.0, `fog_density <= KINDL_FOREST_DENSITY_CAP` and `> 0.0`.
  - `test_forest_differs_is_seen`: `AirMood.differs(mood(..., forest=1.0), mood(..., forest=0.0), AirMood.APPLY_STEP)` is true.

- [ ] **Step 2: Run to verify it fails**

Run: `.\run_tests.ps1 '-gselect=test_air_mood.gd'`
Expected: the new tests fail (too many arguments to `mood`).

- [ ] **Step 3: Implement.** Append `forest := 0.0` as `mood()`'s last parameter. Inside the `if lit:` block, after the existing `haze *=` line: let `f := clampf(forest, 0.0, 1.0) * (1.0 - smoothstep(0.0, KINDL_FOREST_TOP, altitude))`, then `haze *= 1.0 + KINDL_FOREST_FOG * f`, and clamp `haze` to `KINDL_FOREST_DENSITY_CAP` (the cap applies to the whole Kindl haze, which today never nears it). Keep `f` for below. After `h` is known: `&"fog_aerial"` becomes `lerpf(FOG_AERIAL * h, KINDL_FOREST_AERIAL, f)` where `f` is 0 outside `lit`; `&"fog_colour"` becomes `low.lerp(high, KINDL_FOREST_TINT * f)`. Declare `f := 0.0` before the `if lit:` so non-Kindl paths compute exactly today's values.

- [ ] **Step 4: Run the tests**

Run: `.\run_tests.ps1 '-gselect=test_air_mood.gd'`
Expected: all pass, `Tests` count up by 7 and no failures in the old ones.

- [ ] **Step 5: Run the style rules**

Run: `.\run_tests.ps1 '-gselect=test_visual_style_rules.gd'`
Expected: pass (no colour literal in `air_mood.gd`).

- [ ] **Step 6: Commit**

```bash
git add who-knows/src/world/air_mood.gd who-knows/test/unit/test_air_mood.gd
git commit -m "feat(kindl): AirMood.mood takes a forest-ness and thickens Kindl's fog by it"
```

---

### Task 3: AirMood samples and eases the forest-ness

**Files:**
- Modify: `who-knows/src/world/air_mood.gd` (`_now()` line ~189, `snap()` ~164, `_physics_process()` ~172)
- Test: `who-knows/test/unit/test_air_mood.gd`

**Interfaces:**
- Consumes: `ForestFog.share(inside, up, radius)`, `ForestFog.ease_toward(current, target, delta)` (Task 1); the extended `mood()` (Task 2).
- Produces: on `AirMood`:
  - `const FOREST_EVERY := 0.5`;
  - `var forest_sampler: Callable` (public so tests inject): `(up: Vector3) -> float`, the share 0 to 1 at the focus. Left unset, AirMood builds the real one: on a snow-archetype well with `altitude < KINDL_FOREST_TOP`, `ForestFog.share(inside, _where.up(), terrain.radius)` where `inside(d)` is `terrain.may_be_forest(d) and terrain.in_forest(d, terrain.slope_at(d))` and `terrain` is `_where.terrain_of(_where.well())`;
  - `var forest: float` (the eased value, read by tests);
  - `_now()` passes `forest` as `mood()`'s last argument.

- [ ] **Step 1: Write the failing tests** (use `_mood_at(1.0)`; the fake `body.recipe` is `WorldRecipe.new()`, not snow, so set `body.recipe.archetype = WorldRecipe.Archetype.SNOW` where a test needs a snow well, and inject `mood.forest_sampler`):
  - `test_snap_takes_the_forest_at_once` (Review Focus 2): a snow well, `forest_sampler = func(_up): return 1.0`; after `mood.snap()`, `mood.forest` is 1.0 and `mood.last_mood.fog_density` is greater than with a sampler returning 0.0.
  - `test_the_forest_eases_in_on_the_beat`: after a snap at 0.0, switch the sampler to 1.0 and call `_physics_process(AirMood.FOREST_EVERY)` once: `forest` is `> 0.0` and `< 0.5`; after enough calls (100 x `FOREST_EVERY`) it is within 0.01 of 1.0.
  - `test_no_sampling_off_snow_or_with_no_air` (Review Focus 4): a counting sampler on a non-snow well (air 1.0) is never called through `snap()` and a `_physics_process`; on a snow well with air 0.0 likewise; `forest` stays 0.0.
  - `test_the_sampler_is_not_called_high_over_the_ground`: a snow well with `altitude_now = AirMood.KINDL_FOREST_TOP * 2.0`: counting sampler never called, `forest` eases to 0.

- [ ] **Step 2: Run to verify it fails**

Run: `.\run_tests.ps1 '-gselect=test_air_mood.gd'`
Expected: new tests fail (`forest` and `forest_sampler` not found).

- [ ] **Step 3: Implement.** `_forest_target()` returns 0 unless the well's recipe archetype is SNOW, air `> 0.001` and altitude `< KINDL_FOREST_TOP`; else `forest_sampler.call(_where.up())` if the sampler is valid, otherwise the real one above. `snap()` sets `forest` to the target, then applies. `_physics_process` keeps a second timer: every `FOREST_EVERY` it refreshes `_forest_goal` from `_forest_target()`; on every `APPLY_EVERY` beat `forest = ForestFog.ease_toward(forest, _forest_goal, APPLY_EVERY)` before `_now()`. A forest value that changes `_now()` is applied by the existing `differs()` test, so nothing else changes in the tick.

- [ ] **Step 4: Run the tests**

Run: `.\run_tests.ps1 '-gselect=test_air_mood.gd'`
Expected: all pass.

- [ ] **Step 5: Run the wiring and floating-origin tests**

Run: `.\run_tests.ps1 '-gselect=test_hud_scene_wiring.gd'` and `.\run_tests.ps1 '-gselect=test_floating_origin_scene.gd'`
Expected: pass, counts unchanged from before this task.

- [ ] **Step 6: Commit**

```bash
git add who-knows/src/world/air_mood.gd who-knows/test/unit/test_air_mood.gd
git commit -m "feat(kindl): AirMood samples the forest round the eye and eases the fog by it"
```

---

### Task 4: Render, compare with the concept, tune (the owner's checkpoint)

**Files:**
- Modify: `who-knows/src/world/air_mood.gd` (the five `KINDL_FOREST_*` constants only), and if the probe lacks it, `who-knows/test/probes/kindl_render.gd` (print `forest` with the `air` line, ~line 944)
- No new tests; this is judged by eye.

**Interfaces:**
- Consumes: the working feature (Tasks 1-3).
- Produces: tuned constants; renders in `docs/concepts/kindl-fog/renders_v1/`; fps readings.

- [ ] **Step 1: Make the render dir and render the forest views**

Run (PowerShell, no other Godot running, **no `--headless`**):
`<godot> --path D:\git\whoknows-kindl-fog\who-knows --resolution 1280x720 --script res://test/probes/kindl_render.gd -- D:\git\whoknows-kindl-fog\docs\concepts\kindl-fog\renders_v1 only=forest_eye,forest_edge,dusk_kindl,night_kindl,kindl_eye_sun,kindl_eye_away`
Expected: a PNG per view and an `air` line each; the forest views print a `forest` value near 1 (add it to the probe's `air` line if missing), the open-snow views near 0.
Run `--import` once first in this worktree.

- [ ] **Step 2: Compare to `docs/concepts/krampus/Snowy Forest Showdown with Krampus.png`.** Read each PNG. The target: a blue-grey wall, trunks gone by about 40-60 m, the nearest trees, rocks and bushes still sharp, the fog lit rather than black at night, the sky not a flat grey. Adjust only `KINDL_FOREST_FOG`, `KINDL_FOREST_AERIAL`, `KINDL_FOREST_TINT` (and `KINDL_FOREST_TOP`, `KINDL_FOREST_DENSITY_CAP` if needed), re-render, repeat until close; keep each round's renders in `renders_v<n>`.

- [ ] **Step 3: Check the contrasts.** Render the village and the landing pad (`kindl_eye_*`, the village view in `kindl_render.gd`) and confirm they keep today's thinner mist and are not hidden. If a pad or the village reads as fog, say so to the owner and do not tune around it.

- [ ] **Step 4: Measure the frame cost.** Run `only=forest_seated,forest_200m_seated` twice in one session, with `KINDL_FOREST_FOG` at 0.0 (baseline) and at the tuned value; record both fps. Expected: equal within noise and at or above 80. If under 80, report it with the baseline and stop.

- [ ] **Step 5: Show the owner.** Send the best renders next to the concept image (`SendUserFile`) with the fps numbers. Ask whether the fog reads as the concept, and whether the flat-veil limit (uniform across the view, no billows or ground band) calls for step B (ground-mist sheets, the spec's approach B). **Do not build B in this plan**: if the owner wants it, it gets its own plan.

- [ ] **Step 6: Commit** the tuned constants and the probe tweak (the renders stay untracked, as the other concept renders are)

```bash
git add who-knows/src/world/air_mood.gd who-knows/test/probes/kindl_render.gd
git commit -m "feat(kindl): tune the forest fog from renders against the Krampus concept"
```

---

### Task 5: Record it in the world sheet

**Files:**
- Modify: `docs/design/worlds/kindl.md` (the *Weather* bullet near line 123, and *Kindl's light*)

- [ ] **Step 1: Add a *Forest fog* bullet** under *Weather* (and a line in *Kindl's light* beside the low mist) saying: what it is (forest-ness from the forest test at the eye and a ring, eased over `ForestFog.EASE_SECONDS`, thickening the exponential fog, raising aerial perspective, tinting toward the sky's high colour, in Kindl's air only, gone by `KINDL_FOREST_TOP` m up); the tuned values; the fps readings from Task 4; the concept image it follows; the owner's date and word on it; the known limit (uniform across the view; the forest seen from a clearing is no foggier than the clearing); that a weather state is part 2 and that ground-mist sheets (approach B) are the next step if asked for.

- [ ] **Step 2: Run the covering tests once more**

Run: `.\run_tests.ps1 '-gselect=test_air_mood.gd'`, `'-gselect=test_forest_fog.gd'`, `'-gselect=test_visual_style_rules.gd'`
Expected: all pass.

- [ ] **Step 3: Commit**

```bash
git add docs/design/worlds/kindl.md
git commit -m "docs(kindl): the sheet records the forest fog"
```
