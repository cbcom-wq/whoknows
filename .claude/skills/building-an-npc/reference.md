# NPC building reference

The facts behind `SKILL.md`, checked against the code on 2026-09-26 (bases' vibrations and
`RockLifeSource.quiet` added 2026-10-09; the Limpet, the Glinter and `RockLife` 2026-10-19). Paths are relative to
`who-knows/` unless they start with `docs/` or `.claude/`. If a name here no longer exists,
trust the code and fix this file.

## Files

| File | What |
|---|---|
| `src/npc/npc_record.gd` | `NpcRecord`: `id`, `species`, `site`, `home` (site frame), `seed`, `herd`; `make(...)` |
| `src/npc/npc_species.gd` | `NpcSpecies extends Resource`, every field `@export` |
| `src/npc/npc_catalog.gd` | `NpcCatalog.load_from_dir("res://data/npcs")`, `get_def(id)`, `register(def)` |
| `src/npc/npc_director.gd` | `NpcDirector`: promote, demote, pool, think schedule, LOD, herds |
| `src/npc/npc.gd` | `Npc extends CharacterBody3D` |
| `src/npc/npc_site.gd` | `NpcSite`: what a place tells its NPCs |
| `src/npc/npc_context.gd` | `NpcContext`: all a behaviour may read |
| `src/npc/intent.gd` | `Intent`: `move_to`, `face`, `speed`, `action`, `leap_to` |
| `src/npc/brain.gd`, `behaviour.gd`, `npc_behaviours.gd`, `curves.gd` | the mind |
| `src/npc/perception.gd`, `npc_memory.gd`, `stimulus.gd`, `stimulus_bus.gd` | the senses |
| `src/npc/locomotor.gd`, `deck_walker.gd`, `deck_paths.gd`, `surface_crawler.gd`, `zero_g_drift.gd` | movement |
| `src/npc/npc_looks.gd`, `droid_look.gd`, `skitter_look.gd`, `legged_gait.gd`, `limpet_look.gd`, `glinter_look.gd`, `delver_look.gd` | looks |
| `src/npc/npc_debug.gd` | the F4 overlay |
| `src/npc/populations/` | `ShipCrew` + `ShipSite`; `RockLife` (every species on a rock) + `RockHerds`, `GlinterNests`, `DelverBurrows`, `LimpetBeds` (recipes) + `RockSite` + `RockLifeSource`; `DevCreatures` (F10) |
| `src/ui/creature_panel.gd` | `CreaturePanel`, the F10 dev panel |
| `data/npcs/*.tres` | species |
| `test/probes/` | `npc_probe.gd` (frame time), `droid_render.gd`, `skitter_render.gd`, `limpet_render.gd`, `glinter_render.gd`, `glinter_leap.gd`, `delver_render.gd` (not run by GUT) |

## Species fields (`NpcSpecies`)

| Group | Field | Droid | Skitter |
|---|---|---|---|
| Body | `size` (longest side), `height`, `width` | 0.55, 0.55, 0.5 | 1.3, 0.6, 0.75 |
| | `mass` (for bumps, kg), `top_speed` (m/s at speed 1) | 40, 1.8 | 90, 4.0 |
| | `locomotors` (first is active), `look`, `move_sound` | `deck_walker`; `droid`; `droid_whir` | `surface_crawler`, `zero_g_drift`; `skitter`; none |
| Senses | `sight_range`, `sight_cone_deg` (whole cone), `dark_sight` (share, outside), `near_sense` | 8, 140, 1.0, 3 | 40, 220, 0.33, 2 |
| | `feels_vibration`, `hears`, `feels_shake` (0–1), `light_response` (−1 flees … +1 drawn) | 0, 1, 1, 0 | 1, 0, 0, −1 |
| Needs | `needs` (rise/s), `need_start` (`Vector2` range) | duty .02, charge .004, curiosity .01, fear 0 | hunger .006, company .01, curiosity .008, rest .003, fear 0 |
| Mind | `behaviours`, `behaviour_weights` (missing = 1) | 8 behaviours | 10 behaviours; `defend` 1.2 |
| Health | `max_health`, `knocked_out_for` (s; 0 = it dies), `wake_health` (share) | 60, 60, 0.25 | 40, 0, — |
| Disposition | `fear_of_player`, `curiosity_about_player`, `hostile_to_player` (true only for a species that attacks the player: it makes beds refuse within 40 m) | 0.1, 0.6, false | 0.5, 0.4, false |
| World | `population`, `live_radius` (0 = site-wide), `fade` (whole within x, gone past y) | `ship_crew`, 0, (0, 0) | `rock_herds`, 350, (250, 300) |
| | `interactions` | empty | empty |

The body's collider is a capsule sized from these: upright if `size ≤ height × 1.3`, lying along
local z otherwise. Origin at the feet; up is local +y; forward is −z.

**Fields added for the rock creatures** (`NpcSpecies`, group *Bite and drain*), and the two species that set them:

| Field | Default | Skitter, droid | Limpet | Glinter |
|---|---|---|---|---|
| `bite_damage` (hp), `bite_push` (N·s), `bite_reach` (m, from its middle) | 15, 40, 1.6 | default | 0, 40, 1.6 | 8, 25, 0.8 |
| `drain_rate` (QE/s), `drain_reach` (m) | 0, 0 (drains nothing) | default | 0.4, 5 | default |
| `shy_of_drills` | true | default | false | true |
| `grips_bases` | false | default | true | false |

| | Limpet | Glinter | Delver |
|---|---|---|---|
| `size`, `height`, `width` (m); `mass`; `top_speed` | 0.3, 0.15, 0.3; 8; 0.25 | 0.25, 0.18, 0.2; 6; 3.0 | 3.0, 0.4, 0.5; 120; 1.2 |
| `max_health`, `knocked_out_for` | 15, 0 | 20, 0 | 60, 0 |
| `locomotors` | `surface_crawler`, `zero_g_drift` | same | `surface_crawler`, `burrower`, `zero_g_drift` |
| `sight_range`, cone, `dark_sight`, `near_sense` | 20, 360, 1.0, 0 | 6, 360, **0.85**, 1.5 | 10, 220, 0.33, 2 |
| `feels_vibration`; `needs` | 0; appetite .01, fear | 1; fear | 1; hunger .004 (starts 0-0.25), fear |
| `behaviours` | `cling`, `creep`, `sip` | `lure`, `ambush`, `hide` | `feed`, `delve`, `dive` |
| `fear_of_player`; `shy_of_drills` | 0; false | 0.3; true | 0.2; true |
| `population`, `live_radius`, `fade` | `limpet_beds`, 100, (70, 95) | `glinter_nests`, 150, (110, 140) | `delver_burrows`, 250, (180, 230) |

## Health and death (`docs/superpowers/specs/2026-09-29-health-and-damage-design.md` §6)

