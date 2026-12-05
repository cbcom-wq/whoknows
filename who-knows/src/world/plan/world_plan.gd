class_name WorldPlan
extends RefCounted

## A desert world's plan: where its seas, ranges, plateaus and canyons lie
## (docs/superpowers/specs/2026-11-19-wadis-land-design.md §5). Built once from
## a recipe, on any thread, the same on every one, and never written after:
## its dials, a map (PlanMap) of fields that sample() reads anywhere, and the
## shapes drawn on it (PlanShapes). So far the map holds the open ground, dune
## seas and gravel plains on a gentle roll, the seas sunk into it and the
## mountain ranges and plateau country raised on it, and the canyons are drawn
## through it, and buttes and small mesas stand on its open ground. Its sites
## (oases, shores, kept discs), the kept discs' weight and the bounds the
## streaming culls by come next, and last the wild oases on the best oasis sites
## (WildOasis, §9), with their stamps' levels worked out once.

enum Land { SEA, DUNES, PLAINS, PLATEAU, MOUNTAINS }

## Metres above radius where a sea's water stands: under Wadoo's lowest
## ground, -31 m.
const SEA_LEVEL := -40.0

# What sample() writes, by index (indices are added at the end, never
# reordered). Heights are metres above radius.

## The base height.
const S_BASE := 0
## Signed metres to the coast: negative at sea, INF with no sea.
const S_SHORE := 1
## The share of open ground that is dune sea, 0 to 1.
const S_DUNES := 2
## Plateau country's weight, 0 to 1, and that region's top.
const S_PLATEAU := 3
const S_PLATEAU_TOP := 4
## Mountains' weight, 0 to 1, and metres from the nearest spine (INF with
## none).
const S_MOUNTAIN := 5
const S_RIDGE := 6
## Metres from the nearest canyon's centreline over its floor's half-width (at
## most 1 on the floor, INF with none); the floor's height; the walls' top
## over the floor, metres.
const S_CANYON := 7
const S_CANYON_FLOOR := 8
const S_CANYON_RIM := 9
## A kept disc's weight, 0 to 1.
const S_KEEP := 10
## The most metres foothills stand over the base (smaller WADIS spec §6), 0
## where there are none: the hills' height where they stand tallest
## (WorldTerrain.FOOTHILL_MOST of the nearest spine's, less the flank's own
## rise), whose hills WorldTerrain draws under it.
const S_FOOTHILL := 11
## The metres the ranges lift the base at a corner (S_BASE holds it already):
## a flank, or a valley's side past it (_lay_ranges); 0 where none does.
const S_LIFT := 12
const S_SIZE := 13
## The fields land_in reads are among the first this many, S_BASE to
## S_MOUNTAIN, so a sample of only these is enough for it.
const LAND_FIELDS := S_MOUNTAIN + 1

## The open ground's base rolls this many metres either way of the radius, in
## swells about BASE_WAVE metres across: the open desert, never as low as a
## sea.
const BASE_ROLL := 25.0
const BASE_WAVE := 24000.0
## Dune seas and gravel plains lie in patches about DUNES_WAVE metres across:
## S_DUNES is 0.5 plus DUNES_CONTRAST times a noise, so most ground is plainly
## one or the other. Open ground is dune sea where S_DUNES is DUNES_FROM or
## more. A dune sea's dunes (WorldTerrain._plan_dunes) rise from none at
## DUNES_FROM to whole at DUNES_FROM + DUNES_EDGE, and stand whole across the
## rest of it. On WADIS that edge is about a kilometre wide at the median and
## never under about 350 m, so the dunes rise gently and with no step
## (test_world_plan's test_a_dune_seas_edge_is_hundreds_of_metres_wide).
const DUNES_WAVE := 30000.0
const DUNES_CONTRAST := 1.5
const DUNES_FROM := 0.5
const DUNES_EDGE := 0.1
## Low ground leans to dunes and high to gravel: S_DUNES is moved by up to this
## much, down at the roll's top and up at its bottom.
const DUNES_LOW_LEAN := 0.25

## The seas (§5.4 step 2, §7). Each grows over the map's cells from a seeded
## centre, nearest first, to its share of the surface (the `sea` dial split
## between `seas` seas), the nearness pushed in and out by a noise SHORE_WAVE
## metres across, up to SHORE_ROUGH times a round sea's radius: its bays and
## headlands.
const SHORE_WAVE := 15000.0
const SHORE_ROUGH := 0.5
## Seeded centres tried for each sea before its pin is given up on.
const SEA_TRIES := 16
## A grown sea is tidied (_tidy) at most this many times over, and must still
## cover SEA_FULL of its share.
const TIDY_PASSES := 8
const SEA_FULL := 0.97
## From the water's edge the seabed falls SHELF_DEPTH metres over SHELF_WIDTH
## (the shelf), then to the deep floor, SEA_DEEP under sea level, over
## SLOPE_WIDTH more.
const SHELF_DEPTH := 20.0
const SHELF_WIDTH := 1500.0
const SEA_DEEP := 300.0
const SLOPE_WIDTH := 6000.0
## Out of the water, land rises from sea level at the water's edge to the open
## ground over BEACH_WIDTH metres: a beach. Past it, open ground's base is
## never under sea level + LAND_ABOVE.
const BEACH_WIDTH := 1500.0
const LAND_ABOVE := 6.0
## Ground under sea level lies within this many metres of a shore: at sea, or
## at a beach's foot where the ground's detail dips. Never a puddle inland.
const PUDDLE_FROM := 2000.0

## The ranges (§5.4 step 3, §6). Each is a spine RANGE_LENGTH metres long, a
## smooth curve, with flanks RANGE_HALF_WIDTH metres either side of it; their
## sizes are drawn so their flanks cover about the `mountains` share between
## them.
const RANGE_LENGTH := Vector2(20000, 60000)
const RANGE_HALF_WIDTH := Vector2(4000, 8000)
## Metres between a spine's points, about.
const SPINE_STEP := 1000.0
## A spine turns at most RANGE_BEND radians a metre, never tighter than a circle
## 40 km in radius, as a noise RANGE_BEND_WAVE metres across bends it.
const RANGE_BEND := 1.0 / 40000.0
const RANGE_BEND_WAVE := 20000.0
## Along its spine a range stands tallest at one point and falls toward its
## ends, to RANGE_END of that; its summits and saddles rise and fall SUMMITS of
## it more, in a noise SUMMIT_WAVE metres across.
const RANGE_END := 0.3
const SUMMITS := 0.25
const SUMMIT_WAVE := 8000.0
## The first range stands the `peak` dial tall; each other RANGE_TOP_LEAST to 1
## of it.
const RANGE_TOP_LEAST := 0.6
## A range's flanks keep this many cells clear of a kept disc's blend, so no
## corner of a cell reaching into the disc has any of a range's weight. Meant in
## cells, not metres: the weight is read bilinearly from the cells' corners, so
## the room it needs is a cell's, and on a world half across it is half the metres.
const KEEP_CLEAR_CELLS := 2.0
## Seeded spines tried for each range before its rules are given up on.
const RANGE_TRIES := 32
## Radians a segment of a range is looked past by, in _spines_angle_under, over
## what it could reach: room for the 32-bit rounding of a dot product's angle.
const SPINES_PRUNE := 1e-3
## Segments of a range passed over together in _spines_angle_under.
const SPINES_BLOCK := 8
## Ranges stand in groups, with valleys between (smaller WADIS spec §6). The
## `ranges` dial's ranges are split between RANGE_GROUPS groups (how many,
## seeded, within what leaves every group 2 or 3 ranges). A group's first range
## is drawn by the rules above; each other is drawn beside one before it: its
## spine offset along that one's normal by GROUP_APART of their mean half-width,
## turned from it by at most GROUP_TURN, and wandering GROUP_WANDER of that
## half-width either way by a noise GROUP_WANDER_WAVE metres across.
const RANGE_GROUPS := Vector2i(2, 3)
const GROUP_APART := Vector2(2.2, 3.0)
const GROUP_TURN := 25.0 * PI / 180.0
const GROUP_WANDER := 0.1
const GROUP_WANDER_WAVE := 15000.0
## Foothills (WorldTerrain.FOOTHILL_BAND, S_FOOTHILL) fade out over the last
## FOOTHILL_SHORE metres before a beach, and by a kept disc: none within
## FOOTHILL_KEEP.x cells of its radius and blend (so no corner of a cell reaching
## into it has any, as KEEP_CLEAR_CELLS), whole from FOOTHILL_KEEP.y.
const FOOTHILL_SHORE := 1500.0
const FOOTHILL_KEEP := Vector2(1.5, 3.5)
## A valley between two neighbours of a group (§6) has a floor drawn from
## VALLEY_FLOOR metres: the flanks facing each other reach out to it, each by
## its share of the gap (its half-width's of the two), their lift from
## MOUNTAINS_FROM down stretched over the longer run (_lay_ranges); or, their
## feet nearer than the floor, falls short of the half-width by its share, at
## most VALLEY_SQUEEZE of the half-width. The mountains' land stays where it
## was.
const VALLEY_FLOOR := Vector2(700.0, 1000.0)
## ...and never under VALLEY_FLOOR_CELLS of the map's cells: the base is held
## at their corners, and a floor narrower is lost between them.
const VALLEY_FLOOR_CELLS := 1.5
## A valley's floor is where the ranges lift the ground (S_LIFT) under
## VALLEY_FLAT metres: a flank facing it reaches on past the floor's drawn
## edge so that it stands VALLEY_FLAT there (_valley_run), its tail under that
## lying in the floor; the tail at most VALLEY_TAIL_MOST of its run (a low
## spine's).
const VALLEY_FLAT := 10.0
const VALLEY_TAIL_MOST := 0.5
const VALLEY_SQUEEZE := 0.25
## Points either way of a spine's point its flanks' sides are told by
## (_flank_normal).
const FLANK_SMOOTH := 3
## Passes (§6): each range's spine dips to PASS_DEPTH of the higher of its
## summits within PASS_SUMMIT metres either way, in one or two places at least
## PASS_FROM of its length from either end and PASS_APART metres apart, as a
## smooth notch PASS_WIDTH metres across at half its depth. Every two
## neighbours in a group have a pass each across the valley from each other,
## within PASS_ALIGN metres.
const PASS_DEPTH := Vector2(0.4, 0.6)
const PASS_ALIGN := 2000.0
const PASS_SUMMIT := 3000.0
const PASS_WIDTH := 2000.0
const PASS_FROM := 0.2
const PASS_APART := 6000.0
## A place's mountain (smaller WADIS spec §7; `pins.mountain`, _mountain_pin):
## the first range of the first group. Its half-width is drawn from
## MOUNTAIN_HALF_WIDTH, the narrow end of RANGE_HALF_WIDTH: its nearest spine
## stands the pin's `foot` and a half-width off, and on a small world the curve
## hides a farther summit (from a 2,400 m foot, a 3 km crest 4.2-4.5 km in
## stands only about 15-18 degrees over the town's eye level on WADIS, the
## curve taking some 800 m off it). Its spine's middle
## is aimed square to the place, that far off, on a bearing: the pin's `toward`,
## or the first of MOUNTAIN_BEARINGS bearings round to keep the rules, best
## first: those whose opposite way has the most dune ground from the foot out to
## MOUNTAIN_VIEW metres (read every MOUNTAIN_VIEW_STEP), so the town looks out
## over open dunes the other way. In place of the kept disc's clearance, its
## flank's foot keeps MOUNTAIN_FOOT_SLACK.x nearer or .y farther than `foot`
## (_range_miss; spec §7: from 2.4 km, 2.0-3.0 km, never in the 2 km disc). Its
## crest stands at its middle, the spine's point nearest the place, where the
## summits' noise leans to its top over MOUNTAIN_CREST_REACH metres either way
## (_spine_heights), so its summit faces the town; no pass dips within
## MOUNTAIN_PASS_CLEAR of it (_pass_room). On the place's side its flank has no
## foothills: an escarpment (_lay_ranges).
const MOUNTAIN_HALF_WIDTH := Vector2(4000.0, 4500.0)
const MOUNTAIN_FOOT_SLACK := Vector2(400.0, 600.0)
const MOUNTAIN_BEARINGS := 72
const MOUNTAIN_VIEW := 10000.0
const MOUNTAIN_VIEW_STEP := 250.0
const MOUNTAIN_CREST_REACH := 4000.0
const MOUNTAIN_PASS_CLEAR := 6000.0
## Spurs (smaller WADIS spec §6; _spurs): short side ridges straight down a
## range's flanks, cutting them into ridges and side valleys. Along each flank
## of a spine one leaves every SPUR_EVERY metres (drawn), SPUR_LENGTH long. Each
## leaves its flank where the flank stands SPUR_HEIGHT of the spine beside it
## and runs out toward the flank's foot, ending SPUR_FOOT of the half-width
## from the spine at most and reaching past the mountains' edge (MOUNTAINS_FROM)
## at least SPUR_CROSS times as far as that edge is from where it leaves (where
## it can within SPUR_LENGTH). Path points stand about SPUR_STEP apart. A spur
## leaves SPUR_PASS_CLEAR or more from a pass along the spine, so its sides
## (which reach about 0.14 of the half-width from its line at most, ending
## SPUR_FOOT out: 1.1 km on the widest flanks) keep off the pass's line; and
## none comes within SPUR_SHORE of the water (with its sides), where the sea
## cliffs (WorldTerrain.CLIFF_LOOK) shape the ground.
const SPUR_EVERY := Vector2(2000, 5000)
const SPUR_LENGTH := Vector2(1000, 3000)
const SPUR_HEIGHT := Vector2(0.3, 0.6)
const SPUR_FOOT := 0.8
const SPUR_CROSS := 1.5
const SPUR_STEP := 500.0
const SPUR_PASS_CLEAR := 1500.0
const SPUR_SHORE := 2000.0
## The plateau country (§5.4 step 4, §6). The `plateaus` dial's share is split
## between PLATEAU_REGIONS regions (how many, seeded), each grown over the
## cells (as a sea is) from a seeded centre, and each standing at its own top
## drawn from PLATEAU_TOP, metres over the radius. A region keeps off the sea's
## cells, the ranges' flanks and the kept discs, though it may reach the coast,
## where it ends in a cliff. Its centre starts at least PLATEAU_INLAND_CELLS
## cells inland, and its outline is pushed in and out by a noise PLATEAU_WAVE
## metres across, up to PLATEAU_ROUGH times a round region's radius. Several small
## regions rather than a few big ones, so that from over open ground one is more
## often in sight (the spec's §3). PLATEAU_INLAND_CELLS is meant in cells, not
## metres: a region's reach is a share of the sphere, so it grows with the radius
## as a cell does, and three cells is the same part of a region's reach on any
## world (about 0.6 of it on WADIS).
const PLATEAU_TOP := Vector2(100.0, 400.0)
const PLATEAU_REGIONS := Vector2i(7, 10)
const PLATEAU_WAVE := 12000.0
const PLATEAU_ROUGH := 0.4
const PLATEAU_INLAND_CELLS := 3.0
## Seeded centres tried for each region; the first to fill PLATEAU_FULL of its
## share is kept, else the fullest.
const PLATEAU_TRIES := 8
const PLATEAU_FULL := 0.9
## A region is grown this much over its share: the outer half of its edge band
## is under PLATEAU_FROM, so the plateau country itself is less than its cells.
const PLATEAU_GROW := 1.2
## S_PLATEAU rises from 0 on a region's outline to 1 this many cells in (a
## smoothstep): the edge band, where terraces and towers are laid. _lay_plateaus
## knows only the two cells it is. Meant in cells: the band is counted in cells
## from the outline (and WorldTerrain's terraces climb so many to a cell), so on a
## world half across it is half as wide.
const PLATEAU_EDGE_CELLS := 2
## Plateau country is where S_PLATEAU is this or more.
const PLATEAU_FROM := 0.5

## Mountains are where S_MOUNTAIN is this or more (their flanks' foothills are
## open ground).
const MOUNTAINS_FROM := 0.5

## By Land, the most height, metres, the close-up detail (Task 10) may add over
## the plan's base on that kind of land. Task 8's bounds (bounds_of) count on it,
## and Task 10's bounds test proves the detail stays within it. Where a
## canyon's walls end, they stand at least this far over the base, so they top
## the ground there, detail and all.
const DETAIL_REACH := {Land.DUNES: 45.0, Land.PLAINS: 12.0, Land.PLATEAU: 60.0, Land.MOUNTAINS: 450.0, Land.SEA: 10.0}

