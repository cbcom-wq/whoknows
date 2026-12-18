---
name: building-a-ship
description: Use when designing, adding or changing a ship blueprint in the who-knows Godot project - a new ship, a second ship in a scene, a shipyard or generator emitting a grid, or moving the helm, canopy, airlock, engines, thrusters, reactors or rooms of an existing ship. Also when a ship won't launch, won't turn or brake, pitches under burn, slides long after a turn, browns out, has thrusters that never puff, or strands the player (stuck by the chair, an airlock that never cycles).
---

# Building a ship

## Overview

A ship is **one `ShipGrid` of 2 m blocks**. Everything else is generated from it and must never
be hand-placed: the hull, colliders, interior walls, rooms and doorways, the cockpit pod, the
airlock rooms and hatches, the stow points, the flight stats, and the hull's skin, windows and
lights. Building a ship means choosing
blocks and orientations, then **proving** the generated result launches, flies, can be walked
and looks right. Green tests prove structure, not looks or feel.

The worked example is the starter shuttle: `who-knows/data/ships/starter.json`, with
`starter.md` beside it explaining every block that isn't obvious. Read both before you design.
`ship_plan.gd` (beside this file) prints any ship as a deck plan and turns a plan into a ship file;
designing one from a brief is the `designing-a-ship` skill's, and the `ship-designer` agent's.

**Read first:** `CLAUDE.md` (the style guide is binding; the floating origin; no `#` comments in
`.tscn`), `docs/design/visual-style.md` §3 and §6, and `reference.md` beside this file (blocks,
orientation codes, numbers, APIs).

## Checklist

Do these in order. Each one names the check that proves it.

0. **A ship is a file** (`docs/superpowers/specs/2026-10-02-ship-library-design.md`):
   `who-knows/data/ships/<id>.json` plus `<id>.md` beside it, the id the file's name, one row
   `[x, y, z, block, orientation]` per line (`ShipLibrary.write` writes the form). Run
   `ship_check.gd` on it until it exits 0: it runs every rule (`ShipRules`) in seconds.
   `test_ship_catalog.gd` then holds it to the rules and to being usable, with no test of its
   own. F6 in the game spawns it.
1. **Lay out the decks.** −Z is the bow, +X starboard, +Y up. The proven pattern is y=0 a
   walkable cabin and y=+1 a solid equipment deck (core, quantum cells, grav plating). **Shape the
   outside with fairings, outside the cabin row** (`fairing_*`, 0.3 t each: a spine above, a keel
   below, fins on the pods, ramps at the ends); the skin chamfers every other convex edge for
   free. The cabin row keeps its full blocks, so nothing inside moves.
