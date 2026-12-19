# Kindl's wildlife: deer and edelweiss (design)

Status: built on branch `claude/kindl-wildlife-5f22a2`, colours and the look awaiting the owner's word on the
in-game renders. Written 2026-12-14. Follows `designing-an-npc` and `building-an-npc`.

## 1. What the owner decided (2026-12-13)

- **Deer** are spawned throughout **all** of Kindl's forests and can be **hunted generally, at any time**.
  They are wary: they flee, and the player's existing weapons (the plasma pistol, 10 hp a bolt) kill them.
  A dead deer leaves **venison** (`data/items/venison.tres`, already in the game: Kerzental's Sepp and
  Korbinian take it, and it wins the village back after hostility, see the villagers' offerings).
- **Edelweiss** grows **near the mountain tops** and **grows back** ("something to keep doing"). It is
  `data/items/edelweiss.tres` (Marlene and Pfarrer Anselm take it).
- The look: **B, smooth and lifelike** (the owner chose it from concept stills, A faceted against B smooth).
  This is Kindl's middle look (`docs/design/worlds/kindl.md`), the same as the Kerzental people.

## 2. The model (CC0, downloaded with the owner's yes)

OpenGameArt, "Old Deer Male" (a stag) and "Deer Female" (a doe) by CDmir, **CC0**: 31-bone IK rig,
~3.3k and ~4.7k triangles, clips Idle, LookAround, Eat, Run (a gallop), Die. No walk, no hit.
`tools/blender/deer_rig.py` makes the game's GLBs from them, re-runnable (`tools/blender/README.md`):

- one mesh `Deer`, one material `DeerSkin`, **coloured from a palette texture** (`DeerPalette`, one UV per
  vertex onto a 64x8 ramp: muzzle, hoof, leg, back, coat, belly, rump; rows for body, antlers, eyes), the
  way the Wadees are (one draw call each);
- scaled to metres (stag withers 1.35 m, doe 1.1 m), feet on the origin;
- clips renamed Idle, Look (alert), Graze (Eat), Gallop (Run), Die, and a **Walk made in the script**: a
  four-beat lateral walk on the IK foot controllers, 36 frames at 24 fps (the author's rig has the controllers,
  so the walk is posed rather than invented as motion in code: it is a reshaping of the rig's own bones).

`DeerLook` (like `WadeeLook`) plays them at the body's pace: walk over 0.15 m/s, gallop over 3.2 m/s,
`speed_scale` from the body's speed so the feet do not slide; shadows within 40 m, full-rate animation within
50 m, 12 Hz beyond. **Colours:** `DeerPalette` constants only (CLAUDE.md: a world style changes only with the owner's approval).
**The owner approved them as rendered on 2026-12-14**; the sheet records the approval.

## 3. The deer (decided by the builder, in a line each)

- **Species** `deer_stag` (2.1 m, 50 hp, top speed 11) and `deer_doe` (1.7 m, 30 hp, top speed 10):
  `GroundWalker`, look `deer`, no interactions; they die (`knocked_out_for` 0); a pistol kills a doe in
  three bolts and a stag in five.
- **Herds** (`KindlHerds`, a pure recipe): the moon is cut into 450 m cells (latitude bands, each split into
  as many of longitude as fit). A cell whose jittered middle stands in forest (`WorldTerrain.in_forest`, and
  again at four points 70 m round it, two of four needed), on dry ground, holds a herd with chance 0.5:
  2-6 deer, a stag leads with chance 0.55, a lone stag 0.15. Homes are 3-11 m from the middle. Ids
  `deer:<i>_<j>:<k>` are stable, so a killed deer stays dead in the `NpcLedger`.
  Cells are hashed with a seeded `RandomNumberGenerator`, not the low bits of `String.hash` (see 7).
- **Sites** (`KindlDeerSite`): one per herd, a tangent frame on a marker node in group
  `Universe.EXTERIOR_SPACE` (the floating origin moves it; no engine position is held). Its ground is
  `PlaceField.ground_fn` made exact over the spot asked (7); `open` (slope up to 0.62 rad, dry),
  `wander_spot`, `flee_spot` (fan search), and the venison drop on death (a doe two, a stag three).
- **Source** (`KindlDeerSource`): for each anchor on Kindl's surface, the cells within 800 m offer their
  records; sites are kept while an anchor is within 1.8 km. Exterior director `max_live` 40 -> 48.
- **Mind** (data: `forage`, `alert`, `bolt`):
  - `forage` (default): walk to a spot a few metres off, graze 7-16 s, drift about the herd's middle;
  - `alert` (reflex): you in sight within 65 m moving / 40 m still: stop, lift the head, face you. This is
    what makes a hunt a stalk: stand still and it settles, creep and it lets you, walk at it and it goes;
  - `bolt` (reflex): hurt, you within 28 m moving / 12 m still, a shot or a touch near, or a mate bolting
    (`Perception.BOLTING_DEER`): a gallop 70-130 m away over open ground, a little off the line so the herd
    fans out, then it stands alert again.
- **Senses**: sight 80 m, a 280 deg cone, ears as the other fauna's, near sense 12 m.

## 4. The edelweiss

- **Plan** (`EdelweissPlan`, pure): 60 m cells (the same bands as the herds, `KindlHerds.cells_near`
  generalised to a cell size). A cell whose jittered middle lies at or over `summit_height` (72% of the
  world's relief, never under the treeline, 350 m), on ground a flower can hold (slope under 0.75 rad), dry,
  holds a patch with chance 0.45: 3-7 flowers within 0.6-5.5 m of its middle. Ids `edel:<i>_<j>:<n>`.
- **Field** (`EdelweissField`, a node under `$Outside`): the patches within 220 m of you stand as frozen
  `edelweiss` items on a marker per patch (group `Universe.EXTERIOR_SPACE`), and are freed beyond 360 m.
  A flower you take (the scene's `grasp.taken` hook calls `take`) is **picked** and **grows again 600 s of
  game time later**, wherever you are, so a patch you left is full when you come back. Picked flowers are
  **saved** (added 2026-12-14, the owner agreeing): the part `"edelweiss"` holds each picked flower's id and
  the seconds it has left (`EdelweissField.to_dict`/`from_dict`), so the regrow clock does not run while the
  game is closed. `test_edelweiss_save.gd`.
- No light, no shader, no new colour: the item's look (`ItemLooks`, `edelweiss`) is the one already there.

## 5. How the player finds them

Deer are big and common (a herd in one forest cell in two, `KindlHerds.FOREST_CHANCE`), so there is **no sensor source**:
you see them, or you hear nothing (outside is silent by the style guide). Edelweiss is small: the owner's
"near the summits" is the hint; the flowers glint like other items (`ItemLooks`).

## 6. Cost

`test/probes/kindl_deer.gd` (herd `38_19`: a stag and four does, 45 m off, 1280x720, GTX 960, the floor is 80):

| Reading | fps | render GPU | CPU |
|---|---|---|---|
| a lone stag | 127 | | |
| four does | 147 | | |
| the herd of five grazing | 139 (113 in the last run) | 5.2 ms | 1.3-1.6 ms |
| the herd running after a bolt | 133 (111 in the last run) | 4.8-4.9 ms | 1.3-1.5 ms |

The lower figures were taken while another session's windowed render and several headless runs shared
the machine, so they are floors, not the cost. `max_live` of the exterior director is now 48 (a town of
40 and a herd of 6 side by side). `test/probes/kindl_edelweiss.gd`, on a summit ridge 1.2 km from the village (patch `288_185`, 4 flowers): 134-135 fps
(render GPU 4.0 ms, CPU 1.2 ms). On the same probe: the patch's flowers stand, one taken is gone and marked picked, it
does not return at once, and it is back after `REGROW` (the clock moved on by 601 s). The field's review is every 0.5 s: a ring of cells of 60 m within
220 m, a hash each, and frozen items; nothing per frame.

## 7. What the spikes and the probe taught

- **Concept stills first** (A faceted, B smooth): the owner chose B in one look. The concept page is kept
  in `docs/concepts/kindl-deer/`.
- **The CC0 rig has no walk**: one was posed on its IK controllers. Rendered frame sheets in Blender showed
  a legible four-beat sequence before the game saw it.
- **`String.hash` low bits**: neighbouring strings differ almost only in the high bits, so
  `hash(s) & 0xFFFFFF` gave nearly the same number for every cell and every herd was a lone stag. Seed a
  `RandomNumberGenerator` with it instead.
- **`PlaceField.ground_fn` is a 3D point, not a height**: its x and z differ from the east and north asked
  by the world's height over its radius (4.8% at 330 m on a 7 km world). A walker that stood on
  `ground(p)` and read its position back from it ran away outward by 5% a step (53 m/s and rising).
  `KindlDeerSite._corner` asks again, nearer in, until the point stands over the spot. The Wadoo and
  Kerzental sites carry the same assumption, harmless on their low ground.
- **A patch's distance is along the ground, not through the air**: the first field measured it from the
  viewer's position to the patch's point on the sea-level sphere, and a summit 435 m up was past the 220 m
  reach at any horizontal distance, so nothing ever stood (found by the probe: `cells=121 standing_cells=0`).
  `EdelweissField._along` is the angle between the directions times the radius.
- **The avatar is not where the world is centred while aboard**: its body sits in the ship's interior.
  `Universe.focus` (the hull aboard, the avatar on foot) is the viewer, as for `PlaceField`.
- Blender 2.76 files lose their legacy texture slots in 5.x: the palette ramp (one UV per vertex) is
  applied instead.

## 8. Not built

- Trunk avoidance: firs have trunk colliders and the walker is kinematic over the site's ground, so a deer
  may pass through a trunk. `neighbours`/`open` could ask the physics for a shape query later.
- Deer do not eat or sleep with the day; no fawns; no hunting by anything but you.
- The look's colours in `DeerPalette` were approved by the owner as rendered (2026-12-14); no longer placeholders.