## The canyons (§5.4 step 6, §6). Each of the `canyons` dial's sets out in
## plateau country (a cell of a region's flat top) or, CANYON_FROM_RANGE of the
## time, on a range's lower flank (a cell whose S_MOUNTAIN is CANYON_FLANK, so
## its floor sets out gently), and steps from cell to cell downhill to the sea:
## to the neighbour lowest by its base, plus CANYON_PULL metres a metre from the
## coast (which carries it over the open ground's roll, where it would
## otherwise stop in the first hollow), plus a seeded wander, up to
## CANYON_WANDER metres in a noise CANYON_WANDER_WAVE across. One that finds no
## lower neighbour, or is CANYON_LENGTH.y long (the cap), or is on a world with
## no sea, ends where it is, in a dry basin it digs. Of its tries, one
## CANYON_LENGTH.x long or more is liked better.
const CANYON_FLOOR_WIDTH := Vector2(150.0, 600.0)
const CANYON_DEPTH := Vector2(100.0, 400.0)
## A floor stays this far over sea level until its mouth.
const CANYON_LAND_FLOOR := 1.0
const CANYON_LENGTH := Vector2(8000.0, 60000.0)
const CANYON_FROM_RANGE := 0.3
const CANYON_FLANK := Vector2(0.1, 0.3)
const CANYON_PULL := 0.03
const CANYON_WANDER := 20.0
const CANYON_WANDER_WAVE := 15000.0
## A canyon's path is a smooth curve through its cells' middles, a point every
## CANYON_STEP metres or so, winding up to CANYON_WIND metres either side in a
## noise CANYON_WIND_WAVE across (less within half a wave of its ends, which
## stay where its cells put them). Its floor's width wanders within
## CANYON_FLOOR_WIDTH in a noise CANYON_WIDTH_WAVE across, widening to the
## widest over the last CANYON_BASIN metres of one that ends in a basin.
const CANYON_STEP := 300.0
const CANYON_WIND := 300.0
const CANYON_WIND_WAVE := 4000.0
const CANYON_WIDTH_WAVE := 8000.0
const CANYON_BASIN := 1500.0
## Its floor is the running minimum of the base less its depth (drawn from
## CANYON_DEPTH), so it never climbs toward its mouth, and stays
## CANYON_LAND_FLOOR over sea level until its mouth, where it comes down to the
## water: a beach of its own. It falls at most CANYON_GRADE a metre, so it can
## be landed on: where the base falls faster, the floor above is lowered to
## meet it, which also brings a branch down to its parent's floor.
const CANYON_GRADE := 0.1
## Its walls rise from the floor's edge, CANYON_WALL_RUN metres out for each
## metre up, to its rim: where they end, on either side, over the base and the
## DETAIL_REACH of the land there, so they stand over the ground, its detail and
## all, and leaving a canyon makes no seam. Since taller walls end farther out,
## the rim is found by looking out to where they would end and, while the
## ground there stands higher, out again, at most CANYON_RIM_LOOKS times; a
## canyon kept whose rim has not settled by then is an error (the ground there
## rises faster than the walls can). Each time, the rim is raised
## CANYON_RIM_SPARE metres past the ground it found, so on rising ground it
## settles in a few looks instead of creeping up on it.
const CANYON_WALL_RUN := 1.5
## The walls climb in steps (PlanShapes.wall_rise) CANYON_WALL_STEP metres up,
## each a near-sheer riser and then a ledge CANYON_WALL_LEDGE of the step's run:
## never under the straight wall above, and at most CANYON_WALL_STEP times
## CANYON_WALL_LEDGE over it. Where canyons meet, the one whose stepped walls
## stand lowest is the ground (PlanShapes.canyon_at).
const CANYON_WALL_STEP := 60.0
const CANYON_WALL_LEDGE := 0.5
const CANYON_RIM_LOOKS := 32
const CANYON_RIM_SPARE := 1.0
## A canyon's cells keep this many metres more than a kept disc's radius and
## blend from its place: room for its walls and its winding. Its walls are
## measured against the disc once it is drawn.
const CANYON_KEEP_CLEAR := 4000.0
## Seeded heads tried for each canyon (and branch, and canyon-and-beach pairs
## for to_beach); the first whose canyon keeps clear of the kept discs and the
## other canyons, reaches the sea and is long enough is kept, else the nearest
## miss.
const CANYON_TRIES := 24
## Where no canyon opens on a beach (a shore with no range's flank or plateau
## in it), the nearest is rerouted from its path to one: stepped down over the
## land with this many metres a metre from the beach added to each cell, enough
## to carry it over any ground between (its floor stays the running minimum, so
## where the ground rises it only cuts deeper).
const CANYON_BEACH_PULL := 1.0
## How many branches a world's canyons are drawn, seeded. Each sets out, as a
## canyon does, CANYON_BRANCH_FROM metres from a point of its parent's path, and
## steps down to it. One that breaks a rule is left out: where its parents run
## on low ground, near no plateau, a head standing CANYON_DEPTH.x over their
## floor is rare (ZEKES-59, seed 458: 1 in some 90 heads), and a world may have
## fewer branches than drawn. Only one whose canyons have none keeps the nearest
## miss, with an error.
const CANYON_BRANCHES := Vector2i(1, 2)
const CANYON_BRANCH_FROM := Vector2(4000.0, 12000.0)
## The lab's canyon (smaller WADIS spec §7; `pins.lab_canyon`, _lab_canyon_pin;
## PlanCanyons.lab_canyon, lab_canyon): on a world whose design pins one by a
## place with a mountain (mountain_range), a canyon of its own besides the
## dial's, drawn after them and their branches, and taking none. Its head is cut
## into the mountain's flank on the place's side, in the hollow between two
## spurs there (or a fold under the spine), LAB_HEAD_SPARE short of the pin's
## `within` from the place, or LAB_HEAD_STEP lower for each of LAB_HEADS - 1
## more heads; in each of the LAB_GAPS gaps between spurs nearest the place, the
## one facing it last (it mostly lies in the place's sight; PlanCanyons._lab_heads).
## From a head it runs straight, a point every LAB_STEP metres, on one of
## LAB_BEARINGS bearings evenly within LAB_TURN either way of the way
## down to the place, for one of LAB_LENGTHS lengths evenly in LAB_LENGTH: at
## least 200 candidates a head. Its floor stands CANYON_DEPTH.x under the base,
## held as every canyon's, and falls at most LAB_GRADE a metre from its head
## (30 degrees: walkable); it ends in a dry basin, its depth easing to nothing
## over its last LAB_OPEN metres, so its mouth opens on the ground there (a
## walk in, not a pit held at sea level + CANYON_LAND_FLOOR). The candidate kept misses its
## rules by the fewest metres: its walls clear of the kept discs and the other
## canyons' cells, none of it at sea, its mouth at the mountain's foot or past
## it (the flank's weight there LAB_MOUTH or less) and off any plateau, its
## floor there not held at CANYON_LAND_FLOOR, its rim settled. It is exempt from CANYON_KEEP_CLEAR, the beach, a head in
## plateau country or on CANYON_FLANK, and CANYON_LENGTH.x. Of equals, the
## highest head, then the lowest walls. A rim on a flank settles only where the
## ground across the canyon rises slower than its walls (1 / CANYON_WALL_RUN),
## and on a range's mountains it must top DETAIL_REACH's 450 m besides, so up
## there it climbs the flank for kilometres: each candidate's rim is foreseen
## from the ground LAB_SIDE either side of each point, and one whose ground
## rises across at LAB_SETTLE of its walls' rise or more looks unsettled there.
## Of a head's candidates that look to miss nothing, the first LAB_TRIES are
## drawn whole until one misses nothing and is hidden and a walk (below).
const LAB_HEAD_SPARE := 600.0
const LAB_GAPS := 3
const LAB_HEADS := 4
const LAB_HEAD_STEP := 400.0
const LAB_STEP := 200.0
const LAB_BEARINGS := 21
const LAB_TURN := deg_to_rad(60.0)
const LAB_LENGTHS := 10
const LAB_LENGTH := Vector2(1000.0, 4000.0)
const LAB_GRADE := tan(deg_to_rad(30.0))
const LAB_OPEN := 800.0
const LAB_MOUTH := 0.1
const LAB_SIDE := 500.0
const LAB_SETTLE := 0.75
const LAB_TRIES := 8
## Hidden from the place (smaller WADIS spec §7; PlanCanyons._lab_reach): its
## floor's centreline every LAB_HIDDEN_STEP metres for its first LAB_HIDDEN, at
## LAB_SEEN_AT metres over the floor, is out of sight of an eye LAB_EYE over the
## place's pad, by the ground alone (PlanReach.seen). The search reads every
## LAB_SIGHT_STRIDE'th point of a line of sight, and needs the ground to stand
## LAB_HIDE_SPARE over it, so what the plan puts down after (buttes, oases) does
## not undo it.
const LAB_HIDDEN := 1000.0
const LAB_HIDDEN_STEP := 25.0
const LAB_SEEN_AT := 1.0
const LAB_EYE := 1.6
const LAB_SIGHT_STRIDE := 5
const LAB_HIDE_SPARE := 2.0
## A walk from the place (PlanReach.walk, its WALK_ numbers): from its kept disc's
## edge on the bearing to the lab site's open floor, to its middle. The search
## gives up on one after stepping from LAB_WALK_CELLS cells (WADIS's steps from
## some 240 for its 1.8 km; one that must find its way round a canyon's walls, a
## thousand or two), so a candidate with no walk costs the build a bounded time.
const LAB_WALK_CELLS := 2000
## The lab's site (PlanSites.lab_site_of, lab_site): a stretch LAB_WALL metres
## long of the canyon's wall within LAB_HIDDEN of its head, its middle at least
## LAB_SITE_FROM from the head (off the head's rounded end), looked for every
## LAB_SITE_STEP, where the wall stands LAB_WALL_HEIGHT or more; beside it,
## LAB_SKY_GAP in from the wall's foot, open floor LAB_SKY across (the landing
## well of a 45 x 14 x 10 m ship). Nothing the plan or a place puts down comes
## within LAB_CLEAR of it (its reach and all), and no canyon grove within
## LAB_GROVE_CLEAR: its ground stays bare rock and sand.
const LAB_WALL := 80.0
const LAB_WALL_HEIGHT := 40.0
const LAB_SITE_FROM := 100.0
const LAB_SITE_STEP := 20.0
const LAB_SKY := 60.0
const LAB_SKY_GAP := 5.0
const LAB_CLEAR := 100.0
const LAB_GROVE_CLEAR := 400.0
## A canyon's path is listed near the cells in runs of this many segments
## (_list_canyon).
const LIST_RUN := 8

## The buttes and small mesas on open ground (§6, Checkpoint 1; PlanButtes stands
## them). The `buttes` dial's count per 1,000 km² of open desert (the dials' open
## share of the sphere), rounded to a whole one, stand alone or in groups. A group
## starts only BUTTE_APART metres or more from every butte standing, so they
## spread over the open ground rather than bunch: the horizon (§3) wants one in
## sight from most of it, and lone ones are seen from more of it than a group's
## are. Of each group, BUTTE_LONE of the time one alone, else BUTTE_GROUP of them,
## each after the first BUTTE_SPREAD metres from the first, on a seeded bearing. Each
## stands BUTTE_HEIGHT metres over its base, BUTTE_TALL of them tall buttes whose
## top's corners stand BUTTE_RADIUS times their height from their middle, the rest
## small mesas, MESA_RADIUS times. Its top has BUTTE_SIDES corners, evenly round
## by bearing, each jittered in or out by up to BUTTE_JITTER of its radius, and
## stretched along a seeded heading up to BUTTE_STRETCH times as long as it is
## wide (its area kept), so no top is round.
const BUTTE_LONE := 0.75
const BUTTE_APART := 5000.0
const BUTTE_GROUP := Vector2i(2, 3)
const BUTTE_SPREAD := Vector2(800.0, 2500.0)
const BUTTE_HEIGHT := Vector2(60.0, 200.0)
const BUTTE_TALL := 0.3
const BUTTE_RADIUS := Vector2(0.5, 1.5)
const MESA_RADIUS := Vector2(2.0, 4.0)
const BUTTE_SIDES := Vector2i(6, 9)
const BUTTE_JITTER := 0.18
const BUTTE_STRETCH := 1.6
## A butte's flat top stands over its base (its middle's S_BASE) by its height;
## its sheer face runs BUTTE_FACE of its height out past the top's edge, down to
## BUTTE_SKIRT of its height, where its apron eases down onto the ground round it
## over BUTTE_APRON more (PlanShapes.butte_rise, WorldTerrain._butte). Boulders
## gather (WorldTerrain.in_talus) from the face's foot BUTTE_TALUS of its height
## out. The dunes and the plains' roll are banked down to the face's foot: they
## stand no higher over the base than BUTTE_BANK a metre out from it. A butte
## reaches BUTTE_SAND metres or more past its face, where the bank stands
## BUTTE_BANK * BUTTE_SAND (52.5 m) over the base, over the tallest dune
## (WorldTerrain.DUNE_HEIGHT, 40 m), so the ground is whole there; and the bank
## climbs less steeply than a dune's lee face (to about 0.47 a metre), so it
## makes the ground no steeper. The dunes' lee faces' dust comes back over
## BUTTE_SAND too.
const BUTTE_FACE := 0.12
const BUTTE_SKIRT := 0.12
const BUTTE_APRON := 0.4
const BUTTE_TALUS := 0.8
const BUTTE_SAND := 150.0
const BUTTE_BANK := 0.35
## Every cell within BUTTE_CLEAR metres past a butte's reach has no range's or
## plateau's weight at its corners and no canyon listed near it, and is
## BUTTE_SHORE metres or more from the water at every corner (past the beach); and
## its reach keeps BUTTE_CLEAR past every kept disc's radius and blend. A site
## (§5.5) keeps SITE_RADIUS and BUTTE_SITE_CLEAR more from a butte's reach.
const BUTTE_CLEAR := 500.0
const BUTTE_SHORE := 2000.0
const BUTTE_SITE_CLEAR := 300.0
## Groups tried, at most, for each butte the dial asks for.
const BUTTE_TRIES := 40

## The kept discs (§5.6): a disc's weight (keep_weight) is 1 within its radius
## and eases to 0 over its blend, and the ground inside it stays as it always
## was, so its bounds are today's desert's range, KEPT_LOW to KEPT_HIGH metres.
## The weight is exactly 1 and exactly 0 within KEEP_SNAP metres of the disc's
## radius and of its blend's end (where a smoothstep is flat), so rounding in a
## great-circle distance never leaves a hair of weight. A point more than
## KEEP_CULL metres past a blend's end is passed over by its dot alone.
const KEEP_SNAP := 0.001
## A point by its dot alone at least KEEP_INSIDE metres inside a disc's radius
## (in the cosine of that angle) has weight 1: past every rounding of the dot or
## of the unit direction's length by far, so the same weight as the great
## circle's metres give, with no arc tangent (Task 14: every height in a kept
## disc asks it).
const KEEP_INSIDE := 1.0
const KEEP_CULL := 10.0
const KEPT_LOW := -60.0
const KEPT_HIGH := 300.0

## The sites (§5.5). Each kind is listed best first (PlanSite.rank). An oasis
## site is a cell's middle on dune or gravel ground at least OASIS_SHORE_MIN
## metres from the water, no steeper than OASIS_LEVEL_MAX, at least
## OASIS_SPACING metres from any other.
## A site's `level` is the base's rise from its middle to the farthest of eight
## points SITE_RADIUS metres round, over SITE_RADIUS, over SITE_ROUGH_SLOPE.
## A candidate is favoured (rank less by OASIS_FAVOUR for each) beside a canyon,
## at a range's foot (some mountain weight but not mountains), within
## OASIS_COAST metres of the shore, or, among dunes, in a hollow (the cell's
## base OASIS_HOLLOW metres or more under the mean of the base at the cells
## OASIS_HOLLOW_REACH off each way along the face's grid, PlanSites.hollow_cells,
## and over a face's edge for a candidate near one).
## The hollow's reach is meant in metres: it reads the open ground's roll, whose
## swells are BASE_WAVE metres across on any world; 4,000 m is the three cells it
## was on WADIS 55 km across. A low base ranks better by up to OASIS_LOW_RANK,
## over the roll's whole height.
const SITE_RADIUS := 500.0
const SITE_ROUGH_SLOPE := 0.1
const OASIS_SPACING := 4000.0
const OASIS_SHORE_MIN := 300.0
const OASIS_LEVEL_MAX := 0.25
## An oasis site is looked for among every SITE_STRIDEth cell each way; the
## `oases` dial's count and OASIS_EXTRA more are listed. The stride is meant in
## cells: the search's grain, finer on a smaller world and never coarser than
## OASIS_SPACING. A cell's level (SITE_ROUGH_SLOPE over its edge) is a slope, the
## same at any cell's size.
const SITE_STRIDE := 2
const OASIS_EXTRA := 4
const OASIS_FAVOUR := 0.15
const OASIS_COAST := 4000.0
const OASIS_HOLLOW := 1.0
## Metres off each way a dune candidate's hollow is read (meant in metres; see the
## sites' paragraph above SITE_RADIUS), in whole cells: PlanSites.hollow_cells.
const OASIS_HOLLOW_REACH := 4000.0
const OASIS_LOW_RANK := 0.4
## A shore site is a cell's middle 0 to SHORE_SITE_REACH metres from the water,
## no rougher than SHORE_LEVEL_MAX, at least SHORE_SPACING metres from any
## other, at most SHORE_MAX of them.
const SHORE_SITE_REACH := 400.0
const SHORE_LEVEL_MAX := 0.6
const SHORE_SPACING := 2000.0
const SHORE_MAX := 32
## The wild oases (§9): the `oases` dial's best oasis sites whose ground under
## the floor stands WILD_DRY metres or more over the sea (the pool's basin and
## the floor's pull to its mean stay out of the water), each through
## WildOasis.make, numbered in that order.
const WILD_DRY := 5.0
## The give-way order's limits (smaller WADIS spec §7, §8), metres. Rule 4: the
## near oasis within OASIS_NEAR of the pinned place, or the best within
## OASIS_NEAR_GIVE. Rule 5: dune sea DUNE_SEA deep away from the mountain, or
## DUNE_SEA_GIVE. Rule 6: the shore SHORE_GIVE_MAX off at most.
const OASIS_NEAR := 5000.0
const OASIS_NEAR_GIVE := 8000.0
const DUNE_SEA := 4000.0
const DUNE_SEA_GIVE := 3000.0
const SHORE_GIVE_MAX := 25000.0

var dials: PlanDials
## One line per rule near a pinned place that gave way (smaller WADIS spec §7's
## give-way order), "rule N: what, and by how much"; empty where every rule held.
## Written while the plan is built, only read after.
var gives := PackedStringArray()
## Metres above radius of the sea's water: SEA_LEVEL, or -INF with no sea.
var sea_level := -INF
var map: PlanMap
var shapes: PlanShapes
## The places set aside, by kind, best first within each (PlanSite).
var sites: Array[PlanSite] = []
## The index in shapes.ranges of the place's mountain (`pins.mountain`;
## _mountain_pin), -1 on a world with none.
var mountain_range := -1
## The index in shapes.canyons of the lab's canyon (`pins.lab_canyon`;
## PlanCanyons.lab_canyon), -1 on a world with none.
var lab_canyon := -1
## The lab's site on it (PlanSite.Kind.LAB; PlanSites.lab_site_of), also listed
## in `sites`; null on a world with no lab canyon, or none with room for one.
var lab_site: PlanSite
## The terrain WorldPlan.build makes over the plan for the lab canyon's search,
## then its wild oases and groves: held only while the plan is built.
var _terrain: WorldTerrain
## The wild oases, best site first: each WildOasis.make's {"place", "stamps",
## "layout"}, its stamps the levelled ones in `stamps`.
var wild: Array[Dictionary] = []
## The palm groves along the canyon floors (§9.1), canyon by canyon, head to mouth:
## each CanyonGrove.make's {"place", "layout", "canyon"}. They add no stamps.
var groves: Array[Dictionary] = []
## The wild oases' stamps, outer first, an oasis after another, each FLATTEN's
## level worked out (by _wild_oases): WorldTerrain takes them after the
## recipe's, sampling for none.
var stamps: Array[TerrainStamp] = []
## The kept discs, by keep: its direction, radius and blend, and the cosine of
## the angle KEEP_CULL metres past its blend's end.
var _keep_dirs := PackedVector3Array()
var _keep_radius := PackedFloat64Array()
var _keep_blend := PackedFloat64Array()
var _keep_cull := PackedFloat64Array()
## By keep, the cosine of the angle KEEP_INSIDE metres inside its radius.
var _keep_inside := PackedFloat64Array()
## One cap holding every kept disc, blend and KEEP_CULL and all: its centre and
## the cosine of its angular radius. Past it keep_weight is 0, so a caller asking
## per height may pass over by one dot. With no keeps, it holds nothing.
var keeps_centre := Vector3.ZERO
var keeps_cos := 2.0
## By cell number, its middle and its share of the unit sphere: the map's
## (PlanMap.cell_centres, cell_areas), _cell_centre's and _cell_area's to the bit.
var _centres := PackedVector3Array()
var _areas := PackedFloat64Array()
## While a sea or a plateau region is grown (_seas, _plateaus): by cell, its
## middle and the part of its growing priority every attempt shares, once
## worked out (_cell_known 1). Empty otherwise.
var _cell_mid := PackedVector3Array()
var _cell_term := PackedFloat64Array()
var _cell_known := PackedByteArray()

static func build(recipe: WorldRecipe) -> WorldPlan:
	var p := WorldPlan.new()
	p.dials = PlanDials.roll(recipe.seed, recipe.radius_m)
	p.dials.pin(recipe.plan_pins)
	p.sea_level = SEA_LEVEL if p.dials.sea > 0.0 else -INF
	p.map = PlanMap.new(S_SIZE)
	p._centres = p.map.cell_centres()
	p._areas = p.map.cell_areas()
	p.shapes = PlanShapes.new()
	p.shapes.radius_m = recipe.radius_m
	var dirs := p._corner_dirs()
	var copies := p.map.corner_copies()
	var shore := p._seas(recipe, dirs, copies)
	p._open_ground(recipe, dirs, shore)
	p._ranges(recipe, dirs, shore, copies)
	p._spurs(recipe, dirs, shore)
	p._plateaus(recipe, dirs, shore, copies)
	for keep: Dictionary in recipe.keeps:
		p._keep_dirs.append(keep.dir)
		p._keep_radius.append(keep.radius)
		p._keep_blend.append(keep.blend)
		p._keep_cull.append(cos(minf((keep.radius + keep.blend + KEEP_CULL) / recipe.radius_m, PI)))
		p._keep_inside.append(cos(maxf(keep.radius - KEEP_INSIDE, 0.0) / recipe.radius_m))
	p._keeps_cap()
	p._canyons(recipe, dirs)
	# The map is whole from here: its corners' values serve the buttes, the
	# sites and the bounds.
	var values := PlanBounds.corner_values(p.map)
	PlanButtes.new(p).stand(recipe, dirs, values)
	p.shapes.pack_near()
	p.sites = PlanSites.new(p).list(recipe, dirs, values)
	PlanBounds.new(p).set_bounds(recipe, dirs, values)
	# The lab canyon's search made the terrain before the buttes and the bounds.
	var terrain := p._terrain
	p._terrain = null
	if terrain == null:
		terrain = WorldTerrain.new(recipe, p)
	else:
		terrain.replan()
	p._wild_oases(recipe, terrain)
	for i in p.shapes.canyons.size():
		p.groves.append_array(CanyonGrove.make(p, i, recipe.seed, terrain))
	return p

