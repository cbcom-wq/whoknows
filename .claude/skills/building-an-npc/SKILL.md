---
name: building-an-npc
description: Use when adding or changing an NPC in the who-knows Godot project - a new creature, droid, crew member, wingman, world fauna or person (townsfolk like the Wadees); a new behaviour, need, sense, stimulus, locomotor, look, population or site; a skeleton, rig or animation clip; or wiring NPCs into a new space (another ship, a wreck, a world). Also when an NPC pops into view, is left behind by the floating origin, falls through or floats off a rock, snags on a doorway or edge, settles at 45° in a corner, dithers between behaviours, never reacts (or never stops reacting), won't step aside, walks through a shut door, reads as the wrong thing in renders, or blows the frame budget.
---

# Building an NPC

## Overview

An NPC is **five layers**, and a new NPC swaps layers rather than writing a new stack:

| Layer | What it is | Where |
|---|---|---|
| Existence | `NpcRecord` (pure data, from a seeded population recipe), made live by an `NpcDirector` | `src/npc/npc_record.gd`, `npc_director.gd`, `populations/` |
| Body | `Npc` (a pooled `CharacterBody3D`), its look, one active `Locomotor` | `npc.gd`, `*_look.gd`, `deck_walker.gd`, `surface_crawler.gd`, `zero_g_drift.gd` |
| Senses | `Perception` fills `NpcMemory` from a `StimulusBus`, sight and lights | `perception.gd`, `npc_memory.gd`, `stimulus_bus.gd` |
| Mind | `Brain`: needs rise, `Behaviour`s score, reflexes pre-empt, one `Intent` a think | `brain.gd`, `behaviour.gd`, `behaviours/` |
| Data | `NpcSpecies` `.tres`: ids name the code | `npc_species.gd`, `data/npcs/*.tres` |

The rules that make it work: **the mind never touches physics** (it writes an `Intent`; the
locomotor moves), **the mind never reads the world** (only its memory, needs and what its
`NpcSite` puts in the `NpcContext`), and **only the site knows the place** (frame, gravity,
where a record wakes, mates, shelter, jobs).

Worked examples, inside and outside. Read the one nearest to what you are making:
- **The maintenance droid** (inside): `data/npcs/maintenance_droid.tres`, `ShipCrew` +
  `ShipSite`, `DeckWalker` over `DeckPaths`, `behaviours/{tend,roam,recharge,give_way,notice,
  startle,brace,keep_away}.gd`, `DroidLook`.
