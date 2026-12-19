# Kerzental's people

Design 3 of the Christmas Moon brief (`2026-12-11-kindl-village-design.md` is design 2: the village,
built and merged, with nobody in it). This is the Bavarian villagers of Kerzental: who they are,
how they look and move, what they do, and how they are built. **Status: draft for the owner's
approval.** Nothing here is built; two throwaway spikes (§9) and a concept page (§8) stand behind it.

## 1. Intent

Kerzental should look lived in and be worth saving. Under attack its people shelter in the inn and
the streets go quiet and eerie; once the town is secured they come out and fill the market, and
the player sees what the mission was for. They are beautiful, traditional and a little modern:
women in Christmas-coloured dirndls, men in leather and loden with a small Christmas accent.

They are one *system*, not eighteen models: base bodies with clothing layered on top, so an
outfit can swap between characters cheaply, a crowd needs no new model per person, and each
person stays consistent. The same system is meant to serve the rest of the game later (§10).

## 2. Goals, non-goals, anti-goals

**Goals**
- 6 key people, about 14 named residents, and untracked visitors (spa guests, tourists, carollers).
- At least 80 fps at 1280×720 on the GTX 960 with the town's people in view and awake; the
  floor in `CLAUDE.md` is not negotiable.
- Real motion (a CC0 library) that holds up close; faces that read as warm and adult, not
  masculine, not childlike.
- Dialogue and state built the way Wadoo's are (data lines, one choice, a saved state part).

**Non-goals** (now): the Krampus himself, the mission's content beyond the hand-off, the in-game
character builder (§10), non-Bavarian peoples.

**Anti-goals**
- Not a recreation of any real person: the photographs the owner shared are references for the
  *type* only (my call, 2026-12-12: likeness copying is declined).