## Makes the wild oases (`wild`) and their stamps (`stamps`): on the `oases`
## dial's best oasis sites dry enough (WILD_DRY), their levels worked out over
## the plan as it stands without them by a terrain of its own (with the
## recipe's stamps, which apply first), so the same on every thread and never
## worked out again.
func _wild_oases(recipe: WorldRecipe, terrain: WorldTerrain) -> void:
	var near := _near_oasis(recipe, terrain)
	for site in sites:
		if wild.size() >= dials.oases:
			break
		if site.kind != PlanSite.Kind.OASIS or site == near:
			continue
		_make_wild(site, recipe, terrain)

## The first wild oasis (rule 4; `pins.oasis`): of the oasis sites within the
## pin's reach, off the mountain's flank and dry (WILD_DRY), the best within
## `within` metres of the place, else within OASIS_NEAR_GIVE with a give. It is
## made as wild oasis 0. Gives its site, or null (no pin, or none fits, with a
## give recorded).
func _near_oasis(recipe: WorldRecipe, terrain: WorldTerrain) -> PlanSite:
	var pin := oasis_pin(recipe)
	if pin.is_empty():
		return null
	for reach: float in [pin.within, OASIS_NEAR_GIVE]:
		for site in sites:
			if site.kind != PlanSite.Kind.OASIS:
				continue
			var m: float = site.dir.angle_to(pin.dir) * recipe.radius_m
			if m > reach or not off_flank(site.dir) or not _make_wild(site, recipe, terrain):
				continue
			if m > pin.within:
				gives.append("rule 4: the near oasis stands %.0f m from %s, %.0f m past its %.0f m" % [
					m, pin.place, m - pin.within, pin.within])
			return site
	gives.append("rule 4: no oasis site within %.0f m of %s" % [OASIS_NEAR_GIVE, pin.place])
	return null

## Makes `site`'s wild oasis, numbered by those made, if its floor is dry.
## Gives whether it did.
func _make_wild(site: PlanSite, recipe: WorldRecipe, terrain: WorldTerrain) -> bool:
	var o := WildOasis.make(site, recipe.seed, wild.size(), recipe.radius_m)
	var made: Array[TerrainStamp] = o.stamps
	if not _dry(terrain, made[0]):
		return false
	o["stamps"] = terrain.take_stamps(made)
	stamps.append_array(o.stamps)
	wild.append(o)
	return true

## True if `d` is off a range's flank: no S_MOUNTAIN, S_LIFT or S_FOOTHILL there.
func off_flank(d: Vector3) -> bool:
	return map.at(S_MOUNTAIN, d) <= 0.0 and map.at(S_LIFT, d) <= 0.0 and map.at(S_FOOTHILL, d) <= 0.0

## Whether the ground under `floor_stamp`'s flat part, where its level is
## sampled, stands WILD_DRY or more over the sea (always, with no sea).
func _dry(terrain: WorldTerrain, floor_stamp: TerrainStamp) -> bool:
	if sea_level == -INF:
		return true
	for d in floor_stamp.level_samples(terrain.radius):
		if terrain.height_at(d) < sea_level + WILD_DRY:
			return false
	return true

## Every field at `d` into `out` (S_SIZE long, the caller's own): allocates
## nothing. The map holds all but the canyon's, which are worked out here
## (PlanShapes.canyon_at): a floor a few hundred metres wide is too fine for the
## map's corners. The kept discs' weight is worked out here too (keep_weight),
## exactly, not read from the map.
func sample(d: Vector3, out: PackedFloat64Array) -> void:
	var u := d.normalized()
	var canyon := shapes.canyon_at(u, map.sample(u, out))
	out[S_CANYON] = canyon.x
	out[S_CANYON_FLOOR] = canyon.y
	out[S_CANYON_RIM] = canyon.z
	out[S_KEEP] = keep_weight(u)

## The most any kept disc weighs at the unit direction `d`: 1 within its
## radius, easing (a smoothstep) to 0 over its blend by great-circle metres from
## its place, 0 beyond. Exact, from any thread; allocates nothing. The metres
## are worked out in 64-bit floats from d's components: Vector3.angle_to works
## in 32-bit ones, a few millimetres out on WADIS, and the ease is asked metre
## by metre.
func keep_weight(d: Vector3) -> float:
	var best := 0.0
	for n in _keep_dirs.size():
		var k := _keep_dirs[n]
		var dot := d.x * k.x + d.y * k.y + d.z * k.z
		if dot < _keep_cull[n]:
			continue
		if dot >= _keep_inside[n]:
			return 1.0
		var cx := d.y * k.z - d.z * k.y
		var cy := d.z * k.x - d.x * k.z
		var cz := d.x * k.y - d.y * k.x
		var metres := atan2(sqrt(cx * cx + cy * cy + cz * cz), dot) * shapes.radius_m
		var radius := _keep_radius[n]
		if metres <= radius + KEEP_SNAP:
			return 1.0
		var edge := radius + _keep_blend[n]
		if metres < edge - KEEP_SNAP:
			best = maxf(best, 1.0 - smoothstep(radius, edge, metres))
	return best

## Sets keeps_centre and keeps_cos from the kept discs: the cap round their
## middle out to the farthest of them, the whole sphere if that is past PI.
func _keeps_cap() -> void:
	if _keep_dirs.is_empty():
		return
	var middle := Vector3.ZERO
	for k in _keep_dirs:
		middle += k
	if middle.length_squared() < 1e-12:
		keeps_cos = -2.0
		return
	var centre := middle.normalized()
	var widest := 0.0
	for n in _keep_dirs.size():
		widest = maxf(widest, centre.angle_to(_keep_dirs[n]) + acos(clampf(_keep_cull[n], -1.0, 1.0)))
	keeps_centre = centre
	keeps_cos = cos(widest) if widest < PI else -2.0

## SEA at or past the water's edge; MOUNTAINS on a range's upper flanks;
## PLATEAU on a plateau's body; else what the open ground is.
func land_at(d: Vector3) -> Land:
	var f := PackedFloat64Array()
	f.resize(LAND_FIELDS)
	map.sample(d, f, LAND_FIELDS)
	return land_in(f)

## What land_at gives, from `f`, a sample's fields (its first LAND_FIELDS at
## least).
static func land_in(f: PackedFloat64Array) -> Land:
	if f[S_SHORE] <= 0.0:
		return Land.SEA
	if f[S_MOUNTAIN] >= MOUNTAINS_FROM:
		return Land.MOUNTAINS
	if f[S_PLATEAU] >= PLATEAU_FROM:
		return Land.PLATEAU
	return Land.DUNES if f[S_DUNES] >= DUNES_FROM else Land.PLAINS

## Great-circle metres from `d` to the nearest shore: negative at sea, INF on a
## world with no sea.
func nearest_shore_m(d: Vector3) -> float:
	return map.at(S_SHORE, d)

## Vector2(least, most) height of the ground under the quadtree node `key`.
func bounds_of(key: Vector4i) -> Vector2:
	return map.bounds_of(key)

## Every corner's direction, by k as PlanMap numbers them.
func _corner_dirs() -> PackedVector3Array:
	return map.corner_dirs()

## Fills the map with the open ground, sunk into its seas: the base's roll
## and the dunes' patches, from noises of the plan's own that live only while
## it is built, and the coast (_coast) by `shore`, each corner's metres to the
## nearest shore (by k). The fields with nothing in them yet hold their none:
## INF to a spine and a canyon, and no weight.
func _open_ground(recipe: WorldRecipe, dirs: PackedVector3Array, shore: PackedFloat32Array) -> void:
	var roll := _noise(recipe, &"plan_base", BASE_WAVE, 3)
	var dunes := _noise(recipe, &"plan_dunes", DUNES_WAVE, 2)
	var sea := sea_level > -INF
	if not sea:
		map.fill(S_SHORE, INF)
	map.fill(S_RIDGE, INF)
	map.fill(S_CANYON, INF)
	var count := dirs.size()
	var bases := PackedFloat32Array()
	bases.resize(count)
	var patches := PackedFloat32Array()
	patches.resize(count)
	for k in count:
		var d := dirs[k]
		var rolled := clampf(roll.get_noise_3dv(d), -1.0, 1.0)
		var base := BASE_ROLL * rolled
		if sea:
			var s := shore[k]
			# Past the beach, as _coast gives it, without the call.
			base = _coast(base, s) if s < BEACH_WIDTH else maxf(base, sea_level + LAND_ABOVE)
		bases[k] = base
		patches[k] = clampf(0.5 + DUNES_CONTRAST * dunes.get_noise_3dv(d) - DUNES_LOW_LEAN * rolled, 0.0, 1.0)
	if sea:
		map.set_field(S_SHORE, shore)
	map.set_field(S_BASE, bases)
	map.set_field(S_DUNES, patches)

## The base `shore` metres from the coast (negative at sea) where the open
## ground's would be `open`: sea level at the water's edge, rising over a beach
## to the open ground (never under LAND_ABOVE over the water), or falling
## through the shelf and the slope to the deep floor.
func _coast(open: float, shore: float) -> float:
	if shore >= 0.0:
		return lerpf(sea_level, maxf(open, sea_level + LAND_ABOVE), smoothstep(0.0, BEACH_WIDTH, shore))
	var out := -shore
	return sea_level - SHELF_DEPTH * minf(out / SHELF_WIDTH, 1.0) \
		- (SEA_DEEP - SHELF_DEPTH) * smoothstep(SHELF_WIDTH, SHELF_WIDTH + SLOPE_WIDTH, out)

## Grows the dials' seas into shapes.seas (§5.4 step 2) and gives back each
## corner's signed metres to the nearest shore, by k: INF everywhere on a world
## with no sea (and sea_level -INF if no sea found room). Each sea grows from
## the first of a seeded run of centres whose sea fills its share clear of
## every kept disc and of the other seas and, for a world whose design pins the
## shore (`pins.sea_shore`), puts the first sea's nearest shore within the
## pin's reach of the pinned place (any other only no nearer). If none does,
## that is an error, and the nearest miss is kept. `copies` are each face-edge
## corner's copies (PlanMap.corner_copies).
func _seas(recipe: WorldRecipe, dirs: PackedVector3Array, copies: Dictionary) -> PackedFloat32Array:
	var shore := PackedFloat32Array()
	shore.resize(dirs.size())
	shore.fill(INF)
	if dials.sea <= 0.0:
		return shore
	var radius := recipe.radius_m
	var share := dials.sea / dials.seas
	var area := 4.0 * PI * share
	# A round sea of that share reaches this far from its centre, metres.
	var reach := acos(1.0 - 2.0 * share) * radius
	var rough := SHORE_ROUGH * reach
	var noise := _noise(recipe, &"plan_shore", SHORE_WAVE, 3)
	var rng := WorldSeed.rng(recipe.seed, &"plan_seas")
	var pin := _shore_pin(recipe)
	var pin_cell := PlanShapes.cell_index(map.cell_of(pin.dir)) if pin else -1
	var step := CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH) / 8.0
	var taken := PackedByteArray()
	taken.resize(CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS)
	taken.fill(0)
	# By k: the k standing for a corner and all its copies, and by that k how
	# many cells meet there (4, or 3 at a cube's corner).
	var canon := _canon(copies, dirs.size())
	var full := PackedByteArray()
	full.resize(dirs.size())
	full.fill(4)
	for k: int in copies:
		var group: PackedInt32Array = copies[k]
		if group.size() == 3:
			full[group[0]] = 3
	_cell_terms(taken.size())
	for s in dials.seas:
		# The first sea is aimed at the pin; any other only keeps off it.
		var aimed := pin and s == 0
		var aim: float = (pin.within.x + pin.within.y) * 0.5 + reach if aimed else 0.0
		var best := {}
		var best_miss := INF
		for attempt in SEA_TRIES:
			var centre := _toward(pin.dir, aim / radius, rng.randf() * TAU) if aimed else _anywhere(rng)
			var priority := func(c: int) -> float:
				# A cell's middle and its roughness (INF where a kept disc is), the
				# same for every attempt, worked out once (_cell_terms).
				if _cell_known[c] == 0:
					var at := _centres[c]
					_cell_mid[c] = at
					_cell_term[c] = rough * (1.0 + clampf(noise.get_noise_3dv(at), -1.0, 1.0)) \
						if _clear_of_keeps(recipe, at) else INF
					_cell_known[c] = 1
				var term := _cell_term[c]
				if term == INF:
					return INF
				return _cell_mid[c].angle_to(centre) * radius + term
			var start := PlanShapes.cell_index(map.cell_of(centre))
			if taken[start] != 0 or priority.call(start) == INF:
				continue
			var grown := _grow(start, area, priority, step, taken, dirs)
			var cells := _tidy(grown.cells, priority, taken, canon, full)
			var got := 0.0
			for c in cells:
				got += _areas[c]
			var miss := 0.0 if got >= area * SEA_FULL else 1e9
			if pin:
				var near := _shore_from(pin.dir, pin_cell, cells, dirs) * radius
				miss += maxf(pin.within.x - near, 0.0)
				if aimed:
					miss += maxf(near - pin.within.y, 0.0)
					aim += (pin.within.x + pin.within.y) * 0.5 - near
			if miss < best_miss:
				best = {"cells": cells, "centre": centre}
				best_miss = miss
			if miss == 0.0:
				break
		if best_miss > 0.0:
			var near_m: float = best.get("near", INF)
			if aimed and best_miss < 1e9 and near_m <= SHORE_GIVE_MAX:
				# Rule 6 gives way: the shore stands past the pin's reach, within the most.
				gives.append("rule 6: the sea's shore stands %.0f m from %s, %.0f m past its %.0f m" % [
					near_m, pin.place, near_m - pin.within.y, pin.within.y])
			else:
				push_error("WorldPlan: no centre for sea %d of %s fills its share clear of its kept discs%s; kept the nearest miss" % [
					s + 1, recipe.name, " and of its sea_shore pin" if pin else ""])
		if best.is_empty():
			continue
		shapes.seas.append(best)
		_take(best.cells, taken)
	_cell_terms(0)
	if shapes.seas.is_empty():
		sea_level = -INF
		return shore
	return _shore_field(dirs, copies, canon, full, radius)

## Readies _cell_mid, _cell_term and _cell_known for `cells` cells, none worked
## out; 0 empties them.
func _cell_terms(cells: int) -> void:
	_cell_mid.resize(cells)
	_cell_term.resize(cells)
	_cell_known.resize(cells)
	_cell_known.fill(0)

## The design's pin on the sea's shore (§5.3): {"place", "dir", "within":
## Vector2(least, most) metres from the place to the nearest shore}, or {} if
## it pins none (or names no place on this world).
static func _shore_pin(recipe: WorldRecipe) -> Dictionary:
	var pins: Variant = recipe.plan_pins.get("pins", {})
	var pin: Variant = pins.get("sea_shore") if pins is Dictionary else null
	if not pin is Dictionary:
		return {}
	var place := StringName(str(pin.get("place", "")))
	var within: Variant = pin.get("within", [])
	if not recipe.pin_places.has(place) or not within is Array or within.size() != 2:
		return {}
	return {"place": place, "dir": recipe.pin_places[place], "within": Vector2(float(within[0]), float(within[1]))}

## Grows one body of cells from cell `start` until it covers `area` (of the
## unit sphere) or can grow no further. Of the free cells (taken 0) beside it,
## the one with the lowest priority(cell), to within `step`, joins next; one
## whose priority is INF never does. So it is one connected body by
## construction. Gives back {"cells": PackedInt32Array, "area": float}.
func _grow(start: int, area: float, priority: Callable, step: float, taken: PackedByteArray,
		dirs: PackedVector3Array) -> Dictionary:
	var seen := PackedByteArray()
	seen.resize(taken.size())
	seen.fill(0)
	seen[start] = 1
	# The queue: Dial's buckets, threaded through flat arrays, `step` wide (by
	# bucket its last entry, -1 when empty, `head`; by entry its cell and the
	# bucket's entry before it, `item` and `after`; no bucket under `low` holds
	# one). It gives back the cell with the lowest priority first, to within
	# `step`, in a fixed order among those that close, so a body grows the same
	# on every machine. Written out here, not a class: this runs once a cell.
	var head := PackedInt32Array()
	var item := PackedInt32Array()
	var after := PackedInt32Array()
	var low := 0
	var b := int(priority.call(start) / step)
	head.resize(b + 256)
	head.fill(-1)
	item.append(start)
	after.append(-1)
	head[b] = 0
	var cells := PackedInt32Array()
	var got := 0.0
	var near := PackedInt32Array()
	near.resize(4)
	var n := PlanMap.CELLS
	while got < area:
		# queue.pop(), written out.
		var c := -1
		while low < head.size():
			var e := head[low]
			if e >= 0:
				head[low] = after[e]
				c = item[e]
				break
			low += 1
		if c < 0:
			break
		cells.append(c)
		got += _areas[c]
		# _cell_neighbours, written out away from a face's edge.
		var i := c % n
		var j := (c / n) % n
		if i > 0 and j > 0 and i < n - 1 and j < n - 1:
			near[0] = c + 1
			near[1] = c - 1
			near[2] = c + n
			near[3] = c - n
		else:
			_cell_neighbours(c, near)
		for o in near:
			if seen[o] == 0 and taken[o] == 0:
				seen[o] = 1
				var key: float = priority.call(o)
				if key < INF:
					# queue.push(o, key), written out.
					b = int(key / step)
					if b >= head.size():
						var was := head.size()
						head.resize(b + 256)
						for x in range(was, head.size()):
							head[x] = -1
					item.append(o)
					after.append(head[b])
					head[b] = item.size() - 1
					low = mini(low, b)
	return {"cells": cells, "area": got}

## Tidies the grown body `cells` so a field held at the map's corners can show
## it, and gives back its cells. A cell none of whose corners is all sea (a
## one-cell arm or tip) would be water with no depth, so it goes; a free cell
## with three or more sides in the body (a one-cell notch or spit) would read
## as sea, so it joins if priority(cell) lets it. Over again, up to
## TIDY_PASSES times, until nothing changes; then, if a cell that went could
## have parted the body, only its largest connected part is kept. Dropping a
## part makes no cell thin, since a corner is all sea only where its cells are
## joined. `canon` and `full` are by corner k: the k that stands for its
## copies, and how many cells meet there.
func _tidy(cells: PackedInt32Array, priority: Callable, taken: PackedByteArray, canon: PackedInt32Array,
		full: PackedByteArray) -> PackedInt32Array:
	var member := PackedByteArray()
	member.resize(taken.size())
	member.fill(0)
	# By canon k: how many of the body's cells meet at the corner.
	var wet := PackedByteArray()
	wet.resize(canon.size())
	wet.fill(0)
	var n := PlanMap.CELLS
	var up := PlanMap.SIDE
	for c in cells:
		member[c] = 1
		# _touch(c, wet, canon, 1), written out.
		var k := ((c / (n * n)) * up + (c / n) % n) * up + c % n
		wet[canon[k]] += 1
		wet[canon[k + 1]] += 1
		wet[canon[k + up]] += 1
		wet[canon[k + up + 1]] += 1
	var near := PackedInt32Array()
	near.resize(4)
	var beside := PackedInt32Array()
	beside.resize(4)
	var split := false
	for turn in TIDY_PASSES:
		var changed := false
		var kept := PackedInt32Array()
		# The kept cells with some corner not all sea: the only ones with a
		# free cell beside them.
		var coast := PackedInt32Array()
		for c in cells:
			# How many of its corners have only body cells round them (`wet`
			# the count of body cells there, `full` of all): 0 for a cell one
			# cell thin, 4 for one inside the body. Written out: this runs for
			# every cell of every body grown, pass after pass.
			var k := ((c / (n * n)) * up + (c / n) % n) * up + c % n
			var a := canon[k]
			var b := canon[k + 1]
			var e := canon[k + up]
			var f := canon[k + up + 1]
			var all_sea := int(wet[a] == full[a]) + int(wet[b] == full[b]) + int(wet[e] == full[e]) 				+ int(wet[f] == full[f])
			if all_sea == 0:
				member[c] = 0
				_touch(c, wet, canon, -1)
				changed = true
				_cell_neighbours(c, near)
				split = split or member[near[0]] + member[near[1]] + member[near[2]] + member[near[3]] >= 2
			else:
				kept.append(c)
				if all_sea < 4:
					coast.append(c)
		for c in coast:
			# _cell_neighbours, written out away from a face's edge, here and
			# for each cell beside.
			var i := c % n
			var j := (c / n) % n
			if i > 0 and j > 0 and i < n - 1 and j < n - 1:
				near[0] = c + 1
				near[1] = c - 1
				near[2] = c + n
				near[3] = c - n
			else:
				_cell_neighbours(c, near)
			for o in near:
				if member[o] == 1 or taken[o] != 0:
					continue
				i = o % n
				j = (o / n) % n
				if i > 0 and j > 0 and i < n - 1 and j < n - 1:
					beside[0] = o + 1
					beside[1] = o - 1
					beside[2] = o + n
					beside[3] = o - n
				else:
					_cell_neighbours(o, beside)
				if member[beside[0]] + member[beside[1]] + member[beside[2]] + member[beside[3]] >= 3 \
						and priority.call(o) < INF:
					member[o] = 1
					_touch(o, wet, canon, 1)
					kept.append(o)
					changed = true
		cells = kept
		if not changed:
			break
	return _largest_body(cells, member) if split else cells

