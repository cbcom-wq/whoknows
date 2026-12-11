class_name WorldTerrain
extends RefCounted

## The ground of one world (docs/superpowers/specs/2026-09-30-world-scale-design.md
## §4): how high it is, what colour it is, and how far above it a point is.
## Pure and deterministic: the same on every machine. Everything that needs
## the ground asks this -- the far mesh, the surface's chunks, collision, the
## analytic floor and the speed limit -- never each other.
##
## Not thread-safe (FastNoiseLite is not): each thread makes its own from the
## same recipe, and they all agree.
##
## A height is metres above radius_m, within half the relief either way: a
## continent layer the size of the world under the archetype's own hills,
## and for a cratered world the same craters its far pattern paints. The
## colours are that pattern -- patches, bands, plateaus, craters (style guide
## §3.5) -- with steep ground bare rock, in shade patches a few triangles
## across (PATCH_QUADS) at every detail. A desert (DUNES) is its own shape
## and colours on the same continent layer: dunes, mesas and towers (the
## desert world spec §7.2), and the wind that laid them (wind_at). A planned
## desert draws its plan's land instead (`plan`; the wadis land spec §5, §6):
## the plan's base, each kind of land's own detail close up on it, and its
## canyons cut into that; and that old ground only within its kept discs, to
## the bit: where a design changed the radius, the ground of the world as the
## seed rolled its size, the same metres east and north of the disc's place
## (ground_dir; the smaller WADIS spec §5, §9). A snow world (SNOW, the snow moon
## spec §7.1) is its own shape too: broad winding ranges over rolling valley
## floors at the radius, frozen streams strung with lakes, lakes of their own and
## two lone volcanoes (lakes(), volcanoes(), water_level).

## Continents: this many across the unit sphere.
const CONTINENT_SCALE := 1.4
## The archetype's hills: the biggest this many metres across, and octaves
## down to the smallest.
const HILL_WAVE := 4000.0
const HILL_OCTAVES := 7
## How the relief is shared between continents and hills.
const CONTINENT_SHARE := 0.45
const HILL_SHARE := 0.55
## Mesa terraces: how many, and the flat share of each.
const TERRACES := 4
const TERRACE_FLAT := 0.8
## A cratered world's hills are this much gentler.
const CRATERED_HILLS := 0.4
## A crater's bowl and rim, as shares of the relief's half.
const CRATER_DEPTH := 0.8
const CRATER_RIM := 0.25
## Of a crater's width, the dark floor; the rest is its light rim.
const CRATER_FLOOR := 0.78
## Craters: how many, and how wide, in radians round the sphere.
const CRATERS := Vector2i(5, 9)
const CRATER_SIZE := Vector2(0.12, 0.35)
## Ridged bands of colour: how many round the sphere.
const BANDS := 9.0
## How finely the colour pattern varies over the unit sphere.
const PATTERN_SCALE := 1.6
## Steeper than this, the ground is bare rock.
const ROCK_SLOPE := deg_to_rad(35.0)
## A shade patch is this many triangles across (about six), so shades come in
## broad patches at every detail, never triangle by triangle.
const PATCH_QUADS := 6.0

# A desert (DUNES; the desert world spec §7.2): long asymmetric dunes on the
# continent layer, running across one wind axis and turning across the world;
# flat mesas where the continent layer is high; rock towers just below them.

## Dunes: crests this far apart, this high at most, the lee taking this share
## of each wave (about 20° at full height; the windward side about 5°).
## Retuned at Checkpoint A (2026-11-07): 18 m over 320 m barely read in flat
## light.
const DUNE_WAVE := 600.0
const DUNE_HEIGHT := 40.0
const DUNE_LEE := 0.18
## The trough is rounded over this share of a wave either side, and the crest
## over DUNE_CREST_EASE (about 7 m either side): a crisp ridge, never a knife
## edge.
const DUNE_EASE := 0.04
const DUNE_CREST_EASE := 0.012
## Along its crest a dune's height swells from this share to full and back,
## by a noise this many metres across (at Checkpoint A from 0.35: on foot the
## low dunes, 6 m, did not read as dunes).
const DUNE_LOW := 0.5
const DUNE_SWELL := 6000.0
## The ridges are level lines of d . wind_axis, shifted by up to this many
## waves by a noise this many metres across, so they turn across the world
## (600 m: the turn Task 2's 1.5 waves of 320 m gave, a little more).
const DUNE_WARP := 1.0
const DUNE_TURN := 5000.0
## Past this |d . wind_axis|, toward the axis's poles where the ridges would
## close into rings, the dunes fade into a flat sand sheet, gone halfway to
## the pole.
const DUNE_POLE := 0.9
## A dune's lee face, from its crest down to the next trough, is dust where
## the dune stands at least this share of its height (before its swell): so
## the colour changes along the ridge and the foot of the slip face, where the
## ground folds, never across a slope. The sand sheets are ground_low.
const DUST_STAND := 0.5
## A desert's shade patches are this many times broader than PATCH_QUADS: on
## smooth sand, narrower ones broke the ground into blotches.
const DESERT_PATCH := 2.0
## Under the dunes and mesas the continent layer stands at this share of its
## height, so the dunes lie on a nearly level floor (a fraction of a degree)
## and are not lost on its slopes.
const DUNE_FLOOR := 0.25
## Mesas rise where the continent layer (continent_at: a share of half the
## relief) is above MESA_FROM; the dunes fade out over MESA_EDGE below it. A
## desert's layer carries MESA_HILLS of the hills, so the mesa line wanders
## and breaks up rather than following a contour.
const MESA_FROM := 0.10
const MESA_EDGE := 0.05
const MESA_HILLS := 0.02
## One terrace per MESA_STEP of the layer, each MESA_RISE of half the relief
## above the last: its riser takes the first 1 - MESA_FLAT of it, the rest is
## flat.
const MESA_STEP := 0.02
const MESA_RISE := 0.15
const MESA_FLAT := 0.98
## Towers stand in the band TOWER_BAND below the mesa line: cells TOWER_WAVE
## metres apart, one in TOWER_SHARE standing, its flat top TOWER_RADIUS in
## radius and its flank spreading to TOWER_FOOT times that. Each rises to the
## first terrace, shorter toward the band's floor. Retuned at Checkpoint A: a
## fifth as many as Task 2's (0.3 of 140 m cells), broad flat-topped buttes
## with near-sheer walls, whose tops (60-164 m across) stay a few quads across
## at 1-2 km, not a rash of cones.
const TOWER_BAND := 0.06
const TOWER_WAVE := 440.0
const TOWER_RADIUS := Vector2(30.0, 82.0)
const TOWER_SHARE := 0.6
const TOWER_FOOT := 1.12
## How far a tower's centre strays from its cell's, as FastNoiseLite's
## cellular jitter: at 0.6 two centres are at least 0.48 of a cell apart, over
## twice the widest flank, so no tower's flank meets another cell's; and every
## point of a tower lies inside its own cell: its centre within 0.262 of its
## cell's, its flank within TOWER_RADIUS.y * TOWER_FOOT = 92 m of that, under
## 0.221 of any cell of 418 m or more (every world over 6 km), 0.483 < 0.5 in
## all.
const TOWER_JITTER := 0.6
## Each cube face's tower cells start this many cells from the last face's,
## more than a face is across, so the faces never share a cell.
const TOWER_FACE_CELLS := 1000.0
## A dune's crest, and its windward and lee slopes, per unit of wave.
const _CREST := 1.0 - DUNE_LEE
const _UP := 1.0 / _CREST
const _DOWN := -1.0 / DUNE_LEE

# Snow (SNOW; the snow moon spec §7.1, revised at Checkpoint B): the alpine
# concept's ground (docs/concepts/kindl-ranges): broad ranges winding round the
# moon along a noise's zero lines, rolling valley floors between them, frozen
# streams on the valley floors strung with lakes, lakes of their own and two lone
# volcanoes, picked by seed. Its heights run up from the valley floors at about
# the radius to its relief (the design's `relief`), not half of it either way.
# Every value a starting one, from the concept, its widths there in noise units
# here in metres; every noise on a sub-seed of its own, so no other world's
# ground changes.

## The ranges' mask (range_at): 1 - smoothstep(0, SNOW_RANGE_WIDTH, |n|) of an
## fBm noise SNOW_RANGE_WAVE metres across, its domain warped SNOW_RANGE_WARP
## metres by a noise SNOW_RANGE_WARP_WAVE across: so ranges follow the noise's
## zero lines round the moon and the valley floors (mask 0) fill the rest.
const SNOW_RANGE_WAVE := 5600.0
const SNOW_RANGE_OCTAVES := 2
const SNOW_RANGE_WIDTH := 0.46
const SNOW_RANGE_WARP := 600.0
const SNOW_RANGE_WARP_WAVE := 3000.0
## A range's height: the relief times vary times the mask to SNOW_RISE times
## (0.5 + 0.5 ridge^2), with ridge 1 - |n| of an fBm noise SNOW_PEAK_WAVE
## metres across (peaks and saddles along a chain, cirques between) and vary
## SNOW_VARY.x + SNOW_VARY.y n of a noise SNOW_VARY_WAVE across, at most 1: about
## 0.62 to 1.0 (this noise's tenth to ninetieth percentile is -0.39 to 0.39; the
## concept's 0.62 + 0.38 n held its peaks under 450 m here).
const SNOW_RISE := 1.3
const SNOW_PEAK_WAVE := 950.0
const SNOW_PEAK_OCTAVES := 4
const SNOW_VARY := Vector2(0.81, 0.38)
const SNOW_VARY_WAVE := 2200.0
## The ridge noise's median rise per metre along the ground (measured over
## 20,000 points on Kindl): on a coarse chunk its crease at 0 is its mean over the quad,
## |n| eased over the n a quad spans at that rise.
const SNOW_PEAK_GRADIENT := 0.00188
## Rolling valley floors: hills SNOW_HILL metres either way in swells
## SNOW_HILL_WAVE across, fading up the ranges (times 1 - the mask), and
## hummocks SNOW_HUMMOCK either way SNOW_HUMMOCK_WAVE across everywhere; both
## flattened on a stream's flood plain.
const SNOW_HILL := 14.0
const SNOW_HILL_WAVE := 520.0
const SNOW_HILL_OCTAVES := 3
const SNOW_HUMMOCK := 3.0
const SNOW_HUMMOCK_WAVE := 160.0
const SNOW_HUMMOCK_OCTAVES := 2
## Drifts on the low ground: soft rounded swells SNOW_DRIFT_WAVE metres apart,
## up to SNOW_DRIFT_HEIGHT high, laid across the dunes' wind (_phase), never a
## crest; fading up the ranges and on the flood plains.
const SNOW_DRIFT_WAVE := 60.0
const SNOW_DRIFT_HEIGHT := 9.0
## The dust of the drifts' lee faces is left out of a coarse chunk whose SNOW_BAND_QUADS quads
## are wider than a lee face (BAND_QUADS is 2): bands two or three quads wide drew as ragged
## fans of stripes on lit slopes at the coarse chunks' detail (Task 11b).
const SNOW_BAND_QUADS := 6.0
## Streams: the zero line of an fBm noise SNOW_STREAM_WAVE metres across, its
## domain warped SNOW_STREAM_WARP metres by a noise SNOW_STREAM_WARP_WAVE across
## so they meander. Only on the valley floors (fading out as the mask rises over
## SNOW_STREAM_VALLEY) and where a gate noise SNOW_GATE_WAVE across rises over
## SNOW_GATE, so some valleys have one and some do not; a stream runs where both
## leave more than SNOW_STREAM_ON of it.
const SNOW_STREAM_WAVE := 4200.0
const SNOW_STREAM_OCTAVES := 3
const SNOW_STREAM_WARP := 320.0
const SNOW_STREAM_WARP_WAVE := 1100.0
const SNOW_STREAM_VALLEY := Vector2(0.03, 0.2)
const SNOW_GATE_WAVE := 3500.0
const SNOW_GATE := Vector2(-0.3, -0.08)
const SNOW_STREAM_ON := Vector2(0.25, 0.8)
## A stream's channel: flat ice SNOW_STREAM_HALF metres either side of its line,
## its banks easing up over SNOW_STREAM_BANK, at SNOW_WATER under the valley
## floors' datum (the radius). Where a lake noise SNOW_STRING_WAVE across rises
## over SNOW_STRING, it widens into a lake strung on it, up to SNOW_STRING_HALF
## either side with banks SNOW_STRING_BANK. The ice is drawn only where its half
## width is over SNOW_ICE_LEAST (a stream's fading ends carve but are not ice).
## SNOW_STRING is lower than the concept's 0.32 to 0.7: this noise spreads less,
## and the owner asked for more lakes (0.8% of Kindl ice, the concept's 1.2%).
const SNOW_STREAM_HALF := 7.0
const SNOW_STREAM_BANK := 25.0
const SNOW_WATER := -3.0
const SNOW_STRING_WAVE := 1400.0
const SNOW_STRING := Vector2(0.2, 0.5)
const SNOW_STRING_HALF := 175.0
const SNOW_STRING_BANK := 80.0
const SNOW_ICE_LEAST := 3.0
## The rolling floor flattens into a flood plain toward a stream: whole from
## SNOW_PLAIN metres off its line, flat inside a quarter of that.
const SNOW_PLAIN := 250.0
## The stream noise's rise per metre along the ground, measured over 20,000
## points: its median (the flood plain's metres, from the noise alone), and
## a quarter past the steepest seen, 0.00278 (SNOW_STREAM_STEEPEST), so a point whose noise
## is further from 0 than a channel's reach at that rise is off it without the
## two more samples a true distance (the noise over its rise) takes.
const SNOW_STREAM_GRADIENT := 0.000423
const SNOW_STREAM_STEEPEST := 0.0035
## The true distance's two samples, this many metres off along the ground.
const SNOW_STREAM_STEP := 2.0
## On a coarse chunk (quad_m q) a stream's carve is its mean over the quad and
## its ice and a lake's widen by SNOW_ICE_WIDEN q either side, so a stream reads
## as an unbroken line from 2 km up and from orbit.
const SNOW_ICE_WIDEN := 0.5
## Lakes of their own: SNOW_LAKES picked by seed where the mask is at most
## SNOW_LAKE_VALLEY, SNOW_LAKE_APART metres apart and SNOW_LAKE_CLEAR off every
## volcano's foot, SNOW_LAKE_RADIUS metres in radius; each flat at its own level,
## SNOW_LAKE_BELOW under the lowest of SNOW_LAKE_RIM points round its rim, its
## shore eased over SNOW_LAKE_SHORE. None whose rim reaches the mask's
## SNOW_STREAM_VALLEY.y, so ice lies only on the valley floors, nor whose shore
## reaches SNOW_LAKE_GUARD: where the mask is over that no lake is near, and the
## heights and grounds there never look for one (a third of their cost).
const SNOW_LAKES := 14
const SNOW_LAKE_VALLEY := 0.03
const SNOW_LAKE_APART := 1500.0
const SNOW_LAKE_CLEAR := 500.0
const SNOW_LAKE_RADIUS := Vector2(70.0, 200.0)
const SNOW_LAKE_BELOW := 1.5
const SNOW_LAKE_RIM := 24
const SNOW_LAKE_SHORE := 110.0
const SNOW_LAKE_GUARD := 0.3
## Two lone volcanoes, picked by seed where the mask is at most
## SNOW_VOLCANO_VALLEY, SNOW_VOLCANO_APART metres apart: cones SNOW_VOLCANO_HEIGHT
## high and SNOW_VOLCANO_RADIUS in radius, profile (1 - u)^SNOW_VOLCANO_POWER,
## gullied SNOW_GULLIES deep by the ridge noise, each with a crater
## SNOW_CRATER in radius and SNOW_CRATER_DEPTH deep. A stream fades out over
## SNOW_VOLCANO_DRY past a cone's foot, so none runs on one.
const SNOW_VOLCANOES := 2
const SNOW_VOLCANO_VALLEY := 0.05
const SNOW_VOLCANO_APART := 9000.0
const SNOW_VOLCANO_HEIGHT := 640.0
const SNOW_VOLCANO_RADIUS := 1500.0
const SNOW_VOLCANO_POWER := 1.15
const SNOW_GULLIES := 0.08
const SNOW_CRATER := 95.0
const SNOW_CRATER_DEPTH := 95.0
const SNOW_VOLCANO_DRY := 300.0
## On snow only ground steeper than this is rock (35 degrees turned the
## concepts' mountains brown, 50 still did in the game at Checkpoint B).
const SNOW_ROCK_SLOPE := deg_to_rad(60.0)
## Snow is wind-packed (ground_high) where a range stands over SNOW_PACKED
## metres; on a volcano, over SNOW_CONE_PACKED on ground under
## SNOW_CONE_PACKED_SLOPE. A cone's other ground is basalt over SNOW_BASALT_SLOPE,
## so the cones stand dark; its gentlest foot is snow.
const SNOW_PACKED := 330.0
const SNOW_CONE_PACKED := 470.0
const SNOW_CONE_PACKED_SLOPE := deg_to_rad(38.0)
const SNOW_BASALT_SLOPE := deg_to_rad(12.0)
## Boulders gather (in_talus) at the ranges' feet: where the mask is SNOW_TALUS.x
## to SNOW_TALUS.y, on ground under GroundCover.BOULDER_SLOPE.
const SNOW_TALUS := Vector2(0.05, 0.3)
## Forests (in_forest; the snow moon spec §7.3, revised at Checkpoint B): an fBm
## noise of their own (sub-seed &"forest"), FOREST_WAVE metres across, over
## FOREST_FROM on the valley floors, falling to FOREST_ON_SLOPES as the ranges'
## mask rises over FOREST_RISE, so more forest stands on the ranges' lower
## slopes than on the floors (about a third of the gentle low ground in all);
## on ground under FOREST_SLOPE, under the treeline: TREELINE metres over the
## radius (the valley floors' datum) times FOREST_RAG.x + FOREST_RAG.y times a
## hash of the metre it stands on, so it thins out raggedly. None on rock, ice,
## a volcano's cone, a stream's banks, a lake's shore or a stamp's flat.
## Godot's fBm spreads less than the concept's: FOREST_FROM and
## FOREST_ON_SLOPES sit where they leave the concept's shares (Task 13).
const FOREST_WAVE := 330.0
const FOREST_OCTAVES := 3
const FOREST_FROM := 0.2
const FOREST_ON_SLOPES := 0.02
const FOREST_RISE := Vector2(0.02, 0.25)
const FOREST_SLOPE := deg_to_rad(35.0)
const TREELINE := 350.0
const FOREST_RAG := Vector2(0.85, 0.3)
## The ground itself takes the `forest` colour (ground_at) on chunks whose quads
## are at least this many metres: past where single trees are drawn
## (CoverField.FAR_FIR_REACH). On Kindl (7 km) depth 4's quads are 42.9 m, drawn
## from about 1 km off (WorldSurface.SPLIT), under the far firs before they
## fade; depth 5's, 21.5 m, are not.
const FOREST_GROUND_QUAD := 40.0
## Seen from afar (_forest_afar, forest_share) the forests gather in dark bands
## on the ranges' lower slopes, as conifers stand below the snow in the Alps
## (Task 15d, the owner on 2026-12-06): over quads FOREST_AFAR_QUAD.x to .y
## metres across, so on Kindl in one switch about 2 km out: depth 4, 43 m, not
## at all (the ground is the firs' own forest where they hand over), depth 3,
## 86 m, and coarser wholly (a half-mix at depth 3 drew a third look, fix
## round 1).
## From afar the forest's noise is read FOREST_AFAR_WAVE metres across, coarser
## than the quads, so it never specks, and a forest stands where it rises over
## a threshold that follows the land (_forest_far): FOREST_OPEN on open ground,
## falling to FOREST_BAND as the band rises, the band being the ranges' mask
## over FOREST_BAND_FOOT (a little above the valley floors) times what is left
## under FOREST_BAND_TOP times TREELINE (thinning toward the treeline). Its share
## ramps over FOREST_EDGE of the noise, so a far chunk blends it per vertex
## into a soft, ragged edge, and is gone over FOREST_TREELINE_FADE times
## TREELINE to TREELINE. Tuned to Kindl's ground (forest_share's test): about 80%
## forest 50-100 m up the ranges, half at 200-250 m, a tenth on the valley
## floors, none over the treeline, a third of the moon.
const FOREST_AFAR_WAVE := 1400.0
const FOREST_AFAR_QUAD := Vector2(45.0, 85.0)
const FOREST_OPEN := 0.3
const FOREST_BAND := -0.4
const FOREST_BAND_FOOT := Vector2(0.03, 0.15)
const FOREST_BAND_TOP := Vector2(0.55, 0.85)
const FOREST_EDGE := 0.2
const FOREST_TREELINE_FADE := 0.85