- **The skitter** (outside, 1.3 m, found with the ship's life sensor): `data/npcs/skitter.tres`, `RockHerds` (through `RockLife`) +
  `RockSite` + `RockLifeSource`, `SurfaceCrawler` + `ZeroGDrift`, `behaviours/{graze,wander,stay_with_herd,
  freeze,scatter,hide,investigate,rest,drawn_to_flare}.gd`, `SkitterLook` + `LeggedGait`.
- **The Limpet** (outside, 0.3 m, sips quantum energy from your suit or a base): `data/npcs/limpet.tres`,
  `LimpetBeds` (a `RockLife` recipe), `behaviours/{cling,creep,sip}.gd`, `LimpetLook`. The body
  delivers the sip (`Npc.sip`) and its husks (`RockSite.died`).
- **The Glinter** (outside, 0.25 m, lures with a glint and springs at a spacewalker): `data/npcs/glinter.tres`,
  `GlinterNests` (a recipe with real salvage), `behaviours/{lure,ambush,hide}.gd`, `GlinterLook`;
  the leap is `SurfaceCrawler.aim_leap` + `ZeroGDrift`, the bite `Npc.bite`.
- **The Delver** (outside, 3 m, burrows under a veined rock and pays in grit): `data/npcs/delver.tres`,
  `DelverBurrows` (a recipe with a round of burrow points), `behaviours/{feed,delve,dive}.gd`, `DelverLook`;
  the digging is `Burrower` (the mind only asks `Intent.go(point, speed, &"burrow")`), the pay is
  `RockSite.surfaced` / `died` through the `drop` and `count_near` Callables, the items `crystal_grit` and
  `quantum_shard`.
- **The Wadees** (on a world, 25 people in the oasis town Wadoo): `data/npcs/wadee_{villager,sunguard,queen}.tres`,
  `WadooCast` (a fixed cast, not a seeded herd) + `WadooSite` + `WadooSource` + `WadooPaths`,
  `GroundWalker`, `behaviours/{work,rest_shade,talk_pair,drink,mourn,go_home,keep_post,hold_court,greet,
  converse,gather}.gd` on `WadooErrand`, `WadeeLook` (Blender-made models, one mesh each, coloured by
  `WadeePalette`). You talk to them (`NpcTalk`, `DialogPanel`, `data/wadoo/lines.json`), and the queen
  lives in a room inside her brick shell (`WadooRooms`, `WadooDoor`). Read it for anything that walks
  a world, is a person, speaks or lives indoors; `docs/superpowers/specs/2026-11-16-wadoo-design.md`.
- **Kindl's deer** (on a snow moon, herds through every forest, hunted): `data/npcs/deer_{stag,doe}.tres`,
  `KindlHerds` (a pure cell recipe, also used by `EdelweissPlan`) + `KindlDeerSite` (one site per herd, a tangent
  frame on an `EXTERIOR_SPACE` marker) + `KindlDeerSource`, `GroundWalker`, `behaviours/{forage,alert,bolt}.gd`,
  `DeerLook` (the CC0 rig, `tools/blender/deer_rig.py`, coloured by `DeerPalette`). Read it for anything that
  roams a whole world rather than a town, is hunted, or flees (`docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md`).
- **The Krampus stalker** (on a snow moon, a bulky horned pack hunter made in Blender from a script): look, motion and stage 1 (a pack's whole
  hunt) built 2026-12-17 and its siege (waves, people caught outside, bites on villagers) 2026-12-18 (`docs/superpowers/specs/2026-12-17-krampus-design.md`). `tools/blender/krampus_base.py`
  (the model, its 31-bone rig and 7 clips, all in code: nothing downloaded), `KrampusPalette`, `KrampusLook` (one mesh, two
  surfaces, fur and glowing eyes), `KrampusPacks` + `KrampusSite` (a `KindlDeerSite` subclass) + `KrampusSource`, the
  behaviours `prowl/stalk/ring_in/roar/lunge/claw/fall_back/siege_march` on `KrampusHunt`, `KrampusSiegeSource` + `KrampusSiegeSite`, probes `krampus_render.gd`, `krampus_play.gd` and `krampus_siege.gd`. Read it also for **a hunting pack**. Read it for a **creature that is not a person**
  (no CC0 base mesh or motion library fits it), a **fur or tuft look**, or a **model with its own gait**.

**Read first:** `CLAUDE.md` (style guide binding; floating origin; no `#` in `.tscn`/`.tres`),
`docs/superpowers/specs/2026-09-26-npc-foundation-design.md` (§2 the layers, §21 *As built*: why
the code differs from the text), `docs/design/visual-style.md` §3.6 (space NPCs; a world's people and fauna follow that world's sheet,
`docs/design/worlds/`, guide §8), and `reference.md` beside
this file (every API, number and test pattern). `templates/` has starting files.

## Decide before you build

Answer these, in the spec or the task, before writing code. Each answer picks existing parts.

1. **Which space?** Outside (exterior director, `BY_DISTANCE`, floating origin) or inside a ship
   (that ship's director, `BY_SITE`, never shifts)? A new kind of place (a wreck, a world) means a
   new site and maybe a new director.
2. **Which place does it belong to, and how many?** That is its population recipe and site: an
   existing one (a `RockLife` recipe on `RockSite`, or `ShipCrew`/`ShipSite`) or a new pair.
3. **How does it move?** `DeckWalker` (floors under gravity), `GroundWalker` (a world's ground,
   over a site's routes), `SurfaceCrawler` + `ZeroGDrift`
   (any surface in zero g, leaping and puffing), or a new locomotor (§ *Recipes*).
4. **What does it sense?** Sight (range, cone, `dark_sight`, `near_sense`), light response,
   vibration (through its own rock only), sound (air only), shake (a ship's felt gravity), touch.
5. **What does it need, and what does it do?** Needs with rise rates; behaviours and which are
   reflexes. Reuse behaviours by id where the meaning fits (a new species can list `startle`).
6. **What does it look and sound like?** Palette of its space; silent outside.
7. **How does the player find it?** If it is small or rare, give it a sensor source (as
   `LifeContacts`): a ping far off, a region close by, then the player looks (§ *Recipes*).
8. **What can the player do to it?** Nothing unless asked. Talking exists (`NpcTalk`, the Wadees);
   anything else is a new interaction on the same seam (§ *Recipes*).

## Checklist

Do these in order. Each names the check that proves it.

1. **Species `.tres`** from `templates/species.tres` in `data/npcs/`. Every field set, **no `#`
   comments**. Proof: a read-back test of every property (as `test_npc_species.gd`), and the
   catalogue test `test_npc_catalog.gd` (every behaviour, locomotor and look id exists). Decide
   two flags: `shy_of_drills` (default true: a working drill clears the species from a rock
   when it loads; the Limpet is false, as it is drawn to a drill) and `grips_bases` (default
   false: true lets the crawler walk on a base, never on a ship's hull).
2. **Population and site.** Records are pure: same place, same records, stable unique ids
   (`"<species>:<site>:<group>:<n>"`), homes in the **site's frame**, never engine positions.
   If the place is stretched or curved, keep each record's generating direction (the skitter
   lesson). Proof: determinism, uniqueness and on-the-surface tests (as `test_rock_herds.gd`,
   `test_ship_crew.gd`).
   **A rock holds many species, from `RockLife`.** A species is a recipe class (`LimpetBeds`,
   `GlinterNests`) listed in `RockLife.RECIPES` and in `RockLife.ORDER`, with its own salt, its homes
   `RockLife.SPACING` 30 m clear of those taken. **`ORDER` only grows at its end:** group numbers
   carry on across species, so a species put earlier renumbers every group after it and revives the
   ledger's dead records. Turn a site-local point into a direction with `RockDetail.dir_of`, never
   `normalized()` (the rock is stretched). Proof: `test_rock_life.gd` (and its golden file for the
   skitters), a recipe test as `test_limpet_beds.gd`.
   **On a world with a sea, keep people out of water over their knees.** `WorldTerrain.KNEE` (0.5 m)
   and `dry_enough(dir)` say where; a site's `open(p)` must be false there (`WadooSite.dry`, a
   `Callable(Vector2) -> bool` that `WadooSource` sets from the terrain, cached on the 1 m ground
   grid). Wadoo has no water near it, so nothing changes there. Proof: a test that `open` is false
   with a wet `dry` (`test_wadoo_site.gd`), and `test_npc_catalog.gd` still green.
3. **Wire a source into the right director** (`sources`), or make a director for a new space
   (holder that never moves, `catalog`, `bus`, `rule`, `max_live`, `cameras` outside). Proof: a
   director test with a fake source and site (as `test_npc_director.gd`), then the real scene.
4. **Movement.** Pick locomotors; add new ids to `Npc.make_locomotor`. Proof: test shapes built
   in the test (cube edge, sphere, corner, moving footing; or the real interior), as
   `test_surface_crawler.gd` / `test_deck_walker.gd`.
5. **Senses and emitters.** Set the species' senses. Anything new in the world that an NPC should
   notice gets **one line**: `StimulusBus.send(self, Stimulus.make(kind, pos, strength, radius,
   source, site))`, or joins `StimulusBus.LIGHTS` with the four light methods. Proof:
   `test_perception.gd`-style tests with a fake site. **A new vibration source on a rock:** check
   its strength against `Scatter`'s 0.45 threshold (`behaviours/scatter.gd`): above it every
   skitter it reaches bolts (a base's planting stamp, 1.0, is meant to); below it, as a drill's
   hum at 0.2, it is felt and never startles. Say which you meant in the emitter's comment.
6. **Behaviours** from `templates/behaviour.gd`, one file each in `src/npc/behaviours/<id>.gd`
   (the file name *is* the id). Scores from `Curves` on needs and `ctx.recent(...)`; the site's
   helpers through `ctx.places` / `ctx.extra`. Proof: each scored from a made-up context
   (`templates/test_behaviours.gd`), and `test_brain.gd` stays green.
7. **Look** in `NpcLooks.build` (a match on the look id), colours only from its space's palette
   (add constants there), a class with `act(action)` for moving parts. Add the file to
   `PAINTING_FILES` (and `REUSABLE_FILES` if it builds like a prop) in
   `test_visual_style_rules.gd`. Outside: distance fade reversed (min = `fade.y`, max =
   `fade.x`), render layer 1. Inside: the interior kit, layer 2, glow batch, no light of its own.
   Proof: `test_npc_looks.gd`-style tests (triangle budget, palette, layer, fade, parts move).
   **A person** (anything with a face seen close up) is not built from primitives: it is a model
   made in Blender from base meshes, with a skeleton and motions (§ *Recipes*). Its look is
   designed with the `designing-an-npc` skill first.
8. **Health:** `max_health` in the species (the catalogue test checks it is above 0), and
   whether it dies (`knocked_out_for` 0) or is knocked out and gets up. A creature that fights
   back lists a reflex like `defend` and asks the body for the bite with an intent action; the
   mind never delivers a hit itself. One that shoots asks with `&"shoot"` and its site sends the
   bolt (`NpcSite.shoot`, as Wadoo's Sunguard, with `SunBolt`); a wound that took health is told to
   the site (`NpcSite.wounded`), which is where a place turns on you. A person's look poses itself
   (`hurt`, `act(&"dead")`): the body never flips or squashes it, and the dead lie where they fell. The bite is data: `bite_damage`, `bite_push`, `bite_reach`.
   A creature that drains (`drain_rate`, `drain_reach`) asks with `&"sip"`. **The body delivers every
   drain and every drop** (`Npc.sip`, `Npc.bite`, `RockSite.died`), and reaches the rest of the game
   only through its site's Callables (`place_salvage`, `base_place`, `base_sip`, `drop`, `count_near`),
   which the flight scene sets: never a behaviour, never `src/npc` reaching for the bases or the
   strays directly. Proof: `test_npc_death.gd`-style tests with a fake source; `test_limpet_sip.gd`.
   **Ship weapons reach it:** NPCs outside are targets (`Weapons.TARGETS`; the exterior director
   has `NpcDirector.targets = true`, set in `flight_test._wire_weapons`, and joins each NPC as
   `npc:<record id>` on `promote`, leaving on `demote`), so a turret can be sent after one. A
   phaser bolt reaches it through `receive_hit` like the pistol's: 55 hp from a light bolt, 120 from
   a heavy (a pistol bolt is 10), so one light bolt kills a Skitter, a Glinter or a Limpet and a
   Delver takes two. A dead NPC is no
   longer `Weapons.usable`: turrets drop it at once and its list entry leaves after
   `WeaponValues.MISSING_GRACE` 2 s. A new population needs nothing for this beyond going through
   that director; the interior director leaves `targets` false, so crew are never shot at.
   **A ship's end reaches it** (hostile ships spec §8.2), with nothing to wire. Outside, `CoreBlast`
   delivers a hit of kind `&"blast"` through `receive_hit`: up to 400 hp at the core, nothing past
   120 m × the ship's scale, so most creatures near a dying ship die with it. It skips an NPC with
   `inside`. Aboard, the blast never reaches you: `flight_test._kill_aboard` marks every live NPC and
   every record of every source of `ship.npc_director` dead in the `NpcLedger`, so nothing wakes
   again, droid included. A new interior population needs only to be a source of that director.
   **A creature that pays** (the Delver's grit, the Limpet's husks): the body tells its site
   (`Npc.surfaced()` -> `RockSite.surfaced`, `died`) and the site asks the flight scene for the items
   through `drop` and `count_near`. Cap what it can pay near the place (`GRIT_CAP`, one shard at a
   time), roll from an RNG owned by the site and `randomize()`d when it is built (`RockSite.rolls`; a test sets
   `rolls.seed`). Never seed it from the record: the site is rebuilt whenever its rock leaves and
   re-enters detail, so every return would roll the same first dice, and a Delver whose first roll is a
   shard would farm one; fresh dice keep the 1-in-12 rate across returns, and **drop it outside the body** (`RockSite.behind`: half a metre
   past a 3 m body's tail): items spawned under a collider are shoved about, and the heap is lost.
9. **Sound** (inside only): new `Synth` builders, `species.move_sound` for a loop, behaviours set
   `ctx.voice`. Proof: `test_synth.gd` lengths.
10. **Run the whole suite.** Masks and the floating-origin coverage test catch a lot.
11. **Real-scene tests:** it wakes where it should, unseen (outside: beyond its fade from every
    camera); sleeps when you leave; holds its place through `Universe.shift`; reacts to the
    player in the scene (as `test_droid_scene.gd`, `test_exterior_npcs.gd`). Add it to
    `test_floating_origin_scene.gd` if it lives outside. **Outside, survive a warp**
    (`docs/superpowers/specs/2026-09-28-warp-design.md` §5.2): while the ship warps,
    `AsteroidStream.suspended` hides the rock details exterior NPCs live on and nothing loads; they
    are left behind and freed by distance. A population must not assume its rocks stay loaded
    under a moving focus. **A new death path** keeps the corpse for its `CORPSE_FOR` through a review (`Npc.lies_where_fell`; `test_npc_death.gd`'s corpse tests), then lets it go and never wakes it (`test_limpet_sip.gd`'s dead Limpet).
12. **Frame time:** adapt `test/probes/npc_probe.gd` to fill its director to `max_live` and
    time all NPC work over 600 frames. Budget: **1 ms** for everything (spec §16). Report the
    machine. If over, see *Mistakes* (resting, LOD, no slides, caches).
13. **Render and show the owner** with a script like `test/probes/droid_render.gd` /
    `skitter_render.gd`: inside at eye height (1.6 m), outside from a spacewalk, lamp on and off,
    and each reaction caught mid-act. Print the counts (how many froze, scattered). Green tests
    prove structure, not looks: the droid read as part of the walls and the skitter as a spider
    until they were rendered. **A creature that hugs the ground** (the Delver, 0.4 m high) is hidden by
    the rock's curve from eye height at 40 m (the horizon is about 30 m on a 284 m rock) and a sliver at a
    grazing angle: shoot it from where a spacewalker is, looking down 35 degrees (`delver_render.gd`
    `_far`), with its flank to the camera, and print its length in pixels. A palette colour cannot make a
    creature much darker than the rock (`scree` is 0.68 of a colour, about 0.7 of the ground on screen):
    what reads from afar is shape and the bright crystal, so say so, and ask the owner before adding a
    colour.
14. **Update this skill and the spec's *As built*** in the same branch: new checks here, new
    lessons in *Mistakes*, new numbers and APIs in `reference.md`.

## Recipes

- **A behaviour:** copy `templates/behaviour.gd` to `src/npc/behaviours/<id>.gd`, list the id in
  the species, test it from a context. A reflex sets `reflex = true` and a `threshold`; anything
  that must interrupt a job in progress has to be a reflex (the brain holds an ordinary
  behaviour for its `min_time`). Walking somewhere: `Intent.go(site_local_point, speed_fraction,
  action)`; facing: `.facing(point)`; a sound: `ctx.voice = &"..."`; finishing a job:
  `ctx.extra[&"tended"].call(key, ctx.time)`.
- **A need:** add it to the species' `needs` (rise per second) and `need_start`; ease it in the
  behaviours that satisfy it (`ctx.ease(n, rate)`), or passively in the site's `fill` (fear and
  company fade there).
- **A population and site:** copy `templates/site.gd`. A pure static recipe makes records; the
  site answers `frame`, `gravity`, `alive`, `start_pose`, `tint`, `fill`. Outside, a source class
  (like `RockLifeSource`) offers records only for places near an anchor and caches one site per
  place.
- **A locomotor:** extend `Locomotor` (`enter`, `step`, `exit`, `handover`, `grounded`,
  `shoved`), add its id to `Npc.make_locomotor`. Hand over by returning the other id; pass data
  by setting fields on the other locomotor first (as the crawler sets `ZeroGDrift.leap_to`).
  Keep a resting path that does nothing.
- **A stimulus kind:** add a constant to `Stimulus`, a case in `Perception.feel` with a species
  sensitivity field, and emitters.
- **Making it findable:** a source class with `contacts(focus, range_m, time)` and
  `contact(id, focus, time)` that turns each group into a `Contact` with
  `Sense.read(profile, focus, target, id, time)`; a `SenseProfile` for its kind (reach, where
  regions start, region radius, and an offset no bigger than the radius less the group's
  spread); `_ship.sensors.add_source(...)` in `flight_test.gd`; a colour in `HudPalette.for_kind`.
  `ContactMarker` draws it with no change.
- **An interaction** (only when the owner asks): a class with `can`, `prompt`, `run`; its id in
  `species.interactions` (`Npc.setup` then puts the body in group `interactable`); route it in
  `Npc.interact`/`prompt_text`/`can_interact`. `Npc.LAYER` is in the `Interactor`'s `SUIT_MASK`
  (outside, on foot or on a spacewalk) already; aboard (`MASK`) it is not, so add it for crew.
  The worked one is `NpcTalk`: it asks the **site** (`can_talk`, `talk_name`, `talk`), and the site
  calls a Callable the flight scene set (`on_talk`), which shows the panel and freezes you. Keep it
  that way: `src/npc` never reaches for the UI or the scene.
- **Talking:** lines are data (`data/wadoo/lines.json`, read by `WadooLines`), picked by the site
  from the village's state (`WadooState`, saved as its own part); `DialogPanel` shows pages and one
  choice and says only which answer was picked; the scene applies each `then`. A `converse` reflex
  (`ctx.extra.talking`) turns the speaker to you; seated, they talk where they sit.
- **A room inside a place's building:** a Blender room model (`tools/blender/wadoo_rooms.py`, export
  to `assets/<kind>/<room>.glb`, then `--import`) placed in an open shell's frame by `PlaceField`
  (`"open": true, "room": "<room>"` on the shell). Empties carry the meaning: `lamp_<n>`, `col_<name>`
  (solid, walked round), `floor_<name>` (stood on), and marks (`WadooRooms.mark`). Walkers need three
  things from it: the grid opened inside and through the doorway and the furniture solid again
  (`WadooPaths._open_room`), the floor's height (`WadooSite.ground` from the node's meta `rooms`, plus
  `WadooRooms.RAISED`), and spots at its marks.
- **Things to do in a room are spots in the model:** an empty `spot_<kind>_<n>_<action>` where they
  stand, and `look_<kind>_<n>` what they face. `WadooRooms.spots(room)` reads them, and
  `WadooSite` adds each as `<kind>:<shell>:<n>`. So a room's spots join the town's
  (`take_spot(kind, who, near, salt, prefix)`, with the prefix `"<kind>:<shell>:"` to pick one in a
  given room), and a behaviour only asks for a kind. `kiln_<n>` makes a kiln's light.
  - A room with no shutting door is left out of `WadooRooms.DOORS`, and its doorway stays open.
  - A home with a room is walked into, never hidden (`go_home`, `flee_home`): its people are seen.
- **A person (a made, skinned look):** as the Wadees. `tools/blender/wadee_base.py` builds the
  bodies, faces, hair and clothes from Blender's CC0 base meshes. `tools/blender/wadee_rig.py`
  adds a 23-bone skeleton (Godot humanoid names) and copies CC0 motions onto it. Both are re-run
  from the command line, and `tools/blender/README.md` says how. The GLB goes in
  `assets/<kind>/`. Play a clip by Godot's name for it, and move the body at the clip's pace
  (`reference.md` § *People made in Blender*). Prove it in the real scene with a probe like
  `test/probes/wadee_render.gd`: eye-height shots, runs of frames for the motion, and the frame
  rate with the real number in view.
- **A thing to do with people** (Wadoo stage 3: a gift, a part to fit, something to lay): the item
  (`never_made` if only people make it); a place piece in group `interactable` that answers what you
  hold (`Grasp.kind_in`) and emits a signal; the flight scene answers it (`_give_held` takes the item
  from your hands, then the task is done) and draws the piece from the saved state at once on
  `place_built`. A gift to a person is the cast's `takes` and the site's `talk_prompt`. What people
  make again goes in the layout's `makes` and is laid by `PlaceField.lay` when none is about
  (`_restock`); the place's own `items` are made once and never again.
- **A new space:** a director and a bus beside it; bus `setup(space_root, universe_or_null)`. The
  bus lookup picks the deepest `space_root`, so an interior's bus beats the exterior's for
  anything aboard. Outside, every NPC joins `Universe.EXTERIOR_SPACE` itself (`Npc.setup` does
  it when `inside` is false).

## Mistakes already made (don't repeat)

| Mistake | What happened | Do instead |
|---|---|---|
| A population's clearance round a town that swallows the walk the player takes | Kindl's Krampus packs kept 450 m from Kerzental, and the Badehaus is 343 m out: the owner walked the woods to it and met none | Check the places a player walks to from a town against any clearance; place a pack by hand in the town's layout (`KrampusPacks.placed`) with a small circuit so it holds the path and stays off the walls |
| Hiding a whole town for the whole of a threat | Kerzental "under attack" sent all eighteen into the inn from the start, so the mission's first beat (land and talk to people in the town) found empty streets | Tie hiding to the event the people fear (the siege, `KerzentalSite.sheltering`), not to the town's look |
| A site's `ground()` that returns the world's own curved point | Kerzental's walkers left the village at 18 m/s: `PlaceField.ground_fn` returns east and north run (1 + height / radius) too long (0.2% at 15 m on Kindl's 7 km), and `GroundWalker` reads its position back from `ground(next)`, so each step carried it further out | Take only the height from the ground (`Vector3(p.x, height, -p.y)`), as `KerzentalSite.ground` does; read the walker's path back from the probe (`kerzental_folk.gd live`) before trusting a new site |
| A door trigger that sees only the avatar | Doors have no collider; the droid would walk through them shut | Triggers include layer 128 (`SlidingDoor.OPENS_FOR`) |
| Rounding corners in a corridor | The droid clipped the closet's door frame and stuck | `DeckWalker` walks cell centre to centre, from its own cell's centre |
| An ordinary behaviour for stepping aside | A job it had just started held it in your way for 6 s | Anything that must interrupt is a reflex (`give_way`, threshold 0.8) |
| Sight by cone alone | It never noticed you coming up behind it in a corridor | `species.near_sense`: all round within a few metres |
| A pull toward the surface (m/s²) | Speed into the surface built up; it flew off the first edge | While gripping, move only along the surface, pressed on at `STICK` |
| Averaging the normals under and ahead equally | Settled at 45° in every corner and on every edge | The ground ahead leads (`LEAD` = 6) |
| `move_and_slide` against a big rock | 64 µs a call on a 5,000-triangle mesh: three times all its rays | Gripping: step, then settle onto the ground a ray finds |
| A point's direction from a stretched rock's centre | Homes and wake points off the surface by metres | Keep the direction that made the point (`RockSite.dirs`) |
| Waking on the exact surface | The collision mesh sits outside it in hollows: under the mesh, falling through | Find the solid ground with a ray (`RockSite.pose_at`) |
| Everything every tick | 4.5 ms for 32 skitters | Resting does nothing; LOD by camera distance (`NpcDirector.set_detail`); legs posed rarely when far |
| The exact surface asked every think | `surface_point` costs ~40 µs in GDScript; ten a think for shelter | Cache per site (crater floors, rounds per second) |
| Walking every live NPC for herd mates | Think cost grew with the live count | `NpcDirector.herd_of(npc)` |
| Waking and demoting in one review | A demoted record was woken again at its home at once | A record demoted in a review is not woken in it |
| "It's standing still" from `velocity` | The press onto the surface counted as motion; nothing ever rested | Measure speed along the surface |
| Leaving unplated cells off the droid's map | `gravity_at` said the front of the bridge was unplated, so the droid never went there, though you and loose items feel the same gravity everywhere aboard | Trust the felt gravity the NPC actually reads; don't filter the map by a number nothing else uses |
| Assuming the ship's layout stays put | Main added the quantum core and machine as fixtures; with the helm they walled the droid off from the starboard bridge, and the avatar's spawn moved onto its route. The bridge computer's table then walled off the port side too | Filter jobs to those reachable (`ShipCrew.reachable_spots`); keep the probe's `UNREACHABLE` line; in hand-driven tests, stand the avatar out of the way. `DeckPaths` now steps diagonally between two quiet fixtures, so on the starter every job is reachable again |
| No way to find it | Herds existed on 90 of 114 rocks and were awake as you came near, yet the owner found none | Small or rare things get a sensor source and a HUD mark (§22), and a look that stands out once you are close |
| Rendering only close up | The skitter renders were taken 3–8 m away; on the PC the owner visited several rocks and never saw one. A herd is on average 200 m from you, and at 40 m a 0.85 m skitter is smaller than the scree round it | Render from where the player will be (the cockpit 40–100 m off, a random spot on a spacewalk) and ask "would I notice it?"; check how far the nearest one usually is |
| World-sized overlay labels | F4's text was 6 cm tall: unreadable past a few metres, useless for finding a herd | `Label3D.fixed_size`, one short line far off, full detail within 30 m; ASCII only (the default font has no block glyphs) |
| Beige droid, long skitter legs | Read as a bin and a spider | Render early; contrast with the space; short, clamped legs |
| Feet trailing a bolting body | Legs stretched to reach them | Clamp each foot to the leg's reach |
| `push_warning`/`push_error` in a test | GUT fails the test on an unexpected engine error | `assert_engine_error(...)` / `assert_push_error(...)` for expected ones |
| Colour literals in a look | `test_visual_style_rules.gd` fails | Palette constants only, also for defaults (`SpacePalette.UNTINTED`) |
| A windowed probe loading `flight_test.tscn` with saving on | Saving is on outside `--headless` (saving spec §9), so a render script would load and overwrite the owner's real game | `scene.save_enabled = false` before `add_child`, as `test/probes/*.gd` do |
| Health on the record | Recipes make records afresh on every review, so a wound set on an `NpcRecord` was gone next review | Keep what must stick in `NpcLedger`, read in `amend` and `promote` |
| Reposing the look without its scale | The look is scaled to the species' size when built; setting its transform dropped that | `Npc._look_scale`, kept by every pose; lift a body on its back by its height |
| A Variant-typed `:=` | GDScript treats the warning as an error; the whole script fails to load | Type it: `var x: Variant = ...` |
| Filtering a population every review | `RockLifeSource.quiet` (herds keep away from a working drill, habitat modules spec §8.4) first dropped records on every `records()` call, so skitters already out vanished in view the moment a drill passed 10 minutes | Ask a "has this place changed" question once, when the site is (re)built (`RockLifeSource._offered`): live NPCs stay, and the herd is gone the next time the rock loads |
| Trusting the director to demote before a place goes | A rock leaving detail all at once (a 25 km jump, the F7 hop) is freed before the next review (0.25 s); every skitter on it stepped on freed ground and `SurfaceCrawler` raised script errors each tick (found by the base probe, 2026-10-09) | `Npc._physics_process` steps nothing while `site.alive()` is false, as `DeckWalker` already checked; `test_a_place_gone_stops_it_stepping_at_once` |
| A leap at a spacewalker | `ZeroGDrift` landed only on rock: a Glinter that reached the suit bit (the body does that, from its middle to the avatar's *origin, at its feet*) and then flew on at `LEAP_SPEED` for good, never to hide; and a 6 m/s body striking the suit hurt it again through `Avatar`'s creature-strike rule (`EVA_HURT_FROM` 4 m/s: 0.1 and 15.7 hp seen) (found at the ambush probe, 2026-10-19) | A leap now ends on touching layer 4 or passing its aimed point (`ZeroGDrift._end_leap_at_suit`, `REBOUND` 0.5 m/s) and puffs home; prove it with `test/probes/glinter_leap.gd` (reach, bite, back on the rock 15 s later, strikes counted apart from bites) |
| A landing ray that finds the ground it just left | A leap's `_since >= 0.1` landing ray (`LANDED`) reaches 0.5 x height + 0.6 m along the body's down: a 0.4 m skitter leaving a flat rock "landed" at once, and a test of a leap went wrong | Test leaps with the real species' size (a Glinter's 0.18 m) |
| Sight at night | An unlit suit is seen at `dark_sight` of `sight_range`, to the suit's *head*: 3 m for a Glinter's 6 x 0.5 | The Glinter's `dark_sight` is 0.85 (5.1 m in the dark) so the 5 m ambush holds without a lamp; `test_perception` |
| A spawn check on a suit that will not drift | The suit brakes to rest (`suit_assist`) and a dry cell homes the suit to the hull: a probe's "drifting at 0.5 m/s" stopped in half a second | `avatar.suit_assist = false` and `avatar.suit_cell.charge = 100.0` before a drift |
| A salvage glint seen from 100 m | `ItemLooks.GLINT_FADE` fades every glint out at 50-60 m: a nest (Glinters wear the same glint) is invisible beyond it | Say so when judging a lure from afar; a nest in a crater is also hidden by the rim from the ground |
| A look at the rock's night side | The nest in the start rock's crater lay in the dark: bodies black, only glints seen | Light the shot with a lamp on the camera, and show the real lighting beside it |
| A crawler that sees only rock | `SurfaceCrawler`'s rays hit layer 64, so a Limpet reaching a base's wall found no ground and let go; widening to layer 1 would have let it walk a ship's hull too | `grips_bases` adds the base-and-hull layer, and `_ray` drops a hit on it that is not a base (`has_meta(&"base")`): a Limpet never touches a ship |
| An awake base as "someone is near" | The raid asked whether any director anchor was near the bed, and an awake base is itself an anchor (`AsteroidStream.SPACE_ANCHOR`): every bed within 100 m raided with nobody about | An anchor that is not a base, within `RockSite.RAID_NEAR` 300 m of the bed, as well as a base within `RAID` 100 m; `test_limpet_sip.gd` |
| `puffs_left` set once | A skitter knocked off twice, or a Glinter that sprang and bit again, had no puffs left and drifted away for good | `ZeroGDrift.enter` refills `PUFFS`: the six are per trip off the rock, not per life |
| "Would I notice it?" answered from the numbers | The first Limpet (a flat cone in its rock's colour) read as a pebble: specks at 40 m, gone at 100 m. The owner: "too much like just rocks" | Render it from a spacewalk at 40-100 m before showing it; give it a shape no stone has (a fluted shell, eight crystal ribs from a raised apex) and a state that shows (the ribs go to the brightest `SHADES` step while sipping); `limpet_render.gd` |
| `normalized()` for a point's direction on a stretched rock | A dev spawn and a test aimed at `home.normalized()` landed up to 43 m from the surface point the home was made from | `RockDetail.dir_of(p)`, the exact inverse of `surface_point`; and a record's `RockSite.dirs` entry when it has one |
| Taking `stream.details.live.values()[0]` as the start rock | Once rocks moved into belts (system skeleton spec §6), a neighbour was in detail too and had no herds | `stream.details.nearest(ship.exterior.global_position)`; and count only its own site's contacts |
| Dropping a creature's pay under its body | A Delver's 3 m capsule (layer 128, which items include) shoved the grit it left: the heap's middle moved 2.4 m and the pieces floated 0.7 m off the ground, and the render showed three specks 30 m away | `RockSite.behind(npc)`: the drop lies `TAIL_CLEAR` 0.5 m past the tail of a body lying along its z, up its up; `test_delver_pay.gd`, `delver_render.gd` (the heap's move is printed) |
| A far shot of a ground-hugger at eye height | The 40 m and 100 m Delver shots were of bare ground: it lies 0.4 m high behind the rock's curve, and head-on it is 3 px | Look down at 35 degrees (and 12 for nearly along the ground), turn its flank to the camera first, print its pixels. At 40 m it is a 39 px streak with pale dots, at 100 m 15 px, which nobody notices: it is found by the glint of its grit and the life sensor's region, not its look |
| A recipe joining `RockLife.ORDER` late | `ORDER` listed `delver` before `limpet` while `DelverBurrows` did not exist; the day it did, the Delver took a home on every veined rock and the Limpet groups after it there moved up one number (and their homes, as the Delver's is taken) | Expect it: a species listed in `ORDER` renumbers the groups of those after it on the rocks it takes homes on (a dead Limpet of a veined rock in a save comes back); say so in the report |
| Float equality in a "has it come up since" test | A brain simulation that surfaced the Delver the very think after it dived saw `surfaced_ago` 0.2 equal `running` 0.2 and kept the dive going | Real surfacings are seconds after the ask: model that (10 s under), as `test_the_mind_cycles_feed_digest_burrow` does |
| A hull far off a rock in a scene test | A dev Delver sent under 20-70 m was demoted about 14 s into the burrow with the hull 400 m above the rock (cause not pinned: its live radius 250 plus `DEMOTE_MARGIN` 100 is short of that from the hull alone) | Keep the hull within 120 m of the rock in a scene test of anything that travels: `test_delver_pay.gd` |
| Adding a body to the world, then placing it | `NpcDirector.promote` added the NPC at the holder's origin and `setup` moved it to its site. Outside, the floating origin keeps *your ship* at that origin: for a step the skitter overlapped your hull, then jumped a kilometre to its site in one step. Your hull reported a touch by creatures ~1 km off and, once, flew off at ~9,900 m/s and broke up (the T6 crash; found by T16's duel probe through `test_ship_pilot`) | Set the transform before `add_child` (`promote` does: `holder.global_transform.affine_inverse() * site.frame() * pose`); any CharacterBody you move far, place before it joins or disable its shape across the move. `test_a_promoted_npc_never_touches_a_hull_at_the_origin` |
| A hand-over that reads the intent that caused it | A burrow ask is still the intent after the burrower hands back (the mind thinks 5 times a second): the crawler sent it straight down again; and off a rock crawler and burrower would swap every tick | The burrower clears a spent `&"burrow"` intent as it hands back; `SurfaceCrawler.burrow_asked` needs a `RockSite`, the locomotor and a `move_to`; `test_burrower.gd` |
| A person's face built from code shapes | The first Wadees (ellipsoids, tubes and remeshing) were rejected: the chin too weak and rounded, "eyes look pasted on, little contour" | Start from a sculpted base mesh (Blender's Human Base Meshes, CC0) and change it in code (`wadee_base.py`) |
| Decimating a body with a vertex group to spare the face | Unweighted vertices are fully protected, so the rest collapsed and the bodies became sticks | Decimate the whole body evenly (`BODY_TRIS` 40000) |
| Re-importing a GLB to rig it without merging | glTF splits vertices along material edges, so the lips came back as an island of their own, cut off from the face's weights | `import_scene.gltf(..., merge_vertices=True)`, and give any unweighted vertex its nearest weighted neighbour's weights |
| Clothes and jewellery taking the weights of the nearest skin | The hand hangs beside the belt and skirt: a belt coin went with the hand and stuck out as a spike, and a skirt flap went with the chest | Take weights from the body without its arms (the "trunk"). An island follows the arm only if it is a ring whose middle lies on an arm bone (within 0.035 m) |
| Cloth weighted vertex by vertex | A long skirt tore between the legs at every stride, where neighbours flipped from one thigh to the other | Smooth the weights along the cloth (30 passes for a skirt, 8 for a top), and give 40% of any leg pull to the hips. A running stride still stretches a long skirt: that needs skirt bones or cloth |
| Calling a clip by the library's name | `Walk_Loop` was "not found": Godot drops the `_Loop` ending on import and loops the clip | Play `Walk`, `Idle`, `Jog_Fwd`; the probe prints the list (`AnimationPlayer.get_animation_list()`) |
| Blaming the copy for a strange motion | The run looked like a crouch with legs split under the long skirts. Hips and feet, compared frame by frame with the library's own figure, matched within a few centimetres: the library's `Jog_Fwd` is a fast run, about 5.9 m/s | Render the library's figure in the same clip, compare numbers frame by frame, then judge the copy |
| A probe's view not looked at | Two stand points (north 33 and 37) were inside the north court's houses, so the 25-Wadee reading (98 fps) was taken facing a wall. With all 25 in view it was 80 | Look at every shot before trusting the reading taken there; stand on open ground (the east bank) |
| A spot held by a behaviour the brain dropped | The brain never tells a behaviour it has been switched away from, so a Wadee pre-empted on the way to a bench kept the seat claimed and nobody else could sit there | One claim per person: `WadooSite.claim`/`take_spot` release the person's old claim first, and every errand's `start` releases; a behaviour never assumes its `done` runs |
| A seat inside the path grid's margin | `WadooPaths` keeps every cell 0.2 m clear of a bench, so a route ended at the nearest open cell and sitters sat half a metre in front of the bench, in the air | The site's `route` adds the spot itself as a last point when it is within `LAST_STRETCH` 1.2 m of the route's end |
| Sitting straight from a walk | The mind asked for `sit` and the look cut from `Walk` to `Sitting_Idle`: a Wadee popped onto the bench, and a second think cut `Sitting_Enter` short | `WadeeLook` plays `Sitting_Enter` from any non-seated clip and holds the seated clip asked for until it ends (`SEATED`, `_after_sit`); `test_sits_down_once_and_stays_seated` |
| A director too small for a town | The exterior `max_live` was 32, shared with rock herds: a full town and one herd would have left Wadees asleep in the middle of the street | `max_live` 40; count every population that can be awake in one place |
| A probe's spot view on the spot's facing side | The Glassworks' spots face its door, so standing "in front" put the camera inside the workshop | Look at every shot; a negative distance in `wadoo_play.gd` `SPOT_VIEWS` stands behind the spot |
| A person's trait outranking their own lines | The queen grieves (`#grief`, rank 20 + its conditions) and her lines were under the role `@queen` (10): she greeted you as a mourner | A named person's lines go under their name (rank 100); give equal-rank lines that must not cycle a condition that tells them apart (`met_queen` on the hunt lines) |
| A room's empty added and the model not re-exported | `WadooRooms.mark(&"hall", "sit")` was null: the script had the new empty, the GLB did not | After any change to `wadoo_rooms.py`, export again, copy the GLB in and `--import`; `test_wadoo_hall.gd` reads every mark |
| A dais the walkers stand on but you fall through | The dais was only drawn: the queen's feet were 0.3 m over the slab a ray met, and you would have walked into it | Boxes you stand on are `floor_` empties: solid to you, never in the walkers' grid; their height is `WadooRooms.RAISED` |
| A probe standing you on the terrain inside a building | `_stand_far` puts you on the terrain's height, under a building's floor slab | `wadoo_play.gd` `_site_look` stands you on `WadooSite.ground` (the room's floor) |
| A test that a ray down meets the floor, in a furnished room | `test_every_shell_has_a_floor` met the hall's basin, a body of the room's own, and called it no floor | Count a room's bodies (a `Room_*` parent) as something met; the lowest ray still finds the floor |
| A guard who gives way | You walked up to Oru to talk, `give_way` stepped him back from you through the queen's doorway (open on the grid, door shut or not) into the leaf, and the Interactor met the door, not him | A Sunguard at their post holds it (`ctx.extra.holds_ground`); step-aside spots (`nearby`) never lie in a room the walker is not in (`WadooSite.room_at`) |
| A wall cut into pieces across, not along | `BrickShell._pieces` cut a wall at every hole's sides and stacked the pieces under each hole: a window over a door made a "below the window" piece down across the doorway, so a brick pier stood in the queen's door | Each upright strip between cuts leaves every hole over it open (`test_a_window_over_a_door_leaves_the_doorway_open`); look into a doorway from both sides in the real scene |
| A room lit like the street | Four lamps at 1.6 lit the hall's pale walls as bright as the desert outside; a `ReflectionProbe` for the sky's light barely changed it | Light a room with few, weak lamps (`WadooRooms.LAMP_ENERGY` 0.8) and look at it at eye height before and after |
| Weather through walls | The desert's sand streaks are particles round you: they blew through the hall as if it were open ground | `BlowingSand.sheltered` (the flight scene's `_indoors`, from `WadooSite.room_at`) stops the sand while you are in a room; anything weather-like needs the same |
| A probe that stands you beside a walking NPC | `wadoo_play.gd` put you 1.8 m from Lio as she walked to work; nothing told her to stop, she was 3 m off before the Interactor looked, the armlet stayed in your hands, and full hands then found neither the lily nor the memorial | Walk up as a player does (`wadoo_play.gd` `_walk_up`: steps at 1.7 m/s toward where they are now), so `give_way` and `greet` stop them; read a later failure as maybe caused by an earlier one |
| Furniture's margins closing a small room | In the 6 x 4 m home the table, three stools and a shelf, each widened by `ROOM_SOLID_CLEAR`, walled the west half (the loom, a bedroll, a corner, two stools) off from the doorway. The household took their spots and stood idle in the street | Lay a room out with passages at least 0.8 m wider than the margins on both sides; `test_every_spot_inside_is_reached_from_the_street` routes from the street to every spot in a room. To see why one fails, print the grid as ASCII over the room's frame. The near stool went; two stand at the table's ends |
| Furniture left out of the walkers' grid | To open the home, stools were made solid to you only: routes then crossed them, and in the game a Wadee walked through one sitting there | Never take a seat out of the grid; move or remove furniture instead, and look at the shots for people overlapping |
| A stay that eases its own need | Seated at home, the need for home eased, and in 10 to 20 s `mourn`, `talk_pair` or `rest_shade` outscored `go_home`. The room emptied before you could see it | A stay holds its score while it is there (`go_home` returns 1.0 while `acting()` in a room, as it did indoors). Watch for 60 s in the game what the brain does after they arrive |
| A probe that turns the town while you stand in a home | You were between the household and their door, so they cowered in the street (`cower`, rightly) and never ran in | Turn the town from the street (16 m out from the door), then walk in |
| Tests that assumed one room, or a door on every open shell | `test_wadoo_hall` and `test_place_field` failed when the home and the Glassworks opened | Rooms with a door that swings are listed (`WadooRooms.DOORS`); a test of a room names its room |
| Running a list of tests with `-gtest=a,b` | The `.gutconfig.json` dirs still ran: the whole suite, 48 minutes | One `-gselect=<file>.gd` per run |
| Chances from a hash of the time | The Sunguard's 50% roll used `WadooErrand.roll(ctx, salt)` (the time and a salt, through a golden ratio): checks 4 s apart drifted about 0.06, so ten chances in a row gave one roll | Dice that must be independent come from a `RandomNumberGenerator` of the behaviour's own, seeded in `start` (`fight_ranged._dice`); keep the hash for a person's fixed nature (`nature`) |
| `trait` as a name | GDScript 4.5 reserves it: "Expected expression as the function argument" at the call, not the declaration | Call it something else (`nature`) |
| A new `class_name` used at once | Another script naming `SunBolt` failed "Identifier not declared" until the editor had scanned it | After adding a file with a `class_name`, run `godot --headless --path . --import` before the tests |
| A held prop turned by reasoning from the hand bone's axes | The wrist is bent in the clip: "up out of the fist" leaned the staff 40 degrees across her back, its head behind her own head, hidden from the one she aimed at | Measure the turn from the clip (`test/probes/wadee_poses.gd` prints `HAND_TURN` for a wanted lean in the look's frame), then render from the front and the side |
| A knockback for a big hit | `Hit_Knockback` lays a Wadee flat by 0.3 s and there is no clip to rise, so a live one would pop up standing | A live hurt is always `Hit_Chest`; only death goes down |
| A body that should lie, left to the director | The ledger's dead are never wanted, and a review (every 0.25 s) demotes what is not wanted: a Sunguard shot down went back to the pool at once, and the probe then aimed at the pool's parking place in the sky; a dead Limpet or Delver outside vanished within 0.25 s, so its `CORPSE_FOR` 20 s never ran | `Npc.lies_where_fell()` keeps a corpse (dead, its `down_left` not yet run out) while its source offers its record: a person until the town sleeps (`down_left` INF), any other creature for `CORPSE_FOR` (`test_npc_death.gd`'s corpse tests). `amend` keeps the ledger's dead from waking, so it lies its time, goes, and is never woken again |
| A burst at your own chest | A bolt hitting you burst full size 0.3 m from the eye and hid a sixth of the view | `SunBolt.ON_YOU_FLASH`: on the avatar the burst is a quarter size; a hit is told by the red edge and the jolt |
| Waking where you fell, on a world | The spec said so; the game wakes you aboard your ship after any blackout outside (health and damage §7.2). The fight probe then aimed from inside the ship, 5 km off in engine space | Read the rule in the code (`flight_test._rescue`); a fight probe mends you in its `hurt` handler except for the blackout it means, then walks you back out |
| A distance to a thing on high ground measured through the air | `EdelweissField` compared the viewer's position with the patch's point on the sea-level sphere: a summit 435 m up was past the 220 m reach at any distance, and nothing ever stood (`cells=121 standing_cells=0`) | Ground distance is the angle between the two directions from the centre times the radius (`EdelweissField._along`); print what the field sees (`debug_line`) when a probe finds nothing |
| The avatar taken as "where the player is" while aboard | Its body sits in the ship's interior, which is nowhere in the world; a field keyed on it saw the player 1 km from where the ship was | Use `universe.focus` (the hull aboard, the avatar on foot), as `PlaceField` does |
| A probe camera aimed 0.9 m over a flower | The shot for a deer's back showed sky over a 10 cm flower at 1.5 m | Give the probe's aim height as a variable (`kindl_deer.gd` `_aim_up`), and look at every shot |
| Blender's default scene in a render script | `--factory-startup` keeps the default 2 m cube, which hid the figure in every frame | Remove or hide `Cube` (and the library's `Icosphere`) before rendering |
| A model's vertices painted by index | `krampus_base.py` painted each part's vertices as `bm.verts[v0:]` after the part was built. Blender's `create_uvsphere` frees vertices and later new vertices fill the holes, so a hoof took a hand's weights and colour and the render showed long striped planks in every pose, and 205 vertices were unpainted and unweighted (found by listing stretched edges per bone and the colour slots of mixed faces) | Remember the vertices that exist before a part (`Mark`: a set of them) and paint exactly the new ones; clear a vertex's weights before setting them; at the end give any unpainted vertex its nearest painted neighbour's weights and colour (a k-d tree) |
| A palette UV of 0 | A vertex nobody painted sampled the left edge of the palette, which wraps to the last slot; with a magenta spare slot it showed as purple spots on fur and claws | Paint every vertex (above); give spare slots a neutral colour, never a loud one; print the count of vertices under u 0.02 as a check |
| A creature's fur judged from front-on only | The first stalker (a hunched silhouette seen front-on) read as thin and human-sized; the owner asked for it bulkier, and the middle of the body was empty (the upper half seemed to float) | Render side, back and three-quarter views before showing; give a gaunt body a belly tube between pelvis and ribs; make limb and torso widths constants (`GW`, `LW`) so a bulk change is one edit |
| A death clip made by tipping the hips alone | The first `Death` left the stalker half sitting with one arm to the sky: spine and chest kept bending forward and the arms hung perpendicular | Zero the spine, chest and head bends and swing the arms to the ground for a fall onto the back; look at it side-on in the game, not only front-on |
| A probe saving frames through the screenshot helper | `_shot` settles half a second per frame, so a "0.1 s apart" strip was really 0.5 s apart | A motion series grabs the viewport straight (`get_viewport().get_texture().get_image()`) one frame after the other and waits real seconds between; move stalkers each frame by their velocity so a walk crosses the view |
| A forest creature shown on open snow | The first stalker shots stood on frozen open ground and the owner asked for the forest | Choose the spot by search: `krampus_render.gd` `_forest_at` scores each track point by the share of the ground ahead under `WorldTerrain.in_forest` |
| A behaviour that fails to parse and no test loads | `NpcBehaviours.make` loads a file when first asked, so a type error in `fall_back.gd` (`var away := ctx.position - (a if b else c)`) passed `--import` and every other test | A test that makes every behaviour the species lists (`test_every_behaviour_exists...`), run after writing any behaviour; type a Variant-from-ternary as `var from: Vector3 = ...` and a loop over an array as `for s: float in [...]` |
| `git add -A` after a Godot `--import` | The import extracted 274 villager textures into `assets/kerzental_folk/` (and a stray `.uid`); they were committed with the work | Add by path, never `-A` over `who-knows`; read `git status` before a commit; `git clean` the extracted textures |
| Editing skills by a path that is the main checkout | A `cd` to `D:/git/whoknows/.claude/skills` edited the main checkout's skills, not the worktree's, and the commit missed them | Edit by a path under the worktree (`git rev-parse --show-toplevel` first) |
| A hunt tested with you aboard | An avatar inside the ship is on the ship's stimulus bus, so no creature outside ever sees you and the pack prowled for 75 s | A play probe steps you out on foot (`_avatar.enter_field(_starter.outside, ...)`, as `land_render.gd` does), stands you off from where the nearest stalker is now, and heals you each frame |
| Standing off from a pack's home | A pack walks its circuit: by the time the probe stood the avatar 38 m from the pack's middle, the nearest stalker was 62 m off and never saw you; a pack walking away from you does not turn (cone 140 degrees) | Place yourself from the nearest stalker's position at that moment, and read the log's distances before blaming the mind: one run in three is a miss |
| `ctx.ease` in a site's `fill` | `Brain.think` sets `ctx.needs` only after the site's `fill`, so `ctx.ease(&"fear", ...)` there changed nothing: Kindl's deer and the stalkers stayed afraid for ever (a stalker pack whose mate died fell back for 150 s and the siege's wave stood 35 m off) | A fill that changes needs gets them first (`ctx.needs = npc.brain.needs`, as `KindlDeerSite.fill`); test with a real `Brain` (`test_kindl_deer_site.gd`) |
| "Stalker near" ahead of "in the inn" | A person who had made it into the inn with a stalker at the door was never counted saved (the fear branch won), then was clawed and the siege reset when a key one died | Check the safe place first (`KerzentalSite.fill`: `in_inn` before `stalker_near`); a test with a stalker standing on the door |
| Circling prey that runs | `ring_in` walks a ring at 3.3 m/s round what it hunts, which is right for you and wrong for a villager at 2.7 m/s running for a door: nobody was ever caught | With `ctx.extra.prey` go straight at them at a run; test that `ring_in` beats `siege_march` and `stalk` is 0 |
| Standing the probe in the doorway | The play probe put you at the inn's door: the people could not get in, were clawed outside and the siege reset (a key one died) | Stand where the people do not go (`krampus_siege.gd` stands at the square's street mouth); read the log's distances before blaming the mind; look at every shot (one stood inside a market stall) |
| One sighting not shared | Each stalker only knew what it saw itself, so a pack did not hunt as one and a shot from out of sight told nobody | `KrampusSite` keeps the pack's last sighting (`sighted`, `pack_sees`, `hunt_for`) and a wound sends it to the shooter; behaviours read `ctx.extra` for it |
| A claw timed to the same think as its swing | A bite lands at once while the clip's strike is 0.28 s in | The behaviour swipes first (`&"swipe"`, the clip) and bites 0.25 s later (`&"bite"`, the body delivers it) |
| A bite's reach measured from the body's middle | `Npc.bite` measures from the middle (height/2 = 1.45 m up) to your feet, so reach 2.2 m is only 1.65 m along the ground | Species `bite_reach` 2.6 for a 2.9 m creature (about 2.0 m flat); say which when tuning |
| `hash(string) & 0xFFFFFF` as a random number | Godot's `String.hash` changes almost only its high bits between near strings: every cell and herd of Kindl got nearly the same number, and every herd was a lone stag (found by the probe's herd list) | Seed a `RandomNumberGenerator` with the hash and take `randf()` (`KindlHerds.unit`); print the spread of a recipe's numbers in a test or probe |
| Trusting `PlaceField.ground_fn(e, n)` to stand over (e, n) | It returns the true 3D point of the curved ground in the place's frame: its x and z differ from the east and north asked by the world's height over its radius (4.8% at 330 m on a 7 km world). A `GroundWalker` that stood on `ground(p)` and read its position back ran away outward by 5% a step: 53 m/s and rising, deer in the air and under the snow. The oasis and the village are low and never showed it | A site on high ground solves for it (`KindlDeerSite._corner`: ask again nearer in, three rounds) and returns `Vector3(east, y, -north)`; `test_kindl_deer_site.gd` steps ground to ground 20 times and checks it does not drift. Track one walker per frame in the probe (`kindl_deer.gd` `_track`) when speeds look wrong |
| Reading a creature's speed from `npc.velocity` | `GroundWalker` writes `velocity` as displacement / delta, so a position jump shows as 50-900 m/s while the creature is fine, and a runaway looks like a rising speed | Compare local positions between frames and the site's ground under them (`kindl_deer.gd` `_describe`) |
| A probe camera at eye height on a slope | 14 m uphill of a deer on a 20 degree slope the camera was under the snow; the "brightest of N views" then picked it | Put the camera at eye height over the site's own ground, and reject bearings with a physics ray blocked before the creature |
| A new `class_name` in a file the scene uses | The probe loaded the scene script, which failed to compile ("Could not find type"): it fell back to a bare Node3D and the probe hung | `godot --headless --path . --import` after adding any `class_name`; read the first lines of a probe log |
| `_ready` in a Node you add | A helper named `_ready() -> bool` broke the scene's compile ("signature doesn't match the parent") | Never name a method like an engine callback |
| A second probe started while the first still runs | Two windowed Godots, and both readings are wrong | Stop yours by process id before starting another; wait for the run's own end, and use `run_in_background` with a Monitor on its log |