## Adds `by` to `wet` at each corner of cell `c`, by canon k.
static func _touch(c: int, wet: PackedByteArray, canon: PackedInt32Array, by: int) -> void:
	var k := _first_corner(c)
	var up := PlanMap.SIDE
	wet[canon[k]] += by
	wet[canon[k + 1]] += by
	wet[canon[k + up]] += by
	wet[canon[k + up + 1]] += by

## The largest connected part of `cells` (those marked 1 in `member`); the
## others are unmarked.
func _largest_body(cells: PackedInt32Array, member: PackedByteArray) -> PackedInt32Array:
	var part := PackedInt32Array()
	part.resize(member.size())
	part.fill(-1)
	var near := PackedInt32Array()
	near.resize(4)
	var parts: Array[PackedInt32Array] = []
	for c in cells:
		if member[c] == 0 or part[c] >= 0:
			continue
		var body := PackedInt32Array([c])
		part[c] = parts.size()
		var at := 0
		while at < body.size():
			_cell_neighbours(body[at], near)
			at += 1
			for o in near:
				if member[o] == 1 and part[o] < 0:
					part[o] = parts.size()
					body.append(o)
		parts.append(body)
	var largest := 0
	for p in parts.size():
		if parts[p].size() > parts[largest].size():
			largest = p
	for p in parts.size():
		if p != largest:
			for c in parts[p]:
				member[c] = 0
	return parts[largest] if parts else PackedInt32Array()

## Great-circle radians from `place` (in cell `place_cell`) to the nearest
## corner of the outline of the body `cells`: negative if it lies in the body.
func _shore_from(place: Vector3, place_cell: int, cells: PackedInt32Array, dirs: PackedVector3Array) -> float:
	var member := PackedByteArray()
	member.resize(CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS)
	member.fill(0)
	for c in cells:
		member[c] = 1
	var near := INF
	for k in _outline(cells, member):
		near = minf(near, place.angle_to(dirs[k]))
	return -near if member[place_cell] == 1 else near

## Marks `cells` a sea's (1), and every cell within two of them too near for
## another sea (2), so two seas never meet, even at a corner. Meant in cells: it
## keeps the bodies' corners apart, whatever a cell's metres.
func _take(cells: PackedInt32Array, taken: PackedByteArray) -> void:
	for c in cells:
		taken[c] = 1
	var near := PackedInt32Array()
	near.resize(4)
	var ring := cells
	for r in 2:
		var next := PackedInt32Array()
		for c in ring:
			_cell_neighbours(c, near)
			for o in near:
				if taken[o] == 0:
					taken[o] = 2
					next.append(o)
		ring = next

## Each corner's signed great-circle metres to the nearest shore, by k. The
## seas are shapes.seas. Their outline's corners (where sea cells and land
## cells meet) are 0, and a front spreads from them over the corners, nearest
## first, each corner carrying the outline corner it was reached from, so its
## distance is to a true point of the outline. Negative where only sea cells
## meet. `copies` are each face-edge corner's copies; `canon` and `full` are
## by k the k standing for them all and how many cells meet there.
func _shore_field(dirs: PackedVector3Array, copies: Dictionary, canon: PackedInt32Array,
		full: PackedByteArray, radius: float) -> PackedFloat32Array:
	var count := dirs.size()
	var up := PlanMap.SIDE
	# By canon k: how many sea cells meet at the corner.
	var wet := PackedByteArray()
	wet.resize(count)
	wet.fill(0)
	for sea: Dictionary in shapes.seas:
		for c: int in sea.cells:
			_touch(c, wet, canon, 1)
	var outline := PackedInt32Array()
	for k in count:
		var at := canon[k]
		if wet[at] > 0 and wet[at] < full[at]:
			outline.append(k)
	# The chord to the outline corner each corner was reached from: as the
	# great circle, but cheaper, and in the same order.
	var chord := PackedFloat32Array()
	chord.resize(count)
	chord.fill(INF)
	var from := PackedVector3Array()
	from.resize(count)
	var done := PackedByteArray()
	done.resize(count)
	done.fill(0)
	# The front's queue: Dial's buckets by chord, as _grow's (head, item, after
	# and low), since this runs once a corner.
	var step := CubeSphere.edge_m(1.0, PlanMap.PLAN_DEPTH) / 32.0
	var head := PackedInt32Array()
	head.resize(int(2.0 / step) + 2)
	head.fill(-1)
	var item := PackedInt32Array()
	var after := PackedInt32Array()
	for k in outline:
		chord[k] = 0.0
		from[k] = dirs[k]
		item.append(k)
		after.append(head[0])
		head[0] = item.size() - 1
	var near := PackedInt32Array()
	near.resize(11)
	var low := 0
	while low < head.size():
		var entry := head[low]
		if entry < 0:
			low += 1
			continue
		head[low] = after[entry]
		var k := item[entry]
		if done[k] == 1:
			continue
		done[k] = 1
		var src := from[k]
		var i := k % PlanMap.SIDE
		var j := (k / PlanMap.SIDE) % PlanMap.SIDE
		var m := 0
		var left := i > 0
		var right := i < PlanMap.CELLS
		var down := j > 0
		var top := j < PlanMap.CELLS
		if left and right and down and top:
			# Inside a face: all eight, in the order below.
			near[0] = k - 1
			near[1] = k + 1
			near[2] = k - up
			near[3] = k - up - 1
			near[4] = k - up + 1
			near[5] = k + up
			near[6] = k + up - 1
			near[7] = k + up + 1
			m = 8
		else:
			if left:
				near[m] = k - 1
				m += 1
			if right:
				near[m] = k + 1
				m += 1
			if down:
				near[m] = k - up
				m += 1
				if left:
					near[m] = k - up - 1
					m += 1
				if right:
					near[m] = k - up + 1
					m += 1
			if top:
				near[m] = k + up
				m += 1
				if left:
					near[m] = k + up - 1
					m += 1
				if right:
					near[m] = k + up + 1
					m += 1
			# On a face's edge: each copy is reached too, and goes on over its face.
			for c: int in copies[k]:
				near[m] = c
				m += 1
		for e in m:
			var o := near[e]
			if done[o] == 0:
				var to := dirs[o].distance_to(src)
				if to < chord[o]:
					chord[o] = to
					from[o] = src
					var b := int(to / step)
					after.append(head[b])
					head[b] = item.size()
					item.append(o)
					if b < low:
						low = b
	var shore := PackedFloat32Array()
	shore.resize(count)
	for k in count:
		var at := canon[k]
		var metres := 2.0 * asin(minf(chord[k] * 0.5, 1.0)) * radius
		shore[k] = metres if wet[at] == 0 else (-metres if wet[at] == full[at] else 0.0)
	return shore

## The corners (by k) at the ends of every edge between a cell of `cells` and
## a cell not marked 1 in `member`: the body's outline. A corner may come more
## than once.
func _outline(cells: PackedInt32Array, member: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	var near := PackedInt32Array()
	near.resize(4)
	var up := PlanMap.SIDE
	for c in cells:
		_cell_neighbours(c, near)
		var k := _first_corner(c)
		if member[near[0]] != 1:
			out.append(k + 1)
			out.append(k + up + 1)
		if member[near[1]] != 1:
			out.append(k)
			out.append(k + up)
		if member[near[2]] != 1:
			out.append(k + up)
			out.append(k + up + 1)
		if member[near[3]] != 1:
			out.append(k)
			out.append(k + 1)
	return out

## Draws the dials' ranges into shapes.ranges (§5.4 step 3) and lays them on
## the map (_lay_ranges). The ranges stand in groups (_group_sizes; smaller
## WADIS spec §6). A group's first range's spine is the first of a seeded run of
## candidates that keeps off the sea, keeps its flanks off every kept disc
## (_clearance) and off the flanks of the ranges before it, and leaves room
## for the rest of its group drawn beside it (_group_beside) by the same rules:
## a candidate whose group does not fit is passed over for the next. On a world
## whose design pins a place's mountain (`pins.mountain`, smaller WADIS spec §7)
## the first range is that mountain (mountain_range): aimed so its flank's foot
## stands the pin's `foot` from the place, on the bearings _mountain_ways gives
## best first, its crest facing the place and its passes clear of it (the
## MOUNTAIN_ constants), and recorded with "escarpment_toward", the place's
## direction. Else, on a world whose design pins a range (`pins.range`) the first
## range passes within the pin's reach of its place, its middle aimed halfway
## between that and the place's kept disc. On a world with a sea one group's
## first range runs inland from the coast, its first point within a cell of the
## shore (meant in cells: the land's corners nearest the water, where a range's
## weight starts; it is found by the shore's fall half a cell either way).
## If no candidate keeps every rule, that is an error, and the nearest miss is
## kept. Each range then takes its heights (_spine_heights) and its passes, lined up across each of
## its group's valleys (_pass_line, _passes, _dip_passes). `shore` is each
## corner's metres to the nearest shore, by k; `copies` are each face-edge
## corner's copies (PlanMap.corner_copies).
func _ranges(recipe: WorldRecipe, dirs: PackedVector3Array, shore: PackedFloat32Array, copies: Dictionary) -> void:
	if dials.ranges <= 0 or dials.mountains <= 0.0:
		return
	var radius := recipe.radius_m
	var edge := CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH)
	var rng := WorldSeed.rng(recipe.seed, &"plan_ranges")
	var bend := _noise(recipe, &"plan_range_bend", RANGE_BEND_WAVE, 2)
	var summits := _noise(recipe, &"plan_summits", SUMMIT_WAVE, 2)
	var wander := _noise(recipe, &"plan_range_wander", GROUP_WANDER_WAVE, 2)
	var prng := WorldSeed.rng(recipe.seed, &"plan_passes")
	var canon := _canon(copies, dirs.size())
	var mountain := _mountain_pin(recipe)
	var pin := {} if mountain else _range_pin(recipe)
	var ways := _mountain_ways(mountain, radius) if mountain else PackedVector3Array()
	var groups := _group_sizes(dials.ranges, WorldSeed.rng(recipe.seed, &"plan_range_groups"))
	# Where a range may set out inland from: corners on land within a cell of
	# the water.
	var coast := PackedInt32Array()
	if sea_level > -INF:
		for k in dirs.size():
			var s := shore[k]
			if s > 0.0 and s <= edge and canon[k] == k:
				coast.append(k)
	# The group whose first range runs to the coast.
	var coastal := -1
	if not coast.is_empty():
		coastal = 1 if (pin or mountain) and groups.size() > 1 else 0
	# Each range's flanks' share of the sphere, square metres.
	var area := dials.mountains * 4.0 * PI * radius * radius / dials.ranges
	for g in groups.size():
		var start := shapes.ranges.size()
		var aimed := pin and g == 0
		var facing := mountain and g == 0
		var size := _range_size(area, rng, MOUNTAIN_HALF_WIDTH if facing else RANGE_HALF_WIDTH)
		var to_coast := g == coastal
		var aim := 0.0
		if aimed:
			for keep: Dictionary in recipe.keeps:
				if keep.place == pin.place:
					aim = maxf(aim, _clearance(keep, size.y, edge))
			aim = (aim + pin.within) * 0.5
		# The nearest miss of a first range alone, and the best whole group.
		var first := {}
		var first_miss := INF
		var best := {}
		for attempt in RANGE_TRIES:
			# A range with both rules is drawn each way by turns.
			var inland := to_coast and not ((aimed or facing) and attempt % 2 == 0)
			var spine: PackedVector3Array
			if inland:
				var at := dirs[coast[rng.randi() % coast.size()]]
				var heading := _rotated(_inland(at, 0.5 * edge / radius), at, rng.randf_range(-0.25 * PI, 0.25 * PI))
				spine = _march(at, heading, size.x, radius, bend, 1.0)
			elif facing:
				# Its middle square to the place, the foot and a half-width off.
				var way := ways[(attempt / 2 if to_coast else attempt) % ways.size()]
				var a: float = (mountain.foot + size.y) / radius
				var mid: Vector3 = (mountain.dir * cos(a) + way * sin(a)).normalized()
				var toward: Vector3 = (mountain.dir - mid * mid.dot(mountain.dir)).normalized()
				spine = _spine_through(mid, mid.cross(toward), size.x, radius, bend)
			elif aimed:
				var mid := _toward(pin.dir, aim / radius, rng.randf() * TAU)
				var toward: Vector3 = (pin.dir - mid * mid.dot(pin.dir)).normalized()
				spine = _spine_through(mid, mid.cross(toward), size.x, radius, bend)
			else:
				var mid := _anywhere(rng)
				spine = _spine_through(mid, _tangent(mid, rng.randf() * TAU), size.x, radius, bend)
			var miss := _range_miss(recipe, spine, size, pin if aimed else {}, edge if to_coast else 0.0,
				mountain if facing else {}, first_miss)
			if miss > 0.0:
				if miss < first_miss:
					first = _range_record(spine, size.y, g, -1)
					first_miss = miss
				continue
			var group := _group_beside(recipe, _range_record(spine, size.y, g, -1), groups[g], area, rng, bend, wander)
			if best.is_empty() or group.miss < best.miss:
				best = group
			if group.miss == 0.0:
				break
		if best.is_empty():
			best = _group_beside(recipe, first, groups[g], area, rng, bend, wander)
			var misses: PackedFloat64Array = best.misses
			misses[0] = first_miss
			best.misses = misses
		var members: Array[Dictionary] = best.members
		# Each range's heights before its passes, and its metres along.
		var rises: Array[PackedFloat64Array] = []
		var alongs: Array[PackedFloat64Array] = []
		for m in members.size():
			var r := members[m]
			if best.misses[m] > 0.0 and m == 0 and (facing or (to_coast and (pin or mountain))):
				# Rule 2 (the mountain's foot) or rule 7 (a range runs to the coast) gives way.
				if facing:
					gives.append("rule 2: Wadoo's mountain's foot misses its rules by %.0f m" % best.misses[m])
				else:
					gives.append("rule 7: no range runs to the coast within its rules, the nearest misses by %.0f m" % best.misses[m])
			elif best.misses[m] > 0.0:
				push_error("WorldPlan: no spine for range %d of %s keeps off the sea, its kept discs and the other ranges%s%s%s; kept the nearest miss" % [
					start + m + 1, recipe.name, " and meets its range pin" if aimed and m == 0 else "",
					" and stands its mountain pin's foot off" if facing and m == 0 else "",
					" and runs to the coast" if to_coast and m == 0 else ""])
			var top := dials.peak if g == 0 and m == 0 else dials.peak * rng.randf_range(RANGE_TOP_LEAST, 1.0)
			alongs.append(_along(r.spine, radius))
			rises.append(_spine_heights(r.spine, top, rng, summits, r.spine.size() / 2 if facing and m == 0 else -1,
				alongs[m]))
		# A place's mountain's crest, metres along its spine (-1: none).
		var crest := alongs[0][members[0].spine.size() / 2] if facing else -1.0
		var line := _pass_line(members, start, rises, alongs, prng, crest)
		for m in members.size():
			var r := members[m]
			r.passes = _passes(line[m], rises[m], alongs[m], prng, crest if m == 0 else -1.0)
			r.height = _dip_passes(rises[m], alongs[m], r.passes, prng)
			if facing and m == 0:
				r["escarpment_toward"] = mountain.dir
				mountain_range = shapes.ranges.size()
				_dune_sea(mountain, r.spine, radius)
			shapes.ranges.append(r)
	# Each valley's floor, by the later of its two ranges.
	var vrng := WorldSeed.rng(recipe.seed, &"plan_valleys")
	var floors := PackedFloat64Array()
	floors.resize(shapes.ranges.size())
	for r in floors.size():
		floors[r] = maxf(vrng.randf_range(VALLEY_FLOOR.x, VALLEY_FLOOR.y), VALLEY_FLOOR_CELLS * edge)
	_lay_ranges(recipe, dirs, canon, edge, floors)

## How many ranges each group holds, by group, of `ranges` (§6): RANGE_GROUPS
## groups drawn from `rng`, but as many as leave every group 2 or 3 ranges
## where that can be (one group of one, of two or of three where it cannot),
## the ranges shared out evenly, the larger groups first.
static func _group_sizes(ranges: int, rng: RandomNumberGenerator) -> PackedInt32Array:
	var least := ceili(ranges / 3.0)
	var most := maxi(least, ranges / 2)
	var count := clampi(rng.randi_range(RANGE_GROUPS.x, RANGE_GROUPS.y), least, most)
	var out := PackedInt32Array()
	for g in count:
		out.append(ranges / count + (1 if g < ranges % count else 0))
	return out

## A range's record (PlanShapes.ranges) before its passes and heights: its
## `spine`, `half` its half-width, in group `group`, drawn beside range
## `beside` (-1 for a group's first).
static func _range_record(spine: PackedVector3Array, half: float, group: int, beside: int) -> Dictionary:
	return {"spine": spine, "height": PackedFloat32Array(), "half_width": half, "group": group,
		"beside": beside, "passes": PackedInt32Array()}

## The `count` ranges of a group whose first is `first` (§6): each other drawn
## beside one before it, at an end of the row, by turns either end (_beside),
## its size its own (_range_size of `area`). Each is the first of a seeded run of
## RANGE_TRIES candidates that keeps _range_miss's rules, or the nearest miss.
## Its offset is drawn within GROUP_APART, short of it by GROUP_WANDER, and its
## turn as far as keeps it within GROUP_APART over the middle two thirds of the
## shorter range's length. Gives back {"members": the records, first first;
## "misses": each one's miss in metres, 0 for the first; "miss": their sum}.
## shapes.ranges is left as it was.
func _group_beside(recipe: WorldRecipe, first: Dictionary, count: int, area: float, rng: RandomNumberGenerator,
		bend: FastNoiseLite, wander: FastNoiseLite) -> Dictionary:
	var radius := recipe.radius_m
	var start := shapes.ranges.size()
	var members: Array[Dictionary] = [first]
	var misses := PackedFloat64Array([0.0])
	shapes.ranges.append(first)
	# The row's two ends: Vector2(member, the side of it the next stands on).
	var side := 1.0
	if count > 1:
		side = 1.0 if rng.randf() < 0.5 else -1.0
	var ends: Array[Vector2] = [Vector2(0, side), Vector2(0, -side)]
	for m in range(1, count):
		var size := _range_size(area, rng)
		var best := {}
		var best_end := 0
		var best_miss := INF
		for attempt in RANGE_TRIES:
			var end := ends[attempt % 2]
			var other: Dictionary = members[int(end.x)]
			var mean: float = 0.5 * (other.half_width + size.y)
			var apart := rng.randf_range(GROUP_APART.x + GROUP_WANDER, GROUP_APART.y - GROUP_WANDER)
			var room := (minf(apart - GROUP_APART.x, GROUP_APART.y - apart) - GROUP_WANDER) * mean
			var short := minf(size.x, _spine_length(other.spine, radius))
			var most := minf(GROUP_TURN, atan(room / (short / 3.0)))
			var turn := rng.randf_range(-most, most)
			var spine := _beside(other.spine, size.x, end.y, apart * mean, turn, wander, GROUP_WANDER * mean, radius, bend)
			var miss := _range_miss(recipe, spine, size, {}, 0.0, {}, best_miss)
			if miss < best_miss:
				best = _range_record(spine, size.y, first.group, start + int(end.x))
				best_end = attempt % 2
				best_miss = miss
			if miss == 0.0:
				break
		members.append(best)
		misses.append(best_miss)
		shapes.ranges.append(best)
		ends[best_end] = Vector2(m, ends[best_end].y)
	shapes.ranges.resize(start)
	var total := 0.0
	for miss in misses:
		total += miss
	return {"members": members, "misses": misses, "miss": total}

