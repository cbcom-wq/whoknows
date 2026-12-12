# Task 12 report: Kerzental's church, inn, Rathaus and home

## Built
- `tools/blender/kerzental_rooms.py` -> `who-knows/assets/kindl/{church,inn,rathaus,home}.glb` (plain shapes, no downloads; restored and attack sets in one file).
- `who-knows/src/world/kerzental_rooms.gd` (`KerzentalRooms`): `put`, `apply`, `frame`, painting from `KerzentalPalette` by material name. Lamps warm, no shadows, LAMP_ENERGY 0.8, on a room-only light layer (they do not spill on the street), distance-faded.
- `kerzental_build.gd`: a `Rooms` node; each room is a slice of its own inside the async build; a flip shows/hides the sets (no reload).
- Parked items: church nave windows now read from inside (pointed lit panes inside each window); the town's one-sided panes are covered by each room's wall lining (the town's back pane sits behind the wall face, so open houses never show DEAD_GLASS from inside); the open house's floor is the model's floor.
- Ground under the buildings: terrain rose up to 0.4-0.85 m through the floors. Added three flatten stamps to `data/systems/kesdra.json` (`kerzental_church_floor`, `kerzental_halls_floor`, `kerzental_home_floor`), FLOOR = 0.2 over the foot; the Rathaus stair has 15 steps of 0.2. `test_system_design.gd` stamp count 67 -> 70 (comment updated).

## Sizes (room inner vs building inner walls; matched by `test_rooms_fit_buildings`)
Church nave 5.1 x 10.6, ceiling 8.7; inn hx 5.45 hz 4.7 (door x 2.875); Rathaus hx 4.7 hz 4.95 (door x -2.0); home hx 3.414 hz 4.660 (door x 0.929); house ceiling 3.4.

## Triangles (base; extras per set)
Church 9538 (+flames 320, pews 816 either state, books 60 attack); Inn 7424 (+flames 56, stools 316/364, boards 96, bedrolls 232); Rathaus 4556 (+chairs 1164/1248, boards 48); Home 5442 (+chairs 560, tree 428, lights 84, wardrobe 104).

## Tests (one file per call)
test_kerzental_rooms 8/8; test_visual_style_rules pass (5); test_kerzental_build 12/12; test_kerzental_state 9/9 (one run failed a single 10 ms frame in stage look-church while another Godot ran; passed alone); test_floating_origin_scene 35/35; test_kindl 25/25; test_system_design: only the pre-existing ranges 6 vs 3 failure remains. Exit-time RID leak lines are pre-existing.

## FPS (1280x720, floor 80)
Worst restored 106 (inn); worst attack 110. Sweep restored: square 127, main 137, back 127, see 119, hover 110, church 116, inn 106, rathaus 113, home 114, hill 139, tracks 126-165, air 198, range 289, orbit 334. Attack: square 141, main 147, back 134, see 124, hover 112, church 122, inn 111, rathaus 116, home 121, hill 141. Extras (altar, porch, bar, hearth, radio, stair, tree, stove) 107-127.

## Renders
`checkpoint-c/<spot>_<restored|attack>.png` for every sweep spot plus 8 extra room spots; logs `sweep_restored.log`, `sweep_attack.log`, `extras_*.log`.

## Deviations
- Rooms' lamps are outside the town's 12 real lights; `test_kerzental_build.gd` and `test_kerzental_state.gd` `_lights()` ignore lights under `Rooms`.
- Three terrain stamps and test_system_design count change (above).
- Probe room spots look along a 60 m extended direction (room-sized target differences lost precision).
- No palette constant added.

## Concerns
- Church ground is flattened only to the foot; walk test uses no terrain collision, so ground steps at doors are checked by the measured offsets (<= 0.16 m outside doors), not by the test.

## Fix round 1
1. Real lights. Each room has at most 4 real lamps per state (`KerzentalRooms.MAX_LAMPS`; church 4 restored / 3 attack, inn 3 / 4, Rathaus 3 / 4, home 3 / 2; the inn's third pendant and the church's third nave lamp only glow). A room is made asleep (lamps not visible); `KerzentalRooms.wake_nearest` (run by a per-room `Lamps` node every 0.25 s) wakes only the one room nearest the camera, if within WAKE_RANGE 20 m of its walls, so the village never shows more than the town's 12 + 4. No shadows kept. The `Rooms` skip is removed from `test_kerzental_build.gd` and `test_kerzental_state.gd` (`_lights()` counts visible lights, so they now see the true total). New tests in `test_kerzental_rooms.gd`: `test_a_room_has_at_most_four_real_lamps_in_either_state`, `test_a_room_made_sleeps_and_the_village_stays_within_its_light_budget` (a made room is asleep; over a 10 m grid of the whole village plus each room's middle, door and inside, at most 16 real lights shine, both states).
2. Terrain test: `test_the_floor_is_over_the_ground_and_the_door_is_a_step` samples Kindl's real ground over each room's footprint (ground at least 0.05 m under the floor) and 0.5/1/2 m outside each door (step at most 0.3), both states. It found the church 4 mm short, so the church room is lifted 0.06 (`KerzentalRooms.LIFT`).
3. Square hump: the halls' flat was a plateau at the hill's level (1.2) with a steep ramp at the square. Now the halls' disc is centred at (-23, 28.5), radius 18, edge 8, `raise` -0.95 (level about 0.2, the street's own), so the ground at the square is within 0.1 m of the old one. `checkpoint-c/square_attack.png` and `square_restored.png` re-rendered: flat as in checkpoint-b. Stamp count stays 70.
4. Church attack set: pews 1, 3, 4, 6 on the west and 2, 5, 7 on the east are toppled (7 of 18, was 3), a vestry door in the east wall is barred with three planks and a pew thrown across it (`attack_barricade`, solid), hymnals strewn. Church model 8494 tri base (+ pews 1884, barricade 396, books 60).

Tests (one file per call): test_kerzental_rooms 11/11, test_kerzental_build 12/12, test_kerzental_state 9/9, test_system_design (only ranges 6 vs 3 fails), test_visual_style_rules 5/5, test_floating_origin_scene 35/35, test_kindl 25/25.
Re-render: `kerzental.gd -- <checkpoint-c> sweep state=restored|attack`, then `spot=<extras>`, no `--headless`, 1280x720.

FPS restored: square 128, main 137, back 126, see 119, hover 109, church 119, inn 107, rathaus 112, home 115, hill 138, track_0 125, track_300 166, track_700 147, track_end 156, air 197, range 296, orbit 344; extras 110-130 (worst inn_bar 110).
FPS attack: square 142, main 149, back 135, see 125, hover 113, church 122, inn 114, rathaus 117, home 123, hill 142, track_0 126, track_300 165, track_700 145, track_end 159, air 198, range 290, orbit 338; extras 113-141.
Worst: restored 107 (inn), attack 113 (hover).
