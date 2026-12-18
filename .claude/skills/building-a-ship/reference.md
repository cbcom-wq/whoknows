# Ship building reference

The facts behind `SKILL.md`, checked against the code on 2026-09-29 (*Bases*, `GridHome` and
the many-ships rows they touch re-checked 2026-10-09). Paths are relative to
`who-knows/` unless they start with `docs/`. If a name here no longer exists, trust the code and
fix this file.

## Grid and blocks

- **Cell:** a 2 m cube (`ShipGrid.CELL_SIZE`). `ShipGrid.set_block(coord, BlockInstance)`. A
  `BlockInstance` has a `block_id`, an `orientation` (0..23) and `damage` (hp lost, 0 intact; health and damage spec §4.2).
- **Catalog:** `BlockCatalog.load_from_dir("res://data/blocks")`, with one `BlockDefinition`
  `.tres` per block.
- **Occupancy:**
  - SOLID fills the cell;
  - DECK is walkable open volume;
  - MOUNT is a walkable fixture.

  Walkable means DECK or MOUNT.

| id | occupancy | t | MW made | MW drawn | kN | notes |
|---|---|---|---|---|---|---|
| core | solid | 4.0 | | 2.0 | | exactly one; everything connects to it |
| quantum_core | mount | 5.0 | 36 | | | the only power source; a quiet fixture on the walkable storey; a ship may have several (the plant runs any number) |
| quantum_cell | solid | 5.0 | | | | stores 400 QE (warp reach) |
| quantum_machine | mount | 0.5 | | 0.5 | | a quiet fixture |
| thruster | solid | 2.5 | | 3.0 | 300 | main engine |
| rcs | solid | 1.0 | | 1.0 | 250 | steering; also retro, lateral, vertical; can be an outer hull cell itself, exhaust face open |
| grav_plating | solid | 1.5 | | 1.5 | | `grav_radius` 6 m; only mass and power in play today |
| hull | solid | 1.0 | | | | |
| hull_wedge | solid | 0.6 | | | | chamfer set by orientation roll; the same wedge as `fairing_slope` |
| armour | solid | 3.0 | | | | |
| canopy | solid | 0.5 | | | | the interior face onto it is glass, or a pod; outside it is a wedge, and the interior decides what it looks like (below) |
| fairing_slope | solid | 0.3 | | | | structure, 40 hp, no mesh (the skin draws it): a full diagonal wedge, high at the back |
| fairing_slope_long_low | solid | 0.3 | | | | the lower half of a two-cell ramp, 0 to 1 m across the cell |
| fairing_slope_long_high | solid | 0.3 | | | | the upper half: a 1 m block with a 1 to 2 m ramp on top |
| fairing_corner_out | solid | 0.3 | | | | a quarter pyramid, an outer corner |
| fairing_corner_in | solid | 0.3 | | | | an inner corner, two slopes (not convex) |
| fairing_half | solid | 0.3 | | | | the bottom half of a cell, a 2 × 1 × 2 m box |
| bulkhead | solid | 0.8 | | | | |
| deck | deck | 0.4 | | 0.1 | | open bridge or corridor |
| bunk_room, galley, bathroom, closet, weapon_room | deck | 0.4 | | 0.1 | | rooms (`InteriorLayout.ROOM_IDS`) |
| airlock | deck | 1.2 | | 0.6 | | |
| door | deck | 0.6 | | 0.3 | | |
| pilot_seat | mount | 0.5 | | 0.5 | | the helm of a pod ship |
| helm | mount | 0.6 | | 0.5 | | the helm of a bridge: never a pod; its ship's canopies are bands; HELM_FORWARD 0.25 m toward the glass |
| captain_chair | mount | 0.8 | | 0.2 | | on a 0.25 m dais, 0.5 m ramp behind; sat in, never flown; a quiet fixture |
| crew_station | mount | 0.5 | | 0.3 | | a seat at a console, sat in, never flown; a job later (`SeatJob`); a quiet fixture |
| computer | mount | 0.3 | | 0.3 | | the bridge computer's holo table; a quiet fixture, optional |
| turret_light | solid | 0.8 | | 0.1 | | 200 hp; a cell of the hull's surface with a turret on its open face (category SYSTEMS); plan token `Tl` |
| turret_heavy | solid | 2.0 | | 0.3 | | 400 hp; the same, a bigger dome and one long barrel; `Th` |
| weapons_station | mount | 0.5 | | 0.3 | | 60 hp; a seat at a console like `crew_station`, a gun-camera screen and a target board; a quiet fixture; at most one a ship; `Ws` |
| ladder | mount | 0.3 | | | | vertical link in `DeckGraph` only (see SKILL.md) |
| quantum_cell | solid | 5.0 | | | | 400 QE of store (`quantum_capacity`); the hub's store |
| quantum_tank | solid | 5.0 | | | | 1,000 QE; the store module's (habitat modules). A copy of `quantum_cell.tres`; its mesh sub-resource is still named `BoxMesh_quantum_cell` |

Room blocks weigh and draw exactly what `deck` does, so swapping deck for rooms never moves the
balance. `test_starter_shuttle.gd` holds this.

The six fairings are STRUCTURE at 0.3 t against 1.0 t for `hull`, so reshaping a blueprint moves
its balance only a little. They have no `mesh` of their own: `test_block_data.gd`'s "every block
has a mesh" skips ids that start `fairing_`. Their orientation works as `hull_wedge`'s does.

**Slopes along a flank** (found by the first designed ships, 2026-10-09): `fairing_slope` at 1 or 3
makes a sawtooth, every block still rising aft. A chamfer running the ship's length faces the slope
outward: **8 / 12** chamfer a roof edge on the port / starboard side, **10 / 14** a belly edge on
the port / starboard side (`Fs8`, `Fs12`, `Fs10`, `Fs14` in a deck plan; the Lamplighter and the
Warden use them).

## Orientation codes

`o = (forward_index << 2) | roll`. The forwards are `[FORWARD(-Z), BACK(+Z), LEFT(-X), RIGHT(+X),
UP(+Y), DOWN(-Y)]` (`BlockOrientation`). A thruster's force on the ship acts along its local −Z.

The names below are this table's own. They were `flight_test.gd`'s constants until the starter
moved to `data/ships/starter.json` (8d80c6e); only `O_FORWARD` and `O_STERN` are still constants
in code (`ModuleCatalog`). A ship file writes the number.

| o | name | force / use |
|---|---|---|
| 0 | `O_FORWARD` | pushes the ship bow-ward (main engines at the stern); canopy and wedge slope up-forward |
| 1 / 3 | `O_STARBOARD_FWD` / `O_PORT_FWD` | forward, rolled: `hull_wedge` chamfer to +X / −X |
| 2 | `O_KEEL` | forward rolled 180°: a `fairing_half`'s upper half, hung under a cell (the starter's keel) |
| 4 | `O_STERN` | pushes aft: a **retro** RCS; `hull_wedge` tail taper |
| 8 / 12 | `O_RCS_PORT` / `O_RCS_STARBOARD` | lateral −X / +X |
| 16 / 20 | `O_RCS_UP` / `O_RCS_DOWN` | vertical +Y / −Y |

A turret's orientation is the face it stands on (`SkyMap.normal_of(o)`, the block's up):

| o | Mount face | Used by |
|---|---|---|
| 0 | dorsal, +Y | the starter's spine, the Lamplighter's, the Warden's two dorsal lights and its heavy |
| 2 | ventral, −Y | the starter's keel, the Warden's two ventral lights |
| 1 / 3 | starboard +X / port −X | the Warden's flank pair |
| 18 | fore, −Z | no ship yet |
| 16 | aft, +Z | no ship yet |