## A spine `length` metres long beside `spine` (§6). Its points stand off a
## guide, `spine` marched on past its ends (_march, by `bend`), along the
## guide's normal on `side` (1 or -1, of spine[k] cross its heading): `apart`
## metres at the guide's point across from `spine`'s middle, more or less by
## the tangent of `turn` a metre along the guide from there, and `wander_m`
## metres times the `wander` noise (clamped to -1 to 1) at the guide's point.
## The spine is the stretch of those points `length` metres long whose
## middle stands across from `spine`'s, a point every SPINE_STEP or so.
static func _beside(spine: PackedVector3Array, length: float, side: float, apart: float, turn: float,
		wander: FastNoiseLite, wander_m: float, radius: float, bend: FastNoiseLite) -> PackedVector3Array:
	var n := spine.size()
	# Marched on far enough that a stretch `length` long fits either way of the
	# middle with room to spare, however far its offset shrinks it.
	var over := maxf(SPINE_STEP, length - 0.5 * _spine_length(spine, radius)) + 0.5 * length
	var guide := _march(spine[0], -_heading_at(spine, 0), over, radius, bend, -1.0)
	guide.reverse()
	var first := guide.size() - 1
	guide.append_array(spine.slice(1, n - 1))
	guide.append_array(_march(spine[n - 1], _heading_at(spine, n - 1), over, radius, bend, 1.0))
	var along := PackedFloat64Array()
	along.resize(guide.size())
	along[0] = 0.0
	for k in range(1, guide.size()):
		along[k] = along[k - 1] + guide[k - 1].angle_to(guide[k]) * radius
	var mid := 0.5 * (along[first] + along[first + n - 1])
	var slope := tan(turn)
	var offset := PackedVector3Array()
	offset.resize(guide.size())
	var walked := PackedFloat64Array()
	walked.resize(guide.size())
	for k in guide.size():
		var p := guide[k]
		var normal := p.cross(_heading_at(guide, k)) * side
		var a := (apart + (along[k] - mid) * slope + wander_m * clampf(wander.get_noise_3dv(p), -1.0, 1.0)) / radius
		offset[k] = (p * cos(a) + normal * sin(a)).normalized()
		walked[k] = 0.0 if k == 0 else walked[k - 1] + offset[k - 1].angle_to(offset[k]) * radius
	# Where the middle's offset lies along the offset points.
	var centre := 0.0
	for k in guide.size() - 1:
		if along[k + 1] >= mid:
			centre = lerpf(walked[k], walked[k + 1], (mid - along[k]) / maxf(along[k + 1] - along[k], 1e-9))
			break
	var steps := maxi(1, roundi(length / SPINE_STEP))
	var out := PackedVector3Array()
	out.resize(steps + 1)
	var at := 0
	for i in steps + 1:
		var want := clampf(centre - 0.5 * length + length * i / steps, 0.0, walked[-1])
		while at < guide.size() - 2 and walked[at + 1] < want:
			at += 1
		var f := clampf((want - walked[at]) / maxf(walked[at + 1] - walked[at], 1e-9), 0.0, 1.0)
		out[i] = offset[at].lerp(offset[at + 1], f).normalized()
	return out

## The unit tangent along `spine` at its point k: toward its next point from
## its last, either side of k (only the one side at an end).
static func _heading_at(spine: PackedVector3Array, k: int) -> Vector3:
	var p := spine[k]
	var t := spine[mini(k + 1, spine.size() - 1)] - spine[maxi(k - 1, 0)]
	return (t - p * p.dot(t)).normalized()

## The index of the point of `spine` nearest `d`.
static func _nearest_point(spine: PackedVector3Array, d: Vector3) -> int:
	var best := 0
	var most := -2.0
	for k in spine.size():
		var c := spine[k].dot(d)
		if c > most:
			most = c
			best = k
	return best

## Each of a group's `members`' first pass (§6), by member, lined up across
## every valley of the group: a point of the group's first range, and for each
## other the point of its spine nearest the first pass of the range it was
## drawn beside (members' "beside" counts from `start`), so each pair of
## neighbours' passes stand straight across the valley from each other. The
## first range's point is drawn from `rng` among those whose whole line falls
## where each range has room for a pass (_pass_room, PASS_FROM of its length
## or more from its ends); where none does, among those that give the most
## ranges room. `rises` and `alongs` are each member's heights before its
## passes and its metres along, by spine point; `crest`, metres along the first
## range, its crest if it is a place's mountain (-1 if not), which its pass keeps
## clear of (_pass_room).
static func _pass_line(members: Array[Dictionary], start: int, rises: Array[PackedFloat64Array],
		alongs: Array[PackedFloat64Array], rng: RandomNumberGenerator, crest := -1.0) -> PackedInt32Array:
	var first: PackedVector3Array = members[0].spine
	var lines: Array[PackedInt32Array] = []
	var most := -1
	for k in range(1, first.size() - 1):
		var line := PackedInt32Array()
		line.resize(members.size())
		line[0] = k
		var fit := 0
		for m in members.size():
			if m > 0:
				var other: Dictionary = members[members[m].beside - start]
				line[m] = _nearest_point(members[m].spine, other.spine[line[members[m].beside - start]])
			if _pass_room(rises[m], alongs[m], line[m], crest if m == 0 else -1.0):
				fit += 1
		if fit > most:
			most = fit
			lines.clear()
		if fit == most:
			lines.append(line)
	return lines[rng.randi() % lines.size()]

## True if a pass may dip at spine point k of a range whose heights before its
## passes are `rise`, `along` metres along by point: PASS_FROM of its length or
## more from either end, and nothing within PASS_WIDTH of it (where its notch
## reaches) under PASS_DEPTH.x of its summits within PASS_SUMMIT, so the pass
## is the notch's low, never a point raised; and, on a place's mountain whose
## crest stands `crest` metres along (-1: none), MOUNTAIN_PASS_CLEAR or more
## from it.
static func _pass_room(rise: PackedFloat64Array, along: PackedFloat64Array, k: int, crest := -1.0) -> bool:
	var n := rise.size()
	if k < maxi(1, ceili(PASS_FROM * (n - 1))) or k > mini(n - 2, floori((1.0 - PASS_FROM) * (n - 1))):
		return false
	if crest >= 0.0 and absf(along[k] - crest) < MOUNTAIN_PASS_CLEAR:
		return false
	var summit := 0.0
	var least := INF
	for j in n:
		var off := absf(along[j] - along[k])
		if j != k and off <= PASS_SUMMIT:
			summit = maxf(summit, rise[j])
		if off < PASS_WIDTH:
			least = minf(least, rise[j])
	return least >= PASS_DEPTH.x * summit

## The points of a range's spine at which its passes' lows stand (§6), in
## order: `first` (its point on the group's pass line, _pass_line) and, half
## the time, one more drawn from `rng` PASS_APART metres or more from it, each
## where there is room (_pass_room). A `first` with no room is redrawn where
## there is, and where there is none anywhere, from PASS_FROM of the spine or
## more from its ends (and MOUNTAIN_PASS_CLEAR from a `crest`, where any is).
## `rise` and `along` are its heights before its passes and its metres along, by
## spine point; `crest`, metres along, a place's mountain's crest (-1: none).
static func _passes(first: int, rise: PackedFloat64Array, along: PackedFloat64Array,
		rng: RandomNumberGenerator, crest := -1.0) -> PackedInt32Array:
	var n := rise.size()
	var room := PackedInt32Array()
	for k in range(1, n - 1):
		if _pass_room(rise, along, k, crest):
			room.append(k)
	if room.is_empty():
		var lo := clampi(ceili(PASS_FROM * (n - 1)), 1, n - 2)
		room = PackedInt32Array(range(lo, clampi(floori((1.0 - PASS_FROM) * (n - 1)), lo, n - 2) + 1))
		var clear := PackedInt32Array()
		for k in room:
			if crest < 0.0 or absf(along[k] - crest) >= MOUNTAIN_PASS_CLEAR:
				clear.append(k)
		if not clear.is_empty():
			room = clear
	if not room.has(first):
		first = room[rng.randi() % room.size()]
	var out := PackedInt32Array([first])
	if rng.randf() < 0.5:
		var far := PackedInt32Array()
		for k in room:
			if absf(along[k] - along[first]) >= PASS_APART:
				far.append(k)
		if not far.is_empty():
			out.append(far[rng.randi() % far.size()])
			out.sort()
	return out

## Metres along `spine` to each of its points, from its first, on a world of
## `radius`.
static func _along(spine: PackedVector3Array, radius: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	out.resize(spine.size())
	out[0] = 0.0
	for i in range(1, spine.size()):
		out[i] = out[i - 1] + spine[i - 1].angle_to(spine[i]) * radius
	return out

## The design's pin on a range (§5.3): {"place", "dir", "within": metres from
## the place to the nearest spine, at most}, or {} if it pins none (or names no
## place on this world).
static func _range_pin(recipe: WorldRecipe) -> Dictionary:
	var pins: Variant = recipe.plan_pins.get("pins", {})
	var pin: Variant = pins.get("range") if pins is Dictionary else null
	if not pin is Dictionary:
		return {}
	var place := StringName(str(pin.get("place", "")))
	var within: Variant = pin.get("within")
	if not recipe.pin_places.has(place) or not (within is float or within is int):
		return {}
	return {"place": place, "dir": recipe.pin_places[place], "within": float(within)}

## The design's pin on the lab's canyon (smaller WADIS spec §7; the LAB_
## constants): {"place", "dir", "within": metres from the place to the canyon's
## head, at most}, or {} if it pins none (or names no place on this world).
static func _lab_canyon_pin(recipe: WorldRecipe) -> Dictionary:
	var pins: Variant = recipe.plan_pins.get("pins", {})
	var pin: Variant = pins.get("lab_canyon") if pins is Dictionary else null
	if not pin is Dictionary:
		return {}
	var place := StringName(str(pin.get("place", "")))
	var within: Variant = pin.get("within")
	if not recipe.pin_places.has(place) or not (within is float or within is int):
		return {}
	return {"place": place, "dir": recipe.pin_places[place], "within": float(within)}

## The design's pin on the near oasis (smaller WADIS spec §8): {"place", "dir",
## "within": metres from the place to an oasis's middle, at most}, or {} if it
## pins none (or names no place on this world).
static func oasis_pin(recipe: WorldRecipe) -> Dictionary:
	var pins: Variant = recipe.plan_pins.get("pins", {})
	var pin: Variant = pins.get("oasis") if pins is Dictionary else null
	if not pin is Dictionary:
		return {}
	var place := StringName(str(pin.get("place", "")))
	var within: Variant = pin.get("within")
	if not recipe.pin_places.has(place) or not (within is float or within is int):
		return {}
	return {"place": place, "dir": recipe.pin_places[place], "within": float(within)}

## Rule 5 (smaller WADIS spec §7): reads the dune ground from the mountain
## pin's kept disc's edge out on the way opposite the mountain (whose spine is
## `spine`), every MOUNTAIN_VIEW_STEP, and records a give if it runs less than
## DUNE_SEA metres.
func _dune_sea(pin: Dictionary, spine: PackedVector3Array, radius: float) -> void:
	var top := spine[spine.size() / 2]
	var toward: Vector3 = (top - pin.dir * pin.dir.dot(top)).normalized()
	var m: float = pin.disc
	while m < pin.disc + DUNE_SEA:
		var a := m / radius
		var d: Vector3 = (pin.dir * cos(a) - toward * sin(a)).normalized()
		if map.at(S_DUNES, d) < DUNES_FROM or nearest_shore_m(d) <= 0.0:
			break
		m += MOUNTAIN_VIEW_STEP
	var run: float = m - pin.disc
	if run < DUNE_SEA:
		gives.append("rule 5: dune sea away from the mountain runs %.0f m, %.0f m short of %.0f m" % [
			run, DUNE_SEA - run, DUNE_SEA])

## The design's pin on its place's mountain (smaller WADIS spec §7; the
## MOUNTAIN_ constants): {"place", "dir", "foot": metres from the place to the
## foot of the mountain's flank, "toward": the unit tangent at the place toward
## the mountain, its compass bearing `toward` degrees (clockwise from north), or
## Vector3.ZERO where `toward` is null, for the plan to choose
## (_mountain_ways)}; or {} if it pins none (or names no place on this world).
## On a world with one, `pins.range` is not read.
static func _mountain_pin(recipe: WorldRecipe) -> Dictionary:
	var pins: Variant = recipe.plan_pins.get("pins", {})
	var pin: Variant = pins.get("mountain") if pins is Dictionary else null
	if not pin is Dictionary:
		return {}
	var place := StringName(str(pin.get("place", "")))
	var foot: Variant = pin.get("foot")
	if not recipe.pin_places.has(place) or not (foot is float or foot is int):
		return {}
	var dir: Vector3 = recipe.pin_places[place]
	var toward := Vector3.ZERO
	var bearing: Variant = pin.get("toward")
	if bearing is float or bearing is int:
		toward = _compass(SystemDesign.frame_at(dir, 0.0), deg_to_rad(float(bearing)))
	var disc := 0.0
	for keep: Dictionary in recipe.keeps:
		if keep.place == place:
			disc = keep.radius
	return {"place": place, "dir": dir, "foot": float(foot), "toward": toward, "disc": disc}

## The unit tangent at a place whose frame (SystemDesign.frame_at, x east and z
## south) is `frame`, on the compass bearing `bearing` radians (clockwise from
## north).
static func _compass(frame: Basis, bearing: float) -> Vector3:
	return (frame.x * sin(bearing) - frame.z * cos(bearing)).normalized()

## The ways from `pin`'s place (_mountain_pin) its mountain may stand, unit
## tangents there, best first: its `toward` alone, or MOUNTAIN_BEARINGS compass
## bearings evenly round, those whose opposite way has the most dune ground from
## the pin's foot out to MOUNTAIN_VIEW, read every MOUNTAIN_VIEW_STEP, first; of
## equals, those whose opposite way ends nearest the sea (the sea in view past
## the dunes), then the nearer north, clockwise. Read off the map as it stands
## when the ranges are drawn: seas and open ground, where dune ground is dune
## sea on land.
func _mountain_ways(pin: Dictionary, radius: float) -> PackedVector3Array:
	if pin.toward != Vector3.ZERO:
		return PackedVector3Array([pin.toward])
	var frame := SystemDesign.frame_at(pin.dir, 0.0)
	var ways := PackedVector3Array()
	var ranked: Array[Vector3] = []
	for b in MOUNTAIN_BEARINGS:
		var way := _compass(frame, TAU * b / MOUNTAIN_BEARINGS)
		ways.append(way)
		var dunes := 0
		var m: float = pin.foot
		while m <= MOUNTAIN_VIEW:
			var a := m / radius
			var d: Vector3 = (pin.dir * cos(a) - way * sin(a)).normalized()
			if map.at(S_DUNES, d) >= DUNES_FROM and nearest_shore_m(d) > 0.0:
				dunes += 1
			m += MOUNTAIN_VIEW_STEP
		var end := MOUNTAIN_VIEW / radius
		ranked.append(Vector3(-dunes, nearest_shore_m((pin.dir * cos(end) - way * sin(end)).normalized()), b))
	ranked.sort()
	var out := PackedVector3Array()
	for r in ranked:
		out.append(ways[int(r.z)])
	return out

## Vector2(length, half-width) of a range whose flanks cover `area` square
## metres (2 * length * half-width either side, and round its ends): a
## half-width drawn from `widths` (RANGE_HALF_WIDTH, or MOUNTAIN_HALF_WIDTH for
## a place's mountain), the length to suit within RANGE_LENGTH, then the
## half-width to suit that length, within `widths`.
static func _range_size(area: float, rng: RandomNumberGenerator, widths := RANGE_HALF_WIDTH) -> Vector2:
	var half := rng.randf_range(widths.x, widths.y)
	var length := clampf(area / (2.0 * half) - PI * half * 0.5, RANGE_LENGTH.x, RANGE_LENGTH.y)
	half = clampf((sqrt(length * length + PI * area) - length) / PI, widths.x, widths.y)
	return Vector2(length, half)

## The metres a range's spine keeps from `keep`'s place, its flanks
## `half_width` wide: the disc's radius and blend, the flanks, and
## KEEP_CLEAR_CELLS cells more.
static func _clearance(keep: Dictionary, half_width: float, edge: float) -> float:
	return keep.radius + keep.blend + half_width + KEEP_CLEAR_CELLS * edge

## How far `spine`, of a range `size` (Vector2(length, half-width)), misses its
## rules, in metres; 0 when it keeps them all. No point at sea or on the
## water's edge; clear of every kept disc (_clearance); its flanks clear of the
## ranges already drawn; with a `pin`, within its reach of its place; with
## `coast` over 0, an end within `coast` metres of the shore. With a
## `mountain` pin (_mountain_pin; the range is its place's mountain), that
## place's kept disc is not kept clear of: there its flank's foot stands no more
## than MOUNTAIN_FOOT_SLACK.x nearer or .y farther than the pin's `foot` instead. Once the miss so far reaches
## `cap` it is given back as it stands, no less than `cap` and no more than the
## whole: a caller looking for a miss under its best so far learns all it needs
## (each rule's miss is at least 0, so the sum only grows), at a fraction of
## the cost.
func _range_miss(recipe: WorldRecipe, spine: PackedVector3Array, size: Vector2, pin: Dictionary, coast: float,
		mountain := {}, cap := INF) -> float:
	var radius := recipe.radius_m
	var edge := CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH)
	var miss := 0.0
	if sea_level > -INF:
		for d in spine:
			var s := nearest_shore_m(d)
			if s <= 0.0:
				miss += 1.0 - s
	for keep: Dictionary in recipe.keeps:
		var spine_m := _spine_angle(spine, keep.dir) * radius
		if mountain and keep.place == mountain.place:
			var off: float = spine_m - size.y - mountain.foot
			miss += maxf(0.0, maxf(-off - MOUNTAIN_FOOT_SLACK.x, off - MOUNTAIN_FOOT_SLACK.y))
		else:
			miss += maxf(0.0, _clearance(keep, size.y, edge) - spine_m)
	var mid := spine[spine.size() / 2]
	for r: Dictionary in shapes.ranges:
		if miss >= cap:
			return miss
		var other: PackedVector3Array = r.spine
		var apart: float = size.y + r.half_width
		# Every point of a spine lies within half its length of its middle.
		if mid.angle_to(other[other.size() / 2]) * radius > (size.x + _spine_length(other, radius)) * 0.5 + apart:
			continue
		miss += maxf(0.0, apart - _spines_angle_under(spine, other, apart / radius) * radius)
	if pin:
		miss += maxf(0.0, _spine_angle(spine, pin.dir) * radius - pin.within)
	if coast > 0.0:
		miss += maxf(0.0, minf(absf(nearest_shore_m(spine[0])), absf(nearest_shore_m(spine[-1]))) - coast)
	return miss