| API | Does |
|---|---|
| `Npc.health` (`Health`), `take_damage(hp)`, `receive_hit(hit)` | a hit touches, shoves, takes `hit.damage`, raises fear by the share lost, squashes the look for `FLINCH_FOR` 0.15 s |
| `Npc.down`, `is_dead()`, `revive(fraction)` | at 0 hp: dead (on its back, `CORPSE_FOR` 20 s, shrinks over the last 1 s, then demoted; `review()` keeps it while its source offers it, `lies_where_fell`) or knocked out (slumped `SLUMP` 70°, up after `knocked_out_for` at `wake_health`, or at once by `revive`) |
| `Npc.bite()` (species `bite_damage`, `bite_push`, `bite_reach`) | the body's bite, asked for by an intent with action `&"bite"`; the hit is kind `&"bite"` |
| `Npc.sip(dt)`, `Npc.sipped` | the body's sip, asked for by an intent with action `&"sip"`: a hit of kind `&"sip"` with `drain` = `drain_rate × dt` to the avatar if it is within `drain_reach` of the creature's middle, else `site.sip_source(npc, dt)` (a base's store). `sipped` is the running total since it woke, for the husks |
| the `&"sip"` hit | `Hit.drain` (QE asked) and `Hit.drained` (QE given, written by the receiver); `Avatar.receive_hit` drains `suit_cell.drain(...)` on a spacewalk within `Avatar.SIP_CAP` 1.2 QE/s for all Limpets together (a budget, `refill_sip`); `SuitCell.drain(qe)` takes up to `charge` and returns it. A dry suit goes home by `Suit.home_step`. A Limpet never drains the ship's store |
| `NpcLedger` (`mark_dead`, `is_dead`, `set_health`, `health_of`, `to_dict`) | one per game (`flight_test.npc_ledger`), given to every director; `NpcDirector.amend` returns null for the dead; `demote` writes wounds; `promote` reads them. Saved as `"npcs"` |
| a ship's end (`flight_test._kill_aboard`) | every live NPC of `ship.npc_director` and every record of each of its `sources` is `mark_dead` in the ledger, the droid and dev creatures too, before the ship goes. Items aboard not held are freed |
| the `&"blast"` hit (`CoreBlast`) | a hit like any other at `receive_hit`, `hit.damage` = `CoreBlast.damage_at(d, scale)`: 400 hp at the core, linear to 0 at `RADIUS` 120 m × scale (`SCALE` 0.5..2, a starter's about 1). NPCs outside only (`_outside`: an NPC with `inside` is skipped), and it shoves them `PUSH` 0.5 N·s per hp. A Delver (60 hp) dies within about 102 m of a starter's core |
| `ctx.extra[&"hurt_ago"]` | seconds since it was last hurt, for a behaviour to read |
| a person's look (`Npc._poses_itself()`: the look has `hurt`) | the look moves itself: `take_damage` calls `look.hurt(taken / max)` instead of the squash, and `_pose_look` never turns or squashes it. Dead, it gets `act(&"dead")` (its own fall), `down_left` is `INF` and `set_solid(false)` (you no longer walk into it); `lies_where_fell()` is true, and `NpcDirector.review` keeps it live while its source still offers its record (the ledger's dead are otherwise never wanted, so a review, every `REVIEW_EVERY` 0.25 s, demotes them at once: a creature's `CORPSE_FOR` 20 s on the ground does not happen in the game). Test: `test_npc_death.gd` `test_a_person_tells_their_place_staggers_and_lies_where_they_fell` |
| `NpcSite.wounded(npc, hit, taken)`, `NpcSite.shoot(npc)` | the body tells its site of a wound that took health (`receive_hit`), and an intent with action `&"shoot"` asks the site to send the shot (`Npc.think`); both do nothing by default. Wadoo's site turns the town on a wound from anything but an NPC, and sends sun bolts |
| `NpcDirector.targets`, `Weapons.TARGETS`, `Weapons.npc_id(record.id)` | the exterior director joins each promoted NPC to the weapons group as `npc:<record id>` and takes it out on `demote` (ship weapons spec §4.1); the interior director's `targets` is false. A turret's phaser bolt arrives at `receive_hit` like any other hit: **55 hp a light bolt (15 before hostile ships T16), 120 a heavy** (`WeaponValues` damage). `Weapons.usable` is false for a dead NPC (`is_dead()`), so it leaves every turret's choice and, 2 s on, the fire-control list; a knocked-out one is still a target. Test: `test_npc_director.gd` (`targets`) |
| `behaviours/ambush.gd` | a reflex that springs: you within `AMBUSH` 5 m (`ctx.position` to `ctx.player`) and fear under `CALM` 0.4 -> first think `Intent.idle(&"leap")` with `leap_to` = you; then within `bite_reach + 0.3` one `&"bite"`, else `&"lunge"`; done after the bite or `GIVE_UP` 4 s. The bite sets its fear to at least `AFTER_FEAR` 0.8 (so `hide` follows and the nest re-arms as it fades), and a give-up raises it by `GAVE_UP_FEAR` 0.3 so a miss does not spring again every 4 s. `GlinterLook` shows its eyes for `leap`, `lunge` and `bite`. `test/probes/glinter_leap.gd` is the leap check (20 tries, reach and bite), `glinter_render.gd` the renders |
| `behaviours/defend.gd` | the template for an NPC that fights back: a reflex scored from `hurt_ago`, fear and the player's distance, `Intent.go(player, 1.0, &"lunge"/&"bite")`, given up past 6 m or when calm; weight it over `scatter` |

NPCs heal `HEAL_RATE` 0.1 hp/s after `HEAL_AFTER` 10 s, only while live.

## Contracts

**A source** (anything in `NpcDirector.sources`): `records(director) -> Array` of
`[NpcRecord, NpcSite]` it may make live now. Called every `REVIEW_EVERY` (0.25 s).

**`NpcSite`:** `id`; `frame() -> Transform3D` (site to engine; outside, a node that the floating
origin moves); `gravity(local) -> Vector3`; `alive() -> bool`; `start_pose(record, time) ->
Transform3D` (site-local, feet on the ground; while `alive()` is false the `Npc` steps nothing
until the director's next review demotes it); `tint() -> Color` (the look's colour; default
`SpacePalette.UNTINTED`); `fill(ctx, npc)`. Hooks the body calls, each a no-op by default:
`died(npc)` (it died for good, after the ledger is marked; `RockSite` drops a Limpet's husks, and a Delver's shard and grit), `surfaced(npc)`
(it came up out of the ground: `Npc.surfaced()` calls it; `RockSite` pays a Delver's grit and shard), `sip_source(npc, dt) -> float` (QE the
place's own store gives it over `dt`; `RockSite` asks a base) and `group_seed(record) -> int` (the seed of
its group, given to a look that has `set_group_seed`: a nest's glints flash together).

**`Locomotor`:** `id`; `enter(npc)`; `step(npc, intent, delta)`; `exit(npc)`; `handover(npc) ->
StringName` (`&""` to stay); `grounded() -> bool`; `shoved(npc, dv)`.

**`Behaviour`:** `id` (from its file name), `reflex`, `threshold`, `min_time`, `weight`,
`started`; `score(ctx) -> float`, `start(ctx)` (call `super(ctx)`), `think(ctx) -> Intent`,
`done(ctx) -> bool`, `running(ctx)`. Static helpers: `flat_distance(a, b)`,
`farthest_from(points, from, fallback)`, `player_at(ctx, seconds)`.

**A light** (group `StimulusBus.LIGHTS`): `light_reach() -> float` (0 while off),
`light_cone_deg() -> float` (whole cone; 360 all round), `light_origin() -> Transform3D`
(shining along −z), `light_kind() -> StringName` (`&"lamp"`, `&"flare"`). `HandLamp` and `Flare`
answer them.

**A look:** a `Node3D` from `NpcLooks.build(look, variety, inside, tint, fade)`; optional
`act(action)`. The `Npc` calls `act(intent.action)` every think; `ZeroGDrift` calls
`act(&"puff")`.

## The brain (`Brain`)

- Each think: needs rise by `species.needs[n] × dt`; every behaviour scores (`× weight`); a
  reflex at or over its `threshold` wins at once; otherwise the best ordinary one, the current
  one's score × `STICK` (1.25). A behaviour younger than its `min_time` and not `done` is kept,
  unless a reflex fires. A behaviour that is `done` but still wins starts again.
- `brain.scores` holds the last think's scores (the overlay shows the top three).
- `Curves`: `ramp(x, a, b)`, `smooth(x, a, b)`, `above(x, t)`, `inverse(x)`.

## The context (`NpcContext`)

Filled by the `Npc` (record, species, memory, time, dt, `position`/`forward`/`up` in the site's
frame, `grounded`), then `Perception` (`lit`, `player`, `player_moving`, `extra.flare_moving`,
percepts), then the site's `fill`:

| Site | Fills |
|---|---|
| `ShipSite` | `places.dock`; `spots` (the reachable ones, each + `at`, `since`); `extra.rooms` (`[point, zone]`), `extra.nearby` (step-aside points), `extra.tended` (Callable), `extra.player_zone`, `extra.zone`; fear fades 0.1/s with no touch or sound in 2 s |
| `RockSite` | `mates` (live group mates); `places.shelter` (nearest crater floor, cached) for every species; then by species. Delver: `extra.burrows` (its round, site-local), `places.crystal` (the point it is nearest), `places.burrow` (the next one round), `extra.cycle` (its own 180-360 s from its seed), none of them for a group with no round. Skitter: `places.round` and `extra.graze` (the herd's round, cached per second); company eases near mates; fear fades 0.1/s unless jolted, touched or lit. Limpet: `places.quantum` (your suit within `SUIT_DRAW` 20 m, else the nearest module cell of an awake base within `RAID` 100 m of its bed while a non-base anchor is within `RAID_NEAR` 300 m) and, for a base, `extra.quantum_reach` `BASE_REACH` 4 m |

`ctx.need(n)`, `ctx.ease(n, rate)` (per second over `dt`), `ctx.raise(n, amount)`,
`ctx.recent(kind, seconds) -> Percept`, `ctx.voice`.

## Senses

**Percept kinds** in `NpcMemory` (half-life 6 s, forgotten below 0.05, pruned once over 8):
`Perception.PLAYER`, `LIGHT`, `FLARE`, `MATE_BOLTED`, and the stimulus kinds `Stimulus.VIBRATION`,
`SOUND`, `TOUCH`, `SHAKE`. Positions are site-local.

- **Sight:** avatar (group `Avatar.GROUP`) in the same bus's space, within range (`dark_sight` of
  it in the dark outside; lit if near or carrying a light, or in a light's beam), in the cone, one
  clear ray (mask 2 inside, 64 outside). Within `near_sense` the cone and range are ignored.
  Herd mates running `scatter` are noted as `MATE_BOLTED` (panic spreads by sight).
- **Vibration** only through its own rock (`s.site == npc.site.id`) and only while `grounded`.
- **Touch:** `Npc.skin` (avatar, or a rigid body moving ≥ 1 m/s against it) and `receive_hit`.

**Emitters in the game now** (all `StimulusBus.send`):

| Where | Kind, strength, radius |
|---|---|
| `PlasmaBolt._tell_npcs` | sound 1.0, 15 m; on a rock, vibration 0.8, 40 m |
| `Item.watch_first_impact` (after `Grasp.throw`) | sound by throw speed / 6, 10 m |
| `Avatar._footfalls` (sprinting aboard, every 0.5 s) | sound 0.4, 6 m |
| `Avatar._jolt_rocks` (spacewalk bump > 0.3 m/s) | vibration closing / 3, 30 m, the rock |
| `Ship._jolt_rock` (hull strike) | vibration knock / 4, rock radius × 2, the rock |
| `Ship._blast_rock` (burn over 10 % within 50 m of a rock, 2 Hz) | vibration 0.6, 40 m |
| `MotionCoupling.drive_felt_gravity` (shove changes > 3 m/s² in a tick) | shake, shove / 12 |
| `Base.stamp` (a module's legs landing as it unfolds) | vibration 1.0 (`HabitatValues.STAMP_STRENGTH`), 60 m (`STAMP_RADIUS`), the rock's site: scatters the herds near |
| `Base.hum` (each working drill, every `HUM_EVERY` 3 s) | vibration 0.2 (`HUM_STRENGTH`), 80 m (`HUM_RADIUS`), the rock's site: under `Scatter`'s 0.45, felt but never startling |

Bases give off `VIBRATION` on the rock they stand on (habitat modules spec §8.4): the planting
stamp and each drill's hum, both sent from the base's exterior with the base's `site.site_id`
(its rock's `RockHerds.site_of`), so only that rock's skitters feel them.

**Species that are `shy_of_drills` keep away from a drill** (`RockLifeSource.quiet`, a Callable `(site id, engine point) ->
bool`, wired by the flight scene to `Bases.quiet`; a species that is not shy, the Limpet, is never asked): true when a drill on that rock's base has run
`HabitatValues.QUIET_AFTER` (600 s) and stands within `QUIET_RADIUS` (80 m) of the point. It is
asked **once per record when the rock's `RockSite` is (re)built** (`_offered`, keyed by rock id,
cleared when the rock leaves), never on every review: live skitters never vanish in view, and the
herd is gone the next time the rock comes into detail. No behaviour changes.

`RockHerds.site_of(rock)` names a rock as a site (`&"rock:x_y_z_w"`); vibrations carry it.

## Rock creatures (`docs/superpowers/specs/2026-10-10-rock-creatures-design.md`)

**`RockLife`** (`src/npc/populations/rock_life.gd`) lists every group of every species on a rock.
`ORDER` is `[skitter, glinter, delver, limpet]` and only grows at its end; `RECIPES` maps a species to its
class (`GlinterNests`, `DelverBurrows`, `LimpetBeds`); `SPACING` 30 m; a species whose class is not in the
project yet is skipped. `groups(rock, data, seed)`, `records(rock, data, seed, groups)`, `member_dirs(g, data)`,
`clear_of(data, dir, taken, metres)`. Record ids are `"<species>:<site>:<group>:<n>"` (the skitters' are as
`RockHerds` makes them, pinned by `test/unit/golden/rock_life_skitters.json`); `herd` is the group index.

**A recipe** is a class with `static groups(rock, data, world_seed, taken: Array[Vector3], first_index) ->
Array[Dictionary]` (each `{index, species, home_dir, count, seed}` and its own keys, `crater`, `salvage`) and
`static member_dirs(g, data) -> Array[Vector3]`. Directions are unit vectors in the rock's frame as
`RockDetail` makes them. Its salt differs from every `AsteroidRecipe.cell_seed` salt in use: tiers 0-2, rock
detail 7, herds 11, **Glinter 13**, Delver 17, **Limpet 19**.

**`RockLifeSource`** replaces `RockHerdSource`: one `RockSite` per rock in detail near an anchor, built with
the Callables it holds (`quiet`, `place_salvage`, `base_place`, `base_sip`, `drop`, `count_near`), and
`site_for(rock)`. `POPULATIONS` lists the population ids it offers.

**`RockSite`** (one site for every species on the rock): `groups`, `records`, `dirs` (record id -> the
direction its home was made from), `group_of(record)`, `pose_at(dir)`, `place_nests()`, `add_group(...)`.
Its Callables, all optional (check `is_valid()`), engine-space points, set by the source and wired in
`flight_test._wire_npcs`:

| Callable | Is | Wired to |
|---|---|---|
| `place_salvage(cloud_id, centre, entries)` | registers a nest's real salvage | `SalvageField.add_placed_cloud` |
| `base_place(site_id, from)` | the nearest module cell of an awake base, or null | `Bases.place_of` |
| `base_sip(site_id, point, qe)` | the QE the base gave | `Bases.sip` |
| `drop(kind, at, up, count)` | drops stray items | the flight scene's `_drop` |
| `count_near(kind, at, radius)` | how many of `kind` lie within `radius` | `StrayField.count_of` |

Its hooks (overrides of `NpcSite`): `died(npc)` drops husks (1, and one more per `HUSK_PER_QE` 40 QE sipped, to
`HUSKS_MAX` 4), `sip_source(npc, dt)` (`BASE_RATE` 0.05 QE/s from a base), `group_seed(record)`, and `surfaced`
(a Delver's pay: see *The Delver*, below). `died` for a Delver drops one `quantum_shard` and `DELVER_GRIT` 6 `crystal_grit`, behind its tail, with no cap (a windfall). `RockDetail.dir_of(p)` turns a rock-frame point into the direction whose surface
point lies along it; use it, never `normalized()`.

**Bases and the world:** `Bases.sip(site_id, point, qe)` (0 if the base is asleep, has no store, or `point` is
over `Bases.SIP_REACH` 4 m from every module cell centre; else spends from the store, purpose `&"limpet"`),
`Bases.place_of(site_id, from)`. `SalvageField.add_placed_cloud(id, centre, entries)` takes `{index, kind,
variety, pose}` entries (pose relative to `centre`), loads at once if the focus is near, is not saved (the
ledger of what was taken is), and `is_placed(id)`. `StrayField.count_of(kind, at, radius)` counts the ledger's
strays, loaded or not. `ItemLooks.Glint.clock_phase` (a float: lit while `Time.get_ticks_msec()/1000 + phase`
falls in the first `GLINT_FLASH` of a period; null: counts its own time) with `lit_at(seconds)`. The Limpet's
drop is the item `limpet_husk` (a glinting look).

**F10, `CreaturePanel`** (`src/ui/creature_panel.gd`; same place as F6's panel, each shuts the other, group
`CreaturePanel.GROUP`): `1`-`9` ask for the species in `CreaturePanel.ORDER` that the catalogue has;
`creature_asked(index)`; `say(text)` for the last line. The flight scene's `spawn_creature(species)` makes a
group at the crosshair's rock (skitters 3, glinters 4, limpets 6, anything else one; the droid on the deck you
look at, aboard) through `RockSite.add_group`, into `DevCreatures` (a source on each director; not saved;
forgotten once its creature has been live and is not, or its site goes). **Dev ids** are
`"dev:<species>:<n>"`, `n` counting on for the session across every `DevCreatures` and skipping any id the
ledger knows (dead or hurt), so no id is ever reused. Dev groups are indexed from `RockSite.DEV_FIRST` 1000.

## The Delver (rock creatures spec §5; `test_delver_burrows.gd`, `test_delver_behaviours.gd`, `test_delver_pay.gd`)

**`DelverBurrows`** (`src/npc/populations/delver_burrows.gd`, salt `SALT` 17): `groups(rock, data, seed, taken, first_index)` makes one
group on a `RockMesh.Shape.VEINED` rock only, `{index, species, home_dir, count 1, seed, burrows}`: its home is a vein direction
(`RockMesh.in_vein`) clear of `taken` by `RockLife.SPACING`, its `burrows` (`POINTS` 6-10 directions) are the home first, then vein
directions within `REACH` 0.5 rad of it, `GAP` 15 m apart (surface point to surface point; the reach widens a quarter after `TRIES` 40
failures in a row until `POINTS.x` fit). `member_dirs(g, data)` is `[home_dir]`. `round_near(data, dir, rng)` is the same round about any
direction, vein or not: `RockSite.add_group` gives a dev Delver one, so F10 puts a working Delver on any rock. `CYCLE` is
`Vector2(180, 360)` s.

**`RockSite`:** `burrow_points(g)` (the round as site-local surface points, cached per group), `cycle_of(record)` (`lerpf(CYCLE.x, CYCLE.y,
randf)` from `record.seed`, cached), `_fill_delver(ctx, record)`. Pay: `surfaced(npc)` rolls from `rolls`, a `RandomNumberGenerator` per site, `randomize()`d when the site is built
(not seeded from the record: the site is rebuilt on every return to the rock, which would repeat the first roll; a test sets `rolls.seed`): `GRIT` (2, 4) grit always rolled, and a shard when `randi_range(0,
SHARD_ODDS - 1) == 0` (`SHARD_ODDS` 12); the grit is dropped unless `count_near(&"crystal_grit", the rock's centre, cap_radius())` is
`GRIT_CAP` 8 or more, the shard unless one `quantum_shard` already lies within `cap_radius()` (`rock.radius + CAP_MARGIN` 50 m). With no
`count_near` wired there is no cap. Both go to `behind(npc)`: `TAIL_CLEAR` 0.5 m past the tail, up the Delver's up. **Both items are strays**
(the flight scene's `_drop` adopts them into `StrayField`), so they save and unload as any stray; `crystal_grit` is `data/items/crystal_grit.tres`
(15 QE, `0.09 x 0.07 x 0.09`, `stow_class` small, `ItemLooks.crystal_grit`: three lavender splinters in `InteriorPalette.LAVENDER` and `HOLO_DIM`,
solid, and in `ItemLooks.GLINTS`).

**Behaviours:** `feed` (score `Curves.ramp(hunger, 0.3, 0.8)`; to `places.crystal` at speed 0.5 until within `THERE` 1 m, then `Intent.idle(&"eat")`
and hunger eases `EATING` 0.05/s; done below `FULL` 0.1; `min_time` 3), `delve` (score 0.7 when hunger is under 0.3 and `extra.surfaced_ago >=
extra.cycle`; `Intent.go(places.burrow, 1.0, &"burrow")`; done once `surfaced_ago < running(ctx)`, i.e. it came up since it began), `dive` (a reflex,
threshold 0.5, score 1.0 on a `VIBRATION` or `TOUCH` percept within `FRESH` 1 s and at least `FELT` 0.25 sure -- the hum of a drill, 0.2, is not
a reason to run -- while `ctx.grounded`; `Intent.go(Behaviour.farthest_from(extra.burrows, position, position), 1.0, &"burrow")`; done as
`delve`). All three score 0 without the site's round. In the brain they cycle: it eats when hungry, digests, goes under once each cycle and
never while hungry (`test_the_mind_cycles_feed_digest_burrow`).

**Probe:** `test/probes/delver_render.gd` (windowed; `--no-snag`, `--far-only`) shoots `delver_close`, `_closer`, `_sink_1..3`, `_rise_1..3`, `_heap`,
`_heap_close`, `_40m`, `_40m_low`, `_100m`, `_100m_low` and zooms, and sends the Delver over five legs of 30-67 m (into and out of a crater, open
ground) printing whether the 3 m body snags (spec §16). On the start rock (a SHARD, radius 284 m, 6 craters) 2026-10-22: no leg snagged; the
Delver kept 1.1-1.2 m/s on every leg, arrived on all five and never stalled for half a second, so the 1.2 m head collider was not needed
(the crawler reads the ground by rays, not by sliding its collider on the mesh).

## Sensors (NPC foundation spec §22)

- **`ShipSensors`** at `Ship/Sensors`: `universe` (the flight scene sets it), `time` (its clock),
  `add_source(source)`, `contacts(range_m)` (nearest first, cached 0.25 s), `refresh(range_m)`,
  `contact(id)`, `focus_point()`.
- **A source:** `contacts(focus: UniversePoint, range_m, time) -> Array[Contact]`,
  `contact(id, focus, time) -> Contact`. `LifeContacts(stream, exterior director, universe)`:
  one per group of any species in detail, id `&"life:<site>:<group>"`, at its awake members' middle, or its round (a group with none: its home).
- **`Sense.read(profile, focus, target, id, time) -> Contact`**, pure. `SenseProfile.life()`:
  reach 4000, region within 1000, radius 15, offset 7, ping ±10° every 4 s.
  `SenseProfile.salvage()`: 10000, 2000, 75, 50.
- **`Contact`:** `id`, `kind`, `label`, `point` (`UniversePoint`), `precision` (`EXACT`, `PING`,
  `REGION`), `radius`, `km`, `taken`, `fresh_for`.
- **`ContactMarker`:** nearest `MOST` (3); colour `HudPalette.for_kind(kind)` (`LIFE`,
  `SALVAGE`, else `READOUT`); `set_camera(cam)` (null: spacewalk only, through the viewport's
  camera when `telemetry.has_beacon`); `marks` lists what it drew. Mounted in
  `flight_test._wire_sensors` as `ContactsCockpit`, `ContactsChase`, `ContactsSpacewalk`.

## Directors

| | Exterior (`flight_test.gd._wire_npcs`) | Interior (`Ship._make_crew_quarters`) |
|---|---|---|
| Rule | `BY_DISTANCE`: live within `live_radius` of a node in `anchor_group` (`AsteroidStream.SPACE_ANCHOR`: the hull, you on a spacewalk); demoted past `live_radius + DEMOTE_MARGIN` (100) and only if no camera could see it | `BY_SITE`: every record of a live site |
| `max_live` | 40 (Wadoo's 25 all awake at once, and room for herds; over it: farthest out, one warning) | 8 |
| Holder, bus | scene root children; bus `setup(self, _universe)` | `Ship/Interior/Npcs`; bus `setup(interior)` |
| Cameras (for sight and LOD) | chase, canopy, avatar | none (always full detail) |

- Thinking: 5 Hz (`THINK_HZ`), each NPC on its own tick (`think_group`) of a 12-tick round.
- LOD (`set_detail`, nearest camera): under 60 m every tick and every turn; under 150 m move
  every 3rd tick, think every 2nd turn; beyond, every 6th and 3rd.
- `promote` pools by species; `demote` returns to the pool; `amend(record)` is the ledger hook;
  `herd_of(npc)` lists live herd mates; `anchors()`, `live_npcs()`, `could_be_seen(npc)`.
- A record demoted in a review is not woken in the same review.
- A corpse (`Npc.lies_where_fell()`: dead, `down_left` not yet run out) is kept by `review()` while
  its source offers its record, both rules and both directors: a person's `down_left` is INF, a
  creature's is `CORPSE_FOR` (20 s). Past that `_tick_down` demotes it, and `amend` (the ledger's
  dead) never offers it again.

## Movement numbers

- **`DeckWalker`:** `GRIP` 8 m/s², `BRACED_GRIP` 10 (action `&"brace"`), `CORNER` 0.3 m,
  `SLOWING` 0.5, `ARRIVED` 0.05, `TURN_RATE` 4 rad/s. Gravity: `ShipSite.gravity()` =
  `FeltGravity.felt`. Plans with `DeckPaths.path(cell_at(here), cell_at(to))`, replans when
  `move_to` or `ShipSite.version` changes.
- **`DeckPaths`:** no airlock, no fixture cells, no `avoid` cells (the ship passes none); rooms joined only
  through their doorway; one diagonal step past the corner between two quiet fixtures
  (`InteriorLayout.QUIET_FIXTURES`) with open floor all round it -- `DeckWalker` drives it
  straight, 1.3 m clear on the starter; `cell_at(p)`, `floor_point(cell)`, `path`, `distances`,
  `linked`.
- **`SurfaceCrawler`:** `STICK` 0.6 m/s, `SETTLE` 0.05 s, `LEAD` 6, `ACCEL` 10, `TURN_RATE` 5,
  `PERSONAL` 1.2 m, `LOST_AFTER` 0.2 s, `KNOCKED_OFF` 1.5 m/s, `SLIPPERY` 3 m/s, `LEAP_REACH`
  30 m, `STILL` 0.25 m/s, `RECHECK` 30 ticks, `WALL_GAP` 0.45 m. Rays on layer 64 only.
  `mates` (site-local) is set on it for separation. `BASE_LAYER` 1: a species with `grips_bases` also rays layer 1 (a base's body, never a ship's hull: `_ray` drops a hit there without meta `base`). A leap: intent action `&"leap"` with
  `leap_to`; refused if the ray finds nothing within reach. The leap's ray hits rock and the
  avatar (`AVATAR_LAYER` 4: a Glinter's ambush), so a leap can be aimed at a spacewalker.
- **`ZeroGDrift`:** `LEAP_SPEED` 6, `REBOUND` 0.5 m/s (a leap meeting the suit or passing its aim ends, `leaping()`), `TUMBLE` 0.6 s, `PUFF` 0.8 m/s at most once a second,
  `PUFFS` 6 (refilled on every `enter`: per trip off the rock), `LOOK` 60 m, `LANDED` 0.6 m.
- **`Burrower`** (`burrower`; only on a `RockSite`): the mind asks `Intent.go(point, speed, &"burrow")` and `SurfaceCrawler.handover` 
  sends it (`SurfaceCrawler.burrow_asked`: on a rock, the species has the locomotor, `move_to` set). `SINK` 1.5 s (the look drops by
  `species.height`, `Npc.sink_look`), then `Npc.set_solid(false)`, look hidden, `Weapons.leave`; `UNDER_SPEED` 2 m/s along `RockDetail.dir_of`
  directions with no ray; at the target `site.pose_at(data.dir_of(target))` once, `Weapons.join` if the director has `targets`, `RISE` 1.5 s,
  `set_solid(true)`, `Npc.surfaced()` (`surfaced_at`, `site.surfaced`, `look.act(&"emerge")`), and it clears the spent burrow intent and
  hands back to the crawler. `ctx.extra[&"surfaced_ago"]` is the seconds since `surfaced_at` (set at `setup` too). `Npc.setup` makes a
  pooled node solid and drawn again. `test_burrower.gd`.
- **`GroundWalker`** (`ground_walker`; on a world's ground, the Wadees): kinematic, no `move_and_slide`.
  It asks its site (untyped `var site: Variant = npc.site`, so any site with these works):
  `route(from, to) -> PackedVector2Array` (flat [east, north] points), `ground(p) -> Vector3`,
  `up_at(local)`, `neighbours(npc) -> PackedVector2Array`, `open(p) -> bool`. `TURN_RATE` 5 rad/s,
  `CORNER` 0.35 m, `SLOWING` 0.8 m, `ARRIVED` 0.15 m, `PERSONAL` 0.6 m and `PUSH` 1.2 m/s (others
  ease it aside, only onto open ground), `SLIDE_DECAY` 4, `SLIDE_STOPS` 0.03, neighbours asked every
  `NEIGHBOURS_EVERY` 4 steps. Speed is scaled by how far it faces its way
  (`clampf(heading.dot(want), 0, 1)`), so it turns on the spot before it walks. It sets
  `global_transform` and `velocity` (for the look's pace) itself; `shoved` adds a slide and replans.
  `test_ground_walker.gd` (a `FakeSite`).
- **Bumps:** `Avatar.bump` shares momentum with an `Npc` by the rocks' rule
  (`SUIT_MASS × m / (SUIT_MASS + m)`, bounce 0.2) through `npc.shove`.

## Physics layers

| Body | Layer | Mask |
|---|---|---|
| `Npc` outside | 128 (`npcs`) | 1 hull, 4 avatar, 32 items, 64 rocks |
| `Npc` inside | 128 | 2 interior, 4 avatar, 32 items |
| `Npc.skin` | 0 | 4 \| 32 (\| 64 outside) |
| Avatar aboard / suit, items, rock bodies, hull, bolt and pistol rays, door triggers | — | each includes 128 |

## Looks

- `DroidLook`: interior kit pieces (`NpcLooks.droid_body/wheel/cap/arm(kit, frame, ...)`),
  `InteriorPalette.DROID_BODY`, `DROID_WHEEL`; eye in the `GLOW` batch; actions `polish`,
  `scan`, `tidy`, `notice`, `startle`, `brace`; 512 triangles (pinned).
- `SkitterLook`: built 0.85 m long and scaled to the species by the `Npc`
  (`NpcLooks.built_size`); `ArrayMesh` facets with vertex colours from `SpacePalette` (the back
  `SpacePalette.skitter(rock colour)`, 30% toward `CRYSTAL`, in three shades; two `CRYSTAL`
  patches; `SKITTER_EYE`; `scree` underside and legs); `THIGH` 0.15, `SHIN` 0.17, feet
  clamped to reach; `LeggedGait` tripods (legs 0, 3, 4 then 1, 2, 5), rays only within 60 m of
  the camera, legs posed every 6th frame beyond 100 m and not past the fade; actions `freeze`,
  `graze`, `rest`, `puff`; under 300 triangles.
- `LimpetLook`: built 1 m across, 0.58 m high; a shell of eight scalloped facets in the rock's shades
  (`SpacePalette.shade`, ash on a veined rock) with a raised apex nub, and eight lavender crystal ribs
  (`SpacePalette.CRYSTAL`) on a second mesh that swaps to the brightest `SHADES` step on `sip`; no glow;
  80 triangles at most.
- `DelverLook`: built at its own size, 3 m long (`LENGTH`; `NpcLooks.built_size` 3.0, so the `Npc` scales it by 1), head at -z, 0.4 m high
  and 0.5 wide bar a crystal's point; six bevelled hexagonal plates (`PLATES`; each a tube whose top slopes up to its rear, so the
  silhouette is a sawtooth) in `scree(UMBER)` and `scree(RUST)` alternately, a `RUST` head with two `SKITTER_EYE` facets, a snout of three
  `CRYSTAL` crystals (two darkest steps at rest, the brightest on `eat`), a lavender crystal on each plate (`Crest`, swept toward the tail),
  no legs; about 230 triangles, at most 300; `act(&"emerge")` makes `PUFFS` 10 `Puffs.mesh` spheres as children of the look in a ring
  `RING` (0.7 x 1.9 m) that drift out and fade over `PUFF_TIME` 1.4 s (no world-space particles, so the floating origin never strands
  them); meshes `Plates`, `Crest`, `Head`, `Snout`.
- `GlinterLook`: built 1 m long, 0.72 m high; a six-sided domed shell of big flat facets in `SLATE` shades
  with two opposite `RUST` patches, a blunt rust head, six short two-jointed legs; `eyes` (two `SKITTER_EYE`
  quads) shown on `leap`, `lunge` and `bite`; wears `ItemLooks.glint` on `BEAT` 1.6 s, set by `set_group_seed`
  through `Glint.clock_phase` so a nest flashes together; at most 120 triangles.

## People made in Blender (the Wadees: `tools/blender/README.md`)

- **Files:** `tools/blender/wadee_base.py` (the models), `wadee_rig.py` (skeleton, weights,
  motions, palette UVs), `wkit.py` (mesh helpers); `who-knows/assets/wadee/wadee_<tag>.glb` and
  `sunstaff.glb`. Tags: `a`, `b`, `c` women and `m`, `n` men (villagers), `q` the queen, `s` and `t` a
  woman and a man of the Sunguard. Probes: `wadee_render.gd` (models walked by hand) and
  `wadoo_play.gd` (the town in the game).
- **Sources (CC0, downloaded, not in the repo):**
  - Blender's *Human Base Meshes* v1.4.1, at `D:/git/blender_base_assets/hbm/`. It has no rig and
    no motions.
  - Quaternius's *Universal Animation Library* 1 and 2, Standard, at
    `D:/git/blender_base_assets/ual/`, taken from OpenGameArt. Pack 1's bones are `DEF-*`; pack 2's
    are named as Unreal's mannequin (`wadee_rig.py` `NAMES2`).
  - Open them with `--disable-autoexec`. Nothing is ever paid for (the owner's rule).
- **A model:**
  - 1.745 m, times its variant's scale;
  - arms lowered 9° (women) or 12° (men) from the A-pose;
  - **one mesh, one material**: every part's UVs point at its slot's texel in a 16 x 1 palette
    (`SLOTS`: skin, lips, hair, brow, eye white, iris, pupil, lash, cloth 1-3, leather, bronze,
    turquoise, sunglass, cape). `WadeePalette` paints that texture per person from their seed, so
    five bodies dress 25 people and a Wadee is one draw call;
  - it faces +Z in Godot; `WadeeLook` turns it to face -z as every NPC does.
- **Skeleton:** 23 bones, `Hips` down from `Root` (`Root` does not deform and is not exported):
  `Spine`, `Chest`, `UpperChest`, `Neck`, `Head`; `Left`/`Right` + `Shoulder`, `UpperArm`, `LowerArm`,
  `Hand`, `UpperLeg`, `LowerLeg`, `Foot`, `Toes`. No fingers. The hips' rest height is 0.874 m on
  a 1.745 m body.
- **Clips (Godot's names), 29.** Pack 1: `Idle`, `Idle_Talking`, `Walk`, `Walk_Formal`,
  `Jog_Fwd`, `Sprint`, `Sitting_Enter`, `Sitting_Idle`, `Sitting_Exit`, `Sitting_Talking`,
  `Fixing_Kneeling`, `Interact`, `PickUp_Table`, `Hit_Chest`, `Hit_Head`, `Death01`, `Roll`,
  `Spell_Simple_Shoot`, `Spell_Simple_Idle`, `Crouch_Idle`, `Crouch_Fwd`. Pack 2: `Farm_Watering`,
  `Farm_Harvest`, `Farm_PlantSeed`, `Walk_Carry`, `Consume`, `Idle_FoldArms`, `Yes`, `Hit_Knockback`.
  - Paces (m/s at the library's hips, `LIB_HIPS` 0.917 m): `Walk` 1.05, `Walk_Carry` 0.67,
    `Jog_Fwd` 5.9, `Sprint` about 8.8. `WadeeLook` scales the clip's speed by the Npc's speed over
    pace times its own hips over 0.917, so the feet do not slide.
  - They import at 30 fps. Godot loops a clip whose library name ended `_Loop`; `WadeeLook.HELD`
    loops the once-through ones an action holds (farming, kneeling, interact, lift, drink).
- **`WadeeLook`** (`src/npc/wadee_look.gd`): `set_person({model, seed, role, staff})`;
  `CLIPS` maps the intent's action to a clip standing (`""` Idle, `talk`, `water`, `harvest`,
  `plant`, `kneel`, `interact`, `lift`, `sit`, `sit_talk`, `rise`, `drink`, `watch`, `nod`, `crouch`,
  `dead`); moving over `WALK_OVER` 0.2 m/s it walks (`carry` walks with `Walk_Carry`), over
  `JOG_OVER` 2.4 it jogs. Sitting: from a non-seated clip it plays `Sitting_Enter` first and holds the
  wanted seated clip until it ends (`SEATED`, `_after_sit`). LOD: shadow only within
  `SHADOW_WITHIN` 25 m; motion every frame within `FULL_RATE_WITHIN` 30 m, at `FAR_RATE` 15 Hz
  beyond; checked every `LOD_EVERY` 0.5 s. The Sunguard's staff hangs across the back
  (`STAFF_AT`, `STAFF_LEAN`). `test_wadee_look.gd`.
  **Fighting** (Wadoo stage 4): `cower` Crouch_Idle; `armed` and `aim` Spell_Simple_Idle (the left
  hand casts); `shoot` Spell_Simple_Shoot 0.5 s; `roll` Roll 1.46 s. `ONCE` (the shot, the roll,
  Hit_Chest) play to their end whatever the mind asks meanwhile; `TRIGGERED` (`shoot`, `roll`) start
  from the top each time the action turns to them; `_once(clip)` plays with `SNAP` 0.08 s. For an
  action in `ARMED` (`armed`, `aim`, `shoot`, `roll`) the staff moves to a `BoneAttachment3D` "Hand" on
  `RightHand`: gripped at `HAND_PALM` 0.07 m down the hand, `HAND_GRIP_UP` 0.3 m up from its butt,
  turned `HAND_TURN` (-0.77, PI, -2.337), which stands it beside the right shoulder, leaning out and
  forward, in those clips (measured by `test/probes/wadee_poses.gd`, which prints the turn for any
  wanted lean). `staff_head()` (world, null with no staff) is `STAFF_HEAD` (0, 1.03, 0) on the staff:
  where a bolt leaves. `hurt(share)` plays Hit_Chest whatever the share (Hit_Knockback lies them flat
  and there is no clip to rise); nothing once dead. `act(&"dead")` plays Death01 once and they stay
  down; the staff stays where it was.
- **Copying a motion:** each bone turns in the world as the library's bone does. The turn is
  measured from a reference pose: the library's figure with each bone swung to point where ours
  points at rest, which brings the T-pose arms down. The hips' movement is scaled by hip height.
- **Weights:**
  - eyes, lashes and brows: `Head`;
  - hair: `Head`, `Neck`, `UpperChest` and `Chest` only;
  - clothes: the trunk's skin, with 40% of any leg pull given to the hips, then smoothed;
  - jewellery: a ring round an arm follows the arm, and everything else follows the trunk.
- **Frame rate in the game (Wadoo stage 1, 2026-11-17, `wadoo_play.gd`, GTX 960, 1280 x 720):** all 25
  awake, on foot in the middle of town: **132 fps** (gpu 4.6 ms, cpu 1.6 ms); seated in the ship on the
  pad, 123. With minds, bodies and motions stopped, 165; hidden, 173: the town costs about 1.3 ms of
  physics plus its motions. Feet within 0.014 m of the drawn ground at worst.
- **Frame rate of the spike (before one mesh and the walker; 2026-11-16, by the pool, floor 80):**
  - five standing: 183 fps;
  - five moving: 153–164 fps;
  - 25 moving, all in view: 80 fps.
  - **Where the 25's time goes** (`wadee_render.gd` `_breakdown`, one thing taken away at a time;
    74 fps = 13.5 ms a frame in that run):
    - the scene alone in that view: 157 fps, 6.4 ms. Under the 12.5 ms floor (80 fps) that leaves about
      6 ms for every Wadee: 25 just fit once a real walker replaces the probe's steering;
    - the probe's own steering: 1.6 ms (the ground under a point costs 23 µs in GDScript, asked
      twice a frame for each walker);
    - the motions (25 `AnimationPlayer`s and skeletons, on the CPU): 2.4 ms;
    - drawing them still: 3.2 ms, of which their shadows are 2.3 ms;
    - **draw calls are the cost, not triangles.** A Wadee is 13 meshes and 18 surfaces, so 25 make
      455 draws in view and about 1,800 more into the shadow maps. Godot's LODs at a 6 px
      threshold cut the triangles by a quarter and won 2 fps.

## Wadoo (the Wadees' town; `docs/superpowers/specs/2026-11-16-wadoo-design.md`)

The first NPCs on a world. Everything is in the oasis place's frame (x east, z -north; flat
[east, north] points are `Vector2`, `WadooSite.flat(v3) = Vector2(v.x, -v.z)`).
- **`WadooCast`** (`src/npc/populations/wadoo_cast.gd`): `SITE` `&"wadoo"`, `HERD` 0 (the whole town is
  one herd), ids `"wadee:wadoo:%d"`. `PEOPLE`: 25 entries `[name, model tag, role, home, jobs,
  traits]`: Queen Imsa (`q`, `house_b`), the Sunguard (Kesh, Oru, Tarro, Seli, Nadi: `s`/`t`, each with a
  post) and 19 villagers. `record(n, layout)`, `records(layout)`, `person(n)` (adds `seed` =
  `hash("wadoo:<name>") & 0x7FFFFFFF`, `staff`, `title`, `jobs`, `grief`, `shy`), `index_of(id)`,
  `species_of(role)`.
- **`WadooPaths`** (`wadoo_paths.gd`): an `AStarGrid2D` of `CELL` 0.5 m over the layout, walls, shells,
  palms, benches (`BENCH_CLEAR` 0.2) and the memorial solid; `route(from, to)` then a forward greedy
  tightening. Cached per layout (`WadooSite._paths_of`).
- **The sea and walkers** (the wadis land spec §7.3): `WorldTerrain.KNEE` 0.5 m,
  `WorldTerrain.dry_enough(dir)` (no water over the knee; always true with no sea). `WadooSite.open(p)`
  is the paths' open ground and `dry.call(p)` when `dry` is set (cached per 1 m cell); `WadooSource`
  sets `dry` to `terrain.dry_enough(design.local_dir(...))`. You wade and tread (`SeaWater`,
  `Avatar.TREAD_DEPTH` 1.3); NPCs do neither, so they keep to ground this leaves open.
- **Wild oases and canyon groves have no people** (`WildOasis`, `CanyonGrove`, the wadis land spec
  §9): generated places with no population and no `WadooSource`. Their pools are natural shapes and
  shallow, so a walker's `dry_enough` rule would only ever apply to the sea; if a population is
  ever put on one, give it a `dry` of its own and the place's own id (`wild_<body>_<k>`).
- **`WadooSite`** (`wadoo_site.gd`, an `NpcSite`): `frame()` is the place node's; `alive()` while it
  exists; `up_at` away from the world's centre; `ground(p)` bilinear on a 1 m grid cached from
  `PlaceField.ground_fn`; `route` is the paths' plus a last stretch (`LAST_STRETCH` 1.2 m) onto a spot
  the grid's margins leave out (a bench seat). **Spots** by kind (`SPOT_KINDS`: garden, dry, pump,
  glass, breach, memorial, shade, bank, wash, post, court, gather), each `{at, face, action, key}`:
  `spots(kind)`, `spot(kind, key)`, `take_spot(kind, who, near, salt)` (claims; one claim per person:
  a new claim drops the old), `claim`, `release(who)`, `holder_of`. `door_of(home)` -> `{at, door, out}`.
  **Pairs:** `ask_pair(who)` (needs company >= `PAIR_WANTS` 0.45 in both, within `PAIR_REACH` 20 m;
  they meet halfway, `PAIR_APART` 1.1 m), `pair_of`, `end_pair`. **State:** `mark(who, state)`
  (`&"seated"` and the like), `hide(who, on)` (indoors: look hidden, not solid), `hidden(who)`.
  `start_pose` wakes the Sunguard at their posts (at their `gather` spot once the hunt is taken
  up), the queen on her throne (`court:throne`, else `court:queen`) and villagers at a seeded choice
  of their door, a job spot or the bank. `fill` puts `town`, `person`, `pair`, `state`, `indoors`,
  `talking`, `village` (the `WadooState`) and `nearby` (8 open points 2 m round) in `ctx.extra`;
  indoors, `ctx.player` is null. `post_of(post)`: Oru's `queen_door` is `post:queen_door:shut` (on
  the door's spot) until `state.door_open()`, then `post:queen_door` (1.3 m aside).
  **Rooms:** `rooms()` (from the place node's meta `rooms`, set by `PlaceField._build_brick`:
  `{shell id: {room, frame, size}}`), `room_of(shell_id)`; `ground(p)` inside a room is its floor
  plus `WadooRooms.raised`, and before its door a ramp (`RAMP` 1.2 m, `RAMP_SIDE` 0.3 m past each
  jamb) up from the terrain. `court:queen` and `court:throne` come from the hall's `stand` and `sit`
  marks, facing the door. `room_at(p)` is the id of the open shell whose walls hold `p` ("" outside).
  `fill` sets `ctx.extra.nearby` (open ground 2 m off, with a clear line, and never in a room the
  walker is not in: a building's doorway is open on the grid whether its door is shut or not) and
  `holds_ground` (a Sunguard within `HOLDS` 0.6 m of `post_of` their post; `give_way` scores 0 then).
  **Talking:** `state` (a `WadooState`) and `on_talk` (Callable `(npc, person, said)`) are set by
  `WadooSource` from the flight scene; `can_talk(npc)` needs both, the person not indoors and nobody
  else talking (`talking`, a record id); `talk_name` is the title or the name; `talk(npc, actor)`
  picks the line (`WadooLines.pick`), sets `talking`, ends any pair and calls `on_talk`;
  `end_talk()`. `GATHER`: five spots [in from the breach, to the side] m: (2, 0), (3.2, ±1.4),
  (4.3, ±2.6), facing out through it.
- **`WadooSource`** (`wadoo_source.gd`): offers the 25 records only while an anchor is within
  `NEAR_ENOUGH` 1500 m of the oasis and its node exists; builds the site then (`places.design`,
  `terrain_of_place`, the node's meta `water_radius`). Wired in `flight_test.gd` as `wadoo`
  (`exterior_npcs.sources = [life, dev, wadoo]`).
- **Species:** `wadee_villager`, `wadee_sunguard`, `wadee_queen` (`data/npcs/`): `ground_walker`,
  look `wadee`, population `wadoo`, `live_radius` 400, fade (330, 380); top speed 1.6 / 1.8 / 1.4;
  health 60 / 90 / 60; needs company, grief, home, rest, thirst, work.
- **Behaviours** (`WadooErrand` is the base for walk-there-then-act: `WALK` 0.75, `ARRIVED` 0.35,
  `GIVE_UP` 90 s; hooks `choose`, `action`, `walk_action`, `acting`, `finish`): `work` (gardens, the
  pump then carry water home, glass, the breach), `rest_shade` (bench seats; `sit_talk` with company),
  `talk_pair`, `drink`, `mourn` (grief only, at the memorial), `go_home` (hidden indoors 40-90 s),
  `keep_post` (Sunguard; Kesh walks the breach in 30 s legs), `hold_court` (the queen), `greet` (a
  reflex at 0.7 within 8 m, once a minute; the shy keep 3 m), `give_way` (reused; not while seated).
  `test_wadoo_behaviours.gd`, `test_wadoo_site.gd`, `test_wadoo_paths.gd`.
- **Place pieces:** benches (`BrickShell.bench`, two under each sail, `data/places/oasis.json`
  `benches`) and the memorial (`OasisLooks.memorial`, six stones on a 2.4 m ring with sunglass lamps;
  `memorial_dir(k, stones)` is where a mourner kneels).
- **Talking** (`test_wadoo_talk.gd`, `test_wadoo_lines.gd`): `NpcTalk` (`ID` `&"talk"`, in all three
  species' `interactions`; `can`, `prompt` "Talk to <name>", `run`). `WadooLines` (`shared()`,
  `pick(person, state, speaker)` -> `{pages, choice, then}`): `who` is a name (`RANK_NAME` 100), a
  trait `#grief`/`#shy` (20), a role `@villager`/`@sunguard` (10) or `*` (0); `when` holds exact
  facts or `min:`/`max:` bounds, and a line without `hostile` needs it false; the highest rank plus
  count of conditions wins, ties cycled by `WadooState.heard_from`. `{deeds}` in a page names the
  tasks done (`DEEDS`). `WadooState` (`src/world/wadoo_state.gd`, saved as the part `"wadoo"`):
  `regard` 0-`REGARD_MAX` 3, `tasks` (`pump`, `armlet`, `lilies` up to `LILIES_MAX` 6), `met_queen`,
  `hunt` (`""`, `later`, `accepted`: accepted sticks), `hostile`; `do_task`, `door_open()` (regard
  >= 1 and not hostile), `apply(then)` (true for `meet_queen`, `hunt_accepted`, `hunt_later`),
  `facts()`, signal `changed`. `DialogPanel` (`src/ui/dialog_panel.gd`, layer 3, `WIDTH` 760, `LIFT`
  150): `open(speaker, pages, choice)`, `next()`, `pick(i)`, `close()`, signal `finished(answer)`;
  F/Space/Enter next, 1/2 answer, Esc leave. `flight_test._talk_with` freezes you
  (`set_control_enabled(false)`, `set_at_station(true)`); `_talk_done` applies each `then`
  (`_wadoo_effect`) and lets you go.
- **Behaviours of stage 2:** `converse` (a reflex at 0.85 while `ctx.extra.talking`; `talk` facing
  you, `sit_talk` if seated; `min_time` 0.5); `gather` (0.9 once the hunt is accepted and not
  hostile, for the Sunguard with a `WadooCast.gather_slot` >= 0: Kesh 0, then the others in cast
  order, Oru never; walk 0.8, `watch` facing out); `hold_court` (the queen: sits on her throne,
  rises (`RISE` 1.4 s, `rise`) when you come within `RISE_NEAR` 4.5 m of her stand and sits again
  past `SIT_AGAIN` 7 m; with no throne she stands at `court:queen` looking about).
- **The hall** (`test_wadoo_hall.gd`): `house_b` is `"open": true, "room": "hall"`. `PlaceField`
  builds an open shell with no door leaves (`BrickShell.box(..., shut = false)`), the room
  (`WadooRooms.build(room, node, f)`, `f` the shell's frame: the floor's middle, the door toward
  -z), a `WadooDoor` in its doorway, and the meta `rooms`; it emits `place_built(id, node)` when a
  place is built. `WadooRooms`: `SCENES` (`&"hall"` -> `res://assets/wadoo/hall.glb`), `build`,
  `paint` (layer `OasisLooks.WORLD_LAYER`; each surface by its material's name from
  `WadeePalette.ROOM`), `material(key)`, `mark(room, name)`, `raised(room, local)` (`RAISED`: the
  dais 0.3 m from z 1.25 to the back wall, x +-2.2; its step 0.15 from z 1.0, x +-1.2), `solids(room)`
  (the `col_` boxes); lamps are `OmniLight3D` `LAMP_ENERGY` 0.8, `LAMP_RANGE` 5.5, no shadow,
  `WadeePalette.LAMP`. The room's inside is x +-3.3, z +-2.55, ceiling 4.94. `WadooDoor` (`NAME`
  `"HallDoor"`, `make(width, tall, variety)`, `set_open(on, at_once)`): a plank leaf
  (`BrickShell.door_leaf`) with bronze studs, solid on `BodyProxy.LAYER`, swinging in `SWING` 96
  degrees over `SWING_TIME` 1.4 s. `flight_test._sync_hall` opens it to `wadoo_state.door_open()` on
  `WadooState.changed` and at once on `place_built`. `WadooPaths`: an open shell with a room has its
  inside open `ROOM_CLEAR` 0.3 m in from the walls, its doorway open (`DOORWAY_CLEAR` 0.25 m from the
  jambs, at least 0.375 m either side of the middle), and the room's `col_` boxes solid again with
  `ROOM_SOLID_CLEAR` 0.25 m; `rooms` lists them. No sand blows while you stand in a room
  (`flight_test._indoors()` from `WadooSite.room_at`, set as `BlowingSand.sheltered`).
- **Their homes** (stage 5, §10; `test_wadoo_homes.gd`):
  - **Rooms.** `home_4` is `"open": true, "room": "home"` and `workshop` is `"room": "glassworks"`.
    `WadooRooms.SCENES` maps `&"hall"`, `&"home"` and `&"glassworks"` to `res://assets/wadoo/<room>.glb`.
    `WadooRooms.DOORS` is `[&"hall"]`: only those rooms get a `WadooDoor` (`PlaceField`); the others
    keep an open doorway.
  - **Sizes.** The home's inside is x ±3.0, z ±2.0, ceiling 2.53. The Glassworks' is x ±4.95,
    z ±2.75, ceiling 2.71.
  - **Lights and glow.** A `kiln_<n>` empty makes an `OmniLight3D` of `WadeePalette.KILN` at
    `KILN_ENERGY` 1.3 and `KILN_RANGE` 6.5. `GLOWS` sets which materials glow: `sunglass` 1.0 and
    `ember` 1.6. `ROUGH` adds `glass` 0.12 and `ember` 0.6.
  - **`WadooRooms.spots(room)`.** It returns `[{kind, n, action, at, look}]` in the room's frame,
    sorted by kind and then n, read from the empties `spot_<kind>_<n>_<action>` and
    `look_<kind>_<n>` (a missing look faces +z).
    - The home has `home` 0 and 1 `sit` (the stools at the table's west and east ends; each sitter
      stands 0.38 m from the stool toward the table, facing it, and sits back), `home` 2 `kneel`
      (the loom) and `home` 3 `kneel` (a bedroll). Its table is at (-0.6, 0.15).
    - The home also has `jar` 0 `interact` (the water jar) and `hide` 0 to 2 `cower` (the back
      corners, facing the door).
    - The Glassworks has `glass` 0 `interact` (the kiln), `glass` 1 `kneel` (the bench) and `glass` 2
      `lift` (the sand bins).
  - **The site.** `WadooSite` adds every room's spots, keyed `<kind>:<shell>:<n>`, beside the town's
    (the Glassworks' outside spots stay `glass:0` to `glass:2`).
    - `take_spot(kind, who, near, salt, prefix := "")` takes only keys that begin with `prefix`.
    - `spot_in(kind, shell)` is the first spot of that kind in that shell's room.
    - `company_in(kind, shell, action, who)`: whether anyone else holds one of that room's spots
      whose action is `action`.
  - **`go_home`.** It takes a `home:<shell>:` spot when the home has a room and walks in, never
    hidden. Once at the spot (or rising) it scores 1.0 until its time is up, as indoors.
    - At the spot it marks them `&"seated"` (a stool) or `&"home"`.
    - With company at the table it gives `sit_talk` and `sit` by turns (`TURN` 6 s each); alone it
      gives `sit`.
    - A sitter `rise`s for `RISE` 1.4 s before letting the stool go.
    - A home with no room is as before: in through the door, hidden.
  - **`work` at the pump.** With a jar in their home's room, the water is carried (`carry`) to the
    jar's spot and poured there (`interact`, `POUR` 3 s). Without one, it goes to the door as
    before.
  - **`flee_home`.** With a room it takes a `hide:<shell>:` spot, runs there and huddles
    (`Intent.idle(&"cower")` facing the door), seen. Once it is safe again it lets the spot go.
- **Things to do** (stage 3, §7; `test_wadoo_things.gd`, `test_placed_items.gd`, `test_wadoo_talk.gd`,
  `test_wadoo_site.gd`, `test_wadee_look.gd`):
  - **Items** `sun_cell` (2.5 kg, carried in both hands), `armlet`, `sun_lily` (`data/items/`), each
    `never_made` (`ItemDefinition.never_made`: worth its value if converted, never in
    `QuantumValues.makeable`); drawn by `ItemLooks.sun_cell` / `armlet` / `sun_lily` in `WadeePalette`
    colours (`LILY`); the armlet is in `GLINTS`. `Grasp.kind_in(actor)` is the kind in anything's
    hands, or `&""`.
  - **`SunPump`** (`src/world/sun_pump.gd`, `NAME` `"SunPump"`): built by `PlaceField._build_village`
    from the layout's `sun_pump` `{at, garden, channel_to}`; a `StaticBody3D` on `BodyProxy.LAYER`
    (a cylinder `RADIUS` 0.52, `HEIGHT` 1.8), interactable "Fit the sun cell" while broken and you
    hold a cell; `fitted(actor)`; `set_working(on, at_once)` shows the cell in its cage, the water in
    the channel and the green, nods the rod (`NOD` 0.2 rad, once every `NOD_EVERY` 1.6 s; broken it
    hangs at `REST_TILT`), and grows the green (`OasisLooks.crops`, 0.03 m wider than the dry ones, on
    the bed's top `OasisLooks.BED_TOP` 0.28) from `GROW_FROM` 0.05 of its height over `GROW_TIME` 60 s,
    or whole `at_once`. It processes only while working. Its garden's variety is the village's
    (`at.x * 0.173 + at.y * 0.291`), so the green rows stand over the dry ones.
  - **`MemorialLilies`** (`src/world/memorial_lilies.gd`, `NAME`): an `Area3D` on layer 16 (exterior
    props) over each stone (`MARGIN` 0.12 larger) and the cairn; "Lay the lily" while you hold one and a
    stone is bare; `laid(actor)`; `set_count(n)` shows one lily before each of the first n stones,
    `OUT` 0.4 m outside its stone, `ASIDE` -0.15 m (away from its lamp), its head toward the stone,
    `LIE` 0.05 m up; `foot_of(middle, radius, k, stones)` for the ground under it.
  - **`PlaceField.lay(place_id, item_id, kind, at, yaw)`** lays an item as the layout's are (frozen,
    a child of the place, gone with it, taken once held); `lying(place_id, kind)` counts the untaken.
    The layout's `makes` `{kind: {at, yaw}}` is where the cell and the lily are made; `WadooPaths`
    keeps those and the sun pump solid.
  - **The site:** `you` (Callable -> `{holding, hurt}`) and `on_give` (Callable(kind) -> bool), set by
    `WadooSource` from the flight scene. `talk_prompt(npc)` ("Give the armlet to Lio", "Ask Wenna to
    heal you", else "Talk to <name>"; `NpcSite.talk_prompt` is the default, `NpcTalk.prompt` asks it);
    `gift_of(npc)` from the cast's `takes` `[kind, task, label]`; `heals`. Giving takes it from your
    hands, does the task and calls `look.wear(kind)`. `person(record)` adds `wears` once a gift's task
    is done. Setting `state` connects `changed`: the dry garden's spots are garden spots once the
    pump is done. `WadooLines.pick(person, state, speaker, you)` merges your facts over the state's
    (`cell_made`, `holding`, `hurt`); a fact missing is false.
  - **`WadeeLook.wear(kind)`** / `worn`: the armlet on a `BoneAttachment3D` "Armlet" on `LeftLowerArm`,
    `ARMLET_ALONG` 0.8 of the way to the wrist, `ARMLET_SIZE` (0.11, 0.04, 0.11); `set_person` puts on
    `wears` after every `_load`.
  - **The flight scene:** `_you_to_wadoo`, `_give_held(kind)` (consumes the held item), `_on_pump_fitted`,
    `_on_lily_laid`, `_wadoo_effect` ("heal" heals you fully; "make_cell" is `WadooState.apply`'s),
    `_sync_hall(at_once)` (the door, the pump working from `did(&"pump")`, the lilies' count, then
    `_restock(0)`), `_restock(elapsed)` every `RESTOCK_EVERY` 2 s: a cell while `cell_made`, the pump
    wants one and none is about; a lily `LILY_REGROW` 30 s after none is about (at once as the place is
    built) while a stone is bare; nothing once hostile. `_out(kind)` counts held, lying and strays
    within `TOWN_REACH` 150 m; `_make(kind)` names it `<kind>_<n>`, the first n not taken.
- **Harm and the Sunguard (stage 4, §9):**
  - **Turning:** `WadooSite.wounded` calls `state.turn_hostile()` for a wound whose `hit.source` is not
    an `Npc` (one counted wound; saved). While hostile `can_talk` is false for the Sunguard.
  - **You, for a fight:** `WadooSite.you_here(time)` (cached per physics frame) gives `{at, chest, vel,
    on_foot, down, armed, in_town, up_for, eye, look}`, site-local, from the `you` Callable's
    `on_foot`, `down`, `armed`, `eye` (the camera's transform) and `velocity` (`flight_test._you_to_wadoo`;
    armed is holding an item whose `use_node.recoil() > 0`). `fill` puts it in `ctx.extra[&"you"]` and
    `ctx.extra[&"aimed_at"]` (you armed, looking within `AIMED_NEAR` 1.2 m of their eye `EYE` 1.5 m
    up, within `AIM_RANGE` 40 m). `inside_walls(p)` is the layout's wall ring. `up_for` counts from the
    last time you were seen down.
  - **Lines and places:** `clear_line(from, to)` (a ray on `SIGHT_MASK` = hull | terrain, which holds
    the walls and houses); `clear_shot(at, you)` from their staff (`EYE` up) to your chest
    (`CHEST_UNDER_EYE` 0.45 under your eye). `fire_spot(from, you, salt)`: of the points on rings
    `SPOT_RINGS` 12, 16, 20, 24 m round you (`SPOT_AROUND` 12 each, turned by `salt`) on open ground
    inside the walls and not in a room, the nearest to them, a point in cover (`_in_cover`: not open
    within `COVER` 1.5 m in one of 8 ways) counting `COVER_WORTH` 6 m nearer and each up to 4 m off by
    `salt`; the first of the best `MOST_RAYS` 4 with a clear shot, else null. The fight's band is
    `FIGHT_NEAR` 10 to `FIGHT_FAR` 25 m.
  - **A shot:** `shoot(npc)` waits `RELEASE` 0.25 s (the clip's throw), then a `SunBolt` leaves
    `look.staff_head()` for your chest led by `LEAD` 0.5 of your velocity times its flight, off by
    `SPREAD` 0.02 rad, with `AT_YOU_MASK`, a muzzle flash, added beside the NPC (its parent); none if
    they are down by then. `shots` counts them. The spread's dice are the site's `rolls` (randomized; a
    test sets its seed).
  - **`SunBolt`** (`src/combat/sun_bolt.gd`, a `Bolt`): `SPEED` 30 m/s, `LIFETIME` 1.6 s, `DAMAGE` 12,
    `PUSH` 4, `LENGTH` 0.7, `THICKNESS` 0.12, kind `&"sun"`, a glow in `WadeePalette.SUNGLASS` and an
    `OmniLight3D` in `WadeePalette.LAMP` (`LIGHT_ENERGY` 0.8, `LIGHT_RANGE` 3.5) times `bright`
    (`CHARMED` 1.8 for the charmed rod's). `AT_YOU_MASK` = hull | avatar | terrain | items: it meets you
    and the town, never a Wadee (a held item has no layer). With no `ray_mask` it takes
    `PlasmaBolt.mask(outside)`. On you its burst is `ON_YOU_FLASH` 0.25 of the size (it lands 0.3 m
    from your eye).
  - **Behaviours:**
    - `flee_home` (villagers; reflex 0.9, `min_time` 2): 0.95 while hostile with you in town and a door
      (`WadooSite.door_of(home)`: `{at, door, out}`), or while in and not done; runs (`RUN` 2.6) to the
      door's middle, within `IN` 0.45 calls `town.hide(who, true)` (hidden: not drawn, not solid, no
      talking, unseen by others); out `STAY` 20 s after you left the walls; after `GIVE_UP` 60 s on the
      way they stop where they are.
    - `cower` (villagers; reflex 0.9, `min_time` 3): 1.0 while hostile when you are within `CORNERED` 7 m
      and nearer their door than they are (or they have none), and while down with you within `CLEAR`
      12 m; `Intent.idle(&"cower")` facing you.
    - `fight_ranged` (the Sunguard; reflex 0.9): 1.0 while hostile and `fighting(you)` (on foot, not
      down, in town, `up_for` >= `GRACE` 8 s). A new `fire_spot` when the old is past the band or every
      `MOVE_EVERY` 5 to 9 s; run (`RUN` 2.4) there with action `armed`; no clear shot: close in to
      `CLOSE_TO` 15 m or look again. Shoots every `EVERY` 1.5 to 2.5 s (each their own, `nature`, plus
      `JITTER` 0.2), the first `FIRST` 0.8 to 1.6 s in; else `aim`. Aimed at, at most once in
      `ROLL_EVERY` 4 s and on `ROLL_CHANCE` 0.5, rolls `ROLL` 2.5 m aside (`ROLL_SPEED` 1.0 for
      `ROLL_FOR` 1.4 s, action `roll`) onto open ground. Its dice (`_dice`) are its own RNG, seeded in
      `start` from the record and the time. Then `keep_post`.
  - **Species:** villagers list `flee_home`, `cower` first; the Sunguard `fight_ranged` first (`max_health`
    90; villagers 60).
  - **The gift:** `WadooState.rod_given`, `give_rod()` (true the first time; saved). `flight_test._give_rod()`
    after the line effect `hunt_accepted`: `sun_rod`, or `sun_rod_charmed` with all three tasks done, laid
    with `PlaceField.lay_at(place, item_id, kind, foot, yaw)` (a foot in the place's own frame, so a
    room's floor) 0.6 m ahead of you as `sun_rod_gift`, then put in empty hands. `WadooLines` fills
    `{charm}` with the water-stone sentence when all three are done.
  - **`SunRod`** (`src/items/sun_rod.gd`, an `ItemUse`): `COOLDOWN` 0.9 s, `DAMAGE` 25, `CHARGES` 6,
    one back every `RECHARGE` 5 s while out of doors (`item.in_space`), `AIM_RANGE` 100, `recoil` 0.6,
    `status` "4 of 6", saves its charges. A bolt leaves the item's `use_point` for what the eye's ray
    meets, as the pistol's. `charmed(item)` for `sun_rod_charmed` (`bright` 1.8). Items: 0.05 x 0.07 x
    0.62 m, a sidearm, works outside, never made, unbreakable, 300 and 360 QE; drawn by
    `ItemLooks.sun_rod(kit, size, charm)`.

## Testing patterns

- **A behaviour:** build an `NpcContext` by hand (`memory = NpcMemory.new()`, `needs`, `record`,
  `species`, `up`, `forward`), call `score`/`start`/`think`/`done`. Note percepts with
  `ctx.memory.note(kind, source_id, where, sure, ctx.time)`.
- **A body:** a `FakeSite extends NpcSite` with an identity `frame()`, an `Npc` added to a test
  root, `npc.setup(record, species, site, inside, pose)`, set `npc.intent`, `await
  wait_physics_frames(n)`. Build shapes as `StaticBody3D`s on layer 64.
- **A director:** a fake source (`records()` returning entries), `director.set_physics_process
  (false)`, call `review()` and `think_step()` yourself; subclass `_make_npc()` or `amend()` to
  count.
- **The real scene:** `load("res://scenes/flight_test.tscn").instantiate()`,
  (`scene.save_enabled = false` first in any script run without `--headless`),
  `add_child_autofree`, `await wait_physics_frames(3..5)`; the droid is
  `ship.npc_director.live.values()[0]`; the exterior director is `root.exterior_npcs`. Stop a
  director (`set_physics_process(false)`) when setting intents by hand. To hold the felt gravity,
  stop `Ship/MotionCoupling` first. Move the hull with `exterior.global_position` stepwise to
  wake herds. The start rock is `stream.details.nearest(ship.exterior.global_position)`: it lies
  in a belt, so other big rocks can be in detail too (the system skeleton spec §6).
- Physics frames run in real time: keep waits short (a 10 s walk is 10 s of suite time).
  `wait_process_frames` for overlays and looks.
- Expected warnings and errors: `assert_engine_error(text)` / `assert_push_error(text)`.

## Kindl's deer and edelweiss (`docs/superpowers/specs/2026-12-13-kindl-wildlife-design.md`; `test_kindl_herds.gd`, `test_kindl_deer_site.gd`, `test_deer_behaviours.gd`, `test_edelweiss_plan.gd`; probe `test/probes/kindl_deer.gd`)

- **Species** `deer_stag` (2.1 m, 50 hp, top 11 m/s) and `deer_doe` (1.7 m, 30 hp, top 10): `ground_walker`,
  look `deer`, behaviours `forage` (default), `alert`, `bolt` (reflexes), population `kindl_deer`, live radius 350.
  Pistol 10 hp a bolt: a doe three, a stag five. A dead one leaves venison (doe 2, stag 3) through the scene's `_drop`.
- **`KindlHerds`** (static): `bands/lons/cell_at/cells_near(dir, reach, radius, cell)` take a cell size (450 m for deer,
  60 m for `EdelweissPlan`), `middle(i, j, radius, cell, salt)`, `unit(i, j, k, salt)`, `herd(terrain, i, j)`,
  `records(herd, site_id)`. Ids `deer:<i>_<j>:<k>`, sites `kindl_deer:<i>_<j>`.
- **`KindlDeerSource`** (`REACH` 800 m, `KEEP` 1800 m): finds Kindl from the place `kerzental`'s body, one site and
  marker per cell. `KindlDeerSite.ground(p)` is exact over `p` (see *Mistakes*), `open` (slope <= 0.62 rad, dry),
  `flee_spot(from, away, dist)`, `wander_spot(near, salt)`, `person` {model "stag"/"doe", seed}.
- **Mind numbers:** `alert` 65 m moving / 40 m still; `bolt` 28 m moving / 12 m still, a run of 70-130 m at full
  speed, `LASTS` 14 s; `Perception.BOLTING_DEER` (&"bolt") makes mates bolt with it.
- **`DeerLook`**: `res://assets/deer/deer_<stag|doe>.glb` (clips Idle, Look, Graze, Gallop, Die, Walk), `DeerPalette`
  (64x8 ramp image, `image(seed, doe)`), walk over 0.15 m/s, gallop over 3.2 m/s, shadows within 40 m.
- **`EdelweissPlan` / `EdelweissField`** (`src/world/`): patches of 3-7 flowers on 60 m cells at 72% of the relief and
  over (never under the treeline), a node under `$Outside` that stands the patches within 220 m *along the ground* of `universe.focus` (the hull aboard, the avatar on foot; never the avatar's own position, which is in the interior) as frozen
  items on `EXTERIOR_SPACE` markers and frees them past 360 m; `take(item)` (called from the hands' `taken`) marks a
  flower picked, and it grows again after `REGROW` 600 s of game time. Picks are saved as the part `"edelweiss"` (`to_dict`/`from_dict`: flower id -> seconds left, so the clock does not run while closed; `test_edelweiss_save.gd`).
- **Numbers on the GTX 960 at 1280x720:** see the design doc's cost section.

## The Krampus stalker (`docs/superpowers/specs/2026-12-17-krampus-design.md`; `test_krampus_look.gd`; probe `test/probes/krampus_render.gd`)

- **Model script:** `tools/blender/krampus_base.py`, run `blender -b --factory-startup --disable-autoexec --python
  krampus_base.py -- <out dir> [render]`; writes `krampus_stalker.glb` (copy to `who-knows/assets/krampus/`, then
  `godot --headless --path who-knows --import`) and, with `render`, test sheets (`krampus_views.png`, `_prowl`, `_run`,
  `_lunge`, `_roar`, `_death`). Numbers at the top: `GW` 1.35 torso, `LW` 1.5 limbs, `HS` 1.4 head, `FUR` dens 420
  tl 0.2 tw 0.024. About 21,300 triangles, 22,400 vertices; 31 bones.
- **Palette:** 16 slots in order `fur_root, fur_tip, core, skin, horn_base, horn, horn_tip, claw, tooth, rope, brass,
  hoof, pupil, nose, spare1, spare2`; `KrampusPalette.COLOURS` and the script's `SLOTS` must keep the same order. UVs are
  `(u, 0.5)` per vertex, so a gradient (fur root to tip) is a fractional u and **the material must be linear and
  unmipped** (the Wadees' is nearest: do not copy it). Eyes are surface 1, their own emissive material
  (`EYE_ENERGY` 2.6 for Kindl's bloom).
- **Clips (30 fps):** `Idle` 3.0 s, `Prowl` 1.5 s, `Run` 0.8 s (loops; the look sets `LOOP_LINEAR`), `Lunge` 2.4 s,
  `Roar` 2.4 s, `Hit` 0.6 s, `Death` 1.8 s. The Hips pose carries a lift and a forward move; the clip does not travel the
  body (the locomotor does). Pace: prowl 1.4 m/s, run 5.6 m/s (`KrampusLook.PROWL_PACE`, `RUN_PACE`).
- **`KrampusLook`:** `build(variety, fade)`, `act(&"lunge"|&"roar"|&"dead")`, `hurt(share)`, `speed()` from the parent's
  velocity, `PROWL_OVER` 0.3, `RUN_OVER` 3.2, `SHADOW_WITHIN` 25 m, `FULL_RATE_WITHIN` 30 m, `FAR_RATE` 15 Hz. Surface 0
  material: palette albedo, roughness and metal from a second texture, `CULL_DISABLED`, linear.
- **Probe spots** (`krampus_render.gd extends kerzental.gd`, windowed, no other Godot): `kr_*` on the open track at 300 m,
  `kf_*` in the forest (stills), `km_*` motion series saved as frames `<spot>_NN.png` (`km_stride`, `km_run`,
  `km_lunge`, `km_lunge_side`, `km_roar`, `km_hit`, `km_death`, `km_death_side`). `_forest_at()` picks the forest stretch.
- **Measured** (1280x720, eye height 1.6 m, GTX 960, in Kindl's forest, other sessions running headless tests):
  1 stalker 118 fps, 3 stalkers 113, 8 stalkers 101; on the open track 150, 142-151, 136.
- **Stage 1, the mind (2026-12-17; `test_krampus_packs.gd`, `test_krampus_site.gd`, `test_krampus_behaviours.gd`; probe
  `test/probes/krampus_play.gd`):**
  - **Species** `krampus_stalker`: 2.9 m, 130 hp (a pistol bolt is 10: 13 hits), top speed 6, bite 18 hp, push 45, reach 2.6
    (about 2.0 m along the ground), sight 45 m in 140 degrees, dark sight 0.8, near sense 6, hears, need `fear`, population
    `kindl_krampus`, live radius 320, fade 280-316, `hostile_to_player` (nobody may sleep near one). Look `krampus`.
  - **`KrampusPacks`** (static): cells of `CELL` 400 m (`KindlHerds`' bands, its own `SALT`), `PACK_CHANCE` 0.25, a middle and 3 of 4
    ring points (90 m) in forest and on dry ground, 2-3 members 3-9 m from the middle, none within `VILLAGE_CLEAR` 450 m of
    the village (`avoid`). Ids `krampus:<i>_<j>:<n>`, sites `kindl_krampus:<i>_<j>`, herd 0. About 4 packs (10 stalkers) near
    the village's 1.8 km, 6 (15) within 3 km, 13 (32) within 6 km.
  - **`KrampusSite extends KindlDeerSite`**: `prowl_spot` (35-90 m, inside `CIRCUIT` 170 m), `ring_spot(target, bearing, dist)`,
    `sighted/pack_sees` (`SEEN_FOR` 7 s), `ctx.extra` keys `prowl_spot`, `ring_spot`, `pack_slot`, `pack_size`, `pack_sees`,
    `hunt_for`; `wounded` sends the pack to the shooter; `died` drops one `bell` and adds `FALL_FEAR` 0.45 to each other's fear.
    **`KrampusSource`** (`REACH` 700, `KEEP` 1700), `enabled` false leaves the forest empty; wired in `flight_test` as `krampus_packs`.
  - **Behaviours** (all on `KrampusHunt`; scores): prowl 0.3 (walk 35-90 m, watch 3-8 s), stalk 0.6 (orbit 22 m, run past 36 m),
    ring_in 0.7 (once the pack has hunted `nerve` 3-9 s: each its own side at 7 m), roar 0.8 (first 1.5 s of a hunt, once a minute),
    reflexes lunge 0.9 (crouch 0.9 s, spring 0.55 s at 1.45 x top speed, from 8.5 m, every 5 s, a wound breaks it), claw 0.95
    (within 2.0 m: swipe, bite 0.25 s later, once 1.1 s) and fall_back 0.85 (fear over 0.6: 20 m back until 0.35).
  - **Bell:** item `bell` (0.1 x 0.12 x 0.1, brass, `never_made`), `Synth` sound `krampus_bell` (1.4 s), rung by `KrampusLook` once
    a step within `BELLS_WITHIN` 90 m on the `SHIP` bus. Claw clip 0.7 s (`swipe`).
  - **Played** (1280x720, eye 1.6 m, GTX 960, headless tests of other sessions running at times): two stalkers prowling 162-173 fps,
    the hunt (on foot: roar, stalk at 6 m/s, ring-in, lunge, claw at 18 hp a claw) 132-176 fps. Two clawing take about 30 hp a
    second: expect to tune. Quiet machine, 2026-12-18: 176 prowling, 140 in the hunt. `krampus_play.gd herd=2` picks the pack that hunts
    (the default pick, a 3-stalker pack in dense forest, walks off unseen).
- **Stage 2, the siege (2026-12-18; `test_krampus_state.gd`, `test_krampus_siege.gd`, `test_krampus_siege_mind.gd`, `test_krampus_siege_scene.gd`,
  `test_kerzental_mission.gd`; probe `test/probes/krampus_siege.gd`):**
  - **State:** `KerzentalState.mission` stages `bell_returned` -> `siege` -> `siege_won` (`return_bell`, `begin_siege`, `reset_siege`, `end_siege(saved,
    lost)`, `rescue()` all/most/some/none, regard +1 if nobody lost); `KrampusState` (saved part `krampus`: `siege` NONE/ACTIVE/DONE, `wave`,
    `attempt`, `outside`/`saved`/`lost` as `Array[StringName]`; `begin`, `release_wave`, `reach(id)`, `fall(id)`, `finish`, `reset`).
  - **Trigger:** `KrampusSiege` registers a `SleepEvents` provider (`carry` true): offers `&"siege"` only when the mission is `bell_returned`, no siege is
    on and you lie in the village; the time is always dark (sun under `NIGHT_BELOW` -8 deg by `KrampusSiege.sun_at`), so the sleep carries on to night
    (`Sleeper.CARRY_MAX` 1.5 days). `flight_test._on_woke_from_sleep` begins it; `kerzental_folk.reset` (key death) resets it.
  - **Waves:** `KrampusSiegeSource.WAVES` 3, 3, 2; the next goes when at most `LEFT_ALIVE` 1 of those let go is alive; records 90 m (`OUT_ALONG`) up the
    track, `SPREAD` 5 m; ids `krampus:siege:<attempt>:<wave>:<n>`, site `kindl_krampus_siege` (`KrampusSiegeSite`, Kerzental's own node: the same frame).
  - **Minds:** `siege_march` 0.5 (run to the inn's door, `NEAR` 30 m, stand `STAND` 3.5 m); with `ctx.extra.prey` (an outsider within `PREY_RANGE` 60 m) `ring_in`
    0.7 runs straight at them, `stalk` is 0, `lunge`/`claw` use `KrampusHunt.quarry`. Bites: `NpcSite.bite_prey` and `Npc.bite` (nearest of you and it).
  - **The outsiders:** `Korbinian, Hans, Lena, Josef`; `attack` false and `frightened` false until a stalker is within `KerzentalSite.FEAR_SIGHT` 15 m, then afraid
    `AFRAID_FOR` 10 s; in the inn `run.reach`; the inn's door `door_out` at (-11.7, 34.4), the ring walkers 4-24 m off, Josef 15.2 m.
  - **Played:** won in 146 s by shooting (`fight`); 8 stalkers + 18 villagers at once (`flood`): 95 fps on foot (gpu 8.4, cpu 2.6 ms).


## Worlds (desert world phases 0–3; `docs/superpowers/specs/2026-11-03-desert-world-design.md` §5–§8)

**The Wadees live on WADIS** (§ *Wadoo*): 25 people walk the oasis town with `GroundWalker`. No
creature does yet; the first is the beast, in its own design (desert world spec §5.7). What
follows is what it and any fauna after the Wadees must respect.

- **`WorldGravity` exists** (`src/world/world_gravity.gd`): `at(p)`, `up_at(p)`, `altitude_at(p)`,
  `surface_gravity_at(p)`, `on_world_at(p)` and `body_at(p)`. **Anything outside, on a world, must
  ask it** for its pull and its up: the avatar, loose items and strays already do. Gravity on
  them applies only below the world's air top (`on_world_at`); ships feel the whole well, out to 2
  radii. The star does not pull.
- **Air exists outside now** (desert world phase 1): `WorldGravity.air_at(p)` (0 to 1) and
  `drag_at(p, v)` (an acceleration against `v`, `DRAG_K` 1/720) are there for anything outside in
  air; hulls, the avatar and strays already use them. Nothing lives there yet, so no NPC feels
  it. A creature that moves outside must read them the same way, and never work air out from
  altitude itself (`WorldRecipe.air_at` is the one place).
- **Strays freeze at rest, on terrain only** (`StrayField`, `src/world/stray_field.gd`): on a
  world, one slower than `REST_SPEED` 0.1 m/s for `REST_TIME` 0.5 s goes `FREEZE_MODE_STATIC` and
  feels no pull, **only if** a ray down from it (half its height along up plus `REST_REACH` 0.3 m,
  mask `UNDER_MASK`) hits the ground (`BodyProxy.LAYER`) first. One resting on a landed hull, a
  ramp or another stray stays live, so it falls when the ship lifts off. One below the ground is
  put on it before it freezes (`_onto_ground`). One loaded from the ledger freezes only within
  `ON_GROUND` 0.25 m of the ground (put on it); higher, it loads live and falls. Taking one in hand
  thaws it (Ruling 12).
  World ground is solid only near a `SPACE_ANCHOR`, while strays stay live within 3 km
  (`SalvageField.LOAD_WITHIN`), so a stray left awake where the ground has no collider falls
  through the world. **A new thing that rests on a world needs the same.**
- **Worlds have ground cover** (desert world phase 2; `GroundCover`, `CoverField`). **Boulders,
  on every world, are solid:** 0.5–4 m across (`GroundCover.BOULDER_SIZE`), a third sunk,
  gathered in clusters, most on a desert's talus under the mesas and towers. Each stone's hull is
  in its finest chunk's collision on `BodyProxy.LAYER`, the same body as the ground, so it is
  solid only where the ground is (near a `SPACE_ANCHOR`, above) and `LandingMonitor.is_ground` /
  a ray onto `BodyProxy.LAYER` cannot tell a stone from the ground. **Grass, on deserts only, is
  not solid:** 0.3–0.7 m tufts with no collision. A world creature (the beast) walks among
  them: to its locomotor a stone is ground it must climb or go round, and grass is nothing. Cover is the
  same every visit (from the chunk's own sub-seed), so the stones it meets are too. It is drawn
  round the focus only (stones out to `CoverField.BOULDER_REACH` 240 m).
- **The blowing sand** (`BlowingSand`) is a look, round the focus only; it pushes nothing.
- **Places exist on `p3` (WADIS) for the beast to come** (phase 3, Parts A and B; `PlaceField`,
  `data/places/oasis.json`, `data/systems/kesdra.json`). The oasis is one node in
  `Universe.EXTERIOR_SPACE`, built near the focus and freed far off, so a creature must not
  depend on it being loaded (`WadooSource` offers nothing while it is gone). Its ground is the world's ground: a stamped floor (`TerrainStamp`,
  in `height_at`) is walked like any ground, on `BodyProxy.LAYER`, with no special case. The
  village's walls, shells, foundations, thresholds (0.15 m steps) and palms are solid
  (`StaticBody3D` on `BodyProxy.LAYER`) and its grass, tracks and water are not; wading in the
  pool slows the avatar (`Avatar.wade_factor`), and a creature gets nothing like it yet. The
  tracks (`OasisLooks.tracks`) lead out of the village's breach: they are scenery, and the beast
  itself is not built. Buildings you can enter, as bases, are Part C (not built yet).
- **Hostile pilots stay high.** `ShipPilot.AIR_FLOOR_MARGIN` 2000 m: a hostile ship flies no lower
  than a world's air top plus that, through the static `ShipPilot.above_air(target_v, up, altitude,
  floor_m)`. It applies to `Sides.HOSTILE` only: the same pilot flies your ship when you hand it
  over, and that must be free to fly low or land (Ruling 11).
- **The floating origin still applies** to anything outside on a world (`CLAUDE.md`): join
  `Universe.EXTERIOR_SPACE` or listen to `Universe.shifted`.

## Commands

- **Tests (Windows):** `& .\who-knows\run_tests.ps1`, or `'-gselect=test_name'`.
- **After adding a `class_name`:** `<godot> --headless --path who-knows --import`.
- **In a Linux cloud container** (no Godot installed): download
  `https://github.com/godotengine/godot/releases/download/4.5.1-stable/Godot_v4.5.1-stable_linux.x86_64.zip`
  (the standard build runs this GDScript-only project), then
  `godot --headless --path who-knows -s res://addons/gut/gut_cmdln.gd -gconfig=res://.gutconfig.json`.
- **Frame time:** `godot --headless --path who-knows --script res://test/probes/npc_probe.gd`.
- **Renders:** without `--headless`: `godot --path who-knows --resolution 1280x720 --script
  res://test/probes/<render>.gd -- <abs out dir>`. In a container: `apt-get update && apt-get
  install -y mesa-vulkan-drivers`, then prefix with `xvfb-run -a -s "-screen 0 1280x720x24"`.
- **Wadoo in the game:** `wadoo_play.gd -- <abs out dir> [hall|things|harm]` (a living town, then the
  hall, the tasks, or a fight; a few minutes each). **A person's poses up close:** `wadee_poses.gd --
  <abs out dir>` (seconds: a Sunguard's staff, shot, roll, stagger, fall, a villager cowering; prints
  `HAND_TURN` for the wanted lean `WANT_UP`).

## Specs to read for depth

- `docs/superpowers/specs/2026-09-26-npc-foundation-design.md` (§21 is what was built).
- `docs/superpowers/plans/2026-09-26-npc-foundation.md` (task order that worked: inside first,
  then outside; renders at the end of each NPC).
- `docs/superpowers/specs/2026-09-24-asteroids-design.md` §4 (floating origin), §18 (big rocks
  in detail: the ground skitters walk on).
