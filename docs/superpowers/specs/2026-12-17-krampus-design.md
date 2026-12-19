# The Krampus of Kindl (design 4 of the Christmas Moon brief)

**Status:** designed 2026-12-17; **approved by the owner 2026-12-17**. Not yet built beyond the look and motion spike (§15). The owner settled the
decisions marked *Owner* (the questions of §3, the concept look B, the bulkier build, the forest
setting, the motion), and said "keep" to the look and the motion. Everything marked *My call* is
mine, made under *the owner decides what they are; I decide how they are made*.

**Builds on:**
- the brief, *Christmas Moon: The Krampus Awakening* (2026-12-11), and Kindl's sheet
  (`docs/design/worlds/kindl.md`);
- Kerzental, the village (`2026-12-11-kindl-village-design.md`, merged), and the villagers
  (design 3, branch `kerzental-people`, **not yet merged**: `KerzentalSite.scare`, `KerzentalState`);
- the NPC foundation (`2026-09-26-npc-foundation-design.md`) and the `building-an-npc` and
  `designing-an-npc` skills;
- the day and night cycle (another session's design, branch `day-night`): **assumed to exist**, as
  the owner said.

**Spike (kept, committed on `claude/krampus-6e7af2`):** `tools/blender/krampus_base.py` (model and
clips), `src/npc/krampus_palette.gd`, `krampus_look.gd`, `assets/krampus/krampus_stalker.glb`,
`test/unit/test_krampus_look.gd`, `test/probes/krampus_render.gd`. The concept is
`docs/concepts/krampus/index.html`.

## 1. Intent

Kindl's forests are not empty. The **Krampus** are the moon's own people of the old stories: an
ancient native species that slept for centuries in caverns under the ranges (the source of the
villagers' folklore), until the Overseers woke them all to test as recruits in hidden forest labs,
and lost control. They roam the forest in small packs. You hear their **bells** before you see
them; then you see **amber eyes** between the trunks; then a tall, bulky, horned thing that
walks like it owns the dark. They hunt whoever walks the forest: tourists first, and you. Kill one
pack and, the next night, the rest come for the town, and the player must help hold it.

This design builds **the stalker**, the first kind, completely (look, motion, mind, packs, the
siege, the drop) and plans the other three kinds (brute, lurker, ancient) so that they come later on
the same rig without rework.

## 2. Goals, non-goals

**Goals**
- A stalker that is frightening from 20 m at dusk and readable as a Krampus at 7 m (the owner's
  reference image: tall, gaunt, hunched, matted black fur, long ram horns, amber eyes, clawed
  arms, hooved legs, a belt of bells).
- A pack that hunts like a pack: prowling together, circling, one closing while the others wait.
- A forest phase and a siege phase tied by one event: you bring a Krampus bell back to the mayor and then sleep
  in the inn bed (§7; the owner's decision, 2026-12-18).
- A frame cost the game can carry: **eight stalkers in view plus the town at or over 80 fps**.

**Non-goals (this design):** brutes, lurkers, ancients (planned in §10, built later); the Overseer
lab and collars as places (the mission design); what the bell is *for* (the mission design); the
character-builder follow-on; sound files (bells and growls are `Synth`).

**Anti-goals:** a creature that is cute or comic; fur simulation; per-stalker unique models; sound
files; anything that reads as the Wadees' smooth lifelike people (these are Kindl's folk-tale beasts).

## 3. Decisions

| # | Decision | By |
|---|---|---|
| 1 | Kinds: the **stalker first**, then the family (brute, lurker, ancient) | *Owner* |
| 2 | First met **prowling in packs of 2-3** in the forest | *Owner* |
| 3 | A **tough melee hunter**: ordinary guns work, about a dozen pistol hits, a fast lunge, claws up close, staggers when hit | *Owner* |
| 4 | **Forest first, town later**: they stalk the forest and hunt tourists; once the player kills one forest pack, **the next night** they attack Kerzental and the player must help defend it | *Owner* |
| 5 | "The next night" is the **day and night cycle**, which another session builds; assume it | *Owner* |
| 6 | Small packs; **ancients lead** (each leads a region); forest about 5 packs of 2-3, siege 6-8 at once in 2-3 waves; brutes and lurkers join later; some wear collars | *Owner* |
| 7 | A killed stalker leaves **its belt bell** | *Owner* |
| 8 | They **roam any forest and can spawn at random** (not tied to one place) | *Owner* |
| 9 | The look is concept **B, "Folk tale"**, built **bulkier** than the first spike, and seen **in the forest** | *Owner* |
| 10 | The look and the motion are **kept** as spiked | *Owner* |
| 11 | The model is **made in Blender from a script** (`krampus_base.py`), not from a CC0 base mesh or motion library: the creature is not a human and no library has reverse-knee gaits | *My call* |
| 12 | **One mesh, two surfaces, one palette texture** (fur gradient, horn gradient, amber eyes), shadows near only, far motion at 15 Hz: the Wadees' crowd design | *My call* |
| 13 | **Bells ring in step with the gait**, sound by `Synth` through the air (on a world air carries sound, desert spec §6.4), no files | *My call* |
| 14 | The Overseers' collars (brass neck ring, slot `BRASS`) are a later model option, a **clue** | *My call* |

## 4. Who they are

- **Stalker.** About 2.9 m with horns, hunched, arms to the knee, reverse-knee legs ending in cloven
  hooves, a long goat's head with ram horns, a belt of four bells and a ragged fur loincloth. It
  walks upright at a prowl (1.4 m/s) and runs on its knuckles (5.6 m/s). It does not speak. It
  rings.
- **Their lives.** They hold ground in the forest, drift between a pack's home and the places
  people go, and are drawn to a lit window, a lamp, a shot and a voice. They are not hungry for
  anything: they are *tested*, and they hunt what moves in their forest.
- **The Overseers.** They woke them; a few stalkers wear brass collars with a blinking light (a
  later clue for the mission). The Krampus resent the people who woke them.

## 5. Minds

The mind is the standard five layers (`building-an-npc`): the species is data, the behaviours are
files, the site knows the place.

**Senses** (species data, *my call*): sight 45 m in a 140° cone, `dark_sight` 0.8, `near_sense` 6 m;
**sound** (air carries it: shots, voices, a running player, a sprung door) heard to 80 m; sees lights.

**Needs:** `hunt` (rises when nothing to stalk, eased by a find), `pack` (company: rises alone,
eased near packmates), `fear` (rises when hurt or a packmate falls; at high fear a stalker falls
back, never flees for good).

**Behaviours** (ids are file names in `src/npc/behaviours/`):

| id | meaning | reflex? |
|---|---|---|
| `prowl` | the pack's ordinary day: walk the pack's circuit through the forest, stopping to `watch` (head-scan) | no |
| `stalk` | a target is known: shadow it at 14-25 m, trees between, circling, never straight in | no |
| `ring_in` | the pack closes: each takes a different side at 8 m | no |
| `lunge` | within 8 m with a clear line, spring (clip `Lunge`, 4 m in 0.8 s) | **yes** |
| `claw` | within 2.2 m, swipe (`bite` intent: 18 damage, push 4, reach 2.2) | **yes** |
| `roar` | on first sight, calls the pack (stimulus `Stimulus.SOUND`, radius 120) | no |
| `fall_back` | fear high: retreat to the pack's edge, stay watching | **yes** |
| `siege_march` | siege phase: walk to Kerzental's gate and the inn door, attack what they meet | no |

`stalk` and `ring_in` read the pack from `NpcDirector.herd_of(npc)`; none reads the world: the site
(`KrampusSite`) tells the context where the target's last known place is and where the trees are.

**Health:** `max_health` 130 (a pistol bolt is 10: about a dozen hits; a rifle fewer), `knocked_out_for`
0 (they die). A wound that took health is told to the site (`NpcSite.wounded`); a wound staggers
(`KrampusLook.hurt`: `Hit`) and a stagger breaks a lunge.

**The pack:** 2-3 records sharing a `group`; a pack's circuit is a loop of five points 80-250 m
across in the site's frame.

## 6. The forest phase

- **Population** (`KrampusPacks`, a pure static recipe, seeded): Kindl's forest is cut into
  400 m cells; a cell hashed to a pack (about 1 cell in 6 that is mostly `WorldTerrain.in_forest`)
  holds 2-3 stalkers with ids `"krampus:<site>:<cell>:<n>"` and homes in the site's frame
  (`UniversePoint`s, never engine positions). "They can spawn anywhere there is forest" falls out:
  no place is special. At the start the forest within 2 km of the track holds about five packs.
- **Site and source** (`KrampusSite`, `KrampusSource`): a source offers records near an anchor,
  one site per cell, as `RockLifeSource`; `GroundWalker` over the terrain (its `open(p)` is false
  in water over the knee, `WorldTerrain.KNEE`).
- **Tourists:** Kerzental's tourists (design 3's throwaway people) wander into the forest; stalkers
  notice them by sight and sound, stalk and kill them (the `NpcLedger` keeps the dead). A pack that
  killed returns to its circuit. This makes the forest dangerous before the player arrives.
- **Finding them:** bells first. `Synth.bell` rings at each step, quieter with distance (heard to
  80 m); then eyes (two amber points, `EYE_ENERGY` 2.6, past the bloom threshold 1.0); then the
  body. Kindl's mist and dusk do the rest. No sensor source: the forest is where you look.
- **Drop:** a stalker killed leaves **its belt bell** (`bell`, item, `never_made` false): dropped
  behind it (`RockSite.behind`'s lesson: never under the body). What it is for is the mission's.

## 7. The siege

**The mission arc (the owner's, 2026-12-18).** The siege is beats 2-3 of six:
1. People send you to the mayor, who begs for help. *(Kerzental's: built.)*
2. Kill a Krampus in the forest, **return its bell to the mayor**; the village thinks it is over, relights, and asks you to
   sleep at the inn. *(Stage 1 makes the bell; stage 2 takes it in.)*
3. You sleep, **wake to the full siege**, fight it off and protect the villagers. *(Stage 2.)*
4. Afterwards you find evidence that the Overseers control the Krampus, and of a lab nearby.
5. The lab: a small clone garrison and a few Krampus; destroy their control devices.
6. Report back; the village celebrates; the mayor's daughter takes you round it. *(4-6 are the owner's later designs.)*

- **The trigger is a sleep, and the siege is always at night** (the owner, 2026-12-18; never in daylight). There is no
  `DayNight.night_began`. The flight scene registers one `SleepEvents` provider (day-night spec §4, "the Krampus's visit
  on Kindl"), `KrampusSiege.provide`. It answers `{"at", "what": &"siege", "data": {}, "carry": true}` only when the world is
  Kindl, `KerzentalState.mission` is `bell_returned`, `KrampusState.siege` is `none` and you lie in a bed in Kerzental
  (`Bed.lay_down` tells the scene which bed). When `at` is:
  - **night** is the sun under -8 degrees at the village (`KrampusSiege.sun_at`, from the world's axis and the clock). On Kindl
    that is 42% of the 1200 s day, 506 s, and the village at clock zero is 8 degrees up, so the first night is about
    106 s in;
  - lying down in daylight: the dark's start plus `SETTLE` 0.03 of a day (36 s), **however far off**: the sleep carries on
    until it (`Sleeper.CARRY_MAX` 1.5 days, healing capped at full);
  - lying down already in the dark with at least `MIN_DARK` 0.15 of a day left: `SETTLE` after you lie down;
  - lying down in the grey before dawn with less dark left: the next night's.
  - Last, `at` is checked to be dark, and no night in two days' reach means no event: **a daylight siege cannot happen**.
  Recommendation taken: **carry-on**, not a bed that offers "rest until nightfall". It needs no prompt, no new refusal and
  no second path; a daytime sleeper simply wakes later (at most 1.5 days on, healed). The cost is that you cannot see how
  long you will sleep. A "Sleep until night" prompt in `Bed` would be the cleaner reading; it is a small change if you
  prefer it, and the provider already says when.
- **The state.** The *mission's* stage is the village's, in `KerzentalState.mission` (saved, in `facts()`, so lines read it):
  `""` -> `later`/`accepted` -> `bell_returned` -> `siege` -> `siege_won`; the owner's later designs add `evidence`,
  `lab`, `reported`... after it. Stages only move forward (`advance`), except that a lost siege returns to `bell_returned`.
  *The siege's own run* is `KrampusState` (saved part `krampus`): `siege`, `wave` (0-3), and the people caught
  outside: `outside`, `saved`, `lost` (record ids). `packs_killed` and `pending` are gone: a kill is not the trigger, the
  bell in the mayor's hands is.
- **The bell hand-in.** Rosa Hagn takes a `bell` from your hands (her `takes`), once you have met her; nobody else does.
  It forgives like an offering, sets `bell_returned` and **clears `attack`**: the town relights, the people come out of the inn,
  and her lines ask you to sleep at the inn. `Bed.under_attack` already refuses a bed in Kerzental while `attack` is set:
  before the bell you cannot sleep there, and during the siege you cannot again.
- **Waking.** `Avatar.woke_from_sleep(event)` re-emits `Sleeper.woke`; for `what == &"siege"` the scene calls
  `KerzentalState.begin_siege()` (mission `siege`, `attack` set: the village is under attack and you wake in the inn) and
  `KrampusState.begin(OUTSIDE)`.
- **Who is caught outside (the owner's: not everyone is in the inn).** The children, Leni and Toni, and the rest are in the
  inn when it begins. **Four adults are out:** **Korbinian** (key; the walker on the market ring), **Hans** and **Lena**
  (villagers who walk the ring) and **Josef** (a villager standing by the tree, `KrampusSiege.OUTSIDE`). They are
  at their day places, 10-15 m round the market tree (0, 28), so the cast and the town are unchanged. For them
  `KerzentalSite` keeps `attack` out of their context (`outside`, from `KrampusState`), so they do not turn up in the
  inn when the siege begins; they carry on with their day and **run for the inn only when they see a stalker**: one
  within `FEAR_SIGHT` 30 m (the site asks the live stalkers), or a scare (a villager hurt near them, `scare`, as built).
  Then `kerzental_shelter` (a reflex, 0.95, once `frightened`) takes them in. A person who reaches the inn is `saved`
  (`KrampusState.reach`), and from then on the inn's `attack` holds them there.
- **The stalkers prefer anyone outside.** `KrampusSiegeSite` feeds the pack's shared sighting from the nearest outsider
  (within 60 m of a stalker) before it uses you, so `stalk`, `ring_in`, `lunge` and `claw` go for them, and you are the one who
  can turn them: the way to save them is to draw the stalkers or kill them. `Npc.bite` takes the nearest of you and a
  villager within reach.
- **The waves.** 3 waves of 3, 3 and 2 (8 in all, never more than 8 alive). Records `krampus:siege:<wave>:<n>` come from
  `KrampusSiegeSource` only while `siege` is active: wave 1 at once, 150 m out along the track from the forest edge nearest the
  gate (the first bells are heard about 25 s after you wake), the next when the wave before has at most one alive.
  `siege_march` (score 0.5) walks to the gate and on to the inn door when nobody is in sight. The first sight within
  60 m of the town no longer calls `scare` by itself: a person's own sight and a wound do.
- **Scoring the rescue.** An adult who reaches the inn counts as saved, one killed is lost; they are four. A key villager's
  death (Korbinian, by anyone) is a lost village as the town already has it: you black out and wake at the ship, **and the
  siege resets** (`siege` `none`, mission `bell_returned`, the wave records forgotten, the town relit), so you may sleep
  and try again; the bell is not needed twice. A throwaway's death costs you nothing, but is lost. When the last wave
  is dead the siege ends with `KerzentalState.end_siege(saved, lost)`: mission `siege_won`, `attack` cleared, and **regard +1 if
  nobody was lost**. The mayor says it by `rescue`: *all* (everyone came home), *most* (more saved than lost: candles for
  the names), *some* (fewer: "one pair of hands"), *none* (the inn held, the children are safe).
- **Director budget:** `max_live` 40 outside. Siege 8 + villagers 18 + tourists + the herds is in budget; `test_npc_director`
  proves it.

## 8. Harm and defence

The player's weapons work as on anything outside (`receive_hit`; a pistol bolt 10; Weapons.TARGETS
joins them). A stalker's claws and lunge hurt the avatar through the body's `bite` (the body
delivers every hit). A stalker **staggers** on a wound (`Hit`, 0.6 s). It **dies** on 0 (`Death`),
lies where it fell (`Npc.lies_where_fell`, `CORPSE_FOR` 20 s outside, then goes; the ledger never
wakes it). A killed stalker's pack is told (`fear` jumps) and may fall back.

## 9. The look (built; kept 2026-12-17)

Concept look B, "Folk tale", bulkier (the owner, 2026-12-17: "make them bulkier and put them in the
forest", then "keep this"). The numbers live in `krampus_base.py`: `GW` 1.35 torso, `LW` 1.5 limbs,
`HS` 1.4 head, fur `tl` 0.2 / `dens` 420.

- **Model:** one mesh, about 21k triangles, 31 bones (Hips, Spine, Chest, Neck, Head, Jaw, ears,
  arms and hands, thighs, shins, metatarsals, hooves, four bells, five loincloth flaps), 7 clips baked
  at 30 fps: `Idle` 3.0 s, `Prowl` 1.5 s, `Run` 0.8 s (loops); `Lunge` 2.4 s, `Roar` 2.4 s, `Hit`
  0.6 s, `Death` 1.8 s (once). Its origin is at the feet; it faces +z in the file and -z in the game.
- **Colour:** `KrampusPalette` (a 16-slot palette texture, linear and unmipped so a tuft's root
  fades to its tip and a horn's base to its tip, as the UVs say): near-black fur with a cold
  grey-blue sheen, bone horns, brass bells, amber eyes (their own emissive surface at energy 2.6).
  The sheet `docs/design/worlds/kindl.md` carries the rule (§*The Krampus*).
- **Cost:** one draw per stalker (two surfaces), shadows within 25 m, far motion at 15 Hz. In the
  forest at 1280x720, eye height 1.6 m, GTX 960: 1 stalker 118 fps, 3 stalkers 113, 8 stalkers 101,
  while other sessions ran headless tests (**re-measured quiet: §14**).

## 10. The other kinds (planned, not built)

The model script is parametric on purpose (`GW`, `LW`, `HS`, horn constants, fur, the collar): a kind
is a new call, not a new model.

| Kind | Role | How it differs |
|---|---|---|
| **Brute** | slow, hard to hurt, breaks doors and barricades | `GW` 1.8, `LW` 2.0, shorter legs, no lunge; heavier `claw` |
| **Lurker** | ambush from standing still among the trunks, fast and fragile | thin, `GW` 0.9, long limbs, `ambush` behaviour like the Glinter's |
| **Ancient** | leads a region; a boss; roars to rally | 1.4x tall, huge horns, bell chain, collar or none; `hold_court` |

## 11. How it is built (stages)

1. **The stalker in the forest** (this branch + new): `KrampusSpecies` `.tres`, `KrampusPacks`,
   `KrampusSite`, `KrampusSource`, the behaviours `prowl`/`stalk`/`ring_in`/`lunge`/`claw`/`roar`/
   `fall_back`, `NpcLooks` entry `krampus`, bells by `Synth`, the drop, tests, frame probe.
2. **The siege** (beats 2-3 of the mission, §7), in parts:
   - **2a Mission stages and the bell hand-in** *(built, `f2d0af8`)*: the stages in `KerzentalState` (forward-only, saved,
     `rescue()`), the mayor takes `bell`, her lines for `bell_returned`, the siege and each rescue, `attack` cleared.
   - **2b `KrampusState`** *(built)*: the saved run, who is outside, saved, lost, and the reset.
   - **2c The provider, night and the waking** *(built)*: `KrampusSiege` (the dark, `at`, `provide`, `sun_at`), `SleepEvents` `carry` and
     `unregister`, `Sleeper.CARRY_MAX`, `Bed.lay_down`, `Avatar.woke_from_sleep`, the scene's wiring and the reset; tests
     include the real village's sun and the real scene.
   - **2d The outsiders and the waves** *(built)*: `KerzentalSite.outside` (no `attack` for them, a stalker in sight frightens them, reaching the
     inn is `reach`), `KrampusSiegeSource` and `KrampusSiegeSite`, wave release, `siege_march`, the outsiders as the
     pack's sightings, the end (`end_siege`), the dead counted (`fall`).
   - **2e The body** *(built)*: `Npc.bite` reaches villagers; a villager wounded or killed through `KerzentalSite`; the reset on a key death
     clears the wave records.
   - **2f Proof** *(built)*: probe `krampus_siege.gd` (bell, sleep in the day, wake at night, four outside, hold the inn; 8 stalkers + 18 villagers
     fps on a quiet machine), `test_floating_origin_scene`, `test_npc_director` at the budget; skills, *As built*.
3. **The family:** brute, lurker, ancient (the script's constants), each a species and a stage.
4. **Collars and the lab clue:** a model option, one mission design later.

Stage 2 needs the villagers and the day and night cycle's `SleepEvents`/`Sleeper`: both are merged into main
(2026-12-18), and no clock signal is needed. Tourists as prey wait for their own design.

## 12. Builder's check (`building-an-npc`'s questions)

1. **Space:** outside, on Kindl, the exterior director, `BY_DISTANCE`, floating origin (records are
   `UniversePoint`s; `Npc.setup` joins `EXTERIOR_SPACE`).
2. **Place and count:** `KrampusPacks` on `KrampusSite` per 400 m forest cell, about five packs near
   the track at the start, siege 6-8.
3. **Movement:** `GroundWalker` over the terrain, plus a `lunge` leap as a short fast `go` (no new
   locomotor if `GroundWalker` takes `speed` > 1; else a `leap` option).
4. **Senses:** sight, sound (air), lights, near sense (§5).
5. **Needs and behaviours:** §5.
6. **Look and sound:** `KrampusLook` (built), bells by `Synth`.
7. **Finding it:** by ear and eye; no sensor source.
8. **What the player does:** shoots, is clawed, takes its bell; nothing else.

## 13. Risks

- **Cost grows with the pack's behaviour**, not the model: `NpcDirector` budget 1 ms, probe it at 8.
- **Bells in a siege** could be a wall of noise: voice limit per director (`Synth` voices cap).
- **Fur in the shadow cascade:** 21k triangles x 8 shadowed: the SHADOW_WITHIN 25 m keeps it down;
  watch it with a lamp in view.
- **The lunge clip does not travel:** the locomotor drives the 4 m; the clip only poses the spring.
- **A dependency:** stage 2 reads `KerzentalSite` (`scare`, the shelter reflex), `KerzentalState` and `SleepEvents`/`Sleeper` (all merged).
- **Rescue needs the inn's distance:** the four outside must be far enough from the door that stalkers at 6 m/s beat a villager's
  jog (about 2.4 m/s) to them from 30 m: measure the market tree to the inn door in the real scene before tuning `FEAR_SIGHT`.
- **A long sleep:** a daytime sleeper wakes up to 1.5 days on (healed); say so in the mayor's line ("sleep until the dark").
- **The village shown twice:** the bell relights the town before the siege darkens it (`attack` is both the refuge and the
  bed's refusal); look at both at eye height.

## 14. How it is proved

- Catalogue: `test_npc_catalog` (every behaviour, locomotor, look id), species read-back test.
- Look: `test_krampus_look.gd` (built): one mesh, two surfaces, every clip, speed picks the clip,
  dead stay down, palette slots, modest triangles; `test_visual_style_rules` (built).
- Population: determinism, unique ids, forest-only homes (`test_krampus_packs`).
- Mind: each behaviour from a made-up context (`test_krampus_behaviours`).
- Real scene: wakes unseen, sleeps when you leave, holds its place through `Universe.shift`
  (`test_floating_origin_scene`), a pack stalks a tourist, a siege reaches the gate.
- Frame rate: `test/probes/krampus_render.gd` (built): 8 stalkers in the forest plus the town, quiet
  machine; the budget is 80 fps and 1 ms for all NPC work (`npc_probe` filled to `max_live`).

## 15. As built

### Stage 0: the look and motion spike (2026-12-17, branch `claude/krampus-6e7af2`)

- Built: §9. `krampus_base.py` (model, rig, 7 clips; run
  `blender -b --factory-startup --disable-autoexec --python krampus_base.py -- <out> [render]`),
  `KrampusPalette`, `KrampusLook`, the look tests, `krampus_render.gd` (spots `kr_*`, `kf_*` forest
  stills, `km_*` motion series saved as frames).
- **Lessons learned:** put into the `building-an-npc` and `designing-an-npc` skills' *Mistakes
  already made*, in the same branch (bmesh index slicing, hole-filling vertices, the default cube,
  two-surface looks, `_forest_at`).
- Measured: §9 (rough). Quiet re-measure in the next section when taken.

### Stage 1: the stalker in the forest (2026-12-17, branch `claude/krampus-6e7af2`)

- **Built:** §11's stage 1 less the tourists: `krampus_stalker.tres`; `KrampusPacks`, `KrampusSite` (a `KindlDeerSite`), `KrampusSource`
  (in `flight_test` as `krampus_packs`); the behaviours `prowl`, `stalk`, `ring_in`, `roar`, `lunge`, `claw`, `fall_back` on
  `KrampusHunt`; a `Claw` clip (0.7 s) in the model; the belt bell (`bell` item, `Synth` `krampus_bell`, rung by `KrampusLook` once
  a step); look id `krampus` in `NpcLooks`. Numbers are in `building-an-npc`'s `reference.md` (*The Krampus stalker*).
- **Where it differs from the text:**
  - Needs are `fear` only. `hunt` and `pack` were not needed: a hunt is the pack's shared sighting (`hunt_for`), a pack's company is
    the site's mates.
  - A pack "calls" the others through the site (what one sees, all know for 7 s; a shot that wounds one tells all where it came
    from), not by a sound stimulus. The roar is a clip.
  - The lunge is a 0.9 s crouch then a 0.55 s spring through where you stood at 1.45 x top speed (about 5 m); `GroundWalker`
    took a speed over 1, so no new locomotor.
  - `bite_reach` is 2.6 (the body measures from its middle to your feet): about 2.0 m along the ground.
  - The village is kept clear by 450 m (`VILLAGE_CLEAR`), which §6 did not say: the forest phase should not begin at the gate.
  - **One pack placed by hand** (the owner, 2026-12-18: walking the woods from the village to the Badehaus they met none, as
    the Badehaus is 343 m out and the whole walk lay inside the clearance). Kerzental's layout (`data/places/kerzental.json`,
    `"krampus"`) puts three stalkers, `kerzental_track_woods`, 268 m out and about 45 m north of the track at 150 m along it,
    prowling a 70 m circuit (`KrampusSite.circuit`), so the track runs through it and it never comes nearer the village
    than about 200 m. `KrampusPacks.placed` makes it; `KrampusSource` offers it as a cell's. Played with
    `krampus_play.gd track`: all three woke, hunted and clawed; 123 fps at the pack.
  - Tourists as prey wait for the villagers (not merged).
- **Played:** `test/probes/krampus_play.gd`. A pack of two woke, prowled at 1.5 m/s, and when it saw you on foot at 36 m: roar, stalk (run
  to catch up), ring in, lunge, claw (18 hp a claw, about 30 hp a second from two). Shot dead (13 pistol bolts) one left one bell
  and the other's fear rose by 0.45 and it kept hunting. About 4 packs (10 stalkers) lie within the village's 1.8 km.
  Frame rate 162-173 prowling, 132-176 in the hunt, at 1280x720, eye 1.6 m, GTX 960, some headless tests running.
  **Quiet machine** (2026-12-18, main 1b52f57 merged, no other Godot running): pack 48_15 (`herd=2`) 176 fps prowling (gpu 5.0 ms, cpu 0.8 ms),
  140 fps in the hunt (gpu 6.6 ms, cpu 1.2 ms): the 80 fps floor holds with room. The three-stalker pack 40_32 (the probe's first pick) never
  saw the probe's avatar: it walks away at 1.5 m/s through dense forest (perception has a line-of-sight ray), so run `krampus_play.gd` with `herd=2`.
- **Left (after stage 1; the siege is built, see below):** tourists, collars, the family; whether a claw every 1.1 s is too much for two (the owner's call at
  play); a quiet-machine reading.

### Decision 2026-12-18: what starts the siege (the owner's, for the mission arc)

- The siege begins when you **sleep in Kerzental's inn after returning a bell to the mayor**, through `SleepEvents`, not at a
  clock's "night began". §7 and §11 are rewritten to this. **The earlier assumption of a `DayNight.night_began` signal is
  dropped:** day-night has none (only `WorldClock.advanced`), and this design now reads no clock. `packs_killed` and
  the `pending` state are gone with it.
- Stage 2 is planned in §11 (2a-2f). Conflicts and choices found while planning are listed with the plan's report to the owner.

### Decision 2026-12-18 (2): at night, with some outside

- **Night only:** the siege never comes in daylight; the sleep carries on until night if it must (§7). Built as 2c.
- **Not everyone is in the inn:** the children are; four adults (Korbinian, Hans, Lena, Josef) are caught outside, and you save
  them by drawing or killing the stalkers. A rescue is scored (§7) and the mayor speaks to it. Built: the scoring
  state and her lines (2a, 2b), the outsiders' behaviour and the waves (2d), the bite (2e), and the proof (2f, below).
- **Changes to code that was not the Krampus's:** `Sleeper` (`CARRY_MAX`, healing capped at full), `SleepEvents` (`carry`,
  `unregister`), `Bed` (`lay_down`), `Avatar` (`woke_from_sleep`), `KerzentalState`, the mayor's `takes`, `lines.json`. Each is
  small and tested; `test_sleeper`'s "second sleep" test now allows the provider to be asked twice.

### Stage 2d-2f: the siege's waves, the people caught outside, the bite, and the probe (2026-12-18, branch `claude/krampus-6e7af2`)

- **Built.** `KrampusSiegeSource` (waves 3, 3 and 2; wave 1 at once when `KrampusState.active()`, the next when at most 1 of those let go is
  alive; records `krampus:siege:<attempt>:<wave>:<n>` 90 m up the track from where it begins, 5 m apart; when the last wave is dead,
  `run.finish()` then `KerzentalState.end_siege(saved, lost)`), `KrampusSiegeSite extends KrampusSite` (Kerzental's own node and design:
  the same frame; `town`; `fill` gives each stalker `prey` (the nearest outsider within `PREY_RANGE` 60 m, also made the pack's sighting) and
  `march_to` (the inn's door); `bite_prey` is the nearest outsider within reach), the behaviour `siege_march` (0.5: with no one to
  hunt, run to the door, walk within 30 m, stand within 3.5 m), `NpcSite.bite_prey` and `Npc.bite` (the nearer of you and what the
  site offers), `KerzentalSite.run`/`threats`/`outsiders()`/`people()`/`door_point()`, `FEAR_SIGHT` 15 m and `AFRAID_FOR` 10 s.
  `KrampusState.attempt` (numbers a try; kept over a reset) and `finish()` (anyone still out is saved).
- **How the four behave.** `fill` gives an outsider `attack` false (so no one goes in at the siege's start) and `frightened` only once a stalker
  has been within `FEAR_SIGHT` m of them, for `AFRAID_FOR` s after; then the existing `kerzental_shelter` reflex runs them to the inn. In the
  inn they are `run.reach`ed (saved) and from then on stalkers cannot bite them: `bite_prey` offers outsiders only, the stalkers do not enter,
  and the inn's people are safe (one of the §7 assumptions, now tested). A death goes through `KerzentalSite.died`, which counts it (`run.fall`)
  before the old key-death rule resets the siege.
- **Stalkers and a runner.** With `prey` a stalker does not wait for its nerve and does not circle: `ring_in` scores 0.7 at any range and
  runs straight at the person (RUN, 5.7 m/s against a villager's 2.7); `stalk` stays out; `lunge` and `claw` use the prey as they use you.
- **Measured** (`krampus_siege.gd`, the real scene): the inn's door (`door_out`) is at east -11.7, north 34.4; the market ring walkers' distance to it
  runs 4-24 m (Korbinian 5-23, Hans 4-24, Lena 4-23), Josef stands 15.2 m off. A villager is caught if the stalker is more than about
  `F/(5.7-2.7)` short of reaching them first, i.e. `FEAR_SIGHT` 15 m catches whoever is more than about 16 m from the door; the stalkers
  begin to hunt them from 60 m, so a person on the far side of the ring is lost and one near the door is saved. In four runs with
  you standing in the square, all four were saved by a few seconds each time (the stalkers clawed at the door as the last went in);
  an earlier run with the probe blocking the doorway lost one and reset the siege through the key villager.
- **Played** (1280x720, eye 1.6 m, GTX 960, no other Godot): the siege won by shooting in 146 s (all 8 dead, `siege_won`, rescue all, regard +1,
  the mayor's thanks); the worst case, all 8 stalkers released at once (`flood`) with 18 villagers live: 95 fps on foot in the square, 106 from
  the ship (gpu 8.4 ms, cpu 2.1-2.6 ms). Floor 80: held.
- **Choices to know about.** (1) Stalkers never enter the inn. (2) Kindl's deer and the stalkers' fear never faded (a site's `fill` eased
  `ctx.needs` before the brain had set it); fixed in `KindlDeerSite.fill`, so deer now also calm down. (3) The probe's `flood` mode releases
  the waves together; the game's cap is 4 awake at once. (4) The siege ends at `siege_won`; beats 4-6 are not here. (5) The mayor's line while the
  siege is on no longer says some are still out (it is true only sometimes).