## Not built yet (plan for it; don't assume it works)

- **Memory beyond health.** `NpcLedger` keeps the dead and the wounds of the sleeping (through
  `NpcDirector.amend`); nothing else about an NPC is remembered when it sleeps.
- **A dead droid, and repairs by others.** Short of its ship being destroyed, the droid is only
  ever knocked out; the repair torch brings it round.
- **Local avoidance.** A walker does not plan round people: a droid heading through you steps
  aside (`give_way`) and tries again, and a player standing still in a doorway blocks it.
  `GroundWalker` only eases off a neighbour within `PERSONAL` 0.6 m, onto open ground.
- **Ladders and upper storeys for walkers.** `DeckPaths` joins one storey only.
- **Interactions** beyond talking; the hose; carrying an NPC.
- **Sound outside** (never, by the style guide) and **sensors** (`LifeContacts` for the bridge
  computer).
- **Hunters and combat** beyond `defend` (which only bites back) and the Sunguard's ranged fight
  (`fight_ranged`: they never hunt you past their walls), and NPC wingmen or crew at a helm. `ShipPilot` is the ship computer's pilot, not an NPC: it has no
  `NpcRecord`, and a hostile carries no crew (hostile ships spec, call I).
- **The frame budget on the target PC.** Measured 1.2 ms for 32 + the droid on a shared 2.1 GHz
  Xeon; unmeasured on the GTX 960 machine.
- **People, beyond Wadoo's first stage.** The Wadees live in Wadoo (§ *worked examples*), but:
  - their homes' rooms and the Glassworks are stage 5 (talking, the audience, things to do, harm
    and the Sunguard's fight are built);
  - finger bones: a Sunguard holds the staff in an open hand;
  - the Wadees fight only you on foot: nothing makes them fight a creature or a ship (a ship's
    turret can still be sent after one, as after any NPC outside);
  - lighter meshes for distance: a model is 55–65k triangles; the town still runs at 132 fps
    (GTX 960) because a Wadee is one draw call and far motions step at 15 Hz;
  - indoors: the queen's hall is a room; a Wadee who goes home is still hidden, not inside one;
  - doors in the walkers' grid are always open: the grid is built once per layout, so a walker
    could route through the hall's shut door (none does: the queen lives inside and nobody else
    goes there).