2. **Place what the player needs:**
   - exactly one `core`, with every block face-connected to it;
   - **one flying seat:** a `pilot_seat` looking straight at a `canopy` block, which makes a
     cockpit pod (small ships), or a `helm` with a canopy face straight ahead, which glazes every
     canopy as a band of tall glass (a bridge, big ships:
     `docs/superpowers/specs/2026-10-09-ship-bridge-design.md`). Keep the cell behind it walkable
     deck: you stand up into it. A bridge adds `captain_chair`s (on a dais, ramp behind) and
     `crew_station`s, any number; they are sat in, never flown from.
   - an `airlock` with **exactly one** horizontal face onto an empty cell (its outer hatch), and
     walkable deck straight through on the opposite side, not a room. Its hull alcove gets the
     hose's reel and nozzle by itself (`AirlockAlcove.reel`): there is nothing to place.
   - **boardable on a world:** every horizontal outer hatch over 0.45 m (`Airlock.HATCH_STEP`)
     above the ground it stands on (its legs' feet, at least 0.4 m under the keel and 0.1 m under
     its lowest hanging look: `Ship.stance_depth`)
     has a ramp; none faces up or down. The ramp builds itself
     (`AirlockAlcove.ramp_plan`, `LandingRamp`): straight out of the hatch at 30°, `sill / sin 30°`
     long, so **keep the cells it comes down through empty**, below the outside cell too. The
     probe's and `ship_check`'s `ramp` line per airlock says `step`, `ramp: <sill> m, <length> m
     at <angle>°`, or `NOT BOARDABLE ON A WORLD` with the blocks in the way. A hatch with no way
     up (`AirlockAlcove.way_up_for(plan) == AirlockAlcove.NONE`) refuses the step out on a world
     (`No ramp · 4 m drop`): the ship can still land, but nobody leaves it there. **`NOT_BOARDABLE`
     and `FEW_LEGS` are rules now:** `ship_check` exits 1 on either, and `test_ship_catalog` fails
     the ship. Ramps run from about 4.9 m (Lamplighter) to 10.1 m (Warden): read your own `ramp` line.
   - **four landing legs** place clear of ramps and thrusters; `ship_check` prints `legs 4`.
     They place themselves (`LandingLegs.plan`, desert world Task 15): one per quadrant, as far
     out toward each corner as a mount allows, mirrored when the hull is. A mount is a cell with
     a whole, open bottom face above the keel's plane (off the keel strip), not an airlock or a
     turret, whose leg (at most 4 m) hangs through no block, no ramp's path or a cell beside it,
     and nowhere under or beside an engine or an RCS block whose exhaust faces down. So **leave
     such cells under the hull's outer edge**, fore and aft, port and starboard. Read the line:
     `legs    4: fore port (…) 2.98 m, …; feet … m under the origin (keel … + …)`; `ONLY n FIT`
     means the ship stands crooked or on its keel.
   - **its lowest hanging look clears the sand by 0.1 m** (the owner's rule, 2026-11-05): the legs
     lengthen by themselves until it does (`LandingLegs.stance_for`, `HANG_CLEAR`), so a belly
     turret or a flood's housing costs ramp length, never placement. The `legs` line says why it
     stands where it does (`: its lowest look 0.88 under the keel, cleared by 0.10`), and the
     probe's `hang` line must not say `TOUCHES THE GROUND`. A deeper stance lengthens every ramp:
     read the `ramp` line again after adding anything under the belly.
   - room blocks (`bunk_room`, `galley`...) each touching walkable space for their doorway.
     **Every doorway leaves a 0.8 m way straight through it** (`InteriorBuilder.blocked_doorways`,
     `DOORWAY_CLEAR_WIDTH`: the 0.7 m body and 5 cm a side). The layout keeps a room's deep main
     piece (bunks, galley counter, washstand: `InteriorProps.FEATURE_DEPTH` over the 0.5 m jamb)
     off the walls beside its doorway, so this holds by itself; a new room piece or a deeper one
     must keep it. `ship_check` and the probe print `doors`, flagged `BLOCKED` (and `ship_check`
     exits 1); `test_ship_catalog` fails the ship.
   - **the maintenance droid's needs** (NPC foundation spec §14), on any ship with 12 or more
     walkable cells: a `closet` for its dock (otherwise it docks in the walkable cell farthest
     from the helm), and every porthole, console, locker and fixture it tends reachable on foot
     from there over `DeckPaths`, which leaves out the airlock and every fixture's own cell.
     Fixtures side by side can wall off part of a room. `DeckPaths` steps diagonally past the
     corner between two **quiet fixtures** (core, machine, bridge computer), where the floor
     round that corner is open, but never past the helm. On the starter every job is reachable.
     Jobs it cannot reach are dropped; the probe prints the dock and names them `UNREACHABLE`.
   - **a `computer`** (optional) for the bridge computer's holo table, a quiet fixture: put the
     cell its frame faces (its operator's spot) on walkable deck, within the Interactor's 2.5 m of
     its buttons (and with nothing solid between that eye and them:
     `test_looking_at_a_button_from_its_operator_s_spot_finds_the_button`), and face it so the operator looks out of a window (the owner's wish, 2026-09-27:
     on the starter, the port front corner, facing aft). A console it displaces moves aft. The
     probe prints each table and where you stand to use it. Its station's eye (1.85 m up, 0.9 m
     behind the holo's centre, up to 2.34 m while orbiting) must be clear of the ceiling and
     walls; the probe prints it (`eye ... m up, orbiting to ... m`, flagged
     `EYE IN THE CEILING`).
   - **weapons** (optional; `docs/superpowers/specs/2026-10-11-ship-weapons-design.md`, `reference.md`
     *Weapons*): `turret_light` (0.8 t), `turret_heavy` (2.0 t) and `weapons_station` (a seat).
     **Every turret stands on an open face and its `TURRETS` note shows its sky; under 25%
     (`TURRET_BLIND`) move it.** The block's orientation names the face it stands on (the table in
     `reference.md`; `SkyMap.normal_of(o)` answers any orientation), and a face onto another block
     is `TURRET_BURIED`. A turret takes the place of a fairing half or a hull plate, never an extra
     cell, so read the new mass, power and balance from the check (see *Mistakes*). **At most one `weapons_station`
     (`TWO_WEAPONS_STATIONS`); a heavy turret without one fires on its own.** A station takes the
     place of a `crew_station` and passes the same seat rules. **Spread them so they bear
     together:** a pilot shows one face, and only the turrets that bear on it fire. The probe's
     `face` line says how many; the starter's dorsal and ventral pair bear together only on the
     rim of their skies, so it fights with one (`reference.md` *The pilot and the end of a ship*).
3. **Damage** (`docs/superpowers/specs/2026-10-03-ship-damage-sections-design.md`): a ship
   takes damage as **six hull sections and its components**, not block by block (`ShipDamage`):
   - **the sections** are the launch layout's thirds (bow, midship, stern) split port and
     starboard; the centre line is in both. Every block that is not a component is in one: its
     `hp` (in its `.tres`) adds to its section's. Hull damage changes only looks and pieces,
     never what the ship can do;
   - **the components** are the `thruster`s (as one, the engines), the `quantum_core`, the
     `computer`, the cockpit (`pilot_seat` and every `canopy`) and **each turret on its own**
     (`turret:<x>,<y>,<z>`, labelled TURRET 1... bow first; slews at half rate and recharges
     twice as long below half, silent and parked wrecked, mended from outside and never knocked
     off). Damaged under half: half
     thrust, half power, a glitching table and a 20 s warp spool, a cracked canopy and a sluggish
     assist; wrecked: none, crippled, dark and no warp, assist off (a centred stick still damps a spin; mending it turns the assist back on). They are mended where they
     sit, so put the core and the table where the torch reaches them from walkable deck;
   - **give each section pieces to lose:** plating and fairings (`ShipDamage.STRUCTURE`)
     outside the cabin's shell (`Ship.inner_cells`), whose loss cuts nothing off. Below half a
     section sheds them, outermost first, and welding brings them back. A section with none never
     shows a hole; the probe's `damage` line prints each section's hp and pieces and flags `NO
     PIECES`;
   - **the cabin keeps its shape:** nothing in the shell is ever a piece; inside, the whole
     cabin scorches below 50% HULL and chars, sparks and flickers below 20%;
   - **the hull is mended from outside only** (`RepairTorch.SECTION_RATE`): a section a
     spacewalker cannot reach the outside of cannot be mended;
   - the ship must not be **crippled as built**: the probe's `damage` line says so;
   - **HULL % at 0 destroys the ship** (`docs/superpowers/specs/2026-10-24-hostile-ships-design.md`
     §8): a section at 0 passes what it cannot take to its neighbours (`ShipDamage.NEIGHBOURS`),
     components never do, and a wrecked core alone still only cripples. The core goes up at the
     middle of the `quantum_core` blocks (`CoreBlast.core_of`), the blast scaled by mass, the ship
     breaks up, everything aboard dies and no wreck is left. A new ship needs nothing for this;
   - **damage shows on the skin:** a hurt cell's plating, trim and glass are multiplied by its
     stage colour (`ExteriorBuilder.set_stage`, in place). A new hull piece must be marked to its
     cell in `HullDressing` (`reference.md`), or it stays clean when its section is scorched.
4. **Propulsion:**
   - main `thruster`s oriented FORWARD (`o=0`), at the stern;
   - `rcs` in **opposed pairs** on every axis: pitch, yaw and roll both ways;
   - a **retro pair** (BACK, `o=4`) so the ship can brake;
   - **side and vertical thrust sized for the feel you want.** Assist cancels drift with them, so
     `lateral / mass` is how fast travel swings onto the nose after a turn (see *What the
     blueprint decides about flying*);
   - **every `rcs` block's exhaust face open:** the face opposite its push must not touch
     another block, or its puffs are born inside that block and never show;
   - if the pilot should *see* the thrusters fire, some `rcs` in view of the pod or a window.
     Otherwise they are only heard from the seat.
5. **Validate:** `ShipValidator.validate(grid, catalog)` returns **zero issues**. Warnings count:
   a ship you give the player must not greet them with a brownout or a dead airlock.
   **A library ship must also fit the oasis pad on WADIS (`p3`):** `test_every_library_ship_fits_the_pad`
   (`test_desert_world.gd`) wants its half-diagonal plus 5 m inside the pad's radius, which is
   26 m in `data/systems/kesdra.json`: at most 21 m, or the pad grows with the ship.
6. **Balance:** read `ShipStats.compute(grid, catalog)`:
   - `power_gen > power_draw`, with margin;
   - no zero component in `torque_budget`;
   - `thrust_budget[&"reverse"] > 0`;
   - **it lifts off a 7 m/s² world: `CANNOT_LIFT` clear.** `thrust_budget[&"vertical"]` over mass
     must be at least `ShipRules.LIFT_MARGIN` (1.3) times 7: 9.1 m/s². The starter's is 9.5
     (margin 1.35), so it has little to spare: a heavier turret or a longer hull can break it.
     `ship_check` and the probe print it as the `lift` line. Planets pull 2 to 7 m/s², moons 1 to
     4, and the gravity hold spends this same vertical budget (`reference.md` *Gravity and
     landing*);
   - **near the ground of a thick world its top speed is √(forward accel / `DRAG_K`)**
     (`WorldGravity.DRAG_K` 1/720, at air 1): the `drag` line of `ship_probe`. The starter's is
     about 101 m/s unboosted; boosted it would pass the 120 m/s cruise limit, so it caps there.
     A slow-forward ship has a low ceiling in air (forward 4 gives 54 m/s), which is the air
     doing its work, not a bug (`reference.md` *Air*);
   - **air is read in one place.** Wind, glow and drag read `Whereabouts.air()` (the focus) or
     `WorldGravity.air_at(p)` (a body), both from `WorldRecipe.air_at`; never work air out from
     altitude elsewhere. Space and a spacewalk with no ear are silent (`WindSound`);
   - **nothing outside gets a shader or a colour literal.** Rim and entry glow use engine
     materials only (`Environment`, `StandardMaterial3D`, particles; the sky is the one allowed
     shader, `SpaceSky`, visual-style §3.10),
     colours from `SpacePalette`, files in `PAINTING_FILES`; a fourth shader needs the owner
     (visual-style §3.9 and §8.2; a world's own shader is named in its sheet, §8.1);
   - `torque_imbalance` within a few % of `torque_budget` on each axis. Fix it by moving mass or
     thrust, not by weakening the RCS. Fairings above the thrust line count: the reshaped
     starter's spine and fins put pitch at **4.77% of the 5% limit** (4.91% before its two turrets), so leave headroom;
   - the feel numbers (`torque_budget / inertia`, and each thrust budget divided by mass) are
     what you meant. The probe prints them.

   Pin all of this in a test (`reference.md` has one). The starter's numbers live only in its
   comments, so nothing would catch it drifting.
7. **Wire the scene:**
   - **every ship goes through `Fleet`** (`docs/superpowers/specs/2026-10-02-many-ships-design.md`):
     the starter is `/Ship`, an instance of `scenes/ship.tscn`; any other is
     `fleet.spawn(grid, place)`, which gives it an `interior_slot` and a name never reused
     (`Ship2`, `Ship3`...). `ship.tscn` holds everything one ship needs to be flown (seat,
     `FlightComputer`, `PilotControls`, `MotionCoupling`, canopy view), and `Ship` places its own
     `PilotSeat` from `InteriorDressing.fixture_frame` after every rebuild. The flight scene's
     `_wire_ship` hands each ship the game's one `CameraDirector` (`seat.director`,
     `pilot.bind_director`), `pilot.lights` (or L and K do nothing), its warp, its sensors'
     sources and its crew's ledger. `Ship` makes the `RcsShow` puffs, `ShipLights` and the
     bridge's lights panel itself;
   - **every ship is usable** (the owner's rule, 2026-10-02): you can board it (F8 to the nearest
     other helm, or any ship's airlock from a spacewalk), fly it, and it saves. Only where you are
     (`home`: the ship you stand in, or a base you are in) draws its hull on `OWN_HULL_LAYER`
     (`GridHome.set_own`). The probe's
     `fleet` line and `test/probes/fleet_play.gd` prove it;
   - the avatar's starting spot from `InteriorBuilder.floor_y(cell)` (the flight scene's
     `_deck_spot`);
   - **a base is a grid too** (`docs/superpowers/specs/2026-09-26-habitat-modules-design.md`):
     `Ship` and `Base` both extend `GridHome`, and a base's hub is built by the same
     `ExteriorBuilder`, `InteriorBuilder` and airlock code from its `BaseSite`'s grid. Anything
     that changes how a grid becomes an interior or an exterior, or how airlocks bind, must keep
     `Base` working: run `test_base.gd`, `test_base_boarding.gd` and `test/probes/fleet_play.gd`
     (and `test/probes/base_probe.gd` for anything a base shows);
   - **interior slots come from `InteriorSlots`**, one pool shared by `Fleet` and `Bases`
     (`fleet.slots`, `MAX` 16): never hand one out by hand, and give it back when a home is freed;
   - anything outside the hull goes in `Universe.EXTERIOR_SPACE` (CLAUDE.md);
   - **a ship's state round-trips through the save** (`docs/superpowers/specs/
     2026-09-26-saving-design.md`). A block with state of its own (a fixture, a store, a door that
     can be left open) needs a `to_dict`/`from_dict` gathered by `Ship.to_dict`, a busy source in
     `Ship.busy()` if it has actions that run over time, and a line in
     `test_save_scene.gd`'s round-trip. The probe prints `save ... round-trips`. The lights are
     a `lights` part (`{"floods", "forward"}`); a save without one loads with both off;
   - **the warp** (`Ship/Warp`, a `WarpDrive`; `docs/superpowers/specs/2026-09-28-warp-design.md`):
     every ship gets one, and the flight scene binds it (`_wire_warp`). While it travels it
     freezes the hull kinematic and clears its layer and mask, restoring them at drop-out. Anything
     that sets the hull's `collision_layer`, `collision_mask` or `freeze` must check
     `warp.travelling()` first. How far a ship can warp is set by its store; the probe prints
     `warp    reach ...`;
   - **near a world** (`docs/superpowers/specs/2026-09-30-world-scale-design.md` §5.5, §6):
     - **the assist's limit climbs with altitude** (`FlightComputer.speed_limit`): anything else
       that caps the hull's speed must use `current_limit`, never `CRUISE_LIMIT_MPS`, and a
       ship's `Whereabouts` must be wired (`flight_computer.whereabouts`) or it is held to
       120 m/s everywhere. `locked_speed` is re-clamped to the limit every tick, so a lock set high
       in a well drops to cruise on leaving it;
     - **the hull is a space anchor** (`AsteroidStream.SPACE_ANCHOR`, joined in `Ship._ready`),
       so a world's `WorldSurface` keeps solid ground under it with no wiring. Anything else that
       flies near ground (a wingman, a pod) joins that group with its `ANCHOR_RADIUS` meta, or the
       ground under it is not built and the floor does not lift it;
     - **the sea** (`docs/superpowers/specs/2026-11-19-wadis-land-design.md` §7.3): a hull never
       lands on water. The hull's mask includes `WorldSurface.WATER_LAYER` (256, only hulls),
       so it rests on the water; `LandingMonitor` counts ground alone as touching and says
       "On water" while only water holds it; feet on the beach with the stern in the sea lands.
       A hull restored landed over deep water floats. Anything that sets the hull's mask keeps
       `WATER_LAYER`; nothing but a hull masks it. **No stepping out over deep water:** the room
       panel refuses ("Over deep water", `Airlock._over_deep_water`) while the water over the ground
       HOME_OUT (1.5 m) outside the outer hatch is deeper than `Avatar.TREAD_DEPTH` (1.3 m, chest),
       so no one is left treading water beside a hatch they cannot reach; wading depth is fine.
       The water comes from `GridHome.water_depth_at(p)` (`Ship`'s is `WorldGravity.sea_at(p).x`).
       The probe prints `water   hull masks the sea yes; no one else does yes`;
     - **a ghosted hull** (mask 0, at warp) is never lifted by the floor: it passes through
       everything on purpose, so do not give it a mask to "protect" it. The probe prints
       `worlds  hull is a space anchor yes; speed limit knows where it is yes`;
     - **a ship must land, or refuse with *UNEVEN GROUND*, on a boulder field** (desert world
       phase 2): every world has solid boulders up to 4 m across, so its legs will stand on
       stones. Run `desert_render.gd -- <out> cover` (windowed, `reference.md` *Commands*): it
       brings the starter and the Warden (the heaviest) down on the densest talus spot it finds
       on p3, the desert, and prints
       the monitor's word (`LANDED` and the tilt, or the refusal), the damage and any stone inside
       the hull's colliders. Both land, tilted 8.6° and 7.8°, undamaged, nothing inside. Never a
       crash, a hull stuck on rocks or damage. Anything that changes the legs, the stance, the
       keel or `LandingMonitor` reruns it. It is not in `ship_probe.gd`, which runs in space at
       the start: landing on boulders needs a hop to p3, a talus search over the scattered cover
       and that cover field built, which `desert_render.gd -- <out> cover` does (final review
       M6). It lands the starter and the heaviest library ship (found by mass), so a new ship
       is landed there only if it is the heaviest: a lighter one with a wider or odder stance is
       brought down the same way by hand;
8. **Run the full suite** (`who-knows/run_tests.ps1`). It takes **about 17 minutes**, longer than a
   single command's timeout: run it in the background, logged to a file, and wait for the end. Add
   ship-specific tests: launches, stats, rooms, and the pod and airlock present.
9. **Probe the real scene:** run `ship_probe.gd` (in this folder) **without** `--headless`.
   `--ship <id or ship .json>` probes that ship instead of the starter (saving off); the two-ship
   pass then parks the real starter beside it. It prints:
   - the validator, the stats, the `balance` line (each axis's imbalance as a share of authority,
     flagged `OVER 5%`), and the feel numbers;
   - any `rcs` whose exhaust is `BLOCKED`;
   - the `rules` line (`0 broken`, or each `<-- CODE`) and the notes;
   - rooms, pods and airlocks;
   - the `beds` line: bunk markers and beds (`<-- NO BEDS` when a ship with bunks has none);
   - **the hose:** every airlock alcove has a `HoseReel` with a stocked nozzle. The `hose` line
     prints, per airlock, whether `alcove.reel` and `reel.item` exist, and flags `NO REEL` or
     `NO NOZZLE`;
   - **the hull:** `skin` (plates, chamfers, corners, facets, nozzles), `windows N outside for N
     inside` (with `UNMATCHED` naming any inside window that has no place outside), and `lights  5
     floods, 2 forward` on the starter (the four belly corners and one on the keel, and a forward
     pair); `panel` says whether the bridge has its lights panel; `tint` counts the cells the
     damage tint reaches and flags `VERTICES WITHOUT A CELL`;
   - `toilet`, on a ship with a bathroom: whether the Interactor finds the shut lid and, in a dev
     build, the QE refill button under it once it is lifted, and whether the button fills the
     store (`NOT FOUND`, `NOT FULL`). It writes `probe_toilet_shut.png` and
     `probe_toilet_open.png`;
   - **your own hull through your windows:** the `seen` line counts the skin seen from inside and
     flags any of it `IN THE CABIN` (a cabin cell, or the block over one), where it would stand
     between the eye and the glass;
   - `doors`: every room's doorway 0.8 m clear, or `BLOCKED` with the cell and what stands in it;
   - the droid's dock and its jobs, flagging any `UNREACHABLE`;
   - **the turrets:** a `turret` line each (`turret  Turret_0_2_0 turret_light at (0, 2, 0), sky
     100%`), or `turret  none`. Read the sky: under 25% is `TURRET_BLIND`, and the Warden's
     flank pair at 91% is the lowest on a library ship;
   - **the face:** `face    best (0.0, 0.0, -1.0), 2 of 2 bear; flown (0.0, -0.71, -0.71), 1 bear`:
     `Broadside.best_face`, then `ShipPilot.sure_face`, the one a pilot flies. The second count
     is what a ship fights with. The three library ships' are in `reference.md`;
   - fps.

   It also sits, stands and walks, and flags `STUCK`; on a bridge it sits in **every** seat (the
   `seats` line and a `seat` line each: helm, stations, captain's chair) and renders each view and
   the bridge from the dais. A bridge must break none of `NO_HELM`, `TWO_HELMS`, `NO_STAND`,
   `SEAT_FACES_WALL`, `DAIS_BLOCKED`, `UNREACHABLE`. Look for `SHADER ERROR` too: headless never
   compiles shaders.
10. **Render and show the owner:** eye-height (1.6 m) views of the bridge, the seated view, the
   corridor, each room and the exterior, plus an outside view with each RCS axis firing (every
   block's puffs should show). Cycle the airlock both ways, look out of the windows, and hold
   ≥80 fps at 1280×720. **Look out of every seat's glass at your own ship:** the hull beyond the
   cabin shows (the bow under a turret, the flanks past a band), and nothing of it blocks the
   glass. **The hull views** (the probe writes them): two quarters (bow port,
   stern starboard), the profile, above and below, fill-lit to judge the shape and **dark with the floods, the forward
   lights and both on** to judge the lights; and the ship **by a big rock's night side**, nose on
   with the seat's view and belly down over it. The worst view is seated by the rock with both
   groups on; the starter held 143–150 fps there on 2026-09-29, and 130 on 2026-10-02 (`main`
   and `many-ships` alike, the same box), with or without a second ship 300 m off. **Damage** (anything touching damage, its
   looks or the cabin's shell): render `test/probes/damage_review.gd` before merging. It shows
   the hull intact and with the port sections at 70%, 35% and 0% (fill-lit: scorched in
   patches, then pieces off), the cabin at eye height at 60%, 35% and 15% HULL, the bridge
   computer intact, glitching and dark, and the seated view with the cockpit damaged and wrecked.
   The cabin must keep its shape: same rooms, pod, helm and doors.
11. **Fly it:** a steady turn on the arrow keys, a clicked heading 120° away, and a speed-locked
    turn at cruise. Compare them with the feel numbers you meant.
12. **Armed ships:** anything that changes a turret, the sky map, the fire control or the station
    reruns `test/probes/combat_probe.gd` (`reference.md` *Weapons*) and its renders, and
    `test/probes/fleet_play.gd` (seats and ships change). Aim it at targets above and below as
    well as ahead, or the dorsal and ventral turrets read `NO ARC` and fire nothing.
13. **Its pilot** (`docs/superpowers/specs/2026-10-24-hostile-ships-design.md`): every ship has a
    `ShipPilot`, so any ship can fight you, and yours can fight for you, with nothing wired.
    What it needs from the blueprint: turrets that bear together (the `face` line), a `computer`
    (it runs there: wrecked, the pilot is gone; a ship with none has a pilot nothing can kill),
    and the same side and brake figures you do (a jink is `lateral / mass`; the least of `reverse`,
    `lateral` and `vertical` over mass is how far ahead it looks for rocks). Anything that changes
    how a ship flies, fights, or takes damage reruns `test/probes/duel_probe.gd` (`reference.md`
    *Commands*), and `test_ship_pilot.gd`, `test_pilot_steering.gd` and `test_ship_destroyed.gd`.

14. **Its bunks are beds** (`docs/superpowers/specs/2026-12-13-day-night-design.md` §4): a `bunk_room`
    leaves a `Bunk_<x>_<y>_<z>_<n>` marker over each bunk's mattress and `Ship._place_beds()` puts a `Bed`
    there, so every bunk can be slept in (`Ship.beds()`). A new bunk-like feature needs its marker and a line
    in `test_ship_beds.gd`; `ship_probe.gd` prints a `beds` line and fails ("NO BEDS") for a ship with a
    bunk room and none. A bed refuses on a hostile within 40 m (a species with `hostile_to_player`), and
    while Kerzental is under attack; it needs the scene's `_wire_bed` hook (`flight_test.gd`).

## What the blueprint decides about flying

Flight assist is the same for every ship (`docs/superpowers/specs/
2026-09-25-flight-controls-design.md` §5): it asks for 60°/s on each turning axis, and it spends
the **whole** side and vertical budget cancelling drift. The only thing that differs between ships
is the blueprint's budgets, so the grid decides the feel:

| Feel | Comes from | Starter shuttle |
|---|---|---|
| How fast a turn starts and stops | `torque_budget / inertia`, per axis | 1.48 / 0.71 / 1.84 rad/s² (pitch / yaw / roll) |
| A clicked heading swinging on | the weaker of pitch and yaw above | 120° in 3.1 s on the flat starter; not re-measured on the reshaped or armed one, a little slower; yaw, the weaker axis, is 0.71 either way |
| Travel swinging onto the nose after a turn | `thrust_budget[&"lateral"]` (and `vertical`) / mass | side 4.7 m/s², vertical 9.5: 100 m/s sideways takes about 21 s |
| Lifting off a world; what the gravity hold has left to climb with | `vertical / mass` against the pull | 9.5 m/s² up against 7: margin 1.35 (`ShipRules.LIFT_MARGIN` 1.3) |
| Braking; a speed lock slowing down | `reverse` / mass | 4.7 m/s² |
| Accelerating; a speed lock catching up | `forward` / mass | 14.2 m/s²; in thick air its top speed is √(forward × 720): about 101 m/s |
| Thrusters the player sees | each `rcs` block's exhaust face open and in view | 6 of 8 blocked (only the pitch-down pair shows); none in the pilot's view |
| Warp reach on a full store | `(quantum_capacity − WarpPlan.WARP_BASE) × WarpPlan.WARP_M_PER_QE / 1000` km | 14,500 km on 1,200 QE (7,000 km on its starting 600) |

The figures are the **reshaped starter's** (110 blocks, 105.7 t with its two light turrets; the spine, fins and keel are 24 fairings, 7.2 t; the
reshape's 26 added 7.8 t before two cells became turrets). Before the reshape it was 1.60 / 0.74 / 2.05 rad/s², 15.5 forward, 5.2 brake and side and
10.3 vertical; this table had said 1.74 / 0.79 / 2.05 and 5.4 since well before that, and was
already stale. Weight added outside the thrust line slows every axis, so re-measure with the
probe after any fairing.

A ship that slides for 20 s after a hard turn at speed is not a controls bug. It needs more side
thrust.

## Mistakes already made (don't repeat)

| Mistake | What happened | Do instead |
|---|---|---|
| Engines only at y=0, mass at y=+1 | 686,582 N·m pitch under burn against 160,000 of authority: unflyable | Raise the thrust line (a stern-roof thruster bank) or lower the mass |
| One UP + one DOWN RCS on opposite sides | Both rolled the same way: no roll authority | Mirror each vertical pair port and starboard |
| All engines facing aft | `reverse` = 0: the ship could never slow down | A retro RCS pair facing BACK |
| More thrusters, same power | A brownout warning on a starter ship | Add a quantum core (36 MW each); reactors are gone |
| Seat position hard-coded in the `.tscn` | The collider and the drawn chair drifted apart | `fixture_frame`, the one source for both |
| Stand-up at a fixed offset from the chair | Wedged between the chair and the pod glass | `PilotSeat.STAND_SPOTS` + `Avatar.can_stand_at`; keep the cell behind the helm walkable |
| `ShipGrid.cell_center().y` for interior things | Off by the storey offset (storeys are 2.6 m, cells 2 m) | `InteriorBuilder.floor_y()` / `interior_center()` |
| Airlock with 0 or 2+ faces onto space | Inert: dressed as a plain room, never cycles | Exactly one open face; open deck through the inner hatch |
| Two ships sharing `interior_slot` | Their interiors overlap at y=−5000 | One slot each (2 km apart on x) |
| A node outside not in `EXTERIOR_SPACE` | Left behind by the 2 km origin shift | Join the group, or listen to `Universe.shifted` |
| A collision mask pinned as a number in a test (`1 \| 64 \| Npc.LAYER`) | Adding the `terrain` layer for worlds' shells broke five tests at once; adding `WorldSurface.WATER_LAYER` broke `test_floating_origin_scene.gd`'s again (a test still said `64` where the name was `AsteroidBody.LAYER`) | Build expected masks from the named layers (`BodyProxy.LAYER`, `AsteroidBody.LAYER`, `Npc.LAYER`, `WorldSurface.WATER_LAYER`), and check the hull meets worlds: the probe's `bumps` line |
| A hull's ground read to the seabed over a sea | A hull skimming open sea made `_solid_now` build seabed chunks on the main thread (about 2.5 ms each), far out of its reach, once Task 20 made it want solid chunks over water; and a hull restored "landed" on the sea read as resting (the analytic gap to the surface is 0) and stayed frozen on the water | A solid chunk wholly more than `SEABED_REACH` under the sea carries only its water body (`TerrainChunkData.seabed_left_out`); `LandingMonitor._set_down_again` lets a hull go when the ground under it is more than `RESTORE_SLACK` under the surface and nothing solid is in reach (`_water_under`). `test_a_ship_restored_landed_over_the_sea_floats_not_landed` |
| A `#` comment in a `.tscn` | A silently dropped property or node, or a hung load | Comments in the `.gd`; read properties back at runtime |
| "Tests pass, so it looks right" | Whiteout steam, a head in the lights, rocks for puffs | Render at eye height and send the owner the pictures |
| RCS packed against other blocks | On the starter shuttle, 6 of 8 fire into a neighbour: yaw into pitch-down, pitch-up into the hull wedges, retros into pitch-up. Their puffs never show, and no validator rule catches it | Leave the face opposite each `rcs` block's push open to space; the probe flags `BLOCKED` |
| "Assist will stop the slide" | 500 kN of side thrust on 92 t: 100 m/s sideways takes 18 s to cancel after a turn | Size `lateral` / mass for the feel; assist can only spend what the RCS has |
| All RCS behind and above the helm | The pilot hears every thruster and sees none | Put some in view of the pod if they should be seen |
| A windowed script loading `flight_test.tscn` with saving on | Saving is on outside `--headless`, so a probe or render script would load and overwrite the owner's real game | Set `scene.save_enabled = false` before `add_child`, as `ship_probe.gd` does |
| Giving a new fixture state the save doesn't know | Quit and relaunch: the fixture is back to its defaults, silently | `to_dict`/`from_dict` on it, gathered in `Ship.to_dict`, and a round-trip test |
| A door trigger that sees only the avatar | Found while planning NPCs: a sliding door has no collider, so the droid would have trundled through it shut | `SlidingDoor.OPENS_FOR` is the avatar's layer and `npcs` (layer 8); anything new that opens for people opens for NPCs too |
| "The table adds 300 kg" | The bridge computer's spec pinned the starter at +300 kg and +0.3 MW, but the table replaced a 0.4 t deck cell drawing 0.1 MW: the ship came out 100 kg lighter, and the yaw imbalance the spec said it would ease doubled (still 0.3% of authority) | A block that replaces another changes the figures by the difference. Read the new ones from `ShipStats` (the probe), never add a block's own mass to the old total |
| A fixture beside two others on a bridge | The bridge computer in the port back corner, with the core and the machine, cut the droid off from the whole front of the bridge: helm, core, portholes, the table itself | Keep a way round on foot. `DeckPaths` now squeezes past the corner between two quiet fixtures; a new fixture that is not quiet gets no such step, so check the probe's `UNREACHABLE` line |
| A quiet fixture where the consoles are | Its own walls go plain, so a fixture at the glass or beside the helm would take the bridge's consoles with it, and the shoulder's desk would stand 5 cm from it | `InteriorLayout._handed_consoles` hands the console straight back to the last open cell's same wall; the shoulder drops its desk in front of a fixture. Render the corner it went to |
| `BlockInstance.hp_current`, never set | Every placed block sat at 0 hp from Slice 1 on; read as hp left, every ship would have been a wreck the day damage arrived | Blocks store **damage taken** (`damage`, 0 intact); older saves read as intact with no migration |
| Giving the hull a method it can't have | The hull `RigidBody3D` and the interior's code-made `StaticBody3D` have no script, so `receive_hit` could not live on them | `Hit.deliver(collider, hit)` calls a `&"receive_hit"` Callable in meta; hull colliders carry their cell in meta `&"cell"` (alcoves add several colliders for one cell, so shape index ≠ coord) |
| Raycasting a body built this frame | The torch's tests hit nothing: a new body joins the physics space on the next physics frame | Wait a physics frame (`await wait_physics_frames(2)`) before querying what a rebuild made |
| The plating's vertex colour after main's livery took `COLOR` | The skin wrote `HullPalette.PLATE` into its `HULL` batch, which the livery ignored until the damage merge made it multiply by `COLOR.rgb`: every plate would have darkened by the plate colour | The plating's vertex colour is the cell's stage colour, `UNHURT` (white) when whole; `test_an_unhurt_cell_s_plating_is_white_so_the_livery_is_as_painted` |
| Re-dressing the skin for one stage | Rebuilding the skin from the layout costs 53 ms on the starter, and would replace the lens meshes and window glow `ShipLights` holds | `set_stage` recolours the cell's vertex runs in arrays kept from the dressing and re-adds the touched surfaces once at the end of the frame (~1.5 ms). Never read a mesh's arrays back to do it: that stalls on the GPU (5–25 ms) |
| Recolouring one interior cell | The dressing is a few merged meshes, so there is no one cell's mesh to tint | A stage seen from inside rebuilds the interior once, deferred (`Ship._queue_rebuild`), leaving the hull standing: ~125 ms on the dev Xeon |
| Letting damage knock off cabin blocks | After a hard crash onto a planet the cabin had reshaped round the owner: a little room with the chair, and no way to sit back down to fly | Nothing in the cabin's shell (`Ship.inner_cells`) is ever one of a section's pieces; a save missing shell blocks gets them back from the model on load |
| Merging damage work on green tests | The cabin's shell went to `main` with no renders; the owner had to ask for them, and the first ones showed the cabin's sparks as chunky white tiles hanging in the air | Render `damage_review.gd` and show the owner before merging (step 10). Sparks are 1.5 × 5 cm and live 0.3 s |
| Damage block by block | Every one of the starter's 110 blocks took damage and was welded on its own, inside and out; the owner found repairing "a little too tedious" (2026-10-03) | Six hull sections mended from outside and four components mended where they sit (`ShipDamage`). A new system breaks only if it is made a component, with the owner's say |
| A wrecked cockpit that only took the assist away | A rock wrecked the cockpit and knocked the ship spinning; with the assist off nothing damped it, and mending the cockpit left the assist off, so it spun until the owner reset the game (2026-10-03) | Refused, a centred axis still damps (`FlightComputer.WRECKED_DAMPING`); mended, the pilot's own choice comes back (`assist_wanted`). Anything that takes a flight aid away must hand it back and never leave the hull unrecoverable: `test_a_ship_knocked_spinning_with_a_wrecked_cockpit_settles` |
| Holding a bridge computer across a stage change | The damage review kept a `ShipComputer` while the computer was damaged; the stage rebuilt the cabin, freed the table, and the script stopped on the freed object without quitting | Fetch tables (and anything else in the dressing) again from `interior_builder` after any damage seen from inside |
| Clamping the QE store to its damaged capacity | A crash wrecked the cells and the owner's stored energy was gone for good, leaving the ship in low power with no way to tell why | A damaged cell lowers `capacity` only; the store keeps up to `QuantumStore.most` (pass `intact_quantum_capacity`), and the status page says *CELLS DAMAGED* |
| A repeating world-space emitter in `Universe.HOLDS_SHIFT` | Every damaged block re-fired its sparks every second or two, so with a few damaged the floating origin would almost never have found a gap to shift in | Anything that repeats stays in its parent's frame (`local_coords`) and out of the group; only short one-shots outside hold the shift |
| Letting go of a warp at 120 m/s with the assist on | The assist cancels velocity nobody asked for, so the ship braked to rest at the warp limit instead of coasting in | `WarpDrive` sets the speed lock to 120 m/s at drop-out; anything else that hands the hull a velocity with the assist on must do the same |
| Letting the rest of the ship behave normally at warp | Found in the final review: you could cycle the airlock and step out mid-warp (stranded kilometres behind), the RCS kept its last command and puffed the whole way, and motion coupling read the frozen hull's placing as a 12 m/s² shove | Anything that acts on the hull's motion or lets someone outside asks `warp.is_spinning()` / `travelling()` first: `Airlock.warping()`, `FlightComputer`'s early return, `MotionCoupling._warp()` |
| Writing a warp cost as 0.08 QE per km | `ceili(0.08 * 3000)` is 241, not 240: 0.08 is not exact in floating point | Price per whole units the other way round: `WarpPlan.WARP_M_PER_QE` (metres per QE) |
| A camera outside with its own far plane | The far plane must hold `PROXY_AT` plus the biggest body's radius: a proxy just past `PROXY_AT` is drawn at nearly its true size, so at 400 km the star's disc was clipped | Use `BodyProxy.VIEW_FAR` (`PROXY_AT` + `SystemRecipe.STAR_RADIUS.y` + 50 km, 700 km) for any new outside camera |
| An upright collider round a tilted console | The holo table's console lip was a box round the whole console, so it enclosed all five buttons: the Interactor's ray hit the table, every prompt was empty, and the computer could not be used at all in play. Its tests pressed the buttons in code and only measured distance | Give a tilted part its collider in its own frame, no farther out than its face, so its buttons stand proud of it. Test an interactable by casting the Interactor's ray at it from where you stand, not by distance |
| A fixed mark capacity checked against one seed | The holo's 512-a-group cap held the shipped system's faint ticks with 6 to spare at the start, but 79% of seeds overflowed it at SYSTEM and the last worlds' limit rings vanished without a word | `HoloVolume` groups double as they fill (to `MAX_CAPACITY`), and a drop is counted and warned of. Test a budget against the busiest seed and more than one position, not the shipped seed where you start |
| A test script that types a local from the untyped `_root.system` and loops its `warp_targets()` | Godot 4.5.1 segfaulted at exit (ObjectDB leak, GUT's own scripts included) though every test passed | Hold the system in a typed member set in `before_each`, as `test_warp_drive.gd` does; watch the run's exit code, not only its pass count |
| An off-centre retro counted as steering | It would light up for yaw, but `ShipStats` never counts pure fore-and-aft thrust as authority | Steer with blocks that push across the hull; retros only brake |
| A fairing in the cabin row | The interior sees a solid cell and builds a whole wall against it, but a slope or a half leaves the outside open, and a porthole outside lands on a slope or above a 1 m block | Fairings go above and below the cabin and at its ends. The cabin row keeps full blocks. Check the probe's `windows` line |
| A window inside with none outside | `HullLayout.unmatched` is not empty (the probe prints `UNMATCHED`). The walk out from a porthole wall stops at one solid cell, so **two solid cells** between the room and space leave the window nowhere to go. A covered face or a slope turned away fails too | One solid cell (or none) between a porthole's room and space. Every interior window must have one outside: `test_hull_windows.gd` |
| An RCS exhaust closed by a fairing | The puffs are born inside the fairing and never show, exactly as with any block. Fairings are solid | Keep each `rcs` block's exhaust face open. The starter's `BLOCKED` count stays at 6 of 8; it must not rise |
| "Balance by weakening RCS", again, for the spine | The reshape put 6.0 t of spine and fins above the thrust line and 1.8 t of keel below, lifting the centre of mass 9 cm: pitch imbalance went from 0.36% to **4.91% of the 5% limit** | Trim by moving fairings, never the RCS. The spine's z = 2 row (three cells) or a wider keel are the trims held in reserve. Watch the `balance` line |
| Window glass flush with the cell face | It was buried behind plates that stand `PLATE_PROUD` (0.05 m) proud: portholes showed as bare rings on white plate | Glass and bands go in front of the plate (`HullProps.GLASS_Z`). Render a window close up before calling it done |
| `-1 << 30` or a multi-line lambda in GDScript 4.5 | Both are parse errors, and a parse error in `hull_layout.gd` made `plan` "nonexistent" with a message far from the cause | Write `-(1 << 30)`, and keep a `filter(func(f): ...)` lambda on one line |
| Two `InteriorKit.commit()`s under one parent | The second commit's meshes are renamed by Godot (`DressingHull2`) and a lookup by batch name fails | Give each kit its own node, as `HullDressing` does (`Skin/Hull`, `Windows`, `Lens_flood`...) |
| Judging the hull's shape from an unlit render | The sun lights some faces and the ambient is nearly black, so an unlit hull is a black silhouette and a hole looks like shadow | The probe's `_hull_shots` has a fill light for shape checks and none for judging the ship's lights; use both |
| Additive beams at alpha 0.06 | Each cone rendered as a flat, hard-edged tan solid that hid the ship, and overlapping cones stacked | `HullMaterials.BEAM_ALPHA` 0.012, a mid fade stop, back faces culled. Judge them against a dark sky, not a bare hull |
| Bloom left at the engine's default blend | The outside's glow drew no halo at all round lenses and strips, at any intensity | `glow_blend_mode` Screen (`OUTSIDE_GLOW_BLEND` in `flight_test.gd`) |
| A new sound not in `test_synth`'s list | `test_synth` pins `Synth.NAMES.size()` against its `LENGTHS` table and each sound's length, so the full suite fails on one line | Add the sound and its length to `LENGTHS` in the same change |
| One collider over a whole prop with something to use on it | The washstand was one 1.5 × 0.9 m box over the toilet and the sink, so the Interactor's ray stopped on it 0.4 m above the toilet's lid (found adding the dev QE refill) | Keep a prop's colliders under anything on it that is used or picked up (the bunk's mattress, the shelves' boards, the toilet's bowl). Prove it with a ray from eye height in the real scene, as `test_toilet_lid.gd` does: it fails with the old box |
| A reach test with the eye where the brief said | The lights panel is on the shoulder's front wall, about 3.1 m from the cell behind, past the Interactor's 2.5 m; the test failed | Stand the test's eye in the shoulder's own cell (1.3 m from the panel) and remember the desk is 0.4 m deep |
| Running a test or the probe from the main checkout | `run_tests.ps1` resolves from the current directory, so a shell that started in another tree ran that tree's code and reported a pass | Check the directory before every command when working in a worktree |
| A new `class_name` without `--import` and its `.uid` | Tests fail to find the class, and the generated `.uid` is not committed | Run `--import`, then commit the `.uid` files (the repo tracks them) |
| Every hull on `OWN_HULL_LAYER` | Found while designing many ships: the canopy and every window leave that layer out, so a second ship would have been invisible from your seat | `GridHome.set_own`: only `home` draws there (the ship you stand in, or the base you are in); `board()` and `board_base()` move it and let every other ship and base go |
| Each `PilotControls` listening to the one director | Sitting in any seat would have handed every ship the stick | `bind_director`; controls take the stick only when `director.seat_ship()` is their ship |
| An airlock that let in only its own suit (`avatar.hull == hull`) | No way to board another ship from a spacewalk | Any suit; `Ship.airlock_crossed` boards that ship |
| A canopy camera left where nobody looks through it | A second ship's canopy camera sat at the world's origin, then (first fix) at the hull's origin, where the velocity marker aims at rest: `unproject_position` hit depth 0 the frame you boarded | Unused, `CanopyPortal` rests the camera at the helm's eye on the hull |
| `board()` letting go only of the last ship aboard | A loaded game sets `aboard` before its first board, so the starter stayed own beside the ship you were in | `board()` makes every other ship not own |
| Judging a hull's shaded side against a black sky | From 2026-12-14 the outside's ambient is the sky's (the painted nebula, `SpaceSky`, guide §3.10): the shade is faintly lit and the sky has colour and stars | Render a hull in the real scene (`ship_probe.gd`) and read it against that sky; a dark hull now disappears into neither black nor flat ambient. Never add a hull-only fill light to make up for it |
| A `ViewportTexture` path for a scene instanced many times | Fragile inside an instanced scene | `Ship._make_canopy_material()` from `Canopy.get_texture()`, one per ship |
| Naming a ship anew on load | The droid's ledger record is named for its ship, so its health would be lost or given to another | Names never change and are never reused; `Fleet.next_number` is saved |
| Standing up in the frame you let go of a key | `clear_pilot_input` latches the burn on purpose, so a scripted run kept reversing at 4.8 m/s² after standing | In a probe or test, let a process frame or two pass between releasing a key and standing |
| A GUT file that will not parse | GUT skips it, says nothing failed and exits 0 | Check the run's `Tests` count is there, not only the exit code |
| Every ship writing its uniform into one shared material | Found in many ships' final review: each ship pushed its hull's `hull_inverse` into the one livery, so with two awake one ship's stripe was measured in the other's frame | Anything per ship in a shared material needs a copy per ship: `Ship.livery`, swapped on by `_apply_livery`. Render two ships at different attitudes |
| A SubViewport that only turns off when its owner processes | A ship loaded asleep (processing disabled from the start) rendered its canopy view every frame, unseen | Start it `UPDATE_DISABLED` in the scene; whatever puts a ship to sleep turns it off too (`Fleet._hold`) |
| Drawing only what a page can step to | The computer mode's map drew `targets()` (full size only), so a rock left the holo at once instead of shrinking across its band, and the bands' code was dead | Keep what is drawn (`MapPage.shown()`, at the scale drawn) apart from what ◀ ▶, the list and the mouse can pick (`targets()`, full size at the scale chosen). The course is always drawn, never shrunk |
| Leaving a station only on Esc, F or a rebuild | Found in review: blacked out, blown into the suit, or carried off to another ship, you stayed in the computer's view with control off; F8 boarded from it | `CameraDirector` drops out whenever the avatar can no longer be at the station (`_station_usable`), restoring only what the station took; F8 says *AT THE COMPUTER*. Anything new that holds the camera does the same |
| Trusting a button's release to reach you | A release eaten by the overlay or the window left the computer mode's drag running: the next mouse motion orbited with no button down | Motion with the left button up ends a drag (`ComputerModeInput`). Every overlay button is `FOCUS_NONE`: a focused `Button` takes Tab and Enter as `ui_focus_next` and `ui_accept` before `_unhandled_input` sees them |
| Timing the holo's `update()` with the computer still processing | The computer's own `_process` updates the holo too, untimed, and took the placings: the sweep read 1.7 ms worst when a placing at 4,000 km cost 10-12 ms (as first built) | `computer.set_process(false)` round a timed loop, as `computer_mode_render.gd` does |
| Overlay text straight on the room | The computer mode's tabs and *ESC LEAVE* were cream on the bridge's cream ceiling: unreadable | Anything on screen outside a panel gets a `SCREEN_BACK` outline (`ComputerOverlay.OUTLINE`). Render it over the brightest wall it can sit on |
| Working a tick out like a contact | Every one of the map's ~600 far ticks made a UniversePoint, worked the star's offset out again (three logs), undid the frame's basis and got a Dictionary back from `HoloVolume.place`: 12 ms a still SYSTEM placing, twice a second, a rhythmic stutter | Work out once a placing what every mark reads (`MapPage.Placing`); a ring's tick is its centre plus a unit circle times its radius, in the map's frame; test inside with `HoloVolume.inside` and hand ticks over with `add_ticks`. Guard a cost refactor with a recording of every mark (`test_map_page.gd`'s placing guard) before touching it |
| A rule that failed the starter | `NO_STAND` as first written wanted the cell behind the helm free, but the starter's quantum core stands there; the seat stands you up beside it | Check a new rule on the starter first; `ShipRules.stand_cell` is where you stand up to |
| Testing a rule with a broken copy that can't break it | Two solid cells behind a porthole remove the porthole rather than leave it unmatched | Check each broken copy breaks its rule on the real starter before writing the test |
| `-gtest=` to run one test file | With this `.gutconfig.json` it ran the whole suite; and GUT exits 0 on a file that fails to parse | `-gselect=<file>.gd`, and read the summary: `Tests` must be above 0. After adding a `class_name`, run `godot --headless --import` first or nothing can see it |
| A 2 × 2 hub (habitat modules) | `AirlockSite` wants exactly one horizontal face onto open space, and an airlock in the corner of a 2 × 2 has two: it would never cycle | The hub is 3 × 2 with the airlock mid-front (`ModuleCatalog`); any new module with an airlock puts it where only one face is open |
| Modules planted face to face | Two grids that touch become one interior: rooms run together with no corridor or door between them | `Planting._crowds` and `BaseValidator`'s `APART` keep a cell between modules until corridors (Phase D) join them |
| A shape query for "is this box in the rock" | The rock's `ConcavePolygonShape3D` is one-sided, so a box whose centre is under the surface overlaps nothing | `RockSurface._buried` casts rays in from outside to the box's centre and corners; never turn on backface collision for every rock to fix one query |
| Freeing an item from inside its own `use()` | `Item.consume` inside `Item.use` hit "Attempted to free a locked object": the package lived on, orphaned, in your hand; and a freed object compares equal to `null`, so `item != null and not is_instance_valid(item)` never fired | Consume deferred (`Item.consume.call_deferred`); `Grasp` lets go on the item's `consumed` signal and guards on its mode, not on `item != null` |
| `board()` returning early when `ship == aboard` | In a base your ship stays `aboard`, so walking back into it changed nothing: you stood in your ship with the base still `home` and your hull hidden | `board()` returns early only when the ship is both `aboard` and `home`; `board_base` is the one place a base becomes `home` |
| Loading into a base with the focus on your ship | The rocks loaded round the ship, 25 km off, so the base woke with no ground in detail under it | `_restore_places` points the universe's focus at the woken base before the stream starts |
| A `push_warning` in a check that runs every second | GUT counts it as an unexpected error, and a base waiting on a full slot pool would have logged one a second | Stay quiet and retry at the next check (`Bases._wake`) |
| A ghost refreshed only when re-fitted | It stayed up after you aimed away, then flickered | `PackageUse` stamps the tick on every `aim_text` and hides the ghost `STALE_AFTER` 3 ticks later, or when the item leaves the hand |
| The box skin on a base | The first hub rendered as a dark crate on spindly legs | A base hides `ExteriorBuilder.skin()` and wears `BaseExterior`'s drum shell over the same colliders; the shell leaves the hatch face open for the alcove |
| A probe glide with the suit assist on | The assist brakes you to your home's velocity, so the suit stopped short of the hub's hatch | Turn `avatar.suit_assist` off for a scripted glide, as `fleet_play.gd` and `base_probe.gd` do |
| An engine position kept across a 25 km jump | After `Universe.check()` the origin had moved, so "back where it was" in engine space was 25 km off | Keep places that cross a jump as `UniversePoint`s (`to_universe` before, `to_engine` after), and do what `hop()` does after one: `check()`, `place_all()`, `whereabouts.look()`, `stream.update(0, true)` |
| The hub's link panel facing the front wall | It stood mid-cell with its back to the room, 0.6 m from the machine's face, and its offset did not turn with the hub; its tests pressed it in code and never looked | `LinkPanel.FROM_CENTRE` against the front wall, facing in, the offset turned with the hub (`test_the_panel_faces_into_the_hub_however_it_is_turned`); render a panel at eye height and press it through the Interactor |
| A ship arriving straight at you | The first arrival flew in along its nose, toward the viewer: from the seat its wake hid behind it, and a 0.6 m wake was under a pixel from 400 m | A spawn comes in across your view (`SpawnSpot.arrival_line`, 60°) and turns to face you; judge effects outside at the distances they happen |
| Measuring a hull by every mesh under it | The light beams are hidden meshes reaching 140 m ahead: the arrival's flash swallowed the view | Count only what shows (`WarpArrival.bounds_of`), or use `ExteriorBuilder.bounds()` where you have the ship |
| A hull moved by something new, with its flight computer still steering | The arriving ship's RCS puffed all the way in, a dotted trail along its line | Anything that flies a hull for it rests the flight computer, as the warp and `WarpArrival` do (`FlightComputer._physics_process`) |
| One quantum core for a big ship | A 600-block draft drew 92.8 MW against 36 made: the starter already draws 31.3 of its core's 36 | Count power while drawing; a second `quantum_core` beside the corridor (the plant runs any number); grav plating sparingly (1.5 MW each) |
| RCS only at the bow of a long ship | A 43-row stretched starter turned 0.06 / 0.03 / 0.42 rad/s²: inertia grows with length squared | Rcs pairs at both ends; the lever arm is free authority |
| 600 blocks | Probed, the worst view fell to 116 fps (109 with a second ship), under the floor of the time, 120 | `ShipRules.MOST_BLOCKS` is 400, which holds 121; a big ship costs frames |
| Quitting a probe with its scene made but not in the tree | `--ship nope` printed its error, then the engine crashed on the way out (exit -1073741819, not 1) | Check arguments before `instantiate()`, as `ship_probe.gd` does |
| Stand spots in a raised seat's frame | Standing from the captain's chair put you at dais height on the ramp's edge, to drop 0.25 m to the floor | A raised seat has its own `stand_spots()` (`CaptainChair.DAIS_STAND_SPOTS`): on the floor, past the ramp by the avatar's radius |
| Freeing a seat on every rebuild | A block hit rebuilds the interior; freeing the crew seats freed the camera on the seat's eye under you | `Ship._place_seat` keeps a seat by cell and moves it; a seat whose chair is gone stands you up first (`stand_now`) |
| A late binder reading `is_seated` | `PilotControls.bind_director` caught up with `is_seated`, so a game loaded at a station handed you the stick | Ask `director.piloting()`: sitting is not flying |
| Clearing the prompt only on `piloting_changed` | "[F] Sit at the station" stayed up the whole time you sat there | Clear it on any sit (`view_changed` while seated) |
| A count-only window test | The band's window count matched a nose's on the bridge fixture (9 either way), so it passed before the band existed | Test where each window goes, one per face, and its size |
| A band window outside run to the pane's top | Up the canopy's 45° slope to 2.3 m, the glass lay over the blocks above and the frames crossed at the corners | Stop it at the slope's top edge (`HullLayout.BAND_WINDOW_TOP`, as a shoulder's) and keep the frame in its cell (`BAND_WINDOW_WIDTH`) |
| The probe's walk-away line on a crewed ship | The droid stood in the corridor behind the captain's chair: 0.63 m, flagged `STUCK` | The probe prints where you stood and the nearest npc, and says "(an npc was in the way)" |
| Hanging a held thing off an airlock alcove | A block change rebuilds the hull and frees every alcove, so the reel and its nozzle go with it: a hand held a nozzle with no reel or line, and a rebuild that kept the hull stocked a second nozzle while the first was out | Anything you hang on an alcove is rebuilt with it, so anything a player holds from it must survive its freeing: the nozzle uses itself up (`HoseNozzle`), and a reel stocks once per instance (`HoseReel.stock_nozzle`). `test_hose_scene.gd` covers both rebuilds |
| A windowed probe counting rendered frames as game time | `hose_render.gd` held the trigger for 120 frames to draw a chunk in: with vsync off the window renders about 280 fps against 60 physics ticks, so that was 0.4 s and the chunk never arrived (and a lambda's assignment to a captured local is lost, it captures by value) | Drive physics-time things from `physics_frame`, wait on a condition with a limit in seconds, and pass results out through a member |
| Adding a turret's own mass to the old total | A turret replaces a cell, so the Warden's four dorsal and ventral lights came out 0.5 t over their fairing halves, its heavy 1.7 t over its half, and its two flank lights 0.2 t *under* the hull plates they replaced. The starter's pitch imbalance *fell* from 4.91% to 4.77%, because the ventral turret's mass sits below the thrust line and more than answers the dorsal one's above it | Read the figures from `ship_check` after the swap. Put a turret on the side the balance needs |
| Arming a ship that has no power to spare | The Warden is at 97.9 of 108.0 MW (10.3% spare, about 0.3 MW above the `POWER_MARGIN` rule): the six lights draw 0.1 MW each, the heavy 0.3, and the station what the crew station did | A turret's draw is small on purpose (every shot is paid in QE, 1 a light bolt, 15 a heavy). Count it before you add one; a second `quantum_core` if the margin goes |
| Guessing a turret's orientation | Each face is reached by four orientations, and the rolls of one face are not the next face's: a guess puts a turret on the wrong side, or buries it | Call `SkyMap.normal_of(o)` and read the `TURRETS` note; `reference.md` has the table the ships use. The Warden's flank pair sees 91%: the armour plate and slopes either side stand proud of it |
| `set_anchors_preset(PRESET_FULL_RECT)` for a full-screen `Control` | It sets the anchors only and leaves a zero-size control. `GunSight` drew its cross and status line at the screen's corner; its barrel and lead marks were right, because they come from `unproject_position` in screen pixels | `set_anchors_and_offsets_preset`, and a test that the control's size equals the viewport's (`test_weapons_job.gd`). Render the sight; its test passed with the cross in the corner |
| Measuring bolts with a rock dead ahead | The world's rocks are fixed and one in the line takes every bolt: the first combat runs read 0% from 1000 m out, and the heavy missed all five at 2 km | `combat_probe.gd` turns the Warden to the first heading with no rock within 3.5 km (five rays each, 12 headings; it picks 30°) before it counts |
| One target dead ahead in a combat run | The dorsal and ventral turrets have nothing in their half-sky and read `NO ARC`: 0 shots, so the fps of "every gun firing" was a baseline | The probe lists two starters, one up and starboard and one down and port, so every turret has one. `NO ARC` means the turret engages nothing; a turret on a hostile is `FIRING` or `TRACKING` |
| Reading the hit rate at the range cut-off | A turret fires only when the lead solution's flight distance is inside its range (1.2 km), and the flight distance to a jinking target 1.2 km off is always a little over. No bolt is fired at 1.2 km, so "at most 30% at 1.2 km" is met by the cut-off, not by the dodge | The probe adds a 1150 m row for the guns at the very edge (14%). Judge the dodge window from 400 to 1150 m |
| Judging the frame rate of a fire fight by its guns | Firing cost 3-8 fps (0.3-0.5 ms) on the GTX 960; the Warden alone, no weapon firing, reads 114-127. The renderer says 5.2 ms of GPU in a 9 ms frame, so it is not the bolts (two instances of one shared mesh and material each, no light on a light bolt) | Print a baseline and a guns-idle line beside the firing line (the probe does). A `MultiMesh` for the trails would not move the number, so it was not built |
| `get_meta(key, null)` for a meta that may be missing | In Godot 4.5.1 a missing key with a `null` default raises an error rather than returning null | `has_meta` first, or `Weapons._ship_of` for a target's ship |
| `camera != null` on a gun camera that may be freed | A freed Object compares equal to `null` here, so `camera != null` skipped the gunner's cleanup and a freed gun camera would have blacked the screen | `CameraDirector._job_camera()` is null unless the camera is valid and in the tree; key a branch off a flag (`sight.visible`), not `!= null`, as the *Freeing an item from inside its own `use()`* row says |
| A gunner hold that unlocks the speed on standing | The gunner hold locks the ship's forward speed so it keeps its course. A hold that unlocked on standing would take away a lock the pilot had set | `FlightComputer._hold_locked`: standing clears the lock only if the hold set it, and toggling the lock by hand clears the flag. A save made during the hold has a known edge (`reference.md` *Weapons*) |
| The barrels pitching only 0 to 90° | The first design had to yaw right round to reach anything behind its face; the owner asked for barrels that pitch over the top (2026-10-16) | Elevation is 0..PI (`WeaponValues.ELEVATION_MAX`). `Turret.choose_pose` takes the upright or the flipped pose, whichever is sooner, and holds its branch within `FLIP_MARGIN` 10°. The gunner's reticle stays upright, 0..90°, and the SkyMap is unchanged: both poses cover the same half-sky |
| Casting rays for rocks a pilot cannot see | `RockAvoid.rock_ahead` looks 8 s ahead, or further if it needs that long to stop, but its rays hit only bodies. `AsteroidBubble` made rubble and mid-size rocks bodies only 1.5 s down an anchor's path. At 80 m/s a piece of rubble became solid about 160 m off, about 2 s before contact: too late to sidestep. The Warden flew into one at 76 m/s (hostile ships T16). Giants were fine: `AsteroidDetails` makes them solid 4 km out | Anything that looks ahead with physics queries must have the world solid that far. A pilot sets `AsteroidStream.ANCHOR_AHEAD` on its hull to `RockAvoid.reach(speed, brake)` and takes it off when it lets go. `test_asteroid_bubble.gd` and `test_ship_pilot.gd` hold this |
| Forgetting that small rocks exist only round you | Rubble loads only within 900 m of the focus, so a ship flying that edge has rocks appear on its nose. The Warden, about 940 m off, met 52 within 80 m of its path, one 11 m ahead and 0.25 s before it hit, so no amount of looking helps | `AsteroidBubble.cell_loaded` leaves a rock that loads inside a pilot's look a picture until it has left every look. It is past its fade from you, so nobody sees it |
| Flying a pilot only through the assist | `hold_velocity` needs assist, and a wrecked cockpit refuses it. Most duels lost the cockpit by about 2 minutes, so the loser coasted for good: 40 s on it had moved 16 m, and two fights ended with both ships adrift | With the assist off, `ShipPilot._fly` pushes the stick toward `_held` (`raw_stick`). You fly a wrecked ship the same way. Centre the stick if the pilot goes too: `clear_pilot_input` leaves a burn latched |
| Fighting at the speed limit | Equal top speeds make every stern chase permanent: a stand-off backing off and a brawler following both reached 120 m/s, and a foe whose cockpit went coasted at it forever (hostile ships T16) | A pilot fights under `PilotValues.FIGHT_SPEED` 80 m/s, and uses the whole limit only on a foe with no live turret (`_harmless`) |
| A pilot holding all of its foe's velocity | Two pilots each matching the other never lose the drift they share, and race off together at the limit | `PilotValues.MATCH_SHARE` 0.6: only a share of it, so the shared drift dies away |
| Taking the face with most turrets as the face to show | The starter's nose lies on the rim of both turrets' half-skies. `best_face` picks it; the muzzles' height then puts the target just below the dorsal's face and just above the ventral's, so neither could engage | `ShipPilot.sure_face` counts a turret only where it still bears `FACE_MARGIN` 10° off the face every way. The starter shows forward-down 45° and fights with its ventral turret. The probe's `face` line prints both |
| A fresh judgement noise every assessment | At skill 0.5 a ±25% draw every second beat the 15% hysteresis, and equal starters flipped style every second | Seed the noise per ship and target (`_judge`): a steady misjudgement, which the hysteresis holds |
| Tuning a fight without counting its QE | A ship spawns with half its store, nothing refills it in a fight and turrets stop at the low-power line, so a starter has 480 light bolts. At 15 hp those cannot take a 12,330 hp hull. About a third of landed hits go to components, not HULL %, and QE, not hull, was the fight's clock | Count bolts against hull first. A light bolt is 55 hp now; check `WeaponValues` and the store before moving a pilot's knobs |
| A blast landing on the nearest cell | The nearest cell of a ship is often a turret or an engine, a component, and a component never moves HULL %, so a blast did nothing you could read | `CoreBlast` lands on the nearest hull-section cell of a ship (`_nearer`); a base takes it on its nearest cell |
| `fleet.destroy` on the ship you are in | Freeing its interior frees your avatar under the SHIP LOST screen | `_on_ship_destroyed` loses first and never destroys the ship you are in (`you_aboard`): the reload takes it. A ship you are not in that was `aboard` goes through `_out_of_your_ship`, so `aboard` and `home` never hold a freed ship |
| One-shotting a fresh ship in a probe | Every piece of a whole hull lost in one rebuild: about 465 ms in `_apply_view`, a hitch no fight ever has | Wear the hull first, as `duel_probe.gd` and the blast probes do. A fight's last hit is cheap (12–22 ms for the blast frame) |
| A `static var` in `flight_test.gd` | Godot 4.5.1 crashed at exit (0xC0000005 after the leak report) on every `fleet_play.gd`, though the run was ALL OK | A tree meta (`back_to_save`). Watch the exit code |
| Reading fps on a busy machine | The 2026-11-02 probe read a second ship 300 m off at 104 (Lamplighter) and 109 (Warden), taken for a regression. It was the machine: browsers, then a Vite dev server on 2 cores. A fixed `sin()` loop timed beside the game slowed with the frame rate (2.05 ms at 118 fps, 2.47 at 90), bodies and pairs held, and `main` dipped the same way | Before a fps reading, check total CPU (`typeperf "\Processor(_Total)\% Processor Time"`) is a few percent. A one-ship reading under the ship's usual figure means the run is void. Only then compare branches, interleaved |
| A knock on the avatar's head | Seated, `CameraDirector` hangs the camera from the seat's eye, so a head shake never reaches the view | The knock is on the camera (`Avatar.knock`, rotation.z and h/v offset); the gun camera has its own (`WeaponsJob.knock`) |
| A turret drawn on layer 1 while its own hull was hidden from inside | From the Warden's bridge the owner saw the heavy turret float on nothing (2026-11-03): every window left `OWN_HULL_LAYER` out, but turrets are on layer 1 | The skin beyond the cabin is on `ExteriorBuilder.SEEN_INSIDE_LAYER` too, which every window shows; only what wraps the cabin (`HullLayout.wraps_cabin`), the windows, lenses and alcoves stay own-only. Anything new outside the hull belongs on one side or the other: in front of the glass, own-only |
| Taking the cabin's cells as the room in hull space | Drawing the hull through the Warden's glass showed the backs of its brow and roof fairings across the top: a 2.6 m storey reaches 0.6 m into the 2 m cell above, so the top of every window looks out through the block over it | `HullLayout.cabin` holds the block over each cabin cell too. Render a seated view through the glass, not only the `seen` line |
| Projecting a world point to the screen from the helm | The eye camera is in the interior, 5 km down, so the point lands nowhere near the ship you see | Go through `aboard.canopy_camera`, and draw cockpit marks on `aboard.canopy_overlay`, not on a CanvasLayer |
| A hatch 2.05 m over the ground, tested by putting you in it | Landed on a world, the starter's sill is 2.05 m up (the keel row under the cabin) and a jump peaks at 0.89 m: nobody could get back in. The airlock world tests stood the avatar in the room, and `landing_play` put it in the doorway by hand when the walk-in failed, so the tests passed with no way in | Every horizontal outer hatch over `HATCH_STEP` gets a `LandingRamp` (desert world Task 14). Prove boarding from the ground on your feet, W held (`test_from_the_ramp_s_foot_you_walk_up_and_in`, `landing_play` step 7), never by placing the avatar; a fallback that carries a probe on must count as a failure |
| A block under the outside cell | The Warden's sill was 4.05 m up and its ramp would have come down through its own RCS block at (-4, -1, 2), so it had none and could not be boarded on a world. As first built the hatch still let you out, a 4 m drop with no way back (final review I4). The ship designer moved the pods' forward retros two cells forward (4f27cde), and it has its ramp now | `ramp_plan` names the blocks in the way and the alcove builds no ramp; `way_up_for` reads it as `NONE` and `Airlock.world_refusal` says `No ramp · 4 m drop` (`test_a_landed_warden_with_its_ramp_s_path_blocked_refuses_the_step_out_onto_a_drop` puts a hull block back in its path). Keep the ramp's path clear when you draw a ship; a library ship changes through the ship designer, never in passing |
| Two things writing one `Avatar.wade_depth` | The oasis pool wrote it each tick and zeroed it on leaving; the sea would have done the same, so whichever ran last won and a pool at the shore flickered | `wade_depth` reads the deeper of the pool's own field and `sea_depth` (SeaWater's); each writer keeps its own. `test_the_deeper_of_the_pool_and_the_sea_wins` |
| Letting the airlock cycle out over water you cannot stand in | Stepping out over deep water left the avatar treading beside a hatch it could not reach (the ramp ends in the sea) | `Airlock._over_deep_water`: "Over deep water" when `Ship.water_depth_at` 1.5 m outside the outer hatch is over `Avatar.TREAD_DEPTH`; cached per physics frame. `test_the_hatch_over_deep_water_refuses_the_step_out` |
| A generated place that is the plan's own object | `WorldRecipe.generated_places` set `body_id` and rewrote the id on the plan's own `PlaceDesign`s, so the built plan, which is read-only and shared by every thread, was written to | Generated places are fresh copies (`WorldRecipe.generated_places(body_id)`, `edcb876`) |
| Place ids that repeat across worlds | The plan's wild oases are `wild_<k>`, so two desert worlds in one system would both have a `wild_0`; saves keep `taken` by place id, and warp targets must read only designed places | The id carries its body, `wild_<body>_<k>` (`ff501cf`); warp targets read only designed places (`7795302`) |
| An oasis colour on the ground as it stands | The canyon floors drew `OasisPalette.GREEN_PATCH` raw: ground palette values are used as linear, so it came out paler and yellower than the oasis's green | `WorldTerrain.CANYON_GREEN` draws `GREEN_PATCH.srgb_to_linear()`; the oasis kit linearises through `InteriorKit.solid`, the ground does not (style guide §2.2) |
| A round pool 8-25 m across | The wild pools' bare `damp` bank between water and green drew pale: the owner asked why they were perfectly round with "a concrete ring" (Checkpoint 4, 2026-11-30) | Stretch and wobble the basin (`dig(m, dir)`), make the water follow the shore by bearing (`OasisLooks.water_outline`) and let the green reach it; Wadoo's stays round on purpose |
| Stepping out of a hatch onto a slope | Crossing the threshold left the avatar with no floor contact, so it never snapped: out of the hatch at 4 m/s under 5.3 m/s² its arc stayed over the 30° ramp all the way and it landed at the foot, 0.5 m over the slab at worst (`landing_play` step 5). Snapping in `enter_field` itself, outside the physics step, broke `test_avatar_field`'s jump | `Avatar._stepping_out`: the first FIELD tick snaps to the floor within reach (`apply_floor_snap`) inside the step. `test_out_of_the_hatch_you_walk_down_the_ramp_on_your_feet` counts the ticks off your feet over the ramp |
| Deciding a landed look once, on LANDED | A save restores LANDED before `_wire_ship` gives the ship its gravity, so `on_world()` was false that moment and the ramp would have stayed up on a loaded landed ship | `Ship._sync_ramps` runs every physics tick while landed, and `LandingMonitor.restored` makes it instant: `test_loaded_before_its_gravity_the_ramp_is_down_the_first_tick_it_has_it` |
| Counting the vertical thrust one way | Counting the starter's lift one way gives 4.7 m/s². `thrust_budget[&"vertical"]` sums every vertical thruster in both directions (`reference.md`, *One quirk*), and the flight computer spends that sum as one central force | The starter's lift is **9.5 m/s²**, and that is what the gravity hold spends. Do not halve it. Read the `lift` line; `CANNOT_LIFT` needs `LIFT_MARGIN` (1.3) over a 7 m/s² world |
| Boost scaling every axis | One boost scale for all three axes let a forward boost lift the vertical thrusters past their budget while the hold was fighting a sink: 27% over | Boost raises an axis's ceiling only where the pilot pushes or a velocity hold is set; every other axis stays at 1x (`FlightComputer._apply_translation`, `within_budget`) |
| Crash damage on touchdown | A 6 m/s touchdown on terrain dealt 665 hp, so landing hurt the hull and broke the "hard landing is a toast and a thud" rule | Terrain crashes from `Ship.TERRAIN_CRASH_FROM` (10 m/s); everything else from `CRASH_FROM` (2). The playtest probe checks block damage is 0.0 before and after touchdown |
| A hatch-clear capsule that touches the keel's plane | The capsule's bottom sat 7.5 cm over the hull's ground, so a bump or the slope read "Hatch blocked" on a clear landing | The capsule's bottom is `Airlock.HATCH_STEP` (0.45 m) over the outer hatch floor, centre at floor + 1.35 m: ground a walker can step over does not block |
| A save that thaws a landed ship | A landed ship asleep or saved loaded hovering | `hull.landed` is saved and carried through `Fleet`'s sleep and wake (`restore_landed`) |
| Hands on their own layer, lit only by the lamp's fill | Outside, your hands and what they hold are on `Avatar.HANDS_LAYER` (8), which the head lamp leaves out so it does not blow them out. The sun's cull mask was 1\|4 and the floods' and alcove lights' `LIGHT_MASK` 1\|4, so in daylight the hands and a held crate were black against a sunlit world (final review I1); a thing taken outside stayed on layer 1 until the next mode change (M6) | Every light outside except the head lamp includes `HANDS_LAYER`: the sun (`flight_test.gd` sets `light_cull_mask \|= Avatar.HANDS_LAYER` in code, not the `.tscn`), `ShipLights.LIGHT_MASK`, `AirlockAlcove.LIGHT_MASK`; `_on_item_taken` puts a thing on the hands layer when you are outside, and `_on_item_released` moves every visual part of it still on that layer back to `Item.SPACE_LAYER` (a dropped flare's light and glow, which `set_space` does not rebuild, stayed on 8: Task 15 N3, `test_a_flare_taken_and_dropped_outside_leaves_nothing_on_the_hands_layer`). `test_the_sun_and_the_ships_lights_light_your_hands_and_the_lamp_does_not`; render the hands in daylight and under the lamp |
| A breach on a world, flying | `_on_blocks_lost` asked only `on_world()`, so a hole where you stood while flying over a world put you on foot (FIELD) in mid-air (final review I2) | On foot only when on a world **and** landed; otherwise the suit (`test_a_hole_where_you_stand_flying_over_a_world_is_a_spacewalk`) |
| Freezing strays on any rest | A stray that came to rest on a landed hull or the ramp froze there, and hung in the air after liftoff; one saved on the ground loaded frozen wherever the ledger put it, and a stray below the ground stayed there (final review I3) | `StrayField` freezes only on terrain: a ray down under the stray must hit `BodyProxy.LAYER` first, within its half-height + `REST_REACH` 0.3 m. Below the ground by more than `WorldSurface.FLOOR_SLACK` it is put on it first (the analytic ground and the collider part by up to that on a crest, so a thin plate resting on the collider was lifted off it: Task 15 N2, `test_a_thin_stray_on_a_crest_rests_on_the_collider_not_over_it`); loaded, it freezes only within `ON_GROUND` 0.25 m of the ground, else it loads live and falls |
| A climb that never lifts off | A pilot's velocity hold upward left a landed ship landed: only the stick's translation counted as translating (final review M1). With that fixed the monitor let go, but `FlightComputer._resting_on_ground` still asked only the stick, so the gravity hold stayed off and the ship sat TOUCHING, 0.02 m down, for good (Task 15 N1) | `LandingMonitor.translating` also counts a hold climbing over `HOLD_LIFTS` 0.5 m/s along up, and it is the one home of "asked to move": `_resting_on_ground` calls it too (`test_a_landed_ship_given_an_upward_hold_lifts_off`, `test_a_landed_starter_given_a_1_m_s_climb_rises_off_within_3_s`) |
| Landing on the keel strip | The starter landed on its keel strip and read as floating: its lowest cells are one 2 m row under the cabin, so from the ground the 10 m wide hull hung over the sand on nothing, with daylight under both flanks and the stern | Four `LandingLegs`, one per quadrant, stand the ship 0.4 m (`CLEARANCE`) under its keel's plane; the flight computer, the ramps and the touchdown all measure from that stance plane (`Ship.stance_depth`). Read the `legs` line of `ship_check` and render the landed ship from 25 m at eye height |
| A belly turret under the stance plane | The starter's ventral turret is a cell on the keel row; parked, its barrels reach 0.88 m out of its face (the dome 0.755), so on 0.4 m legs its look sank 0.48 m into flat sand. The flood housings on the belly band hang 0.4 m under the keel's plane too, so they only touched it. The colliders cleared the ground by 0.39 m, so nothing hit; it only looked buried (Task 15 review) | The owner's rule (2026-11-05): the stance is `max(keel + CLEARANCE, -lowest look + HANG_CLEAR)`, the lowest look worked out from the blueprint (`ExteriorBuilder.lowest_look`: the hull dressing drawn off the tree, and each turret parked) and measured from the skin it drew on a rebuild. The starter and the Warden stand 0.98 m under their keels and their ramps grow by 1.2 m. `test_landed_every_look_but_its_legs_and_ramp_stands_clear_of_the_ground`; `landing_play` step 3. A turret aimed by hand straight down reaches 1.6 m and can still touch the sand |
| A "not given" value a real stance can take | `AirlockAlcove.ramp_plan(…, stance := -1.0)` took a negative stance as "not given" and asked `Ship.stance_depth_of`, which plans the legs, which ask `ramp_plan` for the ramps' paths: a grid wholly above y = 0 stands on a plane above its origin, a negative stance, and recursed until the stack ran out (Task 15 review I1) | `NAN` is "not given" (`is_nan`), and `LandingLegs.plan` always passes its own stance. `test_a_grid_wholly_above_y_0_with_an_airlock_plans_legs_and_a_ramp_without_recursion` |
| Legs placed before the ship knew where it was | `_rebuild_everything` synced the legs before the stats set the flight computer's stance, and a save or spawn places the hull and wires its gravity after `set_grid`: a ship loaded hovering 20 m up built them stowed, then folded them out in front of you (Task 15 review M3) | `_sync_legs` runs after `_apply_stats`, and leaves a new grid's legs as built until the first tick with gravity or a restored landing, which places them at once (`_legs_placed`). `test_a_ship_loaded_hovering_under_40_m_has_its_legs_down_on_the_first_frame` |
| Keying gear to the side a hull was built on | Legs never came down on a hostile hull, so a hostile you boarded and flew to a world landed on its keel (Task 15 review M4; every ship is usable) | Keyed to who flies it now: up only while a hostile pilot is on (`Ship._flown_by_a_hostile`). `test_a_hostile_hull_its_pilot_does_not_fly_puts_them_down` |
| The steady hold puffed as thrust | In a gravity well the assist's hover hold is a large constant RCS force. Shown as puffs, it drew a white blob under every hovering ship, and its world-space puffs never died | Show only the change: `FlightComputer.hold_force_local` is taken off the shown push, keeping `RcsShow.HOLD_SHOW` (0) of it (`RcsShow.shown_force`). The pilot's and the assist's changes still puff. Render a hovering ship from below. With no hold puffs nothing holds the floating origin back (`HOLDS_SHIFT`), so it re-centres at 2 km during a hover too: a test that keeps an engine-space `Vector3` (a world's centre) across one goes stale. `test_landing_legs` did, by 3.2 km, after the merge (2026-11-06). Work it out from the `UniversePoint` at each use (`_universe.to_engine(planet.point)`) |
| A climb or stop predictor that ignores the air | Near thick ground drag bleeds speed, so a predictor without it undershoots, worst on low power (brake halved): `landing_play` step 9 settled 280.7 m for 300 | Count the drag: `landing_play`'s climb uses `ln(1 + k·v²/b) / (2k)` with `k` = `DRAG_K` × air. Any test that flies a long path in air needs it, or a start lower down (`test_system_scene`'s 30° glide starts at 120 m, not 300) |
| `Avatar.enter_suit` while the director still has you seated | A probe that did it left the HUD on the suit's readout for every later stage | Stand up through the director first (`stand_now()`), then step out |
| A room's main piece on a wall beside its doorway | The Warden's 2 × 2 bunk room opens from a cell whose only wall meets the doorway at a right angle. Its bunk (0.9 m deep) stood there, its end 0.45 m into the 1 m opening: 0.55 m left for a 0.7 m body, and the owner got stuck and had to reset (2026-11-07). The galley's counter left 0.81 m. No test walked through a doorway; the ship probe only walked away from the seat | `InteriorLayout._furnish_cell` keeps a feature deeper than the jamb (`InteriorProps.feature_reaches_doorway`) off the walls beside its doorway; a cell left with no other wall gets the smaller piece, pushed away from the door. `blocked_doorways` measures the way through on every library ship (`test_ship_catalog`), and `test_no_room_s_furniture_stands_in_its_doorway` builds every room two by one and two by two |
| Frame rate over the ground measured with the hull frozen and carried | Its velocity read 0, so the solid ground asked for 64 m round it: 108 fps; truly flown at 121 m/s it asked for a 160 m disc and read 74 (desert phase 2, Task 7b) | Measure low flight with the hull unfrozen and its velocity set (`desert_render`'s moving line); the solid ground is a capsule along the way now |
| A solid-ground way with no cap | A dive with the assist off reaches ~2 km/s: a 2 km way asked for 615 keys, 16 ms a tick, and the chunk under the hull was built on the main thread every tick (2.5 ms) (desert phase 2, Task 7b fix round 3) | The way is cut at `TerrainCollider.TRAVEL_MAX` (300 m), its keys worked out further ahead by a tenth of the uncapped way (at most `LEAD_MAX` 100 m), and the chunk under is built at once only near the ground (`WorldSurface._touching_soon`); `test_a_2_km_s_pass_stays_in_budget` bounds its keys (169) and how often they are worked out |
| An always-on emitter in `HOLDS_SHIFT` | A member of `Universe.HOLDS_SHIFT` holds the floating origin back while it has anything live. Phase 0's hover hold puffed all the time in a well, so a re-centre waited for the forced one at 4 km; the blowing sand would have done it again, since one emitter blows the whole time you are low on a desert (desert phase 2, Task 6) | Only short bursts (puffs, steam) join `HOLDS_SHIFT`. An emitter that never stops is a member of `EXTERIOR_SPACE` with `local_coords`, so the shift carries the node and its live particles together (`BlowingSand`; `test_sand_never_holds_the_origin`) |
| Measuring "near the ground" from the hull's origin | `WorldSurface._touching_soon` built the chunk under a hull at once only within 10 m of the ground, measured from the origin: a hull whose stance is over 10 m touched down with its chunk left to the workers (queued behind the focus's), and the Warden's feet, 6 m under its origin, had 4 m to spare against a boulder (desert phase 2, Task 7b fix round 4) | Measure from the hull's lowest point, not its origin: `ARRIVE + ANCHOR_RADIUS`. Build the chunk under where it will be in two ticks too, the one a fast slanting arrival hits |
| A near-ground gate that builds only two chunks | The gate built the chunk under the hull's middle and the one under where it would be, so a hull wider than a finest cell (the Warden, any 400-block ship) touched down with a corner over a cell the workers had not reached, and fell through to the floor (final review I2) | When the gate fires, every wanted key whose ground lies within `ANCHOR_RADIUS + ARRIVE` of the way to "soon", in 3D (`TerrainCollider.ground_gap`), is made solid at once (`WorldSurface._solid_now`: a finished job's result first, then waiting on one in flight, then a build here, counted in `gate_builds`); from `URGENT_ARRIVES` (3) x ARRIVE those keys are ranked first in `_request` and `_apply`. A restore or a wake with nothing built costs a one-time hitch of up to ~16 builds. Judge the reach in 3D, not along the ground: on the sphere (`cell_gap`) the starter flown 33 m up had 12 cells a time built here and low flight fell from 98 fps to 93 |
| Judging the ground by `height_at` where a collider is | The floor and the strays judged "under the ground" by `WorldTerrain.height_at`, but the finest chunks' triangles sit up to ~9 m under it at a mesa or tower lip: an anchor or a stray resting on the triangles there was lifted every tick, and a stray at a lip was dropped onto the analytic ground in mid-air (final review I1) | Judge "under" by the triangle you rest on: `TerrainChunkData.solid_altitude_of` / `WorldGravity.solid_altitude_at`. The floor lifts only when both the analytic and the solid altitude are under by `FLOOR_SLACK`, to the higher of the two |
| Judging a restored hull buried under its origin | `_set_down_again` called a hull buried when the ground under its origin stood over its stance by `RESTORE_SLACK`: one landed astride a dune's crest (resting on the crest's flanks under its corners, the top under its middle) was lifted and dropped back, a hard landing on every load (final review I4) | Judge the stance against the ground under the whole footprint (`LandingMonitor.footprint`: the point under the origin and the four corners of the hull's shapes' box), by the solid altitude: buried only when the *lowest* ground under it is over the stance, then lifted over the *highest* |
| Counting the ramp as the hull in the restore check | `_gap_below` cast every collider of the hull, the ramp's slab too: a ship restored hovering with only its ramp's tip on the ground read "resting" and was left frozen in the air (final review I5) | The restore check casts only the hull's own shapes (`LandingMonitor._hull_shapes`, which skips the collider with `LandingRamp.COLLIDER_META`) |
| A fixed wait before the restore check | The check waited `RESTORE_SETTLE` 10 ticks for the ground, then cast every tick to `RESTORE_WAIT`: a big hull's footprint was often not solid at tick 10, and the casts cost a cast per collider every tick (final review I3) | Wait until `WorldSurface.solid_round(hull, ANCHOR_RADIUS)` holds (`_footprint_solid`), then check once; `RESTORE_WAIT` 60 is the timeout, after which it goes by the analytic ground |
| Judging a touchdown by the contact tick's speed alone | The solver can take a touchdown's speed off over two steps, the first before the hull's contact is reported: a 6 m/s drop on a level spot of p7 read 6.2, 3.6, then 1.2 m/s, touching only at the last, so it was judged at 3.6 m/s and no hard landing fired (smaller WADIS Task 6, once p7 became the system's biggest planet) | `LandingMonitor.closing_speed(last, before, up)` takes the larger of the last tick's and the one before's closing speed. `test_the_closing_speed_is_the_larger_of_the_last_two_ticks`; `test_system_scene`'s hard-landing drop |
| Trusting `cast_motion` from inside a shape | `PhysicsDirectSpaceState3D.cast_motion` ignores a body the shape already overlaps at its start, so a collider sunk in the ground "sees" nothing below it and a slab starting in the ground reads a gap (final review I5's first test passed before its fix for this reason) | Never take a cast's "nothing" for "clear" when the shape may start inside: judge burial by altitudes (`_stance_over_ground`), and test a gap from a start that is clear of the ground |
| A library ship spawned inside a dune | `SpawnSpot.find` placed an F6 or hostile spawn 200 m ahead whatever the ground: low over a world it arrived inside a dune or a mesa (final review M4) | `find` takes a `lift` (`flight_test._clear_of_ground`), and `SpawnSpot.clear_of_ground` raises the spot to the highest ground within the ship's reach (`Ship.anchor_radius_of`) plus that reach plus `GROUND_CLEAR` 10 m |
| Taking "has a bite" for "is hostile" | `Bed`'s first rule called any NPC with `bite_damage > 0` hostile; every species has that field (the maintenance droid's default is 15), so the starter's own bunk read "hostile near" and refused (day-night Task 7) | A species is hostile to the player only by `NpcSpecies.hostile_to_player` (true on the glinter); set it on any new attacker |