# A planned desert's ground close up (the wadis land spec §6): each kind of
# land's own detail on the plan's base (WorldPlan.S_BASE), never more than that
# land's WorldPlan.DETAIL_REACH over or under it, so the plan's bounds and its
# canyons' rims hold it. Flat colour throughout, steep ground rock.

## Plains: a gentle roll PLAINS_ROLL metres either way, in swells about
## PLAINS_ROLL_WAVE metres across. It fades out over a dune sea's edge
## (WorldPlan.DUNES_EDGE), down a beach to the water and up onto a range's or a
## plateau's land.
const PLAINS_ROLL := 4.0
const PLAINS_ROLL_WAVE := 900.0
## Mountains: sharp ridged peaks along a range's spine, from a ridged noise of
## the terrain's own (MOUNTAIN_OCTAVES, the biggest MOUNTAIN_WAVE metres
## across), cubed so its ridges stand narrow and steep over wide valleys and
## their faces turn rock (ROCK_SLOPE): a third or more of the ground within a
## third of a range's half-width of its spine. A gentler noise, a wider wave or
## shorter peaks leave most faces under ROCK_SLOPE, all one colour. The peaks
## stand up to MOUNTAIN_ROUGH of the spine's height there and never more than
## MOUNTAIN_ROUGH_MOST metres (within DETAIL_REACH), whole from MOUNTAIN_FULL of
## the mountains' weight in to the spine and falling to none at their edge
## (WorldPlan.MOUNTAINS_FROM). SPINE_SHARE of it is a crest on the spine itself,
## gone SPINE_CREST metres either side, so the spine is a knife ridge standing
## clear of its flanks. All of it fades over the last MOUNTAIN_SHORE metres to
## the water, where a range ends in a cliff (CLIFF_IN).
const MOUNTAIN_ROUGH := 0.25
const MOUNTAIN_ROUGH_MOST := 440.0
const MOUNTAIN_FULL := 0.75
const MOUNTAIN_WAVE := 700.0
const MOUNTAIN_OCTAVES := 4
const SPINE_SHARE := 0.4
const SPINE_CREST := 400.0
const MOUNTAIN_SHORE := 200.0
## A range's foot, its flanks under the mountains' edge: boulders gather
## (in_talus) where S_MOUNTAIN is MOUNTAIN_TALUS.x to MOUNTAIN_TALUS.y; and
## alluvial fans spread there, the peaks' ridges running on as low spurs at most
## FAN_RISE metres tall, rising over the flanks' first FAN.x of weight and gone
## between FAN.y and the mountains' edge.
const MOUNTAIN_TALUS := Vector2(0.25, 0.5)
const FAN_RISE := 7.0
const FAN := Vector2(0.2, 0.3)
## Foothills (smaller WADIS spec §6): a band of low hills about FOOTHILL_BAND
## metres wide (x at the least, y at the most) outside a mountain group's outer
## flanks, from a flank's foot, standing up to FOOTHILL_MOST of the nearest
## spine's height and easing into the open ground; none on a flank that faces a
## neighbour across a valley. The plan holds how tall they may stand
## (WorldPlan.S_FOOTHILL); here they are hills under that: that height times
## 0.5 and FOOTHILL_SWING of an fBm noise FOOTHILL_WAVE metres across (held to
## 0 to 1), faded out by a beach, a plateau's edge and the mountains' edge
## (from FOOTHILL_FADE of a range's weight to MOUNTAINS_FROM).
const FOOTHILL_BAND := Vector2(1000.0, 3000.0)
const FOOTHILL_MOST := 0.15
const FOOTHILL_WAVE := 2000.0
const FOOTHILL_OCTAVES := 3
const FOOTHILL_SWING := 0.8
const FOOTHILL_FADE := 0.4
## Plateau country: the inner half of a region's edge band (S_PLATEAU from
## WorldPlan.PLATEAU_FROM to 1) climbs to the region's own top (S_PLATEAU_TOP) in
## TERRACES flat terraces, each rising first in a near-sheer rock riser over
## 1 - MESA_FLAT of it, as today's mesas do; the outer half is the talus at their
## foot. The terraces' lines are pushed inward by up to TERRACE_WANDER of the
## climb (most at its foot, none at the top) by a noise TERRACE_WANDER_WAVE
## metres across, so they follow no cell's edge. Today's towers (_tower_stand)
## stand over the outer half and the foot's level in front of the first riser,
## each rising to the first terrace's height and merging into it, shorter over
## the outer half's first TOWER_EASE of S_PLATEAU (from the region's outline).
const TERRACE_WANDER := 0.3
const TERRACE_WANDER_WAVE := 1500.0
const TOWER_EASE := 0.1
## Where a range or a plateau meets the sea it ends in a cliff: the land's height
## held to the cliff line (_cliff_line), then a sheer rock face over the next
## CLIFF_RUN metres of WorldPlan.S_SHORE (a little more on the ground, where the
## shore's metres are drawn out over a coastal cell) down to a beach. The line
## wanders in and out along the coast (the wadis land spec §6, Checkpoint 1):
## CLIFF_IN metres inland of the water's edge (by S_SHORE) at a headland, out to
## CLIFF_BAY at the back of a bay, by a noise of the terrain's own (plan_bays)
## CLIFF_WAVE metres across read along the water's edge, eased from headland to
## bay as its size goes from BAY_NOISE.x to BAY_NOISE.y: a headland wherever the
## noise passes zero, every kilometre or few, and between them bays of every
## width and depth. A bay's back stays well inside a coastal cell (on WADIS, half
## across, the first corner off the water is 496 m or more inland of it; 985 m at
## 55 km): on a world whose plan's cells are small, no deeper than BAY_CELL of a
## cell's edge (bay_depth: meant in cells, for the reason below; on WADIS it is
## CLIFF_BAY at either size, its cells' 0.7 being 472 m and 938 m),
## since deeper the water's edge a point faces (_shore_point) is found through
## cells whose field rises slowly, a Newton step runs on two cells and more, and
## the line jumps about the back of the bay in slots of beach a few metres wide
## (TOMERKA-79, WorldRecipe.from_seed(71), cells of 386 m: the line moved 32.6 m
## in a metre with bays CLIFF_BAY deep, 3.0 at 0.75 of a cell, 2.4 at 0.7; and
## KASEN-88, seed 1812, 145 m, then 20.9 at 0.8, 9.0 at 0.75 and 6.9 at 0.7).
## PlanBounds holds every cell within the bay depth of the water down to sea
## level. A coast is all cliff where the land's mountains' weight (PlanMap.held:
## its cell's inland corners', held to the water) or its plateau's is CLIFF_FADE
## or more, and none where there is none. A range's base is held to the water
## the same way, since its cell's corners on the water's edge stand at sea level.
## Only looked for within CLIFF_LOOK metres of the water.
const CLIFF_IN := 40.0
const CLIFF_BAY := 400.0
const BAY_CELL := 0.7
const CLIFF_WAVE := 2500.0
const BAY_NOISE := Vector2(0.05, 0.6)
const CLIFF_RUN := 4.0
const CLIFF_FADE := 0.1
const CLIFF_LOOK := 2000.0
## The water's edge the bays' noise is read at (_shore_point) is found by the
## shore's fall over SHORE_PROBE metres either way, taken as no less than
## SHORE_FLAT's root a metre where the field lies flatter, in SHORE_STEPS Newton
## steps. One is exact where the coast runs straight. By a convex corner of the
## water's edge (a coastal cell with one corner inland, where the field is a
## product) one step slides the point along the coast half as fast as `d` goes
## inland, and a bay's side then rises faster than the shore and folds a pit
## behind the cliff top (ALLOROR-29, WorldRecipe.from_seed(139), had one behind
## a strip of top 250 m wide); three steps take it into the corner instead.
## Where the shore's fall turns at a cell's edge the point slides along the coast
## as `d` crosses it too, over about twice SHORE_PROBE. Probing one way only, or
## 50 m either way, folded a few pits or notches on ALLOROR-29 and TAROR-91 (the
## world of seed 248); 25 m either way folded none on them, WADIS or RINNU-63.
const SHORE_PROBE := 25.0
const SHORE_FLAT := 0.01
const SHORE_STEPS := 3
## Under a cliff the beach rises from sea level at the water's edge BAY_RISE
## metres over its first BAY_SHORE metres of S_SHORE (the waterline's damp band
## lies along that rise), and stands level behind it to the cliff's foot: a
## little over the sea, so the sea's water never lies flat on it. Under a metre,
## so a cliff's foot is within a metre of sea level at a headland and in a bay.
const BAY_RISE := 0.8
const BAY_SHORE := 60.0
## The sea's waterline: wet sand (damp) where the ground stands from DAMP_BAND.x
## metres under sea level to DAMP_BAND.y over it. The ground's height is only
## looked at where the base is within DAMP_LOOK metres of sea level, more than
## the detail lifts or lowers it there.
const DAMP_BAND := Vector2(2.0, 0.6)
const DAMP_LOOK := 50.0
## PlanShapes.kinds' bits for a canyon, a butte and a spur listed near a cell.
const _CANYON_NEAR := 1 << PlanShapes.CANYON
const _BUTTE_NEAR := 1 << PlanShapes.BUTTE
const _SPUR_NEAR := 1 << PlanShapes.SPUR
## Of a plateau's whole climb from its outline, how far under its top the first
## terrace stands: the edge band's inner half climbs the upper half of it, and
## the first of TERRACES terraces a TERRACES'th of that.
const _FIRST_TERRACE := 0.5 * (1.0 - 1.0 / TERRACES)

# Detail by level (the wadis land spec §8.2): a coarse chunk asks for the ground
# at the detail its quads can show (height_at's and colour_at's `quad_m`, a quad's
# edge in metres; TerrainChunkData.quad_m_of), and gets about the mean of the
# ground round each point: what is narrower than a quad or two is left out,
# never point-sampled, so nothing aliases into teeth or slats and a coarse chunk
# is near what its children draw. The finer octaves of a noise are left out
# (OCTAVE_KEEP); a sharp shape is averaged over SHAPE_QUADS quads across it, in
# closed form along the one way it changes: a dune's cross-section (_dune_mean),
# a stair -- a canyon's walls, a plateau's terraces -- by its area (_stair_mean),
# a butte's face and apron (_butte_mean), a sea cliff's face and a tower's flank
# widened to that. Colours narrower than BAND_QUADS quads go too. At quad_m 0
# every rule is today's, to the bit: what the finest chunks draw, and what
# collision, altitude and landing use. A kept disc's dunes and towers are
# averaged on a coarse chunk too; its mesas' risers (tens of metres wide) are
# not.

## A noise's octave is left out on a quad more than 1 / OCTAVE_KEEP of its unit
## across (the metres one unit of the noise's input spans; its octaves' units
## halve): past that, its mean over the quad is nearer nothing than its value at
## the quad's corner. For one OpenSimplex2S octave alone the two errors cross at
## a quad 0.8 of a unit (measured over random squares); with the finer octaves
## under it still drawn, a chunk's grid against the full detail's mean over its
## quads is no nearer until a whole unit (test_terrain_chunks). A ridged octave
## goes at 1 / RIDGED_KEEP of its unit (alone they cross at 0.45) and leaves its
## mean, RIDGED_MEAN (of 1 - 2|n|, measured over 200,000 points).
const OCTAVE_KEEP := 1.0
const RIDGED_KEEP := 2.2
const RIDGED_MEAN := 0.349
## A band of colour narrower than BAND_QUADS quads -- a dune's lee face, a
## canyon wall's risers and ledges, a terrace's riser, a sea cliff's or a
## butte's face -- is left to the ground round it on a coarse chunk (a canyon's
## walls all rock): drawn a triangle at a time it broke into sawtooth bands and
## slats (Checkpoint 1). Steep ground is still rock by its slope.
const BAND_QUADS := 2.0

## A canyon's floor is green (grass) but for this many metres at the wall's foot,
## which stay sand (ground_low) so the green reads as a ribbon (wadis land spec
## §9.1). Left out on a coarse chunk whose BAND_QUADS quads are wider than it.
const CANYON_FLOOR_SAND := 4.0

## The ground key of a canyon's green floor. Not `grass`: that is the wild oases'
## stamp ground, which keeps the desert palette's straw so the oasis's dry rim
## dies into it. The floor draws the oasis's own green (colour_at).
const CANYON_GREEN := &"canyon_green"
## A sharp shape -- a stair's riser, a sheer face, a crest -- is averaged over
## SHAPE_QUADS quads across it on a coarse chunk: the mean over the quad each
## grid point stands for, which keeps a chunk nearest the ground under it
## (test_terrain_chunks). A crease at a slant to the grid still draws as small
## teeth at that: two quads (or 1.5) would smooth them more but put a chunk's
## grid further from its quads' means than full detail's.
const SHAPE_QUADS := 1.0
## The area under a dune's cross-section (_dune) from its trough to where each
## of its pieces starts (_dune_part): the trough's parabola at 0 and at its
## start, the windward line, the crest's parabola (its own at its start), the lee
## line and the next trough; and a whole wave's.
const _TROUGH_AT_0 := (_UP - _DOWN) * DUNE_EASE * DUNE_EASE / 12.0
const _TROUGH_AT_START := _DOWN * DUNE_EASE * DUNE_EASE * 0.5
const _AREA_TO_WINDWARD := _DOWN * DUNE_EASE * DUNE_EASE * 0.5 + (_UP - _DOWN) * DUNE_EASE * DUNE_EASE * 7.0 / 12.0
const _AREA_TO_CREST := _AREA_TO_WINDWARD \
	+ _UP * ((_CREST - DUNE_CREST_EASE) * (_CREST - DUNE_CREST_EASE) - DUNE_EASE * DUNE_EASE) * 0.5
const _CREST_AT_START := -DUNE_CREST_EASE + _UP * DUNE_CREST_EASE * DUNE_CREST_EASE * 0.5
const _AREA_TO_LEE := _AREA_TO_CREST + 2.0 * DUNE_CREST_EASE + (_DOWN - _UP) * DUNE_CREST_EASE * DUNE_CREST_EASE * 2.0 / 3.0
const _LEE_RUN := 1.0 - _CREST - DUNE_CREST_EASE
const _AREA_TO_TROUGH := _AREA_TO_LEE + (_LEE_RUN * _LEE_RUN - DUNE_EASE * DUNE_EASE) / (2.0 * DUNE_LEE)
const _WAVE_AREA := _AREA_TO_TROUGH + _TROUGH_AT_0 - _TROUGH_AT_START
## A canyon wall's step's run, metres past the floor's edge, and the share of it
## its riser takes (PlanShapes.wall_rise).
const _WALL_RUN := WorldPlan.CANYON_WALL_STEP * WorldPlan.CANYON_WALL_RUN
const _WALL_RISER := 1.0 - WorldPlan.CANYON_WALL_LEDGE
## A dune's lee face's run across the ground, metres: its dust's band.
const _DUST_RUN := DUNE_LEE * DUNE_WAVE

var recipe: WorldRecipe
var radius: float
## Metres from the ground's lowest to its highest, at most, centred on the
## radius: the recipe's relief_m, or on a planned desert the plan's whole range
## (_planned_range), which the streaming pads its bounds by on a world with no
## plan; on a snow world twice the farther of lowest and highest from the
## radius, since its ground rises from the radius to its relief_m.
var relief: float
## The least and most the ground's height can be, metres above radius: half the
## relief under and over it, or on a planned desert its plan's bounds over the
## whole world, from its seabed to its highest peak; on a snow world its hills'
## and hummocks' depth under the radius, and its relief_m and all its detail over
## it. The streaming's horizon reaches by them (WorldSurface.select_for).
var lowest: float
var highest: float
## Metres above radius of a planned desert's sea (its plan's sea_level), and
## -INF on every world with no sea. Under it, the ground is seabed, and the
## surface (surface_at) is the water.
var sea_level := -INF
## The water goes from the palette's sea_shallow at the shore to its sea_deep
## this many metres under sea level (sea_colour).
const SEA_COLOUR_DEEP := 40.0
var archetype: WorldRecipe.Archetype
var palette: Dictionary
## [centre direction, angular radius] per crater; empty unless CRATERED.
var craters: Array = []
var band_axis := Vector3.UP
## A desert's dune crests run along this axis's lines of latitude (before
## their warp), and its wind blows across them, toward the axis.
var wind_axis := Vector3.UP

## Extra angle (radians) the stamp cull allows past a stamp's reach. A unit
## direction's dot with a stamp's centre is a 32-bit float, good to about 6e-8
## in cos: near 1 that is a few tenths of a milliradian of angle, so a tight cull
## dropped a pad's outer 10 m or more. The exact test (`metres_from`) still
## decides what a stamp changes.
const STAMP_CULL_SLACK := 2.0e-3

## The stamps of one place lie within this many metres of the first of them: a
## stamp farther from its group's first starts a group of its own.
const STAMP_GROUP := 1000.0