- No paid assets, ever; CC0 only; downloads asked first (`CLAUDE.md` and the owner's rule).
- No sexualised presentation. The bare base body is a technical layer (smooth, no genitals); the
  spa people always wear swimwear, towels or robes.

## 3. Decisions the owner has made

| # | Question | Answer (2026-12-12) |
|---|---|---|
| Q1 | What are they doing when first found? | Under attack most shelter in the inn, a few hide in homes and the church. Streets empty and eerie. They come out once the town is secured and fill the market for the celebration after the restore. |
| Q2 | How does the player meet them? | The inn door is barricaded; a voice asks who is there. Inside, the Bürgermeisterin (who sent the signal) tells the story and asks the player to secure the town and find what woke the Krampus (the hand-off to the mission). Others have one short line each. |
| Q3 | How do they speak? | Wadoo's system: a panel for key people ending in one choice; one-liners from a lines file by state. English with a little German; tourists sound like outsiders. |
| Q4 | What can the player do to them? | They soak a good deal of player damage (a stray shot never kills). A couple of hits only annoy them; more and they turn on the player (the armed few fire back, the rest flee, the town shuts the player out). **Killing one is like the player dying: a forced reset.** |
| Q5 | Can enemies kill them? | Yes. Throwaway villagers (spawned, not tracked) can die for good. A few key villagers take a lot of damage, but a key villager's death is a lost mission and a reset. |
| Q6 | How many, who leads? | 6 key, about 14 named and tracked, untracked spawned visitors. Only people near the player are rendered and awake. **Children are allowed**: they cannot be killed and run to safety in an attack. |

Further calls by the owner: the **Badehaus (spa) people wear little**, in swimwear, towels and
robes everywhere, sauna included (option A); **employees wear their establishment's work
clothes**; the nipples are as modelled, an ordinary thing; the system must be **base bodies with
layered clothes**; women are blonde and brunette with slightly different tans; the faces from
MakeHuman (MPFB) are kept; the v7 set of faces and four body types is the cast.

## 4. Who they are

**The six key people** (all drawn in the spike):

| Id | Who | Look in the spike |
|---|---|---|
| rosa | Rosa Hagn, the Bürgermeisterin | full-figured, red cape over a bodice and apron |
| sepp | Sepp Huber, the innkeeper | broad, leather trousers, blue apron |
| liesl | Liesl Huber, the innkeeper's daughter, the player's guide | young, blonde plaits, red dirndl |
| anselm | Pfarrer Anselm, the priest and keeper of the bells | black cassock, bald |
| korbinian | Korbinian, forester and hunter | loden and leather |
| marlene | Marlene, keeper of the Badehaus | a tunic, the spa keeper's work clothes |

**Named residents** (drawn: twelve): Vroni and Resi (waitresses), Josef (baker), Max (stall
keeper), Anna, Lena and Greta (villagers), Hans (blacksmith), Leni and Toni (children), Mia and
Tom (tourists, in modern puffer jackets and jeans). Two more are named in the build; the rest of
the town is untracked fodder drawn from the same parts.

The tourists are the "modern twist" and the outsiders: they are how the player learns the town
before the attack. They are only ever near the spa and the track.

## 5. A day in Kerzental

Three states, driven by the mission (the village spec's `Kindl` state, not a clock):

1. **Under attack.** Most go to the inn and stand, sit or crouch in it; two or three hide at home
   or in the church. Streets are empty. Children run to the inn.
2. **Secured.** They come out in ones and twos and take up a day: bakers bake, stall keepers keep
   stalls, the blacksmith works, pairs stand and talk, a few walk the streets and the square.
3. **Celebration.** After the restore the market fills: stalls open, carollers sing, many stand
   round the tree talking and drinking, the Badehaus has guests.

Each job is a behaviour in `data/npcs/` and a clip from §6 (water, bake, hammer, carry, sit, drink,
talk, nod). A job needs a clip that reads from 10 m, as with the Wadees; the library's farming,
carrying, sitting, drinking, arms-folded and nodding clips cover most (§6), and what is missing
(baking, hammering, singing) is a hand-made addition to be asked for, never invented in code.

## 6. How they move

**The spike's finding:** the Wadees' pipeline carries over. The same 23-bone Godot-humanoid
skeleton, placed from each body's own shape, takes the Quaternius *Universal Animation Libraries
1 and 2* (CC0), 31 clips each (29 from the libraries, 2 made here): walk, carry, jog, sprint, sit (enter, idle, talk, exit), kneel,
interact, pick up, farm (water, harvest, plant), consume, nod, fold arms, talk, hit, die, roll.

What the owner's review of the spike changed, and now binds the build:

- **Feet on the ground.** Each clip is corrected so its planted foot meets the ground, and the
  figure is raised so the lowest sole is at zero (within 7 mm in the spike). People stand on a
  place's *surface*, not the bare ground under it: Kerzental's cobbles lie 9 cm above the terrain
  (`STREET_LIFT`), so the spawner must use the surface's height, never the terrain's.
- **Elbows and wrists bend sharply.** The automatic skin weights spread a bend over the whole
  arm ("jelly tubes"). Arm skin below the shoulder is weighted by side of the elbow's and wrist's
  planes, with a 4 cm and a 3 cm blend; sleeves follow.
- **No ready stance.** The library's only Idle is hunched with bent arms and reads as about to
  fight. Standing is now *Idle_Relaxed* (arms down), *Idle_Hips* (hands on hips) and the library's
  arms-folded clip, all with a spine straightened by 70%. Talking keeps the library's hand gestures
  on the straightened spine. The game picks a standing clip by person (seed) and by what they do,
  never the raw Idle.

**Known limits** (to be fixed in the build): no finger bones, so hands stay spread; a short cape
is pulled through by folded arms; a skirt over a seated lap is thin.

## 7. How they look, and speak, and are harmed

**Look.** Smooth and lifelike (as the Wadees) set against the chunky warm village; the spike
showed the contrast works. Bodies and faces are MakeHuman (MPFB 2.0.18, CC0 assets only): ten
women's faces, four women's body types (slender, full, curvy, plump), three men's, a girl and a
boy; skin, hair and clothes by the cast. The look is binding only once it is in Kindl's world
sheet (`docs/design/worlds/kindl.md` has no people section yet): the build adds one, and the code
and `test_visual_style_rules.gd` change with it (`CLAUDE.md`).

**Speech.** `data/kerzental/lines.json`, a speaker and the facts a line needs, in ranks: a named
person over a trait over a role over anyone. Key people have panels ending in one choice, each
answer saying what it changes (`then`). A `KerzentalState` part (regard, the inn met, the town
secured, the restore, hostility) is saved with the game (`WadooState` is the pattern). The
Bürgermeisterin's conversation is the hand-off to the mission and sets its first task.

**Harm.** As Q4–Q5. Hits add to a villager's *annoyance*; past a limit they turn (armed ones fire,
others flee, the town shuts the player out: doors, shopkeepers, panels). Key villagers take much
more and their death triggers the reset the way the player's does. Children are immune.

**Winning them back (owner's decision, 2026-12-13):** hostility ends only by an offering, never by waiting, and the
offering is a part of the game's life, not one errand. Deer live throughout all of Kindl's forests, to be hunted
whenever the player likes, and the edelweiss grows near the mountain tops, again and again: "something to keep doing".
The player gives venison (to Sepp or Korbinian) or edelweiss (to Marlene or Pfarrer Anselm); while the village is against
them it is forgiven, and otherwise it is a gift, repaid with thanks, a heal for now and regard (0 to 3, saved) for what is
designed later (what regard buys: shop prices, a door, a person's own help). **Built:** the two items (`venison`,
`edelweiss`, their looks), the giving (`KerzentalSite.gift_of/talk`, `KerzentalState.offer`), the lines, the saving, the probe
`kerzental_folk.gd live give`. **Not built (its own design, `designing-an-npc`):** the deer (a creature population over Kindl's
forests, hunted for venison) and the edelweiss that grows near the summits, so until then the offerings cannot be got in the game.

## 8. The look system (what the concept page is for)

`docs/concepts/kindl-people/` is a three.js tool, published as an artifact, that is the *design*
tool for this: the wardrobe (outfits layered on any body), faces and body types to mix, a Badehaus
view, the market square, and the **Character maker** (74 sliders, saved characters) of §10. Its
garments are cut from the body in the page, so they fit any body and re-cut when a slider moves.

That is a good tool and a poor runtime. The build does not ship the page's garments; it moves the
same recipes to Blender (`tools/blender/`, a script that can be re-run) and writes models.

## 9. What the two spikes taught (2026-12-12/13, worktree `kerzental-people`)

- **Look spike.** The 18 as the page dressed them, static, in the real square at eye height: 96–113 fps, 339 surfaces and 2.0 M triangles
  for the whole cast (47–180 k and 9–28 materials each). They read well in the chunky village.
- **Motion spike.** All 18 rigged and moving in the square, eight walking, jogging or carrying and ten standing
  talking, nodding, drinking, or hands-on-hips: 88–107 fps, a person one mesh. The motion cost is about 1 ms a frame.
  Scripts committed on the branch: `tools/blender/kerzental_rig.py`, `test/probes/kerzental_folk.gd`.
  The models (about 320 MB) are regenerated from the page, not committed.
- **Lessons** for `designing-an-npc` and `building-an-npc` (added when the build finishes):
  an MPFB arm hangs inside the thighs' width, so arms are found by the page's mask, not by slices;
  weld the body before heat weights; a bone filter must renormalise; smooth skirts by nearness,
  not along edges; hide skin a skirt always covers; sleeves of a one-piece garment follow the arm;
  planted feet are corrected per clip; heat weights are jelly at joints.

## 10. Follow-on (not in this design): the character builder

Recorded so it is not lost. The page's Character maker is meant to become an *in-game* machine in
an Overseer lab that clones beings: the player designs a character, and it is made in the world
(owner, 2026-12-12). It needs this design's body, face and slider system at runtime, so §11 keeps
bodies, faces and garments separable. Its design is a separate document after this one.

## 11. How it is built

| Piece | What | Where |
|---|---|---|
| Models | the cast: base body, head and hair, plaits, garments, joined into **one mesh** per person | `tools/blender/kerzental_people.py` (the page's recipes), `kerzental_rig.py` (this spike's rig, folded in) |
| Material | each person is **one material**: a baked 1024² atlas for skin, face and each garment layer, so a person is one draw call (the Wadees' lesson); wardrobe swaps rebuild the atlas, not the mesh | `KerzentalLook` |
| `KerzentalLook` | the model, its clip by speed and action, LOD: shadows within 25 m, motion at 15 Hz beyond 30 m | `src/npc/kerzental_look.gd` (`WadeeLook` as the base) |
| `GroundWalker` | walks the village's graph on the **surface** it stands on | `src/npc/ground_walker.gd` (reused) |
| Site and source | the town as a site (its frame is the place's node), alive while loaded, its records offered within 400 m | `src/npc/populations/kerzental_*` |
| Species | `kerzental_key`, `kerzental_villager`, `kerzental_child`, `kerzental_visitor` | `data/npcs/` |
| Behaviours | shelter, hide, come_out, job, talk_pair, carol, greet, flee, fight_ranged, converse | `src/npc/behaviours/` |
| State and lines | `KerzentalState` (a save part), `data/kerzental/lines.json`, `DialogPanel` | `src/world/`, `src/ui/` |
| Rooms | the inn's common room and the Badehaus's rooms as room models (marks for who sits and stands; lanes drawn with the furniture) | `tools/blender/kerzental_rooms.py` |

**The floating origin:** the people are exterior NPCs, members of `Universe.EXTERIOR_SPACE`; their
homes and paths are in the place's frame, so they never hold an engine position.

**Budget:** the spike's 2.0 M triangles for 18 is *before* decimation. The build decimates each
person (target 25–40 k triangles; the faces keep their detail), joins them, and measures with 25
awake in view and each of the §7 states, as `wadee_render.gd` `_breakdown` did, against the 80 fps
floor. One thing at a time is removed to see where the time goes.

## 12. Stages

Each on its own branch, rendered at eye height, shown to the owner.

1. **The cast as models:** the pipeline in Blender, one mesh and one material each, the atlas, the
   clips with the stances of §6, Kindl's world sheet gains its people section.
2. **A living square:** `KerzentalLook`, paths, site and source, jobs and talk pairs, the three
   states of §5; 25 awake at 80+ fps.
3. **Talking and the inn:** the speech system and state, the inn room, the Bürgermeisterin's
   conversation and the hand-off.
4. **Harm and fear:** annoyance, flight, hiding, the armed few, death and reset for key people.
5. **The Badehaus and the rest:** spa people and employees, tourists and carollers; skills and
   specs updated (`building-an-npc`, `designing-an-npc`, the visual style guide).

## 13. How it is proved

- `test_npc_catalog.gd` checks every species; a new `test_kerzental_people.gd` checks the cast's
  models (one mesh, one material, the 23 bones, the clips, feet within 1 cm of the ground in idle
  and walk) and the lines file (every speaker named, every `then` real).
- A probe like `kerzental_folk.gd` stands them in the square and reads fps for each state; a run
  with 25 awake must keep 80. The probe's GIFs are shown to the owner each stage.
- `test_visual_style_rules.gd` learns the people's palette and shaders; if it fails, the code
  changes, not the test.

## 14. Open questions for the owner

1. **Hands.** Fingers matter in close-ups and on talkers. Rigging fingers is a day's work on the
   rig and the library has no finger animation (poses only): do the fingers go in stage 1, or wait?
2. **Atlas versus textured materials.** Recommended: the baked atlas (§11), because it is what
   made 25 Wadees cheap. The cost is that skin keeps less detail close up. Say if a face must
   keep its own high-resolution texture.
3. **The priest's gloves.** The concept's cassock sleeves run over his hands; recommended fix is
   cuffs at the wrist. Say if the gloves are wanted.
4. **Missing clips** (baking, hammering, singing): hand-made in Blender, or left out and the job
   replaced by the nearest library clip?

## 15. As built

**Base (2026-12-13, `9a949f5`):** the eighteen live in the restored village (`KerzentalCast`, `KerzentalSite`,
`KerzentalSource`, `KerzentalLook`, `kerzental_villager`, `kerzental_day`): standers keep a spot and a clip, eight
walk or jog round the tree. 18 awake: 102–116 fps at 1280×720.

**Hiding and fleeing (stage 4, first part):**
- **Out until the siege** (the owner, 2026-12-18, replacing the line below for the time before it): dark and
  barricaded as the village is, its people are out in the streets until the siege (Krampus design §7) begins, so you
  can land and talk to them (mission beat 1). `KerzentalSite.sheltering()` is attack *and* the siege's run active;
  `kerzental_shelter` and the inn spots read it. Sepp's, Marlene's and Rosa's under-attack lines no longer say they
  sit in the inn.
- **Under attack** (now: during the siege) all eighteen are made live inside the inn (the village's refuge, once the town has built its room),
  standing or crouched where `KerzentalSite.inn_spot` puts them: grid points clear of the furniture and in a clear
  line from the door. The key people stand with arms folded; the rest crouch, all facing the door.
- **A scare** (`KerzentalSite.scare`; a villager wounded does it, so will the Krampus and the Overseers) frightens everyone
  within 40 m for 30 s after the last. They run (jog) to the inn, go in at the door and hide there; when it has
  been quiet they walk out and take up their day again. Probe: `kerzental_folk.gd live recover` (18 in the inn
  11 s after Rosa is hurt; all out again 8 s after the scare lapses).
- **Harm (Q4–Q6, `KerzentalState`, `KerzentalSite.wounded/died`):** each wound from anyone but another Npc is counted
  against you; the third turns the village on you for good (saved), and while you are within 90 m of the tree they
  hide in the inn. Wounded, they stagger (`Hit_Chest`). They soak damage (villager 150 hp, key 600, child
  unkillable). A throwaway you hurt who dies, or any key villager dying (by anyone), costs you what dying does: you
  black out and wake at the ship. An enemy killing a throwaway costs you nothing. Probe: `kerzental_folk.gd live harm`.
- **Not yet:** armed villagers firing back (no weapon prop or clip yet), hostility ever ending, the town shutting
  you out (doors, shops, panels: there is no talking yet), homes and the church as other hiding places.

**Talking (stage 3, first part):** `[F]` Talk to anyone in the village, through the Wadees' interaction (`NpcTalk`) and
the scene's panel. `data/kerzental/lines.json` is picked by `KerzentalLines` with the Wadees' rules (a name over a
role over anyone), by `KerzentalState.facts()` (attack, hostile, met_mayor, mission); every person has a line in
each state, and everyone says "They will not look at you." once the village is hostile. Under attack Rosa Hagn tells
her story in the inn and ends on one choice, which sets `mission` (`accepted`/`later`, saved) and is the hand-off to the
mission (nothing reads `mission` yet). While talked to a person stops (`converse`), faces you and plays the talking clip.
Not yet: the offering to win them back, regard, key people's own panels beyond the Bürgermeisterin, Liesl as a guide,
sitting talkers, shops.