## Not built yet (plan for it; don't assume it works)

- **Per-cell rebuilds.** Any removal rebuilds the whole ship (~220 ms headless on the 2.8 GHz
  dev Xeon for the starter since the generated skin), and a stage seen from inside rebuilds the
  interior (~125 ms; the hull recolours in place). Fine for now; a hitch in a big fight.
- **Debris and breaches.** On a ship still flying, a piece cut off vanishes in a burst; a hole has
  no air to lose. Only a destroyed ship leaves chunks (`ShipBreakup`), and they fade in 20–60 s.
- **Damage beyond the components** (the engines, core, computer, cockpit and each turret). RCS, cells, rooms and the airlock never break; a
  section's health changes only looks and pieces. No per-section effect on flight, no repairing
  a section from inside, no droid repairing the ship.
- **Landing gear that gives.** Ships feel a world's pull, hover, level and land (`LandingMonitor`)
  on four fixed landing legs (desert world Task 15), you step out and walk, and a high hatch gets a
  landing ramp. The legs do not give or level: all four are one length, so the ship tilts with the
  ground, and a hard landing is a warning and a thud with no damage yet. A ship that touches down
  before its legs are fully down (coming down faster than about 27 m/s from 40 m: they take 1.5 s)
  lands on its keel and its legs finish into the ground under it. A ship that loses all four
  mounts while landed stays frozen where it stood, its keel the stance's height off the sand,
  until it lifts off.