## The recipe's stamps and then its plan's (the wild oases', WorldPlan.stamps),
## as this terrain's own copies (a FLATTEN's level filled in), and per stamp the
## cosine of the angle past which it is of no concern.
var stamps: Array[TerrainStamp] = []
## True on a terrain that colours a whole world seen from afar (BodyLook's
## own): its forests are read from afar (_forest_afar) at any quad (forest_share,
## ground_at). Never set on a terrain the chunks or the firs use.
var forest_afar := false
var _stamp_cos: PackedFloat64Array = PackedFloat64Array()
## The stamps in groups, a place's each (a run of `stamps` within STAMP_GROUP
## of its first): each group's end in `stamps` (its start is the one before's
## end), and the cap holding every stamp of it (its centre, and the cosine of
## its angular radius, STAMP_CULL_SLACK past the farthest): past it none of
## that group's stamps is of concern, by one dot. A group still being taken is
## the whole sphere.
var _group_end := PackedInt32Array()
var _group_centre := PackedVector3Array()
var _group_cos := PackedFloat64Array()

## A planned desert's plan (WorldRecipe.plan(), the wadis land spec §5): null on
## every other world, and on a desert drawn as it always was (recipe.planned
## false). Its ground is the plan's, and today's inside a kept disc.
var plan: WorldPlan
## The plan's map and its kept discs' cap (WorldPlan.keeps_centre, keeps_cos),
## held here: read per height.
var _map: PlanMap
var _keeps_centre := Vector3.ZERO
var _keeps_cos := 2.0
## The radius the seed rolled (recipe.ground_radius_m; radius_m on a recipe made
## by hand). Where a tweak changed the radius, a kept disc's ground is the rolled
## world's (the smaller WADIS spec §5, §9): `_ground`, that world drawn as it
## always was with its stamps placed on it (WorldRecipe.ground_recipe), read at
## the point the same metres east and north of the keep's place (ground_dir), in
## each keep's frame (kept_frame), by keep. Null, and the frames empty, where the
## radius is the rolled one: the disc's ground is then this terrain's own.
var ground_radius := 0.0
var _ground: WorldTerrain
var _keep_frames: Array[PackedFloat64Array] = []
var _keep_places := PackedVector3Array()
## Half today's relief (recipe.relief_m): what today's desert ground reads, and
## everything reached from it, where `relief` is a planned desert's whole
## range. So a kept disc stays as it always was.
var _legacy_half := 0.0
## This terrain's own fields for the plan's samples (WorldPlan.S_SIZE long): one
## per terrain, so one per thread, and none made per height.
var _fields := PackedFloat64Array()
## The last canyon_parts_at this terrain asked (_canyon_parts): its direction,
## cell and answer, one per terrain as _fields is. A ground read at full detail
## on a canyon's floor asks it twice for the same point, for the ground and then
## for the height under it.
var _parts_dir := Vector3.ZERO
var _parts_cell := -1
var _parts := Vector4(INF, 0.0, 0.0, 0.0)
## A planned desert's: by cell, the kinds of shape listed near it
## (PlanShapes.kinds); and the noises of its detail close up, its own: the
## plains' roll, the mountains' ridged peaks, the terraces' wander and the sea
## cliffs' bays.
var _near_kinds := PackedByteArray()
var _roll: FastNoiseLite
var _peaks: FastNoiseLite
var _wander: FastNoiseLite
var _bays: FastNoiseLite
var _foothills: FastNoiseLite
## The back of a bay on this world: bay_depth.
var _bay_depth := CLIFF_BAY
## How many terraces a metre a planned plateau's climb crosses, about: the
## edge band's inner half climbs over one of the plan's cells (S_PLATEAU's
## corners rise 0.5 a cell), pushed in by half TERRACE_WANDER on the mean. A
## coarse chunk averages the terraces over its quad by it (_terraces).
var _terrace_rate := 0.0
## Detail by level: the hills' and the peaks' noises with fewer octaves, by how
## many they keep, each made the first time a coarse chunk asks
## (_first_octaves).
var _hills_fewer: Array[FastNoiseLite] = []
var _peaks_fewer: Array[FastNoiseLite] = []
var _foothills_fewer: Array[FastNoiseLite] = []

var _continents := FastNoiseLite.new()
var _hills := FastNoiseLite.new()
var _pattern := FastNoiseLite.new()
var _shades := FastNoiseLite.new()
## A desert's alone: the ridges' warp, the crests' swell, and the towers'
## cells (two returns of the same cells).
var _wind: FastNoiseLite
var _swell: FastNoiseLite
var _tower_gap: FastNoiseLite
var _tower_cell: FastNoiseLite
## Tower cells per radian across a cube face: about TOWER_WAVE metres each,
## a whole number of them across the face with the face's edges on cell
## edges.
var _tower_scale := 0.0
## A snow world's alone: its noises (the ranges' mask and its warp, the peaks'
## ridges, their variety, the hills and hummocks, the streams, their warp, gate
## and strung lakes), the finer-detail ones with their fewer-octave copies for a
## coarse chunk (_first_octaves); its recipe's relief_m, the ranges' height
## (`relief` is its whole range, centred on the radius, which the streaming pads
## by); and its volcanoes and lakes, picked once (_place_snow_features), each
## with the cosine of its reach for a dot product before any acos.
var _snow_ranges: FastNoiseLite
var _snow_range_warp: FastNoiseLite
var _snow_peaks: FastNoiseLite
var _snow_vary: FastNoiseLite
var _snow_hills: FastNoiseLite
var _snow_hummocks: FastNoiseLite
var _snow_gate: FastNoiseLite
var _snow_streams: FastNoiseLite
var _snow_stream_warp: FastNoiseLite
var _snow_strings: FastNoiseLite
var _snow_forest: FastNoiseLite
var _snow_peaks_fewer: Array[FastNoiseLite] = []
var _snow_hills_fewer: Array[FastNoiseLite] = []
var _snow_hummocks_fewer: Array[FastNoiseLite] = []
var _snow_relief := 0.0
var _volcano_dirs := PackedVector3Array()
var _volcano_cos := PackedFloat64Array()
var _lake_dirs := PackedVector3Array()
var _lake_cos := PackedFloat64Array()
var _lake_radius := PackedFloat64Array()
var _lake_level := PackedFloat64Array()
## Per-call state. height_at, ground_at, colour_at, forest_share and the rest
## write the members below on a snow world as they go, so a terrain is safe on
## one thread at a time only: each worker job owns its own (WorldSurface's,
## CoverField's _take_terrain). What they hold after a call returns is
## unspecified, except where a member's doc says otherwise.
##
## What _snow_stream found at the last point it was asked (this terrain's own,
## as its noises are): the channel's share of the ground there (0 to 1, at that
## detail), whether it is the stream's ice, and how much of the rolling floor
## the flood plain leaves.
var _stream_carve := 0.0
var _stream_ice := false
var _stream_plain := 1.0
## Whether the last _snow_height stood on a volcano's cone.
var _on_cone := false
## The last _snow_height's unit direction and detail, and what the forest makes
## of its ground (_forest_ground): its height, or INF on a cone or a stream's
## banks. Read by forest_ground right after height_at.
var _snow_last_dir := Vector3.ZERO
var _snow_last_q := NAN
var _snow_last_forest := 0.0
## Whether the ground the last ground_at or colour_at found on a snow world is
## one a forest stands on and may cover (snow, packed snow, dust), not rock, a
## stamp's, a cone's or ice, which come before the forest (_snow_ground): what a
## far chunk blends its forest into (Task 15d fix round 1). False elsewhere.
var forest_may_cover := false

## `p_plan`, when given, is taken as the recipe's plan: WorldPlan.build gives the
## plan it is building, to search the lab's canyon over it and work its wild
## oases' levels out. Made before the plan has its bounds, its range is today's
## until replan.
func _init(p_recipe: WorldRecipe, p_plan: WorldPlan = null) -> void:
	recipe = p_recipe
	radius = recipe.radius_m
	ground_radius = recipe.ground_radius_m if recipe.ground_radius_m > 0.0 else radius
	relief = recipe.relief_m
	_legacy_half = recipe.relief_m * 0.5
	lowest = -relief * 0.5
	highest = relief * 0.5
	archetype = recipe.archetype
	palette = SpacePalette.WORLDS[recipe.palette]
	_continents.seed = WorldSeed.noise_seed(WorldSeed.sub(recipe.seed, &"continents"))
	_continents.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_continents.frequency = 1.0
	_continents.fractal_type = FastNoiseLite.FRACTAL_FBM
	_continents.fractal_octaves = 3
	_hills.seed = WorldSeed.noise_seed(WorldSeed.sub(recipe.seed, &"terrain"))
	_hills.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_hills.frequency = 1.0
	_hills.fractal_octaves = HILL_OCTAVES
	_hills.fractal_type = FastNoiseLite.FRACTAL_RIDGED if archetype == WorldRecipe.Archetype.RIDGED \
		else FastNoiseLite.FRACTAL_FBM
	# The far pattern keeps the sub-seeds it always had, so a world looks as
	# it did from afar.
	_pattern.seed = WorldSeed.noise_seed(WorldSeed.sub(recipe.seed, &"look"))
	_pattern.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_pattern.frequency = 1.0
	_pattern.fractal_type = FastNoiseLite.FRACTAL_FBM
	_pattern.fractal_octaves = 2
	_shades.seed = WorldSeed.noise_seed(WorldSeed.sub(recipe.seed, &"shades"))
	_shades.noise_type = FastNoiseLite.TYPE_CELLULAR
	_shades.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	_shades.frequency = 1.0
	_shades.fractal_type = FastNoiseLite.FRACTAL_NONE
	var rng := WorldSeed.rng(recipe.seed, &"marks")
	band_axis = _direction(rng)
	if archetype == WorldRecipe.Archetype.CRATERED:
		for i in rng.randi_range(CRATERS.x, CRATERS.y):
			craters.append([_direction(rng), rng.randf_range(CRATER_SIZE.x, CRATER_SIZE.y)])
	if archetype == WorldRecipe.Archetype.DUNES or archetype == WorldRecipe.Archetype.SNOW:
		wind_axis = _direction(WorldSeed.rng(recipe.seed, &"wind"))
		_wind = _simplex(&"wind", 2)
	if archetype == WorldRecipe.Archetype.SNOW:
		_snow_ranges = _simplex(&"ranges", SNOW_RANGE_OCTAVES)
		_snow_range_warp = _simplex(&"range_warp", 2)
		_snow_peaks = _simplex(&"peaks", SNOW_PEAK_OCTAVES)
		_snow_vary = _simplex(&"snow_vary", 2)
		_snow_hills = _simplex(&"snow_hills", SNOW_HILL_OCTAVES)
		_snow_hummocks = _simplex(&"snow_hummocks", SNOW_HUMMOCK_OCTAVES)
		_snow_gate = _simplex(&"stream_gate", 2)
		_snow_streams = _simplex(&"streams", SNOW_STREAM_OCTAVES)
		_snow_stream_warp = _simplex(&"stream_warp", 2)
		_snow_strings = _simplex(&"stream_lakes", 2)
		_snow_forest = _simplex(&"forest", FOREST_OCTAVES)
		# Up from the valley floors at the radius: TREELINE is measured from it.
		_snow_relief = recipe.relief_m
		lowest = -(SNOW_HILL + SNOW_HUMMOCK + SNOW_LAKE_BELOW)
		highest = maxf(_snow_relief, SNOW_VOLCANO_HEIGHT) + SNOW_HILL + SNOW_HUMMOCK + SNOW_DRIFT_HEIGHT
		relief = 2.0 * maxf(-lowest, highest)
		_place_snow_features()
	if archetype == WorldRecipe.Archetype.DUNES:
		_swell = _simplex(&"dunes", 1)
		_tower_gap = _cells(FastNoiseLite.RETURN_DISTANCE)
		_tower_cell = _cells(FastNoiseLite.RETURN_CELL_VALUE)
		_tower_scale = (floorf(PI * 0.25 * radius / TOWER_WAVE) + 0.5) / (PI * 0.25)
	plan = p_plan if p_plan != null else recipe.plan()
	if plan != null:
		_map = plan.map
		_keeps_centre = plan.keeps_centre
		_keeps_cos = plan.keeps_cos
		_fields.resize(WorldPlan.S_SIZE)
		_near_kinds = plan.shapes.kinds
		sea_level = plan.sea_level
		_roll = _simplex(&"plan_roll", 2)
		_wander = _simplex(&"plan_terraces", 2)
		_peaks = _simplex(&"plan_peaks", MOUNTAIN_OCTAVES)
		_peaks.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		_bays = _simplex(&"plan_bays", 1)
		_foothills = _simplex(&"plan_foothills", FOOTHILL_OCTAVES)
		_bay_depth = bay_depth(radius)
		_terrace_rate = TERRACES * (1.0 + 0.5 * TERRACE_WANDER) / CubeSphere.edge_m(radius, PlanMap.PLAN_DEPTH)
		if _map.has_bounds():
			_planned_range()
		if ground_radius != radius and not recipe.keeps.is_empty():
			_ground = WorldTerrain.new(recipe.ground_recipe())
			for keep: Dictionary in recipe.keeps:
				_keep_frames.append(kept_frame(SystemDesign.frame_at(keep.dir, 0.0)))
				_keep_places.append(keep.dir)
	_take_stamps()

## A planned desert's lowest and highest: the least and most of the plan's
## bounds over the whole world (each face's node at depth 0); and its relief,
## twice the farther of them from the radius, so its deepest seabed and highest
## peak are within half of it.
func _planned_range() -> void:
	lowest = INF
	highest = -INF
	for face in CubeSphere.FACES:
		var b := plan.bounds_of(Vector4i(face, 0, 0, 0))
		lowest = minf(lowest, b.x)
		highest = maxf(highest, b.y)
	relief = 2.0 * maxf(absf(lowest), absf(highest))

## Reads again what this terrain holds of its plan that the plan's build may
## still change after the terrain is made (WorldPlan.build makes one before its
## buttes, near lists and bounds are whole): the kinds near each cell and the
## planned range. Only the build's own terrain, which no other thread holds yet.
func replan() -> void:
	_near_kinds = plan.shapes.kinds
	_parts_cell = -1
	_planned_range()

## Takes the recipe's stamps, then its plan's (whose levels the plan worked out
## once, so none is sampled for here, on whichever thread this is).
func _take_stamps() -> void:
	take_stamps(recipe.stamps)
	if plan != null:
		take_stamps(plan.stamps)

## Copies `sources`, outer first, after the stamps already taken, and gives each
## FLATTEN or MESA with no level the mean of the ground under its flat part with
## the stamps before it applied; groups them (STAMP_GROUP) and caps each group.
## Returns the copies. They are this terrain's own: a recipe or a plan is shared
## across threads and stays as it was. It changes this terrain's stamps, which
## every height reads, so only a terrain no other thread holds yet may call it:
## one being made (_take_stamps), or the plan build's own (WorldPlan._wild_oases).
func take_stamps(sources: Array[TerrainStamp]) -> Array[TerrainStamp]:
	var out: Array[TerrainStamp] = []
	var first := stamps.size()
	for source in sources:
		var s := source.copy()
		if first < stamps.size() and s.metres_from(stamps[first].centre, radius) > STAMP_GROUP:
			_seal_group(first)
			first = stamps.size()
		if first == stamps.size():
			_group_end.append(first)
			_group_centre.append(Vector3.ZERO)
			_group_cos.append(-2.0)
		if s.has_level() and is_nan(s.level):
			var sum := 0.0
			var points := s.level_samples(radius)
			for p in points:
				sum += height_at(p)
			s.level = sum / points.size()
		stamps.append(s)
		# Out to where stamp_clear looks: a wobbled rim's flat_radius can pass `radius`.
		var outer := maxf(s.reach(), s.radius * (1.0 + s.wobble) + TerrainStamp.CLEAR_MARGIN)
		_stamp_cos.append(cos(minf(outer / radius + STAMP_CULL_SLACK, PI)))
		_group_end[_group_end.size() - 1] = stamps.size()
		out.append(s)
	if first < stamps.size():
		_seal_group(first)
	return out

## Caps the last group, its stamps from `first` to the last.
func _seal_group(first: int) -> void:
	var middle := Vector3.ZERO
	for i in range(first, stamps.size()):
		middle += stamps[i].centre
	if middle.length_squared() < 1e-12:
		return
	var centre := middle.normalized()
	var widest := 0.0
	for i in range(first, stamps.size()):
		widest = maxf(widest, centre.angle_to(stamps[i].centre) + acos(clampf(_stamp_cos[i], -1.0, 1.0)))
	if widest + STAMP_CULL_SLACK < PI:
		var g := _group_end.size() - 1
		_group_centre[g] = centre
		_group_cos[g] = cos(widest + STAMP_CULL_SLACK)

## Metres above radius at `dir`, within half the relief either way: the base
## ground with each stamp applied in order. At full detail, or with `quad_m` over
## 0 the detail a quad that many metres across can show (detail by level, above):
## a coarse chunk's ground, which no collision, altitude or landing uses.
## Wholly inside a kept disc on a world whose radius a tweak changed, the rolled
## world's ground with its own stamps (`_ground`), never this one's: so the
## disc's stamped ground is its to the bit too, where this world's copies of
## them would measure their metres in other rounding.
func height_at(dir: Vector3, quad_m := 0.0) -> float:
	if _ground != null:
		var u := dir.normalized()
		if u.dot(_keeps_centre) >= _keeps_cos and plan.keep_weight(u) == 1.0:
			return _ground.height_at(ground_dir(dir), quad_m)
	if stamps.is_empty():
		return base_height_at(dir, quad_m)
	var d := dir.normalized()
	# The base ground from `dir` as given, as with no stamps: normalising it a second
	# time would shift far ground by a rounding (bit for bit beyond a stamp's reach).
	var h := base_height_at(dir, quad_m)
	var first := 0
	for g in _group_end.size():
		var end := _group_end[g]
		if d.dot(_group_centre[g]) >= _group_cos[g]:
			for i in range(first, end):
				if d.dot(stamps[i].centre) < _stamp_cos[i]:
					continue
				var s := stamps[i]
				var m := s.metres_from(d, radius)
				if s.kind == TerrainStamp.Kind.FLATTEN:
					var w := s.weight(m)
					if w > 0.0:
						var surface := s.level + s.raise
						if s.keep > 0.0:
							surface += s.keep * (h - s.level)
						h = lerpf(h, surface, w)
				elif s.kind == TerrainStamp.Kind.MESA:
					var w := s.fall(m, d)
					if w > 0.0:
						h = lerpf(h, s.level + s.height, w)
				elif s.kind == TerrainStamp.Kind.BASIN:
					h -= s.dig(m, d)
		first = end
	return h

## Whether `dir` is within TerrainStamp.CLEAR_MARGIN of some stamp's flat part
## or rim: where ground cover keeps off.
func stamp_clear(dir: Vector3) -> bool:
	if stamps.is_empty():
		return false
	var d := dir.normalized()
	var first := 0
	for g in _group_end.size():
		var end := _group_end[g]
		if d.dot(_group_centre[g]) >= _group_cos[g]:
			for i in range(first, end):
				if d.dot(stamps[i].centre) < _stamp_cos[i]:
					continue
				var s := stamps[i]
				if s.kind == TerrainStamp.Kind.FOREST:
					continue
				if s.metres_from(d, radius) <= s.flat_radius(d) + TerrainStamp.CLEAR_MARGIN:
					return true
		first = end
	return false