Each face is reached by four orientations: dorsal 0, 4, 8, 12; ventral 2, 6, 10, 14; starboard 1,
7, 17, 23; port 3, 5, 19, 21; fore 9, 15, 18, 22; aft 11, 13, 16, 20. The table gives the ones the
ships use, and `SkyMap.normal_of(o)` answers any other. The mount frame depends only on the face
(`SkyMap.mount_basis`; on fore and aft its forward is the hull's up), so which of the four you pick
does not change how the turret aims.

## Validator (`ShipValidator.validate`)

| code | severity | rule |
|---|---|---|
| SINGLE_CORE | error | exactly one `core` |
| ALL_CONNECTED | error | every block face-connected to the core |
| HAS_PILOT_SEAT | error | at least one `pilot_seat` |
| MOUNTS_REACHABLE | error | every MOUNT walkable from the seat (`DeckGraph`; vertical moves need a ladder at one end) |
| POWER_MARGIN | warning | draw > generation |
| AIRLOCK_HATCH | warning | an airlock without exactly one horizontal face onto an empty cell |

`can_launch(issues)` is false only on errors. A ship given to the player should have **zero**
issues.

## Flight balance (`ShipStats.compute`)

- **Budgets:**
  - `thrust_budget` is a Dictionary keyed `&"forward"`, `&"reverse"`, `&"lateral"` and
    `&"vertical"`, in newtons;
  - `torque_budget` is (pitch, yaw, roll) authority in N·m. Only RCS counts, and **each axis takes
    the smaller of its two directions**;
  - `torque_imbalance` is the torque from a full forward burn about `center_of_mass`.
- **Where each value comes from:**
  - the centre of mass comes from block masses at cell centres;
  - a thrust line away from it (up/down or sideways) gives `torque_imbalance`;
  - a lone thruster in one direction gives zero authority on its axis.
- **The starter shuttle** (reshaped by the ship exterior spec, 2026-09-29; Godot's figures):
  - 110 blocks (84, 24 fairings and 2 light turrets), 105,700 kg, centre of mass (0.004, 1.298, 0.159);
  - inertia (2,075,310, 2,866,196, 1,185,178);
  - thrust 1500 forward, 500 reverse, 500 lateral and 1000 vertical kN;
  - authority (3,079,470, 2,039,735, 2,175,497) N·m against an imbalance under burn of
    (147,020, −5,676, 0): pitch **4.77%**, yaw 0.28%, roll 0% of authority (the rule is 5%);
  - 36.0 MW made (all from the quantum core), 31.5 MW drawn, 1200 QE, zero validator issues.
- **The starter's feel:**
  - turn acceleration 1.48 / 0.71 / 1.84 rad/s² (pitch, yaw, roll);
  - forward 14.2, brake 4.7, side 4.7 and vertical 9.5 m/s². 100 m/s sideways gone in 21 s;
  - `rcs` exhaust BLOCKED on 6 of 8, as it was before the reshape.
- **Before the reshape** (84 blocks): 96,900 kg, centre of mass (0.004, 1.207, 0.124), pitch
  imbalance 0.36%, feel 1.60 / 0.74 / 2.05 rad/s², 15.5 / 5.2 / 5.2 / 10.3 m/s². This file and
  `SKILL.md` had carried older figures still (1.74 / 0.79, 5.4, 16.3); they were stale. The
  reshape's 26 fairings added 7.8 t and no power (two of them became turrets later: 24 fairings, 7.2 t). 6.0 t of it is above the cabin and 1.8 t below,
  which lifted the centre of mass 9 cm.
- **Handling (flight controls, 2026-09-25):**
  - arrow keys give a steady 60°/s;
  - a clicked heading 120° away settles in 3.1 s, overshooting 1.2°;
  - after a 94° turn at 100 m/s with the speed locked, travel was still not on the nose after
    15 s.
- **One quirk:** `lateral` and `vertical` sum every block's push along that axis **in both
  directions**, unlike `torque_budget`. The starter's two nose lateral RCS (250 kN each, one per
  side) count as 500 kN either way, and the flight computer spends that as a single central
  force. Budgets, not individual thrusters, are what the physics uses.

How `FlightComputer` spends the budgets (`src/flight/flight_computer.gd`):
- **Turning:** `attitude_torque` chases a turn rate (`ASSIST_TURN_RATE`, 60°/s at full stick),
  clamped to `torque_budget`.
- **Heading hold:** `heading_rate` brakes on the weaker of pitch and yaw's `torque_budget /
  inertia`.
- **Translation:** `translation_force` cancels unwanted velocity with the **whole** `lateral` and
  `vertical` budget (`DRIFT_AUTHORITY` = 1.0). Fore and aft, it catches up with `forward` (the main
  engines) and slows with `reverse`, which also holds a speed lock.

A test to pin a ship's numbers, beyond the rules `test_ship_catalog.gd` already holds every
library ship to. `_grid` is `ShipLibrary.load_from_dir().grid(&"<id>")`; `test_starter_shuttle.gd`
pins the starter this way, and its file by a hash of `ShipLibrary.rows_text`:

```gdscript
func test_the_new_ship_flies():
	var s := ShipStats.compute(_grid, _cat)
	assert_eq(ShipValidator.validate(_grid, _cat).size(), 0, "zero issues, warnings included")
	assert_gt(s.power_gen, s.power_draw * 1.1, "power with margin")
	assert_gt(s.thrust_budget[&"reverse"], 0.0, "it can brake")
	for axis in 3:
		assert_gt(s.torque_budget[axis], 0.0, "authority both ways on axis %d" % axis)
		assert_lt(absf(s.torque_imbalance[axis]), s.torque_budget[axis] * 0.05, "no fight under burn")
```

## What the interior makes of the grid

All of this is `ship.interior_builder.layout()` (`InteriorLayout`), which reads the grid and
touches no nodes.

- **Faces:**
  - every walkable cell gets a floor and a ceiling;
  - each horizontal face not onto walkable space is a wall, or glass where the neighbour is a
    `canopy`.
- **Zones:**
  - fixture (MOUNT) cells, cells beside a fixture, and cells beside a canopy are **bridge**;
  - other deck is **common**;
  - bridge and common are one open space;
  - room blocks are walled off, each with **one doorway** (`rooms()`: zone, coords, doorway);
  - **a doorway is 1.0 m wide** (`InteriorProps.DOOR_WIDTH`, jambs of 0.5 m each side in a 2 m
    cell) **and must leave 0.8 m clear** (`InteriorBuilder.DOORWAY_CLEAR_WIDTH`; the avatar's
    capsule is 0.35 m radius) for 0.6 m into each room (`DOORWAY_CLEAR_DEPTH`), 0.3 to 1.9 m over
    the deck. `blocked_doorways()` returns `{coord, normal, by}` per collider that narrows one
    below that (area triggers and the airlock's inner hatch are left out). The widest gap counts,
    not a centred one: the starter's and Lamplighter's galley fridges leave 0.85 m;
  - each room's main piece stands out `InteriorProps.FEATURE_DEPTH` from its wall: bunks 0.9,
    galley counter 0.64, washstand 0.6, closet shelves 0.4, weapon rack 0.35. Over the 0.5 m
    jamb (`feature_reaches_doorway`) it never goes on a wall beside its doorway in the doorway's
    cell; such a cell with no other wall gets its secondary piece, `feature_normal` the
    doorway's, so the dressing pushes it away from the door;
  - a working airlock is a room of its own.
- **The pod:** a `pilot_seat` facing a canopy face makes that face a **pod** (`pods()`). The pod
  is a 2 m mouth, 2.4 m wide inside and 1.9 m deep, so it fits inside the canopy cell ahead. The
  chair stands 0.7 m out in it (`POD_SEAT_DEPTH`). The other faces of that windshield become
  shoulders with portal windows. A windshield with no helm gets a rounded nose.
- **The airlock:** `airlocks()` returns `coord`, `hatch_normal` and `door_normal`.
  - The outer hatch (`AirlockSite.hatch_normal`) is the one face onto an empty cell.
  - The inner hatch (`door_normal`) is straight through if that cell is walkable. Otherwise it is
    a side, and open deck beats a room. It is ZERO if there is nowhere to open onto.
  - The room is 1.9 m clear, with hatches 1.0 × 1.85 m. It has an exact copy on the hull
    (`AirlockAlcove`), and the cycle takes about 4.7 s.
- **Storeys:** 2.6 m (`STOREY_HEIGHT`), with 2.5 m of headroom. The floor is anchored to the grid.
  Storey 0's floor top is at interior y −0.95 (`floor_y`).
- **Interior space:**
  - it sits at `GridHome.INTERIOR_WORLD_BASE` (0, −5000, 0) + `interior_slot` ×
    `GridHome.SLOT_SPACING` (2000 m) on x, and never moves. Slots come from `InteriorSlots`,
    shared by ships and bases (see *Bases*);
  - interior-local equals hull-local on storey 0.
- **The pilot seat and standing up:**
  - the seat's interactable box is 1.4 × 1.6 × 1.4 m;
  - standing up tries `PilotSeat.STAND_SPOTS` in the seat frame (first 1.3 m straight back),
    else where you sat from;
  - the avatar is a capsule of radius 0.35 m and height 1.8 m, with the eye at 1.6 m; a room
    needs an aisle ≥ 1.0 m.
- **The bathroom's toilet and the dev QE refill:**
  - the washstand's toilet lid is its own node, `ToiletLid` (`src/ship/interior/toilet_lid.gd`).
    The dressing places it with the washstand, `InteriorBuilder.toilet_lids()` finds it, and
    `Ship._rebuild_everything` binds it to `quantum.store`, so each ship's lid fills its own store;
  - **in a dev build only** (`ToiletLid.dev`, which defaults to `OS.is_debug_build()`): F on the
    lid lifts it (`OPEN_TIME` 0.3 s, upright against the cistern) and F again shuts it. With it
    up, a `ReadoutPanel` button in the bowl ("Refill QE (dev)") calls
    `store.credit(store.room(), &"dev")`. In a release build the lid is drawn shut, with no hit
    box and no button;
  - the numbers are in `InteriorProps`: `toilet_hinge()`, `toilet_button()`, `TOILET_LID`
    0.42 × 0.04 × 0.36 m, `TOILET_SEAT_TOP` 0.43 m and `TOILET_TANK_DEPTH` 0.18 m. The
    washstand's colliders are the toilet's (0.40 m high, under the button) and the sink's
    (0.9 m);
  - the lid always starts shut, after a rebuild or a load. It isn't saved; the store is.

## Who lives aboard (NPC foundation spec §14)

`Ship` makes an `NpcDirector` (`Ship.npc_director`, rule `BY_SITE`, at most 8) and a
`StimulusBus` (`Ship.npc_bus`) for its interior, and rebinds its `crew_site` (`ShipSite`) after
every rebuild. Any blueprint gets its crew from its own layout:

- **`ShipCrew.records(layout, paths, ship, seed)`:** one `maintenance_droid` if the layout has at
  least `ShipCrew.MIN_CELLS` (12) walkable cells and a dock.
- **`ShipCrew.dock(layout, paths)`:** the first cell of a `closet` room, else the path cell
  farthest from the cells beside the helm.
- **`ShipCrew.reachable_spots(layout, paths)`:** the jobs it can walk to from its dock;
  `ShipSite.spots` holds these and `ShipSite.unreachable` the rest.
- **`ShipCrew.work_spots(layout, paths)`:** `{cell, facing, action, key}`: portholes `&"polish"`,
  `CONSOLE`/`DISPLAY` walls `&"scan"`, `LOCKERS` `&"tidy"`, and each fixture `&"scan"` from its
  first walkable neighbour.
- **`DeckPaths.build(layout, avoid)`:** walkable cells joined where no wall face stands between
  them, doorways included; never the airlock (`AIRLOCK_ZONE`), a fixture's cell, or a cell in
  `avoid` (the ship passes none: the felt gravity is the same in every cell). Also one diagonal
  step: past the corner between two cells that are both `InteriorLayout.QUIET_FIXTURES`, when no
  wall or doorway stands on any of the four edges round it (1.3 m clear between the table and
  the core on the starter). `path(from, to)`, `distances(from)`, `linked(a, b)`, `cell_at(p)`,
  `floor_point(cell)`.
- **Layers:** NPCs are physics layer 8, `npcs` (128). Inside, an `Npc`'s mask is 2 | 4 | 32;
  the avatar's, items' and the doors' masks include 128.
- **Felt gravity:** the droid reads `FeltGravity.felt`, the same number loose items get; it holds
  against 8 m/s² of shove walking and 10 braced, and slides past that.

## The bridge computer (bridge computer spec)

- **The block:** `computer` (`InteriorLayout.COMPUTER_ID`), MOUNT, 0.3 t, 0.3 MW, hp 60, in
  `InteriorLayout.QUIET_FIXTURES`: its own walls go plain, or a porthole on the skin, and nothing
  else round it changes. Not required by the validator.
- **Its frame** (`InteriorDressing.fixture_frame`): −z toward where you stand to use it. On the
  starter it is at (−1, 0, −3), the port front corner, orientation 4 (facing +z, aft), used from
  (−1, 0, −2), looking forward out of the shoulder window.
- **Consoles it displaces** (`InteriorLayout._handed_consoles`): a quiet fixture at a canopy face
  or beside a loud fixture hands each wall that would have been a console straight back, away
  from the glass, to the same wall of the last open bridge or common cell behind it (on the
  starter, the port wall of (−1, 0, −1)). A shoulder in front of a fixture drops its desk
  (`InteriorProps.shoulder(..., with_console)`).
- **The prop:** `InteriorProps.holo_table`, a 1.1 m top at 0.9 m on a pedestal, a rim console
  tilted 55° on the operator's side; colliders 1.0 × 0.95 × 1.0 m and the console's lip, nothing
  above 1.05 m. Frames: `holo_table_console()`, `holo_table_screen()`, `holo_table_buttons()`
  (PAGE, RANGE, ◀, big, ▶), `holo_table_volume()` (centre 1.35 m).
- **At runtime:** the dressing builds a `ShipComputer` per table
  (`InteriorBuilder.computers()`); `Ship` binds each to a `ComputerContext` (its sensors, store,
  stats, hull, exterior builder) after every rebuild and keeps its page, range and selection by
  cell across one. The status page's miniature shares `ExteriorBuilder.hull_meshes()` (the skin's
  plating and trim, and the windows and pod shell, every batch but the glows, an `Array[Mesh]`;
  `multimeshes()` is gone), sized by
  `ExteriorBuilder.bounds()`, so any blueprint gets its own model.
- **The sensors** (`Ship.sensors`): `RockContacts` (big rocks to 30 km) and `LifeContacts` are
  registered by the flight scene. One course per ship: `set_course(id)`, `clear_course()`,
  `course_contact()`, `check_course()` at 4 Hz, signals `course_changed` and `course_arrived`;
  it arrives inside a region or within `ARRIVE_ROCK` (1 km) of a big rock's surface.
- **On the starter** (Godot's figures, 2026-09-27, the flat hull; the reshaped starter's are
  under *Flight balance* and *The hull's outside*): 84 blocks, 96,900 kg, centre of mass
  (0.004, 1.207, 0.124), torque imbalance (11,146, −6,192, 0) N·m, 31.3 MW drawn of 36.0; the
  droid reaches all 12 of its jobs.

## Computer mode (`docs/superpowers/specs/2026-09-30-computer-mode-design.md`)

F at the table steps you up to it: the camera glides over the holo, the mouse is free, and the
overlay (`ComputerOverlay`, a `CanvasLayer` in the flight scene) frames it. Esc or F leaves.

| Name | Value | What |
|---|---|---|
| `InteriorProps.HOLO_STATION_SIZE` | 1.1 × 0.14 × 1.1 m, centred 0.93 m up | the `ComputerStation`'s box over the top and rim; the buttons stand proud of it |
| `InteriorProps.HOLO_STATION_DISTANCE` | 1.03 m | the eye from the holo's centre (1.35 m up) |
| `InteriorProps.HOLO_STATION_ELEVATION` | 29° | where the eye starts and R returns it: 1.85 m up, 0.9 m behind the centre |
| `InteriorProps.holo_station_eye(deg)` | | the eye in the table's fixture frame, looking at the holo's centre |
| `ComputerStation.ELEVATION_MIN` / `MAX` | 10° / 75° | the orbit; at 75° the eye is 2.34 m up, under the 2.5 m `HEADROOM` |
| `ShipComputer.PICK_RADIUS` / `PICK_TIE` | 24 px / 2 px | a click picks the nearest target mark within 24 px; within 2 px of each other, the nearer the camera |
| `MapPage.STOPS` | 2, 10, 50, 500 km, 9,000 km | what RANGE steps to, gliding there in log scale (`GLIDE`, a 0.1 s time constant) |
| `MapPage.SCALE_MIN` / `SCALE_MAX` | 1 km / 9,000 km (`SYSTEM_REACH`) | the metres the holo's 0.5 m radius shows |
| `MapPage.ZOOM_STEP` | ×1.3 a wheel notch | about 35 notches end to end |
| `MapPage.SHIP_CENTRED` / `STAR_CENTRED` | 500 km / 3,000 km | the centre slides from the ship to the star between them (`system_weight`) |
| `MapPage.NEAR_BAND` | full ≤ 10 km, gone by 20 km | salvage and signs of life shrink away |
| `MapPage.ROCK_BAND` | full ≤ 50 km, gone by 100 km | big rocks |
| `MapPage.WIDE_BAND` | grow in from 500 km, full by 1,000 km | belts and the 2,500 km scale rings |
| `MapPage.place_every()` | 0 up to 10 km, 0.5 s beyond | how often the marks are placed afresh; every frame while the scale glides |
| `ComputerOverlay.NEAR_ROWS` | 30 | the near list's rows at most, nearest first; the system's list is never cut |
| `CameraDirector.GROUP` | `&"camera_director"` | how a station finds the game's one director; never a path |

- **Drawn vs picked:** `MapPage.shown()` is what is drawn at the scale shown (marks shrinking
  across their band included); `targets()` is what ◀ ▶, the list and the mouse can pick, full size
  at the scale chosen. Only targets are recorded in `placed_marks`. The course is always drawn,
  full size.
- **The director** (`use_station`, `leave_station`, `is_at_station`, `station_changed`) drops you
  out at once when the table goes, or when the avatar blacks out, is blown into the suit or leaves
  the station's ship. F8 refuses at the station (*AT THE COMPUTER*). Saving waits on
  `is_moving()`; a game saved in the mode loads standing at the table.
- **A station yields to items:** the Interactor, landing on a station, offers an item near the
  line of sight first (a mug on the table).
- **Input** (`ComputerModeInput`, beside the director): click picks, a drag over 4 px orbits (0.4°
  a pixel of spin, 0.3° of elevation), the wheel zooms, R recentres, Tab pages, Enter acts, Esc or
  F leaves. Motion with the left button up ends a drag. Overlay buttons are `FOCUS_NONE`.
- **The overlay:** a list (the system once `system_weight` > 0.5, else what is near at full size),
  the selected target's card and its action (the big button's prompt; *NO ACTION* only when the
  big button is dark), tabs, hints and the scale. A far world picked in the list zooms the map out
  to the system first. Colours from `InteriorPalette` only; text outlined in `SCREEN_BACK`. Every
  button overrides all five boxes (`hover_pressed` too) and every font colour, or Godot's default
  theme shows through (a salmon box under the lit tab); a row is written only when its text or
  colour changes. Back on the map by a tab or PAGE, the selection is kept while it is a target.
- **The cost** (2026-10-03, the build machine's CPU): a placing is (headless)
  about 0.5 ms at 500 km, 0.7 ms at 1,000 km, 1.2 ms at 3,000 km and 1.9 ms at 9,000 km, mostly
  the rings', belts' and limits' ticks. A 1 km to 9,000 km sweep
  (`test/probes/computer_mode_render.gd`, windowed) placing every frame: worst 2.2-2.6 ms, mean
  1.0-1.1 ms; a still SYSTEM placing 2.2-2.6 ms, twice a second. `MapPage.Placing` holds what a
  placing works out once; a tick is never a UniversePoint, and goes to the holo with
  `HoloVolume.add_ticks`. A mark group starts at `HoloVolume.CAPACITY` 512 and doubles as it
  fills, up to `MAX_CAPACITY` 4096; past that marks are dropped, counted (`dropped()`) and warned
  of once. The shipped system's faint ticks at SYSTEM are about 506; seed 2's 31 worlds need about
  840 (`test_a_busy_system_s_faint_ticks_are_all_drawn`).

## The hull's outside (ship exterior spec, `docs/superpowers/specs/2026-09-28-ship-exterior-design.md`)

The hull's outside is generated from the grid and the interior's layout, like the interior. The
pieces, all under `src/ship/` unless stated:

- **`HullShapes`** (`hull/hull_shapes.gd`, static, pure). The shapes a block can have, block-local
  (a cell spans −1..1 m, the block facing FORWARD): `CUBE`, `SLOPE`, `SLOPE_LONG_LOW`,
  `SLOPE_LONG_HIGH`, `CORNER_OUT`, `CORNER_IN`, `HALF`.
  - `BY_ID` maps every non-cube block id to its shape: `hull_wedge` and `canopy` to `SLOPE`, and
    each fairing to its own.
  - `shape_of(id)`, `points(shape)`, `faces(shape)` (records `{points, normal, side, full}`; it
    returns the shared cache, so **never mutate it**), `covers(shape, orientation, hull_normal)`
    (does it fill that whole cell face), `contains(shape, p)` (an unknown shape counts as a cube)
    and `collider_parts(shape)` (the convex pieces; `CORNER_IN` is two slopes).
- **`HullLayout.plan(grid, catalog, interior)`** (`hull/hull_layout.gd`, pure `RefCounted`,
  deterministic; touches no nodes). Its arrays, and their keys:

  | Array | Keys | What |
  |---|---|---|
  | `plates` | `coord, normal, lo, hi` | a plate per exposed cube face; `lo`/`hi` are its corners (Vector2 in the face frame), cut back by the chamfer on each side that has one |
  | `edges` | `coord, a, b, axis, ends, running` | a chamfer on a convex edge; `running` marks a cyan strip |
  | `corners` | `coord, sign` | a facet where three chamfers meet |
  | `facets` | `coord, shape, orientation, face` | an exposed face of a shaped block |
  | `nozzles` | `coord, normal, kind` | a bell (`thruster`) or pod (`rcs`) on the exhaust face, if open |
  | `windows` | `frame, size, round, coord` | a window outside, its skin frame and size |
  | `pods` | `frame, cell` | a cockpit pod's shell, in the interior's pod frame, brought to hull space |
  | `mounts` | `group, position, normal, aim, coord` | a light's place, on the cell `coord`; `group` is `&"flood"` or `&"forward"` |
  | `unmatched` | `coord, normal` | an inside window with no place outside: empty on any ship you give the player |

  Also `wanted` (how many inside windows there are), `skin` (`Vector3i` to the open faces of each
  cube), `shape_at(coord)`, `inside(p)` and `is_pod_cell(coord)`. The `ALCOVE` cells (an airlock
  that can cycle) are `AirlockAlcove`'s, and the skin leaves them.
  - **Static frames:** `face_basis(n)`, `face_frame(coord, n)` (+z out of the hull, +y up the face
    or toward the bow on a roof or belly), `edge_frame(e)`, `edge_span(e)`, `corner_frame(c)`,
    `cell_frame(coord, orientation)`, `facet_face`, `facet_points`, `facet_normal`, `facet_centre`.
  - **Numbers:** `CHAMFER` 0.4 m, `FLOOD_TILT_DEG` 25, `FLOOD_SPACING` 6 m, `BELLY_BAND` 1.5 m,
    `FORWARD_MIN_DOT` 0.7, `FORWARD_BOW_BAND` 2.5 m, `FORWARD_BELOW_WINDOW` 0.3 m,
    `FORWARD_DROP_DEG` 5, `FORWARD_TOE_DEG` 3.
- **`HullProps`** (`hull/hull_props.gd`) builds from `(kit, frame, ...)` and never sees the grid:
  `plate`, `chamfer_strip`, `corner_facet`, `facet`, `thruster_bell`, `rcs_pod`, `running_strip`,
  `window_porthole`, `window_rect`, `pod_shell`, `flood_fixture`, `forward_fixture`, `beam_cone`.
  - **Numbers:** `PLATE_PROUD` 0.05 m, `PLATE_BEVEL` 0.04, `PLATE_GAP` 0.04, `RUNNING_WIDTH` 0.06,
    `FRAME` 0.1, `GLASS_Z` 0.07 (glass and bands stand in front of a proud plate), `POD_SKIN` 0.08,
    `POD_BELOW` 0.12, `POD_ROOF_THICK` 0.1, `POD_LIP` 0.1, `BEAM_NEAR` 0.15.
  - Plates go in the kit's `HULL` batch (the livery), trim and seams in `SOLID`, anything lit in
    `GLOW`, glass in its own batch material. **The plating's vertex colour is
    `HullPalette.UNHURT` (white)**: the livery multiplies its albedo by it, and the damage tint
    replaces it. Never give `HULL` a palette colour, or every plate darkens by it.
- **`HullMaterials`** (`hull/hull_materials.gd`): `livery()`, `trim()`, `window_glass()`,
  `glow_instance(energy)` (a glow material of its own, so its energy moves alone), `beam(colour)`;
  `WINDOW_ENERGY` 2.4, `BEAM_ALPHA` 0.012, `BEAM_MID_ALPHA` 0.2. **`HullPalette`** gains `PLATE`,
  `TRIM`, `WINDOW_GLASS`, `WINDOW_LIGHT`, `WORK_LIGHT` (= `WORK_LIGHT_WARM`, `#ffe9cc`),
  `WORK_LIGHT_COOL` (`#e4eeff`, kept until the owner picks) and `NOZZLE_DARK`.
- **`HullDressing.build(layout, root)`** (`hull/hull_dressing.gd`) returns
  `{"meshes": Array[Mesh], "lenses": {group: MeshInstance3D}, "window_glow": ShaderMaterial,
  "spans": {coord: [[ArrayMesh, from, to], ...]}, "surfaces": {ArrayMesh: arrays}}`. The meshes
  are the plating and trim (for the miniature). `spans` are each cell's runs of vertices in the
  `TINTED` batches (`HULL`, `SOLID`, `GLASS` of `Skin/Hull`, `Skin/Cabin` and `Windows`), noted with
  `InteriorKit.vertex_count(batch)` around each piece; `surfaces` are those meshes' arrays, kept
  by `InteriorKit.keep_arrays`. **Every piece belongs to one cell:** plates, chamfers and corners
  their record's `coord`, facets, nozzles and windows theirs, a pod shell its `cell`, a light
  fixture its mount's `coord`. A new piece must be marked the same way (`_counts`, then `_mark`),
  or damage won't tint it; `test_every_tinted_skin_vertex_belongs_to_one_cell` fails. Each kit is under its own child of `root`
  (`Skin/Hull/DressingHull`, `DressingSolid`; `Windows`; `Lens_flood`, `Lens_forward`) so its
  merged meshes keep their names. All on `ExteriorBuilder.OWN_HULL_LAYER` (4), light mask
  `1 | 4`.
- **Far bodies on their own layer** (2026-12-05, Kindl Task 10): every world's far mesh and
  `LimbGlow` are on `BodyProxy.FAR_VISUAL_LAYER` (32, render layer 6, "far_bodies") alone, so
  `PlanetShine` (WADIS-shine on a moon's night side) never lights them. **Every camera that sees
  layer 1 must see 32 too**, or the planets, moons and star vanish from it: the ship's
  `ChaseCamera` is mask 37 (`1 | 4 | 32`), `CanopyCam` 33, the base's `CanopyCam`
  `1 | FAR_VISUAL_LAYER`, every probe camera (`ship_probe.gd` too). The sun's mask gains it in
  `flight_test.gd`. `test_the_sun_and_every_outside_camera_see_the_far_layer`.
- **Your own hull through your windows** (2026-11-03): the skin is two kits. `Skin/Hull` is on
  `OWN_HULL_LAYER | ExteriorBuilder.SEEN_INSIDE_LAYER` (16, render layer 5,
  "own_hull_seen_inside"), which `CanopyPortal` always adds to the canopy camera's mask, so every
  window shows your ship beyond the cabin (the Warden's bow under its heavy turret). `Skin/Cabin`,
  `Windows`, the lenses and the alcoves are on `OWN_HULL_LAYER` alone, shown only from an open
  airlock (`include_hull`). `HullLayout.cabin` is every walkable cell, the canopy cell each canopy
  face looks through and each pod's cell, **and the block over each of them** (a 2.6 m storey
  reaches 0.6 m into the 2 m cell above in hull space). `HullLayout.wraps_cabin(coord,
  faces_of(record))` puts a piece in `Cabin` when its cell is in `cabin` or it faces into one
  (a plate's or nozzle's normal, a chamfer's two, a corner's three, a shaped block's side face;
  a slope's own face lies in its cell). `HullDressing._skin_for` is the one place that chooses.
  `GridHome._apply_own` keeps the layers a piece was made on in meta `OWN_ONLY` and puts them
  back when the ship is yours again (layer 1 when it is not). Cost, alternated in one run on a
  busy machine (2026-11-03): the Warden seated at the helm 136.5 fps without it, 129.5 with it
  (~0.4 ms, about what the chase view pays for the same hull); the starter 148.7 against 147.7.
- **`ExteriorBuilder` accessors:** `layout()` (the `HullLayout`), `hull_meshes()`, `lenses()`,
  `window_glow()`, `light_mounts()`, `bounds()`, `alcoves()`, `collider_coords()`. Colliders are
  a box per cube cell, and one `ConvexPolygonShape3D` per `HullShapes.collider_parts` piece for
  a shaped block, under `HullLayout.cell_frame`. A pod's canopy cell keeps a box. **Every
  collider carries meta `&"cell"`**: each convex part of a shaped block, and each of an alcove's.
  `multimeshes()`, `tintable()` and the per-block `MultiMesh`es are gone.
- **`ShipLights`** (`ship_lights.gd`, `Ship.lights`, at `Ship/Exterior/Lights`, so the floating
  origin carries it):
  - state `floods`, `forward`; signal `changed`; `interior_level` and `exterior_level` (1, or 0.5
    in low power, from `apply_power(low)` each frame off the ship's `QuantumPlant`);
  - `bind(mounts, lenses, window_glow)` after each rebuild remakes one `SpotLight3D` and one
    beam per mount; `toggle(group)`, `set_group`, `is_on`, `spots(group)`, `beam(group)`;
  - `to_dict()` / `from_dict(d)`: the save's `lights` part, `{"floods": bool, "forward": bool}`;
    missing means both off. Both start off;
  - `SETTINGS`: floods cone 55°, reach 40 m, energy 4, **shadows on**; forward cone 22°, reach
    220 m, energy 16, shadows on. `LIGHT_MASK` `1 | 4 | 8` (world, `OWN_HULL_LAYER`,
    `Avatar.HANDS_LAYER`: your hands outside are lit by the floods), `BEAM_LAYER` 1, `BEAM_FRACTION` 0.6,
    `LOW_POWER_LEVEL` 0.5. A spot's `spot_angle` is half the cone;
  - the beams' `transparency` follows `exterior_level`; the lenses' glow energy and the windows'
    follow their levels.
- **At the helm:** `lights_flood` on **L**, `lights_forward` on **K** (`project.godot`).
  `PilotControls.lights` (set by the scene) toggles while seated only, and adds `has_lights`,
  `floods_on`, `forward_on` to the telemetry; `VelocityPanel`'s `flood_label` and
  `forward_label` read `FLOOD ON` / `FWD OFF`, each in `HudPalette.GO` when on and `DIM` when off;
  the controls card lists *Floods* and *Forward lights*.
- **On the bridge:** `LightsPanel` (`lights_panel.gd`), two `ReadoutPanel` buttons FLOOD and FWD,
  lit `&"go"` while on, built by `InteriorDressing` on a shoulder's wall (the starboard one first,
  then the nearer the helm; never a fixture's) and bound by `Ship`. `InteriorBuilder.lights_panels()`
  lists them. Its click is `Synth`'s `&"light_switch"` (0.12 s). No shoulder means no panel; the
  helm keys still work.
- **The outside's mood** (`flight_test.gd` `_set_outside_mood()`): `SpacePalette.AMBIENT`
  (`#0b0d12`) as a colour source at `OUTSIDE_AMBIENT_ENERGY` 0.4; glow on at
  `OUTSIDE_GLOW_INTENSITY` 0.6, `OUTSIDE_GLOW_BLOOM` 0.05, blend `OUTSIDE_GLOW_BLEND` (Screen).
  The interior camera keeps `ship_interior.tres`.
- **The starter's exterior** (Godot's figures, 2026-09-29):
  - **blocks:** 84, and 26 fairings as first built (two of the `fairing_half` cells at (0, 2, 0) and
    (0, −1, 0) are `turret_light` now, ship weapons spec §13): a spine of `fairing_half` at y = 2, x −1..1, z −1..2 (12), a
    `fairing_slope_long_low` ramp forward at z = −2 (`O_FORWARD`) and aft at z = 3 (`O_STERN`),
    three cells each; a `fairing_slope` fin on each engine pod at (±3, 1, 1); a keel of
    `fairing_half` `O_KEEL` at x = 0, y = −1, z −3..2 (6);
  - **totals:** 110 blocks, 105,700 kg, centre of mass (0.004, 1.298, 0.159), inertia
    (2,075,310, 2,866,196, 1,185,178); budgets and imbalance under *Flight balance*, pitch at
    4.77% of 5%; feel 1.48 / 0.71 / 1.84 rad/s², forward 14.2, brake and side 4.7, vertical 9.5 m/s²;
  - **the probe's lines:** `skin    110 plates, 78 chamfers, 18 corners, 140 facets, 9 nozzles`;
    `windows 8 outside for 8 inside` (6 portholes, 2 shoulder windows); `lights  5 floods, 2
    forward`; `tint    88 cells in 5 meshes` (the other 22 cells are all inside, or the alcove);
  - **mounts, in hull space:** floods at (−3.667, −1, −5.667), (3.667, −1, −5.667), (−6, −1, 6),
    (6, −1, 6) and the keel's (0, −2, 0), tilted 25° outward; forward lights at (−4, −0.06, −6)
    and (4, 0, −6), aimed 5° down and 3° out. **5 floods, not the plan's 6:** the bow corner floods
    sit on wedge facets at z = −5.667, so the keel span is 11.67 m and `floor(11.67 / 6)` is one.
    The port forward light hangs 0.06 m lower because the computer's porthole is above it.
- **Measured** (GTX 960, 1280 × 720, both groups on, shadows on): standing 438, seated 181, seated
  with lights 173, seated 60 m off a rock's night side **143–150** (the worst, two runs), chase there
  298–302, 20 m over a rock belly down 273–286 fps. Re-measured 2026-10-02 on `main` (after
  world scale and health and damage): standing 321, seated 149, with lights 143, by the rock
  **130**, chase there 204, belly down 240. Re-measure before comparing against older figures.
- **Not adopted:** volumetric shafts (fog with a `FogVolume` per beam, cone turned so it widens
  away from the lamp, fog length about 150 m). Worst view 132–142 fps against 150.

## Thrusters you see and hear (`RcsShow`, `src/flight/rcs_show.gd`)

`Ship` builds one on the hull (`Ship/Exterior/RcsShow`) and rebuilds it with the stats, so any
blueprint gets it for free.

- **Which blocks:** every block with id `rcs` (`RcsShow.BLOCK_ID`). A new small-thruster block
  type needs adding there. Main `thruster`s have no plume yet.
- **Where it puffs:** the nozzle is the mouth of the pod on the face opposite the push,
  `cell_center − f̂ × (1 m + HullProps.RCS_POD_DEPTH)` (0.34 m, so puffs never start inside the pod). It is
  one world-space `GPUParticles3D`:
  - in `Universe.HOLDS_SHIFT`;
  - on render layer 1, so windows show it;
  - using the shared chunky `Puffs`, 0.7–1.0 m.

  If the neighbouring cell on that face holds a block, the puffs start inside it and never show.
- **Where it sounds:** one `AudioStreamPlayer3D` under `Ship/Interior` at
  `cell_center + (0, storey_offset(y), 0)`, on the Ship bus. It is heard only while the camera is
  aboard.
- **How hard it fires:** each tick it takes the flight computer's commanded twist and push,
  measured as shares of the budgets, and compares each block's own twist or push with them.
  - Only blocks that push across the hull count for turning (as in `ShipStats`).
  - Only aft pushes count for moving; forward is the main engines'.
  - `firing_for` is pure, and `test_rcs_show.gd` pins which starter blocks light for each
    command.

## Scene wiring (as in `flight_test.gd`)

```gdscript
_starter.set_grid(grid)                     # the authored /Ship; or load_blueprint(bp)
var other := fleet.spawn(grid, place)       # any other ship (see Many ships)
_avatar.position = _deck_spot(_starter).origin   # a cell aft of the helm, InteriorBuilder.floor_y
```

`Ship` places its own `PilotSeat` (`_place_seat`, from `InteriorDressing.fixture_frame`) after
every rebuild. Every ship is spawned through `Fleet`, which hands out `interior_slot`s; see *Many
ships*. The exterior hull body is already in `Universe.EXTERIOR_SPACE` and
`AsteroidStream.SPACE_ANCHOR`, because `Ship._ready` puts it there.

**What the hull bumps into** (`Ship.exterior.collision_mask`): other hulls (1), worlds' shells
(`BodyProxy.LAYER`, 8, layer 4 `terrain`), rocks (`AsteroidBody.LAYER`, 64) and NPCs
(`Npc.LAYER`, 128) and a sea's water (`WorldSurface.WATER_LAYER`, 256, layer 9): 457. Only hulls
mask the water; the avatar's, items', NPCs' and strays' masks leave it out
(`test_only_hulls_mask_the_water`, the probe's `water` line). The water is a second
`StaticBody3D`, `Water`, child of each solid chunk that has water (`WorldSurface.water_body_of`),
with a `PhysicsMaterial` of friction `WorldSurface.WATER_FRICTION` (0.15: a hull set sliding at
20 m/s with the assist off stops in about 12.5 s on WADIS (g 5.28; 0.25 took 7.5 s)). It is on no
ground layer, so `LandingMonitor.is_ground` is false for it and `is_water` true: a hull touching only
water never lands (`refusal()` says "On water"), one with feet on sand and stern in the sea does,
and a hull restored landed over deep water is let go to float (`LandingMonitor._water_under`).
`Ship._crash` uses `TERRAIN_CRASH_FROM` on water as on ground, and `WorldSurface`'s analytic floor
lifts a hull (an anchor whose mask has `WATER_LAYER`) out from under the water's surface, not the
seabed. A solid chunk built for collision wholly more than `TerrainChunkData.SEABED_REACH` (64 m,
`TerrainCollider.REACH`) under the sea has no seabed in `faces` (`seabed_left_out`): over deep
water only the sheet is collision, so a hull skimming open sea builds no seabed it cannot
reach. A spacewalker's `Avatar.SUIT_MASK` and loose items outside
(`Item.SPACE_MASK`) include the shells too (the system skeleton spec §7.3). A second ship's hull
takes the same mask.

**The world round a ship** is a star system (`docs/superpowers/specs/2026-09-27-system-skeleton-design.md`):
`flight_test.gd` builds `SystemRecipe.from_seed(seed)`, gives the stream its belt and ring
shapes, starts at `system.entry()`, and adds a `StarSystem` (proxies, belts, dust,
`Whereabouts`) and `BodyContacts`. F7 / Shift+F7 hop the ship to the next or previous body.

Every ship's `PilotControls` is in `ship.tscn`; the flight scene hands it the one
`CameraDirector` (`bind_director`), and it takes the stick only when the seat you took is its
ship's. While you sit, the HUD's vehicle is that ship's controls, not the `FlightComputer`:

```gdscript
var ship := _director.seat_ship()
_hud.set_active_vehicle(ship.pilot if piloting and ship != null else null)
```

Seated keys of note: X locks the speed (`speed_lock`); C held (`orbit_camera`) swings the
ship's `chase_camera` round the hull's centre (`CameraDirector.begin_orbit()` / `orbit(relative)`
/ `release_orbit()`, `ORBIT_SENSITIVITY` 0.005 rad/px, `ORBIT_PITCH_LIMIT` 80°) while the stick
holds its offset. Letting go gives the mouse back to the stick at once and glides the camera back
to rest the short way round (`ORBIT_RETURN_DURATION` 0.5 s, cubic in-out; `is_orbit_shown()` until
it lands), then puts you back in the view you were in; C again mid-glide picks it up from there.
`end_orbit()` cuts straight to rest (standing up, `bind`, V). So a ship's `ChaseCamera` must sit where an orbit about the hull origin frames it.

## Many ships (`docs/superpowers/specs/2026-10-02-many-ships-design.md`)

| API | Does |
|---|---|
| `scenes/ship.tscn` | a whole ship: hull, interior, seat, flight computer, controls, canopy view, motion coupling. No avatar, no director |
| `Fleet.adopt(ship)`, `spawn(grid, place, stock, ship_name, launch)`, `remove(ship, force := false)` | take in the starter; a new ship at rest with the next free slot and a never-reused name (`Ship2`...), not own; free one (never `Ship`, nor the one aboard unless `force`) |
| `Fleet.destroy(ship)`, `is_destroyed(ship)`, signal `ship_destroyed(ship_name)` | the one way a ship leaves by being destroyed, once per ship. Any other: `remove(ship, true)` (emits `left`). The starter is held: asleep, hidden, out of the weapons group, `mark_destroyed`, saved `"destroyed": true`, never woken. `check_sleep` and `wake` skip a destroyed ship |
| `Fleet.ships()`, `awake()`, `named(n)`, `nearest(p, except)`, `sleeping(s)`, `place_of(s)` | |
| `Fleet.MAX_SHIPS` 16, `SLEEP_AT` 20 km, `WAKE_AT` 18 km, `CHECK_EVERY` 1 s, `ASLEEP`, `STARTER` `&"Ship"`, `next_number` | a ship asleep is out of `EXTERIOR_SPACE` and `SPACE_ANCHOR`, held as a `UniversePoint`, `PROCESS_MODE_DISABLED`, hidden, its emitters stopped |
| `Fleet.capture(universe)`, `to_dict()`, `from_dict(d)`, `restore_hull(ship, part)` | the save's `"ships"` and `"fleet"`; a far ship loads asleep |
| flight scene `aboard`, `board(ship, force)`, `board_nearest()` (F8), `board_at_helm(ship)`, `_wire_ship(ship)`, `aboard_changed` | `aboard` is **your ship**: the one you are in, or the one you came from while you are in a base (its helm, warp and sensors are still yours); `board(ship)` makes it `aboard` and `home`, returning early only when it is both already; F8's hop; everything one ship needs from the game |
| flight scene `home`, `board_base(base, force)`, `home_changed(home)` | `home` is **where you are**, a `GridHome`: your ship, the base you are in, or the one your suit is tied to on a spacewalk. `board_base` makes a base `home` (its interior shown, its hull your own, no ship's), points `grasp.world_root` at its items and the origin's focus at it (or at you in the suit); `aboard` does not change |
| `Fleet.aboard` (a Callable) | the flight scene answers `aboard if home == aboard else null`: **null while you are in a base**, so your ship may sleep past 20 km. `Fleet.remove` no longer refuses your ship then (F6 Delete still skips `aboard` itself) |
| `GridHome.own`, `set_own(on)` (on `Ship` and `Base`) | the own render layer and the interior shown, for `home` only (the ship aboard, or the base you are in); re-applied after every rebuild |
| `GridHome.livery`, `_apply_livery()` | each home's own copy of `HULL_LIVERY_MATERIAL`, swapped onto every piece painted with the shared one after each rebuild; `_process` pushes its hull's `hull_inverse` into it |
| `Ship.pilot`, `seat`, `motion`, `chase_camera`, `canopy_camera`, `canopy_overlay`, `helm_cell()`, `airlock_crossed` | |
| `CameraDirector.bind(ship)`, `seat_ship()`, `stand_now()`, `ship_of(node)` | |
| `PilotControls.bind_director(d)`, `PilotSeat.director`, `Avatar.move_aboard(interior, pose)` | |
| `SuitTie.choose`, `gap`, `SWITCH_MARGIN` 10 m, `REACH` 500 m, `EVERY` 0.25 s, `bases`, `tied(home)` | your suit belongs to the nearest **home**: every awake ship not still arriving (`fleet.arriving`) and every awake base not unfolding; `tied` hands the flight scene a ship (`board`) or a base (`board_base`) |
| `CanopyPortal.sync` | with no viewer inside, the canopy camera rests at the helm's eye on the hull |
| Save format 2 | `"ships"` (each `Ship.to_dict` + `"name"`), `"aboard"`, `"fleet"`; format 1 migrates. The save file is shared by every checkout of the project, so playing a format-2 branch makes `main` (format 1) refuse it |

**Measured** (2026-10-02, the owner's box, 1280 × 720): seated 60 m off a rock's night side, both
light groups on, **130 fps with one ship and 130 with a second 300 m off**; `main` gave the same
130 that day. The probe prints `fleet   2 ships, aboard Ship2, own layer ok, asleep 0`;
`test/probes/fleet_play.gd` spawns its second ship through the F6 panel, then plays F8, a cycle
out, the crossing and a cycle in, and prints `play    ALL OK`.

## Bases (`docs/superpowers/specs/2026-09-26-habitat-modules-design.md`, §19 *As built*)

A base is a grid that never flies: modules planted on a big rock from packages made at the
quantum machine, built by the same builders and airlock code as a ship. Everything under
`src/habitat/` unless stated.

**`GridHome`** (`src/ship/grid_home.gd`, `extends Node3D`): what a ship and a base share. `Ship`
and `Base` both extend it; `Airlock`, the avatar's `hull` and boarding take a `GridHome`.

- **Moved out of `Ship`** (Task 2, no change to the ship): the signal `airlock_crossed`; the
  constants `INTERIOR_WORLD_BASE` (0, −5000, 0), `SLOT_SPACING` 2000 m, `RESEAT_TOLERANCE`,
  `WAKE_ROOM`, `HULL_LIVERY_MATERIAL`, `CANOPY_SHADER`, `OWN_ONLY`; `interior_slot`,
  `outside_path`, `grid`, `outside`, `catalog`, `item_catalog`, `items`, `airlocks`, `quantum`,
  `own`, `livery`; `_process` (the livery's `hull_inverse` push); `_make_canopy_material`,
  `_apply_livery`, `interior_slot_origin`, `set_own`, `_apply_own`, `wake_spots`,
  `_bind_airlocks`, `_stowed_items`, `_reseat`, `_stock`, `restore_item`. New: `_setup_home()`
  (slot, outside, catalogues, the `Items` and `Airlocks` holders), `is_warping()` (false; a
  ship's says whether its warp spins), `home_busy()` (airlocks, the quantum plant, a bolt in
  flight), `items_to_dict()`.
- **The four nodes a home must have**, by these names: `Exterior` (a `RigidBody3D`) with
  `Exterior/ExteriorBuilder` under it, and `Interior` (a `Node3D`) with
  `Interior/InteriorBuilder` under it. A subclass calls `_setup_home()` first in its own
  `_ready`; `GridHome` has no `_ready`. `_make_canopy_material` returns early without a `Canopy`
  node, so a home without one is fine.

**`InteriorSlots`** (`src/ship/interior_slots.gd`): one pool for ships and bases. `MAX` 16 (slot
15 is 30 km out, where a float still holds about 2 mm); `claim()` the lowest free (−1 when full),
`take(slot)` (the starter's 0), `release`, `is_held`, `free_count`. `Fleet.slots` owns it and the
flight scene hands the same one to `Bases.slots`. A ship asleep keeps its slot; a base asleep
gives its slot back.

**`Base`** (`base.gd`, `extends GridHome`), made in code by `Base.make(site, slot, outside_path,
unfolding)`, never from a `.tscn`:

- its exterior is a frozen static `RigidBody3D` (layer 1, mask 0, zero gravity) in
  `Universe.EXTERIOR_SPACE` and `AsteroidStream.SPACE_ANCHOR`, with meta `&"base"`; a `Canopy`
  SubViewport (`UPDATE_DISABLED`) and `CanopyPortal` so its portholes show the outside;
- its `QuantumPlant` starts empty (`start_fraction` 0) and makes nothing (`can_make` false);
  its capacity is its blocks': 400 for a hub's `quantum_cell`, +1,000 for each store's
  `quantum_tank`;
- `place(frame)` stands base cell (0, 0, 0)'s centre at `frame` (y the base's up);
  `rebuild()` builds hull, interior, airlocks, legs and the shell from the site, leaving out a
  module still unfolding, keeping the store, the airlocks and every item; it **hides the box
  skin** (`ExteriorBuilder.skin()`) and has `BaseExterior` build the drum shell over the same
  colliders; then `_place_link`;
- `begin_unfold(i)`, `tick_unfold(dt)` (the show, then `stamp(i)` as the legs land, then at the
  end `rebuild()`, a drill's `credited_at` reset to now, and `unfolded(i)`), `unfolding`,
  `unfold_left`;
- `clock` (play time), `credit_drills()` every `CREDIT_EVERY` 5 s, `hum()` every `HUM_EVERY` 3 s
  (the drill's vibration, and the `Grind` loop heard inside while it is `own`);
- `busy()` (`"unfolding"` or `home_busy()`), `capture()` (store, airlocks, items into the site),
  `restore_inside()` (back, then the drills credited for the time it slept);
- `link`: the hub's `LinkPanel`, rebuilt with the interior.

**`Bases`** (`bases.gd`, a node of the flight scene, group `Bases.GROUP`): every base is a
`BaseSite` always and a `Base` node only while awake. `plant(kind, r, surface)` founds a base
(a hub on bare ground; named `Base1`, `Base2`..., `next_number` never reused) or joins the
ground's base; `on(site_id)`, `frame_of(site)`, `nearest(p)`, `named`, `site_named`, `awake()`,
`sites()`, `wake(id)`, `sleep(id)`, `check_sleep()` every `CHECK_EVERY` 1 s: a base sleeps past
`HabitatValues.SLEEP_AT` (20 km) of the universe's focus when calm and not yours (`inside`),
wakes inside `WAKE_AT` (18 km) in the current `system`; a base that cannot get a slot stays
asleep and tries again next check. `quiet(site_id, p)` for the herds; `busy()`, `to_dict()`
(`{"next", "sites"}`), `from_dict(d)`. The flight scene sets `home`, `outside`, `universe`,
`slots`, `clock` (play time), `inside` (`home as Base`) and `ship_near` (`fleet.nearest`).

**`BaseSite`** (`base_site.gd`): `id`, `system`, `at` (`UniversePoint`), `turn`, `rock`,
`site_id`, `modules` (`{kind, cell, turns, legs, drill}`), `store`, `airlocks`, `items`;
`add`, `remove`, `cells_of`, `occupied`, `grid()`, `centre_of`, `hubs`, `drills`, `to_dict`,
`from_dict`.

**`BaseValidator.validate(site, catalog)`**: the ship validator's structural rules, none of its
flight ones, each module on its own until corridors:

| Code | Broken when |
|---|---|
| `HAS_HUB` | the base has no hub |
| `MODULE_CONNECTED` | a module's cells are in pieces |
| `APART` | two modules touch face to face (they would merge interiors) |
| `AIRLOCK_HATCH` | a hub's airlock has not exactly one horizontal face onto open space |
| `REACHABLE` | a walkable cell of a hub can't be reached on foot from its airlock |

**`ModuleCatalog`** (`module_catalog.gd`, modules in code, not `.tres`; orientation 0 faces −z, 4
faces +z; storey 0 is the floor, storey 1 the roof):

| Module | Size (x, storeys, z) | Blocks | Package |
|---|---|---|---|
| `hub` | 3 × 2 × 2 | storey 0: `quantum_machine` (o 4), `deck`, `quantum_core` (o 4) at the back; `deck`, `airlock`, `deck` at the front (the airlock opens out of +z). Storey 1: `hull`, `grav_plating`, `quantum_cell` (over the core), then three `hull` | `hub_package` (800 QE) |
| `drill` | 1 × 2 × 2 | `deck`, `deck`; `grav_plating`, `hull` | `drill_package` |
| `store` | 1 × 3 × 1 | `deck`; `grav_plating`; `quantum_tank` (its body is 6 m tall) | `store_package` |

`ModuleDefinition.turned(turns)`, `turned_size`, `turn_cell` ((x, z) → (z, w−1−x) a quarter
turn, matching `Basis(UP, PI/2 × turns)`), `turn_orientation`, `floor_cells`.
`InteriorPalette.MODULE_COLOURS`: hub `SKY`, drill `COPPER`, store `LAVENDER` (the shell's band).

**`HabitatValues`** (every number of the spec, and nowhere else):

| Group | Constants |
|---|---|
| Planting | `PLANT_REACH` 8 m, `LEG_MIN` 0.3, `LEG_MAX` 2.5, `LEG_SPARE` 0.4, `MAX_TILT` 25°, `FROM_BASE` 24 m, `FROM_SHIP` 20 m, `FIT_EVERY` 0.1 s, `CAST_SPARE` 4 m |
| Unfolding, s | `FLY` 0.6, `SETTLE` 0.4, `LEGS` 1.0, `WALLS` 2.0, `LIGHTS` 1.5; `UNFOLD` 5.5 |
| Stores | `HUB_STORE` 400, `STORE_ADDS` 1000 |
| The link | `LINK_REACH` 1000 m, `LINK_STEP` 50 QE a press, `LINK_RATE` 100 QE/s held (unused: press only) |
| The drill | `DRILL_PERIOD` 10 s, `RICHNESS_MIN` 0.5, `RICHNESS_MAX` 3.0, `VEIN_FACTOR` 2.0, `SURVEY` 60 s, `CREDIT_EVERY` 5 s |
| Skitters | `STAMP_STRENGTH` 1.0, `STAMP_RADIUS` 60 m, `HUM_STRENGTH` 0.2, `HUM_RADIUS` 80 m, `HUM_EVERY` 3 s, `QUIET_AFTER` 600 s, `QUIET_RADIUS` 80 m |
| Sleeping | `SLEEP_AT` 20 km, `WAKE_AT` 18 km (as ships) |

**Planting** (`planting.gd`, pure): `Planting.fit(surface, module, aim, facing, turns, site,
frame, ship_gap, slots_free) -> Result` (`fit`, `frame`, `cell`, `turns`, `body`, `size`, `legs`,
`feet`). A new hub founds a frame (the ground's up, turned to face you); anything else snaps to
its base's grid at the lowest storey whose legs reach. Fits: `OK`, `NO_GROUND`, `TOO_STEEP`,
`LEGS_CANT_REACH`, `BLOCKED`, `TOO_FAR`, `HUB_FIRST`, `NEAR_SHIP`, `NO_ROOM`;
`Planting.prompt(r, module)`. `PlantSurface` is the ground's contract; `RockSurface` the big
rock's (`cast`, `up_at`, `blocked` with `_buried`, `site_id`, `rock`, `ore`).
**`PackageUse`** (the packages' `ItemUse`): on a spacewalk, aimed within `PLANT_REACH`, a
`PackageGhost` (green or coral, no shadow) re-fitted every `FIT_EVERY`; R (`turn_module`) turns
it; use plants it and the package is consumed deferred.

**`BaseExterior`** (`base_exterior.gd`, on the own-hull layer like a ship's skin): per module a
drum shell (ends bulged `END_BULGE` 0.4 m into arcs, `SHELL_BEVEL` 0.3 m roof and floor rims,
ribs, the module's colour band, portholes where the layout has round windows, the hatch face
left open), four sleeved legs with pads, and the unfold show (`unfold(i, t, site, livery)`).
**`ExteriorBuilder.skin()`** returns the skin node (`HullDressing`'s), which a base hides.

**`LinkPanel`** (`link_panel.gd`): a pedestal in the hub's deck cell beside the airlock, its back
to the front wall (`FROM_CENTRE` 0.65 m from the cell's centre), facing into the room, turned
with the hub. A screen (*SHIP 400 · BASE 32*, then *DRILL 1 · ORE 2.8×* per drill, or *NO
LINK*) with its lamp lit while linked, and two buttons: ◀ `to_ship` on the left, ▶ `to_base` on
the right, `LINK_STEP` a press. `QuantumLink.move(from, to, n)` (lossless, never past what
`from` holds or `to` has room for) and `in_reach(base, hull)`. **`DrillYield`**: `fresh(ore,
now)`, `rate`, `surveyed`, `gauge` (*SURVEYING*, then *VEIN* or *ORE* and the richness),
`credit(drill, now, store)`.

**Saving:** save format 3: `"bases"` (`Bases.to_dict`) and `"home"` (`{"base": name}` when you
are in one). A load that starts the world over drops the bases, as it drops strays.

**The probe:** `test/probes/base_probe.gd` (windowed, like the ship probe) plays it all: make,
carry, ghosts, plant, unfold, in through the airlock, a drill and a store beside the hub, the
ship 25 km off until the base sleeps and back after 90 s, the link pressed both ways through the
Interactor. 39 checks, 0 fails on 2026-10-09; GTX 960, 1280 × 720: inside the hub 135 fps,
outside the hub 291, three modules in view 281.

## The ship library and the rules (`docs/superpowers/specs/2026-10-02-ship-library-design.md`)

**A ship file**, `who-knows/data/ships/<id>.json`, named for its id, with `<id>.md` beside it
holding the reasoning:

    {
    	"id": "starter",
    	"name": "Starter shuttle",
    	"description": "One line.",
    	"format": 1,
    	"cells": [
    		[-3, 0, 1, "hull", 0],
    		...
    	]
    }

Rows are `[x, y, z, block, orientation]`, sorted by x, y, z, one per line; no damage; `y` any
storey. A load error names the file and row: bad JSON, a newer format, a row that is not five
values (whole numbers, a block name, orientation 0–23), two rows in one cell, an id that is not the
file's name.

| `ShipLibrary` (`src/ship/ship_library.gd`) | |
|---|---|
| `load_from_dir(path := "res://data/ships")`, `errors` | every `*.json`; broken files are in `errors` and left out |
| `read(path)` | one file: `{id, name, description, grid}` or `{error}` |
| `ids()`, `has`, `name_of`, `description_of`, `grid(id)` | sorted, the starter first; a fresh intact grid each call |
| `write(path, id, name, description, grid)`, `rows_text(grid)` | the one-row-per-line form; the starter's pin hashes `rows_text` |
| `STARTER`, `FORMAT`, `DIR` | `&"starter"`, 1, `res://data/ships` |

The flight scene's `library` is loaded first in `_ready`; `_starter_grid()` reads it, loading it
itself on a bare `flight_test.gd`.

**`ShipRules.check(grid, catalog)`** → `{rules, notes}`, each `{code, text, cell}` (`cell` a
`Vector3i` or null). A library ship breaks no rule:

| Code | Broken when |
|---|---|
| `UNKNOWN_BLOCK` | a block id is not in `data/blocks` (nothing else is checked) |
| `VALIDATOR` | `ShipValidator.validate` reports anything, warnings too |
| `POWER_MARGIN` | power made ≤ drawn × 1.1 |
| `CANNOT_THRUST`, `CANNOT_BRAKE` | no forward, or no reverse, thrust |
| `NO_AUTHORITY` | no pitch, yaw or roll authority |
| `UNBALANCED` | a full burn's imbalance ≥ 5% of an axis's authority |
| `CRIPPLED` | crippled as built |
| `NO_HELM` | no `pilot_seat` looks straight at a canopy (a pod), and no `helm` has a canopy face straight ahead (a bridge) |
| `TWO_HELMS` | more than one flying seat (`pilot_seat` or `helm`) |
| `NO_STAND` | none of the cells behind and beside the helm, or a captain's chair or crew station, is open floor (`ShipRules.stand_cell`) |
| `SEAT_FACES_WALL` | a captain's chair or crew station faces a solid block or wall, not open floor or glass |
| `DAIS_BLOCKED` | a captain's chair has no open floor behind its ramp |
| `UNREACHABLE` | a captain's chair or crew station cannot be walked to from an airlock |
| `NO_AIRLOCK` | no airlock cycles with a way through its inner hatch |
| `CUT_OFF` | a walkable cell (not a fixture or the airlock), or an airlock's inner cell, can't be reached on foot from where you stand up; another storey says "ladders don't climb yet" |
| `WINDOW_UNMATCHED` | an inside window has no place outside (`HullLayout.unmatched`) |
| `DROID` | 12+ walkable cells and no dock, or a job the droid can't reach from it |
| `NO_PIECES` | a hull section has no plating or fairing outside the shell to lose |
| `TURRET_BURIED` | a turret's mount face does not open onto an empty cell |
| `TWO_WEAPONS_STATIONS` | more than one `weapons_station` |
| `NOT_BOARDABLE` | an airlock's outer hatch has no way up on a world: `AirlockAlcove.way_up_for(ramp_plan(...))` is `NONE`, because it faces up or down or its ramp's path runs through a block (`ShipRules.boarding_finding`; the text is `ramp_words`'). Cell: the airlock |
| `FEW_LEGS` | `LandingLegs.plan` places fewer than `ShipRules.LEGS_WANTED` (4) legs. No cell |

Notes, never failing: `RCS_BLOCKED` (per block; the starter has 6), `FEEL`, `SIZE`, `TURRETS` (the count and each turret's sky clear, `3 turrets, sky clear: (0, 2, 0) 100%, ...`) and `TURRET_BLIND` (a turret whose `SkyMap` is under `WeaponValues.BLIND_BELOW` 25% clear: mount it where it can see; it warns, it never fails).

**`ship_check.gd`** (beside the probe): `<godot> --headless --path who-knows --script
<abs>/ship_check.gd -- <abs or res:// path>.json`. Prints `rules   N broken`, each `<--   CODE text
at (x, y, z)`, then `note` lines; exits 0 with none broken, 1 otherwise or on a `load` error. About
2 s.

**The F6 panel** (`src/ui/spawn_panel.gd`; the flight scene's `spawn_from_library(id)` and
`remove_nearest_spawned()`): 1–9 spawn that library ship 200 m ahead of where you will be in
1.5 s, facing you (`SpawnSpot`: 45° steps round rocks, `WarpPlan.rock_near`, ships 60 m clear and
the next 30 s of your path 60 m clear, then 400 m; in a world's well each spot is first lifted to `GROUND_CLEAR` 10 m plus the ship's reach, `Ship.anchor_radius_of(grid)`, over the highest ground within that reach, `SpawnSpot.clear_of_ground`; a hostile's spot too); Delete removes the nearest spawned ship but yours. Refusals: `WARP ENGAGED`,
`A SHIP IS ARRIVING`, `THE FLEET IS FULL`, `NO CLEAR SPOT NEAR` (within 300 m of a big rock there is
none), `NO SPAWNED SHIP`, `YOU ARE ABOARD IT`. A spawned ship's `launch_blueprint.ship_name` is its
library name, kept through saves.

**`WarpArrival.play(hull, at, end_velocity := ZERO, along := ZERO)`** (`src/flight/warp_arrival.gd`):
1.5 s in from 2 km back along `along` (its nose when ZERO), distance `(1 − t)³`, nose first, turning
to face as `at` does over the last 0.5 s (`SWING`); a 3 m wake and a flash 1.0–1.6 × the hull's
shown bounds in `SpacePalette.WARP`; ghosted (frozen kinematic, layer and mask 0) until it stops,
then `arrived`. A spawn comes in along `SpawnSpot.arrival_line`, 60° off the line to you, so its
wake crosses your view. `WarpArrival.of(hull)` is the arrival still flying in; meanwhile
`Fleet.arriving(ship)` is true: F8, Delete and the suit skip it, it never sleeps, its flight
computer rests, and `Fleet.busy()` holds the save (`"a ship arriving"`). Anything that sets a
hull's layer, mask or freeze must check this as it does `warp.travelling()`. It costs about 4 fps
in the worst view (137 → 131); `test/probes/arrival_render.gd` renders it from the seat, the chase
view and side-on.

**Shift+1–9 on the F6 panel** spawn that ship as a hostile (`SpawnPanel.hostile_asked`,
`FlightTest.spawn_hostile(id)`): `PilotValues.SPAWN_RANGE` 3 km off, 30° off your nose, then the
other side, 60° and 90°, clear of rocks and hulls, facing you, at rest, with no `WarpArrival`; a
skill from `SPAWN_SKILL` 0.2–0.8, style AUTO, engaging you. It shares the refusals above.

## Deck plans (`ShipPlan`, `ship_plan.gd`)

`ShipPlan.parse(text, catalog, file) -> {id, name, description, grid, notes} | {error}` and
`ShipPlan.to_text(id, name, description, grid) -> String`, exact both ways
(`docs/superpowers/specs/2026-10-09-ship-designer-design.md` §4). An error is
`<file>:<line>:<column>: <what>`. The token table is `ShipPlan.BASE` (the `designing-a-ship` skill
prints it): a block's base token, then its orientation unless 0; rcs pushes are arrows (`R<`, `R>`,
`R^`, `Rv`, `Rb`). `ShipLibrary.resolve(what)` reads a library id or a ship file.
`ShipRules.MOST_BLOCKS` is 400 (`TOO_BIG`). `flight_test.gd`'s `starter_ship` starts you aboard any
ship, saving off; `ProbeArgs` reads `--ship` for the probe and `arrival_render.gd`.

| Command | |
|---|---|
| `ship_plan.gd -- to-plan <id or ship .json> <out.plan>` | print a ship as a plan |
| `ship_plan.gd -- to-json <plan> <out\<id>.json>` | a plan to a ship file, refusing with line:column |
| `ship_probe.gd -- <out dir> --ship <id or ship .json>` | the probe on that ship |
| `arrival_render.gd -- <out dir> --ship <id>` | that library ship arriving |

**Measured at the limit** (`test/fixtures/size/big.json`, 400 blocks, 351 t, a stretched starter
with a second quantum core; `test_big_ship.gd`): rules 0.3 s, a spawn 1.2 s (accepted, guard 3 s),
a save 42 KB; probe fps 286 standing, 138 seated, 133 seated with both light groups, **121 seated
by a rock with both** (the starter 130), 208 and 221 in the chase views, 122 with a second ship
300 m off. At 600 blocks it was 116 and 109, which is why the limit is 400.

## Seats and bridges (`docs/superpowers/specs/2026-10-09-ship-bridge-design.md`)

- **Seats:** `Seat` (`src/avatar/seat.gd`) holds the eye, `STAND_SPOTS` and `stand_spots()`, the
  prompt and `sat`/`stood`; `PilotSeat` (`flies = true`, `$Interior/PilotSeat` in `ship.tscn`),
  `CaptainChair` (its own `DAIS_STAND_SPOTS`, down on the floor past the ramp) and `CrewStation`.
  A seat that does not fly has a `job: SeatJob`: empty on a `crew_station`, a `WeaponsJob` on a `WeaponsStation` (below); damage control is later.
- **The ship's seats:** `Ship.seats()` (the flying seat first) and `seat_at(cell)`; the chairs and
  stations are built by `_place_seat()` with every rebuild (`Seat.build`), named `Seat_x_y_z`.
- **Sitting:** `CameraDirector.sit(seat)` / `sit_now(seat)` take any seat; only one that flies
  emits `piloting_changed` and gives `PilotControls` the stick. At the others the mouse looks round
  (`look()`, ±100° yaw, ±60° pitch), V and C do nothing, F stands you up, and the HUD is the
  walking HUD. `seat()` is the seat you sit in; `piloting()` true only at the helm.
- **The save:** the avatar part's `seat` is the cell you sit in; a seat that is gone on loading
  seats you at the helm. `flight_test.keep_saving` lets a test save aboard a `starter_ship`.
- **The layout:** `InteriorLayout.HELM_IDS` (`POD_HELM` `pilot_seat`, `BRIDGE_HELM` `helm`),
  `SEAT_IDS`; the chairs and stations are `QUIET_FIXTURES`. A ship with a `helm` has every
  `canopy_groups()` record `band`: one pane per canopy face, `BAND_SILL` 0.85 to `BAND_TOP` 2.3 m,
  `BAND_GLASS_WIDTH` across, half a post at each edge so neighbours share one; the hull matches
  each with a window; the lights panel stands on the helm desk (`helm_panel_frame()`).
- **The dais:** `DAIS_HEIGHT` 0.25, `DAIS_RAMP` 0.5 (27°: the avatar climbs 45° but no steps),
  the chair `CAPTAIN_FORWARD` 0.25 forward on the flat; rails on the front and flanks, colliders
  for platform, ramp and rails (`InteriorProps.captain_dais`).
- **The bridge fixture:** `test/fixtures/bridge/bridge.json` (127 blocks): glass across the bow and
  down both sides, the helm and two stations in the front row, an open row, the captain's chair,
  the two quantum cores and the machine. Probed: 125 fps in the worst view (the starter 129).
- **The probe** sits in every seat (`seats` line; a `seat` line each, with where you stood and the
  nearest npc), renders `probe_seat_<cell>.png` (and `_left` at a seat that does not fly) and
  `probe_bridge_from_dais.png`. At a weapons station with a heavy turret the seat render is the gun
  camera, and `probe_seat_<cell>_board.png` is the board from the seat's eye (the job is
  released, its sight hidden, and the eye looks down at the console); at that station the
  `_left` render is then the console seen from its side, not the gun camera.

## Beds and sleep (`docs/superpowers/specs/2026-12-13-day-night-design.md` §4, §5)

- **The bed:** `Bed` (`src/avatar/bed.gd`), a `StaticBody3D` in group `interactable`, layer 2. Its frame origin is the
  middle of the mattress top, its length along x; `BOX_SIZE` (1.9, 0.7, 0.9), `BOX_AT` (0, -0.19, 0), so the
  Interactor's ray finds it above the bunk's solid collider. `Bed.build(frame, name)` makes one. Three callables are
  set by `flight_test._wire_bed` (a `node_added` hook): `world_id_of`, `hostile_near`, `under_attack`; and `clock`
  (the `WorldClock`). `prompt_text()` is "Sleep" or the refusal.
- **Ship bunks:** `InteriorDressing` leaves a `Bunk_<x>_<y>_<z>_<n>` `Node3D` at each mattress top
  (`InteriorProps.BUNK_MATTRESS_TOP`) under `Dressing`; `InteriorBuilder.dressing_markers(prefix)` reads them;
  `Ship._place_beds()` keeps a `Bed_<same name>` per marker (moved, not rebuilt) and frees stale ones;
  `Ship.beds()` lists them. `test_ship_beds.gd` (4 tests).
- **Rules:** refused when a hostile (`NpcSpecies.hostile_to_player`, not down) is within `HOSTILE_RANGE` 40 m, while
  `kerzental_state.attack` and the bed is in Kerzental's place node, and while downed.
- **The sleep:** `Sleeper` (`src/world/sleeper.gd`), a state machine on `Downed`'s timing: `FADE_OUT` 1.5 s,
  `BLACK` 3.0 s, `FADE_IN` 1.0 s; at the black step it advances the clock once (`SLEEP_SPAN` one third of the day,
  8 game hours) and heals `max * slept / span`; `woke(event)` is emitted entering the wake. `Avatar.begin_sleep(clock,
  world_id)`, `Avatar.sleeper`, `busy()` says "asleep"; `HurtEdge.darkness()` is the larger of downed and sleeping.
- **Events:** `SleepEvents.register(provider)`, `Callable(world_id, from, to) -> {at, what, data}`; the earliest `at`
  inside the span wins, ties go to the first registered, out-of-span answers are ignored; asked only for worlds with a clock.
- **The Gasthof:** `bed_<n>` empties in `tools/blender/kerzental_rooms.py` (one per guest room: a, b, c);
  `KerzentalRooms.put` builds a `Bed` at each, `KerzentalRooms.beds(room)`, reachable only while the room is awake.
- **Probe:** `test/probes/sleep_play.gd` (a ship bunk whole and woken at +100 s, the Gasthof bed refused under attack
  and taken restored; clock +400 s, health, darkness, walking again).

## Saving (`docs/superpowers/specs/2026-09-26-saving-design.md`)

One autosaved game at `user://save/game.json`, JSON, written only when `SaveGate` says it is calm.
What a ship contributes:

| API | Does |
|---|---|
| `Ship.to_dict(universe)` | layout (`ShipBlueprint.to_dict`), hull place and motion (during a warp, the drop-out point, moving in), `side`, `FlightComputer.to_dict`, `QuantumStore.to_dict`, `WarpDrive.to_dict` (the chart), each `Airlock.to_dict`, `ShipLights.to_dict` (`lights`), `FireControl.to_dict` (`weapons`: orders and the list; ids that no longer exist are dropped on load), `ShipPilot.to_dict` (`pilot`), `damage`, every item aboard (`Item.to_dict`) |
| `Ship.layout_of(d)` → `ShipGrid` | the grid a save was built from |
| `Ship.set_grid(grid, false)` | builds without stocking the shelves: a loaded game brings its own items |
| `Ship.restore_hull(d, universe)` / `restore_aboard(d)` / `restore_item(d)` | puts it all back; an item whose stow point is gone comes loose |
| `Ship.busy()` | why a save must wait: hull struck (`STRUCK_CALM` 5 s), airlock cycling, machine working, charging suit, bolt in flight |
| `flight_test.gd` `save_enabled`, `save_path` | set before `add_child`; saving is off under `--headless` |

A save stores the ship's **layout**, so a resumed game keeps the ship it saved: saves made before
the ship exterior keep the flat starter, and only a new game gets the reshaped one (no migration,
2026-09-28).

Saved places outside are `UniversePoint`s (`SaveCodec.upoint`). The world's start comes from
`AsteroidRecipe.find_start()` again, so keep it a pure function of the seed.

## Damage (`docs/superpowers/specs/2026-10-03-ship-damage-sections-design.md`)

A ship takes damage as **six hull sections and four components** (`ShipDamage`, `Ship.damage`).
They are the truth; each block's `damage` in the grid is their view, written by
`Ship._apply_view()` after every change.

| API | Does |
|---|---|
| `ShipDamage.build(launch_layout, catalog, held)` | the model, from the launch layout (so it never changes as pieces come and go). Sections: the z span in thirds, bow and then stern taking a row that does not divide; port x < centre, starboard x > centre; a centre-line block is in **both** of its third. Components: `engines` (every `thruster`, as one), `quantum_core`, `computer`, `cockpit` (`pilot_seat` + every `canopy`); everything else is a hull block |
| `section_hp`, `section_damage`, `health(id)`, `hull_whole()` | a section's hp is its blocks' (a centre-line block half each side); health 1 → 0; HULL % is hp-weighted |
| `component_hp`, `component_damage`, `component_health`, `component_stage(id)` | hp is its blocks', at least `COMPONENT_HP_MIN` (computer and cockpit 300); damaged under half, wrecked at 0. A component's blocks are never knocked off |
| `hit(coord, amount, side_x)` | to the block's component, else its section; a centre-line hit to the side `side_x` says (< 0 port), half each at 0. A section at 0 passes what it cannot take to its neighbours (`NEIGHBOURS`, along and across) still standing, split between them, and on outward; a component stays capped at its hp and passes nothing on |
| `chip(coord, side_x := 0.0)`, `chipped` | a hit of `HitFeel.CHIP_FROM` 100 hp or more knocks the section's next piece off at any health. `lost_count` is min(pieces, by health + chipped); `repair_section` zeroes a section's chips once its health is back over `BREAK_BELOW`; saved in `to_dict()["chipped"]` |
| `repair_section(id, share)`, `repair_component(id, hp)`, `part_of(coord, side_x)`, `label(part)` | the torch's side |
| `shown_damage(coord)` | a component's blocks its share; a hull block its section's share × (`SHELTERED` 0.6 + `EXPOSED` 1.8 × exposure), exposure from open faces with `PATCHY` 0.3 of it chance, so a section scorches in patches, worst at its edges |
| `pieces[id]`, `lost()`, `lost_count(id)`, `BREAK_BELOW` 0.5 | the pieces that break away: `STRUCTURE` blocks (plating, fairings) outside the shell whose loss with all the others cuts nothing off, most exposed first. Below half health a section loses them in that order, all at 0; welded up they come back in reverse |
| `ShipDamage.degrades(block_id)` | only a component's blocks lose function in `ShipStats`: hull damage is looks and pieces, so RCS, cells and rooms always work |
| `ShipDamage.cabin_level(hull)` | 0 over 50% HULL, 1 to 20% (scorched, `DamageShow.CABIN_SPITS` 3), 2 under (charred, 8 spits, every ceiling light flickers) |
| `to_dict()`, `from_dict(d)`, `infer(grid)` | saved as the ship's `"damage"`; `set_grid` infers it from the grid's block damage first (a save from before sections), then `restore_aboard` takes the saved one |
| `Ship.take_damage(cell, hp)`, `take_damage_many(hits, sides)` | route through the model, then `_apply_view()`: stages via `block_staged`, pieces removed and put back in one `ShipGrid.replace_many` (one rebuild); returns what went |
| `Ship.part_hit(collider, shape, at, normal)`, `repair_section`, `repair_component`, `part_label(part)`, `missing_cell_along` | the torch: a section only from outside, `RepairTorch.SECTION_RATE` 4% a second (25 s a whole section); from inside *HULL 45% · WELD FROM OUTSIDE*; a component where it is at 25 hp/s. It uses nothing up (no scrap, since 2026-10-03). A hole is a piece of its section |
| `BlockDamage.stage_at`, `stage_of`, `output_of`, `cut_off`, `KEEP` | stages by a block's share of its hp (`INTACT` < 0.5, `DAMAGED` < 1.0, `WRECKED` < 1.5); `apply_many`/`repair`/`rebuild` remain for the pure tests but the ship no longer calls them |
| `Ship.inner_cells`, `Ship.inner_of(layout, catalog)` | the cabin's shell: never a piece, so the cabin keeps its shape |
| `Ship._cabin_level`, `InteriorBuilder.hull_wear`, `hull_flicker`, `wear_at`, `flicker_at` | the cabin by HULL %, set before each rebuild; a face onto a component's block (the core, the computer, the helm) shows that component's own stage. Crossing 50% or 20% queues one interior rebuild |
| `DamageShow.stage`, `cabin(level, walls)`, `lost(coords)`, `spitting()`, `spitting_inside()` | a damaged hull block spits from its face onto space; `CABIN_SPITS` of the shell's walls spit into the cabin; a lost piece bursts (world-space, 2 s, holds the shift) with chunks in `EXTERIOR_SPACE`. Spits are in their parent's frame, never in `Universe.HOLDS_SHIFT`; a spark is a 1.5 × 5 cm box living 0.3 s |
| `ExteriorBuilder.set_stage(coord, stage)`, `stage_colour`, `instance_colour`, `skin_spans` | a cell's skin multiplied by `HullPalette.UNHURT` / `SCORCH` / `CHAR`, in place (~1.5 ms a frame of changes) |
| `InteriorKit.wear` (`WEAR_MIX` 0, 0.5, 0.7), `InteriorKit.flicker`, `LightFlicker` | the dressing leans toward `InteriorPalette.SCORCH` / `CHAR`; a flickering ceiling light sits at `DIM` 0.1 with a ragged burst at full every `CYCLE` 3 s, ~93% of the time dim |
| `WarpDrive.computer`, `spool_time()`, `DAMAGED_SPOOL` 20 s; `WarpPlan.Status.OFFLINE` | a damaged computer spools a warp 20 s (its sound at half pitch); a wrecked one refuses: *WARP · COMPUTER OFFLINE* |
| `ShipComputer.offline()`, `_glitch` | wrecked: screens and holo dark, every button *Offline*; damaged: the screen jumps to a scrambled page for 0.15 s every 1–3 s |
| `FlightComputer.assist_strength`, `assist_allowed`, `assist_wanted`, `WRECKED_DAMPING`; `CanopyCracks.level`; `VehicleTelemetry.hud_flicker` | a damaged cockpit: the assist chases at half its gain, a few cracks over the canopy view; wrecked: assist off and refused (a centred axis still damps its spin at `WRECKED_DAMPING` 0.5 of the gain), more cracks, the HUD dims in bursts (`HudRoot._flicker`); mended, the assist comes back on if the pilot had it on. Never stranded |
| `StatusPage.damage_line(ctx)` | *HULL 64% · ENGINES DAMAGED* (a wreck before a damaged one), or *ALL SYSTEMS OK* |
| `ShipStats.intact_forward`, `intact_torque`, `crippled`, `crippled_reason` | crippled below 25% of intact forward thrust or any turning axis, or with no working `quantum_core`: wrecked engines or core |
| `ShipCells.hull_cell`, `interior_cell`, `interior_cell_at` | which block a hit lands on |
| `ShipDamage.turret_part(coord)`, `is_turret_part`, `turret_labels` | each turret is its own component, id `&"turret:<x>,<y>,<z>"`, label *TURRET <n>* numbered bow first then port to starboard (one comparator, shared with the turrets' own order), hp its block's (200 light, 400 heavy). Damaged under half: slews at `DAMAGED_SLEW` 0.5, recharges `DAMAGED_RECHARGE` 2 times longer; wrecked: silent, parked; mended from outside with the torch, never knocked off |
| `Ship.crash_damage(knock)` | nothing below `CRASH_FROM` 2 m/s, then `CRASH_K` 5.5 × (knock − 2)² on the struck cell and half on each neighbour, dealt after the physics step |
| `Ship.blocks_lost(coords)`, `plate_shed(item)`, `wake_spots()`, `launch_blueprint` | as before: chunks and a plate from a lost piece; where you wake; the launch layout |

The starter (probe, 2026-11-02): sections port/starboard bow 1,430/1,490 hp with 3 pieces each,
midship 1,925/1,965 with 5, stern 2,760 with 12, 12,330 hp in all (its two turrets took 80 hp and
a piece a side from the midship's figures); engines 750, core 250, computer 300, cockpit
300. Crashes nose on (crash probe): 3 m/s takes the struck bow section and the cockpit to 99%,
5 m/s to 92%, 8 m/s to 67%, no pieces off, not crippled. A section's pieces going at once costs
one full rebuild, ~220 ms (headless, dev Xeon).

On a world, the solid ground round the hull (`WorldSurface`'s chunks on `BodyProxy.LAYER`) is a
crash like any body. The floor that lifts a hull out from under the ground deals nothing.

A `quantum_cell` no longer takes damage of its own, so the store's capacity holds. The store still
keeps up to `QuantumStore.most` if its capacity ever drops; pass the intact figure to
`set_capacity(capacity, intact)`.

## The warp (`docs/superpowers/specs/2026-09-28-warp-design.md`)

`WarpDrive` at `Ship/Warp`, built by `Ship._ready`; `flight_test.gd` binds it
(`warp.bind(system, universe, whereabouts, sensors, stream.recipe, warp_busy)`) and connects
`PilotControls.warp_pressed` (J) to `engage()`.

| Number | Value | Where |
|---|---|---|
| Spool | 10 s; aborts past 10° off the line | `WarpDrive.SPOOL`, `ABORT_ANGLE` |
| Lined up | within 5° | `WarpPlan.ALIGN` |
| Shortest warp | 5 km of travel | `WarpPlan.MIN_TRAVEL` |
| Cost | 40 QE + 1 QE per 12.5 km, rounded up | `WarpPlan.WARP_BASE`, `WARP_M_PER_QE` |
| Travel | 18 s + 1 s per 350 km; 4 s ramps; 120 m/s at both ends | `WarpProfile.BASE_TIME`, `PACE`, `RAMP`, `EDGE_SPEED` |
| Warp limit | a body's well (a cluster's 4 km) + 14 km; a planet's also past its ring; moons are targets too | `SystemRecipe.WARP_CLEAR`, `CLUSTER_RADIUS` |
| Arrival clear of rocks | 300 m of mid and big rocks, 30 m of rubble | `WarpPlan.ROCK_CLEAR` |

| API | Does |
|---|---|
| `chart(id)` / `clear_chart()` | a warp target by id; sets and clears the course with it |
| `check() -> WarpPlan` | status (`READY`, `ALIGN`, `INSIDE`, `BLOCKED`, `NO_QE` ...), cost, drop-out; `plan.text()` is the HUD's line |
| `engage()` | J: starts the spool when `READY`, aborts it while spooling |
| `travelling()`, `is_spinning()`, `velocity()`, `streak()`, `time_left()` | for the flight computer, the core, the dust and the HUD |
| `arrival()` | where a save made mid-warp puts the hull |
| signals `travel_started`, `travel_ended`, `aborted(why)`, `stage_changed` | the flight scene suspends and resumes the rocks, salvage and looks on the first two |

While travelling, `FlightComputer` ignores the pilot and reports the warp's velocity; the hull is
frozen kinematic with layer and mask 0; `QuantumPlant` runs the cores at `&"warp"`.

## Flying near a world (`docs/superpowers/specs/2026-09-30-world-scale-design.md` §5.5, §6)

| What | Value | Where |
|---|---|---|
| Speed limit in a well, assist on | 120 m/s + 1 m/s per 40 m of altitude, at most 1,500 | `FlightComputer.speed_limit`, `LIMIT_PER_M`, `LIMIT_CAP` |
| Low limit near the ground, every world | 70 m/s on or under the surface and up to 50 m over it (`LOW_LIMIT_MPS` 70, `LOW_UNDER` 50); blends by smoothstep to the curve above by 1,000 m (`LOW_BLEND_TO`), so 145 m/s at 1,000 m and 220 m/s at 4,000 m are unchanged. Entry heat's early out is `HEAT_FROM` of 70. Settled at 70 by Task 19's stream probe (WADIS, 30 m, GTX 960): there the ground streams with no detail lag and no pops on every route, and the worst second sits at the 80 fps floor only over the range's spine with assist off: range_off's fps_min read 78.5-82.4 in four full `-- all` runs (79.6, 81.2, 82.4, 78.5) and 85.4-85.7 flown alone, every other route 84.6 or more, canyon 90.9-98.5 (its cost is the surface's main-thread update, not the GPU; the next lever is selection and `_solid_wanted` off the main thread). It was not raised past 70 (the review's ruling); faster flight means more chunk builds and a bigger update | `FlightComputer.LOW_LIMIT_MPS`, `LOW_UNDER`, `LOW_BLEND_TO`, `entry_heat()` |
| Easing at the well's edge | back to 120 m/s over the top tenth | `FlightComputer.LIMIT_EASE` |
| The limit now | what the assist clamps to and the HUD shows (`LIMIT n` whenever it is off 120, up or down) | `FlightComputer.current_limit`, `limit_raised` |
| Where you are | the well and the altitude over its ground; with the well in hand, the altitude, air and up over it in one go (for a per-tick reader, as the blowing sand) | `Whereabouts.well()`, `altitude()`, `over(body)` |
| Boulders (desert world phase 2) | on every world, 0.5–4 m across (skewed small, a third sunk, none over 30°), gathered in clusters; on a desert most on the talus under the mesas and towers. **Solid:** each stone's hull is in its finest chunk's collision, on `BodyProxy.LAYER`, so it is in the solid ground above and a hull, a leg or a stray rests on it. Drawn out to `BOULDER_REACH` 240 m (1.4 m and over) and `SMALL_REACH` 140 m (the rest), each stone fading by the built-in dither; shadows within `BOULDER_SHADOW_REACH` 100 m. Grass (deserts only) is not solid | `GroundCover.BOULDER_SIZE`, `GroundCover.boulder_faces()`, `CoverField.BOULDER_REACH`, `SMALL_REACH`, `BOULDER_SHADOW_REACH` |
| Solid ground round the hull | the finest cells with ground within 64 m of the hull's way over the next second (a capsule: 64 m round where it is and round where its velocity takes it in 1 s, the way cut at `TRAVEL_MAX` 300 m; faster, the 64 m round the hull and the first 300 m of the way still hold), boulders included, worked out half a finest edge wider and further ahead by a tenth of the uncapped way (`LEAD` of `|v|` x 1 s, at most `LEAD_MAX` 100 m, reached from 1 km/s, so at 2 km/s the way worked out is 400 m and lasts ~4 ticks), and again when either end of the way has strayed half an edge from the way worked out (a turn of ~6 deg at 120 m/s); the near-ground gate: when the hull's lowest point (`ANCHOR_RADIUS` under its origin) is within `ARRIVE` (10 m) of the ground or two ticks of falling to it, every wanted key whose ground lies within `ANCHOR_RADIUS + ARRIVE` of the way from it to where it will be in two ticks, in 3D (`TerrainCollider.ground_gap`: to the cell's own rectangle at its highest ground; flown 33 m up the starter builds 4 here, a 30 m hull 12 m up 16), the one under it and the one under "soon" included, is made solid at once (`_solid_now`: a finished worker result first, then waiting on a job in flight, then built on the main thread, counted in `gate_builds`); from `URGENT_ARRIVES` (3) x ARRIVE those keys are queued and applied before any other (`_urgent`, `_rank`); the gate's keys are kept per anchor and worked out again when either end moves half an edge (a 2.1 km/s pass costs ~1.05 ms a tick on average, ~3.8 ms at the worst tick; a restore or wake with nothing built builds up to ~16 here once, ~2.5 ms each); `WorldSurface.solid_round(point, radius)` says whether every cell within `radius` is solid; built and shaped on workers, which relies on GodotPhysics3D's thread-safe shape RID owner (another physics server: make the shape on the main thread); bodies let go of are kept shapeless and used again (up to 64) | `TerrainCollider.keys_along`, `TerrainCollider.ground_gap`, `WorldSurface.shape_of`, `WorldSurface._make_solid`, `WorldSurface._solid_now`, `WorldSurface._gate_keys`, `WorldSurface.solid_round` |
| The floor | an anchor > 0.5 m under both the analytic ground (`height_at`) and the finest chunk's triangle under it (`TerrainChunkData.solid_altitude_of`, up to ~9 m lower at a mesa or tower lip) is lifted out, over the higher of the two; `WorldSurface.floor_fired` counts it. Strays judge "under" the same way (`WorldGravity.solid_altitude_at`) | `WorldSurface.FLOOR_SLACK`, `TerrainChunkData.solid_altitude_of`, `WorldGravity.solid_altitude_at` |
| Ground builders' thread share | `worker_pool/low_priority_thread_ratio` 0.34 in `project.godot`: 4 low-priority workers build the ground's chunks. It is **project-wide** (every low-priority `WorkerThreadPool` task shares it), was tuned only on the owner's 6-core machine (Task 19 of the WADIS land plan; 0.42, 5 builders, before), and nothing guards it: no test reads it. Change it only with the stream probe run before and after, and check it on other CPUs | `project.godot` |
| Far plane | `BodyProxy.PROXY_AT` + the star's largest radius + 50 km = 700 km | `BodyProxy.VIEW_FAR` |
| Bodies shrunk onto a shell | beyond 350 km | `BodyProxy.PROXY_AT` |
| The far mesh hands over to the quadtree surface | within 10 radii, or 300 km if less (1.1× hysteresis) | `BodyProxy.SURFACE_RADII`, `SURFACE_MOST`, `SURFACE_HYSTERESIS` |

The hull is a space anchor (`AsteroidStream.SPACE_ANCHOR`), so a world's surface keeps ground
solid under it with no wiring. A ghosted hull (mask 0, at warp) is never lifted.

## Gravity and landing (desert world phase 0; `docs/superpowers/specs/2026-11-03-desert-world-design.md` §5)

Every ship feels a world's pull through `FlightComputer.gravity` (a `WorldGravity`, set by the
flight scene; null in deep space). Planets pull 2 to 7 m/s², moons 1 to 4
(`WorldRecipe.GRAVITY`). The ship feels the whole well, out to 2 radii.

**`WorldGravity`** (`src/world/world_gravity.gd`): `at(p)`, `up_at(p)`, `altitude_at(p)` (to the
surface: the water over a sea, else the ground; what flies, the limit, the air and the landing aid
use it), `ground_altitude_at(p)` (to the ground under any water; what stands on it uses it),
`sea_at(p)` (`Vector2(depth of the water over the ground under p, p's height over the water)`, one
ground lookup; 0 off a sea; `Ship.water_depth_at(p)` is its x, and the airlock's "Over deep water"
refusal reads it 1.5 m outside the outer hatch against `Avatar.TREAD_DEPTH` 1.3),
`surface_gravity_at(p)`, `on_world_at(p)` (below the air top), `body_at(p)` (the world whose
well holds `p`, or null; the star never counts). **On foot in the sea:** `SeaWater` (`src/world/sea_water.gd`,
a plain `Node` beside `PlaceField`, no position, nothing to shift; `setup(avatar, gravity)`) reads
`sea_at(avatar)` each physics tick into `Avatar.sea_depth`, `treading` (depth over `TREAD_DEPTH` 1.3)
and `surface_over_feet`; `Avatar.wade_depth` is the deeper of that and a `PoolWater`'s. Treading holds
the feet `TREAD_DEPTH` under the surface (`TREAD_GAIN` 6/s, `TREAD_SPEED` 4 m/s), no jump, no dive,
at `wade_factor(WADE_DEEP)`; `Grasp.drop()` does nothing. The avatar and items stand on the seabed
physically (not on `WATER_LAYER`). The air top is `WorldRecipe.air_top()`: 0.12 of
the radius over it (thin air), 0.20 (thick), 0.15 (no air).

**Lift.** `ShipRules.LIFT_MARGIN` 1.3: `thrust_budget[&"vertical"]` must be at least 1.3 × mass ×
7 m/s² (`CANNOT_LIFT`). The budget counts both directions (*One quirk*, above). Measured: starter
9.5 m/s² (margin 1.35), Warden 13.2, Lamplighter 15.8. `FlightComputer.lift_margin()` is vertical
thrust over weight here (INF outside a well); under 1.0 the HUD says `TOO HEAVY FOR THIS WORLD`
(`LandingMonitor.ground_status`). `ship_check` and the probe print a `lift` line.

| What | Value | Where |
|---|---|---|
| The hold | with the assist on, the engines first cancel the pull: `-g × mass`, clamped to the budget | `FlightComputer.gravity_hold(g_local, mass, budget)` |
| The ceiling | the hold plus the pilot's command never pass the budget | static `within_budget(force, budget, scale)` |
| Boost | an axis's ceiling rises to `BOOST_MULTIPLIER` (2.5) × its budget only if the pilot pushes on that axis or a velocity hold is set (Ruling 4); every other axis stays at 1x | `_apply_translation` |
| Low power | the hold uses the **unscaled** `thrust_budget`. Low power halves only the pilot's command and the drift correction (`_authority_budget`), so a ship on low power still hovers and climbs (`landing_play` step 9: 300 m up with the store at 60 of 1200 QE) | `_apply_translation`, `_authority_budget` |
| Levelling | from 150 m above the keel, fully on by 100 m, 1.5 per second per radian of error; pitch and roll only, never yaw; faded by **height only**, not speed (Ruling 6); the stick wins on any axis it moves; rolls about BACK when the hull is inverted | `LEVEL_FROM`, `LEVEL_FULL`, `LEVEL_GAIN`, static `level_rates` |
| Keel | metres from the hull's origin to the bottom of its lowest cell; the height over the surface (the water over a sea, else the ground) is `altitude_at` minus it | `keel_depth`, `Ship.keel_depth_of(grid)`, `keel_altitude()` |
| Asking | `translation_input()` (the pilot's latched input, each axis -1..1) | `FlightComputer` |

**`LandingMonitor`** (`src/flight/landing_monitor.gd`, a child of the ship):

| What | Value | Where |
|---|---|---|
| States | FLYING, TOUCHING, LANDED | `LandingMonitor.State` |
| Hard landing | closing speed over 4 m/s is a toast and a thud, with **no damage**. The closing speed is the larger of the last two ticks' (the solver may take it off a step before the contact is reported) | `HARD_LANDING`, static `closing_speed(last, before, up)` |
| Settling | LANDED after `SETTLE_TIME` 1 s under `SETTLE_SPEED` 0.5 m/s and `SETTLE_SPIN` 0.1 rad/s; touching at more than `MAX_TILT` 25° reads `Uneven ground` and does not settle | constants |
| Contact lost | `LIFT_GRACE` 0.25 s of grace before TOUCHING falls back to FLYING | `LIFT_GRACE` |
| LANDED | the hull is frozen `FREEZE_MODE_STATIC`. You leave it only by translating (Ruling 2): a frozen hull may report no contacts | `_set_state` |
| Translating | the pilot's translation input, or a velocity hold climbing faster than `HOLD_LIFTS` 0.5 m/s along the world's up, so a pilot's climb lifts a landed ship off; a level or downward hold leaves it landed | static `LandingMonitor.translating(flight, up)` |
| On the ground | `FlightComputer.on_ground` is set only by `_publish()`: true when LANDED, or TOUCHING with terrain contact this tick. With it and the translation input zero, `_resting_on_ground()` skips both the hold and the levelling (Ruling 7a), so weight reaches the ground. Any translation input brings both back at once | `_publish`, `on_ground` |
| Asking | `refusal()` (`""` when landed, else `Uneven ground · tilt n°` or `Not landed`), `ground_status()` (the HUD's word), `is_landed()`, `tilt()`, `static is_ground(body)` | `LandingMonitor` |
| Saving | `hull.landed` is saved (`Ship.to_dict`), and carried through `Fleet`'s sleep and wake (Ruling 9). `restore_landed()` lands it frozen on load | `restore_landed`, `Fleet` |
| Restored, then checked (desert world phase 2) | the ground under a restored landed hull may have changed (a world that is a desert since phase 2), so once every cell within its `ANCHOR_RADIUS` is solid (`_footprint_solid`, `WorldSurface.solid_round`; the gate builds them) it is checked once: its stance more than `RESTORE_SLACK` 0.5 m under the *lowest* solid ground under its footprint (`footprint(up)`: under the origin and the four corners of its shapes' box, `_stance_over_ground`), it is buried and lifted to `RESTORE_DROP` 0.5 m over the *highest*; else it casts its own colliders, never the ramp's (`_hull_shapes`), down onto `BodyProxy.LAYER` (`_gap_below`, boulders included): within `RESTORE_SLACK` it is resting (on the ground, a stone, a crest, uneven ground) and stays frozen; further, it is let fall with its hold off and lands again (from where it is up to `RESTORE_FALL` 2 m, else first brought to `RESTORE_DROP` over what is under it). Not solid by `RESTORE_WAIT` 60 ticks, it is checked anyway and goes by the analytic ground | `LandingMonitor._set_down_again`, `_stance_over_ground`, `footprint`, `_gap_below`, `_footprint_solid`; `test_landing_monitor.gd`, `test_landing_save.gd` |
| A boulder field | legs and keel rest on solid stones (above), so a ship tilts with them: the starter and the Warden on the densest talus spot land tilted 8.6° and 7.8°, no hard landing, no damage, no stone inside their colliders. Over `MAX_TILT` it refuses (`UNEVEN GROUND · TILT n°`) and does not settle | `test/probes/desert_render.gd -- <out> cover` |
| Crash | terrain deals crash damage only from `Ship.TERRAIN_CRASH_FROM` 10 m/s (a touchdown is not a crash, Ruling 8); everything else from `CRASH_FROM` 2. `crash_damage(knock, from)` | `Ship` |

**The airlock on a world** (`src/ship/airlock/airlock.gd`):
- The room panel's refusal order is **warping, then the world (not landed, uneven ground, hatch
  blocked), then charge**: static `refusal_order(warping, world, charge)`. `must_charge()` is
  false on a world: the suit's thrusters are off there.
- `world_refusal()` asks `Ship.outside_refusal()` first, then a capsule cast: radius 0.35
  (`BODY_RADIUS`), height 1.8 (`Avatar.STAND_HEIGHT`), centred 1.35 m over the outer hatch floor
  (its bottom `HATCH_STEP` 0.45 m up, Ruling 10), stepped out to `HATCH_CLEAR` 2.5 m, masks
  terrain and rocks, the ship's own exterior excluded. It is cached per physics frame.
- No way up, no way out: after `outside_refusal()` and before the hatch-clear cast,
  `world_refusal()` says `No ramp · <sill> m drop` (`No ramp · 4 m drop` on the Warden) when the
  alcove's `way_up` is `AirlockAlcove.NONE`, so nobody steps out onto a drop they cannot climb
  back up. In open space the same hatch cycles as ever.
- The threshold calls `Avatar.enter_field` on a world, so you step out on foot (FIELD), not on a
  spacewalk (SUIT).
- A breach blows you out on foot (FIELD) only when the ship is on a world **and landed**
  (`flight_test._on_blocks_lost`); flying over one, it is a spacewalk (SUIT), so you never stand
  in mid-air. Blacking out on foot wakes you aboard (`_rescue`, `enter_plating`).
- On foot (FIELD) the HUD shows no suit charge: `build_telemetry` blanks `energy_label` and the
  energy panel shows only the tool's text (`EnergyPanel.render`).
- `Ship.on_world()` and `Ship.outside_refusal()` override `GridHome`'s defaults (false and ""),
  which a `Base` still has. **Part C of phase 3 (not built yet) must override them on `Base`** for the oasis buildings,
  or a base on a world steps you out in SUIT mode and asks for charge. The same goes for a
  ramp: nothing lowers one on a `Base` (the ramp comes down from `Ship._sync_ramps`).
- Proof: `test_landing_monitor.gd`, `test_landing_save.gd`, the `test_airlock_world.gd` file, and
  `test/probes/landing_play.gd` (windowed; hover, level, land, step out, walk, jump, drop, walk
  back in, lift off, low power, a spacewalk over the air, the head lamp at night).
- **A test that sets a ship down to stand level** finds its spot with
  `test/unit/helpers/level_ground.gd` (`LevelGround.near(terrain, out)`, preloaded): within 0.5°
  over 20 m and no stone within 12 m; `out` is a direction from the world's centre, and so is
  what it returns. Never assume the hop point is flat: on a desert the dunes leave no level
  ground for a ship's legs, and every world has boulders
  (`test_landing_legs.gd`, `test_landing_monitor.gd`, `test_system_scene.gd` use it).

Measured by `landing_play` on a GTX 960 at 1280×720: 140 fps seated landed, 187 standing beside
the ship, 149 at the foot of the ramp looking up it. The Warden (265 t) levels from 15° to 0.03°
in about 8 s with no overshoot; touchdown deals 0.0 hp.

## Air (desert world phase 1; `docs/superpowers/specs/2026-11-03-desert-world-design.md` §6)

**One air number.** Only `WorldRecipe.air_at(altitude)` works it out: `AIR_GROUND[atmosphere]`
(0, 0.35 thin, 1.0 thick) times the square of the way down from `air_top()`. The focus reads it as
`Whereabouts.air()`; anything on a body reads `WorldGravity.air_at(p)`.

| What | Value | Where |
|---|---|---|
| Drag | an acceleration `-DRAG_K × air × speed × v`, `DRAG_K` = 1/720; on hulls, the avatar and strays | `WorldGravity.DRAG_K`, static `drag(air, v)`, `drag_at(p, v)` |
| Air hold (§8.5) | past the speed limit, with the assist off too: an acceleration against `v` of `HOLD_K × air × (speed − limit)²` (`HOLD_K` = 1/m), 0 under the limit or with no air. Capped at `(speed − limit) / dt` so it never takes more than the excess in one tick and never pushes back past the limit. Added in `drag_at` where `air > 0`; the limit is `FlightComputer.speed_limit(altitude, well_top)` | `WorldGravity.HOLD_K`, static `hold(air, v, limit, dt)`, `drag_at(p, v)` |
| A hull's top speed | forward accel = drag: √(forward accel / (`DRAG_K` × air)). The starter's, in thick ground air, is **≈101 m/s** unboosted (√(14.2 × 720)); boosted ×2.5 would be 160, so the 120 m/s cruise limit (`FlightComputer.CRUISE_LIMIT_MPS`) is what holds. Higher up the cap fades with the air | the `drag` line of `ship_probe` |
| Entry heat | 0..1 from speed over the ship's **own** limit: from `HEAT_FROM` 0.8 of it to the limit, in air above `HEAT_AIR` 0.05 (full at `HEAT_AIR_FULL` 0.15). No damage | `FlightComputer.heat(speed, limit, air)`, `entry_heat()` |
| Entry glow | a bow cap of added light, its pole along the velocity, sized from `Ship.grid_box()` (the occupied cells' box in the hull's frame, never meshes), `SpacePalette.ENTRY_LOW` to `ENTRY_HIGH`; its buffet no stronger than a light bolt's felt hit (`HitFeel.strength(WeaponValues.spec(WeaponValues.LIGHT)["damage"])` ≈ 0.458) | `EntryGlow`, `Ship.entry_glow`, `Ship.grid_box()` |
| The hold not puffed | shown push = commanded − hold × (1 − share); `HOLD_SHOW` 0 | `FlightComputer.hold_force_local`, `RcsShow.HOLD_SHOW`, static `RcsShow.shown_force` |
| Thrusters heard outside | in air, Suit-bus players at the nozzles when the camera is not under the interior; level follows the air, `OUTSIDE_DB` -6 | `RcsShow.HEARD_OUTSIDE`, `OUTSIDE_DB` |
| Wind aboard | `wind_hull` on the **Ship** bus, with a 38 Hz rumble; on foot on a world (`FIELD`), `wind` on the Suit bus; none on a spacewalk (`SUIT` has no ear). Level = air × (0.3 × gust + speed / 150); silent at air 0 or with no ear | `WindSound` (`Ear` NONE / HULL / HELMET), `Synth` |
| Sky, haze, sun | `AirMood` writes the outside's `WorldEnvironment`; with no air it is phase 0's exactly. In air the sky turns to the world's up and the sun is `SKY_MODE_LIGHT_ONLY`, with `StarHalo` | `AirMood`, `StarHalo` |
| The rim | a glow round a world with air seen from outside; a child of its `BodyProxy` | `LimbGlow`, `RIM_ALPHA` 0.8, `BAND_INSIDE_DEG` 6 |

Measured (windowed, GTX 960, 1280 × 720): seated on the ground 134 fps, hovering at 300 m 139,
a dive at the speed limit 129, **seated at full entry heat 120 (the floor then; 80 since 2026-11-16)**. The help card
(`ControlsCard`) has three faces (seated, on foot, spacewalk); the seated face is for the seat
that flies only (`CameraDirector.piloting()`): a bridge station or the captain's chair shows the
on-foot face (`test_bridge_seats.gd`). Proof: `test_air_mood.gd`,
`test_limb_glow.gd`, `test_entry_glow.gd`, `test_wind_sound.gd`, and the windowed probes
`test/probes/descent_render.gd` (the whole descent) and `landing_play.gd -- <out> ring`.

## Landing ramps (desert world phase 0, Task 14; `src/ship/airlock/landing_ramp.gd`)

Every airlock's alcove asks `AirlockAlcove.ramp_plan(grid, at)` and builds a `LandingRamp` under
its outer hatch when the plan wants one and nothing is in its way. A blueprint places nothing.

| What | Value | Where |
|---|---|---|
| Wants one | a horizontal outer hatch whose sill is over `Airlock.HATCH_STEP` (0.45 m) above the stance plane (the ground the ship stands on: its legs' feet, `Ship.stance_depth`); at or under it, a step; facing up or down, none: not boardable | `LandingRamp.need` |
| The way up | `STEP`; `RAMP` when one is wanted and nothing is in its way; else `AirlockAlcove.NONE`, and the airlock refuses the step out on a world (`No ramp · 4 m drop`). Kept on the alcove as `way_up` with its `hatch_plan`. Every library ship `RAMP` (the Warden since its forward retros moved, 4f27cde) | static `AirlockAlcove.way_up_for(plan)` |
| The sill | `floor_y(at) - storey_offset(at.y) + stance`, the stance `Ship.stance_depth_of(grid)` when none is given (`NAN`; the legs' feet, see below) or the builder's, passed in: 3.03 m on the starter, 2.45 m on the Lamplighter, 5.03 m on the Warden (2.05, 2.05 and 4.05 over the keel) | `ramp_plan(layout, at, stance := NAN)` |
| Length | sill / sin 30°: 6.07 m on the starter, 4.90 m on the Lamplighter, 10.07 m on the Warden | `length_for`, `SLOPE` |
| Path | every cell the sample points fall in, block or none, the airlock's own aside: the landing legs keep out of them and the cells beside them | `ramp_plan`'s `path` |
| Angle | asin((sill + drop) / length), from a ray (`BodyProxy.LAYER`) to the ground under the tip, then a second ray where that puts the tip; clamped 15°–38°, under the avatar's 45° `floor_max_angle` less 5°. With no ground found it is 30° and retried every 0.5 s while down; after an instant deploy, every physics tick for the first `SETTLE_EAGER` 1 s, since a loaded game's ground colliders come a tick or two later | `angle_for`, `settle`, `LEAST`, `MOST`, `SETTLE_EVERY`, `SETTLE_EAGER` |
| In the way | the cells `sample_points` (across the width, top and underside, from 0.25 m out) fall in that hold a block, the airlock's own cell aside: no ramp is built | `ramp_plan`'s `through` |
| Frame | on the hatch's plane at the sill, mid-doorway, +z out, +y up | `AirlockAlcove.hinge_frame` |
| Shape | a slab 1.3 × 0.18 m (`DOOR_WIDTH` + 0.3, `THICKNESS`), its top flush with the sill; two rails 0.12 m tall, 0.1 wide, from 0.25 m; 4 raised treads (3 on a ramp under 3.2 m, `TREADS_FOUR`) 0.03 × 0.14 m in `PANEL_LINE`, the one accent; a foot pad kept level; a hinge barrel and two knuckles. `HullPalette` only through `HullMaterials.trim()`, no new shader, on `OWN_HULL_LAYER` | `_draw_slab`, `_draw_pad`, `_draw_housing` |
| Travel | slides 0.5 s out of its slot, then swings 1.1 s down (1.6 s), the `hatch_motor` at the start of each; hidden while stowed | `SLIDE_TIME`, `SWING_TIME`, `TRAVEL`, `SOUND` |
| Collider | a `BoxShape3D` the slab's size on the hull body (layer 1), named `LandingRamp`, in the alcove's `colliders`: on only once fully down, off the moment it starts up. The airlock's hatch-clear cast leaves the hull out, so it never sees it | `collider`, `slab_frame` |
| When | down while `landing.is_landed() and on_world()`, up otherwise | `Ship._on_landing_changed`, `_sync_ramps` |
| At once | `LandingMonitor.restored` (set by `restore_landed`, cleared on leaving LANDED) and a hull rebuild while landed put it down with no travel: `Ship._rebuild_everything` calls `_sync_ramps(hull)` itself. `_sync_ramps` also runs every physics tick while landed, because a save restores LANDED before the ship has its gravity | `Ship._rebuild_everything`, `_sync_ramps` |
| Asking | `is_down()`, `is_stowed()`, `progress()` (0 stowed, 1 down), `top_edge()`, `tip()`, `sill_height`, `length`, `angle` | `LandingRamp` |

You walk up it on your feet and in through the outer hatch; `Airlock._watch_threshold` takes you
aboard as at any hatch. Out of the hatch you walk down it on your feet: your first FIELD tick
snaps you to the floor within reach (`Avatar._stepping_out`). It is under the exterior, so the
floating origin carries it.

- **Probe lines:** `ship_probe.gd` and `ship_check.gd` print one per airlock: `ramp    airlock
  (0, 0, 3): ramp: 3.03 m, 6.07 m at 30°` (the starter; the Warden's `5.03 m, 10.07 m`), `step
  (sill … m over the ground it stands on)`, or `… — NOT BOARDABLE ON A WORLD` with the blocks in
  the way. The probe adds `<-- NOT BUILT` if the alcove disagrees with the plan
  (`way_up_for(plan) == LandingRamp.RAMP`).
- **Proof:** `test_landing_ramp.gd` (the geometry; down about 2 s after LANDED with its top at
  the sill and its tip on the ground; a liftoff stows it; from its foot you walk up and in within
  12 s; out of the hatch you walk down it on your feet; a save
  loaded landed, gravity late and a rebuild all have it down at once);
  `test_floating_origin_scene.gd`'s ramp case; `test/probes/landing_play.gd` steps 3, 5, 7 and 8,
  windowed, with renders halfway, down from 25 m, and up the ramp from its foot.

## Landing legs (desert world phase 0, Task 15; `src/ship/landing_legs.gd`)

`Ship.set_grid` sets `ExteriorBuilder.leg_layout` to the launch layout; the next rebuild draws the
skin, then sets `leg_plan` to `LandingLegs.plan(layout, lowest, catalog)` with the lowest look it
just drew (the skin's meshes and each turret parked), so the hull is dressed once. Every rebuild
builds a `LandingLegs` (one node, all four legs) for each planned mount the hull still has, so a
mount lost to damage takes its leg. A blueprint places nothing; a base's builder has no
`leg_layout` and stands on its keel.

| What | Value | Where |
|---|---|---|
| Where | one per quadrant (fore/aft × port/starboard of the footprint's middle; a cell on a middle line is none), the best by how far out toward its corner it is (the nearer edge first, then the sum, then the shorter leg); a mirrored pair when every cell has a twin across the middle (`_mirror`, in `ShipGrid.CELL_SIZE`), else each quadrant on its own. `lowest` `NAN` (not given) works it out (`ExteriorBuilder.lowest_look`, about 60 ms for the starter and 150 for the Warden headless; `catalog` null loads the blocks', 27 ms) | `plan(layout, lowest := NAN, catalog = null) -> Array[Dictionary]` `{cell, foot, length, side, end}` |
| A mount | a whole, open bottom face (`HullShapes.covers(…, DOWN)`), above the keel's plane, not an airlock or a turret; its column (mount down to the foot's cell) through no block, no ramp `path` cell or a cell beside one (±x, ±z), and no cell at, beside (±1 on any axis) or under an engine (`thruster`) or an `rcs` pushing up (exhaust down) | `_mount`, `keep_clear`, `ramp_paths`, `column` |
| Length | the mount's bottom face to the stance plane, at most `MOST_LENGTH` 4.0 m: 2.98 m on the starter's and the Warden's, 2.40 m on the Lamplighter's | `length` |
| Stance | the owner's rule (2026-11-05): `max(keel + CLEARANCE 0.4, -lowest look + HANG_CLEAR 0.1)`, so the lowest hanging look clears the sand by 0.1 m and a hanging part costs ramp length, never placement. The lowest look is the hull dressing's (the floods' housings hang 0.40 m under the keel's plane) and each turret's, parked (`PARK_ELEVATION` 10°: a belly turret's barrels reach 0.883 m out of its face, the dome 0.755). 3.98 m under the origin on the starter (keel 3.00 + 0.98), 3.40 on the Lamplighter (3.00 + 0.40: nothing hangs under its keel), 5.98 on the Warden (5.00 + 0.98). `Ship.stance_depth()` (the builder's, from its standing legs) feeds `FlightComputer.keel_depth`, so `keel_altitude()` is the feet's; `Ship.stance_depth_of(layout, catalog)` is the pure one `ramp_plan` uses when no stance is given | `stance_for(keel, lowest)`, `Ship.stance_depth`, `ExteriorBuilder.stance_depth`, `lowest_look`, `lowest_under`, `turrets_lowest` |
| Library picks | starter (±2, 0, ±2), feet ±4.0 m across and ±3.81 m along, mirrored; Lamplighter fore (±4, 0, −5) (its retro RCS), aft (±1, 0, 1), feet ±2 m across: its ramp's path at x −6 m and the downward RCS at (±2, 0, 3) keep the aft pair inboard; Warden fore (±1, −1, −7), aft (±3, −1, 3). The Lamplighter's aft pair and the Warden's fore pair stand narrow (feet ±2 m across, where their ramps' paths and downward RCS leave room); left so on purpose (Task 15 review, fix round 1) | `ship_check`'s `legs` line |
| When | `wanted(was_down, on_world, landed, keel_altitude)`: landed, down; off a world, up; under `DOWN_BELOW` 40 m, down; over `UP_ABOVE` 60 m, up; between, as they were. Up while a hostile pilot flies it (`side == HOSTILE` and `ship_pilot.on`, `Ship._flown_by_a_hostile`): a hostile hull you board and fly lands on its legs. `Ship._legs_wanted` keeps the hysteresis across rebuilds | `Ship._sync_legs` (every physics tick, on a landing change, and after every rebuild, after `_apply_stats` so the stance is set) |
| At once | a restored landing (a save, a ship woken), a hull rebuild, and the first time a new grid's legs are placed: `set_grid` leaves them as built until the first tick with gravity (or a restored landing), since a save or spawn places the hull and the scene wires gravity after it; a ship loaded hovering under 40 m has them down on its first frame, never folding | `_sync_legs(instant)`, `_legs_placed`, `LandingMonitor.restored` |
| Travel | `TRAVEL` 1.5 s: to `FOLD_TIME` 0.8 s the upper leg folds out about its hinge to `SPLAY` 70° with the lower folded along it, then the knee opens until the lower points straight down; the ramp's `hatch_motor` at −7 dB, pitch 0.8, at the start | `pose(length, t)`, `SOUND_DB`, `SOUND_PITCH` |
| Frame | origin mid the mount's bottom face, +y up, +z along the hull toward the leg's end (the bow for a fore leg): a leg folds out toward its end | `frame(cell, end)` |
| Shape | chunky gear, not stilts (the owner, 2026-11-05): a hinge housing 0.92 × 0.26 × 0.56 m and barrel r 0.12 (TRIM); the upper leg two arms 0.18 × 0.38 m either side of the lower (PLATE) with the lower folding between them; a knee knuckle r 0.22 in `PANEL_LINE` (the one accent, as the ramp's treads); a 0.38 m square lower strut (PLATE); a level pad 0.8 × 0.1 × 0.8 m with a 0.52 m boss (TRIM). Every box bevelled (`BEVEL` 0.05). Upper = lower + `KNEE_EXTRA` 0.15. Stowed it lies within 0.5 m of the bottom face (about 0.49). `HullMaterials.trim()`, `OWN_HULL_LAYER`, shadows on; four meshes a leg | `_draw_*`, `parts_for`, `hinge_local`, `foot_local` |
| Colliders | three boxes a leg on the hull body (layer 1): the pad 0.8 × 0.3 × 0.8 m up from the foot, the strut, the upper leg; meta `cell` the mount (a hit lands on it). On only once fully down, off the moment they start up. The hull touches down on them, and `LandingMonitor` reads the contact through them | `colliders`, `_make_colliders` |
| Asking | `is_down()`, `is_stowed()`, `progress()`, `feet()` (each pad's underside, in the world), `legs`, `colliders`, `state` | `LandingLegs` |

They are under the hull's `ExteriorBuilder`, so the floating origin carries them with the hull.

- **Probe lines:** `ship_check.gd` prints `legs    4: fore port (-2, 0, -2) 2.98 m, fore starboard
  (2, 0, -2) 2.98 m, aft port (-2, 0, 2) 2.98 m, aft starboard (2, 0, 2) 2.98 m; feet 3.98 m under
  the origin (keel 3.00 + 0.98: its lowest look 0.88 under the keel, cleared by 0.10)` (the
  starter; `LandingLegs.plan_words`), with `<-- ONLY n FIT` under four. `ship_probe.gd` prints
  the built ship's plan (`ExteriorBuilder.leg_plan`) and adds `, stance 3.98 m` and `<-- NOT
  BUILT AS PLANNED` if the hull's legs are not the plan's, or not stowed with their colliders off
  in space; then `hang    its lowest look stands 0.10 m over the ground, landed (wants 0.10)`,
  with `<-- TOUCHES THE GROUND` under it.
- **Test placement:** put a ship on the ground by `stance_depth()`, not `keel_depth()`, and wait
  for `legs().is_down()` before it descends, or it lands on its keel with the legs still folding.
- **Proof:** `test_landing_legs.gd` (the plan on all three ships, the stance and its rule, the
  ramps it gives, a grid wholly above y = 0, `wanted`, the pose, the gear's size; in the flight
  scene: down under 40 m with colliders on, landed with every look but the legs and ramp at
  least 0.05 m over the ground and the hull's lowest collider 0.97 m clear, level within 1°, the
  lowest look worked out equal to the built one, up over 60 m, never while a hostile pilot flies
  it and down when none does, a ship loaded hovering at 20 m and one woken landed with them down
  on the first frame, a lost mount taking only its leg, a save loaded landed, every foot on the
  ground across a floating-origin shift); `landing_play.gd` steps 1, 3 and 8, with ★ renders
  (landed from 25 m at eye height; and low under the belly from abeam, lit by a lamp of the
  probe's own at the camera, since the sun stands at the zenith there and the hull's shadow
  under it is black).

## The oasis on WADIS (desert world phase 3, Parts A and B; `docs/superpowers/specs/2026-11-03-desert-world-design.md` §8)

The desert world `p3` of system 1337 is named WADIS and holds one authored place, the oasis, with
a landing pad. A ship meets it three ways:
- **The pad's radius is 26 m,** the `pad` stamp in `data/systems/kesdra.json` (a FLATTEN raised
  0.15 m, in a sandstone `a0642c`); `data/places/oasis.json`'s `pad.radius` must equal it (a test
  asserts the two agree). Read it from the stamp, never from a number here. The pad sits at
  (-80, -40) from the pool. `test_every_library_ship_fits_the_pad` in `test_desert_world.gd` holds
  each library ship's half-diagonal plus `PAD_MARGIN` 5 m inside it (the Warden's is 20.1 m).
- **Stamps live only in `WorldTerrain.height_at` and `ground_at`** and are authored in
  `data/systems/*.json` (`TerrainStamp`: FLATTEN, BASIN, MESA). Nothing else flattens ground, so a
  hull's legs, `LandingMonitor` and the solid chunks all meet the pad's own ground. The starter
  and the Warden land on the pad from 150 m at tilt 0.0° with no damage; across the floor's blend
  8.6°, onto the crushed hut 16.4°, no damage and no refusal (the tilt limit is phase 0's).
- **Bases on a world have doorways: Part C, not built yet.** The oasis's four enterable buildings
  are still plain brick shells; the doorway airlock (no cycle, no pressure) and `Base.on_world()`
  come with Part C. Until then nothing about a ship's own airlock changes.

### Wild oases and canyon floors on WADIS (the wadis land spec §9, §9.1)

Beyond the one authored oasis, WADIS has generated places a ship can land at or beside, all loaded
by `PlaceField` as `Universe.EXTERIOR_SPACE` nodes with no beacon:
- **Wild oases** (`WildOasis`, `src/world/plan/wild_oasis.gd`) on the plan's `oasis` sites (6 on
  WADIS), ids `wild_<body>_<k>` (unique across worlds), the same every visit. A floor, a natural
  shaped spring pool (a BASIN stamp stretched and wobbled, `TerrainStamp.dig(m, dir)`, water 0.12 m
  under the shore), palms, a green ring, in about one in three some old brick walls. A pool is
  shallow and wadable (`Avatar.wade_factor`), never "On water" for a hull standing beside it.
- **Canyon floors** are green (`WorldTerrain.CANYON_GREEN`, 4 m of `ground_low` at each wall's foot
  by `CANYON_FLOOR_SAND`) and every one is wide enough to land the starter. Palm groves
  (`CanyonGrove`, `PlaceDesign.load_within` 1,200 m load, 1,600 m free) grow two palms a physics
  tick. Palms have capsule colliders, so land a hull clear of them: a cluster is left out where a
  floor is too narrow.
- **Frame rate there** (Checkpoint 4, GTX 960): wild oasis views 118-250 fps, canyon groves seated
  107-120. Their ground is one ground like the pad's: stamps live in `height_at` and `ground_at`.

## The hose (`docs/superpowers/specs/2026-09-24-quantum-energy-design.md` §11, *As built* §11.5)

Every airlock that can cycle gets a reel on its hull alcove, with a nozzle stocked on it, on any
home (a ship from the fleet, a base's hub). A blueprint places nothing; the probe's `hose` line
prints each airlock's reel and nozzle.

| Name | What it is |
|---|---|
| `AirlockAlcove.reel` | The `HoseReel`, built by `_build_reel` on the jamb opposite the hull panel: a cream cradle, a 0.5 m `HullPalette.HOSE` drum, and the nozzle stood on it, mouth up. `Airlock.bind` → `_bind_reel` gives it `sink` (`QuantumPlant.credit_item`), `room` (the store's `room()`) and `line_parent` (the home's `Outside`), and stocks it |
| `HoseReel` | A `StowPoint` (`STOW_CLASS` `&"hose"`). `item` is the nozzle while docked; `is_out()` while it is in a hand or winding home (`WIND_TIME` 1 s); `anchor()`; `stock_nozzle(def)` once per instance; `take_back(nozzle)`; `line` while out |
| `HoseNozzle` | The `ItemUse` of `hose_nozzle` (WIELD, `eva_tool`, `works_outside`, 1.2 kg, 0.1 × 0.12 × 0.3 m, `use_point` 0.15 m in front of the centre). `hold` draws; `swallowed(label, value)`; `tether()`; `go_home(item)`; `busy()` is *hose out*; `tool_text()` is *HOSE 12 M*. A nozzle whose reel is freed uses itself up |
| `HoseRope`, `HoseLine` | The line: `SEGMENTS` 40 over `LENGTH` 30 m, verlet, damped, no collision. `HoseLine` draws it (`GIRTH` 5 cm, every other segment 1.35×) under `Outside`, as a member of `EXTERIOR_SPACE`, with no custom bounding box |
| `Tether.PULL` | 1 m/s². At 30 m, outward velocity is removed and you are drawn back, in your ship's frame |
| `Suction` | `RANGE` 8 m, 15° half angle, `MAX_ACCEL` 6 m/s², `MAX_FORCE` 120 N, `MAX_SPEED` 5 m/s, `SWALLOW` 0.35 m, `SHRINK` 0.25 s, `BIGGEST` 0.6 m, `HEAVIEST` 40 kg |
| `Interactor.SUIT_MASK` | `16 \| 32`: what the spacewalking ray finds (the hull's panels and loose items), so the nozzle can be taken off the reel |

- **Proof:** `test_hose_scene.gd` (a reel on every airlock, drawing, the tether, every way of
  letting go, both rebuilds, a second ship); `test/probes/hose_render.gd`, windowed, for the
  looks, the toast and the frame time, with the hull 300 m from the `Outside` origin so a culled
  line shows; and `test/probes/fleet_play.gd`, which CLAUDE.md asks for after any change to
  boarding, airlocks or the suit.

## Weapons (`docs/superpowers/specs/2026-10-11-ship-weapons-design.md`, §16 *As built*)

A ship has one `FireControl`; its turrets are blocks that aim and fire on their own, at the targets
you marked. Nothing here is hand-placed: a `Turret` node is made for each turret block, on the hull,
and kept across rebuilds by cell. Paths are under `src/combat/` unless they say otherwise.

**`WeaponValues` as tuned.** The combat probe moved nothing: the starting values already met its
marks. The hostile ships duel probe then moved the light bolt (the *Bolt speed* row: it is now
slower than the heavy bolt, and a light turret's 110 hp/s beats a heavy's 40). Every number the
weapons use is in this one file:

| | `turret_light` | `turret_heavy` |
|---|---|---|
| Slew | 90°/s | 30°/s |
| Fire | bursts of 4, 0.125 s apart, 1.5 s recharge | one bolt, 3 s recharge |
| Bolt speed, damage, life, push | 350 m/s, 55 hp, 3.6 s, 20 N·s (600 m/s, 15 hp, 3 s before hostile ships T16) | 450 m/s, 120 hp, 7 s, 400 N·s |
| Engagement range | 1,200 m | 1,500 m alone; 3,000 m by hand |
| Spread, QE a bolt | 0.4°, 1 | 0, 15 |
| Bolt look (length × thickness), impact flash, barrel from pivot | 2.0 × 0.25 m, ×1.5, 1.0 m | 4.0 × 0.5 m, ×3.0, 2.4 m |
| Block | 0.8 t, 200 hp, 0.1 MW | 2.0 t, 400 hp, 0.3 MW |

Shared: `AIM_TOLERANCE` 1° (a turret fires only this close to its solution), `ASSIGN_EVERY` 0.2 s,
`LIST_MOST` 3, `MISSING_GRACE` 2 s, `CONTACT_RANGE` 5,000 m, `MARK_CONE` 10°, `FACE_OUT` 1.0 m and
`MUZZLE_UP` 0.6 m (cell centre to mount face, face to the barrels' pivot), `PARK_ELEVATION` 10°,
`ELEVATION_MAX` π, `FLIP_MARGIN` 10°, `TRAIL_TIME` 0.4 s, `SKY_YAW` 32 × `SKY_PITCH` 16 bins marched
`SKY_REACH` 40 m in `SKY_STEP` 0.5 m, `BLIND_BELOW` 0.25, `DAMAGED_SLEW` 0.5, `DAMAGED_RECHARGE` 2,
`HULL_CHECK` 40 m, `HEAVY_LIGHT_RANGE` 30 m (the heavy bolt's lamp; light bolts have none). The
bolts' colour is `SpacePalette.PHASER` (`ffbf4d`).

| Name | What it is |
|---|---|
| `Ship.turrets`, `Ship.heavy_turrets()` | the `Turret`s, one per turret block, numbered and ordered bow first, then port to starboard (`ShipDamage`'s own comparator); the heavy ones alone, in the same order, for the station's Q and E |
| `Ship.fire_control` | the `FireControl` node, a sibling of `FlightComputer` (which and the pilot hold a reference); saved as `"weapons"` |
| `FireControl` | `orders` (`Orders.HOLD` / `ENGAGE`; a new ship starts in `HOLD`), `list` (up to 3 ids, priority order), `entries` (`{id, node, label, distance, bearing}`, for the HUD and the board). `mark(id)` (a new one last, a full list's last place, one already listed to the top; it refuses its own hull), `mark_nearest(from, dir, cone, reach)`, `unmark`, `clear`, `set_orders(o)`, `toggle_orders`, `rotate_list`, `bearing(id)`, `pips()`. Every `ASSIGN_EVERY` it gives each turret the first listed target it can engage, else the nearest hostile, else none; a listed target gone for 2 s leaves the list |
| `Weapons` (`weapons.gd`) | `TARGETS` (group `weapon_targets`), `join(node, id)` / `leave(node)`, `id_of`, `ship_id(ship)` = `ship:<name>`, `base_id`, `npc_id`, `item_id` (good for the session only: a listed item is dropped on load), `kind_of`, `usable(node)` (alive, in the tree, not a ship asleep, not an item held or stowed), `find(tree, id)`, `point_of` and `velocity_of` (take the exterior body), `label_of`, `is_hostile(shooter, node)` (by `Sides`; `hostile_rule`, called the same way, is the tests' stub), `is_own`. `YOU` `&"you"` is the avatar's id: a target only on a spacewalk, to hostiles only |
| `Turret` (`turret.gd`) | `kind`, `coord`, `normal`, `sky`, `target`, `no_arc`, `state` (`tracking`, `firing`, `idle`, `damaged`, `low_power`, `no_arc`), `manual` and `manual_aim` for the gunner; `can_engage(node)`, `muzzle()`, `barrel_dir()`, `pull_trigger()`, `recharge_left()`. It fires when the barrel is inside 1° of the solution, the flight distance is inside its range, the recharge is done, the store is above the low-power line and can pay, the sky map allows it, and a ray from the muzzle is clear of its own hull |
| `Turret.choose_pose(now, a)`, `pose_toward(dir)`, `upright_angles(dir)`, `barrel_angles()` | **the barrels pitch 0..180° over the top** (owner, 2026-10-16: `ELEVATION_MAX` π). A direction has an upright pose and a flipped one (`yaw + π`, `π − elevation`); the turret takes whichever it reaches sooner and keeps its branch unless the other is shorter by `FLIP_MARGIN`. The park goal stays upright. `upright_angles` keeps elevation in 0..π/2, the half-sky |
| `SkyMap.build(layout, coord, normal)` | `normal_of(o)`, `mount_basis(n)`, `muzzle(coord, n)`, `can_bear(dir_local)`, `coverage()`; 32 × 16 bits over the half-sky above the face, marched through the **launch layout** with every cell a cube. Yaw 0 ahead and positive to the right, elevation 0 along the face. The upright and the flipped pose cover the same half-sky, so the flip leaves the map unchanged |
| `WeaponAim.intercept(shooter, shooter_v, speed, target, target_v)` | the direction to fire, or null when the bolt can never catch it; in the shooter's frame, the target holding its velocity |
| `Bolt`, `PhaserBolt`, `BoltPool` (`flight_test.bolt_pool`) | a pooled bolt (the trail is part of `PhaserBolt`) is a ray a tick, in `EXTERIOR_SPACE` while live, carrying its shooter's velocity; `fire(kind, from, dir, carrier, source, exclude)`; `live` is the count in the air. `PlasmaBolt` is the pistol's, unchanged |
| `WeaponsStation` (`src/avatar/weapons_station_seat.gd`), `WeaponsJob` | the seat of a `weapons_station`. Its job holds the ship (`FlightComputer.gunner_hold`: stick centred, forward speed locked if the assist is on and no lock was set) and, with a heavy turret aboard, moves the camera to the gun camera: the mouse aims an upright reticle (`aim`, elevation 0..π/2) that the barrel follows its own way, left mouse fires, the wheel zooms 1×/2×/4×, T marks, Tab cycles, Q/E switch heavies, F stands you up. Without a heavy turret it is the target board |
| `TargetContacts` (`src/sensors/`), `WeaponsPage` (`src/ship/computer/`), `WeaponsStrip`, `TargetBrackets`, `GunSight` (`src/ui/`) | other ships and bases within 5 km as exact contacts; the WEAPONS page and the station's board; the flight HUD's strip and numbered brackets; the gun camera's cross (the reticle), ring (where the barrels point) and lead diamond |
| `NpcDirector.targets`, `ModuleDamage`, `Item.hp` | NPCs outside are targets; each module of a base is a damage section; an item takes damage and breaks (spec §6) |
| Input | `weapons_mark` T (nearest the crosshair within `MARK_CONE` and 5 km; items too), `weapons_clear` Shift+T, `weapons_orders` B (`HOLD` ⇄ `ENGAGE`), in `project.godot` |

**What a bolt does:** a ship's section or a turret component (with a small push), an NPC's
`receive_hit`, a spacewalker (55 hp a light bolt, 120 a heavy: two light bolts or one heavy down you), a loose
item, a base's module, and on an asteroid a flash and nothing else. A held or stowed item is not a
target. A ship's bolts exclude its own colliders.

**Tests worth copying:** `test_sky_map.gd`, `test_turret.gd` (the flip and its near ties),
`test_fire_control.gd`, `test_turret_damage.gd`, `test_ship_turrets.gd`, `test_weapons_job.gd` (the
sight's size equal to the viewport's), `test_weapons_scene.gd`, `test_weapons_station.gd` and
`test_weapons_page.gd`.

### The probe lines

`ship_probe.gd` prints a `turret` line for each turret, and `turret  none` for an unarmed ship:

    turret  Turret_0_2_0 turret_light at (0, 2, 0), sky 100%

The coverage is `turret.sky.coverage()`. On 2026-10-16 every turret on the three library ships
read **91 to 100%**:

| Ship | Turrets (cell, kind, sky) |
|---|---|
| starter | (0, 2, 0) light 100%; (0, −1, 0) light 100% |
| warden | (0, 0, −9) **heavy** 96%; (0, −2, −6) light 100%; (0, 1, −4) light 98%; (−3, 0, 1) light 91%; (0, −2, 1) light 100%; (3, 0, 1) light 91%; (0, 2, 2) light 100% |
| lamplighter | (0, 2, 0) light 100% |

**`test/probes/combat_probe.gd`** (windowed; see *Commands*) is the proof for anything that changes
a turret, the sky map, fire control or the station. It puts the Warden in `ENGAGE`, lists two
starters (one up and starboard, one down and port, so every turret has a target in its half-sky),
turns the Warden to a heading with no rock within 3.5 km, and jinks the target sideways at 5 m/s².
Its pass marks are at least 80% at 400 m, at most 30% at 1.2 km and at least 80 fps with every gun
firing; then the heavy by hand at 2 km on a target holding still. It prints a `hit` line per range,
three `fps` lines (baseline, guns idle, firing) with the renderer's own gpu and cpu milliseconds, a
`sight` line and a `heavy` line, and writes `combat_chase`, `combat_bridge`, `combat_gun`,
`combat_gun_fire`, `combat_turret_upright` and `combat_turret_flipped`.

| Range | Light bolts that hit |
|---|---|
| 200 m | 95% (38 of 40) |
| 400 m | 85% (34 of 40) |
| 600 m | 63% (27 of 43) |
| 800 m | 36% (10 of 28) |
| 1,000 m | 29% (7 of 24) |
| 1,150 m | 14% (6 of 44) |
| 1,200 m and 1,400 m | no bolt fired: the lead distance is over the 1.2 km range |

That table is the 600 m/s bolt on a target jinking at 5 m/s². Against the pilot's jinks the 350 m/s
bolt lands as *The pilot and the end of a ship* gives; re-run the combat probe before comparing.

The heavy hit 5 of 5 by hand at 2 km. The fps, on the GTX 960 at 1280 × 720: baseline 114-127, guns
idle 115-120, **firing 109-117** (86 and 96 in two noisy runs). The Warden alone is around 120 (114-127),
so the floor is a property of the scene on this card; the bolts cost 0.3-0.5 ms. The owner accepted
this on 2026-10-16; the Warden's frame cost is a separate task.

**Known edges.** A save made during the gunner hold reloads with the speed lock on and no memory
that the hold set it, so standing up leaves the lock on (the live case is handled:
`FlightComputer._hold_locked`). A flipped turret's barrels lie back through the dome's rear trim
strip (`turret_look.gd`); the render reads as a gun leaning over its shoulder with a small pale
wedge beside the breech, no clip. A wrecked turret does not appear on the STATUS page (`StatusPage.damage_line` walks
`ShipDamage.COMPONENTS` only). The weapons strip's pips draw past 150 px beyond about 12 turrets, and
the `TURRETS` note reads "sky clear" even for a blind turret (the `TURRET_BLIND` rule says it). The
trails are not a `MultiMesh` (spec §15): the probe showed it would not move the frame rate. The gun
camera sits outside the hull and takes the chase camera's cull mask, so it sees the world, the hull
and the bolts and not the interior.

## The pilot and the end of a ship (`docs/superpowers/specs/2026-10-24-hostile-ships-design.md`, §17 *As built*)

Every ship has a `ShipPilot` (`Ship.ship_pilot`, under the ship beside `FlightComputer` and
`FireControl`) and a `side`; nothing is wired per ship. Paths are under `src/pilot/` or
`src/combat/` unless they say otherwise.

**The rule it never breaks** (spec §5.1): it writes only `FlightComputer.set_pilot_input`,
`hold_velocity`, `release_velocity`, `clear_heading`, and `FireControl`'s `mark`, `unmark` and
`set_orders`. It knows targets within `CONTACT_RANGE`, its own ship and bolts in flight. It stores
directions, ids and a `UniversePoint`, never an engine position.

**What each library ship shows** (`ship_probe.gd`'s `face` line, 2026-11-02, all turrets live):

| Ship | Turrets | hp/s, QE/s | Reach | Hull hp | `best_face`, bearing | The face it flies (`sure_face`), bearing |
|---|---|---|---|---|---|---|
| starter | 2 light | 220, 4 | 1,200 m | 12,330 | nose, 2 of 2 | forward-down 45° `(0, −0.71, −0.71)`, 1 |
| lamplighter | 1 light | 110, 2 | 1,200 m | 11,320 | nose, 1 of 1 | forward-up 45° `(0, 0.71, −0.71)`, 1 |
| warden | 6 light, 1 heavy | 700, 17 | 1,500 m | 29,160 | nose, 7 of 7 | forward-up-port corner `(−0.58, 0.58, −0.58)`, 4 |

The nose wins `best_face` on every ship only because it lies on the rim of every half-sky, where
the muzzles' height takes it away again; `sure_face` is the truth. A light turret is 110 hp/s for
2 QE/s and a heavy 40 hp/s for 5 QE/s, so a heavy buys reach, not firepower.

| Name | What it is |
|---|---|
| `Ship.side`, `Sides.CREW`, `Sides.HOSTILE`, `hostile_to(a, b)`, `side_of(node)`, `read(value)` | saved as `"side"`; every ship is `CREW` unless made hostile, and only ships have a side |
| `Ship.signal felt_hit(strength, from)`, `_feel(damage, from)` | a hit or a crash, felt: `flight_test._on_felt_hit` knocks you only if you are in that interior; `Ship.cabin_dip` dips its lights |
| `Ship.signal destroyed(ship)`, `is_destroyed()`, `mark_destroyed()`, `since_hostile_fire` | `destroyed` fires once, at the end of `take_damage_many`, the first time `hull_whole() <= 0`. After it `take_damage_many` returns [] and `_on_hull_hit` no longer chips. `since_hostile_fire` (INF to start) is 0 at each hit from a hostile side |
| `ShipPilot.engage(id)`, `fight_for_you()`, `on`, `targets(node)`, `effective_skill()`, `tick(delta)`, `to_dict`, `from_dict` | a hostile's objective, or your ship handed over; `on = false` lets go (hold released, stick centred, orders put back, its own mark off). Runs at `process_physics_priority` −1, before the flight computer; skips ticking while its ship is in `Fleet.ASLEEP` |
| `ShipPilot.skill`, `style_choice`, `style`, `face`, `intent`, `last_reading`, `for_you`, signals `handed_over`, `handed_back` | `style_choice` is `Style.AUTO`, `STAND_OFF` or `BRAWLER`; `intent` `&"closing"`, `&"holding_range"`, `&"jinking"`, `&"boosting"`, `&"holding_fire"`, `&"pursuing"`, `&"holding_station"` or `&"no_pilot"` |
| `ShipPilot.sure_face(skies, live)`, `raw_stick(error, mass, budget)`, `style_name(s)` | static: the face it flies; the stick for a wrecked cockpit; "AUTO", "STAND-OFF", "BRAWLER" |
| `PilotSkill.new(skill)` | `reaction` 1.0..0.2 s, `jink_share` 0.4..1, `jink_every` 2.5..0.8 s, `position_gain` 0.4..1, `noise` 0.5..0, `hold_fire_past` 1..0.9 of its reach |
| `FightAssessment.read(ship)`, `turret_reading(kind, stage)`, `brawl_score(own, foe)`, `choose(own, foe, skill, current, rng)`, `preferred_range(style, own, foe)` | the score is firepower ratio × hull ratio. Reach settles it first: none of its own stands off, a foe with none is brawled, reach over the foe's by `REACH_EDGE` stands off. A dry brawler (under `DRY_SHARE`, the foe not) stands off |
| `PilotObjective`, `DestroyObjective` (`target_id`, `target`, `step`, `done`, `pursuing`, `last_seen`, `against`) | swappable (*disable* is a new one). `against` is the side it retargets to. Keep calling `step` while `done()`: one that gave up engages again when its target is back in contact |
| `Broadside.best_face(skies, live)`, `desired_basis`, `rotate_input`, `inbound(bolts, own_ship, at, own_v, miss, horizon)` | pure: 26 sample directions, ties to the nose. The chosen face turns onto the line of sight; jinks start from `inbound` |
| `RockAvoid.rock_ahead`, `reach(speed, brake)`, `swerve`, `stopping_speed`, `side_of`, `steer_ships`, `steer` | avoidance, rocks and other ships (`others` are `{at, v, radius}`), pure bar the physics query |
| `FlightComputer.hold_velocity(v)`, `release_velocity()`, `hold_short`, `hostile_engaging` | a pilot's flying: the assist holds a world velocity; boost works through the hold only while it is short of thrust on some quiet axis, and buys acceleration, not top speed |
| `HitFeel` | `strength(damage)` 0.1..1 (a light bolt 0.46 now, a heavy 1), `heaviness(s)`, an instance is one view's knock (`knock`, `settle`, `roll`, `shift`, `live`); `ROLL_MOST` 0.03, `SHIFT_MOST` 0.06, `SETTLE` 0.25, `CEILING` 1, `DIP_LIGHT_TIME` 0.1, `DIP_LIGHT_LEVEL` 0.5, `DIP_HEAVY_TIME` 0.5, `DIP_HEAVY_LEVEL` 0.08, `DIP_FLICKS` 2, `CHIP_FROM` 100 |
| `CabinDip` (`Ship.cabin_dip`), `Avatar.knock`, `WeaponsJob.knock` | `dip(s)`, `factor()`, `register(lamp)`, `bind(root)`, `tick`; the knock is on the camera, never the head |
| `ImpactFlash.spawn(parent, at, normal, kind, out, grow_by, bright_by)`, `SPECS[*]["flash_bright"]` | light 3, heavy 6; `life` grows with brightness to `BRIGHT_LONGEST` 2 × |
| `DamageShow.spit_every(share)`, `share(coord, share)`, `SPIT_EVERY_WORST`, `SPIT_QUICKEN_FROM` | spits quicken from 25% of a section down to every 0.05–0.2 s, read as a crackle |
| `GasVents` (`Ship.gas_vents`, `src/ship/`), `VENT_BELOW` 0.5, `MOST_PER_SECTION` 4 | `vents(damage, grid)` → `{coord, normal, strength}`, `sync(list)`, `emitters()`; local to the hull. 10% HULL is 3 a section, 18 on the starter. Colour `SpacePalette.VENT_GAS` |
| `CoreBlast.go(outside, at, scale, source)`, `damage_at(d, scale)`, `scale_for(mass_t)`, `scale_of(ship)`, `core_of(ship)` | `RADIUS` 120 m and `PEAK` 400 hp × `SCALE` 0.5..2 of `MASS_T` 105 (radius only: the peak stays 400), falling linearly. Hulls on the nearest hull-section cell, NPCs and items outside as `&"blast"` hits, you in the suit only. `FLASH_SIZE` 20 m × scale, `FLASH_LIFE` 1.2 s, `LIGHT_RANGE` 300 × scale, `BOOM_REACH` 2,000 m, `THUMP_REACH` 500 m, `PUSH` 0.5 N·s per hp, gone after `LIFE` 3 s |
| `ShipBreakup.go(ship, outside)`, `clusters(grid, rng)`, `tick`, group `CHUNKS` | `src/ship/`. 6–10 large and 20–30 small chunks, seeded by the ship's name, 5–12 and 10–25 m/s, live 20–60 s, shrink over 2 s. One `MultiMesh` of a shared block each, a `RigidBody3D` that touches only rocks, in `EXTERIOR_SPACE`. Hides `ship.exterior` at once |
| `LostScreen` (`src/ui/`) | `play(text)`, `advance(delta)`, `finished`; white `SpacePalette.WARP` in 0.15 s, black by 1.65 s, the line to `TOTAL` 3.65 s; layer 128 |
| flight scene `_on_ship_destroyed(ship)`, `_blow_up`, `_kill_aboard`, `lose(text)`, `signal lost(text)`, `you_aboard(ship)`, `reload`, `_can_wake()` | in order: `lose("SHIP LOST")` if you are aboard, the blast and breakup, the deaths and items, then `fleet.destroy` deferred, unless you are aboard. A neighbour the blast destroys runs all of it at once, nested. `reload` is a Callable: a probe injects its own, and the default acts only if the flight scene is the tree's current scene |
| the save gate's sources `FlightTest._under_attack` and *nowhere to wake* | no save while an awake hostile's pilot `targets()` you or a crew ship near you, or for `ENGAGED_CALM` 10 s after a hostile bolt, or adrift with no ship to wake on |
| `PilotControls.ship_pilot`, P (`pilot_ai`), `VehicleTelemetry.ai_pilot`, `PilotPage` (`src/ship/computer/`), `ComputerContext.ship_pilot` | P hands over at the helm; a stick past the dead zone, an arrow, Q/E or a translation key takes back. The HUD says *AI PILOT · <STYLE>*. A PILOT page after WEAPONS, on any ship with turrets. The weapons station holds the ship only while the pilot is off |
| `PilotReadout` (`src/ui/`, F2), `TargetBrackets.hostiles`, `WeaponsStrip` | every other ship in contact; `[` `]` pick one, S its style, `-` `=` its skill, H its side. Brackets gain `HULL n%`; a hostile engaging you with orders on `HOLD` shows *HOSTILE · WEAPONS ON HOLD* |
| `AsteroidStream.ANCHOR_AHEAD`, `AsteroidBubble.cell_loaded` | below |

**`PilotValues`** (every number the pilot uses; tuned by the duel probe). A brawler wants
`BRAWL_RANGE` 350 ± `BRAWL_BAND` 150 m, boosting past `BOOST_BANDS` 2 bands off; a stand-off
`STAND_OFF_SHARE` 0.7 of its reach ± `STAND_OFF_BAND` 150 m, or `PAST_REACH` 50 m past the foe's when
its own allows; with no live turret `KEEP_AWAY` −150 m, so just inside the foe's reach (nobody flees).
`BRAWL_FROM` 0.9 on a first read, then `SWITCH_MARGIN` 0.15 either side of 1. `ASSESS_EVERY` 1 s,
`TACTICS_EVERY` 0.2 s, `PURSUE_FOR` 60 s, `NOISE_AT_ZERO` 0.5, `HOLD_FIRE_QE` 0.5, `HOLD_FIRE_ACE` 0.9,
`COMPUTER_DAMAGED_SKILL` 0.5, `SPAWN_RANGE` 3 km, `SPAWN_SKILL` 0.2–0.8, `YOUR_SKILL` 0.5,
`ENGAGED_CALM` 10 s, `REACH_EDGE` 100 m, `DRY_SHARE` 0.25, `CLOSE_TIME` 2 s, `MATCH_SHARE` 0.6,
`JINK_PUSH` 2.5 s, `JINK_JITTER` 0.3, `INBOUND_MISS` 60 m, `INBOUND_HORIZON` 3 s, `TURN_GAIN` 2,
`FIGHT_SPEED` 80 m/s, `FACE_MARGIN` 10°.

**A pilot's rocks:** `rock_ahead` casts five rays and sweeps the hull's sphere `RockAvoid.reach(speed, brake)` ahead: max(8 s of flight, 80 m), or the stopping distance plus 80 m if that is further. Physics sees only bodies, so `ShipPilot._hold` sets `AsteroidStream.ANCHOR_AHEAD` on the hull to that reach. `AsteroidBubble` then makes rocks solid along the whole stretch, not just its own 1.5 s. For a 1.15 km diagonal path `_near_paths` costs about 0.3 ms (0.06 ms for 1.5 s), because cells far off the path are skipped. `_let_go` and a wrecked computer take the meta off. A rock whose cell loads inside that look gets no warning, so `AsteroidBubble.cell_loaded` keeps it a picture until it has left every look (`_unseen`).

**A pilot with a wrecked cockpit** flies on: `assist_allowed` is false, so `hold_velocity` does nothing and `ShipPilot._fly` sets the stick to `ShipPilot.raw_stick(error, mass, budget)`, the force that closes the velocity error in a second as a share of each axis's budget, clamped to ±1. Nothing clamps its speed now, so `_held` is the only limit. `rotate_input` drives raw torque, its own damping term keeping the turn steady. **A wrecked computer** is different: the pilot is gone (`&"no_pilot"`), it lets go once, the ship coasts, and fire control keeps its orders and list. Mended, it looks again at once.

**What a fight is like** (`duel_probe.gd`, full run 2026-10-31; skills 0.5 unless given):

| Mark | Needed | Result |
|---|---|---|
| Starter v starter | mean 4–6 min | 5.95 min, at the edge: 219, 315, 336, 720 and 195 s, the 720 a draw at the cap |
| 0.8 pilot v 0.2 | ≥ 4 of 5 | **3 of 5, a miss** |
| Styles | neither wins all six | brawler 5, stand-off **0**, one draw: a pass on the letter |
| Warden v starter | | both 720 s draws, stand-off v stand-off at about 960 m |
| Rock contacts, flying | 0 | 0 over 20 fights |
| Seated fps | ≥ 80, either ship (was starter ≥ 120, Warden ≥ 109) | 131 alone (92 once, in the full run), Warden 128 and 127, yours 125, ship lost 129 |
| Light hits | 400 m ≥ 70%, 1 km ≤ 40% | 95%, 36%; by band 200 m 100, 600 m 86, 800 m 36, 1.2 km 11 |

**How a fight goes, for anyone tuning one.** Fights settle at 400–600 m, where 86–95% of bolts land
whoever flies; a jink moves about 2 m there, so skill has no lever. The bolt only starts missing past
about 600 m. A turret goes at about 25 s, about 10% of hits land on turrets from any face, and about
a third of landed hits go to components. The cockpit is wrecked in most duels by about 120 s. The
store is the clock (a ship spawns with half of it, a starter 600 QE): a ship with the upper hand
can spend it at 800–1,000 m against a foe that will not close, and have nothing left to finish it.
A spacewalker takes two light bolts.

**Known edges** (spec §17): S on the open F2 readout also takes your ship back from its pilot. P is
not on the controls card, nor are T and B. Your suit can tie to a hostile within 500 m, and you would
wake there. A hostile bolt that hits you on a spacewalk is not counted as a hit for the save gate.

## Commands

- **Tests:** `who-knows/run_tests.ps1`, or `'-gselect=test_name.gd'` for one file (PowerShell;
  quote it). `-gtest` runs the whole suite with this config, and GUT exits 0 on a file that fails
  to parse: read the summary's `Tests` count.
- **Check a ship file:** `<godot> --headless --path who-knows --script <abs>/ship_check.gd --
  <abs or res:// path>.json` (exit 0: no rule broken).
- **After adding a `class_name`:** `<godot> --headless --path who-knows --import`.
- **Probe:** `<godot> --path who-knows --resolution 1280x720 --script <abs>/ship_probe.gd --
  <abs out dir> [--ship <id or ship .json>]`. Use absolute paths, and don't pass `--headless`:
  headless never renders or compiles shaders. In a worktree, give the worktree's copy of the
  script, and run `--import` there once first.
- **Deck plans:** `<godot> --headless --path who-knows --script <abs>/ship_plan.gd -- to-plan
  <id or ship .json> <abs out.plan>`, and `-- to-json <abs plan> <abs out\<id>.json>`.
- **The full suite** takes about 17 minutes (2,033 tests on 2026-10-08): run it in the background,
  logged to a file.
- **Desert probe:** `<godot> --path who-knows --resolution 1280x720 --script res://test/probes/desert_render.gd --
  <abs out dir> [land|cover|all]`, windowed, on p3 of system 1337. `cover` lands the starter and
  the Warden in a boulder field (the landing check in the checklist), flies low over a talus band
  and prints its `fps` lines; it exits 1 on the low, fast lines over talus, which the owner
  accepted under 120 for phase 2 (98 flown, 109 / 102 carried).
- **Combat probe:** `<godot> --path who-knows --resolution 1280x720 --script res://test/probes/combat_probe.gd -- <abs out dir>`
  (windowed). The Warden in `ENGAGE` on a jinking starter: `hit` lines by range, three `fps`
  lines, `heavy`, and the `combat_*.png` renders (*Weapons* above).
- **Duel probe:** `<godot> --path who-knows --resolution 1280x720 --script res://test/probes/duel_probe.gd --
  <abs out dir> [only=<groups>] [count=<n>] [rep=<k>] [fast]`, windowed. Groups: renders, even, skill,
  style, warden, yours, lost. `rep` is the repeat within a group, not the fight's label: `style rep=0`
  runs style 0 and its reverse, style 3. `fast` is for tuning, run as `--headless --fixed-fps 60`:
  game time only, no fps or renders; run one process a fight, side by side. A fight is capped at
  `CAP` 720 s, so a 720 is a draw, not a slow win. A full run is real time, so run it in the background.
- **Damage probes** (`who-knows/test/probes/`, run like the ship probe):
  - `damage_review.gd`: the renders to show the owner for any damage work (step 10): the port
    sections at 70%, 35% and 0% from outside, the cabin at 60%, 35% and 15% HULL;
  - `torch_render.gd`: the repair torch in hand and welding the quantum core;
  - `crash_probe.gd` (headless is fine): nose-on crashes at 3, 5 and 8 m/s, what each section
    and component took, and the cost of a section's pieces going at once.
- **Rendering without a GPU** (a cloud session): `xvfb-run -a -s "-screen 0 1280x720x24" <godot>
  --rendering-method gl_compatibility --rendering-driver opengl3 ...` renders through Mesa
  llvmpipe. Flatter than the owner's GPU, and an unlit hull is near-black: fill-light it.
- **Godot:** `D:\Godot_v4.5.1-stable_mono_win64\Godot_v4.5.1-stable_mono_win64\Godot_v4.5.1-stable_mono_win64_console.exe`.
- **Testing a real scene in GUT:**
  - load `res://scenes/flight_test.tscn` and `add_child_autofree`;
  - then `await wait_process_frames(2)` before sitting. `wait_frames` counts **physics** frames,
    and the canopy camera is placed on the first process frame.
  - `test_pilot_seat.gd` and `test_avatar_modes.gd` are the patterns to copy.

## Specs to read for depth

- `docs/superpowers/specs/2026-08-23-starter-shuttle-art-direction.md`: envelope, proportions,
  blueprint §3 and its acceptance criteria.
- `docs/superpowers/specs/2026-08-21-who-knows-slice-1-design.md` §6.1: the build rules.
- `docs/superpowers/specs/2026-09-23-ship-interior-redesign-design.md`: rooms, walls, doorways.
- `docs/superpowers/specs/2026-09-23-cockpit-pod-design.md`: the pod, the chair, standing up.
- `docs/superpowers/specs/2026-09-24-airlock-design.md`: the airlock.
- `docs/superpowers/specs/2026-09-28-ship-exterior-design.md`: the skin, fairings, windows that
  match the interior, the lights, and (last section) what the build did differently.
- `docs/superpowers/specs/2026-09-24-asteroids-design.md` §4: the floating origin.
- `docs/superpowers/specs/2026-09-27-system-skeleton-design.md`: the star system a ship flies
  in, the worlds it bumps off, and the debug hop.
- `docs/superpowers/specs/2026-09-25-bridge-computer-design.md`: the holo table, the sensors'
  course, and (§18) what was built.
- `docs/superpowers/specs/2026-09-25-flight-controls-design.md`: how the flight computer spends
  the budgets, the RCS show, and (§9.4) what the starter's layout does to the feel.
- `docs/superpowers/specs/2026-09-26-saving-design.md`: what a ship saves, and when.
- `docs/superpowers/specs/2026-10-11-ship-weapons-design.md`: the turrets, fire control, the weapons station, and (§16) what the build did differently.
- `docs/superpowers/specs/2026-10-24-hostile-ships-design.md`: sides, the pilot, how hits feel, the end of a ship, your own pilot, and (§17) what the build did differently and what is left unproved.