## The least, over the points d of `spine`, of _spine_angle(other, d), exactly
## where it is under `under` radians; else INF or a value no less than it.
## Written for speed: it runs for every candidate spine against each range near
## it. Where the least so far (or `under`) is the bound, a run of SPINES_BLOCK
## segments of `other` whose middle point stands farther from d than the bound,
## the most its points stand from that middle, half the longest segment and
## SPINES_PRUNE more is passed over by one dot product, and of the rest, a
## segment both of whose ends stand farther than the bound, half the longest
## segment and SPINES_PRUNE more by two. None of either can be nearer (a point
## of a segment is within half its length of an end), and SPINES_PRUNE is well
## over the 32-bit rounding in the dot products, so the least is _spine_angle's
## own.
static func _spines_angle_under(spine: PackedVector3Array, other: PackedVector3Array, under: float) -> float:
	var m := other.size()
	var reach := 0.0
	for e in m - 1:
		reach = maxf(reach, other[e].angle_to(other[e + 1]))
	reach *= 0.5
	# By run: its middle point, and the radians its points stand within of it.
	var runs := ceili(float(m - 1) / SPINES_BLOCK)
	var middle := PackedVector3Array()
	middle.resize(runs)
	var span := PackedFloat64Array()
	span.resize(runs)
	for b in runs:
		var lo := b * SPINES_BLOCK
		var hi := mini(lo + SPINES_BLOCK, m - 1)
		var at := other[(lo + hi) / 2]
		var most := 0.0
		for k in range(lo, hi + 1):
			most = maxf(most, at.angle_to(other[k]))
		middle[b] = at
		span[b] = most
	var near := INF
	var bound := under
	# The cosines past which a run, and a point, stand too far to count.
	var run_far := PackedFloat64Array()
	run_far.resize(runs)
	for b in runs:
		run_far[b] = cos(minf(bound + span[b] + reach + SPINES_PRUNE, PI))
	var far := cos(minf(bound + reach + SPINES_PRUNE, PI))
	var c := PackedFloat64Array()
	c.resize(m)
	for d in spine:
		for b in runs:
			if d.dot(middle[b]) < run_far[b]:
				continue
			var lo := b * SPINES_BLOCK
			var hi := mini(lo + SPINES_BLOCK, m - 1)
			for k in range(lo, hi + 1):
				c[k] = d.dot(other[k])
			for s in range(lo, hi):
				if c[s] < far and c[s + 1] < far:
					continue
				var a := _segment_angle(other, s, d)
				if a < near:
					near = a
					if near < bound:
						bound = near
						far = cos(minf(bound + reach + SPINES_PRUNE, PI))
						for r in runs:
							run_far[r] = cos(minf(bound + span[r] + reach + SPINES_PRUNE, PI))
	return near

## `length` metres of spine from `from`, setting out along `heading` (a unit
## tangent there): a point every SPINE_STEP or so, the heading turned between
## them as `bend` says there (`turn` -1 turns it the other way, for a spine
## marched backward). Gives back the points, `from` first.
static func _march(from: Vector3, heading: Vector3, length: float, radius: float, bend: FastNoiseLite,
		turn: float) -> PackedVector3Array:
	var steps := maxi(1, roundi(length / SPINE_STEP))
	var step := length / steps
	var angle := step / radius
	var out := PackedVector3Array()
	out.resize(steps + 1)
	out[0] = from
	var p := from
	var t := heading
	for n in steps:
		t = _rotated(t, p, turn * RANGE_BEND * step * clampf(bend.get_noise_3dv(p), -1.0, 1.0))
		var q := (p * cos(angle) + t * sin(angle)).normalized()
		t = t * cos(angle) - p * sin(angle)
		p = q
		t = (t - p * p.dot(t)).normalized()
		out[n + 1] = p
	return out

## A spine `length` metres long whose middle is `mid`, running along `heading`
## (a unit tangent there): _march both ways from it, end to end.
static func _spine_through(mid: Vector3, heading: Vector3, length: float, radius: float,
		bend: FastNoiseLite) -> PackedVector3Array:
	var ahead := _march(mid, heading, length * 0.5, radius, bend, 1.0)
	var behind := _march(mid, -heading, length * 0.5, radius, bend, -1.0)
	behind.reverse()
	behind.append_array(ahead.slice(1))
	return behind

## The unit tangent at `at` that leads most steeply away from the sea, by the
## shore's metres `angle` radians either way.
func _inland(at: Vector3, angle: float) -> Vector3:
	var east := _tangent(at, 0.0)
	var north := _tangent(at, 0.5 * PI)
	var away := east * (nearest_shore_m(_toward(at, angle, 0.0)) - nearest_shore_m(_toward(at, angle, PI))) \
		+ north * (nearest_shore_m(_toward(at, angle, 0.5 * PI)) - nearest_shore_m(_toward(at, angle, 1.5 * PI)))
	return away.normalized() if away.length_squared() > 0.0 else east

## By point of `spine`, the metres it stands over the open ground before its
## passes: `top` at the tallest, about a crest drawn from `rng` a quarter to
## three quarters along it and falling toward each end to RANGE_END of the
## crest, its summits and saddles from `summits`. A place's mountain's crest
## stands at its point `crest_at` instead (-1: drawn), and its summits' noise
## leans to its top toward it over MOUNTAIN_CREST_REACH metres either way (by
## `along`, its metres along by point; a raised cosine), so it is the tallest.
static func _spine_heights(spine: PackedVector3Array, top: float, rng: RandomNumberGenerator,
		summits: FastNoiseLite, crest_at := -1, along := PackedFloat64Array()) -> PackedFloat64Array:
	var n := spine.size()
	var crest := rng.randf_range(0.25, 0.75)
	if crest_at >= 0:
		crest = float(crest_at) / float(n - 1)
	var raw := PackedFloat64Array()
	raw.resize(n)
	var most := 0.0
	for i in n:
		var t := float(i) / float(n - 1)
		var u := (t - crest) / (crest if t < crest else 1.0 - crest)
		var lean := clampf(summits.get_noise_3dv(spine[i]), -1.0, 1.0)
		if crest_at >= 0:
			var off := absf(along[i] - along[crest_at])
			if off < MOUNTAIN_CREST_REACH:
				lean = lerpf(lean, 1.0, 0.5 + 0.5 * cos(PI * off / MOUNTAIN_CREST_REACH))
		raw[i] = lerpf(RANGE_END, 1.0, 1.0 - u * u) * (1.0 + SUMMITS * lean)
		most = maxf(most, raw[i])
	for i in n:
		raw[i] = raw[i] / most * top
	return raw

## A range's heights by spine point: `rise` (its heights before its passes,
## _spine_heights, `along` metres along by point) with each of `passes` dipped
## into it (_notch) to a depth drawn from PASS_DEPTH by `rng`.
static func _dip_passes(rise: PackedFloat64Array, along: PackedFloat64Array, passes: PackedInt32Array,
		rng: RandomNumberGenerator) -> PackedFloat32Array:
	var tall := rise.duplicate()
	for at in passes:
		_notch(tall, along, at, rng.randf_range(PASS_DEPTH.x, PASS_DEPTH.y))
	var out := PackedFloat32Array()
	out.resize(tall.size())
	for i in tall.size():
		out[i] = tall[i]
	return out

## Dips `tall` (heights by spine point, `along` metres along the spine to each)
## to a pass at point `at` (§6). About it the ground is drawn down toward `low`,
## `depth` of the highest point within PASS_SUMMIT metres either way as it
## stands once dipped, by a raised cosine PASS_WIDTH metres across at half its
## depth and nothing PASS_WIDTH metres off; `low` is found by drawing it down
## from the summits' height until it holds (each round's change is at most
## `depth` times the last's, so forty settle it to well under a millimetre).
## The pass stands at `low` or at the lowest of the notch, if any point there
## already stood lower: the notch's low, and nothing is ever raised. Where
## _pass_room holds, that keeps it PASS_DEPTH of its summits.
static func _notch(tall: PackedFloat64Array, along: PackedFloat64Array, at: int, depth: float) -> void:
	var near := PackedInt32Array()
	var pull := PackedFloat64Array()
	for k in tall.size():
		var off := absf(along[k] - along[at])
		if k != at and off <= maxf(PASS_SUMMIT, PASS_WIDTH):
			near.append(k)
			pull.append(0.5 + 0.5 * cos(PI * off / PASS_WIDTH) if off < PASS_WIDTH else 0.0)
	var low := 0.0
	for k in near:
		if absf(along[k] - along[at]) <= PASS_SUMMIT:
			low = maxf(low, tall[k])
	low *= depth
	for round in 40:
		var summit := 0.0
		for e in near.size():
			var k := near[e]
			if absf(along[k] - along[at]) <= PASS_SUMMIT:
				summit = maxf(summit, tall[k] - pull[e] * maxf(0.0, tall[k] - low))
		low = depth * summit
	var least := minf(tall[at], low)
	for e in near.size():
		var k := near[e]
		tall[k] -= pull[e] * maxf(0.0, tall[k] - low)
		if pull[e] > 0.0:
			least = minf(least, tall[k])
	tall[at] = least

## Lays shapes.ranges on the map. For each range a front over the cells, from
## those its spine crosses, finds every cell whose centre lies within its
## half-width and a cell of the spine, and lists the range near it with the
## segments that may hold the spine's nearest point to any point of the cell
## (those as near its centre as the nearest and two cells more: a point of a
## cell is within 0.77 of a cell of its centre). At those cells' corners
## (each one's nearest segment found down or up the spine from its cell
## centre's while it nears, as the centre's is from the cell it was reached
## from): S_RIDGE, metres to the nearest spine of any range; S_MOUNTAIN, 1 at a spine
## falling evenly to 0 at its half-width, the most of any range; and the base
## raised by the spine's height there times that weight squared, the most of
## any range. Neither weight nor rise on the water's edge or at sea: a range
## ends at the coast, and its shore is a cliff. `canon` is by k the k standing
## for a corner's copies. Each segment's angle to a point is _segment_angle's,
## written out over the segments' chords and their squares worked out once: this
## runs for every cell and corner a range reaches, and the calls cost most of it.
## Its flanks (_flank_sides, by `floors`, each valley's floor by the later of
## its two ranges): a flank facing a neighbour across a valley lifts the base
## past its half-width to the valley's floor, its rise from MOUNTAINS_FROM's
## (a quarter of the spine's height) falling as (1 - t)^2 over the longer run;
## an outer flank (but a place's mountain's escarpment, its face toward its
## place: "escarpment_toward") sets S_FOOTHILL, how tall foothills may stand there:
## WorldTerrain.FOOTHILL_MOST of the spine's height to its half-width, easing
## to nothing over the band past it (its far edge FOOTHILL_BAND.y, less a cell
## and a half the corners blend over, never under FOOTHILL_BAND.x), less the
## lift, faded by a beach (FOOTHILL_SHORE) and a kept disc (FOOTHILL_KEEP). The
## front goes past the half-width only as far as either side reaches there,
## and the range is not listed near those cells.
func _lay_ranges(recipe: WorldRecipe, dirs: PackedVector3Array, canon: PackedInt32Array, edge: float,
		floors: PackedFloat64Array) -> void:
	var radius := shapes.radius_m
	var count := dirs.size()
	var up := PlanMap.SIDE
	var n := PlanMap.CELLS
	var shore := map.values_of(S_SHORE)
	var ridge := PackedFloat32Array()
	ridge.resize(count)
	ridge.fill(INF)
	var weight := PackedFloat32Array()
	weight.resize(count)
	weight.fill(0.0)
	var lift := PackedFloat32Array()
	lift.resize(count)
	lift.fill(0.0)
	var hill := PackedFloat32Array()
	hill.resize(count)
	hill.fill(0.0)
	var band := maxf(WorldTerrain.FOOTHILL_BAND.x, WorldTerrain.FOOTHILL_BAND.y - 1.5 * edge)
	var flanks := _flank_sides(floors)
	# The corners (canon k) any range reaches, in the order first reached.
	var touched := PackedInt32Array()
	# By cell, and by canon k: the last range to reach it.
	var seen := PackedInt32Array()
	seen.resize(CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS)
	seen.fill(-1)
	var done := PackedInt32Array()
	done.resize(count)
	done.fill(-1)
	var near := PackedInt32Array()
	near.resize(4)
	var span := 2.0 * edge / radius
	for r in shapes.ranges.size():
		var shape: Dictionary = shapes.ranges[r]
		var spine: PackedVector3Array = shape.spine
		var tall: PackedFloat32Array = shape.height
		var half: float = shape.half_width
		var end := spine.size() - 2
		var reach := (half + edge) / radius
		var sides := flanks[r]
		# By point: its flanks' normal (_flank_normal); either side's outer
		# share and reach past the half-width to a valley's floor
		# (_flank_sides), and how far past it that side reaches at all (its
		# foothills' band or its valley's side); and the most of those.
		var normal := PackedVector3Array()
		normal.resize(spine.size())
		var outer_l := PackedFloat64Array()
		outer_l.resize(spine.size())
		var outer_r := PackedFloat64Array()
		outer_r.resize(spine.size())
		var past_l := PackedFloat64Array()
		past_l.resize(spine.size())
		var past_r := PackedFloat64Array()
		past_r.resize(spine.size())
		var out_l := PackedFloat64Array()
		out_l.resize(spine.size())
		var out_r := PackedFloat64Array()
		out_r.resize(spine.size())
		# Either side's share that has foothills: its outer share, but none on
		# a place's mountain's face toward its place, its escarpment (spec §7):
		# the side (as `x` below has it, 1 or -1; 0 for none) the place lies on
		# from the spine's nearest point.
		var scarp := 0.0
		if shape.has("escarpment_toward"):
			var toward: Vector3 = shape.escarpment_toward
			scarp = signf(toward.dot(_flank_normal(spine, _nearest_point(spine, toward))))
		var hills_l := PackedFloat64Array()
		hills_l.resize(spine.size())
		var hills_r := PackedFloat64Array()
		hills_r.resize(spine.size())
		var most := 0.0
		for e in spine.size():
			normal[e] = _flank_normal(spine, e)
			outer_l[e] = sides[4 * e]
			outer_r[e] = sides[4 * e + 1]
			past_l[e] = sides[4 * e + 2]
			past_r[e] = sides[4 * e + 3]
			hills_l[e] = 0.0 if scarp < 0.0 else outer_l[e]
			hills_r[e] = 0.0 if scarp > 0.0 else outer_r[e]
			# Its valleys' sides reach farthest where the spine is lowest
			# (_valley_reach): the lowest of it and its neighbours, between
			# which its segments' corners lie.
			var low := minf(tall[e], minf(tall[maxi(e - 1, 0)], tall[mini(e + 1, spine.size() - 1)]))
			out_l[e] = maxf(band if hills_l[e] > 0.0 else 0.0, _valley_reach(half, past_l[e], low) if outer_l[e] < 1.0 else 0.0)
			out_r[e] = maxf(band if hills_r[e] > 0.0 else 0.0, _valley_reach(half, past_r[e], low) if outer_r[e] < 1.0 else 0.0)
			most = maxf(most, maxf(out_l[e], out_r[e]))
		var far := (half + most + edge) / radius
		# By segment: its chord, and the chord's square.
		var chord := PackedVector3Array()
		chord.resize(end + 1)
		var square := PackedFloat64Array()
		square.resize(end + 1)
		for s in end + 1:
			chord[s] = spine[s + 1] - spine[s]
			square[s] = chord[s].length_squared()
		# The front: cells to visit, and by each where to start looking, the
		# nearest segment and the window of the cell it was reached from.
		var todo := PackedInt32Array()
		var hint := PackedVector3Array()
		for s in spine.size():
			var c := map.cell_of_number(spine[s])
			if seen[c] != r:
				seen[c] = r
				todo.append(c)
				var h := mini(s, end)
				hint.append(Vector3(h, h, h))
		var at := 0
		while at < todo.size():
			var c := todo[at]
			var from := Vector3i(hint[at])
			at += 1
			var mid := _centres[c]
			# The segment nearest the centre: down or up the spine from the
			# hint while it nears; well past the half-width, the hint's own if
			# the centre falls within it (the spine as good as straight there).
			var h := from.x
			var p := spine[h]
			var ab := chord[h]
			var along := (mid - p).dot(ab) / square[h]
			var best := mid.angle_to(p + ab * clampf(along, 0.0, 1.0))
			if best <= reach + span or along <= 0.0 or along >= 1.0:
				while h > 0:
					p = spine[h - 1]
					ab = chord[h - 1]
					var a := mid.angle_to(p + ab * clampf((mid - p).dot(ab) / square[h - 1], 0.0, 1.0))
					if a >= best:
						break
					best = a
					h -= 1
				while h < end:
					p = spine[h + 1]
					ab = chord[h + 1]
					var a := mid.angle_to(p + ab * clampf((mid - p).dot(ab) / square[h + 1], 0.0, 1.0))
					if a >= best:
						break
					best = a
					h += 1
			if best > far:
				continue
			if best > reach:
				# Past the half-width, only as far as its side reaches (either
				# at an end, whose cap blends the two).
				var need: float
				if h == 0 or h == end:
					need = maxf(maxf(out_l[h], out_l[h + 1]), maxf(out_r[h], out_r[h + 1]))
				elif mid.dot(normal[h]) > 0.0:
					need = maxf(out_r[h], out_r[h + 1])
				else:
					need = maxf(out_l[h], out_l[h + 1])
				if best > (half + need + edge) / radius:
					continue
			# Listed near: its window, every segment about h within `bound`,
			# its ends moved from the last cell's, out while within it or in
			# while not. Past the half-width (not listed): only h.
			var listed := best <= reach
			var first := h
			var last := h
			if listed:
				var bound := best + span
				first = mini(from.y, h)
				var out := false
				if first > 0:
					p = spine[first - 1]
					ab = chord[first - 1]
					out = mid.angle_to(p + ab * clampf((mid - p).dot(ab) / square[first - 1], 0.0, 1.0)) <= bound
				if out:
					first -= 1
					while first > 0:
						p = spine[first - 1]
						ab = chord[first - 1]
						if mid.angle_to(p + ab * clampf((mid - p).dot(ab) / square[first - 1], 0.0, 1.0)) > bound:
							break
						first -= 1
				else:
					while first < h:
						p = spine[first]
						ab = chord[first]
						if mid.angle_to(p + ab * clampf((mid - p).dot(ab) / square[first], 0.0, 1.0)) <= bound:
							break
						first += 1
				last = maxi(from.z, h)
				out = false
				if last < end:
					p = spine[last + 1]
					ab = chord[last + 1]
					out = mid.angle_to(p + ab * clampf((mid - p).dot(ab) / square[last + 1], 0.0, 1.0)) <= bound
				if out:
					last += 1
					while last < end:
						p = spine[last + 1]
						ab = chord[last + 1]
						if mid.angle_to(p + ab * clampf((mid - p).dot(ab) / square[last + 1], 0.0, 1.0)) > bound:
							break
						last += 1
				else:
					while last > h:
						p = spine[last]
						ab = chord[last]
						if mid.angle_to(p + ab * clampf((mid - p).dot(ab) / square[last], 0.0, 1.0)) <= bound:
							break
						last -= 1
			if listed:
				shapes.add_near(c, PlanShapes.RANGE * PlanShapes.SHAPES + r, first, last)
			var k0 := _first_corner(c)
			for e in 4:
				var k := canon[k0 + (e & 1) + (e >> 1) * up]
				if done[k] == r:
					continue
				done[k] = r
				var d := dirs[k]
				# The nearest segment down or up the spine from the centre's
				# while it nears, as the centre's was found; past the
				# half-width the centre's if the corner falls within it (the
				# spine as good as straight across a cell there).
				var a := spine[h]
				ab = chord[h]
				var on := (d - a).dot(ab) / square[h]
				var at_t := clampf(on, 0.0, 1.0)
				var angle := d.angle_to(a + ab * at_t)
				var at_s := h
				if listed or on <= 0.0 or on >= 1.0:
					while at_s > 0:
						a = spine[at_s - 1]
						ab = chord[at_s - 1]
						var t := clampf((d - a).dot(ab) / square[at_s - 1], 0.0, 1.0)
						var by := d.angle_to(a + ab * t)
						if by >= angle:
							break
						angle = by
						at_t = t
						at_s -= 1
					while at_s < end:
						a = spine[at_s + 1]
						ab = chord[at_s + 1]
						var t := clampf((d - a).dot(ab) / square[at_s + 1], 0.0, 1.0)
						var by := d.angle_to(a + ab * t)
						if by >= angle:
							break
						angle = by
						at_t = t
						at_s += 1
				var height := lerpf(tall[at_s], tall[at_s + 1], at_t)
				var metres := angle * radius
				if ridge[k] == INF:
					touched.append(k)
				ridge[k] = minf(ridge[k], metres)
				if shore[k] > 0.0:
					var w := 1.0 - minf(metres / half, 1.0)
					weight[k] = maxf(weight[k], w)
					var rise := height * w * w
					if metres > 0.5 * half:
						# Its side of the spine (the sine of its angle off it):
						# past an end, the cap's two sides blended over its
						# middle, 30 degrees either way of the spine's line.
						var x := d.dot(normal[at_s] if at_t < 0.5 else normal[at_s + 1])
						var past: float
						var outer: float
						var hills: float
						if (at_s == 0 and at_t <= 0.0) or (at_s == end and at_t >= 1.0):
							var tip := at_s if at_t < 0.5 else at_s + 1
							var b := smoothstep(-0.5 * angle, 0.5 * angle, x)
							past = lerpf(past_l[tip], past_r[tip], b)
							outer = lerpf(outer_l[tip], outer_r[tip], b)
							hills = lerpf(hills_l[tip], hills_r[tip], b)
						elif x > 0.0:
							past = lerpf(past_r[at_s], past_r[at_s + 1], at_t)
							outer = lerpf(outer_r[at_s], outer_r[at_s + 1], at_t)
							hills = lerpf(hills_r[at_s], hills_r[at_s + 1], at_t)
						else:
							past = lerpf(past_l[at_s], past_l[at_s + 1], at_t)
							outer = lerpf(outer_l[at_s], outer_l[at_s + 1], at_t)
							hills = lerpf(hills_l[at_s], hills_l[at_s + 1], at_t)
						if outer < 1.0:
							var run := 1.0 - minf((metres - 0.5 * half) / _valley_run(half, past, height, 1.0 - outer), 1.0)
							rise = 0.25 * height * run * run
						if hills > 0.0 and metres < half + band:
							hill[k] = maxf(hill[k], WorldTerrain.FOOTHILL_MOST * height * hills \
								* (1.0 - smoothstep(half, half + band, metres)))
					lift[k] = maxf(lift[k], rise)
			# _cell_neighbours, written out away from a face's edge.
			var i := c % n
			var j := (c / n) % n
			if i > 0 and j > 0 and i < n - 1 and j < n - 1:
				near[0] = c + 1
				near[1] = c - 1
				near[2] = c + n
				near[3] = c - n
			else:
				_cell_neighbours(c, near)
			for o in near:
				if seen[o] != r:
					seen[o] = r
					todo.append(o)
					hint.append(Vector3(h, first, last))
	# The fields at those corners: the base raised where lifted, and the
	# foothills where their height is over the lift.
	var raised := PackedInt32Array()
	var hills := PackedInt32Array()
	for k in touched:
		if lift[k] > 0.0:
			raised.append(k)
		if hill[k] > lift[k]:
			var tall := (hill[k] - lift[k]) * smoothstep(BEACH_WIDTH, BEACH_WIDTH + FOOTHILL_SHORE, shore[k])
			for keep: Dictionary in recipe.keeps:
				var clear: float = keep.radius + keep.blend
				tall *= smoothstep(clear + FOOTHILL_KEEP.x * edge, clear + FOOTHILL_KEEP.y * edge, dirs[k].angle_to(keep.dir) * radius)
			if tall > 0.0:
				hill[k] = tall
				hills.append(k)
	map.set_at(S_RIDGE, touched, ridge)
	map.set_at(S_MOUNTAIN, touched, weight)
	map.set_at(S_BASE, raised, lift, true)
	map.set_at(S_FOOTHILL, hills, hill)
	map.set_at(S_LIFT, raised, lift)

