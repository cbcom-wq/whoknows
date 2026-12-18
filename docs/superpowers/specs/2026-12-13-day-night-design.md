# Day and night on Kindl, and sleeping in beds

**Status:** draft for the owner's approval, 2026-12-13. Nothing is built from it yet. The throwaway spike
that informed it is on branch `day-night` (`src/world/sun_clock.gd`, `test/probes/day_night_handoff.gd`) and
is rebuilt properly from this, not kept.

## Why

Kindl's light has been fixed on purpose ("fix for now but we will spin later", the owner, 2026-11-30; snow-moon
spec §6a): a place is always afternoon, dusk or night, and night comes only by walking east. The owner now wants
the moon to turn so every place gets a day and a night, and **beds that let the player pass the time**. Sleeping
heals, and it is where night events happen, the Krampus's first of all (the Krampus brief's designs 2-4 build on
this hook, not the other way round).

## Goals

- **A day and a night on Kindl** that you watch happen: the sun climbs, sets, the sky, haze, shadows, WADIS-shine
  and WADIS's phase follow, all through code that already reacts to the sun.
- **Beds that pass time:** lie down, the view fades, the clock jumps ahead, you wake healed. Ship bunks and the
  Gasthof's guest-room beds first.
- **Night events on sleep,** by a hook other designs (the Krampus first) plug into.
- **The clock is saved** and a game with no clock saved starts exactly in today's light.
- **Every other world and all of space look exactly as they do today.**

## Non-goals

- Really rotating the ground. Nothing on or under the ground moves (see Approaches).
- Orbits, WADIS's own day, other worlds' clocks. The mechanism is per world and generic; only Kindl is given a
  clock here. WADIS has its own sheet and a fixed golden light the owner approved; changing it is its own design.