## Whether `dir` lies within some FOREST stamp's ellipse: where the forest's
## noise is taken as passed. Culled by the stamp groups, as stamp_clear is.
func in_forest_stamp(dir: Vector3) -> bool:
	if stamps.is_empty():
		return false
	var d := dir.normalized()
	var first := 0
	for g in _group_end.size():
		var end := _group_end[g]
		if d.dot(_group_centre[g]) >= _group_cos[g]:
			for i in range(first, end):
				var s := stamps[i]
				if s.kind != TerrainStamp.Kind.FOREST or d.dot(s.centre) < _stamp_cos[i]:
					continue
				if s.metres_from(d, radius) <= s.flat_radius(d):
					return true
		first = end
	return false

## The innermost stamp's ground at `d` if `d` is within its radius, else &"".
func _stamp_ground(d: Vector3) -> StringName:
	var found := &""
	var first := 0
	for g in _group_end.size():
		var end := _group_end[g]
		if d.dot(_group_centre[g]) >= _group_cos[g]:
			for i in range(first, end):
				if d.dot(stamps[i].centre) < _stamp_cos[i]:
					continue
				var s := stamps[i]
				if (s.kind == TerrainStamp.Kind.CLEAR or s.kind == TerrainStamp.Kind.FOREST) and s.ground == &"":
					continue
				if s.metres_from(d, radius) <= s.flat_radius(d):
					found = s.ground
		first = end
	return found

## The ground before any stamp, metres above radius within half the relief
## either way, at the detail a quad `quad_m` metres across can show (0: full
## detail). On a planned desert the plan's (_planned_height), but inside a kept
## disc today's, to the bit at full detail, eased into the plan's over its blend
## (the wadis land spec §5.6): on a world whose radius a tweak changed, the rolled
## world's at the same metres off (_kept_height).
func base_height_at(dir: Vector3, quad_m := 0.0) -> float:
	var d := dir.normalized()
	if plan != null:
		# _kept(d), written out.
		var w := 0.0 if d.dot(_keeps_centre) < _keeps_cos else plan.keep_weight(d)
		if w < 1.0:
			var planned := _planned_height(d, quad_m)
			if w == 0.0:
				return planned
			return lerpf(planned, _kept_height(dir, d, quad_m), w)
		if _ground != null:
			return _ground.base_height_at(ground_dir(dir), quad_m)
	if archetype == WorldRecipe.Archetype.SNOW:
		return _snow_height(d, quad_m)
	var continent := _continents.get_noise_3dv(d * CONTINENT_SCALE)
	if archetype == WorldRecipe.Archetype.DUNES:
		return _desert_height(d, continent, quad_m)
	var hills: float
	if quad_m > 0.0:
		hills = _first_octaves(_hills, _hills_fewer, _octaves_kept(HILL_WAVE, HILL_OCTAVES, quad_m,
			_hills.fractal_type == FastNoiseLite.FRACTAL_RIDGED), d * (radius / HILL_WAVE))
	else:
		hills = _hills.get_noise_3dv(d * (radius / HILL_WAVE))
	match archetype:
		WorldRecipe.Archetype.MESA:
			hills = _terrace(hills)
		WorldRecipe.Archetype.CRATERED:
			hills = hills * CRATERED_HILLS + _crater(d)
	return relief * 0.5 * clampf(CONTINENT_SHARE * continent + HILL_SHARE * hills, -1.0, 1.0)

## The continent layer at `dir`, as a share of half the relief (CONTINENT_SHARE
## of the continents' noise), that a desert's mesas rise from: on a desert
## with MESA_HILLS of the hills in it.
func continent_at(dir: Vector3) -> float:
	var d := dir.normalized()
	var continent := _continents.get_noise_3dv(d * CONTINENT_SCALE)
	if archetype != WorldRecipe.Archetype.DUNES:
		return CONTINENT_SHARE * continent
	return CONTINENT_SHARE * continent + MESA_HILLS * _hills.get_noise_3dv(d * (radius / HILL_WAVE))

## A desert's continent_at, from the continents' noise at `d`. Where the
## hills (within -1 to 1) could not lift it into the tower band, the layer
## without them, which every desert rule treats the same: so the hills are
## only sampled near the mesas.
func _mesa_continent(d: Vector3, continent: float) -> float:
	var layer := CONTINENT_SHARE * continent
	if layer < MESA_FROM - TOWER_BAND - MESA_HILLS:
		return layer
	return layer + MESA_HILLS * _hills.get_noise_3dv(d * (radius / HILL_WAVE))

## Which way the wind blows at `dir` on a desert or a snow world: the unit
## tangent from a dune's (or a drift's) windward side to its lee, the way the
## dune phase grows (by central differences 1 m apart). Vector3.ZERO on any
## other world.
func wind_at(dir: Vector3) -> Vector3:
	if archetype != WorldRecipe.Archetype.DUNES and archetype != WorldRecipe.Archetype.SNOW:
		return Vector3.ZERO
	var d := dir.normalized()
	var e1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := d.cross(e1)
	var h := 0.5 / radius
	var g := e1 * (_phase_of(d + e1 * h) - _phase_of(d - e1 * h)) \
		+ e2 * (_phase_of(d + e2 * h) - _phase_of(d - e2 * h))
	if g.length_squared() < 1e-20:
		return e1
	return g.normalized()

## Whether `dir` is where a desert's boulders gather: the low ground of the
## tower band below a mesa (which holds the MESA_EDGE the dunes fade over),
## off the towers themselves. On a planned desert, the feet of its ranges,
## plateaus and buttes (_planned_talus), and today's only within a kept disc (over
## the inner half of its blend). On a snow world the ranges' feet (SNOW_TALUS)
## where the ground is under GroundCover.BOULDER_SLOPE. False on any other world.
func in_talus(dir: Vector3) -> bool:
	if archetype == WorldRecipe.Archetype.SNOW:
		var u := dir.normalized()
		var m := range_at(u)
		return m >= SNOW_TALUS.x and m < SNOW_TALUS.y and _slope_at(u) < GroundCover.BOULDER_SLOPE
	if archetype != WorldRecipe.Archetype.DUNES:
		return false
	var d := dir.normalized()
	if plan != null and _kept(d) <= 0.5:
		return _planned_talus(d)
	if _ground != null:
		return _ground.in_talus(ground_dir(dir))
	var z := _mesa_continent(d, _continents.get_noise_3dv(d * CONTINENT_SCALE))
	return z >= MESA_FROM - TOWER_BAND and z < MESA_FROM and _tower(d, z) == 0.0

## Whether `dir`, on ground this steep (radians), stands in a snow world's
## forest (FOREST_WAVE and the rest; GroundCover's firs grow only here). False
## on any other world. At full detail, as the finest chunks and the firs stand.
## Writes this terrain's per-call state, as height_at does on snow.
func in_forest(dir: Vector3, slope: float) -> bool:
	if archetype != WorldRecipe.Archetype.SNOW:
		return false
	return _forest(dir.normalized(), slope, 0.0)

## in_forest's first and cheapest test alone: whether the forest's noise lets
## a forest stand at `dir` (most of the world it does not). False off snow.
func may_be_forest(dir: Vector3) -> bool:
	if archetype != WorldRecipe.Archetype.SNOW:
		return false
	var d := dir.normalized()
	return _forest_noise_passes(d, _snow_mask(d))

## The ground's slope (radians from level) at `dir`, by differences a metre
## apart: what in_forest is asked about where a tree would stand.
func slope_at(dir: Vector3) -> float:
	return _slope_at(dir.normalized())

## Whether the forest's noise is over its threshold at the unit direction `d`,
## where the ranges' mask is `m`.
func _forest_noise_passes(d: Vector3, m: float) -> bool:
	var from := lerpf(FOREST_FROM, FOREST_ON_SLOPES, smoothstep(FOREST_RISE.x, FOREST_RISE.y, m))
	return _snow_forest.get_noise_3dv(d * (radius / FOREST_WAVE)) > from or in_forest_stamp(d)

## in_forest at the unit direction `d`, the heights at the detail a quad `q`
## metres across shows (0: full detail): the slope, the noise over its
## threshold, a stamp's flat, then the height (_snow_height, which also says
## whether a cone or a stream's banks are here), the treeline, and a lake's
## shore. Rock is steeper than FOREST_SLOPE, and the ice lies within the banks
## and the shores. Where the firs stand, and the forest ground where they hand
## over to it; from afar forest_share blends in _forest_far.
func _forest(d: Vector3, slope: float, q: float, known := NAN) -> bool:
	if slope >= FOREST_SLOPE:
		return false
	if not _forest_noise_passes(d, _snow_mask(d)):
		return false
	if not _forest_clear(d):
		return false
	# INF (over any treeline) on a cone or a stream's banks.
	var h := _forest_ground(d, q, known)
	if h >= TREELINE * (FOREST_RAG.x + FOREST_RAG.y * _rag(d)):
		return false
	return _off_the_lakes(d)

## The snow world's height at the unit direction `d`, at the detail `q`, as the
## forest reads it: INF where a cone or a stream's banks stand (no forest
## there). `known` if given (forest_ground's, from the height_at that already
## worked it out), else worked out now (_snow_height).
func _forest_ground(d: Vector3, q: float, known: float) -> float:
	if not is_nan(known):
		return known
	_snow_height(d, q)
	return _snow_last_forest

## What forest_share needs of the ground at `dir`, at the detail `quad_m`, if the
## last height worked out on this terrain was there (height_at(dir, quad_m), on
## a snow world, nothing since): pass it to forest_share as `known`, and the
## height is not worked out again. NAN otherwise, which forest_share takes as
## unknown.
func forest_ground(dir: Vector3, quad_m: float) -> float:
	if archetype != WorldRecipe.Archetype.SNOW or quad_m != _snow_last_q or dir.normalized() != _snow_last_dir:
		return NAN
	return _snow_last_forest

## Whether no stamp's flat lies at the unit direction `d` (a forest may stand).
func _forest_clear(d: Vector3) -> bool:
	return stamps.is_empty() or not stamp_clear(d)

## Whether the unit direction `d` is outside every lake's shore.
func _off_the_lakes(d: Vector3) -> bool:
	for i in _lake_dirs.size():
		if d.dot(_lake_dirs[i]) >= _lake_cos[i]:
			return false
	return true

## How much of the ground at `dir`, this steep (radians), a chunk whose quads are
## `quad_m` metres across draws as forest (0 to 1; the forest ground, ground_at's
## `forest` over a half): none where single trees are drawn (quads under
## FOREST_GROUND_QUAD), whole or nothing where they hand over to it (_forest, to
## the bit as it was), and from afar (_forest_afar) the dark bands of _forest_far
## blended in. 0 on any other world. `known`, if not NAN, is forest_ground's for
## `dir` and `quad_m`: the same result, without working out the height again.
## Writes this terrain's per-call state, as height_at does on snow; which
## stream or cone state it leaves is unspecified.
func forest_share(dir: Vector3, slope: float, quad_m: float, known := NAN) -> float:
	if archetype != WorldRecipe.Archetype.SNOW:
		return 0.0
	return _forest_share(dir.normalized(), slope, quad_m, known)

## forest_share at the unit direction `d`.
func _forest_share(d: Vector3, slope: float, q: float, known := NAN) -> float:
	if q < FOREST_GROUND_QUAD:
		return 0.0
	var w := _forest_afar(q)
	var near := 1.0 if w < 1.0 and _forest(d, slope, q, known) else 0.0
	if w <= 0.0:
		return near
	return lerpf(near, _forest_far(d, slope, q, known), w)

## The forest's share from afar at the unit direction `d` (FOREST_AFAR_WAVE and
## the rest): its noise read coarse over a threshold that falls from FOREST_OPEN
## to FOREST_BAND on the ranges' lower slopes, ramped over FOREST_EDGE, gone
## toward the treeline; none on steep ground, a stamp's flat, a cone, a stream's
## banks or a lake's shore, as near. The heights at the detail `q`.
func _forest_far(d: Vector3, slope: float, q: float, known := NAN) -> float:
	if slope >= FOREST_SLOPE:
		return 0.0
	var n := _snow_forest.get_noise_3dv(d * (radius / FOREST_AFAR_WAVE))
	# A FOREST stamp is forest whatever the noise says (the rest still holds).
	if n <= FOREST_OPEN and in_forest_stamp(d):
		n = 10.0
	# Under even the lowest threshold's ramp: no forest, whatever the land.
	if n <= FOREST_BAND - FOREST_EDGE * 0.5 or not _forest_clear(d):
		return 0.0
	var foot := smoothstep(FOREST_BAND_FOOT.x, FOREST_BAND_FOOT.y, _snow_mask(d))
	# Under the lowest threshold the range's foot allows (the band is at most the
	# foot): none, without the height (most of the open floors).
	if n <= lerpf(FOREST_OPEN, FOREST_BAND, foot) - FOREST_EDGE * 0.5:
		return 0.0
	# INF (over the treeline) on a cone or a stream's banks.
	var h := _forest_ground(d, q, known)
	if h >= TREELINE or not _off_the_lakes(d):
		return 0.0
	var band := foot * (1.0 - smoothstep(TREELINE * FOREST_BAND_TOP.x, TREELINE * FOREST_BAND_TOP.y, h))
	var from := lerpf(FOREST_OPEN, FOREST_BAND, band)
	return clampf((n - from) / FOREST_EDGE + 0.5, 0.0, 1.0) \
		* (1.0 - smoothstep(TREELINE * FOREST_TREELINE_FADE, TREELINE, h))

## How far a quad `q` metres across shows the forests from afar (0 to 1):
## not at all where the firs hand over to the forest ground (FOREST_GROUND_QUAD),
## so the ground is forest where the firs stood; wholly from FOREST_AFAR_QUAD.y,
## and on the far mesh (forest_afar).
func _forest_afar(q: float) -> float:
	return 1.0 if forest_afar else smoothstep(FOREST_AFAR_QUAD.x, FOREST_AFAR_QUAD.y, q)

## The forest's own colour at `dir` as a far chunk blends it in (forest_share):
## the palette's `forest` in the shade patch colour_at would give it there,
## patches about `patch_m` metres across.
func forest_colour(dir: Vector3, patch_m: float) -> Color:
	return _shaded(dir.normalized(), palette[&"forest"], patch_m)

## A hash of the metre the unit direction `d` points at, 0 to 1: the treeline's
## rag, the same every time.
func _rag(d: Vector3) -> float:
	var p := d * radius
	var h := AsteroidRecipe.mix(recipe.seed ^ AsteroidRecipe.mix(floori(p.x) + 0x632BE5AB))
	h = AsteroidRecipe.mix(h ^ AsteroidRecipe.mix(floori(p.y) + 0x2545F491))
	h = AsteroidRecipe.mix(h ^ AsteroidRecipe.mix(floori(p.z) + 0x1B873593))
	return float(h & 0xFFFFFF) / 16777216.0

## How far `local` (from the world's centre) is above the ground under it.
func altitude_of(local: Vector3) -> float:
	if local.is_zero_approx():
		return -radius
	return local.length() - (radius + height_at(local))

## Metres above radius of the surface at `dir` (the wadis land spec §7.1): the
## higher of the ground and the sea, so the water over a seabed; the ground on a
## world with no sea.
func surface_at(dir: Vector3) -> float:
	return maxf(height_at(dir), sea_level)

## How deep the water may be over the ground and still be somewhere to walk for
## the people of a world (knee height, m).
const KNEE := 0.5

## True where there is no water over KNEE at `dir`: a world site's `open(p)` is
## false where it is not. Always true on a world with no sea.
func dry_enough(dir: Vector3) -> bool:
	return sea_level == -INF or sea_level - height_at(dir) <= KNEE

## The colour of the water over the ground at unit direction `dir` (the wadis
## land spec §7.2): the desert palette's sea_shallow where the seabed is at sea
## level, sea_deep SEA_COLOUR_DEEP metres under it, in SpacePalette.SHADES steps
## between (flat colour, no gradient). Ground over the water counts as shallow.
func sea_colour(dir: Vector3) -> Color:
	return sea_colour_at_depth(sea_level - height_at(dir))

## sea_colour for water `depth` metres over its seabed.
func sea_colour_at_depth(depth: float) -> Color:
	var steps := SpacePalette.SHADES.size()
	var k := clampi(floori(clampf(depth / SEA_COLOUR_DEEP, 0.0, 1.0) * steps), 0, steps - 1)
	var shallow: Color = palette[&"sea_shallow"]
	return shallow.lerp(palette[&"sea_deep"], float(k) / float(steps - 1))

## How far `local` (from the world's centre) is above the surface under it: the
## water where there is sea, the ground elsewhere (and on a world with no sea,
## always: `altitude_of`'s to the bit). What flies measures this; what stands
## measures `altitude_of`.
func surface_altitude_of(local: Vector3) -> float:
	if local.is_zero_approx():
		return -radius
	return local.length() - (radius + surface_at(local))

## Which of the palette's grounds faces `dir` on ground this steep (radians). At
## full detail, or with `quad_m` over 0 on a coarse chunk whose quads are that
## many metres across, leaving out bands of colour narrower than BAND_QUADS of
## them; there the ground's height, where a colour asks for it (the sea's wet
## sand), is `drawn`, the height the chunk draws there, if given (NAN: worked out
## at that detail). With `woods` false, a snow world's ground under its forest
## (what a far chunk blends the forest into, forest_share).
func ground_at(dir: Vector3, slope: float, quad_m := 0.0, drawn := NAN, woods := true) -> StringName:
	# Before ROCK_SLOPE: on snow only SNOW_ROCK_SLOPE makes rock.
	if archetype == WorldRecipe.Archetype.SNOW:
		return _snow_ground(dir.normalized(), slope, quad_m, woods)
	if slope > ROCK_SLOPE:
		return &"rock"
	var d := dir.normalized()
	# A kept disc's own over the inner half of its blend, the rolled world's
	# where a tweak changed the radius: its stamps' grounds as well as its sand.
	if _ground != null and _kept(d) > 0.5:
		return _ground.ground_at(ground_dir(dir), slope, quad_m, drawn)
	if not stamps.is_empty():
		var stamped := _stamp_ground(d)
		if stamped != &"":
			return stamped
	if archetype == WorldRecipe.Archetype.DUNES:
		# A kept disc's own over the inner half of its blend, as its heights
		# are mostly its own there.
		if plan != null and _kept(d) <= 0.5:
			return _planned_ground(d, quad_m, drawn)
		return _desert_ground(d, quad_m)
	var n := _pattern.get_noise_3dv(d * PATTERN_SCALE)
	match archetype:
		WorldRecipe.Archetype.RIDGED:
			var band := sin(d.dot(band_axis) * BANDS + n * 2.5)
			if band > 0.75:
				return &"rock"
			return &"ground_high" if band > 0.05 else &"ground_low"
		WorldRecipe.Archetype.MESA:
			if absf(n - 0.05) < 0.06:
				return &"rock"
			return &"ground_high" if n > 0.05 else &"ground_low"
		WorldRecipe.Archetype.CRATERED:
			for c: Array in craters:
				var angle := d.angle_to(c[0])
				if angle < float(c[1]) * CRATER_FLOOR:
					return &"rock"
				if angle < float(c[1]):
					return &"ground_high"
			return &"dust" if n > 0.2 else &"ground_low"
	if n < -0.45:
		return &"rock"
	return &"ground_high" if n > 0.1 else &"ground_low"