## The run, metres from half its half-width `half` out, over which a flank
## facing a valley falls from a quarter of its spine's height `height` to
## nothing as (1 - t)^2, reaching `past` metres past its half-width (short of
## it if less than 0) to the valley's drawn floor: so long that it stands
## VALLEY_FLAT over the floor there (1 - t is 2 sqrt(VALLEY_FLAT / height) at
## its end, at most VALLEY_TAIL_MOST), and the ground the ranges lift under
## VALLEY_FLAT is the drawn floor whatever the spine's height; the tail
## eased in by the flank's `inner` share (1 facing a valley), so it meets its
## plain profile where it stops facing one. Pure.
static func _valley_run(half: float, past: float, height: float, inner: float) -> float:
	var tail := minf(2.0 * sqrt(VALLEY_FLAT / maxf(height, VALLEY_FLAT)), VALLEY_TAIL_MOST) * inner
	return (0.5 * half + past) / (1.0 - tail)

## How far past its half-width `half` a flank facing a valley lifts the
## ground at all, `past` metres to the drawn floor, on a spine of `height`
## (its lowest). Pure.
static func _valley_reach(half: float, past: float, height: float) -> float:
	return maxf(_valley_run(half, past, height, 1.0) - 0.5 * half, 0.0)

## The unit normal to `spine` at its point k that tells its flanks apart (§6):
## square to its heading over FLANK_SMOOTH points either way, so a kink or a
## short loop in a spine drawn beside another (_beside, on a bend's inside)
## never swaps its sides.
static func _flank_normal(spine: PackedVector3Array, k: int) -> Vector3:
	var p := spine[k]
	var t := spine[mini(k + FLANK_SMOOTH, spine.size() - 1)] - spine[maxi(k - FLANK_SMOOTH, 0)]
	return p.cross(t - p * p.dot(t)).normalized()

## By range, by point of its spine, four values (§6): the share of its flank
## on the side its normal (_flank_normal) points away from that is outer, and
## the share on the side it points to; then on each side in
## that order, the metres its lift reaches past its half-width toward a valley's
## floor (less than 0 where it ends short of it, the floor nearer). A flank is
## inner (no foothills) where a neighbour of its group (one
## drawn beside it, or it beside) lies across from the point: the neighbour's
## nearest point is not one of its ends, or the point lies past that end by
## less than FOOTHILL_BAND.y (a valley's mouth, open before the hills begin),
## easing out over the neighbour's half-width more. There the flank
## reaches out by its share (its half-width's of the two) of how far the
## neighbours' feet stand apart past the valley's floor (`floors`, by the
## later of the two), as much as it lies across; or, the feet nearer than the
## floor, falls short by its share of that, at most VALLEY_SQUEEZE of its
## half-width. Of two neighbours on one side, the nearer draws its valley.
func _flank_sides(floors: PackedFloat64Array) -> Array[PackedFloat32Array]:
	var radius := shapes.radius_m
	var out: Array[PackedFloat32Array] = []
	for r in shapes.ranges.size():
		var g: Dictionary = shapes.ranges[r]
		var spine: PackedVector3Array = g.spine
		var half: float = g.half_width
		var n := spine.size()
		var sides := PackedFloat32Array()
		sides.resize(4 * n)
		for s in n:
			sides[4 * s] = 1.0
			sides[4 * s + 1] = 1.0
			sides[4 * s + 2] = 0.0
			sides[4 * s + 3] = 0.0
		# By point and side, the nearest neighbour across so far (radians):
		# it alone draws that side's valley.
		var nearest := PackedFloat64Array()
		nearest.resize(2 * n)
		nearest.fill(INF)
		for o in shapes.ranges.size():
			var h: Dictionary = shapes.ranges[o]
			if o == r or h.group != g.group or (h.beside != r and g.beside != o):
				continue
			var other: PackedVector3Array = h.spine
			var other_half: float = h.half_width
			var floor_m := floors[maxi(r, o)]
			var last := other.size() - 2
			var before := -_heading_at(other, 0)
			var after := _heading_at(other, other.size() - 1)
			# By segment, half its angle: none of it is nearer a point than
			# the nearer of its ends less that.
			var halves := PackedFloat64Array()
			halves.resize(last + 1)
			for e in last + 1:
				halves[e] = 0.5 * other[e].angle_to(other[e + 1])
			var ends := PackedFloat64Array()
			ends.resize(other.size())
			for s in n:
				var p := spine[s]
				# The nearest segment, of all of them (a walk from the last
				# point's stops in a wiggle of the other's spine, far from
				# it): from those by the nearest point, the rest tried only
				# where they could be nearer.
				var near_end := 0
				for e in other.size():
					ends[e] = p.angle_to(other[e])
					if ends[e] < ends[near_end]:
						near_end = e
				var at := maxi(near_end - 1, 0)
				var best := _segment_angle(other, at, p)
				if near_end > 0 and near_end <= last:
					var a := _segment_angle(other, near_end, p)
					if a < best:
						best = a
						at = near_end
				for e in last + 1:
					if minf(ends[e], ends[e + 1]) - halves[e] >= best:
						continue
					var a := _segment_angle(other, e, p)
					if a < best:
						best = a
						at = e
				var a0 := other[at]
				var ab := other[at + 1] - a0
				var t := clampf((p - a0).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var q := a0 + ab * t
				var beyond := 0.0
				if at == 0 and t <= 0.0:
					beyond = maxf((p - other[0]).dot(before), 0.0) * radius
				elif at == last and t >= 1.0:
					beyond = maxf((p - other[last + 1]).dot(after), 0.0) * radius
				var across := 1.0 - smoothstep(WorldTerrain.FOOTHILL_BAND.y, WorldTerrain.FOOTHILL_BAND.y + other_half, beyond)
				if across <= 0.0:
					continue
				var side := 1 if (q - p).dot(_flank_normal(spine, s)) > 0.0 else 0
				sides[4 * s + side] = minf(sides[4 * s + side], 1.0 - across)
				if best >= nearest[2 * s + side]:
					continue
				nearest[2 * s + side] = best
				var gap := best * radius - half - other_half - floor_m
				sides[4 * s + 2 + side] = maxf(across * gap * half / (half + other_half), -VALLEY_SQUEEZE * half)
		out.append(sides)
	return out

## Draws the ranges' spurs into shapes.spurs and lists each near the cells its
## sides reach (smaller WADIS spec §6, §11: analytic shapes, as the spines are).
## Along each flank of each range, from its first point: the first spur half
## SPUR_EVERY (drawn) on, each next SPUR_EVERY (drawn) on from the last, while
## half SPUR_EVERY.x of the spine is left; one that would leave within
## SPUR_PASS_CLEAR of a pass is moved out of its reach, past it if that keeps it
## SPUR_EVERY.y or less from the last, else before it (which then keeps it
## SPUR_EVERY.x or more on). Each is then drawn by _spur and listed by
## _list_spur, or left out if a cell it would be listed near has a corner
## within SPUR_SHORE of the water (so the sea cliffs, which look CLIFF_LOOK in
## from the water, never meet one). `shore` is each corner's metres to the
## nearest shore, by k.
func _spurs(recipe: WorldRecipe, dirs: PackedVector3Array, shore: PackedFloat32Array) -> void:
	var radius := recipe.radius_m
	var rng := WorldSeed.rng(recipe.seed, &"plan_spurs")
	var edge := CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH)
	var seen := PackedInt32Array()
	seen.resize(CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS)
	seen.fill(0)
	var tried := 0
	for r in shapes.ranges.size():
		var g: Dictionary = shapes.ranges[r]
		var along := _along(g.spine, radius)
		var length := along[along.size() - 1]
		var passes := PackedFloat64Array()
		for k: int in g.passes:
			passes.append(along[k])
		for side: int in [1, -1]:
			var last := -INF
			var at := 0.5 * rng.randf_range(SPUR_EVERY.x, SPUR_EVERY.y)
			while true:
				for low in passes:
					if absf(at - low) < SPUR_PASS_CLEAR:
						var past := low + SPUR_PASS_CLEAR
						at = past if last == -INF or past - last <= SPUR_EVERY.y else low - SPUR_PASS_CLEAR
				if at > length - 0.5 * SPUR_EVERY.x:
					break
				var spur := _spur(g, along, at, side, rng)
				spur["range"] = r
				tried += 1
				if _list_spur(spur, dirs, shore, edge, seen, tried):
					last = at
				at += rng.randf_range(SPUR_EVERY.x, SPUR_EVERY.y)

## A spur of range `g` (whose spine's metres along by point are `along`) leaving
## it `at` metres along, on its `side` (1: the side spine[k].cross(spine[k + 1]
## - spine[k]) points to; -1 the other), as PlanShapes.spurs records it (without
## its "range" and "cells"). Its height and length are drawn from `rng`. It runs
## straight out across the spine, on the great circle through where it leaves
## (`foot`) square to the spine's segment there. Its crest leaves the flank
## (whose rise over the open ground, _lay_ranges', is the spine's height H there
## times (1 - m / half-width) squared, m metres out) where the flank stands s of
## H, s drawn from SPUR_HEIGHT, at first level with the flank's own fall there
## (`lean`); it stands over the flank by lean * t * (1 - t / L) t metres along it
## (L its length), so it falls more gently than the flank, stands clear of it
## most at its middle, a quarter of its length times lean over it, and meets it
## again at its end. Its sides fall either side of its line at the flank's own
## slope at each of its points (its "fall"), gentler the farther out: so it is
## narrow where it leaves the crest and broad lower down, and its "reach" is
## the most its sides reach, over its points (between two, the ratio of two
## straight lines, at its larger end). Its length is drawn so it ends SPUR_FOOT
## of the half-width out at most and reaches past the mountains' edge SPUR_CROSS
## times as far as that edge is from where it leaves, within SPUR_LENGTH.
func _spur(g: Dictionary, along: PackedFloat64Array, at: float, side: int, rng: RandomNumberGenerator) -> Dictionary:
	var radius := shapes.radius_m
	var spine: PackedVector3Array = g.spine
	var tall: PackedFloat32Array = g.height
	var half: float = g.half_width
	var k := 0
	while k < spine.size() - 2 and along[k + 1] <= at:
		k += 1
	var f := (at - along[k]) / (along[k + 1] - along[k])
	var a := spine[k]
	var b := spine[k + 1]
	var foot := a.lerp(b, f).normalized()
	var across := foot.cross(b - a).normalized() * side
	# Beside a pass on a bending spine, square to the spine would close on the
	# pass's line (the great circle through the pass square to the spine there,
	# as a path through it runs): there it heads the way of that line instead.
	var ahead := SPUR_LENGTH.y / radius
	for low: int in g.passes:
		if absf(along[low] - at) > SPUR_PASS_CLEAR + SPUR_EVERY.x:
			continue
		var pole := spine[low].cross(spine[low].cross(spine[low + 1] - spine[low - 1])).normalized()
		var end := foot * cos(ahead) + across * sin(ahead)
		if absf(end.dot(pole)) < absf(foot.dot(pole)):
			var way := pole.cross(foot).normalized()
			across = way if way.dot(across) > 0.0 else -way
	var top := lerpf(tall[k], tall[k + 1], f)
	var u := sqrt(rng.randf_range(SPUR_HEIGHT.x, SPUR_HEIGHT.y))
	var leaves := half * (1.0 - u)
	var longest := minf(SPUR_LENGTH.y, half * (SPUR_FOOT - 1.0 + u))
	var least := clampf(SPUR_CROSS * half * (u - MOUNTAINS_FROM), SPUR_LENGTH.x, longest)
	var length := rng.randf_range(least, longest)
	var lean := 2.0 * top * u / half
	var count := maxi(2, ceili(length / SPUR_STEP) + 1)
	var path := PackedVector3Array()
	var height := PackedFloat32Array()
	var over := PackedFloat32Array()
	var fall := PackedFloat32Array()
	var reach := 0.0
	for j in count:
		var t := length * j / (count - 1)
		var m := leaves + t
		var clear := lean * t * (1.0 - t / length)
		var flank := 1.0 - m / half
		path.append(foot * cos(m / radius) + across * sin(m / radius))
		height.append(top * flank * flank + clear)
		over.append(clear)
		fall.append(2.0 * top * flank / half)
		reach = maxf(reach, clear / fall[j])
	return {"side": side, "along": at, "from": k + 1 if f > 0.5 else k, "path": path, "height": height,
		"over": over, "fall": fall, "reach": reach}

## Adds `spur` (_spur's, with its "range") to shapes.spurs and lists it near
## every cell its sides may reach (its "cells"), and gives true; or, if any of
## those cells has a corner within SPUR_SHORE of the water (`shore`, by k),
## leaves it out and gives false. Its cells are those whose centre lies within
## its reach and 0.8 of a cell (`edge` metres: a point of a cell is within 0.77
## of a cell of its centre) of its path, found by a front from the cell of its
## path's first point. `seen` is by cell the last spur tried to look at it, `id`
## this one's (numbered from 1 by the spurs tried), shared by every spur so it
## is never cleared. By dot products alone: this runs for every cell round
## every spur while the plan is built.
func _list_spur(spur: Dictionary, dirs: PackedVector3Array, shore: PackedFloat32Array, edge: float,
		seen: PackedInt32Array, id: int) -> bool:
	var path: PackedVector3Array = spur.path
	var root := path[0]
	var end := path[path.size() - 1]
	var pole := root.cross(end).normalized()
	var way := pole.cross(root)
	var span := root.angle_to(end)
	var span_cos := cos(span)
	var span_sin := sin(span)
	var within: float = (spur.reach + 0.8 * edge) / shapes.radius_m
	var within_sin := sin(within)
	var within_cos := cos(within)
	var cells := PackedInt32Array()
	# From the cell of its root: the cells within reach of its path are one
	# body round it.
	var todo := PackedInt32Array([map.cell_number(root)])
	seen[todo[0]] = id
	var near := PackedInt32Array()
	near.resize(4)
	var n := PlanMap.CELLS
	var up := PlanMap.SIDE
	var at := 0
	while at < todo.size():
		var c := todo[at]
		at += 1
		var k := ((c / (n * n)) * up + (c / n) % n) * up + c % n
		var mid := _centres[c]
		var x := mid.dot(root)
		var y := mid.dot(way)
		# Its foot on the circle between the ends: within reach of the circle;
		# else within reach of the nearer end.
		var between := y >= 0.0 and y * span_cos - x * span_sin <= 0.0 and x > 0.0
		if between:
			if absf(mid.dot(pole)) > within_sin:
				continue
		elif maxf(x, mid.dot(end)) < within_cos:
			continue
		if minf(minf(shore[k], shore[k + 1]), minf(shore[k + up], shore[k + up + 1])) < SPUR_SHORE:
			return false
		cells.append(c)
		var i := c % n
		var j := (c / n) % n
		if i > 0 and j > 0 and i < n - 1 and j < n - 1:
			# _cell_neighbours(c, near) off a face's edge, written out.
			near[0] = c + 1
			near[1] = c - 1
			near[2] = c + n
			near[3] = c - n
		else:
			_cell_neighbours(c, near)
		for o in near:
			if seen[o] != id:
				seen[o] = id
				todo.append(o)
	shapes.add_near_cells(cells, PlanShapes.SPUR * PlanShapes.SHAPES + shapes.spurs.size())
	spur["cells"] = cells
	shapes.spurs.append(spur)
	return true