- Lamps and window glow switching on at dusk (Kerzental's lights stay as built; a follow-up).
- Simulating the world while you sleep. Nothing moves in the black; villagers' and creatures' schedules belong to
  the villagers' design.
- Lying-down animation, bedding, sleep sounds beyond the fade: polish for later.
- The Krampus himself. This design only gives him a place to arrive.

## Anti-goals (a failure even if it "works")

- A visible **pop or jump of the sun** when you fly out of Kindl's air, or back in.
- Any new **rotating frame**: saves, landing, belts and the floating origin stay as they are.
- Taking Kindl **under the 80 fps floor** (GTX 960, 1280x720).
- Time as a **pressure**: the clock is scenery, not a survival timer.

## Constraints

- The **80 fps floor**, **floating origin** (CLAUDE.md): the new light and sun disc are in `Universe.EXTERIOR_SPACE`
  under a parent that never moves; `test_floating_origin_scene.gd` must pass.
- **One shadowed light** is the budget: only the apparent sun casts shadows while the two are crossfading.
- **Colours from the palettes**; no new shader (`test_visual_style_rules.gd`).
- The style guide's rule: *changing a world's style needs the owner's approval, and the sheet, code and tests change
  together.* Kindl's sheet (`docs/design/worlds/kindl.md`) says "Kindl does not spin" and "night comes by walking
  east"; it is updated in the same branch, and the look of the cycle is shown to the owner from renders
  (a checkpoint, below).
- The star-systems spec's "no rotating frames" still holds: this design does not rotate any frame.
- The **`building-a-ship` skill** is updated in the same branch (bunks become usable: checklist, *Mistakes already
  made*, `reference.md`, a `ship_probe.gd` line), per CLAUDE.md.

## Approaches considered

1. **Spin the ground for real.** Everything on Kindl is positioned as lat/lon on a fixed body: places, terrain
   chunks, forests, colliders, saved ships, NPCs, the floating origin (about 270 files touch `UniversePoint`s).
   It would be right from orbit and need a rotating frame under all of it, with a frame-rate risk on top. Rejected.
2. **Slide the sun.** Keep the ground still; the sun's apparent direction turns about Kindl's axis with a clock, and
   glides to the true star's direction as you climb out of the air. Cheap, but you would watch the sun swing across
   the sky during the climb. Rejected as the handoff.
3. **Turn an apparent sun and cross-fade to the true star above the air** (**chosen**, the owner, 2026-12-13, after
   probing it). Inside Kindl's well the sun and its light are an *apparent* one, the true star's direction turned
   about the moon's axis by the clock. As you climb, its light and disc fade out while the true star's (the real,
   flyable star, unchanged, in the same place for every world and for the map and the warp) fade in over a wide
   band that ends before the well does. Probed on the real scene, night and day starts: it reads as a sunrise you
   climb into, not a swap.

## What the probe found (the basis of the numbers below)

From Kindl's landing at deep night (the apparent sun 35° under, the true sun 33° up), 150 m to 2.3 km:
- A narrow band (586 to 1012 m, the top of the air at 1066 m) **pops**: moonlit to full daylight in about 300 m.
- A **wide band** (107 m to 2345 m, 0.1 to 2.2 of the air top) is **a steady brightening**: the snow warms from
  WADIS-shine to sunlight and the shadows swing round; the sun comes up as a dim ember and warms to cream.
- With **two suns** (apparent 15° up, true 33° up, 132° apart) one dims in one part of the sky while the other
  brightens elsewhere; they are never in a cockpit's view together. Sky is black above about 1 km, so the
  handoff happens against black.
- **Not yet known:** the frame rate (the owner's game was running on the same GPU), and two suns closer than about
  60° (both half-faded at once).

## The design

### 1. The clock

- A **`WorldClock`** node (beside `AirMood` in the flight scene; mirrors how `PlanetShine` is wired) owns seconds
  elapsed for each world that has a clock. A world gets one from its design (`data/systems/kesdra.json`): Kindl's
  **day is 1200 s** (20 minutes). Worlds without one behave exactly as today.
- **Clock zero is today's light.** The turn is `angle = TAU * seconds / day`, so a new game and any old save start
  with the landing in its afternoon and Kerzental on its dusk line (the sun 8.24° up). Time then carries a place
  from afternoon through dusk to night (the sign of the turn is chosen so the sun *sets* before it rises).
- It **runs whenever the game does**: aboard, in space, indoors. (Indoors the interior is not lit by the sun, so
  nothing shows.)
- `advance(world, seconds)` is the one way time jumps (sleep uses it).
- **Saved:** one number per clock world in `SaveGame`; missing means 0.

> **Amended 2026-12-17 (the owner, after playing it):** the crossfade below showed two suns on the climb, and the
> other planets sat round a sun that was not the one lighting you. §2a replaces the second light, the second disc
> and the band of §3; the rest of §2 stands.

### 2. The apparent sun (rebuilt from the spike's `SunClock`)

One class owns all of it: `apparent_star(system, focus)` (the true star's point, or, inside a clock world's well, the
same distance away in the direction turned about the axis perpendicular to the ways to the planet and the star, as a
tidally locked moon's orbit would be) and `true_share(where)` (0 on the ground, 1 above the handoff and outside
the well). Used by:
- `Whereabouts.sun_up()` (so `AirMood` and everything on the sun's height follow);
- `StarSystem.place_all` (the sun's aim, the apparent disc and halo, the true disc and light, the far bodies'
  phases and `LimbGlow` direction); main light aims at the true star again once `true_share` reaches 1;
- `PlanetShine` (WADIS-shine and WADIS's lit share follow the apparent sun);
- `AirMood` (the main light's energy is scaled by `1 - true_share`; the halo by the same).

The **true sun light** is a second `DirectionalLight3D`, unshadowed, in `EXTERIOR_SPACE`, with the main sun's
colour and mask, energy `full * true_share`. The **apparent disc** is a copy of the star's mesh at the apparent
direction (`BodyProxy.placement`), faded by `true_share`; the true star's mesh fades in as it. WADIS stays **fixed in
Kindl's sky** (tidal lock); its phase cycles as the sun goes round.

### 2a. One sun that merges (replaces the crossfade, 2026-12-17)

- **One sun, always.** No second light and no crossfade: the main light, the one disc and its halo are the
  apparent sun everywhere near a clock world.
- **The merge.** The clock's angle is unwound as you leave: the apparent sun is turned by
  `angle * (1 - merge)`, where `merge` is a smoothstep of your height over the world's sphere from `MERGE_FROM`
  (the air's top, about 1.07 km on Kindl) to `MERGE_TO` (60 km). At 60 km the apparent sun sits on the true star,
  and from there the sky is today's. Smoothstep's flat start keeps the ground exact (a summit over the air's top
  sees a turn short by thousandths of a degree). The worst case, a full night-to-day swing, crosses the sky at about
  0.55°/s at cruise (120 m/s).
- **The merge reach.** A clock world's sun is apparent wherever its sphere is within `MERGE_TO`, inside its well or
  not. A test holds it clear of every other world's well (Kindl's ends about 113 km from WADIS's centre; WADIS's
  well is 55 km).
- **Far bodies hidden.** While `merge` is under `FAR_FROM` (0.9) only the clock world and its planet are drawn of the
  system's bodies: the star's own mesh, the other planets and moons, and the belts are hidden. They fade back in from
  `FAR_FROM` to 1, when the apparent sun is within a tenth of its first turn of the true star, so they come back in
  place. Ships, rocks and anything made stay. The HUD marks nothing in space while you are on a world (the owner, 2026-12-17): no body, moon or cluster, and no course to one, inside any world's well or near Kindl until its far bodies are back (`BodyContacts.out_of_sight`); a course to a place on the world stays.
- Seen from far off, the clock world's lit side sweeps round as the merge ends: it reads as a phase change.

### 3. The handoff band (replaced by §2a)

From **0.1 to 2.2 of the world's air top** (about 107 m to 2.35 km on Kindl), smoothstep. A test asserts it ends
inside the well (`well_radius` minus the ground radius) for every clock world. *(My call: the numbers are the
probe's, tuned from the two runs above; tune again at the checkpoint.)* Shadows pass to the main light when
`true_share` reaches 1; if that pop shows, the builder fades it.

### 4. Beds and sleep

- A **`Bed`** is an interactable like `Seat` (`interact(avatar)`), with a prompt. Ship bunks (`interior_props.gd`) and
  Gasthof guest-room beds are made beds; the Gasthof's `.glb` gets a bed marker per room (the Blender script that made
  it is the place; `KerzentalRooms` finds them).
- **Sleeping** (my call, the numbers): you may sleep any time. **You cannot** with a hostile awake within 40 m, or
  while a sleep event provider says the place is under attack (Kerzental's *under attack* state). The view fades out
  with `Downed`'s timing (1.5 s), stays black about 3 s while the clock **advances 8 game hours** (a third of a day:
  about 6.7 real minutes), your health is **restored to full**, and it fades back in. At night that carries you to
  near dawn; by day it carries you into the evening.
- **On a world with no clock** (a bunk in open space) sleep only heals and takes the same black.
- **While you sleep nothing else is simulated**; the world is re-placed at the new time on waking.
- **Events:** `SleepEvents`, a registry of providers. Each is asked `(world, from_seconds, to_seconds)` and may
  return `{at, what, data}`: an event at a moment inside the sleep. An event **interrupts**: the clock advances only
  to its moment, you wake (healed in proportion to the time slept), and the event begins. Providers belong to later
  designs (the Krampus's first); this design ships the registry, the interruption and a test provider. When the owner
  comes to the Krampus design, that is where "night in Kerzental" gets its content.

### 5. Visual checkpoint and docs

- Render for the owner, at eye height and from the air: a full day at the landing (morning, noon, dusk, night),
  Kerzental at each of those, and the climb sheet at night and at dusk. This is the **look checkpoint**; the owner's
  approval is recorded in `kindl.md` as the other checkpoints are.
- `docs/design/worlds/kindl.md` (the sun is no longer fixed; the handoff; the clock); the snow-moon spec's §6a gets a
  pointer; the `building-a-ship` skill is updated for usable bunks.

## Checks

- Unit: no clock → every `AirMood`, `Whereabouts`, `PlanetShine`, `StarSystem` result is exactly today's
  (the existing tests stay green unchanged); the turn at `t` and `t + day` agree; `true_share` is 0 on the ground,
  1 above the band and outside the well, monotone in between; the band ends inside the well; the clock saves and
  loads (and a save with none loads as 0); `advance` crosses the sleep's event moment correctly.
- `test_floating_origin_scene.gd`, `test_visual_style_rules.gd`, `test_air_mood.gd`, `test_planet_shine.gd`,
  `test_whereabouts.gd`, `test_star_system.gd` pass.
- Probes (run alone on the GPU): `day_night_handoff.gd` (the climb sheet, from the spike) and a new sleep probe that
  seats the avatar in a bed, sleeps, and checks the clock, health and fades; the Kindl route's frame rates against the
  80 fps floor, **with the game closed**, including the handoff band.

## What is left to the builder

The data shape of `day_seconds` in the design JSON; the clock node's place in the scene; the exact fade of the shadow
hand-over; the bed markers' coordinates in the Gasthof `.glb`; the prompt text; the sign of the turn; the event
provider's exact signature. Anything that changes what the player sees comes back to the owner at the look checkpoint.

## My calls (to check while reading)

- Day length 1200 s; clock zero is today's light; the clock runs always.
- Sleep always passes 8 game hours, restores full health, works any time except near a hostile or under attack.
- WADIS stays fixed in Kindl's sky; only Kindl gets a clock now.
- The handoff band numbers; the sleep event hook's shape; lamps and window glow not switching at dusk (follow-up).
- Self-check done in place of a separate reviewer: read as a builder, the open questions are the ones in *What is
  left to the builder*; none changes what gets built.