## The colour of ground facing `dir`, this steep, in shade patches about
## `patch_m` metres across: its ground (ground_at, at the detail `quad_m` asks
## for, where the chunk draws the ground `drawn` metres above radius). Where
## ground_at reads a kept disc from the rolled world, its shade patches too. With
## `woods` false, a snow world's ground under its forest (ground_at).
func colour_at(dir: Vector3, slope: float, patch_m: float, quad_m := 0.0, drawn := NAN, woods := true) -> Color:
	var d := dir.normalized()
	if _ground != null and _kept(d) > 0.5:
		return _ground.colour_at(ground_dir(dir), slope, patch_m, quad_m, drawn)
	var ground := ground_at(d, slope, quad_m, drawn, woods)
	# A canyon's green floor is the oasis's green, linearised as the oasis kit
	# linearises it (InteriorKit.solid) so it renders as its hex. Only desert
	# planets with a plan ever return it (_planned_ground); others use palette.
	var base: Color = OasisPalette.GREEN_PATCH.srgb_to_linear() if ground == CANYON_GREEN else palette[ground]
	return _shaded(d, base, patch_m)

## `base` in its shade patch at the unit direction `d`, patches about `patch_m`
## metres across (DESERT_PATCH times that on dunes and snow).
func _shaded(d: Vector3, base: Color, patch_m: float) -> Color:
	if archetype == WorldRecipe.Archetype.DUNES or archetype == WorldRecipe.Archetype.SNOW:
		patch_m *= DESERT_PATCH
	var cell := (_shades.get_noise_3dv(d * (radius / maxf(patch_m, 1.0))) + 1.0) * 0.5
	var k := clampi(floori(cell * SpacePalette.SHADES.size()), 0, SpacePalette.SHADES.size() - 1)
	return SpacePalette.shade(base, k)

## The ranges' mask at `dir` on a snow world: 0 on a valley floor, 1 in a range
## (SNOW_RANGE_WIDTH). The same at every detail: its waves are kilometres. 0 on
## any other world.
func range_at(dir: Vector3) -> float:
	if archetype != WorldRecipe.Archetype.SNOW:
		return 0.0
	return _snow_mask(dir.normalized())

## The water's or the ice's height at `dir`, metres above radius: on a snow
## world its frozen streams and lakes (where ground_at is ice), on a world with
## a sea the sea where it stands over the ground; -INF where there is none.
func water_level(dir: Vector3) -> float:
	if archetype == WorldRecipe.Archetype.SNOW:
		return height_at(dir) if ground_at(dir, 0.0) == &"ice" else -INF
	if sea_level == -INF:
		return -INF
	return sea_level if sea_level > height_at(dir) else -INF

## A snow world's lakes of their own, picked by seed (_place_snow_features):
## each {dir, radius, level}, its centre's unit direction, its radius and its
## ice's height over the world's radius, metres. Empty on any other world.
func lakes() -> Array:
	var out := []
	for i in _lake_dirs.size():
		out.append({&"dir": _lake_dirs[i], &"radius": _lake_radius[i], &"level": _lake_level[i]})
	return out

## A snow world's volcanoes, picked by seed: each {dir, radius, height, crater,
## depth}, metres (the crater's radius, and its depth under the rim). Empty on
## any other world.
func volcanoes() -> Array:
	var out := []
	for d in _volcano_dirs:
		out.append({&"dir": d, &"radius": SNOW_VOLCANO_RADIUS, &"height": SNOW_VOLCANO_HEIGHT,
			&"crater": SNOW_CRATER, &"depth": SNOW_CRATER_DEPTH})
	return out

## Picks a snow world's volcanoes and lakes from its seed, as the concept's
## place() does: the volcanoes first, on valley floors SNOW_VOLCANO_APART apart;
## then the lakes, each at its level from the ground round its rim with the
## lakes before it already in (they are too far apart to change it).
func _place_snow_features() -> void:
	var rng := WorldSeed.rng(recipe.seed, &"snow_features")
	var tries := 0
	while _volcano_dirs.size() < SNOW_VOLCANOES and tries < 4000:
		tries += 1
		var d := _direction(rng)
		if _snow_mask(d) > SNOW_VOLCANO_VALLEY or _metres_to_any(d, _volcano_dirs) < SNOW_VOLCANO_APART:
			continue
		_volcano_dirs.append(d)
		_volcano_cos.append(cos((SNOW_VOLCANO_RADIUS + SNOW_VOLCANO_DRY) / radius))
	tries = 0
	while _lake_dirs.size() < SNOW_LAKES and tries < 12000:
		tries += 1
		var d := _direction(rng)
		var r := lerpf(SNOW_LAKE_RADIUS.x, SNOW_LAKE_RADIUS.y, rng.randf())
		if _snow_mask(d) > SNOW_LAKE_VALLEY \
				or _metres_to_any(d, _volcano_dirs) < SNOW_VOLCANO_RADIUS + SNOW_LAKE_CLEAR \
				or _metres_to_any(d, _lake_dirs) < SNOW_LAKE_APART:
			continue
		var e1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var e2 := d.cross(e1)
		var low := _snow_height(d)
		var walled := false
		for i in SNOW_LAKE_RIM:
			var a := TAU * float(i) / float(SNOW_LAKE_RIM)
			var way := e1 * cos(a) + e2 * sin(a)
			var p := (d + way * (r / radius)).normalized()
			if _snow_mask(p) >= SNOW_STREAM_VALLEY.y \
					or _snow_mask((d + way * ((r + SNOW_LAKE_SHORE) / radius)).normalized()) >= SNOW_LAKE_GUARD:
				walled = true
				break
			low = minf(low, _snow_height(p))
		if walled:
			continue
		_lake_dirs.append(d)
		_lake_radius.append(r)
		_lake_level.append(low - SNOW_LAKE_BELOW)
		_lake_cos.append(cos((r + SNOW_LAKE_SHORE) / radius))

## Metres round the world from the unit direction `d` to the nearest of `dirs`
## (INF with none).
func _metres_to_any(d: Vector3, dirs: PackedVector3Array) -> float:
	var most := -1.0
	for o in dirs:
		most = maxf(most, d.dot(o))
	return INF if dirs.is_empty() else acos(clampf(most, -1.0, 1.0)) * radius

## The ranges' mask at the unit direction `d` (range_at).
func _snow_mask(d: Vector3) -> float:
	var warp := _snow_range_warp.get_noise_3dv(d * (radius / SNOW_RANGE_WARP_WAVE)) * (SNOW_RANGE_WARP / SNOW_RANGE_WAVE)
	var n := _snow_ranges.get_noise_3dv(d * (radius / SNOW_RANGE_WAVE) + Vector3(warp, -warp, warp))
	return 1.0 - smoothstep(0.0, SNOW_RANGE_WIDTH, absf(n))

## The ridge at the unit direction `d`: 1 - |n| of the peaks' noise, 1 along
## its crests. On a coarse chunk (`q`, its quads' metres) its finer octaves left
## out, and |n| its mean over a quad where n rises SNOW_PEAK_GRADIENT a metre:
## (n^2 + a^2) / 2a within a = SNOW_PEAK_GRADIENT q / 2 of the crest.
func _snow_ridge(d: Vector3, q: float) -> float:
	var at := d * (radius / SNOW_PEAK_WAVE)
	if q <= 0.0:
		return 1.0 - absf(_snow_peaks.get_noise_3dv(at))
	var n := _first_octaves(_snow_peaks, _snow_peaks_fewer,
		_octaves_kept(SNOW_PEAK_WAVE, SNOW_PEAK_OCTAVES, q, false), at)
	var a := SNOW_PEAK_GRADIENT * q * 0.5
	var x := absf(n)
	if x < a:
		x = (n * n + a * a) / (2.0 * a)
	return 1.0 - x

## How much of the relief a range may stand at the unit direction `d` (SNOW_VARY).
func _snow_vary_at(d: Vector3) -> float:
	return minf(SNOW_VARY.x + SNOW_VARY.y * _snow_vary.get_noise_3dv(d * (radius / SNOW_VARY_WAVE)), 1.0)

## A cone's height `u` of its radius from its centre, gullied by `ridge`: its
## crater a bowl inside its rim.
static func _cone(u: float, ridge: float) -> float:
	var rim := SNOW_CRATER / SNOW_VOLCANO_RADIUS
	var h := SNOW_VOLCANO_HEIGHT * pow(1.0 - maxf(u, rim), SNOW_VOLCANO_POWER) * (1.0 - SNOW_GULLIES + SNOW_GULLIES * ridge)
	if u < rim:
		var k := u / rim
		h -= SNOW_CRATER_DEPTH * (1.0 - k * k)
	return h

## A snow world's height at the unit direction `d` (the snow moon spec §7.1, the
## concept's ground()): its ranges over its rolling valley floors and their
## drifts; a volcano's cone where it stands higher; a stream's channel cut down
## to SNOW_WATER; a lake flat at its level. Sets _on_cone. On a coarse chunk
## (`q`, its quads' metres) each fine noise's finer octaves left out
## (_octaves_kept), the ridges' crease and a channel their means over the quad,
## and the drifts' cosine its mean across the waves (times sinc(PI q /
## SNOW_DRIFT_WAVE)), so they fade out without shimmer.
func _snow_height(d: Vector3, q := 0.0) -> float:
	var m := _snow_mask(d)
	var h := 0.0
	var ridge := -1.0
	if m > 0.0:
		ridge = _snow_ridge(d, q)
		h = _snow_relief * _snow_vary_at(d) * pow(m, SNOW_RISE) * (0.5 + 0.5 * ridge * ridge)
	var cone := -INF
	var dry := 1.0
	for i in _volcano_dirs.size():
		var c := d.dot(_volcano_dirs[i])
		if c < _volcano_cos[i]:
			continue
		var sd := acos(minf(c, 1.0)) * radius
		dry = minf(dry, smoothstep(SNOW_VOLCANO_RADIUS, SNOW_VOLCANO_RADIUS + SNOW_VOLCANO_DRY, sd))
		if sd < SNOW_VOLCANO_RADIUS:
			if ridge < 0.0:
				ridge = _snow_ridge(d, q)
			cone = maxf(cone, _cone(sd / SNOW_VOLCANO_RADIUS, ridge))
	_snow_stream(d, m, q, dry)
	if _stream_plain > 0.0:
		var at_hills := d * (radius / SNOW_HILL_WAVE)
		var at_hummocks := d * (radius / SNOW_HUMMOCK_WAVE)
		var hills: float
		var hummocks: float
		if q > 0.0:
			hills = _first_octaves(_snow_hills, _snow_hills_fewer,
				_octaves_kept(SNOW_HILL_WAVE, SNOW_HILL_OCTAVES, q, false), at_hills)
			hummocks = _first_octaves(_snow_hummocks, _snow_hummocks_fewer,
				_octaves_kept(SNOW_HUMMOCK_WAVE, SNOW_HUMMOCK_OCTAVES, q, false), at_hummocks)
		else:
			hills = _snow_hills.get_noise_3dv(at_hills)
			hummocks = _snow_hummocks.get_noise_3dv(at_hummocks)
		var low := (1.0 - m) * _stream_plain
		h += _stream_plain * SNOW_HUMMOCK * hummocks + low * SNOW_HILL * hills
		if low > 0.0:
			var wave := cos(TAU * _phase(d, d.dot(wind_axis)) * (DUNE_WAVE / SNOW_DRIFT_WAVE))
			if q > 0.0:
				var x := PI * q / SNOW_DRIFT_WAVE
				wave *= sin(x) / x
			h += low * SNOW_DRIFT_HEIGHT * 0.5 * (1.0 - wave)
	_on_cone = cone > h
	if _on_cone:
		h = cone
	elif _stream_carve > 0.0:
		h = lerpf(h, SNOW_WATER, _stream_carve)
	if m < SNOW_LAKE_GUARD:
		for i in _lake_dirs.size():
			var c := d.dot(_lake_dirs[i])
			if c < _lake_cos[i]:
				continue
			var sd := acos(minf(c, 1.0)) * radius
			h = lerpf(_lake_level[i], h, smoothstep(_lake_radius[i], _lake_radius[i] + SNOW_LAKE_SHORE, sd))
	h = clampf(h, lowest, highest)
	_snow_last_dir = d
	_snow_last_q = q
	_snow_last_forest = INF if _on_cone or _stream_carve > 0.0 else h
	return h

## The stream noise at the unit direction `d`, its domain warped: 0 along a
## stream's line. Every octave at every detail, so a stream's line never moves.
func _stream_noise(d: Vector3) -> float:
	var warp := _snow_stream_warp.get_noise_3dv(d * (radius / SNOW_STREAM_WARP_WAVE)) * (SNOW_STREAM_WARP / SNOW_STREAM_WAVE)
	return _snow_streams.get_noise_3dv(d * (radius / SNOW_STREAM_WAVE) + Vector3(warp, warp, -warp))

## A snow world's stream at the unit direction `d`, where the ranges' mask is
## `m` and `dry` is what a volcano leaves of it (the concept's river()): sets
## _stream_plain, _stream_carve and _stream_ice. A stream runs on the valley
## floors where its gate lets it; its channel and ice are measured in metres
## across its line, the noise over its rise along the ground there (two more
## samples, only near a line: SNOW_STREAM_STEEPEST). On a coarse chunk (`q`, its
## quads' metres) the carve is the channel's mean over the quad across the line
## (_channel_area) and the ice widens SNOW_ICE_WIDEN q either side.
func _snow_stream(d: Vector3, m: float, q: float, dry: float) -> void:
	_stream_carve = 0.0
	_stream_ice = false
	_stream_plain = 1.0
	if m >= SNOW_STREAM_VALLEY.y or dry <= 0.0:
		return
	var gate := smoothstep(SNOW_GATE.x, SNOW_GATE.y, _snow_gate.get_noise_3dv(d * (radius / SNOW_GATE_WAVE)))
	var s := (1.0 - smoothstep(SNOW_STREAM_VALLEY.x, SNOW_STREAM_VALLEY.y, m)) * gate
	if s <= 0.0:
		return
	var n := _stream_noise(d)
	_stream_plain = 1.0 - s * (1.0 - smoothstep(SNOW_PLAIN * 0.25, SNOW_PLAIN, absf(n) / SNOW_STREAM_GRADIENT))
	var on := smoothstep(SNOW_STREAM_ON.x, SNOW_STREAM_ON.y, s) * dry
	if on <= 0.0:
		return
	var spread := SNOW_ICE_WIDEN * q
	if absf(n) > (SNOW_STRING_HALF + SNOW_STRING_BANK + spread) * SNOW_STREAM_STEEPEST:
		return
	var wide := smoothstep(SNOW_STRING.x, SNOW_STRING.y, _snow_strings.get_noise_3dv(d * (radius / SNOW_STRING_WAVE)))
	var w := lerpf(SNOW_STREAM_HALF, SNOW_STRING_HALF, wide) * on
	var bank := lerpf(SNOW_STREAM_BANK, SNOW_STRING_BANK, wide)
	if absf(n) > (w + bank + spread) * SNOW_STREAM_STEEPEST:
		return
	var e1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := d.cross(e1)
	var step := SNOW_STREAM_STEP / radius
	var gx := _stream_noise((d + e1 * step).normalized()) - n
	var gy := _stream_noise((d + e2 * step).normalized()) - n
	var g := sqrt(gx * gx + gy * gy) / SNOW_STREAM_STEP
	var t := n / maxf(g, 1e-12)
	if q > 0.0:
		_stream_carve = on * (_channel_area(t + q * 0.5, w, bank) - _channel_area(t - q * 0.5, w, bank)) / q
		# Far off the line the noise flattens toward a swell and the noise over its
		# rise reads too far: a coarse chunk's ice, a quad or more wide, reads it at
		# no less than the median rise, so its line never breaks.
		_stream_ice = w > SNOW_ICE_LEAST and absf(n) / maxf(g, SNOW_STREAM_GRADIENT) < w + spread
	else:
		_stream_carve = on * (1.0 - smoothstep(w, w + bank, absf(t)))
		_stream_ice = w > SNOW_ICE_LEAST and absf(t) < w

## The area under a channel's cross-section (1 within `w` of its line, easing
## to 0 over `bank` past that, by a smoothstep) from its line to `t` metres
## across, signed as `t`: in closed form, so a coarse chunk takes its mean.
static func _channel_area(t: float, w: float, bank: float) -> float:
	var a := absf(t)
	var out := w + bank * 0.5
	if a <= w:
		out = a
	elif a < w + bank:
		var k := (a - w) / bank
		out = w + bank * (k - k * k * k + 0.5 * k * k * k * k)
	return out if t >= 0.0 else -out

## A snow world's grounds at the unit direction `d`, this steep (the concept's
## colourize()): rock over SNOW_ROCK_SLOPE alone, then a stamp's own ground;
## on a volcano's cone packed snow (ground_high) high and gentle, basalt on its
## slopes and snow on its gentlest foot; ice on a stream or a lake; on a chunk
## whose quads are FOREST_GROUND_QUAD or more, `forest` where a forest stands
## (_forest at its detail; nearer, the firs themselves are drawn); packed snow
## where a range stands over SNOW_PACKED; a drift's lee face (its falling half)
## dust where the drifts stand at least DUST_STAND of their height; and the rest
## snow (ground_low). On a coarse chunk (`q`, its quads' metres) the ice widens
## (_snow_stream), and no dust where the lee faces are narrower than BAND_QUADS
## quads. Only on a cone is the whole height worked out. With `woods` false, no
## forest (the ground a far chunk blends it into). Sets forest_may_cover.
func _snow_ground(d: Vector3, slope: float, q := 0.0, woods := true) -> StringName:
	forest_may_cover = false
	if slope > SNOW_ROCK_SLOPE:
		return &"rock"
	if not stamps.is_empty():
		var stamped := _stamp_ground(d)
		if stamped != &"":
			return stamped
	var m := _snow_mask(d)
	var dry := 1.0
	for i in _volcano_dirs.size():
		var c := d.dot(_volcano_dirs[i])
		if c < _volcano_cos[i]:
			continue
		var sd := acos(minf(c, 1.0)) * radius
		if sd < SNOW_VOLCANO_RADIUS:
			var h := _snow_height(d, q)
			if _on_cone:
				if h > SNOW_CONE_PACKED and slope < SNOW_CONE_PACKED_SLOPE:
					return &"ground_high"
				return &"basalt" if slope > SNOW_BASALT_SLOPE else &"ground_low"
		dry = minf(dry, smoothstep(SNOW_VOLCANO_RADIUS, SNOW_VOLCANO_RADIUS + SNOW_VOLCANO_DRY, sd))
	_snow_stream(d, m, q, dry)
	if _stream_ice:
		return &"ice"
	var spread := SNOW_ICE_WIDEN * q
	if m < SNOW_LAKE_GUARD:
		for i in _lake_dirs.size():
			var c := d.dot(_lake_dirs[i])
			if c < _lake_cos[i] and spread <= SNOW_LAKE_SHORE:
				continue
			if acos(minf(c, 1.0)) * radius < _lake_radius[i] + spread:
				return &"ice"
	# Where single trees are no longer drawn, the forest's own ground.
	forest_may_cover = true
	if woods and q >= FOREST_GROUND_QUAD and _forest_share(d, slope, q) > 0.5:
		return &"forest"
	# The range's height (_snow_height's) as far as it decides: a ridge stands
	# half to all of the rest.
	var stands := _snow_relief * pow(m, SNOW_RISE)
	if stands > SNOW_PACKED:
		stands *= _snow_vary_at(d)
		if stands * 0.5 > SNOW_PACKED:
			return &"ground_high"
		if stands > SNOW_PACKED:
			var ridge := _snow_ridge(d, q)
			if stands * (0.5 + 0.5 * ridge * ridge) > SNOW_PACKED:
				return &"ground_high"
	if q > 0.0 and SNOW_DRIFT_WAVE * 0.5 < SNOW_BAND_QUADS * q:
		return &"ground_low"
	if (1.0 - m) * _stream_plain >= DUST_STAND \
			and fposmod(_phase(d, d.dot(wind_axis)) * (DUNE_WAVE / SNOW_DRIFT_WAVE), 1.0) > 0.5:
		return &"dust"
	return &"ground_low"

