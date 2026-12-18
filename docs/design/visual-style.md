# Who Knows — visual style guide

**Status:** Living document. Owner-approved 2026-09-23, after the ship interior redesign; extended
2026-09-24 for the cockpit pod and portal windows (owner-approved design, `docs/superpowers/specs/2026-09-23-cockpit-pod-design.md`),
and for the airlock, its sound and the first spacewalk (owner-approved design, `docs/superpowers/specs/2026-09-24-airlock-design.md`);
extended 2026-09-28 for the ship's exterior (owner-approved design, `docs/superpowers/specs/2026-09-28-ship-exterior-design.md`);
extended 2026-11-15 for the oasis on the desert world, Parts A and B (now WADIS's sheet; `docs/superpowers/specs/2026-11-03-desert-world-design.md`).
extended 2026-12-06 for Kindl, WADIS's snow moon (now Kindl's sheet), and for smooth-lit distant ground on every world (§8.2; `docs/superpowers/specs/2026-11-29-snow-moon-design.md`).
**2026-12-10: split** into ground rules (§0), the space style (§1–§7) and worlds, each with a
style sheet of its own (§8; owner's call, `docs/superpowers/specs/2026-12-10-world-styles-design.md`).
**Authority:** This is the standing rulebook for how space looks, the ship's interiors most of
all; each world's sheet (`docs/design/worlds/`) is the rulebook for that world, and §0 binds
both. Feature specs apply these rules; they do not override them. **To change a rule, get the owner's
approval first and update this document in the same change.** Code, a spec and this guide
disagreeing is a bug.
**Sources of truth in code:** `InteriorPalette` (colours), `InteriorMaterials` (materials),
`InteriorProps` (the asset library), `InteriorKit` (primitives). Everything is under
`who-knows/src/ship/interior/`.
**Background:** `docs/superpowers/specs/2026-09-23-ship-interior-redesign-design.md` records how
this look was chosen and how it is built.

---

## 0. Ground rules

These bind everything in the game: space in the space style (§1–§7), and every world, whatever
its own sheet (§8) says.

- **The frame floor:** every view holds at least 80 fps at 1280 × 720 on the GTX 960 (§2.6).
- **The floating origin** (CLAUDE.md): anything outside the ship follows it, on every world.
- **Colours live in palette classes, as data,** never as literals in painting code. A world may
  bring its own palette classes; a test holds the painting files to them (§5).
- **Looks are verified by rendering the real scene** and showing the owner (§6). Green tests prove
  structure, not looks.
- **The owner approves every style and every change to one,** and the guide or the world's sheet,
  the code and the tests change together.

---

## 1. The look in one breath

This is the **space style**: ships inside and out, wherever they are, parked on a world included;
asteroids and their creatures; stations, derelicts and anything else that belongs to space. A
world's ground, sea, sky and air, plants, towns, building interiors and people follow that world's
own sheet (§8).

**Stylized, warm and dim.** Chunky, bevelled, low-poly shapes in flat colour, lit by warm
practical lights. The target is *fun and real enough*: the charm of *Astroneer*, a little more
serious. The ship should feel lived-in and safe, a place you come home to.

The shape and palette language comes from a 1980s-television starship bridge: warm cream and
beige, soft rounded forms, consoles that seem to float on glowing bases, a curved wooden rail,
black-glass readouts with blocks of colour. **We borrow the language, never the ship:** no
insignia, no registry numbers, no imitation of its display system.

If a new piece of work in space doesn't fit that paragraph, it's wrong, however good it looks
alone.

---

## 2. The rules

### 2.1 Shape carries the detail, not texture

- Build from **bevelled boxes** (`InteriorKit.bevel_box`, bevel 0.01–0.05 m), tubes, rings and
  discs, flat-shaded. A visible chamfer on every edge is the house style.
- **Few, big pieces.** Four chunky buttons, not forty small ones. Three screen rows, not a
  paragraph of text.
- **Rounded where it reads:** the cockpit nose, round ceiling lights, round portholes, pilasters
  and rails. Rounded shapes are what move this from "box" to "ship".
- **No sculpted meshes, normal maps, texture art or procedural surface noise** (seams, rivets,
  grime, carpet fibre). All of those were tried in prototyping and dropped because they cost too
  much to design and to render.

### 2.2 Flat colour, from the palette only

- Surfaces are `StandardMaterial3D` in flat colour, roughness 0.85. Walls, floors and ceilings have
  **no rim light**: on a surface seen edge-on it blows out the whole ceiling. Props get a faint rim
  (0.15) so chunky shapes stay distinct from each other in dim light.
- **Every colour comes from `InteriorPalette`.** No colour literals anywhere else; a test enforces
  this (§5). Outside the ship the palettes are `HullPalette` on the hull, `SpacePalette` for rocks
  and worlds, and `OasisPalette` for the oasis's outside (palms, water, grass, brick, paths).
- **Two colour spaces outside.** The oasis kit's colours are linearised through `InteriorKit.solid`,
  the oasis grass tufts included, so a hex in `OasisPalette` renders as its hex. The terrain family
  (`SpacePalette`'s ground, rock and the desert's cover grass) is used raw as linear, so it renders
  lighter and more saturated than its hex (WADIS's sheet, *The desert*: a14a1c reads about c88050 in the sun); the phase 2
  look was tuned that way. One exception: a canyon's green floor (`canyon_green`, with its cover
  tufts) is `OasisPalette`'s green linearised like the oasis kit's, so it renders as the oasis's own
  green and matches it. Never mix them by eye: pick a new oasis colour as the colour you want
  to see, a new terrain colour as a darker, deeper one.
- **Warm neutrals dominate:** cream `TRIM`, beige `WALL`, taupe `WALL_LOW`, one terracotta `BELT`
  stripe round every wall. **Accents** (`AMBER`, `SKY`, `CORAL`, `LAVENDER`) belong on screens,
  buttons and indicators. They are not surface colours.
- **Floors say what a space is:** slate for common deck, mauve `FLOOR_BRIDGE` for the command area,
  one colour per room type (`ROOM_FLOOR`).

### 2.3 Light is warm, dim and practical

- Light comes from things you can see: a **round ceiling light** in every cell, **lit strips** above
  the light shelves, **glowing plinths** under consoles and the dash, screens, door lintels. Every
  light is `LIGHT_WARM`.
- **One small `OmniLight3D` per walkable cell**, plus small ones at consoles, doors and the hatch.
  Keep energies low (0.35–0.5). **No shadows, no SSAO** in interiors.
- Glow is cheap: lit pieces go in the `glow.gdshader` batch with their strength baked into the
  vertex colour (`InteriorKit.lit`), and the interior camera's environment
  (`data/environments/ship_interior.tres`: filmic, bloom, warm ambient) does the rest.
- The interior mood sits on the **interior camera**, never the `WorldEnvironment`, so exteriors
  keep their own look.
- **Dim is not dark.** Silhouettes must stay readable from across a room.

### 2.4 Screens are set dressing that moves

- Screens run on `screen.gdshader`: big bars, one thick wave, or blinking dots, slowly animated,
  never text-heavy. Neighbouring screens must differ (seeded by `variety`).
- Screens do not read game state. The HUD is the instrument; a screen that shows real data is a
  feature with its own design.

### 2.5 The shader budget is three

`glow.gdshader`, `screen.gdshader` and `canopy_window.gdshader` are the only custom interior
shaders. `canopy_window.gdshader` is every window's glass (§2.7). **Reach for geometry and flat
colour first.** A fourth shader needs a reason no geometry
can meet, and the owner's approval. A test pins the list (§5).

The one custom shader outside is `data/materials/exterior/ground_ease.gdshader`, which the owner
allowed on 2026-11-20 and which is not part of the interior's budget (§8): it only eases the
ground's detail and light in, and once eased draws exactly what `BodyLook.material(false)` does.

The engine's own materials are not custom shaders and are fine: `StandardMaterial3D`, the
built-in particle process material, `Label3D`'s text. The airlock's steam and its panels'
readouts are built from them.

### 2.6 Performance budget

Every view in the game must hold **at least 80 fps at 1280 × 720 on the reference GPU (GTX 960)**,
the interior with the canopy view rendering. The floor was 120 until 2026-11-16, when the owner
lowered it to 80: the card plays far heavier games well, and a town of people (the Wadees, 25 in
view at 74–80 fps) could not fit under 120. The readings below were taken against 120. The canopy view renders the outside a second time, at full screen, whenever
the viewer is inside the ship. With portal windows, the cockpit pod and five furnished rooms it
measured 148–218 fps (2026-09-24); the seat in the pod, mostly glass, is the cheapest view.
Looking down the corridor with the hands in view it measured 143 fps, and 125–126 fps with eight
plasma bolts in flight, each carrying its own warm light (2026-09-24).

Around the airlock (2026-09-24):
- in the room at rest: 208 fps;
- the thickest steam coming in, the worst case: 136 fps;
- the mist going out: 183 fps;
- on a spacewalk: 577 fps.

**Transparent overdraw is the cost to watch.** Big puffs close to the camera stack up fast: the
first tuning of the steam measured 86 fps before its puff counts and sizes came down.

The bridge computer's holo (2026-09-27, measured headless on the build machine's CPU; the GTX
960 figure is still to take): the table's work is 0.2–0.4 ms a frame at every range, and nothing
while no camera can see it. At 30 km, a fresh placing of its ~415 marks costs about 4 ms twice a
second, and the sensors' 30 km read about 3 ms four times a second; in between the marks are only
turned with the ship.

