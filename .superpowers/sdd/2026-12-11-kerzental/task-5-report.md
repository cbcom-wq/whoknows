# Task 5 report: the site, the place and its stamps

## Site
`kindl_fields.gd near=-5.342,-50.959 sun=8 sun_tol=4` finds only high-WADIS sites 3.9-4.2 km off, none with ice, and the
valley beside the nearest dusk site (6.164, -28.421, sun 9.8) opens toward the sun (every night-ward bearing is a
20 deg rms climb). So I widened to `sun=9 sun_tol=6 wadis=0 wadis_tol=180 show=1000` (a new `show=` option on kindl_fields.gd,
default 25) and ranked all 285 sites by `kerzental_track.gd sites=<that output>` (gentlest 2 km line within 35 deg of the anti-sun).

Chosen, from the probe:
`sample lat 61.233 lon -37.358 ... sun 8.2 ... ice within 300 m: yes` (wall and ice from kindl_fields; best of the sites with ice).
- lat 61.233, lon -37.358; floor 15.1 m; sun 8.24 deg up (dusk), bearing 252.8; anti-sun 72.8.
- ice within 300 m (a frozen lake the track crosses a short stretch of), wall 150+ m (kindl_fields), 20 m-baseline slope under 2.7 deg within 141 m after the floor stamp.
- It is 8.2 km round Kindl from `landing` (the spec said about 1.7 km; no dusk site is nearer than about 3 km and the near ones have bad tracks). Concern below.
- heading -5 (so the Seestrasse end, at place bearing 58, lies at world bearing 53, night-ward).

## Track
From (96, 60) at place bearing 60 (world 55, 18 deg off the anti-sun), length 1800 m. 30 m steps: rms grade 8.5, max 17.5 deg
(the best of the 35-deg window; the whole country is rough: other bearings 10-20 rms). Sun along it: -4.3 at 1.5 km, -8.1 at 1.98 km,
about -7 at its 1.8 km end (under -5). It crosses about 180 m of frozen lake (the track ground paints over the ice).

## Stamps (data/systems/kesdra.json, p3.m1)
`kerzental_floor` flatten r141 edge60 keep0.3 at the place; `kerzental_pad_clear` (clear r66) and `kerzental_pad` (flatten r26 edge4 raise0.15 ground pad)
at east -181, north -152 (236 m out at place bearing 230, the flattest ground outside the floor's 201 m reach: 9 m of relief in a 30 m disc, the south
direction itself has 27 m); `landing_clear` (clear r100 = landing_ground 60 + 40); `kerzental_track_0..29`: clear, ground `track`, radius 50, stretch 12.5 (4.0 m half wide), heading 60,
centres every 60 m from 30 m along the line. Place `kerzental` (heading -5, beacon) added. Layout stub `data/places/kerzental.json` (pad, track).
SpacePalette snow entry gains `pad` a8a49c and `track` b9bcc8 (stamp grounds must be in the palette; `pad` was missing too).

Deviations from the brief:
1. Pad is at (-181, -152), not (0, -180): floor reach is 141+60 = 201, so a pad at 180 would overlap the blend; at 236 straight south the ground has 27 m of relief.
2. Track ellipses are 4.0 m half wide with 60 m spacing (not 3.2 m half wide, 5 m overlap): at the junction of two 100 m ellipses the clear width pinches
   (3.2 half wide at 95 m spacing gives 1.0 m; at 60 m spacing 2.56 + the radial 2 m margin about 2.85), and the fir test (none within 3.2 m of the line) failed at 2.3, 3.2 and 3.06 m.
   4.0 m half wide at 60 m passes. Task 10 should draw the track about 8 m wide at most, pinching to 6.4.

## Check 1 (overlap rule)
`SystemDesign._overlap_problems` refused a CLEAR enclosing or overlapping a FLATTEN. Rule: a CLEAR is exempt (it changes no height). Test `test_a_clear_may_overlap_any_stamp` in test_system_design.gd (also asserts two overlapping flattens still fail).
## Check 2
`test_kerzentals_clear_stamps_load_from_the_real_design` (test_kindl.gd): the real kesdra.json through SystemRecipe/SystemDesign: design.problems empty; kind CLEAR, stretch 12.5, heading 60, radius 50, ground track.

## TDD
RED (kesdra.json stashed): test_kindl 5 new tests failed (place null / clear stamps missing), test_place_contacts `test_kerzental_has_a_beacon` failed.
GREEN: test_kindl.gd 24/24, test_place_contacts.gd 5/5, test_terrain_stamps.gd 21/21, test_terrain_golden.gd 5/5 (Kindl is not pinned there). test_system_design.gd 24/25: the one failure
(`ranges` 6 vs 3 in a plan-values test) is pre-existing, identical with my changes stashed. In test_system_design.gd I changed the pinned Kindl stamp count 2 -> 36.
Tests added: dusk line (sun 0-15; actual 8.24), floor gentle (20 m slope under 8 deg within 135 m), no fir within 141 m of the place or 3.2 m of the track line (2 m samples), firs 40 m off both pads, beacon.

## Files
data/systems/kesdra.json, data/places/kerzental.json, src/world/system_design.gd, src/world/space_palette.gd, test/unit/test_kindl.gd, test_place_contacts.gd, test_system_design.gd,
test/probes/kerzental_track.gd (new: site, pad and track evaluation, `sites=` search), test/probes/kindl_fields.gd (`show=`).

## Concerns
- The site is 8.2 km from `landing`, not 1.7 km (the spec's arrival story: the player flies there instead).
- Pad is SW of the village, not straight south; Task 10 should orient the south gate road to it (or choose heading). Heading -5 was chosen for the track, not the pad.
- The track crosses about 180 m of ice; its sun at the end is about -7 (not measured at exactly 1800 m).
- Track stamps are 30 CLEARs; cost of stamp_clear per fir candidate there not measured (no render run).
- Pad colour a8a49c is a guess; the owner has not seen it.
