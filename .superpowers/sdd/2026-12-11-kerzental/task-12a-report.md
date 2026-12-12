# Task 12a report: Kerzental's Gasthof and Badehaus

Status: done, with concerns (below). Commits on `kindl-village`: see the end of this file (filled by the hand-off).

## What was built and where

- **Rooms** in `tools/blender/kerzental_rooms.py` (new `gasthof()`, `badehaus()`, shared helpers `slab`, `upper_lining`, `rail`,
  `doorway`, `partition`, `bed`, `lounger`, `stoop`, ...), exported to `who-knows/assets/kindl/gasthof.glb` and `badehaus.glb`.
  Triangles: Gasthof 15342 base + sets (about 20.4k with the largest of each state); Badehaus 11472 base + sets (about 14k).
- **Gasthof**: replaces **row 23's first house `row23_0`** (the market square's south-east corner, was 6.0 x 9.1 m, 3 storeys): now
  10.4 x 10.0 m, 3 storeys, timber, hollow to its eaves, door facing the Hauptstrasse side, visible from `square` (right of frame).
  Beer hall (two long tables with benches, Stammtisch, tap counter with brass taps and steins, barrels, tiled stove, Herrgottswinkel,
  antlers, pendants, garlands); a stair along the east wall to the first floor (17 treads, 0.206 rise), a landing, two guest rooms
  (A one bed, B two beds) with beds, washstands, wardrobes, rugs, candles; a second stair along the front wall to the second floor
  (14 treads), a suite and a store. Outside: balcony over the door, hanging sign with a stag, garlands, flower boxes, a stoop.
  Under attack: benches and stools toppled, garlands cut, windows boarded, room A barricaded, duvets on the floor, hall lamps 2.
- **Badehaus** (kind `spa`, 12 x 8 m, id `badehaus`): entry hall (bench, robes, towels, rug), pine **sauna** (three tiers, iron
  stove with stones, bucket, thermometer), **quiet room** (three loungers, tea table, spruce tubs, a wide lake window, glazed
  back doorway), **massage room** (padded table, tray and brazier of hot stones: emissive `ember` stones restored, cold `cobble`
  under attack; oils shelf, towels, candles). Behind it a **deck** (19 x 10.3 m, on piles down into the bank) with ONE long
  stone-edged pool (10.4 x 3.0 m, snow-capped boulder kerb) and TWO round wooden hot tubs (r 1.3) beside it, seven lantern
  posts, loungers, rail along the lake edge, snow banks. Under attack: sauna barricaded, windows boarded, loungers overturned,
  most lanterns out, stones cold, steam thin.
- **Steam**: `GPUParticles3D` (`Steam_<n>`, `local_coords`, built-in `ParticleProcessMaterial`, `StandardMaterial3D` unshaded
  billboard quad with a radial gradient sprite, distance fade, no ShaderMaterial), one per `steam_*` empty in the model.
  Particle counts: restored 3 emitters = 17 particles (pool 9, tubs 4 each); attack 2 emitters = 8 (4 each).
  Set `restored_steam` / `attack_steam` follow the state.
- **Lamps**: Gasthof 4 restored (hall x3, landing) / 2 attack; Badehaus 4 restored (hall, sauna, quiet, massage) / 2 attack.
  Hot stones and stove fires are emissive, not lights.
- **Plumbing**: `TownHouse` opts `hollow`, `back_door`, `sink`, claws on the ajar leaf; `KerzentalBuild` row `over`, `kind`, `peak`,
  `_peak`, room pre-load slices; `KerzentalRooms` `HOUSE_ROOMS`, `CENTRE`, `model()` cache, steam; palette `PINE`, `PINE_DARK`,
  `WATER`, `STEAM*`; layout `data/places/kerzental.json`.
- **Stamps** in `data/systems/kesdra.json`: `kerzental_baths_floor` (flatten, radius 14.6, edge 12, level -1.0) and
  `kerzental_baths_clear` (clear, radius 28) at the Badehaus. 72 stamps now (test and comment updated).

## Deviations and decisions to know about

1. **Badehaus site.** There is no lake near Seestrasse: the only lake's shore is 160-250 m east of Seestrasse's end, beyond forest.
   The Badehaus therefore stands on the real shore beside forest track 3 at about (299.9, 166.7), front to the track, deck toward the
   lake. Spruce are kept off by its clear stamp and the track's own; `test_no_house_stands_on_the_track_or_the_pad` holds.
2. **Frame tilt.** 340 m from the place's middle the place frame is tilted against the sphere by 0.05 m per m. So both new houses stand on
   the *highest* ground under their footprint with a plinth sunk into the slope (`peak` + `sink`), and each door has a stone stoop
   (`stoop()`). The Gasthof needs this too: a flatten stamp for it would break the stamp-overlap rule against the church's.
   The deck's under-structure runs 2 m down into the bank.