## Draws the dials' plateau regions into shapes.plateaus (§5.4 step 4) and lays
## them on the map (_lay_plateaus). The `plateaus` share is split evenly between
## a seeded number of regions, each the first of a seeded run of centres,
## inland of the sea, whose region grows (_grow, then _tidy) to its share clear
## of the sea's cells, of the ranges' flanks (a cell with a corner of any
## weight), of the kept discs and of the regions before it. A region is as full
## as the room lets it be: one that finds little is small, never an error.
## `shore` is each corner's metres to the nearest shore, by k; `copies` are each
## face-edge corner's copies (PlanMap.corner_copies).
func _plateaus(recipe: WorldRecipe, dirs: PackedVector3Array, shore: PackedFloat32Array, copies: Dictionary) -> void:
	if dials.plateaus <= 0.0:
		return
	var radius := recipe.radius_m
	var edge := CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH)
	var rng := WorldSeed.rng(recipe.seed, &"plan_plateaus")
	var noise := _noise(recipe, &"plan_plateau_edge", PLATEAU_WAVE, 2)
	var canon := _canon(copies, dirs.size())
	var full := PackedByteArray()
	full.resize(dirs.size())
	full.fill(4)
	for k: int in copies:
		var group: PackedInt32Array = copies[k]
		if group.size() == 3:
			full[group[0]] = 3
	var count := rng.randi_range(PLATEAU_REGIONS.x, PLATEAU_REGIONS.y)
	var share := dials.plateaus / count
	var area := 4.0 * PI * share * PLATEAU_GROW
	var reach := acos(1.0 - 2.0 * share) * radius
	var rough := PLATEAU_ROUGH * reach
	var step := edge / 8.0
	# 1 for each cell of the sea, and then of each region and the two cells
	# round it, so no two regions share even a corner (meant in cells, as _take
	# says).
	var taken := PackedByteArray()
	taken.resize(CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS)
	taken.fill(0)
	for sea: Dictionary in shapes.seas:
		for c: int in sea.cells:
			taken[c] = 1
	# Cells with a corner on a range's flanks are not for plateaus: the cells
	# the ranges are listed near, which reach as far as any of their weight.
	var blocked := PackedByteArray()
	blocked.resize(taken.size())
	blocked.fill(0)
	shapes.mark_near_ranges(blocked)
	# Each kept disc as Vector4(direction, the cosine of the angle within
	# which a cell is in it or its blend).
	var discs: Array[Vector4] = []
	for keep: Dictionary in recipe.keeps:
		var angle: float = (keep.radius + keep.blend + edge) / radius
		var dir: Vector3 = keep.dir
		discs.append(Vector4(dir.x, dir.y, dir.z, cos(angle)))
	var inland := PLATEAU_INLAND_CELLS * edge
	_cell_terms(taken.size())
	for n in count:
		var top := rng.randf_range(PLATEAU_TOP.x, PLATEAU_TOP.y)
		var best := PackedInt32Array()
		var best_got := -1.0
		for attempt in PLATEAU_TRIES:
			var centre := _anywhere(rng)
			var start := PlanShapes.cell_index(map.cell_of(centre))
			var mid := _centres[start]
			if taken[start] != 0 or blocked[start] != 0 or _in_discs(mid, discs) or shore[_first_corner(start)] < inland:
				continue
			var priority := func(c: int) -> float:
				if blocked[c] != 0:
					return INF
				# A cell's middle and its roughness (INF in a kept disc), the same
				# for every region and attempt, worked out once (_cell_terms).
				if _cell_known[c] == 0:
					var at := _centres[c]
					_cell_mid[c] = at
					_cell_term[c] = INF if _in_discs(at, discs) \
						else rough * (1.0 + clampf(noise.get_noise_3dv(at), -1.0, 1.0))
					_cell_known[c] = 1
				var term := _cell_term[c]
				if term == INF:
					return INF
				return acos(minf(_cell_mid[c].dot(mid), 1.0)) * radius + term
			var grown := _grow(start, area, priority, step, taken, dirs)
			var cells := _tidy(grown.cells, priority, taken, canon, full)
			# Tidying moves a few cells: the grown area is near enough.
			var got: float = grown.area
			if got > best_got:
				best = cells
				best_got = got
			if got >= area * PLATEAU_FULL:
				break
		if best.is_empty():
			continue
		shapes.plateaus.append({"cells": best, "top": top})
		_take(best, taken)
	_cell_terms(0)
	_lay_plateaus(canon, full)

## True if `d` is within any of `discs` (Vector4 of a direction and the cosine
## of an angle, as _plateaus makes them).
static func _in_discs(d: Vector3, discs: Array[Vector4]) -> bool:
	for disc in discs:
		if d.x * disc.x + d.y * disc.y + d.z * disc.z > disc.w:
			return true
	return false

## Lays shapes.plateaus on the map, and lists each region near its cells and
## the cells beside them. A cell is on its region's edge if a land cell beside
## it is not in the region (depth 1), else inside (depth 2: the edge band is two
## cells deep); a sea's cells beside it leave it inside, so where a region meets
## the sea it has no edge band and stands whole to the water, where it ends in a
## cliff (WorldTerrain._cliff_line). A corner with every cell round it in the region
## or a sea is as deep as the shallowest of the region's, any other (on the
## outline) is 0 deep. At every corner a region's cells touch, S_PLATEAU_TOP is
## its top; S_PLATEAU is smoothstep(0, 1, depth over PLATEAU_EDGE_CELLS); and the
## base is lerped toward the top by it, but for a corner on the water's edge,
## which stays at sea level: the cliff's foot. `canon` and `full` are by k the k
## standing for a corner's copies and how many cells meet there. Regions share
## no corner (_take), so a corner has one owner.
func _lay_plateaus(canon: PackedInt32Array, full: PackedByteArray) -> void:
	if shapes.plateaus.is_empty():
		return
	var up := PlanMap.SIDE
	var cells := CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS
	# By cell, the region it is in plus one (0 for none).
	var region := PackedInt32Array()
	region.resize(cells)
	region.fill(0)
	for r in shapes.plateaus.size():
		for c: int in shapes.plateaus[r].cells:
			region[c] = r + 1
	# By cell, 1 for a sea's.
	var wet := PackedByteArray()
	wet.resize(cells)
	wet.fill(0)
	for sea: Dictionary in shapes.seas:
		for c: int in sea.cells:
			wet[c] = 1
	# By cell, the last region listed near it.
	var listed := PackedInt32Array()
	listed.resize(cells)
	listed.fill(-1)
	# By canon k: the shallowest cell there, how many cells meet, and whose.
	var shallow := PackedByteArray()
	shallow.resize(canon.size())
	shallow.fill(255)
	var meet := PackedByteArray()
	meet.resize(canon.size())
	meet.fill(0)
	var owner := PackedInt32Array()
	owner.resize(canon.size())
	owner.fill(0)
	# By canon k: how many sea cells meet there.
	var sea_meet := PackedByteArray()
	sea_meet.resize(canon.size())
	sea_meet.fill(0)
	for sea: Dictionary in shapes.seas:
		for c: int in sea.cells:
			_touch(c, sea_meet, canon, 1)
	var touched := PackedInt32Array()
	var near := PackedInt32Array()
	near.resize(4)
	for r in shapes.plateaus.size():
		var shape := PlanShapes.PLATEAU * PlanShapes.SHAPES + r
		for c: int in shapes.plateaus[r].cells:
			_cell_neighbours(c, near)
			var depth := 2
			for e in 4:
				var o := near[e]
				if region[o] != r + 1 and wet[o] == 0:
					depth = 1
				if listed[o] != r:
					listed[o] = r
					shapes.add_near(o, shape)
			if listed[c] != r:
				listed[c] = r
				shapes.add_near(c, shape)
			var k := _first_corner(c)
			for e in 4:
				var at := canon[k + (e & 1) + (e >> 1) * up]
				if meet[at] == 0:
					touched.append(at)
				shallow[at] = mini(shallow[at], depth)
				meet[at] += 1
				owner[at] = r + 1
	for k in touched:
		var face := k / (up * up)
		var i := k % up
		var j := (k / up) % up
		var top: float = shapes.plateaus[owner[k] - 1].top
		var w := 0.0
		if meet[k] + sea_meet[k] == full[k]:
			w = smoothstep(0.0, 1.0, float(shallow[k]) / PLATEAU_EDGE_CELLS)
		map.set_corner(S_PLATEAU_TOP, face, i, j, top)
		map.set_corner(S_PLATEAU, face, i, j, w)
		if w > 0.0 and sea_meet[k] == 0:
			map.set_corner(S_BASE, face, i, j, lerpf(map.corner(S_BASE, face, i, j), top, w))

## Draws the dials' canyons into shapes.canyons (§5.4 step 6), then their
## branches (those that keep every rule, or else the nearest miss of any:
## CANYON_BRANCHES), and lists each near every cell its walls can reach
## (_list_canyon). On a world with a sea, if no canyon's mouth opens on a beach
## (_on_beach), the canyon nearest such a shore is routed to it instead; if none
## can be, that is an error. Last, on a world whose design pins one, the lab's
## canyon (lab_canyon) and its site (lab_site), searched over a terrain of the
## plan as it stands, the others listed and packed (_terrain, kept for the rest
## of the build). PlanCanyons draws each.
func _canyons(recipe: WorldRecipe, dirs: PackedVector3Array) -> void:
	var lab := _lab_canyon_pin(recipe)
	if dials.canyons <= 0 and lab.is_empty():
		return
	var draw := PlanCanyons.new(self, recipe, dirs)
	for n in dials.canyons:
		var c := draw.canyon(n)
		if c.is_empty():
			push_error("WorldPlan: no head for canyon %d of %s in plateau country or on a range's flank" % [n + 1, recipe.name])
			continue
		draw.take(c)
	var mains := shapes.canyons.size()
	if sea_level > -INF and mains > 0 and not shapes.canyons.any(_on_beach):
		draw.to_beach()
		if not shapes.canyons.any(_on_beach):
			push_error("WorldPlan: no canyon of %s opens on a beach" % recipe.name)
	if mains > 0:
		var near := {}
		var near_miss := INF
		for _n in draw.rng.randi_range(CANYON_BRANCHES.x, CANYON_BRANCHES.y):
			var b := draw.branch(mains)
			if b.is_empty():
				continue
			var missed: float = b.missed
			b.erase("missed")
			if missed > 0.0:
				if missed < near_miss:
					near = b
					near_miss = missed
				continue
			draw.take(b)
		if shapes.canyons.size() == mains:
			if near.is_empty():
				push_error("WorldPlan: no branch for %s's canyons" % recipe.name)
			else:
				push_error("WorldPlan: no branch of %s's canyons falls to its parent's floor clear of its kept discs and the other canyons; kept the nearest miss" % recipe.name)
				draw.take(near)
	var seen := PackedInt32Array()
	seen.resize(CubeSphere.FACES * PlanMap.CELLS * PlanMap.CELLS)
	seen.fill(-1)
	for i in shapes.canyons.size():
		_list_canyon(i, dirs, seen)
	if lab.is_empty():
		return
	shapes.pack_near()
	_terrain = WorldTerrain.new(recipe, self)
	var c := draw.lab_canyon(lab, _terrain)
	if c.is_empty():
		gives.append("rule 3: no lab canyon with a head within %.0f m of %s, hidden and walkable" % [lab.within, lab.place])
		return
	lab_site = c.site
	c.erase("site")
	draw.take(c)
	lab_canyon = shapes.canyons.size() - 1
	_list_canyon(lab_canyon, dirs, seen)

## True if canyon `c` meets the sea on open ground: no range's flank and no
## plateau over the last BEACH_WIDTH of its path.
func _on_beach(c: Dictionary) -> bool:
	if c.mouth != &"beach":
		return false
	var path: PackedVector3Array = c.path
	var back := 0.0
	for i in range(path.size() - 1, -1, -1):
		if map.at(S_MOUNTAIN, path[i]) > 0.0 or map.at(S_PLATEAU, path[i]) > 0.0:
			return false
		if i > 0:
			back += path[i].angle_to(path[i - 1]) * shapes.radius_m
			if back > BEACH_WIDTH:
				return true
	return true

## Lists canyon `i` near every cell its walls can reach, with the segments of
## its path from the first to the last that can be nearest a point of the cell:
## every segment within the canyon's widest reach and the cell's own (its middle
## to its farthest corner) of the cell's middle. The path is looked through in
## runs of LIST_RUN segments, each skipped whole where it lies too far, so every
## segment that may count is found even where the path winds back on itself.
## The cells are found by a front from those the path crosses, through the cells
## listed and a ring of cells past them. `seen` is by cell the last canyon to
## reach it.
func _list_canyon(i: int, dirs: PackedVector3Array, seen: PackedInt32Array) -> void:
	var c: Dictionary = shapes.canyons[i]
	var path: PackedVector3Array = c.path
	var half: PackedFloat32Array = c.half_floor
	var rim: PackedFloat32Array = c.rim
	var widest := 0.0
	for k in path.size():
		widest = maxf(widest, half[k] + rim[k] * CANYON_WALL_RUN)
	widest /= shapes.radius_m
	var segments := path.size() - 1
	# Each run's middle, and the radians within which its points lie of it.
	var runs := ceili(float(segments) / LIST_RUN)
	var middles := PackedVector3Array()
	middles.resize(runs)
	var spans := PackedFloat32Array()
	spans.resize(runs)
	for r in runs:
		var last := mini((r + 1) * LIST_RUN, segments)
		var m := Vector3.ZERO
		for k in range(r * LIST_RUN, last + 1):
			m += path[k]
		m = m.normalized()
		var span := 0.0
		for k in range(r * LIST_RUN, last + 1):
			span = maxf(span, m.angle_to(path[k]))
		middles[r] = m
		spans[r] = span
	var shape := PlanShapes.CANYON * PlanShapes.SHAPES + i
	var up := PlanMap.SIDE
	# The front, and by each cell whether the cell it was reached from was
	# listed (1) or not (0).
	var todo := PackedInt32Array()
	var after := PackedByteArray()
	for d in path:
		var cell := map.cell_number(d)
		if seen[cell] != i:
			seen[cell] = i
			todo.append(cell)
			after.append(1)
	var near := PackedInt32Array()
	near.resize(4)
	var at := 0
	while at < todo.size():
		var cell := todo[at]
		var from_listed := after[at] == 1
		at += 1
		var mid := _centres[cell]
		var k := _first_corner(cell)
		var bound := widest + 1.01 * maxf(maxf(mid.angle_to(dirs[k]), mid.angle_to(dirs[k + 1])),
			maxf(mid.angle_to(dirs[k + up]), mid.angle_to(dirs[k + up + 1])))
		var first := segments
		var last := -1
		for r in runs:
			if mid.dot(middles[r]) < cos(minf(spans[r] + bound, PI)):
				continue
			for s in range(r * LIST_RUN, mini((r + 1) * LIST_RUN, segments)):
				if _segment_angle(path, s, mid) <= bound:
					first = mini(first, s)
					last = maxi(last, s)
		var listed := last >= 0
		if listed:
			shapes.add_near(cell, shape, first, last)
		elif not from_listed:
			continue
		_cell_neighbours(cell, near)
		for o in near:
			if seen[o] != i:
				seen[o] = i
				todo.append(o)
				after.append(1 if listed else 0)

## `field` averaged over cell `c`'s four corners: what it is at the cell's
## middle, read bilinearly.
func _cell_mean(field: int, c: int) -> float:
	var k := _first_corner(c)
	var up := PlanMap.SIDE
	return 0.25 * (_corner_at(field, k) + _corner_at(field, k + 1) + _corner_at(field, k + up) + _corner_at(field, k + up + 1))

## Radians from `d` to the nearest point of segment `s` of `spine` (from point
## s to point s + 1): to the nearest point of its chord, seen from the centre.
static func _segment_angle(spine: PackedVector3Array, s: int, d: Vector3) -> float:
	var a := spine[s]
	var ab := spine[s + 1] - a
	return d.angle_to(a + ab * clampf((d - a).dot(ab) / ab.length_squared(), 0.0, 1.0))

## Radians from `d` to the nearest point of `spine`.
static func _spine_angle(spine: PackedVector3Array, d: Vector3) -> float:
	var near := INF
	for s in spine.size() - 1:
		near = minf(near, _segment_angle(spine, s, d))
	return near

## Metres along `spine`, end to end, on a world of `radius`.
static func _spine_length(spine: PackedVector3Array, radius: float) -> float:
	return (spine.size() - 1) * spine[0].angle_to(spine[1]) * radius

## `field` at corner k.
func _corner_at(field: int, k: int) -> float:
	var up := PlanMap.SIDE
	return map.corner(field, k / (up * up), k % up, (k / up) % up)

## The four cells that share an edge with cell `c`, into `out`: across its +u,
## -u, +v and -v edges, in that order, as PlanMap.neighbours gives them.
func _cell_neighbours(c: int, out: PackedInt32Array) -> void:
	var n := PlanMap.CELLS
	var i := c % n
	var j := (c / n) % n
	if i > 0 and j > 0 and i < n - 1 and j < n - 1:
		out[0] = c + 1
		out[1] = c - 1
		out[2] = c + n
		out[3] = c - n
		return
	var near := map.neighbours(PlanShapes.cell_key(c))
	for e in 4:
		out[e] = PlanShapes.cell_index(near[e])

## True if no point of the cell centred on `mid` lies within a kept disc's
## radius and blend. Every point of a cell is within one cell edge of its
## centre (0.77 of one, at most). The edge here, and wherever a cell is tested
## against a kept disc (_plateaus, PlanBounds), is meant in cells: a cell's reach.
static func _clear_of_keeps(recipe: WorldRecipe, mid: Vector3) -> bool:
	var reach := CubeSphere.edge_m(recipe.radius_m, PlanMap.PLAN_DEPTH)
	for keep: Dictionary in recipe.keeps:
		if mid.angle_to(keep.dir) * recipe.radius_m - reach < keep.radius + keep.blend:
			return false
	return true

## By k, the k standing for a corner and all its copies: the first of them, by
## `copies` (PlanMap.corner_copies), of `count` corners.
static func _canon(copies: Dictionary, count: int) -> PackedInt32Array:
	var canon := PackedInt32Array(range(count))
	for k: int in copies:
		var group: PackedInt32Array = copies[k]
		canon[k] = group[0]
	return canon

## The k of cell `c`'s first corner, (i, j); the others are k + 1, k + SIDE and
## k + SIDE + 1.
static func _first_corner(c: int) -> int:
	var n := PlanMap.CELLS
	return ((c / (n * n)) * PlanMap.SIDE + (c / n) % n) * PlanMap.SIDE + c % n

## The direction of cell `c`'s middle: its corners', averaged.
static func _cell_centre(c: int, dirs: PackedVector3Array) -> Vector3:
	var k := _first_corner(c)
	return (dirs[k] + dirs[k + 1] + dirs[k + PlanMap.SIDE] + dirs[k + PlanMap.SIDE + 1]).normalized()

## Cell `c`'s share of the unit sphere, as the flat quad of its corners.
static func _cell_area(c: int, dirs: PackedVector3Array) -> float:
	var k := _first_corner(c)
	var up := PlanMap.SIDE
	return 0.5 * (dirs[k + up + 1] - dirs[k]).cross(dirs[k + up] - dirs[k + 1]).length()

## The direction `angle` radians from `from`, on the bearing `bearing`.
static func _toward(from: Vector3, angle: float, bearing: float) -> Vector3:
	return (from * cos(angle) + _tangent(from, bearing) * sin(angle)).normalized()

## The unit tangent at `at` on the bearing `bearing`.
static func _tangent(at: Vector3, bearing: float) -> Vector3:
	var east := at.cross(Vector3.UP)
	if east.length_squared() < 1e-6:
		east = at.cross(Vector3.RIGHT)
	east = east.normalized()
	var north := at.cross(east)
	return east * cos(bearing) + north * sin(bearing)

## `v`, a tangent at `at`, turned `angle` radians about it.
static func _rotated(v: Vector3, at: Vector3, angle: float) -> Vector3:
	return v * cos(angle) + at.cross(v) * sin(angle)

## A direction drawn evenly over the sphere.
static func _anywhere(rng: RandomNumberGenerator) -> Vector3:
	var z := rng.randf_range(-1.0, 1.0)
	var a := rng.randf() * TAU
	var r := sqrt(1.0 - z * z)
	return Vector3(r * cos(a), r * sin(a), z)

## A smooth noise for `concern`, its features about `wave` metres across on
## this world, read at unit directions.
static func _noise(recipe: WorldRecipe, concern: StringName, wave: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = WorldSeed.noise_seed(WorldSeed.sub(recipe.seed, concern))
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = recipe.radius_m / wave
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n
