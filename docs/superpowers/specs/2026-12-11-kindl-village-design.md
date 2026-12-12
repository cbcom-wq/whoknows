# Kerzental: Kindl's village and its forest

**Status:** approved by the owner, 2026-12-11. The first of four designs from the owner's brief
*Christmas Moon: The Krampus Awakening* (2026-12-11). The order the owner agreed: (1) this one, the
village and its forest; (2) the Krampus; (3) the villagers; (4) the mission.

**Concept (approved look):** *Kindl Village Concept v2*,
https://claude.ai/artifact/WPysgT1qcN6VKwFs3F4h4C (source `docs/concepts/kindl-village/index.html`
on main, untracked; v1, the first approved village, is `index-v1.html` and
https://claude.ai/artifact/7fW1CJ5iJMoGfocEH15nH2). The owner on v2: "Generally looks good", then
asked for taller, more foreboding forests over all of Kindl, and on the forest version: "Yeah looking
good". **Where this spec and the concept disagree:** the concept is the layout and the look (positions,
sizes, rows, colours, the village's 135 m ring); the spec is the world-scale rule (distances on the
moon, the 1-2 km into night, the frame budget). The concept squeezes world distances, never the town.

**Binding:** `docs/design/visual-style.md` §0 and §8, Kindl's sheet `docs/design/worlds/kindl.md`, the
80 fps floor (1280 × 720, GTX 960), the floating origin, CLAUDE.md.

## 1. Why

Kindl is built and in main (snow-moon, 12c965a): land, snow, firs, the middle look, but no people
and no towns. The brief makes Kindl a story: a distress call brings the player to one Bavarian
village that the Krampus, a native species the Overseers woke, have attacked. Everything later in
the brief (the Krampus, the villagers, the mission) needs a place to stand: this village, and the
forest it backs onto, which is where the Krampus come from.

The village has to read two ways from the same buildings: a fairytale Christmas town (the concept's
*Restored*) and a town under siege (*Under attack*). The forest has to read as the Krampus's: tall,
dark, closing over you, falling into night as you walk east.

## 2. Goals, non-goals, anti-goals

**Goals**
- One Bavarian Christmas village on Kindl, built in code the way Wadoo was, matching concept v2's
  look from the same camera spots.
- It stands on a valley site on the **dusk line**: Kindl does not spin, so the village is in fixed
  golden dusk light, and east of it the land runs into night and the dark quarter.
- **Three streets:** the main street into the market square (tree, stalls), the back street, and
  Seestraße toward the water and out east to the forest track.