## The ground's slope (radians from level) at the unit direction `d`, by
## differences a metre apart.
func _slope_at(d: Vector3) -> float:
	var e1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
	var e2 := d.cross(e1)
	var h := height_at(d)
	var gx := height_at(d + e1 / radius) - h
	var gy := height_at(d + e2 / radius) - h
	return atan(sqrt(gx * gx + gy * gy))

## Mesa: flat steps with steep risers.
func _terrace(h: float) -> float:
	var t := (h + 1.0) * 0.5 * TERRACES
	var step := floorf(t)
	var f := t - step
	var rise := 0.0 if f < TERRACE_FLAT else (f - TERRACE_FLAT) / (1.0 - TERRACE_FLAT)
	return (step + rise) / TERRACES * 2.0 - 1.0

## A desert's height at `d`, from the continents' noise there: dunes on the
## continent layer (flattened to DUNE_FLOOR), faded toward the mesas and the
## wind axis's poles; terraces above the mesa line; towers in the band below.
## The dune's stand (_dune_stand) is written out here rather than called: this
## runs per height, on the main thread too, and a GDScript call costs more than
## a noise lookup. The dune itself is _dune's, which the plan's dune seas share.
## Half today's relief throughout (_legacy_half), never a planned desert's. On a
## coarse chunk (`q`, its quads' metres) the dunes and the towers averaged
## (SHAPE_QUADS); the mesas' terraces as they are, their risers tens of metres wide.
func _desert_height(d: Vector3, continent: float, q := 0.0) -> float:
	var half := _legacy_half
	# _mesa_continent(d, continent), written out.
	var z := CONTINENT_SHARE * continent
	if z >= MESA_FROM - TOWER_BAND - MESA_HILLS:
		z += MESA_HILLS * _hills.get_noise_3dv(d * (radius / HILL_WAVE))
	var ground := half * DUNE_FLOOR * CONTINENT_SHARE * continent
	if z < MESA_FROM:
		# _dune_stand(a, z).
		var a := d.dot(wind_axis)
		var stand := 1.0
		if z > MESA_FROM - MESA_EDGE:
			stand = 1.0 - smoothstep(MESA_FROM - MESA_EDGE, MESA_FROM, z)
		var pole := absf(a)
		if pole > DUNE_POLE:
			stand *= 1.0 - smoothstep(DUNE_POLE, (1.0 + DUNE_POLE) * 0.5, pole)
		if stand > 0.0:
			ground += _dune(d, a, stand, q)
	else:
		# Terrace k + 1, rising from terrace k (or from the floor for the first).
		var t := (z - MESA_FROM) / MESA_STEP
		var k := mini(floori(t), TERRACES - 1)
		var top := half * (DUNE_FLOOR * MESA_FROM + MESA_RISE * (k + 1))
		var below := ground if k == 0 else top - half * MESA_RISE
		ground = lerpf(below, top, clampf((t - k) / (1.0 - MESA_FLAT), 0.0, 1.0))
	if z >= MESA_FROM - TOWER_BAND and z < MESA_FROM + MESA_STEP:
		var top := half * (DUNE_FLOOR * MESA_FROM + MESA_RISE)
		if top > ground:
			ground = lerpf(ground, top, _tower(d, z, q))
	return clampf(ground, -half, half)

## A dune's height over the ground it lies on at `d`, whose d . wind_axis is
## `a`, where it stands `stand` of its height: by its phase (_phase, written
## out here), its cross-section over that wave, and its swell along the crest.
## Today's desert (_desert_height) and the plan's dune seas (_planned_height)
## both lay it. On a coarse chunk (`q`, its quads' metres) the cross-section's
## mean over SHAPE_QUADS quads across the waves (_dune_mean).
func _dune(d: Vector3, a: float, stand: float, q := 0.0) -> float:
	# The phase, within one wave (_phase).
	var t := fposmod(-radius * acos(clampf(a, -1.0, 1.0)) / DUNE_WAVE
		+ DUNE_WARP * _wind.get_noise_3dv(d * (radius / DUNE_TURN)), 1.0)
	# The cross-section over one wave, t from 0 at a trough: rising gently over
	# 1 - DUNE_LEE to the crest, falling over DUNE_LEE; the crest rounded by a
	# parabola tangent to both slopes over DUNE_CREST_EASE either side, the
	# trough over DUNE_EASE. Never below 0.
	var p: float
	if q > 0.0:
		p = _dune_mean(t, SHAPE_QUADS * q / DUNE_WAVE)
	elif t < _CREST - DUNE_CREST_EASE:
		if t >= DUNE_EASE:
			p = t * _UP
		else:
			var e := t + DUNE_EASE
			p = _DOWN * t + (_UP - _DOWN) * e * e / (4.0 * DUNE_EASE)
	elif t <= _CREST + DUNE_CREST_EASE:
		var e := t - _CREST + DUNE_CREST_EASE
		p = 1.0 + _UP * (t - _CREST) + (_DOWN - _UP) * e * e / (4.0 * DUNE_CREST_EASE)
	elif t <= 1.0 - DUNE_EASE:
		p = (1.0 - t) / DUNE_LEE
	else:
		var x := t - 1.0
		var e := x + DUNE_EASE
		p = _DOWN * x + (_UP - _DOWN) * e * e / (4.0 * DUNE_EASE)
	var swell := clampf(_swell.get_noise_3dv(d * (radius / DUNE_SWELL)) + 0.5, 0.0, 1.0)
	return DUNE_HEIGHT * stand * p * (DUNE_LOW + (1.0 - DUNE_LOW) * swell)

## A dune's cross-section (_dune's, `t` waves on from a trough) averaged over
## `w` waves round `t`, by its area: its crest and trough round off over the
## window, and over a wave or more it is near the dune's mean height.
static func _dune_mean(t: float, w: float) -> float:
	var a := t - w * 0.5
	var b := t + w * 0.5
	var fa := floorf(a)
	var fb := floorf(b)
	return ((fb - fa) * _WAVE_AREA + _dune_part(b - fb) - _dune_part(a - fa)) / w

## The area under a dune's cross-section (_dune's) from a trough to `x` (0 to 1)
## waves on, piece by piece: the trough's parabola, the windward line, the
## crest's parabola, the lee line and the next trough's parabola.
static func _dune_part(x: float) -> float:
	if x < DUNE_EASE:
		return _trough_area(x) - _TROUGH_AT_0
	if x < _CREST - DUNE_CREST_EASE:
		return _AREA_TO_WINDWARD + _UP * (x * x - DUNE_EASE * DUNE_EASE) * 0.5
	if x <= _CREST + DUNE_CREST_EASE:
		var y := x - _CREST
		var e := y + DUNE_CREST_EASE
		return _AREA_TO_CREST + y + _UP * y * y * 0.5 \
			+ (_DOWN - _UP) * e * e * e / (12.0 * DUNE_CREST_EASE) - _CREST_AT_START
	if x <= 1.0 - DUNE_EASE:
		return _AREA_TO_LEE + (_LEE_RUN * _LEE_RUN - (1.0 - x) * (1.0 - x)) / (2.0 * DUNE_LEE)
	return _AREA_TO_TROUGH + _trough_area(x - 1.0) - _TROUGH_AT_START

## The area under a dune's trough's parabola (_dune's) to `x` waves from the
## trough's bottom (within DUNE_EASE either way), from where it is 0 at `x` 0
## less _TROUGH_AT_0.
static func _trough_area(x: float) -> float:
	var e := x + DUNE_EASE
	return _DOWN * x * x * 0.5 + (_UP - _DOWN) * e * e * e / (12.0 * DUNE_EASE)

## The mean over `w` of a stair at `t` (in steps; each step rises 1, its riser
## the first `rise` of it, a straight climb, then level), by its area
## (_stair_area); held level from `top` steps on, and level at 0 before 0.
static func _stair_mean(t: float, w: float, rise: float, top := INF) -> float:
	return (_held_stair_area(t + w * 0.5, rise, top) - _held_stair_area(t - w * 0.5, rise, top)) / w

## The area under _stair_mean's stair from 0 to `t`, held level before 0 and
## past `top`.
static func _held_stair_area(t: float, rise: float, top: float) -> float:
	if t <= 0.0:
		return 0.0
	if t <= top:
		return _stair_area(t, rise)
	return _stair_area(top, rise) + _stair(top, rise) * (t - top)

## The area under a stair (_stair_mean's) from 0 to `t` (0 or more).
static func _stair_area(t: float, rise: float) -> float:
	var k := floorf(t)
	var f := t - k
	var part := f * f / (2.0 * rise) if f < rise else f - rise * 0.5
	return k * (k - 1.0) * 0.5 + k * (1.0 - rise * 0.5) + k * f + part

## A stair's height (_stair_mean's) at `t` (0 or more).
static func _stair(t: float, rise: float) -> float:
	var k := floorf(t)
	return k + minf((t - k) / rise, 1.0)

## A canyon's stepped walls (PlanShapes.wall_rise) `past` metres past its floor's
## edge, as their mean over `w` metres there: a ramp of the steps' mean slope
## once `w` is a step's run or more, so no riser is point-sampled into teeth.
static func _wall_mean(past: float, w: float) -> float:
	return WorldPlan.CANYON_WALL_STEP * _stair_mean(past / _WALL_RUN, w / _WALL_RUN, _WALL_RISER)

## The last octave's unit (metres) of the mountains' and the foothills' noises:
## a quad keeps every octave (_octaves_kept), so _first_octaves gives the whole
## noise to the bit, unless its keep times its edge is more than this. _peak and
## _foothill ask the whole noise straight away then (Task 14: on the finer coarse
## chunks, where the mountains' four octaves are all kept, the calls cost more
## than the octaves they never leave out).
const _PEAK_LAST := MOUNTAIN_WAVE / float(1 << (MOUNTAIN_OCTAVES - 1))
const _FOOTHILL_LAST := FOOTHILL_WAVE / float(1 << (FOOTHILL_OCTAVES - 1))

## A noise's octaves a quad `q` metres across can show, of `octaves` whose
## first's unit is `unit` metres (OCTAVE_KEEP, or RIDGED_KEEP for a `ridged`
## noise): every octave whose unit is that many quads or more.
static func _octaves_kept(unit: float, octaves: int, q: float, ridged: bool) -> int:
	var least := q * (RIDGED_KEEP if ridged else OCTAVE_KEEP)
	var keep := 0
	while keep < octaves and unit >= least:
		keep += 1
		unit *= 0.5
	return keep

## `noise` at `p` with only its first `keep` octaves: from a noise like it with
## that many (in `fewer`, made the first time it is asked, this terrain's own,
## never shared across threads), scaled by their fractal bounding to the whole
## noise's, so those octaves match the whole noise's exactly; a ridged noise's
## left-out octaves leave their mean (RIDGED_MEAN), an fBm's nothing.
func _first_octaves(noise: FastNoiseLite, fewer: Array[FastNoiseLite], keep: int, p: Vector3) -> float:
	var all := noise.fractal_octaves
	if keep >= all:
		return noise.get_noise_3dv(p)
	# Twice the halving amplitudes left from `keep` and from `all` octaves on
	# (2 * 0.5^n, by shifts rather than pow: this runs per height); a fractal's
	# bounding for n octaves is 1 / (2 - 2 * 0.5^n).
	var from_keep := 2.0 / float(1 << keep)
	var from_all := 2.0 / float(1 << all)
	var out := 0.0
	if keep > 0:
		if fewer.size() < keep:
			fewer.resize(keep)
		if fewer[keep - 1] == null:
			var n := FastNoiseLite.new()
			n.seed = noise.seed
			n.noise_type = noise.noise_type
			n.frequency = noise.frequency
			n.fractal_type = noise.fractal_type
			n.fractal_octaves = keep
			fewer[keep - 1] = n
		# Its sum scaled by its bounding back up, and by the whole noise's down.
		out = fewer[keep - 1].get_noise_3dv(p) * (2.0 - from_keep) / (2.0 - from_all)
	if noise.fractal_type == FastNoiseLite.FRACTAL_RIDGED:
		out += RIDGED_MEAN * (from_keep - from_all) / (2.0 - from_all)
	return out

## A planned desert's ground at the unit direction `d`, as the plan lays it,
## kept discs aside: the plan's base (WorldPlan.S_BASE: the open roll, the
## sea's basin, the ranges' and plateaus' lift) with its land's detail, cut
## where a canyon's walls reach to the least of that and the canyon's floor and
## stepped walls (PlanShapes.wall_rise), which rise to meet the ground. At sea the base
## alone, the basin's shelf and deep floor; on plateau country its terraces
## (_terraces) and its top; on a range's mountains its ridged peaks; on open
## ground today's dunes on the dune seas (_plan_dunes, faded toward the wind
## axis's poles as today's are), the plains' roll, a range's fans at its foot
## and its foothills (S_FOOTHILL, _foothill), and a butte where one stands
## (_butte). Over a range's flanks, mountains
## and foot alike, its spurs stand on that (PlanShapes.spur_rise: the higher of
## the flank and each spur's ridge, falling at the flank's slope either side of
## its line). The map's land fields are sampled, and a spur, a butte or a canyon
## is asked only in a cell with one near. Written
## out in one function: this runs per height, and a GDScript call costs about
## what a noise lookup does. On a coarse chunk (`q`, its quads' metres) each at
## the detail a quad can show: the peaks' finer octaves left out, and the dunes,
## the terraces, a cliff's face, a spur, a butte and a canyon's walls averaged
## over SHAPE_QUADS quads (the detail by level note, above). With `sampled`
## (0 or more) _fields already hold `d`'s sample, as this takes it, and `d` falls
## in cell number `sampled` (_planned_ground's): it is not sampled again.
func _planned_height(d: Vector3, q := 0.0, sampled := -1) -> float:
	var f := _fields
	var cell := sampled if sampled >= 0 else _map.sample(d, f, WorldPlan.LAND_FIELDS, WorldPlan.S_FOOTHILL)
	var ground := f[WorldPlan.S_BASE]
	var shore := f[WorldPlan.S_SHORE]
	if shore > 0.0:
		var plateau := f[WorldPlan.S_PLATEAU]
		var mountain := f[WorldPlan.S_MOUNTAIN]
		if plateau >= 1.0:
			ground = f[WorldPlan.S_PLATEAU_TOP]
		elif plateau >= WorldPlan.PLATEAU_FROM:
			ground = _terraces(d, ground, f[WorldPlan.S_PLATEAU_TOP], plateau, q)
		elif mountain >= WorldPlan.MOUNTAINS_FROM:
			var spine := plan.shapes.ridge_m(d, PlanShapes.cell_key(cell))
			var rough := minf(MOUNTAIN_ROUGH * spine.y, MOUNTAIN_ROUGH_MOST) \
				* smoothstep(WorldPlan.MOUNTAINS_FROM, MOUNTAIN_FULL, mountain)
			if shore < MOUNTAIN_SHORE:
				rough *= smoothstep(0.0, MOUNTAIN_SHORE, shore)
			var crest := maxf(0.0, 1.0 - spine.x / SPINE_CREST)
			ground += rough * (SPINE_SHARE * crest + (1.0 - SPINE_SHARE) * _peak(d, q))
		else:
			var dunes := f[WorldPlan.S_DUNES]
			# How plain the ground is, for its roll.
			var plain := 1.0
			if dunes > WorldPlan.DUNES_FROM:
				var stand := _plan_dunes(f)
				if stand > 0.0:
					var a := d.dot(wind_axis)
					# pole_fade(a), written out.
					var pole := absf(a)
					if pole > DUNE_POLE:
						stand *= 1.0 - smoothstep(DUNE_POLE, (1.0 + DUNE_POLE) * 0.5, pole)
					if stand > 0.0:
						ground += _dune(d, a, stand, q)
				plain = 1.0 - smoothstep(WorldPlan.DUNES_FROM, WorldPlan.DUNES_FROM + WorldPlan.DUNES_EDGE, dunes)
			if shore < WorldPlan.BEACH_WIDTH:
				plain *= smoothstep(0.0, WorldPlan.BEACH_WIDTH, shore)
			if plateau > 0.0:
				plain *= 1.0 - smoothstep(0.0, WorldPlan.PLATEAU_FROM, plateau)
			if mountain > 0.0:
				plain *= 1.0 - smoothstep(0.0, WorldPlan.MOUNTAINS_FROM, mountain)
				var fan := smoothstep(0.0, FAN.x, mountain) * (1.0 - smoothstep(FAN.y, WorldPlan.MOUNTAINS_FROM, mountain))
				if shore < MOUNTAIN_SHORE:
					fan *= smoothstep(0.0, MOUNTAIN_SHORE, shore)
				if fan > 0.0:
					ground += FAN_RISE * fan * _peak(d, q)
			var hill := f[WorldPlan.S_FOOTHILL]
			if hill > 0.0:
				if mountain > FOOTHILL_FADE:
					hill *= 1.0 - smoothstep(FOOTHILL_FADE, WorldPlan.MOUNTAINS_FROM, mountain)
				if shore < WorldPlan.BEACH_WIDTH:
					hill *= smoothstep(0.0, WorldPlan.BEACH_WIDTH, shore)
				if plateau > 0.0:
					hill *= 1.0 - smoothstep(0.0, WorldPlan.PLATEAU_FROM, plateau)
				if hill > 0.0:
					ground += hill * _foothill(d, q)
			if plain > 0.0:
				ground += PLAINS_ROLL * plain * _roll.get_noise_3dv(d * (radius / PLAINS_ROLL_WAVE))
			if plateau > 0.0:
				# A tower on the edge band's outer half, rising to the first terrace.
				var tower := _tower_stand(d, q)
				if tower > 0.0:
					var top := f[WorldPlan.S_PLATEAU_TOP]
					var first := top - _FIRST_TERRACE * (top - f[WorldPlan.S_BASE]) / (1.0 - plateau)
					if first > ground:
						ground = lerpf(ground, first, tower * smoothstep(0.0, TOWER_EASE, plateau))
		if mountain > 0.0 and _near_kinds[cell] & _SPUR_NEAR != 0:
			ground += plan.shapes.spur_rise(d, cell, SHAPE_QUADS * q)
		if shore < CLIFF_LOOK and (mountain > 0.0 or plateau > 0.0):
			ground = _cliff(d, f, ground, q)
	var near := _near_kinds[cell]
	if near == 0:
		return ground
	if near & _BUTTE_NEAR != 0:
		ground = _butte(d, cell, f[WorldPlan.S_BASE], ground, q)
	if near & _CANYON_NEAR == 0:
		return ground
	var c := _canyon_parts(d, cell)
	if c.x == INF:
		return ground
	if q > 0.0:
		return minf(ground, c.z + _wall_mean(c.x - c.y, SHAPE_QUADS * q))
	return minf(ground, c.z + PlanShapes.wall_rise(c.x - c.y))