3. A flatten stamp for the Gasthof was not added (see above); `square`, `see`, `back` were re-rendered and show no hump.
4. Test-only: the walk tests ignore the other state's town (both are built in one physics world); `test_you_can_walk_in`'s
   "outside is a step" check is skipped for the two stoop rooms and replaced by a descent check in the floor/door test.
5. `test_the_town_still_says_four_open_rooms_in_its_pieces` renamed (six).

## Tests (one file per call)

| file | result |
|---|---|
| test_kerzental_rooms | 15/15 (new: stairs reach every guest room, door-to-deck, spa steams less under attack, deck over the ground) |
| test_kerzental_build | 12/12 (open pieces now six, 76 houses holds, spa and gasthof stand on the highest ground) |
| test_kerzental_state | 9/9 (worst slice 9.05 ms, look-church; room loads and the steam sprite are slices of their own) |
| test_system_design | 24/25: only the known `test_wadis_pins_its_plan` (ranges 6 vs 3). One extra transient failure once (an empty problem string) did not repeat in four later runs |
| test_visual_style_rules | 5/5 |
| test_floating_origin_scene | 35/35 |

## Frame rates (1280x720, GTX 960, floor 80)

Restored: square 127, main 137, back 126, see 118, hover 110, church 118, inn 108, rathaus 112, home 115, gasthof_hall 118,
gasthof_room 112, badehaus_out 154, sauna 121, quiet 115, massage 148, deck 147, hill 138, track_0 124, track_300 163, track_700 141,
track_end 93, air 92, range 102, orbit 251. **Worst 92 (air).**

Attack: square 140, main 147, back 134, see 124, hover 112, church 122, inn 113, rathaus 115, home 122, gasthof_hall 126,
gasthof_room 119, badehaus_out 156, sauna 125, quiet 123, massage 157, deck 153, hill 138, track_0 125, track_300 165, track_700 146,
track_end 159, air 197, range 290, orbit 328. **Worst 112 (hover).**

The restored sweep was cut off by a tool timeout after track_0 and its remaining spots were run as one list appended to the same log
(marked in `sweep_restored.log`).

## Renders

`checkpoint-12a/`: `<spot>_restored.png` and `<spot>_attack.png` for gasthof_hall, gasthof_room, badehaus_out, sauna, quiet,
massage, deck, and the re-renders square, see, back; `sweep_restored.log`, `sweep_attack.log`; `sw/` holds the sweep's own PNGs.
Inspected: no black or blown-out frames, nothing floating or sunk, no terrain through floors, steam reads as soft puffs.

## Concerns

- The Gasthof's first-floor guest rooms and the sauna are dim/plain compared to the hall (one lamp per floor); the sauna's stove
  glow faces the wall.
- Houses far from a place's middle tilt against gravity (0.05 per m); the Badehaus floor is visibly sloped relative to the bank.
- Not done: no skill or docs changes beyond a short "as built" note in spec section 6.5a.

## Fix round 1

Changes: pool basin lowered to y-0.25 and the water raised to y+0.14 (a hand under the 0.3 m kerb), same pale `water` as the tubs;
Gasthof slabs plastered underneath with beams under the first-floor ceiling, a sill with two glowing candles at each guest-room
window, lamps now hall a, hall c, rooms (first floor), suite (second floor) (attack: hall + rooms); sauna stove stones emissive
`ember` (cold `cobble` under attack); steam now 0.45-0.9 m sprites, density 1.2 (restored 39 particles, attack 13),
turbulence, widening and thinning as they rise (palette `STEAM_THIN`); probe `sauna` moved to the back corner looking at tiers and
stove, `gasthof_room` looks at window, wardrobe, washstand and bed; build test asserts 74 front-only + home + gasthof and no `row23_0`;
rooms test asserts every stoop ends on the ground (each drop at most 0.3 m).

Tests (one file per call): test_kerzental_rooms 15/15, test_kerzental_build 12/12, test_visual_style_rules 5/5,
test_floating_origin_scene 35/35. Renders: `probe kerzental.gd -- <out> spot=badehaus_out,deck,gasthof_room,sauna,gasthof_hall,massage,quiet state=<restored|attack>`
(no --headless, 1280x720, no other Godot running); PNGs overwritten in checkpoint-12a, fps in `fix1_fps.log`.

fps restored: badehaus_out 159, deck 148, gasthof_room 113, sauna 116, gasthof_hall 121, massage 150, quiet 115.
fps attack: badehaus_out 161, deck 155, gasthof_room 121, sauna 123, gasthof_hall 127, massage 160, quiet 125. Lowest 113.