The computer mode's continuous map (2026-10-03, on the build machine's CPU): a fresh placing costs
(headless) about 0.5 ms at 500 km, 0.7 ms at 1,000 km, 1.2 ms at 3,000 km and 1.9 ms at 9,000 km,
mostly the belts', scale rings' and warp limits' ticks, each worked out once a placing and
handed over a ring at a time (it was 1, 4.5, 8 and 11.5 ms before). A zoom from 1 km to 9,000 km
and back (`computer_mode_render.gd`, windowed), placing every frame: worst 2.2-2.6 ms, mean 1.0-1.1
ms a frame. Holding still at the system, it places twice a second, 2.2-2.6 ms a placing.

The ship's exterior (2026-09-29, 1280 × 720 on the GTX 960, the probe's own runs). With the skin,
the windows, the floods and forward lights and the outside's bloom, both light groups casting
shadows:
- standing at the spawn: 438 fps; seated: 181 fps;
- seated with both groups on: 173 fps;
- seated 60 m off a rock's night side, nose on, both groups on, the worst view (the canopy's second
  render looks out at the lit rock): **143–150 fps** over two runs;
- the chase view there, from the hull's own camera: 302 fps;
- the chase view 20 m over a rock, belly down, both groups on: 273–286 fps.

The figures above are the first run; a second, the same day, gave 462, 172, 164, 143, 298 and 286.

Task 12 measured the same views before the floods cast shadows (172, 150, 295 and 299–307 fps), and
the worst view did not move. The floods' shadows were measured on their own in a spike: 151 fps in
the worst view against 150 without, and 167 against 168 belly down. The chase view over a rock is
the one that reads lower with them on, and it is nowhere near the budget.

**Real light shafts were measured and not adopted** (volumetric fog with a `FogVolume` in every
beam, the same spike, GTX 960): the worst view fell from about 150 to 132–142 fps, a cost of
6–10%, and the flood shafts merged into one soft column. It holds 120, thinly, and the look is a
taste call, so the cones stand and the owner has the renders and the numbers (ship exterior spec
§6.4).