## plan.shapes.canyon_parts_at(d, cell), asked again only for a point or cell
## other than the last's: it is pure, so the same to the bit.
func _canyon_parts(d: Vector3, cell: int) -> Vector4:
	if d != _parts_dir or cell != _parts_cell:
		_parts = plan.shapes.canyon_parts_at(d, cell)
		_parts_dir = d
		_parts_cell = cell
	return _parts

## A planned desert's `ground` at the unit direction `d` in cell number `cell`,
## a butte's cell, whose base is `base`, with the butte there if one reaches
## (PlanShapes.butte_at; the wadis land spec §6, Checkpoint 1): the open ground's
## detail, its dunes and roll (all its ground over the base, since a butte's
## cells are open ground with no range's or plateau's weight, past the beach),
## banked down to the face's foot (WorldPlan.BUTTE_BANK), and the butte standing
## over that (PlanShapes.butte_rise): its flat top, its sheer face and its apron.
## The bank cuts the dunes no steeper than it climbs, and by the butte's reach it
## stands over the tallest; so the dunes run up to its foot, never over its top,
## and come back whole, never steeper than their own lee faces or the bank. Its
## top stands level on its middle's base; under its face and apron that base
## eases onto the ground round it, whole by the apron's end, so the butte hands
## the ground back with no step where the base rolls away from its middle's or a
## dune's trough dips under it. On a coarse chunk (`q`, its quads' metres) the
## butte's rise as its mean over SHAPE_QUADS quads across its face (_butte_mean):
## its sheer face a slope that wide.
func _butte(d: Vector3, cell: int, base: float, ground: float, q := 0.0) -> float:
	var b := plan.shapes.butte_at(d, cell)
	if b.x == INF:
		return ground
	ground = minf(ground, base + WorldPlan.BUTTE_BANK * maxf(b.x - b.y, 0.0))
	var foot := b.y + WorldPlan.BUTTE_APRON * b.w
	if b.x >= foot + SHAPE_QUADS * q * 0.5:
		return ground
	var under := lerpf(b.z - b.w, ground, smoothstep(0.0, foot, b.x))
	if q > 0.0:
		return maxf(ground, under + _butte_mean(b.x, b.y, b.w, SHAPE_QUADS * q))
	return maxf(ground, under + PlanShapes.butte_rise(b.x, b.y, b.w))

## A butte's rise (PlanShapes.butte_rise) `past` metres past its face's top edge,
## whose face runs `face` metres and which stands `height` tall, as its mean over
## `w` metres there, by its area (_butte_area).
static func _butte_mean(past: float, face: float, height: float, w: float) -> float:
	return (_butte_area(past + w * 0.5, face, height) - _butte_area(past - w * 0.5, face, height)) / w

## The area under a butte's rise (PlanShapes.butte_rise) from its face's top edge
## to `past` metres past it (less than 0 on its top): its top level at `height`,
## its face falling to WorldPlan.BUTTE_SKIRT of that over `face`, its apron a
## parabola down to nothing over WorldPlan.BUTTE_APRON of its height.
static func _butte_area(past: float, face: float, height: float) -> float:
	if past <= 0.0:
		return height * past
	var fall := 1.0 - WorldPlan.BUTTE_SKIRT
	if past <= face:
		return height * (past - fall * past * past / (2.0 * face))
	var apron := WorldPlan.BUTTE_APRON * height
	var left := maxf(1.0 - (past - face) / apron, 0.0)
	return height * (face - fall * face * 0.5) \
		+ WorldPlan.BUTTE_SKIRT * height * apron / 3.0 * (1.0 - left * left * left)

## A planned plateau's ground on its edge band's inner half, at the unit
## direction `d` whose base is `base`, whose region's top is `top` and whose
## S_PLATEAU is `plateau` (PLATEAU_FROM to under 1). Over the inner half the
## climb goes from 0 to 1 and the base climbs straight from the foot's level to
## the top; the terraces climb in steps as today's mesas do (a riser first, then
## the flat), by the climb pushed in (_terrace_climb). In front of the first
## riser, the foot's level and today's towers on it, rising to the first
## terrace. The climb still to come from `d`'s, over the base's rise still to
## come, is the climb's whole height (`span`). On a coarse chunk (`q`, its quads'
## metres) the steps averaged (_terraces_mean).
func _terraces(d: Vector3, base: float, top: float, plateau: float, q := 0.0) -> float:
	var u := (plateau - WorldPlan.PLATEAU_FROM) / (1.0 - WorldPlan.PLATEAU_FROM)
	var v := _terrace_climb(d, u)
	var t := v * TERRACES
	if q > 0.0:
		# The climb's height, held to the most any climb to this top can be (from the
		# world's lowest ground): as u nears 1 where a plateau stands whole to the
		# water, its base at the cliff's foot, (top - base) / (1 - u) runs away, and
		# a coarse quad's mean reaches down the whole of it (the final review's T1:
		# -6.9e8 m on WADIS). The finest ground is the top by then.
		return _terraces_mean(d, t, top, minf((top - base) / (1.0 - u), top - lowest), q)
	if t >= TERRACES - MESA_FLAT:
		return top
	var span := (top - base) / (1.0 - u)
	if v <= 0.0:
		var foot := top - span
		var stand := _tower_stand(d)
		if stand > 0.0:
			return lerpf(foot, foot + span / TERRACES, stand)
		return foot
	var k := floorf(t)
	return top - span * (1.0 - (k + minf((t - k) / (1.0 - MESA_FLAT), 1.0)) / TERRACES)

## A planned plateau's terraces (_terraces'), `t` steps up their climb, whose top
## is `top` and whose climb is `span` tall, as their mean over SHAPE_QUADS quads
## `q` metres across (the climb crossing the ground at about _terrace_rate steps a metre):
## the steps by their area (_stair_mean), held at the top past the last riser;
## in front of the first, the towers' mean (_tower_stand) on the foot's level.
func _terraces_mean(d: Vector3, t: float, top: float, span: float, q: float) -> float:
	var w := SHAPE_QUADS * q * _terrace_rate
	var rise := 1.0 - MESA_FLAT
	var last := TERRACES - 1.0 + rise
	if t - w * 0.5 >= last:
		return top
	var foot := top - span
	var h := foot + span * _stair_mean(t, w, rise, last) / TERRACES
	if t <= 0.0:
		var stand := _tower_stand(d, q)
		if stand > 0.0:
			h = maxf(h, lerpf(foot, foot + span / TERRACES, stand))
	return h

## Where a planned plateau's terraces are on their climb at the unit direction
## `d`, whose straight climb is `u` (0 to 1): `u` pushed in by up to
## TERRACE_WANDER of the climb still to come, so it is `u` at the top and at the
## foot's level nowhere outside the inner half; 0 or less in front of the first
## riser.
func _terrace_climb(d: Vector3, u: float) -> float:
	var wander := clampf((_wander.get_noise_3dv(d * (radius / TERRACE_WANDER_WAVE)) + 1.0) * 0.5, 0.0, 1.0)
	return u - TERRACE_WANDER * wander * (1.0 - u)

## A planned desert's foothills' share of how tall they may stand at the unit
## direction `d` (FOOTHILL_SWING), 0 to 1; on a coarse chunk (`q`, its quads'
## metres) with only the octaves a quad can show.
func _foothill(d: Vector3, q := 0.0) -> float:
	var p := d * (radius / FOOTHILL_WAVE)
	var n: float
	if q * OCTAVE_KEEP > _FOOTHILL_LAST:
		n = _first_octaves(_foothills, _foothills_fewer, _octaves_kept(FOOTHILL_WAVE, FOOTHILL_OCTAVES, q, false), p)
	else:
		n = _foothills.get_noise_3dv(p)
	return clampf(0.5 + FOOTHILL_SWING * n, 0.0, 1.0)

## The mountains' ridged noise at the unit direction `d`, cubed, 0 to 1: 1 on
## its ridges. On a coarse chunk (`q`, its quads' metres) with only the octaves a
## quad can show (_first_octaves).
func _peak(d: Vector3, q := 0.0) -> float:
	var n: float
	if q * RIDGED_KEEP > _PEAK_LAST:
		n = _first_octaves(_peaks, _peaks_fewer, _octaves_kept(MOUNTAIN_WAVE, MOUNTAIN_OCTAVES, q, true),
			d * (radius / MOUNTAIN_WAVE))
	else:
		n = _peaks.get_noise_3dv(d * (radius / MOUNTAIN_WAVE))
	var ridge := clampf((n + 1.0) * 0.5, 0.0, 1.0)
	return ridge * ridge * ridge

## A planned desert's `ground` at the unit direction `d`, on land within
## CLIFF_LOOK of the water where a range or a plateau may meet it, whose fields
## are `f` (a sample's): on a range's coast its base held to the water's edge
## (PlanMap.held), and where the coast is a cliff (_cliff_share) the face from
## the cliff line (_cliff_line) down over CLIFF_RUN to the beach at its foot
## (_beach). The line stands at least CLIFF_IN inland, so within CLIFF_IN less
## CLIFF_RUN of the water the beach is whole wherever the line stands, and the
## line (seven reads of the field a step) is not found there. On a coarse chunk
## (`q`, its quads' metres) the face runs SHAPE_QUADS quads, if that is more than
## CLIFF_RUN, centred where today's is (cut short at the bay's back, as no cliff
## stands inland of it): a slope that wide, never a sheer face sampled into slats.
func _cliff(d: Vector3, f: PackedFloat64Array, ground: float, q := 0.0) -> float:
	var share := smoothstep(0.0, CLIFF_FADE, f[WorldPlan.S_PLATEAU])
	if f[WorldPlan.S_MOUNTAIN] > 0.0:
		var held := smoothstep(0.0, CLIFF_FADE, _map.held(WorldPlan.S_MOUNTAIN, WorldPlan.S_SHORE, d))
		if held > 0.0:
			ground += held * (_map.held(WorldPlan.S_BASE, WorldPlan.S_SHORE, d) - f[WorldPlan.S_BASE])
		share = maxf(share, held)
	var shore := f[WorldPlan.S_SHORE]
	var run := SHAPE_QUADS * q
	if run > CLIFF_RUN:
		# The face run over SHAPE_QUADS quads, reaching half the difference past
		# today's either way, but never inland of the bay's back: the plan's
		# bounds hold the beach's low ground only within the bay depth
		# (PlanBounds), so there the face is shorter, from its own foot.
		var reach := 0.5 * (run - CLIFF_RUN)
		if shore >= _bay_depth or share <= 0.0:
			return ground
		if shore <= CLIFF_IN - CLIFF_RUN - reach:
			return lerpf(ground, _beach(shore), share)
		var line := _cliff_line(d)
		var top := minf(line + reach, _bay_depth)
		if shore >= top:
			return ground
		return lerpf(ground, _beach(shore), share * minf((top - shore) / (top - (line + reach - run)), 1.0))
	if shore >= _bay_depth or share <= 0.0:
		return ground
	if shore <= CLIFF_IN - CLIFF_RUN:
		return lerpf(ground, _beach(shore), share)
	var line := _cliff_line(d)
	if shore >= line:
		return ground
	return lerpf(ground, _beach(shore), share * minf((line - shore) / CLIFF_RUN, 1.0))

## Where a sea cliff's line stands at the unit direction `d`: metres of S_SHORE
## inland of the water's edge, CLIFF_IN at a headland to CLIFF_BAY at the back of
## a bay, by the bays' noise (CLIFF_WAVE, BAY_NOISE) read at the water's edge `d`
## faces (_shore_point): so where the coast runs straight the line moves only
## along it, never inland, and the way up from the water crosses it once.
func _cliff_line(d: Vector3) -> float:
	var edge := _shore_point(d)
	var bay := smoothstep(BAY_NOISE.x, BAY_NOISE.y, absf(_bays.get_noise_3dv(edge * (radius / CLIFF_WAVE))))
	return CLIFF_IN + (_bay_depth - CLIFF_IN) * bay

## How far inland of the water's edge (metres of S_SHORE) the back of a bay
## stands on a planned desert of `p_radius`: CLIFF_BAY, or on a world whose plan's
## cells are small BAY_CELL of a cell's edge (CubeSphere.edge_m at
## PlanMap.PLAN_DEPTH) and never under CLIFF_IN.
static func bay_depth(p_radius: float) -> float:
	return clampf(BAY_CELL * CubeSphere.edge_m(p_radius, PlanMap.PLAN_DEPTH), CLIFF_IN, CLIFF_BAY)

## The point of the water's edge a planned desert's unit direction `d` faces: `d`
## moved down the shore's field (S_SHORE) by its metres over the field's fall,
## SHORE_STEPS Newton steps to S_SHORE 0. The fall is by central differences
## SHORE_PROBE metres either way along the three axes, so it turns smoothly
## everywhere, over the shore's cell edges and the cube's face edges alike, and
## with it the point and the line; and on a cell's product by a convex corner
## it is near exact, where differences one way are not, and fold the cliff.
## Each step reads the field seven times: the steps are most of a cliff coast's
## height (about 20 µs each).
func _shore_point(d: Vector3) -> Vector3:
	var h := SHORE_PROBE / radius
	var x := Vector3(h, 0.0, 0.0)
	var y := Vector3(0.0, h, 0.0)
	var z := Vector3(0.0, 0.0, h)
	for step in SHORE_STEPS:
		var rise := Vector3(
			_map.at(WorldPlan.S_SHORE, d + x) - _map.at(WorldPlan.S_SHORE, d - x),
			_map.at(WorldPlan.S_SHORE, d + y) - _map.at(WorldPlan.S_SHORE, d - y),
			_map.at(WorldPlan.S_SHORE, d + z) - _map.at(WorldPlan.S_SHORE, d - z)) / (2.0 * SHORE_PROBE)
		rise -= d * rise.dot(d)
		var shore := _map.at(WorldPlan.S_SHORE, d)
		d = (d - rise * (shore / (maxf(rise.length_squared(), SHORE_FLAT) * radius))).normalized()
	return d

## The height of the beach under a sea cliff `shore` metres (S_SHORE) inland of
## the water's edge: rising from sea level BAY_RISE over BAY_SHORE, then level.
func _beach(shore: float) -> float:
	return sea_level + BAY_RISE * smoothstep(0.0, BAY_SHORE, shore)

## How much of a cliff a planned desert's coast is at the unit direction `d`,
## whose fields are `f` (a sample's): 1 where a range's weight (held to the
## water) or a plateau's is CLIFF_FADE or more, 0 where there is none (_cliff).
func _cliff_share(d: Vector3, f: PackedFloat64Array) -> float:
	var share := smoothstep(0.0, CLIFF_FADE, f[WorldPlan.S_PLATEAU])
	if f[WorldPlan.S_MOUNTAIN] > 0.0:
		share = maxf(share, smoothstep(0.0, CLIFF_FADE, _map.held(WorldPlan.S_MOUNTAIN, WorldPlan.S_SHORE, d)))
	return share

## Whether a planned desert's boulders gather at the unit direction `d`: at a
## range's foot (MOUNTAIN_TALUS), at a plateau's, its edge band's outer half and
## the foot's level in front of its first riser, off the towers on both, and at a
## butte's, from its face's foot WorldPlan.BUTTE_TALUS of its height out. Never at
## sea.
func _planned_talus(d: Vector3) -> bool:
	var f := _fields
	var cell := _map.sample(d, f, WorldPlan.LAND_FIELDS)
	if f[WorldPlan.S_SHORE] <= 0.0:
		return false
	if _near_kinds[cell] & _BUTTE_NEAR != 0:
		var b := plan.shapes.butte_at(d, cell)
		if b.x < INF:
			return b.x > b.y and b.x <= b.y + WorldPlan.BUTTE_TALUS * b.w
	var mountain := f[WorldPlan.S_MOUNTAIN]
	if mountain >= MOUNTAIN_TALUS.x and mountain < MOUNTAIN_TALUS.y:
		return true
	var plateau := f[WorldPlan.S_PLATEAU]
	if plateau <= 0.0 or plateau >= 1.0:
		return false
	if plateau < WorldPlan.PLATEAU_FROM:
		return _tower_stand(d) == 0.0
	var u := (plateau - WorldPlan.PLATEAU_FROM) / (1.0 - WorldPlan.PLATEAU_FROM)
	return _terrace_climb(d, u) <= 0.0 and _tower_stand(d) == 0.0

## A planned desert's kept discs' weight at the unit direction `d`
## (WorldPlan.keep_weight), by one dot where no disc reaches.
func _kept(d: Vector3) -> float:
	if d.dot(_keeps_centre) < _keeps_cos:
		return 0.0
	return plan.keep_weight(d)

## A kept disc's ground before any stamp at `dir` (`d`, it made unit): today's
## desert, or where a tweak changed the radius the rolled world's (`_ground`) at
## the same metres off.
func _kept_height(dir: Vector3, d: Vector3, q: float) -> float:
	if _ground != null:
		return _ground.base_height_at(ground_dir(dir), q)
	return _desert_height(d, _continents.get_noise_3dv(d * CONTINENT_SCALE), q)