- **Four open buildings** you walk into: the church, the inn (the refuge), the town hall (the
  distress signal's source, with its signal mast), one home. The other 30-40 houses are solid fronts
  with lit windows.
- **Colourful Christmas lights:** strings in saturated red, gold, green, blue, pink, teal and orange,
  wreaths, light arches over the ways in, garlands on lamp posts, warm window light and lamp pools.
- **Two built states,** *restored* and *under attack*, from one layout.
- **Kindl's forests, taller and more foreboding, over all of Kindl** (the owner, 2026-12-11): dark
  spruce 15-30 m, bare below, so the forest closes over you.
- **A forest track** from Seestraße east into the trees, toward night.
- The village is findable: a beacon on the scanner from orbit.

**Non-goals** (each is a later design)
- The Krampus (design 2). The concept's amber eyes in the trees are a mood marker only, not built here.
- The villagers (design 3): no people, no NPC paths, no dialogue. The open rooms are empty of people.
- The mission (design 4): no distress message text, no objectives, nothing that flips the state in play.
- The other 11 town sites, the Overseer facility, the caverns.
- Volumetric fog (tried on Kindl, dropped: murky and dear).

**Anti-goals** (failing these fails the design even if it runs)
- **A village that reads as space's chunky style** or as Wadoo in snow. It is Kindl's look: the
  middle look, colour from bulbs, warm windows against the blue.
- **Christmas lights that wash to white** (the look test's lesson: keep bulb energy near 1.5).
- **Under 80 fps** anywhere in the village or on the track at eye height.
- **A forest so black it reads as a hole:** foreboding, but trunks and snow on the tier tops still read
  under the twilight.
- **Cheerful-only:** under attack must read as frightening at a glance, from the street.

## 3. Approaches

The owner asked, 2026-12-11, "what's the best way to get to our original approved concept?". Three ways:

1. **In code, Wadoo's way (chosen).** A place (`PlaceDesign`, `data/places/<id>.json`) whose layout is
   the concept's numbers; outside shells built in code from a kit, a frame and a variety (as
   `BrickShell`), decorations the same way; the four rooms made in Blender as Wadoo's are
   (`WadooRooms`, `.glb`). The concept was itself built in code from the same kind of primitives, so
   its look ports number for number, and side-by-side renders from the same camera spots check it.
   Both states fall out of one layout plus a seeded share of damage.
2. **The whole village in Blender.** Richer hand detail, but the concept's look came from code, so
   matching it by hand is slower and drifts; two states mean two models; every house is a unique
   mesh (draw calls, memory).
3. **A generic town generator first,** then use it for this village. Pays off for 12 towns but
   delays the one the story needs and guesses at the others' needs; the kit from approach 1 is the
   generator's natural start later.

## 4. Where it stands

- **The site:** one of Kindl's valley sites in the dusk light (the snow-moon spec §5: sun -5° to 15°),
  by water, chosen by `test/probes/kindl_fields.gd` (`near=` mode lists gentle samples with their
  light, wall, forest slope and ice). *Starting point:* the sun 5-12° up behind the village's west, so
  it is golden and low; a lake or stream on the Seestraße side; forested slopes to the east. **The
  builder picks it, renders it at eye height, and the owner approves it at Checkpoint A** (§9).
- **The place:** `data/places/kerzental.json` and a `PlaceDesign` entry for body Kindl
  (`p3.m1`) in `data/systems/kesdra.json`, as the oasis's, with `beacon: true` and a name. Its
  stamps (`flatten` under the streets and square, gentle fall toward the water) are in the system's
  `places` list as the oasis's are. Layout in metres round the place's frame, the concept's
  coordinates re-centred from the concept's `V` (-40, 50) onto the place's frame, its north the concept's -z.
  The village's flatten covers its 135 m ring plus a falloff, so the site needs a gentle floor at least
  that wide (the probe's 300 m disc is enough).
- **Arriving:** *the designer's call:* the village has its **own landing pad** outside the south gate (a
  `flatten` with `ground: pad`, as Wadoo's), so a ship sets down beside it; Kindl's first landing
  (`landing`, in the afternoon light about 1.7 km off) stays as it is.
- **Name: Kerzental** ("candle valley"; the owner, 2026-12-11), id `kerzental`. Its streets are
  Hauptstraße, Hintergasse and Seestraße.
- **Kindl's forest keeps off** the village's ring (concept `VR` 135 m + 6) and the track (below), as it
  keeps off town sites today.

## 5. The forest: taller, darker, all of Kindl

This changes Kindl's sheet (*Firs and forests*) and `GroundCover`; the sheet, code and tests change
together (CLAUDE.md).

- **The fir becomes a spruce.** Today: 4-9 m, three to five tiers, a short trunk, each tier's upper
  half snowy (`GroundCover.FIR_HEIGHT` (4, 9), `FIR_TIERS` 4, `FIR_SNOW_FROM` 0.5). New, from concept
  v2's `firGeometry` (unit about 11.4 m): a bare trunk to about 2.3/11 of the height (so 3-6 m on a
  grown tree), **seven** narrow drooping tiers, each turned against the last, the lowest about 0.14
  of the height in radius, the top about 0.04, a thin spike at the crown; **snow only on each tier's
  top quarter** (`FIR_SNOW_FROM` about 0.74). Heights **15-30 m** (`FIR_HEIGHT`), weighted toward the
  low end (the concept: 1.4 + 1.4·h^0.8 times the unit), width 0.95 of the height's scale. Varieties
  as today (tiers 6-8).
- **Colour:** `fir` darkens toward the concept's near-black green (v2: #16281e in the dusk mood, against
  today's 1f3a2a), `fir_snow` stays. Far, `forest` 0e1812 should still agree with the firs from 2 km; the
  builder checks the seam (*Forests from afar*). Colours are the owner's from renders.
- **Spacing stays 6.5 m;** with crowns 2-4 m in radius the canopy now overlaps, which is the closing-in.
- **Clearings:** firs already keep off stamps, ice and shores (the sheet); a 30 m tree beside a pad
  crowds a landing ship, so *the designer's call:* firs keep a further 40 m off every landing pad's
  edge (the village's and Kindl's `landing`).
- **Collision:** the trunk only (a cylinder, the trunk's radius), since you walk under the branches.
  Today's hull is as wide as the lowest tier.
- **Far firs:** one tall narrow cone each (concept `farFirGeometry`: two stacked cones over a short
  trunk, snow only on the upper cone's top), same heights.
- **The village's decorated trees keep today's friendly fir** (the market tree, the small one):
  they are a different mesh with today's colour, built by the village (§6).
- **Reaches are re-measured,** not assumed: full firs to 220 m, shadows to 80 m and cones to 1.25 km
  were set by the 80 fps floor for 9 m trees. Taller trees cover more screen and throw longer shadows.
  `test/probes/kindl_forest_cost.gd` and the range route are re-run; if a reach must shrink, the
  owner sees the render first.
- **Unchanged:** where forests grow (their noise, the treeline, slopes, the dark bands from afar),
  stones, shards.

## 6. The village

### 6.1 Layout (the concept's, round the place's frame)

- **Main street** north from the south gate into the **market square**: the big decorated tree at
  (0, -28), market stalls round it, a snowman, light arches at the ways in.
- **The square's sides:** the **church** on the east (onion-domed tower, its door open), the **inn**
  at (-18, -37.25) and the **town hall** at (-18.25, -19.75), both facing east onto the square.
- **The forked streets** north round the yellow half-timbered house, a gate tower closing each fork.
- **Hintergasse**, the back street, west.
- **Seestraße** from (4, -60) east to (96, -60), rows on both sides from 14 to 90 m along it; its first
  north house is the **open home** (pale blue plaster). It ends at the head of the forest track.
- 30-40 houses in all: two to three storeys, steep tiled roofs heavy with snow, half-timbering on some,
  plaster in the concept's ochre, cream, salmon, sage, white and sky blue, green or red shutters, the
  ground floor sometimes a shop.

The concept's exact positions, sizes and rows are the layout; the builder ports them into
`kerzental.json` (as the oasis's came from its concept).

### 6.2 What is built

From the concept, each item a builder with `(kit, frame, variety)` (style guide §0); none sees the
grid or the place.

- **`TownHouse`** (new, as `BrickShell`): a house's front, sides, roof, chimneys, eaves' snow, windows
  (lit glass, frames, shutters, window boxes), doors, half-timbering, shop fronts; and a
  `_shapes` twin for its solids. Houses not open are solid with a shut door.
- **Key buildings:** church (tower, onion dome, nave, open double door), inn (salmon, its hanging gold
  star sign, bulbs), town hall (white, clock, balcony with flags, the **signal mast**: a lattice
  mast with a blinking red light).
- **Christmas dressing:** roofline strings on about 80% of houses (90% of those multicoloured), strands
  across the streets, wreaths on doors, light arches, lamp posts with coloured spiral garlands and
  warm pools, the market tree (the friendly fir scaled 1.75, about 420 bulbs, baubles, a star,
  presents), stalls with goods and bulbs, a snowman.
- **Bulbs** as instanced emissive spheres, energy near 1.5 so their colour holds under ACES.

### 6.3 Light

The middle look as it is, plus the town's practical lights:

- **Windows:** glass that glows warm, from an emissive material (`StandardMaterial3D` emission, colour
  from the town's palette). **No new shader is planned.** If emissive glass reads flat in renders, a
  window-glow shader (a fake room behind the glass) is the fallback; it needs the owner first and is
  named in Kindl's sheet and `WORLD_SHADERS` (guide §8.1).
- **Real lights are few:** a budget of about 12 omni lights round the square, the inn, the town hall
  and the lit lanterns (coloured ones by the tree: red, green, blue), no shadows from them. Everything
  else glows by emission and bloom. Lamp pools are decals with `normal_fade` (the look test's lesson).
- **Colours** in a new palette class for the town (`KindlTownPalette` or entries Kindl's palette owns:
  plaster, timber, tile, stone, shutters, bulbs, glass), approved from renders.
- **The dusk into night** is Kindl's own: the light really falls as you walk east (1-2 km to night on
  Kindl; the concept squeezes it into 650 m). **Proposed:** Kindl's low mist thickens as the sun sinks
  below the horizon (`KINDL_MIST` 2.5 toward about 4 by the dark quarter), the concept's "mist heavier
  toward night". It is a change to *Kindl's light* and shown to the owner at Checkpoint A.

### 6.4 The two states

One layout, one seed; the state picks what is built (the concept's choices, seeded per item):

| | Restored | Under attack |
|---|---|---|
| Strings, strands | all lit | about 70% dead, 18% of bulbs out on the rest |
| Market tree | standing, lit | thrown down across the stalls, dark |
| Stalls | whole, lit | about 70% smashed (tilted, goods spilt), dark |
| Windows | lit | about 60% of houses dark, boarded on about 30% of those windows |
| Doors | wreaths | claw marks (45%), crossed planks (25%) |
| Lanterns | lit | about 55% dark |
| Barricades | none | planks, a cart and crates at both gates, the west lane and Seestraße's end, with a gap |
| Ground | clean snow | cloven hoof trails through the streets |
| Snowman | whole | head and hat knocked off |
| Lights | all | about half the warm and 90% of the coloured omni lights off |

- **The state is saved** with the place (a save part `"kerzental"` on the pattern of `WadooState`). It **starts
  under attack**: the player is drawn there by the distress signal. Until the mission exists, a debug
  key or the console flips it; the mission design will own the flip.
- Switching rebuilds the village's dressing; the houses' shells and solids do not change.

### 6.5 The four rooms

Made in Blender from the concept's direction, `.glb` in `assets/kindl/`, loaded as `WadooRooms`
loads Wadoo's: the church (pews, altar, candles, the bell rope), the inn (bar, hearth, tables; the
refuge), the town hall (council room, the radio set the distress call came from, its stair up to the
mast), and the home (a family's living room, its own small tree). Warm, lived-in, empty of people.
Each has an under-attack dressing (overturned chairs, a barricaded inner door) where it is cheap.

### 6.5a The Gasthof and the Badehaus (the owner, 2026-12-11)

Asked for at Checkpoint C and drawn in the concept `docs/concepts/kindl-village/bar-and-spa.html`
(https://claude.ai/artifact/Qaxvq2iGuxRgxP9enR2zaR), which the owner liked. Two more open buildings,
made as the four rooms are (Blender script, `.glb` in `assets/kindl/`, `KerzentalRooms`), walk-in only
for now: what they are *for* (sleeping, resting, healing) belongs to the villagers and mission designs.

- **The Gasthof**, a bar with rooms upstairs to sleep in: a half-timbered house of two to three
  storeys (stone base, balcony over the door, a hanging sign, garlands) that takes the place of one of
  the concept's front-only houses on the main street or the square. Downstairs a beer hall: long
  tables and benches, a tap counter with brass taps and steins, barrels, a tiled stove, a
  Herrgottswinkel corner, antlers, pendant lamps. A stair to a landing and **two or three guest
  rooms**: a wooden bed with a red-check duvet, a washstand, a wardrobe, a rug, a candle in the window.
  The inn stays the refuge; the Gasthof is the other place to drink and sleep.
- **The Badehaus**, the spa, at the town's edge on the lake shore by Seestraße: a timber building with
  an entry hall, a **pine sauna** (three tiers of benches, a stove with stones, a small window), a
  **quiet room** (loungers with blankets, a window on the lake) and a **massage room with hot stones**
  (a padded table, a tray or stove of glowing stones, oils, folded towels, candles). It opens onto a
  lantern-lit deck at the water with **one long stone-edged pool along the shore** (the concept's B,
  snow-capped boulders on its rim) and **two round wooden hot tubs** beside it, all steaming into the
  dusk, the dark spruce behind.
- **Steam** is soft billboard sprites from built-in particles in the place's local space (no world-space
  particles, so no `HOLDS_SHIFT`, and no `ShaderMaterial`), thinned under attack.
- **Light** as the four rooms': at most 4 real lamps per room, waking only for the room you are within
  20 m of, no shadows; the deck counts as the spa's room. The water glows by emission, not by lights.
- **Under attack** (cheap, as §6.5): windows dark or boarded, benches, stools and loungers overturned,
  duvets pulled off, garlands cut, the deck's lanterns out and the steam thin, claw marks on the
  Gasthof's door, a guest room's door and the sauna's door barricaded.
- **Ground:** each sits on the village floor or its own flatten stamp; the deck's edge meets the lake
  without terrain through floors or water (the four rooms' lesson). Both pass the walk-in test.


**As built (Task 12a).** The Gasthof replaces row 23's first house (the market square's south-east corner,
10.4 x 10.0 m, three storeys, hollow to its eaves, `peak` on). The lake lies 160-250 m east of Seestrasse's
end, beyond forest, so the Badehaus stands on the real shore by forest track 3 (12 x 8 m, front to the track,
deck and pool toward the lake), with its own flatten and clear stamps (`kerzental_baths_floor`, `_clear`). Both
houses stand on the *highest* ground under them with a plinth sunk into the slope (`sink`), and a stone stoop
leads down from each door: far from a place's middle the tangent frame is tilted against the sphere (0.05 m per m
at 340 m).

### 6.6 The forest track

From Seestraße's end east into the trees, toward night (the concept picks the flattest heading
within 35° of due night-ward; the builder does the same on the real site), about 1-2 km, until night:
a band of trodden snow about 3 m wide (a ground colour along the track, as Wadoo's tracks), old posts
every 28 m, lanterns for the first 140 m (lit when restored), trees kept off it (|across| < 3.2 m) but
their crowns overhanging it. Walking it is the dusk-into-night walk.

## 7. The distress signal

This design makes the village findable; the mission (design 4) says what the call is.

- The place has `beacon: true`, so it shows as a contact from space, as Wadoo does (`PlaceContacts`).
  Its name on the scanner is the mission's; *placeholder:* Kerzental.
- The town hall's mast blinks red (a 1.6 s cycle, as the concept). It is the visible source.

## 8. Budgets and verification

- **80 fps at eye height** (1.6 m), 1280 × 720 on the GTX 960, in both states: in the square looking
  at the tree, down each street, inside each room, on the track at 0, 300, 700 m and at its end, and
  from the hillside over the village. A probe (`test/probes/kindl_village.gd`) walks these spots and
  prints frame times.
- **Side-by-side renders** from the concept's camera spots (*Walk the village*, *Hover 60 m*, *From the
  hillside*, *Forest path*) beside the concept's screenshots, both states; shown to the owner.
- **Tests:** `test_visual_style_rules.gd` (palettes, shaders), `test_floating_origin_scene.gd` (all of it
  outside joins `Universe.EXTERIOR_SPACE` or listens to `shifted`), the place's layout loads and its
  stamps flatten the site, the state round-trips in a save, the cover keeps off the village and the track,
  the new fir's numbers. Targeted test files only; the full suite on the owner's word.

## 9. Checkpoints with the owner

- **A, the forest and the site:** the new spruce over Kindl, from the ground, the air and orbit; the
  chosen site at eye height in its dusk; the mist toward night; frame times. Approve before the village.
- **B, the village restored:** side-by-sides with the concept; the lights; frame times.
- **C, under attack and the rooms.**
- **D, final:** the walk from the village's pad to the square, through the town, out down the track into night.

## 10. Documents to update in the same branch

- `docs/design/worlds/kindl.md`: *Firs and forests* (the spruce, its heights, colour, collision,
  reaches); *Kindl's light* (the town's practical lights, the mist toward night if approved); the
  town's palette; any shader if one is approved.
- `docs/superpowers/specs/2026-11-29-snow-moon-design.md`: a pointer from *Firs* to here.
- Memory and the skills are not touched (no ship, no NPC work here).

## 11. Left to the builder

- Picking the site from the probe's list (the owner approves it at A).
- Porting the concept's numbers to the layout; the house kit's code structure; how dressing is batched
  (multimesh per kind) to keep draw calls down.
- The track's exact heading and length on the real site.
- Tuning the reaches to keep 80 fps (with the owner seeing any cut).

## 12. The designer's calls (for the owner to check)

- Village first in the order the owner agreed; Wadoo's way (§3).
- The state starts under attack and is flipped by debug until the mission (§6.4).
- No new shader: emissive glass first, the window shader only if renders need it (§6.3).
- About 12 real lights, the rest emission and bloom (§6.3).
- Collision on the fir's trunk only (§5).
- The village's own pad by the south gate; firs 40 m clear of every pad (§4, §5).
- Mist thickening toward night, shown at A (§6.3).
- The village's decorated trees keep the old fir (§5).