Worlds with air (desert world phase 1, 2026-11-05, windowed 1280 × 720 on the GTX 960, the
probes' own runs): the sky, haze, rim, drag, entry glow and wind added no shader and kept the
budget. Seated on the ground: 134 fps; on foot 6.3 m off the hatch: 191; at the foot of the ramp:
143; seated hovering at 300 m, away from the sun: 139; seated in a dive at the speed limit from
the air's top (10.9 km) to 300 m, the slowest 5 s: 129; **seated at full entry heat: 120, at the
floor**, so leave it no more to draw. The same dive squeezed into 5 s at 2.1 km/s, recorded and
not gated, read 67, and that is phase 0's ground streaming, not the air.

The desert (desert world phase 2, 2026-11-07 to 11-08, the same machine and size,
`desert_render.gd`'s own runs, one probe at a time). The land, the cover and the blowing sand
added no shader. On the desert p3 of system 1337:
- seated hovering at 2 km: 150 fps; at 300 m: 138;
- seated in low flight at 120 m/s, 60 m over the dunes: 127;
- seated landed on open dunes: 136; on foot there: 213;
- seated landed among grass, the sand blowing: 132; on foot among grass: 198 with the sand, 207
  without (the sand costs nothing measurable);
- on foot 6 m off the starter landed in a boulder field: 203;
- `landing_play` on the same world: 147 seated landed, 226 beside the hull, 199 at the ramp's
  foot.

**One view stays under the floor, and the owner accepted it for this phase (2026-11-08): low,
fast flight over rough ground.** Seated, 30 m over a talus band:
- flown at 121 m/s (the speed limit there): **98 fps** on this branch, against **73** on `main`
  before phase 2 (its p3's roughest ground, the same flight);
- the hull carried at 120 m/s and 150 m/s: 109 and 102.

The cover, the solid ground and the streaming now cost that frame about 1 ms. The rest goes to
the GPU's draw (3.9 ms), the HUD (1.1 ms a frame), the surface's select (0.7 ms a tick) and the
ship's tick (1.1 ms). Hovering still at that spot reads 117. A follow-up will chase it. The cuts
that brought it there, each measured:
- `CoverField.BOULDER_REACH` 300 m to 200 at first (Task 7);
- boulder shadows only within `BOULDER_SHADOW_REACH` (100 m): every stone drawn had been drawn
  again into the sun's 2 km of shadow splits;
- fewer stones, in clusters (WADIS's sheet, *Ground cover*), and two size tiers, each stone fading out by itself (Task
  7b): the big out to `BOULDER_REACH`, now 240 m, the small out to `SMALL_REACH` 140 m;
- the solid ground under a moving hull a capsule along its way, not a 160 m disc (it was the disc
  that cost `main` its 73).

Cutting the grass's reach and the sand's count measured no gain, so neither was cut.

The oasis (desert world phase 3, Parts A and B, 2026-11-14 to 11-15, windowed 1280 × 720 on the GTX
960, `oasis_render.gd`'s own runs). The stamps, palms, green ring, water, brick village and ledge
added no shader. On `p3` (WADIS), after the village's rework:
- seated at the starter's helm landed on the pad, nosed at the pool: **136 fps**, the worst view
  (141 on the bare oasis, 153 after Checkpoint B's tune);
- on foot in the village by the pool, looking at the breach: 221; by the crushed hut: 181; in the
  wall's gap, looking along the tracks: 218;
- `landing_play` there: 148 seated landed, 235 beside the starter, 196 at the ramp's foot
  (Checkpoint B);
- the starter and the Warden landed on the pad from 150 m: tilt 0.0°, no damage. Across the floor's
  blend: 8.6°. Onto the crushed hut: 16.4°, no damage, no refusal (the tilt limit is phase 0's);
- wading 1 m deep: 2.2 m/s against 4.0 dry, and a forced floating-origin shift keeps the depth.
The cost to watch there is the canopy's second render of the whole village. The buildings' interiors
(Part C) have no numbers yet.

WADIS's planned land (the wadis land spec's Checkpoint 1, 2026-11-21, windowed 1280 × 720 on the GTX
960, `land_render.gd`'s own runs, each seated at the starter's helm over 3 s; GPU 3.8 ms a frame in
every view):
- from 3 radii off: 156 fps; 10 km over the shore: 128; 2 km over the dry sea basin: 137; on a
  beach, eye height: 139;
- 2 km over a range: 130; at a range's foot, eye height: 127;
- 300 m along a canyon: 131; on a canyon floor, eye height: 131; on Wadoo's pad, eye height: 117;
- flown 60 m over the ground at the speed limit there (121.6 m/s) for 20 s: along a canyon 98
  (the lowest), over a range 102.

WADIS's land after its streaming and sea (the wadis land spec's Checkpoints 2 to 4, 2026-11-27 to
2026-11-30, the same machine and size, `stream_probe.gd` and `land_render.gd`'s own runs). The
ground's easing shader, the sea, the haze and the wild oases added no other shader:
- Checkpoint 2 (streaming, flown at the speed limit over the ground, 30 m up): the worst second
  of range, assist off, over the spine read 78.5-82.4 in full probe runs (about 85.5 flown alone);
  the owner accepted that (spec §12);
- Checkpoint 3 (the sea): 17 views at 109-241 fps; the sea route, 30 m over the water at the limit,
  101.8-117.0 at its worst second in three runs (106.8 with the assist off), no hitch over 35 ms;
- Checkpoint 3b (focus and haze): the 30 m views 128, 143 and 136 fps flown alone;
- Checkpoint 4 (wild oases, canyon floors and groves): wild oasis views 118-250 fps; over the
  `oases` set, seated 109-160 and on foot 220-244; seated among a canyon's palms 107-120; a wild
  pool at 1.6 m, after the shaped pools, 247.

One reading stays under the floor, and this land did not cause it: the probe's `canyon` route with
the assist off (worst second 74.7-78.2, main-thread hitches; it reads the same on `main`).

Measure after any change that adds lights, pieces, windows, particles or post-processing.

### 2.7 Windows show the real outside

Every window is a **portal**. `CanopyPortal` renders the outside each frame from exactly where the
viewing camera would be if the interior were inside the hull, with the viewer's field of view,
into a view the size of the screen. Window glass shows that view at its own screen position. So a
window of any shape, anywhere, lines up with the world outside from wherever the player stands or
sits.

- **Window glass goes in the `InteriorKit` `PORTAL` batch.** Its material is the scene's canopy
  material made all glass (`InteriorDressing.portal_material`). With none wired, as in every unit
  test, it falls back to black glass, never a hole.
- Porthole glass is a portal too; the cartoon glint stays on top of it, in the `GLASS` batch.
- Windows show space, **never the ship's own hull**: the canopy camera leaves the hull's layer
  out.
- In the chase view no window is on screen, and the canopy view stops rendering.
- **The interior has no sky of its own.** Its private starfield sphere, which stars once moved past
  through transparent glass, was removed on 2026-09-24: behind portal glass it could never be seen.
- **The airlock's open outer hatch is a window too.** While you stand in the airlock with it
  open, the view out includes your own hull, so the engine pods beside the door are already
  there before you step out (§3.4).

### 2.8 Screens that show real numbers

Screens are set dressing (§2.4) unless a spec designs one to show game state. The airlock's panels
are the first to:
- they show pressure, status and the motion warning in `Label3D` text, in `LIGHT_WARM` on the
  screen black;
- they have one big button lit `SIGNAL_GO`, `AMBER` or `CORAL`;
- they use a few capitalised words, never paragraphs.

A new live-data screen follows the same look, and comes with the spec that designs it.

**The bridge computer's holo is the first graphical one** (§3.7): a small glowing world over a
table, not text. Its rim screen is the airlock panels' look. In the holo, colours are by kind,
from `InteriorPalette`: big rocks `SKY`, salvage `QUANTUM`, signs of life `SIGNAL_GO` (the HUD's
green), the ship's chevron and the stalks `LIGHT_WARM`, the selection's bracket and the course
`AMBER`. On the HUD the course is `HudPalette.COURSE`, the same amber.

### 2.9 Sound

Sound follows the look: **soft and warm, never harsh.**
- **Every sound is synthesized in code** by `Synth` (`src/audio/synth.gd`) from noise, sines,
  one-pole filters and envelopes with fixed seeds. There are no sound files. A new sound is a new
  `Synth` builder.
- **Two buses** (`AudioBuses`):
  - **Ship**, for everything heard through air, with a low-pass filter;
  - **Suit**, for what you hear inside your helmet.
- **Air carries sound.** In the airlock the Ship bus closes down with the pressure, to 300 Hz and
  −18 dB at vacuum.
- **A world with air carries sound.** Where `Whereabouts.air()` is above zero,
  and only there, `WindSound` plays wind: two `Synth` loops, `wind` in the helmet (Suit bus, its
  pitch following the gusts) and `wind_hull` aboard (Ship bus, with a low rumble), each level
  following the air, the gusts and your speed. One of the two plays, by where your ears are
  (`WindSound.Ear`: none, hull, helmet), so stepping out hands it over with no gap. A spacewalk
  over the air has no ear and no wind. Your thrusters are heard outside too in air
  (`RcsShow.HEARD_OUTSIDE`, on the Suit bus, at `OUTSIDE_DB`), the one thing to tune by ear.
- **Space is silent:** on a spacewalk you hear only your breathing, your thrusters, the warning
  chime and the tool in your hands: the hose's draw and gulp, on the Suit bus.
- Interior sounds are positional, heard by the current camera. On a spacewalk that camera is 5 km
  from interior space, so the ship falls silent by itself.

---

## 3. The rules of reuse

Ships are generated from player blueprints, so every asset is placed by generators, not by hand.

- **Props never see the grid.** An `InteriorProps` function builds from `(kit, frame, variety)`
  and nothing else. It must not reference `ShipGrid`, `InteriorLayout`, `InteriorBuilder` or
  `InteriorDressing`; a test enforces this (§5). **The frame:** origin on the wall's inner surface
  at floor level, centred along the wall; +x along the wall, +y up, +z into the room. Props are
  designed for a 2 m bay and 2.5 m of headroom (§3.2).
- **Two more frames.** A **fixture** (a MOUNT block drawn as a prop, like the captain's chair)
  builds in a *fixture frame*: origin on the floor under it, −z the way it faces, +y up
  (`InteriorDressing.fixture_frame`). A **pod** builds in a *pod frame*: origin at the floor centre
  of the canopy face it juts out through, on the canopy plane; −z out into the pod, +x across
  (`InteriorDressing.pod_frame`).
- **Placement lives in one place.** `InteriorLayout` decides what every face is.
  `InteriorDressing` maps each face to a prop. Neither draws anything itself.
- **Rooms are grid data:** a room is a room block, so a blueprint generator can emit one. Walls
  between rooms and one doorway per room follow automatically.
- **Batching:** props add geometry to an `InteriorKit`, which commits one merged mesh per material.
  A prop that needs its own node (it animates, like `SlidingDoor`, or has its own material, like
  the nose shell) uses `InteriorKit.add_mesh` or its own small kit. Window glass is the `PORTAL`
  batch (§2.7).
- **Conventions:** interior visuals are on render layer 2; interior lights use
  `light_cull_mask = 2`; anything more than 0.15 m proud of a wall gets a box collider through
  `InteriorKit.collider` (group `interior_dressing`).
- **Items follow the same rules.** Loose items are `RigidBody3D`s on physics layer 6 (`items`);
  their looks come from `ItemLooks`, which, like the props, builds from a kit and never sees the
  grid. A prop that holds items publishes its spots in its own frame and keeps them clear of its
  colliders, so the Interactor can reach what sits there; `InteriorDressing` places the stow
  points (docs/superpowers/specs/2026-09-23-hands-and-items-design.md §5).

### 3.1 Furnishing a 2 m room

A room cell is 2 m square, and crowding it is the easiest mistake to make:

- **One feature piece** on the best wall (an outer flank first), and **at most one secondary
  piece**, under 1 m wide, at the far end of a side wall, clear of the feature's corner. Other walls
  keep their trim.
- Leave a clear aisle at least 1.0 m wide from the doorway into the room: the avatar is 0.7 m wide.
- A feature wall on the outer skin gets a porthole above the furniture, so that piece must stay
  below 1.0 m there (a low bunk, a counter with no cupboards above).

### 3.2 Interior storeys are taller than the grid

Grid cells are 2 m cubes, but **an interior storey is 2.6 m tall, with 2.5 m of clear
headroom** (`InteriorBuilder.STOREY_HEIGHT`). The first build used the 2 m cell as the storey,
which left 1.9 m of headroom: the ceiling was 0.3 m above the eye, and the owner's head was
"almost hitting the lights". The interior is its own space and is never seen beside the hull, so
it can be bigger inside than out.

- **The floor is anchored to the grid; only the ceiling rises.** Everything at floor level (the
  pilot's seat and eye, the canopy camera, the airlock) maps one to one onto the hull. Storeys
  stack at `STOREY_HEIGHT`.
- **Place interior things with `InteriorBuilder.floor_y()` and `interior_center()`**, never with
  `ShipGrid.cell_center().y`. Anything that crosses between interior and exterior space (the
  airlock, boarding, stepping outside) maps through them too.
- **Hang ceiling trim from `InteriorProps.HEADROOM`**, not from fixed heights, so it follows the
  storey. Furniture and fittings sit at human heights: eye level is 1.6 m, portholes are centred at
  1.45 m, wall screens at 1.45 m, and doors are 2.1 m (`DOOR_HEIGHT`) with a lintel above. Doors
  are never full ceiling height.

### 3.3 Cockpits: a pod, or a nose

The pilot has to be able to fly from inside, so the helm sits where the glass is.

- **A windshield with a helm behind it gets a cockpit pod.** When a `pilot_seat` looks straight at
  a canopy face, `InteriorLayout` marks that face a pod. The dressing builds a **wraparound pod**
  there: a 2 m mouth, 2.4 m wide inside, jutting 1.9 m beyond the canopy plane; glazed from a
  0.75 m sill to 2.05 m in front and on both sides; a **solid roof** at 2.2 m with a round light;
  and a header over the mouth up to the cabin ceiling. The **captain's chair** stands 0.7 m out in
  the pod (`POD_SEAT_DEPTH`), so the seated eye has glass ahead and on both flanks.
- **The windshield's other faces become shoulders:** a wall with a portal window at 1.15–1.95 m in
  a chunky frame, and a console desk under it, without the console's wall screen, which would
  cover the window.
- **A windshield with no helm behind it keeps the rounded nose**, with portal windows.
- **The pod brings its own colliders** (a floor, a roof, a wall per segment); the builder leaves its
  mouth open. The pod reaches beyond the grid, which interior space allows. The seated eye stays
  inside the hull's canopy cells, so the view outside starts from inside the ship.
- **The helm console stays under the seated sightline** to the bottom of the front glass; a test
  holds it there.
- **Later, not built:** a **bubble canopy** (the roof glazed too) as a pod variant for other ships
  and player-built ships.

---

### 3.4 The airlock

Where the ship meets the outside (`docs/superpowers/specs/2026-09-24-airlock-design.md`):

- **Its own room**, with one doorway like any room. The doorway is the **inner hatch**. The face
  onto open space is the **outer hatch**. `AirlockSite` decides both, and the layout, the builders
  and the validator all ask it.
- **The ceiling is low on purpose**: 1.9 m clear, the hull cell's own height. The room has an
  exact copy on the hull, and the hull cell is 2 m. Hatches are 1.0 × 1.85 m. Lights are flush
  strips, not hanging rings.
- **Hatches, not sliding doors:**
  - heavy leaves with bolts, a window and a green, amber or coral light strip;
  - solid whenever not fully open;
  - moved only by a panel, and they close themselves behind you;
  - never closed on anyone.
- **The steam is chunky puffs**, like everything else:
  - it is built-in particles with a near-camera fade;
  - it is foggy, never a whiteout (a test holds it);
  - puffs out on the hull are flat-lit vapor, not lit rocks.
- **The copy on the hull** (`AirlockAlcove`) uses the same props in the same frames on the
  own-hull layer. Its outside face is plated in the hull's livery, with `HullPalette`'s panel line
  and the cyan running-light arch.
- **Ship physics ends at the outer hatch's plane.** Crossing it moves you between interior space
  and the world with the view held to a millimetre. Keep both copies of the room identical, or the
  crossing shows.

### 3.5 Rocks in space

The asteroids outside (`docs/superpowers/specs/2026-09-24-asteroids-design.md` §8), approved by
the owner with that spec on 2026-09-24:

- **Chunky and faceted, like everything else.** `RockMesh` cuts a sphere with a handful of seeded
  planes: big flat facets, flat-shaded, no texture. Two shapes per size tier (a rounded boulder, a
  longer shard) and a veined one; detail rises with size, never past 320 triangles -- except:
- **A big rock up close** (within 4 km; amended 2026-09-24 with the owner's approval, asteroids
  spec §18) is drawn in detail, and the detail is all shape: about 5,000 triangles, cut again into
  ledges and shelves, craters with rims, boulders and scree lying on it. Each face is shaded
  whole, one of `SpacePalette.SHADES` -- crater floors dark, rims light, scree darker than the
  ground -- never per triangle, so faces read as big flat pieces and never as noise. Still no
  texture, normal map or noise. Scree fades out beyond 400 m so it never speckles from afar.
- **Colour from `SpacePalette` only:** dusty, warm greys and browns (ash, umber, slate, rust,
  sand), one per rock, and the lavender crystal of a veined rock, the rock sample's own colour.
  No glow.
- **Lit by the sun,** on render layer 1, like the hull.
- **They fade in with distance,** by the built-in distance dither of `StandardMaterial3D`, never
  a new shader: at the far edge of its fade a tier's largest rock is only a few pixels across.

### 3.6 NPCs

The first two NPCs (`docs/superpowers/specs/2026-09-26-npc-foundation-design.md` §13.4, §14.4),
rendered in the real scene on 2026-09-26 and sent to the owner. The looks await the owner's word;
until then these are the rules they were built to:

- **Each NPC takes the palette of the space it is in.** Outside: `SpacePalette`. Inside:
  `InteriorPalette` and the interior kit. No NPC palette of its own.
- **The maintenance droid is built like a prop,** from the interior kit, `(kit, frame, variety)`,
  never seeing the grid (`NpcLooks.droid_*`, `DroidLook`): a bevelled drum on two wheels, a cap
  with an eye strip, one short arm. Its body is `InteriorPalette.DROID_BODY`, a muted teal: in
  the walls' beige it read as part of the corridor, and the one cool thing in a warm ship reads
  as alive. Its eye is the kit's `GLOW` batch; it has no light of its own, so the light budget is
  unchanged. Three soft synthesized sounds on the Ship bus (`droid_whir`, `droid_chirp`,
  `droid_beep`).
- **The skitter is chunky facets in its rock's colour leaning violet** (`SkitterLook`), 1.3 m
  long: a domed back of big flat faces, 30% of the way from its rock's colour to the crystal
  (`SpacePalette.skitter`, the owner, 2026-09-27), so it reads as a stone from afar and as a
  creature once you are looking; two lavender patches (`SpacePalette.CRYSTAL`); pale eyes that catch a lamp (`SpacePalette.SKITTER_EYE`); six short,
  stubby legs -- long legs read as a spider. Under 300 triangles. It fades in with distance by
  the built-in dither, as the rocks do. Silent, as everything outside is (§2.9).
- **The Limpet is a fluted shell with crystal ribs** (`LimpetLook`, approved by the owner 2026-10-19), 0.3 m
  across: a low shell of eight scalloped facets in its rock's colour (ash on a veined rock), a raised apex
  nub, and eight ribs of lavender `SpacePalette.CRYSTAL` running down from the nub to the rim, standing clear
  of the shell. The first Limpet, a flat cone in its rock's colour, read as a pebble ("too much like just
  rocks", the owner, 2026-10-19). While it sips the ribs go to the brightest `SHADES` step, with no glow, so
  the sip shows from above. At most 80 triangles; it fades in by the dither; silent.
- **The Glinter is a scrap-coloured hoarder** (`GlinterLook`, approved by the owner 2026-10-19), 0.25 m long:
  a domed shell of big flat facets in three slate shades with two opposite patches of rust, a blunt dark-rust
  head and six short two-jointed legs, in scrap colours whatever its rock. Shut, it has no eyes; sprung (leap,
  lunge, bite), two pale `SpacePalette.SKITTER_EYE` facets show on its face. It wears the salvage glint as its
  lure; its tell is the rhythm, one beat of 1.6 s for a whole nest where real salvage flashes at its own 2-4 s.
  At most 120 triangles; it fades in by the dither; silent.
- **The Delver is an armoured worm with a crystal snout** (`DelverLook`, approved by the owner 2026-10-23),
  3 m long, 0.4 m high: six bevelled hexagonal plates, each lower at its front than its rear so the back
  steps up toward the tail, banded in the scrap colours (`UMBER` and `RUST` at the dark step, not its
  rock's colour) so it reads against any ground; one lavender `SpacePalette.CRYSTAL` crystal standing on
  each plate, swept toward the tail; a blunt `RUST` head with two pale `SpacePalette.SKITTER_EYE` facets;
  and a snout of three `CRYSTAL` crystals that goes to the brightest `SHADES` step while it eats. No legs:
  it crawls on its belly and goes under the ground. Surfacing puffs a ring of ten `Puffs` spheres round
  it, made in the look's own space so the floating origin never leaves them behind. It leaves a heap of
  a few lavender crystal crumbs (`crystal_grit`, 0.09 m, from `InteriorPalette`) 0.5 m behind its tail.
  Up close it is a creature; from 40 m a thin streak, and the lavender is what shows. At most 300
  triangles (built: 228); it fades in by the dither; silent.
- **The Wadees and their rooms are WADIS's:** their palette, their look and their rooms' light are
  in WADIS's style sheet, `docs/design/worlds/wadis.md` (§8).
- **Sensor contacts on the HUD are coloured by kind** (`HudPalette.for_kind`): signs of life a
  soft green, salvage the quantum violet, anything else the readout blue.
- **Legs never stretch.** A foot left behind by a bolting body is drawn at the end of its reach.

### 3.7 The bridge computer's holo table

The ship's computer (`docs/superpowers/specs/2026-09-25-bridge-computer-design.md`), built
2026-09-27 and rendered at eye height for the owner:

- **A quiet fixture,** like the quantum core and machine: a round table on a glowing plinth in
  the bridge's port front corner, beside the helm, so you use it looking forward out of the
  window. Its floor stays as it was; the corner's console is handed aft to the back corner's wall,
  and the shoulder window in front of it loses its desk (the owner, 2026-09-27).
  Its rim console faces the operator, with a black-glass screen and five chunky buttons that are
  small `ReadoutPanel`s, dark when they would do nothing.
- **The holo is glowing kit geometry with no collider,** turned with the ship, not the table:
  forward in it is toward the canopy. Faceted balls for rocks, diamonds for pings, three rings for
  a region's sphere, hollow rings pinned on the edge, thin stalks for height and a warm chevron
  for you. Each shape and colour is one MultiMesh with the colour baked into its mesh, on the glow
  batch: no instance colours, no new shader.
- **Sized to read at arm's length.** The spec's first pip sizes (6–20 mm) and glow vanished at
  1.6 m eye height; pips are now 8–30 mm, the holo's glow energy 2.0, and the bracket's corners
  7 mm whatever they close round.
- **The miniature ship** on the status page shares the hull's own merged meshes (the skin's
  plating and trim, and the windows and pod shell; every batch but the glows) in
  `InteriorMaterials.holo()`: `LIGHT_WARM`, lit and emissive, opaque. An unshaded one read as a
  flat cream silhouette; lit, its plates, chamfers and panel lines separate.
- **The computer mode** (`docs/superpowers/specs/2026-09-30-computer-mode-design.md`, built
  2026-10-03 and rendered for the owner): F at the table and the camera glides, as it does to the
  helm, to an eye over the holo (1.85 m up, 29° above its level, 1.03 m off), and orbits it while
  you drag. The holo stays the table's own kit geometry in the room; nothing about it changes. The
  readable parts sit round it in a flat overlay at the screen's edges, in **the rim screen's look,
  never the flight HUD's cyan**: `LIGHT_WARM` text on panels of `SCREEN_BACK` at 85%, ruled in
  `TRIM`, accents by kind (worlds `WORLD`, rocks `SKY`, salvage `QUANTUM`, life `SIGNAL_GO`, the
  course `AMBER`), out of reach in `HOLO_DIM`. Text outside a panel (the tabs, *ESC LEAVE*, the
  hints, the scale) is outlined in `SCREEN_BACK`: plain cream on the bridge's cream ceiling could
  not be read. Up close the ship is the holo's warm chevron; once the map leaves the ship for the
  star, the chevron gives way to a pip with a heading tick.

### 3.8 The hull's outside

The ship's skin, windows and lights (`docs/superpowers/specs/2026-09-28-ship-exterior-design.md`),
rendered in the real scene and sent to the owner on 2026-09-29. The hull is generated like the
interior, and it is the same ship: every rule below is there so the outside reads what the inside
made.

- **The skin is generated over the grid, as the interior is.** `HullLayout` decides it (pure
  data), `HullDressing` maps each record to a `HullProps` builder, and `InteriorKit` draws it on
  the own-hull layer (`ExteriorBuilder.OWN_HULL_LAYER`, light mask `1 | OWN_HULL_LAYER`), one
  merged mesh per material. Numbers:
  - a **plate** on every exposed face, standing `PLATE_PROUD` 0.05 m off a seam and `PLATE_GAP`
    0.04 m from its neighbours, with a `PLATE_BEVEL` of 0.04 m: the gap is the panel line;
  - a **0.4 m chamfer** (`CHAMFER`) on every convex edge, a strip 0.57 m across;
  - a **facet** where three chamfers meet;
  - **no chamfer into a concave corner**, or beside a shaped block's slope: the slope already
    turns the corner. The airlock's cell is left to `AirlockAlcove`, and the chamfers stop short;
  - plates and strips wear the hull livery, so the stripe runs across the whole skin.
- **Fairings are how a ship tapers.** Six light shapes, 0.3 t each, one block per taper:
  `fairing_slope`, its two long halves, an outer and an inner corner, and `fairing_half`.
  `hull_wedge` and `canopy` are the same wedge as `fairing_slope`. Shaped blocks collide as they
  are drawn. A blueprint tapers with a block, never a bespoke mesh.
- **Windows match the interior.** Every interior window has one outside, at the same height, and
  nothing outside is a window that isn't one inside; the layout reads the interior's own layout,
  so the two cannot disagree. From outside the glass is `WINDOW_GLASS`, dark amber, with two or
  three soft `LIGHT_WARM` bands on it (5 mm proud of the glass, `GLASS_Z + 0.005`, so the dark
  glass never hides them), in a chunky `TRIM` frame. The bands are the ship's
  glow, one energy for every window, and low power halves it. The glass stands clear of the
  plate (`HullProps.GLASS_Z`): a plate is 0.05 m proud and would hide glass flush with the cell
  face. A pod's canopy face is the **pod shell**, built from the interior pod's own numbers; the
  shoulders on either side are plate with a window.
- **Running strips are cyan and glow only:** `RUNNING_LIGHT`, 0.06 m wide, along the spine's top
  chamfers and up the nose's. They light nothing.
- **Lights are the generator's.** Floods under and around the belly and a forward pair at the
  bow, at mounts `HullLayout` picks, each with a fixture (a housing and lens, or a recessed lamp
  in a bezel). No block places one. `WORK_LIGHT`, a warm white, is the colour (`WORK_LIGHT_COOL`
  is kept, unpicked). Both groups cast shadows. They light the world and the hull and **never the
  interior** (mask `1 | OWN_HULL_LAYER`, never layer 2), and they work in low power at half
  strength.
- **Beams are faint.** An additive cone of the light's colour, `BEAM_ALPHA` 0.012, fading from the
  lens to nothing (strong at the lens, mostly gone by halfway), softening where it meets rock,
  gone with distance, dimming with the lamp. No hard solids: a beam that reads as a wedge is too
  strong.
- **Outside is dark, so the lights uncover things.** The outside's faint ambient is the sky's
  (the nebula's, §3.10; from 2026-12-14), and `SpacePalette.AMBIENT` where a world's air takes
  the sky's light away (§8.2), on the world environment, and a gentle bloom (`glow` on, Screen blend) so lenses, windows and strips halo
  against it. The interior keeps its own environment on its camera (§2.3). **A world with air by
  day is the exception:** there the ambient is the sky's (§8.2), so the hull is lit and the
  lights only add to it. With no air, nothing changes.
- **A ship arriving out of warp** (`WarpArrival`, ship library spec §6) is the one effect outside
  that is not a light: a wake 3 m across behind its stern, as long as the way it came in the last
  0.15 s, and a soft shell of light round the hull as it stops, growing from 1.0 to 1.6 of its
  shown bounds over 0.4 s while it fades. Both are engine `StandardMaterial3D`, unshaded and
  additive (wake at 0.45, flash at 0.5), in `SpacePalette.WARP`, a warm white near the work
  lights that bloom halos. No new shader. A spawn comes in across your view, 60° off the line to
  you: straight at you, the wake hides behind the ship. Tuned at the renders on 2026-10-03 (a
  0.6 m wake was under a pixel from 400 m; at 0.8 it was a hard white bar); the owner approved it "good enough for now" on 2026-10-08, recorded
  in the ship library spec §12.

### 3.9 Ships in a world's air

On 2026-12-10 the owner made each world's look its own (§8): what was here about worlds moved to
§8.2 and to the world sheets in `docs/design/worlds/`. What stays here is the ship's own, in
any world's air:

- **The entry glow.** A fast hull in air glows at the bow (`EntryGlow`, a child of the hull): a
  bow cap of added light, sized from `Ship.grid_box()` so it fits any ship, climbing from
  `SpacePalette.ENTRY_LOW` to `ENTRY_HIGH` with the heat. It shakes the cabin, never harder than a
  light bolt's hit. There is **no heat damage**.
- **The steady hold is not puffed.** In a well the assist's hover hold is a big constant push, and
  showing it as puffs drew a white blob under every hovering ship. Thrusters show only what the
  pilot and the assist change (`RcsShow.HOLD_SHOW` is 0).

### 3.10 The sky beyond

The universe round our system: one fixed, painted sky, **a picture to look at and a light to pull
from, never somewhere to go** (`docs/superpowers/specs/2026-12-10-space-sky-design.md`, approved by
the owner 2026-12-10; brightness settled from renders 2026-12-14). Built from the owner's two
inspiration images, concept at `docs/concepts/space-sky/`.

- **One sky, painted once.** `data/sky/space_sky.exr` (4096x2048, HDR, equirectangular; painted by
  `tools/space_sky/paint_space_sky.gd`, colours in `SpacePalette.NEBULA_*`). It is the "Nebula
  clouds" look: a bright blue core with magenta, violet and orange clouds, dust lanes and three
  layers of stars (warm, white, cool). It is never regenerated at runtime and never changes.
- **`space_sky.gdshader` is the one shader the outside's sky may use** (§5; allowed here for
  space). It draws the air and the sun as the engine's procedural sky did (the colours `AirMood`
  writes, unchanged), plus the picture times `nebula_energy`. The picture is read through
  `universe_turn`, so it stays fixed to the universe however `AirMood` turns the sky onto a world's
  up. It must not move with the sky or with you: you cannot fly to it.
- **`SpaceSky.NEBULA_ENERGY` is 0.15** (the owner's call 2026-12-14, from renders at 0.25 and
  0.15). The concept's 0.25 was seen through ACES; space here is linear. Change it only with the
  owner, from renders.
- **The anti-goal: dim, warm, chunky stays.** The sky must not drag space toward bright or blue:
  it only faintly tints the shade, a rock's or a hull's night side or a planet's, and lights still
  uncover things. `ambient_light_source` is SKY everywhere outside; the sky's share of it
  (`sky_light`) is 1 in space and leaves with the air to the world's own (0 on a default world,
  `AirMood.LIT_SKY` on Kindl, so Kindl's shade never dips at the edge of its air).
- **In air the nebula goes with the top's black**: `nebula_show = 1 - smoothstep(0,
  AirMood.TOP_FULL_AT, air)` on a default world; a world's sheet may keep some of it
  (`mood(..., nebula_in_air)`). The sky's light moves with it, so a world's own ambient is
  unchanged once you are in its air.
- **Cost:** about 0.02-0.2 ms a frame; the frame-rate floor is not touched.

## 4. Adding something new

**A new prop:**

1. Add a static function to `InteriorProps`, taking `(kit, f: Transform3D, variety: float)`.
2. Build it from kit primitives, with colours from `InteriorPalette` (add a constant if needed).
3. Add a collider if it protrudes more than 0.15 m, and a small warm light if it emits.
4. Test it in a bare frame in `test_interior_props.gd`: it builds with no grid, its colliders sit
   in front of the wall, and its collider count is pinned.
5. Render it (§6) before calling it done.

**A new fixture** (a MOUNT block drawn as a prop):

1. Add a prop in the fixture frame (§3), tested in a bare frame like any other.
2. Add its id to `InteriorDressing.draws_fixture` and a branch in `InteriorDressing._fixture`. The
   builder then stops drawing the block's own mesh inside.
3. Place anything interactable from `InteriorDressing.fixture_frame`, never from a second set of
   numbers.

**A new window:** put its glass in the `PORTAL` batch (§2.7) and give the wall behind it a hole.
Glass on its own is not a way out: keep the wall's collider whole.

**Anything on the hull's outside:** see §3.8. Colours from `HullPalette`, or the hull's livery
material; the own-hull render layer; `InteriorKit` can build there (`layer`, `light_mask`).

**A new hull prop:** in `HullProps`, from a kit and a frame; colours from `HullPalette`; tested in a
bare frame in `test_hull_props.gd`. `HullDressing` is the one place that decides where it goes.

**Thruster puffs** (`RcsShow`, flight controls spec §6): the same chunky, flat-lit puff as the
airlock's burst (`Puffs`), world-space and holding the origin's shift, on render layer 1 so
windows show them. Sized to read from 20 m (0.7–1.0 m, growing to about twice that). No new
shader.

**A new room type:**

1. Add a room block `.tres` with the same mass and power as `deck`, unless a balance decision says
   otherwise.
2. Add its id to `InteriorLayout.ROOM_IDS` and its floor colour to `InteriorPalette.ROOM_FLOOR`.
3. Give it a feature prop and a compact secondary prop, and a branch in
   `InteriorDressing._room_piece`.

**A new item** (docs/superpowers/specs/2026-09-23-hands-and-items-design.md):

1. Add a `.tres` in `data/items/` with its mass, size, grip, stow class and look.
2. Add a builder to `ItemLooks` that draws inside the item's box from kit primitives, with colours
   from `InteriorPalette`, and add its id to `ItemLooks.LOOKS`.
3. If it does something when used, give it a `use` script extending `ItemUse`.
4. If a prop should hold it, publish a spot from that prop and stock it in `InteriorDressing`.
5. Render it in the hand and on its stow point (§6) before calling it done.

**A different kind of interior** (a derelict, an enemy ship, a station):

- Keep the kit, the props and the rules. **Change colour and wear, not the style.**
- Derelict and enemy interiors should read as cold or failing: flickering or dead practicals,
  cooler light, damage, missing panels. They must differ from the player's ship **by more than
  brightness alone**.
- Palette variants belong beside `InteriorPalette`, as data, not as literals in props.
- **Abandoned (Part C, not built yet; the plan's intent, not a rule):** a place left, not gone cold.
  About half the room props knocked over, sand drifted along the walls and in from the door, a
  third of the practicals dead and a third flickering, the inner door jammed part open, a warm
  daylight spot at the doorway, and the wind heard faintly through the walls. It differs from a
  derelict by being warm and dry, not cold and failing. Part C's checkpoint settles it.

---

## 5. What is enforced by tests

`test/unit/test_visual_style_rules.gd` fails the build if:

- a colour literal appears in interior, hull, item, hand, airlock, asteroid, NPC-look or
  world-air code (`air_mood.gd`, `star_halo.gd`, `limb_glow.gd`, `planet_shine.gd` and `entry_glow.gd` are in `PAINTING_FILES`),
  or ground-cover code (`ground_cover.gd`, `cover_field.gd` and `blowing_sand.gd`, phase 2) other
  than the palettes (`InteriorPalette`, `HullPalette` for the hull's outside, `SpacePalette` for
  rocks, worlds and skitters, `OasisPalette` for the oasis's outside; `InteriorKit` is exempt: it
  packs data into vertex colours). The oasis's painting files, `place_field.gd`, `oasis_looks.gd`
  and `brick_shell.gd` (phase 3), are in `PAINTING_FILES`; `oasis_palette.gd` is the palette and is
  not. `brick_shell.gd` is also a reusable file, held off the grid. The hull's
  files are `hull_props.gd`, `hull_materials.gd`, `hull_layout.gd` and `hull_dressing.gd`, and
  the lights' are `ship_lights.gd` and `lights_panel.gd`; the sky's painter is `tools/space_sky/paint_space_sky.gd`
  and `.gdshader` (its colours are `SpacePalette.NEBULA_*`);
- `interior_props.gd`, `interior_kit.gd`, `sliding_door.gd`, `toilet_lid.gd`, `item_looks.gd`, `item.gd`,
  `glove.gd`, `hands.gd`, `airlock_hatch.gd`, `airlock_panel.gd`, `airlock_show.gd`,
  `npc_looks.gd`, `droid_look.gd`, `holo_volume.gd`, `ship_computer.gd`, `hull_props.gd` or
  `hull_materials.gd` reference the grid, the layout, the builder or the dressing (the bridge
  computer's `map_page.gd` is held to the palette too);
- the set of interior shaders changes (§2.5), or a shader under `data/materials/exterior/` (its
  subfolders included) is not in `WORLD_SHADERS`, or the sheet `WORLD_SHADERS` names for it is
  missing or does not name it (§8.1). Today: `ground_ease.gdshader`, allowed by §8.2, and `space_sky.gdshader`, allowed by §3.10.

Other interior tests pin the rest: render layer 2 and cull mask 2, no interior shadows, colliders
on protruding props, one light per cell, the doorway clearance, window glass in the `PORTAL`
batch, the pod's colliders, the helm under the seated sightline, and the airlock's haze never
whiting out the room.
`test/unit/test_mesh_winding.gd` holds every baked block mesh to Godot's winding (clockwise seen
from the front): a mesh wound the other way renders inside-out with no warning at all.

If one of these fails, the answer is almost always to fix the code, not the test. Change a test
only together with this guide, and only with the owner's approval.

---

## 6. Verifying visual work

A green test suite proves the structure, not the look. For visual work:

- **Render the real scene** from fixed viewpoints at the player's eye height (1.6 m above the
  deck): the bridge, the seated pilot's eye, a corridor, and inside each room. Send the screenshots
  to the owner.
- **Look out of the windows** from the seat and from standing: what they show must line up with
  the world outside.
- **Render the hull from outside** (§3.8): two quarters (bow port, stern starboard), the profile, above and below, with a
  fill light to judge shape and without it to judge the ship's own lights; then over a big rock's
  night side with the floods, the forward lights, both and neither. `ship_probe.gd` does all of it.
- **Cross the airlock's threshold both ways** and render just before and just after: the two
  frames should match.
- **Read scene and resource edits back at runtime** (CLAUDE.md: a clean load proves nothing for
  `.tscn`/`.tres`).
- **Compile shaders on a real renderer.** Headless runs never compile them, so run once without
  `--headless` and check for `SHADER ERROR`.
- **Measure frame time** against §2.6.

---

## 7. Directions already tried and rejected

These are recorded so nobody "corrects" the look back to one of them:

- **Moody, dark, blue-accented sci-fi** (prototyped 2026-09-23). Replaced by the warm reference.
- **A realistic take on the warm reference:** procedural panel seams, rivets, grime, carpet fibre,
  SSAO. Rejected as too costly to design and render; "fun and real enough" won.
- **Bright interior lighting.** Rendered side by side with the dim version; the owner chose dim.
- **The original bright red-and-grey palette** (starter shuttle art direction §5.2). Superseded.

---

## 8. Worlds

**Owner's call, 2026-12-10:** the chunky, warm, dim look of §1–§7 is the space style. Each world
we build may have a style of its own, so the game can be eclectic: you land and, who knows. A
world's ground, sea, sky and air, plants, towns, building interiors and people follow that world's
style sheet; ships stay in the space style wherever they are, so your ship always feels like home
(`docs/superpowers/specs/2026-12-10-world-styles-design.md`).

### 8.1 How a world gets its style

- **A sheet per world,** `docs/design/worlds/<world>.md`, approved by the owner from concept
  renders (a throwaway three.js concept of moods first, then renders of the real scene). A world
  whose look is not settled yet has no sheet, and nothing of its own is built until it has one.
- **Every sheet says:** the look in one breath; its palette classes; its light and environment;
  the shaders it is allowed, if any; what was tried and rejected; the owner's approvals, with
  dates. Below that, the world's own rules, in as much detail as its build needs.
- **§0 still binds** on every world: the frame floor, the floating origin, colours in palette
  classes, renders shown to the owner, and the owner's approval for any change.
- **A world may bring its own palette classes** (as `OasisPalette` and `WadeePalette` are), its own
  materials and environment, and shaders. **A shader outside the ship is named in the sheet that
  allows it** and in `WORLD_SHADERS` in `test_visual_style_rules.gd` (§5). The interior's budget
  of three (§2.5) is the space style's and does not count world shaders.
- A world may keep anything in §8.2, change it or replace it; its sheet says which.

### 8.2 What every world shares today

The machinery below serves every world with air, and is what a world gets unless its sheet says
otherwise. `ground_ease.gdshader` is allowed here for every world.


Phase 1 of the desert world, "air" (`docs/superpowers/specs/2026-11-03-desert-world-design.md`
§6, as built). Built from renders shown to the owner, who **approved phase 1 as it stands on
2026-11-07** ("phase 1 looks good"): the sky pairs, the halo's size, the rim, the entry glow,
`HOLD_SHOW` 0, `HEARD_OUTSIDE` / `OUTSIDE_DB` and the wind levels keep their values, and this
section and §3.8's exception are rules. *The desert* and *Ground cover* in WADIS's sheet are phase 2's.
*Palms and the oasis* and *Brick* are phase 3's, Parts A and B (the outside; Part C's interiors
will add to them).

- **No exterior shader: engine materials only**, with two exceptions. `Environment`,
  `StandardMaterial3D`, particles, and the sky's own shader (§3.10) in place of
  `ProceduralSkyMaterial`. The interior's three shaders stay
  the budget (§2.5); a fourth needs the owner first, and a world's own shader needs the owner and
  its sheet (§8.1). The exceptions are the sky's (§3.10) and, which the
  owner allowed on 2026-11-20, `ground_ease.gdshader` (`WorldSurface.ground_material()`, the
  ground chunks' material): each chunk's vertices, and their lighting, blend from the parent's drawn
  shape to their own by how far each is from the eye (`WorldSurface.morph_band`, the wadis land
  spec §8.6), so the ground comes into focus as you near it and a split or merge moves nothing;
  `WorldSurface.EASE_TIME` (half a second) is only the backstop, sliding in a chunk shown with
  vertices already inside its band (a late chunk, and a new chunk's nearest strip). **Easing is all it may do:** it moves vertices and their lighting
  normals and paints nothing, and
  once eased it draws what `BodyLook.material(false)` draws (vertex colours, roughness 1, the
  chunk's own normals, fog and shadows as the engine does them; `test/probes/ground_shader_match.gd`
  checks it). The far mesh keeps `BodyLook.material(false)`. A test holds every exterior shader to
  the sheet that allows it (§5, §8.1); this one is allowed here, for every world. **Which normals: near ground is flat-shaded, distant ground is smooth-lit** (below).
- **The sky and haze follow how thick the air is.** `AirMood` (`src/world/air_mood.gd`) writes the
  outside's `WorldEnvironment`. As the air thickens, the horizon takes the world's `sky_low`
  first, then the top takes `sky_high` (both in `SpacePalette.WORLDS`), haze comes up, the
  ambient lifts and the bloom drops (the nebula goes with the top's black, §3.10). By night the sky goes to `NIGHT_SKY`; at dusk the horizon
  warms to `DUSK` and the sun to `SUN_LOW`. The interior's camera carries its own environment, so
  the cabin never changes.
- **The sky is turned to the world's up** (`AirMood._turn_sky`), so the horizon lies flat on the
  ground wherever you stand. In air the sun is `SKY_MODE_LIGHT_ONLY` and `StarHalo` carries its
  glow, widened with the air.
- **No air, today's look plus the sky.** At air 0 every value is today's, except that space now
  has its sky (§3.10) and the shade takes its light (the ambient's source is the sky, at energy
  0.4, so `SpacePalette.AMBIENT`'s colour is used only as the sky's share falls away in air): the
  unturned sky, no fog, bloom 0.05, and the sun in `SKY_MODE_LIGHT_AND_SKY` with its own
  1° glow. A bare rock still feels like a big rock (`test_air_mood.gd` pins it).
- **The rim.** From outside, a world with air has a glow round its edge, `LimbGlow` (a child of
  its `BodyProxy`), in the world's sky colours: a ring of three rows of vertices, `RIM_ALPHA` 0.8,
  a band 6° inside the limb, bright on the sun's side and dim on the night side, fading out near
  the ground where the sky's own horizon takes over.
- **The dust goes.** `Whereabouts.dust()` fades `SpaceDust` out as the air thickens, gone at
  `Whereabouts.DUST_GONE_AT` (0.2): air does not show specks.
- **Near ground is flat-shaded; distant ground is smooth-lit, on every world design from now on**
  (the owner, 2026-12-06: "we don't want faceted, prefer smooth; that should be kept for all designs
  going forward"). It changes the rule above that the ground shader draws "the given flat normals".
  Near ground keeps its chunky facets: one flat normal a triangle, one colour a triangle. A coarse
  chunk, whose quads are `TerrainChunkData.SMOOTH_FROM_QUAD` (20 m) or more across, takes its
  lighting normals from the height field at its grid points (`grid_normals`, shared exactly with a
  same-depth neighbour, so no seam), one to a vertex; its colour is still one per triangle, so a
  far slope reads as flat colour under smooth light. The ease blends each chunk's normals to its
  parent's light as it blends its vertices, so a split or merge changes nothing you can see.
  Flat-shaded, a coarse chunk's long thin facets flip between lit and unlit row by row under a low
  sun and draw dark stripes across a range (found on Kindl, 2026-12-06; they were never shadows).
  **Built so far for the snow world only** (Kindl, `SMOOTH_FROM_QUAD`, commit 0576817): WADIS and
  the other archetypes are still faceted afar, and moving them over is a later change. Until then a new world design must be smooth-lit afar
  from the start.
- **The floating origin** (CLAUDE.md) still holds: `LimbGlow` and `EntryGlow` are children of
  members of `Universe.EXTERIOR_SPACE`; world-space particles join `Universe.HOLDS_SHIFT`, except
  an emitter that never stops (the blowing sand, WADIS's sheet, *Ground cover*).

#### Far worlds through air

How a world looks from another world's air or from space (the snow moon spec §8; Kindl in WADIS's sky and
WADIS in Kindl's).

- **One far material for every far world** (`BodyLook.far_material()`): vertex colours, lit by the
  sun, with fog off, since WADIS's exponential haze would hide a moon 150 km off. The air washes it
  instead (`BodyLook.set_far_wash`, from `AirMood`): the albedo gives way to the sky's colour as the
  emission takes its place, `FAR_WASH` 0.3 at full air (the owner at Checkpoint A, 2026-12-05: a pale slate by day, crisp
  at dusk and night, where 0.45 turned Kindl a flat pink and 0.65 a glowing disc). By night the wash is the night sky's.
  A star keeps its own material and its fog off: haze never dims the star.
- **While you are inside another world's well, every other body is drawn by its far mesh only**
  (`BodyProxy.surface_at`, `place(well_id)`): a surface is not built for a world seen across a well.
  The far mesh stands in until you cross the other's reach.
- **Far meshes sit on render layer 6, `far_bodies`** (`BodyProxy.FAR_VISUAL_LAYER`, bit 32), never on layer 1 as
  well: a light falls on anything sharing any of its bits. The sun's mask has it, so far bodies stay sunlit;
  `PlanetShine`'s leaves it out, so WADIS-shine lights Kindl's ground and never WADIS itself. Every camera that sees
  layer 1 sees layer 6 too. Rings, belts, the halo and the dust stay on layer 1.
- **The rim** (`LimbGlow`) is on the same layer. On a snow world its band is ten rows and its alpha fades
  out as (1 - the way out) cubed from 0.55, not linearly: linear alpha, lifted by the display's gamma, drew
  Kindl as a hard-edged milky disc a quarter wider than itself.
- **Seen from outside, near and far looks cross-fade** over `BodyProxy.FADE_MARGIN` as before; the far mesh
  shows ranges, lakes and the forest bands but no streams (a 14 m stream is sub-pixel from 70 km out).

### 8.3 The default world

A rolled world with no sheet of its own keeps the look it has today: engine materials, its
`SpacePalette.WORLDS` entry, and §8.2. Nothing about it changes until a design gives it a sheet.

### 8.4 The sheets

- **WADIS** (`docs/design/worlds/wadis.md`): the desert world, its sea, land, ground cover, the
  oasis town Wadoo and its people, the Wadees.
- **Kindl** (`docs/design/worlds/kindl.md`): WADIS's Christmas snow moon, lit in the middle look.
  Built on branch `snow-moon`, merged 2026-12-11.