- **Boardability is a rule now** (Task 16). Every library ship is boardable on a world (the Warden
  since its forward retros moved, 4f27cde) and stands on four legs, and `ShipRules` fails a ship
  that does not: `NOT_BOARDABLE` and `FEW_LEGS`. The `ramp` and `legs` lines still print the
  numbers. The rules plan the legs, which draws the hull (60-190 ms): they run in `ship_check`,
  the probe and the catalog test, never at spawn.

- **Multi-storey interiors.** A `ladder` passes the validator, but every walkable cell still gets
  a solid floor and ceiling, so you can't climb. **Multi-level ships** can be written and checked
  now and are usable once ladders climb: `CUT_OFF` names every storey the helm can't reach
  ("ladders don't climb yet"). The climbing project gives `DeckPaths` its vertical links, and the
  same rule then passes.
- **Bases beyond Phase C** (habitat modules spec §19): no corridors between modules yet (Phase D;
  its hose prerequisite is built, `HoseLine` and `HoseRope`), so a drill or store beside the hub
  can't be walked into; the link moves 50 QE a press, with no hold; nothing makes a base visible
  from afar (no lights, beacon or sensor contact: the owner's call); a hub's machine makes nothing
  (`can_make` false).
- **The bubble canopy** pod variant.
- **Light blocks** placed by hand. The generator places every light; a shipyard that wants its own
  comes with its own spec.
- **Volumetric light shafts.** Measured, not adopted: fog with a `FogVolume` in each beam cost
  6-10% in the worst view (132-142 fps against 150) and merged the floods into one soft column.
  A ready follow-up if the owner wants it: `ShipLights.bind` makes a `FogVolume` per beam (cone
  turned so it widens away from the lamp), the cones go, fog goes on in `_set_outside_mood` with
  a 150 m length. See the ship exterior spec §6.4 and the Task 13 report.
- **Asteroid tunnels.** None exist; the forward lights (220 m, shadowed) are sized for them.
- **Weapons beyond the turrets** (ship weapons spec §14): no shields, no fixed guns for a
  fighter, no missiles, no NPC gunner. Its known edges, and the frame rates measured against the floor of the time (120 fps), are in `reference.md` *Weapons*.
- **Hostiles beyond the dev key** (hostile ships spec §14): only F6's Shift+1–9 brings one in, and
  Destroy is the only objective. No *disable*, looting, boarding a live enemy, wrecks, or factions
  beyond `Sides.CREW` and `Sides.HOSTILE`; nobody flees or surrenders. Stand-off won none of its
  six duels and no Warden fight has decided: `reference.md` *The pilot and the end of a ship*.
- **Migrating a saved starter.** A resumed game keeps its saved layout, the flat starter; only a
  new game gets the reshaped one.
- **Dust kicked up by the floods** near a surface, and a rendered low-power frame of the beams
  (their dimming is tested by property only).
- **Docking** (two hulls held airlock to airlock), **ships flown by crew** (the computer's
  `ShipPilot` flies and fights; no NPC takes the helm), and a ship that moves while asleep (one
  coasting when it falls asleep is found where it fell asleep, and its pilot stops with it).
- **The shipyard** (blueprints are built in code for now). Blueprints save with
  `ShipBlueprint.from_grid(grid, name)`, sorted and diffable.