## The direction on the world as the seed rolled its size (ground_radius) the same
## metres east and north of the nearest kept disc's place as `dir` (of any length)
## is on this one: where a kept disc reads its ground (`_ground`). `dir` itself
## where the radius is the rolled one, or the world keeps nothing. metres_off
## and then dir_off, written out (the same arithmetic, to the bit): every height
## in a kept disc reads it, and the two calls and the array between them cost a
## third of such a read (Task 14).
func ground_dir(dir: Vector3) -> Vector3:
	if _ground == null:
		return dir
	var k := 0
	var best := -INF
	for n in _keep_places.size():
		var dot := dir.dot(_keep_places[n])
		if dot > best:
			best = dot
			k = n
	var f := _keep_frames[k]
	var up := dir.x * f[0] + dir.y * f[1] + dir.z * f[2]
	var east := dir.x * f[3] + dir.y * f[4] + dir.z * f[5]
	var north := dir.x * f[6] + dir.y * f[7] + dir.z * f[8]
	var across := sqrt(east * east + north * north)
	if across == 0.0:
		return Vector3(f[0], f[1], f[2])
	var metres := atan2(across, up) * radius
	east = metres * east / across
	north = metres * north / across
	metres = sqrt(east * east + north * north)
	if metres == 0.0:
		return Vector3(f[0], f[1], f[2])
	var c := cos(metres / ground_radius)
	var s := sin(metres / ground_radius) / metres
	return Vector3(f[0] * c + (f[3] * east + f[6] * north) * s,
		f[1] * c + (f[4] * east + f[7] * north) * s,
		f[2] * c + (f[5] * east + f[8] * north) * s)

## A kept disc's frame, from its place's (SystemDesign.frame_at, heading 0): its
## up, east and north, each made exactly square to the others in 64-bit floats, nine
## numbers in that order. metres_off and dir_off work in it, so each undoes the
## other to 64-bit rounding, never a 32-bit vector's.
static func kept_frame(frame: Basis) -> PackedFloat64Array:
	var ux := float(frame.y.x)
	var uy := float(frame.y.y)
	var uz := float(frame.y.z)
	var l := sqrt(ux * ux + uy * uy + uz * uz)
	ux /= l
	uy /= l
	uz /= l
	var ex := float(frame.x.x)
	var ey := float(frame.x.y)
	var ez := float(frame.x.z)
	var along := ex * ux + ey * uy + ez * uz
	ex -= along * ux
	ey -= along * uy
	ez -= along * uz
	l = sqrt(ex * ex + ey * ey + ez * ez)
	ex /= l
	ey /= l
	ez /= l
	# frame_at's east is north x up, so north is up x east.
	return PackedFloat64Array([ux, uy, uz, ex, ey, ez,
		uy * ez - uz * ey, uz * ex - ux * ez, ux * ey - uy * ex])

## The metres [east, north] of a kept disc's place (`f`, kept_frame) that the
## direction `d` (of any length) lies on a world of `r`, along the great circle
## from the place: dir_off's inverse.
static func metres_off(d: Vector3, f: PackedFloat64Array, r: float) -> PackedFloat64Array:
	var up := d.x * f[0] + d.y * f[1] + d.z * f[2]
	var east := d.x * f[3] + d.y * f[4] + d.z * f[5]
	var north := d.x * f[6] + d.y * f[7] + d.z * f[8]
	var across := sqrt(east * east + north * north)
	if across == 0.0:
		return PackedFloat64Array([0.0, 0.0])
	var metres := atan2(across, up) * r
	return PackedFloat64Array([metres * east / across, metres * north / across])

## The unit direction `east`, `north` metres from a kept disc's place (`f`,
## kept_frame) on a world of `r`, along the great circle: PlaceDesign.local_dir's
## point, worked out in 64-bit floats.
static func dir_off(east: float, north: float, f: PackedFloat64Array, r: float) -> Vector3:
	var metres := sqrt(east * east + north * north)
	if metres == 0.0:
		return Vector3(f[0], f[1], f[2])
	var c := cos(metres / r)
	var s := sin(metres / r) / metres
	return Vector3(f[0] * c + (f[3] * east + f[6] * north) * s,
		f[1] * c + (f[4] * east + f[7] * north) * s,
		f[2] * c + (f[5] * east + f[8] * north) * s)

## How much of today's dunes stand on the plan's ground, from its fields `f`
## (a sample's). None stand on the gravel plains (S_DUNES at DUNES_FROM or
## under). They rise over a dune sea's edge, WorldPlan.DUNES_EDGE of S_DUNES
## past DUNES_FROM, and stand whole across the rest of it, as today's open
## dunes do. They stand only on open ground, fading out down a beach to the
## water and up onto a range's or a plateau's land, so no dune lies under the
## sea or on a peak and none ends in a step.
func _plan_dunes(f: PackedFloat64Array) -> float:
	var dunes := f[WorldPlan.S_DUNES]
	if dunes <= WorldPlan.DUNES_FROM or f[WorldPlan.S_SHORE] <= 0.0:
		return 0.0
	return smoothstep(WorldPlan.DUNES_FROM, WorldPlan.DUNES_FROM + WorldPlan.DUNES_EDGE, dunes) \
		* smoothstep(0.0, WorldPlan.BEACH_WIDTH, f[WorldPlan.S_SHORE]) \
		* (1.0 - smoothstep(0.0, WorldPlan.MOUNTAINS_FROM, f[WorldPlan.S_MOUNTAIN])) \
		* (1.0 - smoothstep(0.0, WorldPlan.PLATEAU_FROM, f[WorldPlan.S_PLATEAU]))

## A planned desert's colours at the unit direction `d` as the plan lays them,
## where its kept discs weigh half or less (steep ground is rock before this is
## asked), the plan's fields sampled into `out` (S_SIZE long, the caller's own):
## a canyon's floor ground_low and, where its walls are the ground, their risers
## rock and ledges ground_high; a cliff's face rock (CLIFF_IN, CLIFF_RUN); a
## plateau's as _terrace_ground has it, and the towers on its edge band's outer
## half rock; wet sand (damp) along the sea's waterline (DAMP_BAND); a butte's top
## ground_high and its face rock; a standing dune's lee face, crest to trough,
## dust, as today's (DUST_STAND), where the dunes stand (_butte clears them by a
## butte's foot); the rest, a range's mountains too, ground_low, so the colour
## changes only where the ground folds or past ROCK_SLOPE. On a coarse chunk
## (`q`, its quads' metres, where the chunk draws the ground `drawn` metres above
## radius if given) at its detail (_planned_height's), and leaving out bands
## narrower than BAND_QUADS quads: a canyon's walls all rock, a cliff's face, a
## terrace's riser and a butte's face to the ground round them, the lee faces'
## dust to the sand. Its fields are sampled into _fields, as _planned_height's
## are, so the heights it asks for read them there (its `sampled`).
func _planned_ground(d: Vector3, q := 0.0, drawn := NAN) -> StringName:
	var out := _fields
	var cell := _map.sample(d, out, WorldPlan.LAND_FIELDS, WorldPlan.S_FOOTHILL)
	# The ground's height (_planned_height), once it has been worked out.
	var height := NAN if q <= 0.0 else drawn
	if _near_kinds[cell] & _CANYON_NEAR != 0:
		var c := _canyon_parts(d, cell)
		if c.x < INF:
			var past := c.x - c.y
			if past <= 0.0:
				# The floor, or by a mouth the beach where it lies lower.
				var floor_h := c.z
				if floor_h - sea_level <= DAMP_LOOK:
					floor_h = _planned_height(d, 0.0, cell) if is_nan(height) else height
				if _damp(floor_h):
					return &"damp"
				# Green, but for a strip of sand at the walls' foot (left out
				# where a coarse chunk's quads could not show it).
				if past > -CANYON_FLOOR_SAND and (q <= 0.0 or CANYON_FLOOR_SAND >= BAND_QUADS * q):
					return &"ground_low"
				return CANYON_GREEN
			# The walls are the ground where the ground is their cut, the
			# least of it and the land's.
			if q > 0.0:
				if _planned_height(d, q, cell) == c.z + _wall_mean(past, SHAPE_QUADS * q):
					if _WALL_RUN * minf(_WALL_RISER, WorldPlan.CANYON_WALL_LEDGE) < BAND_QUADS * q:
						return &"rock"
					var at := past / _WALL_RUN
					return &"rock" if at - floorf(at) < _WALL_RISER else &"ground_high"
			else:
				var cut := c.z + PlanShapes.wall_rise(past)
				height = _planned_height(d, 0.0, cell)
				if height == cut:
					var step := past / (WorldPlan.CANYON_WALL_STEP * WorldPlan.CANYON_WALL_RUN)
					return &"rock" if step - floorf(step) < 1.0 - WorldPlan.CANYON_WALL_LEDGE else &"ground_high"
	var plateau := out[WorldPlan.S_PLATEAU]
	var shore := out[WorldPlan.S_SHORE]
	if shore > 0.0:
		# Seaward of a cliff's line, its face and the beach at its foot.
		var under := false
		if shore < _bay_depth and (plateau > 0.0 or out[WorldPlan.S_MOUNTAIN] > 0.0):
			var share := _cliff_share(d, out)
			if share > 0.0:
				# Nearer the water than any line's face, under it wherever it stands.
				var line := CLIFF_IN if shore < CLIFF_IN - CLIFF_RUN else _cliff_line(d)
				under = shore < line
				if under and share >= 0.5:
					if shore >= line - CLIFF_RUN and (q <= 0.0 or CLIFF_RUN >= BAND_QUADS * q):
						return &"rock"
					if is_nan(height):
						height = _planned_height(d, q, cell)
					return &"damp" if _damp(height) else &"ground_low"
		if not under and plateau >= WorldPlan.PLATEAU_FROM:
			return _terrace_ground(d, plateau, q)
		if plateau > 0.0 and plateau < WorldPlan.PLATEAU_FROM and _tower_stand(d, q) > 0.0:
			return &"rock"
	if sea_level > -INF and absf(out[WorldPlan.S_BASE] - sea_level) <= DAMP_LOOK:
		if is_nan(height):
			height = _planned_height(d, q, cell)
		if _damp(height):
			return &"damp"
	var stand := _plan_dunes(out)
	if _near_kinds[cell] & _BUTTE_NEAR != 0:
		var b := plan.shapes.butte_at(d, cell)
		if b.x < INF:
			if b.x <= 0.0:
				return &"ground_high"
			if b.x < b.y and (q <= 0.0 or b.y >= BAND_QUADS * q):
				return &"rock"
			stand *= smoothstep(b.y, b.y + WorldPlan.BUTTE_SAND, b.x)
	if stand < DUST_STAND or (q > 0.0 and _DUST_RUN < BAND_QUADS * q):
		return &"ground_low"
	var a := d.dot(wind_axis)
	if stand * pole_fade(a) >= DUST_STAND and fposmod(_phase(d, a), 1.0) > _CREST:
		return &"dust"
	return &"ground_low"

## A planned plateau's colours at the unit direction `d` whose S_PLATEAU is
## `plateau` (PLATEAU_FROM or more), as _terraces lays it: its risers and towers
## rock, its terraces and top ground_high, the foot's level in front of the
## first riser ground_low. On a coarse chunk (`q`, its quads' metres) a riser
## narrower than BAND_QUADS quads goes to the terraces' ground_high.
func _terrace_ground(d: Vector3, plateau: float, q := 0.0) -> StringName:
	if plateau >= 1.0:
		return &"ground_high"
	var u := (plateau - WorldPlan.PLATEAU_FROM) / (1.0 - WorldPlan.PLATEAU_FROM)
	var t := _terrace_climb(d, u) * TERRACES
	if t <= 0.0:
		return &"rock" if _tower_stand(d, q) > 0.0 else &"ground_low"
	if t < TERRACES - MESA_FLAT and t - floorf(t) < 1.0 - MESA_FLAT \
			and (q <= 0.0 or (1.0 - MESA_FLAT) / _terrace_rate >= BAND_QUADS * q):
		return &"rock"
	return &"ground_high"

## Whether ground `height` metres above radius is in the damp band along a
## planned desert's waterline (DAMP_BAND).
func _damp(height: float) -> bool:
	return height >= sea_level - DAMP_BAND.x and height <= sea_level + DAMP_BAND.y

## How much of its height a dune stands at a point whose d . wind_axis is `a`
## and whose continent layer is `z`: 1 on the open dunes, fading to 0 toward
## the mesas and the wind axis's poles (_desert_height writes it out).
static func _dune_stand(a: float, z: float) -> float:
	var stand := 1.0
	if z > MESA_FROM - MESA_EDGE:
		stand = 1.0 - smoothstep(MESA_FROM - MESA_EDGE, MESA_FROM, z)
	if absf(a) > DUNE_POLE:
		stand *= pole_fade(a)
	return stand

## How much of the dunes stands, and of the sand blows (BlowingSand), at a
## point whose d . wind_axis is `a`: 1 up to DUNE_POLE, fading to 0 halfway on
## to the pole, where the ridges would close into rings and the wind's way
## spins round the pole.
static func pole_fade(a: float) -> float:
	var pole := absf(a)
	if pole <= DUNE_POLE:
		return 1.0
	return 1.0 - smoothstep(DUNE_POLE, (1.0 + DUNE_POLE) * 0.5, pole)

## The dune phase (see _phase) at `dir`, which need not be unit length.
func _phase_of(dir: Vector3) -> float:
	var d := dir.normalized()
	return _phase(d, d.dot(wind_axis))

## Where the unit direction `d` (whose d . wind_axis is `a`, which the caller
## has already) lies in the dune waves, in waves: its distance round the world
## from the wind axis's pole, in DUNE_WAVEs, so the crests are level lines of
## d . wind_axis a true DUNE_WAVE apart at every latitude; growing toward the
## pole, the way the wind blows; warped by up to DUNE_WARP waves so they turn
## across the world. The warp's slope stays well under one wave per DUNE_WAVE,
## so the ridges never fold back. The dunes' heights (written out there),
## their colours and wind_at all use it.
func _phase(d: Vector3, a: float) -> float:
	return -radius * acos(clampf(a, -1.0, 1.0)) / DUNE_WAVE \
		+ DUNE_WARP * _wind.get_noise_3dv(d * (radius / DUNE_TURN))

## How much of a tower stands at `d`, whose continent layer is `z`: 1 on its
## top, 0 off it. Towers stand in the band below the mesa line and merge into
## the first terrace above it, shorter toward the band's floor. On a coarse chunk
## (`q`, its quads' metres) about its mean (_tower_stand).
func _tower(d: Vector3, z: float, q := 0.0) -> float:
	var floor_z := MESA_FROM - TOWER_BAND
	if z < floor_z or z >= MESA_FROM + MESA_STEP:
		return 0.0
	return _tower_stand(d, q) * smoothstep(floor_z, floor_z + TOWER_BAND * 0.25, z)

## How much of a tower stands at the unit direction `d` by its cells alone,
## wherever it may stand: 1 on its top, 0 off it. Today's towers (_tower) and
## a planned plateau's (_terraces) both stand on it. The cells are laid out
## flat on each cube face in equal angles, so the towers keep their size, and a
## face is a whole number of cells across: every tower lies inside its own cell
## (TOWER_JITTER), and so inside its face, and none is cut. (The face is worked
## out here rather than through CubeSphere: this runs per height.) On a coarse
## chunk (`q`, its quads' metres) about its mean: its flank run over SHAPE_QUADS
## quads, or its own if that is more, centred on its own, and a tower narrower
## than a quad standing only its share of it.
func _tower_stand(d: Vector3, q := 0.0) -> float:
	# The cube face `d` lies on, and its two angles across that face.
	var a := d.abs()
	var face := 0.0
	var x: float
	var y: float
	if a.x >= a.y and a.x >= a.z:
		face = 0.0 if d.x > 0.0 else 1.0
		x = atan(d.y / a.x)
		y = atan(d.z / a.x)
	elif a.y >= a.z:
		face = 2.0 if d.y > 0.0 else 3.0
		x = atan(d.x / a.y)
		y = atan(d.z / a.y)
	else:
		face = 4.0 if d.z > 0.0 else 5.0
		x = atan(d.x / a.z)
		y = atan(d.y / a.z)
	x = x * _tower_scale + face * TOWER_FACE_CELLS
	y *= _tower_scale
	var cell := (_tower_cell.get_noise_2d(x, y) + 1.0) * 0.5
	if cell >= TOWER_SHARE:
		return 0.0
	var r := lerpf(TOWER_RADIUS.x, TOWER_RADIUS.y, cell / TOWER_SHARE)
	var gap := (_tower_gap.get_noise_2d(x, y) + 1.0) * radius / _tower_scale
	if q > 0.0:
		var mid := r * (1.0 + TOWER_FOOT) * 0.5
		var run := maxf(r * (TOWER_FOOT - 1.0), SHAPE_QUADS * q)
		return clampf((mid + run * 0.5 - gap) / run, 0.0, 1.0) * minf(1.0, PI * mid * mid / (q * q))
	return clampf((r * TOWER_FOOT - gap) / (r * (TOWER_FOOT - 1.0)), 0.0, 1.0)

## A desert's colours: mesa tops ground_high, their risers and the towers
## rock, a standing dune's lee face (crest to trough) dust, the rest of the
## sand ground_low. Steep ground is rock before this is asked. On a coarse chunk
## (`q`, its quads' metres) the towers averaged (_tower), and
## no dust where the lee faces are narrower than BAND_QUADS quads.
func _desert_ground(d: Vector3, q := 0.0) -> StringName:
	var z := _mesa_continent(d, _continents.get_noise_3dv(d * CONTINENT_SCALE))
	if z >= MESA_FROM:
		var t := (z - MESA_FROM) / MESA_STEP
		if t < TERRACES and fposmod(t, 1.0) < 1.0 - MESA_FLAT:
			return &"rock"
		return &"ground_high"
	if z >= MESA_FROM - TOWER_BAND and _tower(d, z, q) > 0.0:
		return &"rock"
	if q > 0.0 and _DUST_RUN < BAND_QUADS * q:
		return &"ground_low"
	var a := d.dot(wind_axis)
	if _dune_stand(a, z) >= DUST_STAND and fposmod(_phase(d, a), 1.0) > _CREST:
		return &"dust"
	return &"ground_low"

func _simplex(concern: StringName, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = WorldSeed.noise_seed(WorldSeed.sub(recipe.seed, concern))
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 1.0
	n.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	n.fractal_octaves = octaves
	return n

func _cells(returns: FastNoiseLite.CellularReturnType) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = WorldSeed.noise_seed(WorldSeed.sub(recipe.seed, &"towers"))
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	n.cellular_return_type = returns
	n.cellular_jitter = TOWER_JITTER
	n.frequency = 1.0
	n.fractal_type = FastNoiseLite.FRACTAL_NONE
	return n

## Every crater's bowl and rim at `d`.
func _crater(d: Vector3) -> float:
	var out := 0.0
	for c: Array in craters:
		var t := d.angle_to(c[0]) / float(c[1])
		if t >= 1.0:
			continue
		if t < CRATER_FLOOR:
			var k := t / CRATER_FLOOR
			out -= CRATER_DEPTH * (1.0 - k * k)
		else:
			out += CRATER_RIM * sin(PI * (t - CRATER_FLOOR) / (1.0 - CRATER_FLOOR))
	return out

static func _direction(rng: RandomNumberGenerator) -> Vector3:
	while true:
		var v := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
		if v.length() > 0.2 and v.length() <= 1.0:
			return v.normalized()
	return Vector3.UP
