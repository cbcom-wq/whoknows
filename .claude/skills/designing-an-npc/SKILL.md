---
name: designing-an-npc
description: Use when designing a new NPC for the who-knows Godot project from a description, a story or concept art - a creature, a droid, crew, or a people like the Wadees - before it is built; or when choosing or reworking how an NPC looks or moves. Also when the owner shares concept art, asks for a person, a town's people, a face, clothes, a walk or a fight, or calls a look too plain, too chunky, robotic or "pasted on".
---

# Designing an NPC

## Overview

This is the judgment half of making an NPC. A description becomes three things:
- **decisions the owner has made** about what it is;
- **a look and motion the owner has seen and kept**;
- **a design doc** a builder can plan from.

`building-an-npc` (beside this skill) is how to build it into the game: the five layers, the
checklist and its *Mistakes already made*. Read both; this skill never repeats that one.
**The owner decides what it is. You decide how it is made**, and you say each call in a line.

## The order

1. **What it is.** Settle it with the owner one question at a time, each with your
   recommendation (§ *Questions*). Write the answers down as they come: first in memory, later in
   the spec.
2. **Its look, as a spike.** A throwaway build the owner said yes to, rendered and shown, then
   reworked on their words until they say keep it (§ *Looks*).
3. **Its motion, as a spike**, once the look is kept (§ *Motion*).
4. **Commit a spike only at the owner's word**, on its own branch in a sibling worktree
   (`git worktree add ../whoknows-<branch> -b <branch> main`). Never merge or push without their
   word.
5. **The design doc:** `docs/superpowers/specs/YYYY-MM-DD-<topic>-design.md`. It holds the
   decisions, what the spikes taught, the approaches and the builder check, and the owner approves
   it.
6. **Build it:** the plan, then `building-an-npc`, with the spikes' scripts and models as the
   starting point.

The look comes before behaviour: the owner settles who they are before deciding what they do.

## Questions (the owner's to answer)

| Ask | What it decides | The Wadees' answer |
|---|---|---|
| What are they doing when the player first finds them? | behaviours, jobs, places | living their normal lives in their town |
| How does the player meet them, and what do they want of the player? | the first meeting, a quest, interactions | find and talk to the queen to be invited on the hunt |
| How do they speak? | a dialog panel, single lines | a panel styled like the computer's pages, ending in one choice; the others one short line each |
| What can the player do to them, and what follows? | health, the ledger, reactions, saving | they can be wounded and killed; others flee, warriors attack, the queen never speaks to you again; saved |
| How many, where, and who leads? | population, site, director | 25 adults, no children: Queen Imsa, five Sunguard warriors and nineteen villagers, mostly women |
| What do they look like? Is there concept art? | the look | slender and beautiful; the owner's drawing: long hair, cream, rust and teal wraps, bronze and turquoise jewellery |

Then answer `building-an-npc`'s *Decide before you build* for the engine side: the space, the
locomotor, the senses, the needs, how it is found, what can be done to it.

## Looks

| It is | Made as | Where |
|---|---|---|
| A droid or crew inside a ship | interior kit pieces in `InteriorPalette` (the binding style) | `NpcLooks`, `building-an-npc` |
| A creature in space or on a rock | flat facets in `SpacePalette` | `NpcLooks`, `building-an-npc` |
| A person, or anything with a face seen close up | a model made in Blender from CC0 base meshes, changed in a script that can be re-run | `tools/blender/` (`wadee_base.py`, `README.md`) |
| A creature with its own anatomy (not a person: reverse knees, horns, fur) | a model built in Blender from a **script alone**, with its own rig and gait baked as clips; palette-slot UVs so the game colours it | `tools/blender/krampus_base.py` (the Krampus) |

- **Style:** in space, `docs/design/visual-style.md` is binding. On a world, its sheet in
  `docs/design/worlds/` is (guide §8; the owner's call, 2026-12-10, since WhoKnows means "you
  don't really know what you're going to get"). The Wadees are smooth and lifelike, not chunky,
  and that is WADIS's sheet. A new people's look is settled with the owner and written into their
  world's sheet, and then the sheet, the code and the tests change together (`CLAUDE.md`). Until
  then it is a spike. Ask whether a new people keeps the space style or their world's, and offer a
  spike of each.
- **People:** start from a sculpted base mesh, never from code shapes. Shape it, then add hair,
  clothes and jewellery, in a script.
- **Concept art:** put the renders beside it and name every difference before showing them.
- **Every strap meets something:** a sash runs over the shoulder, and a band touches the body or
  the garment it hangs from. Check from the front, the back and the side.
- **Show the look:** first Blender test renders (the group, faces close, three-quarter views) for
  quick turns. Then the real scene at eye height (1.6 m) with a probe. If the owner may be away,
  send the images with `SendUserFile`.

## Motion

- **Source:** a CC0 motion library copied onto the model's skeleton (`tools/blender/wadee_rig.py`,
  from Quaternius's *Universal Animation Library*). It is real motion that holds up close.
  - Motion made in code looks mechanical, for the same reason code-built faces failed.
  - Mixamo needs the owner's sign-in and is not CC0.
- **List the clips the answers call for:** standing, walking and talking; running, fighting,
  being hit and dying; sitting, kneeling and working. Check the library has them before promising
  anything: its free packs have no spear set, and no finger bones are rigged yet.
- **Downloads:**
  - ask first, giving the file's name, source and size;
  - CC0 only, and never pay (the owner: "absolutely do not pay any");
  - keep each in its own folder outside the repo, and open it in Blender with
    `--disable-autoexec`.
- **Show motion as motion:** a run of frames from the game made into a GIF, and a Blender sheet of
  each clip (one row per moment). A still cannot show a walk.
- **Measure a crowd:** take the frame rate with as many in view as the design wants, then take
  one thing away at a time to see where the time goes (`wadee_render.gd` `_breakdown`). 25
  Wadees in view ran at 74–80 fps on the GTX 960, against the floor of 80. The scene alone was 157 (6.4 ms),
  leaving them about 6 ms, which 25 just fit. The cost was draw calls (13 meshes and 18 materials each, drawn again
  into every shadow map), motions on the CPU and the probe's steering, not triangles. So a
  people meant for crowds is designed as one mesh with few materials, shadows only near, and
  motions updated less often when far.
  - **That design held** (Wadoo stage 1, 2026-11-17): one mesh and one material each, coloured
    from a palette texture per person, shadows within 25 m and far motions at 15 Hz. All 25 awake
    and walking in the game ran at 132 fps on the GTX 960, against 74–80 for the spike.
- **Map each action to a clip before building** (`WadeeLook.CLIPS`): a job the design names
  (water a garden, fetch water, mourn) needs a clip that reads as it from 10 m. The farming,
  carrying, drinking, arms-folded and nodding clips came from the library's second pack; ask for
  a second pack before inventing a motion.

## A creature built by script (the Krampus, 2026-12-17)

- **When no CC0 mesh or motion library fits** (not a person; a gait no human clip has), build the model, rig and
  clips in one Blender script that can be re-run, and make its look a few constants (`GW`, `LW`, `HS`) so the owner's
  "bulkier" is one edit and a new kind of the same creature is a new call.
- **The order that worked:** a throwaway three.js concept with moods the owner picks from and can walk through
  (`docs/concepts/<name>/`), then a Blender build of the picked mood, shown as sheets, then the game's own render (one
  creature at 7 m, a pack, a siege) in the real place at eye height, then the motion as filmed frames.
- **Show a creature where it lives.** The first game shots were on open snow; the owner said "put them in the forest".
  Choose the spot by search and print what it found; show the pack and the siege, not one alone.
- **Ask what it is to look at *from the front***. A hunched silhouette read well from the side and thin from the front;
  the owner asked for bulk. Render front, side and back before showing.

## Speech and their places

- **Write what they say as data**, never in code: one file of lines (`data/wadoo/lines.json`), each
  with a speaker and the facts it needs. Design the speakers in ranks: a named person over a
  trait (grief, shyness) over a role over anyone, so a crowd has something to say and the people
  who matter say their own. Give a person with a trait their own lines under their name, or the
  trait's will win (the queen mourns too).
- **Design the state the lines read** at the same time (`WadooState`: regard, tasks, the queen met,
  the hunt, hostility) and say how it is saved. A save without it is a stranger.
- **A conversation ends in at most one choice**, and each answer says what it changes (`then`). The
  panel shows only text; what an answer does belongs to the game.
- **A building they live in is a room model** made in Blender like the people (`tools/blender/
  wadoo_rooms.py`): painted by material name from the people's palette, with empties for lamps,
  boxes walked round (`col_`), floors stood on (`floor_`) and the marks where someone stands or
  sits. Decide where the important person stands to receive the player, and where they sit
  otherwise, before modelling; both are marks.
- **A door that matters is a thing in the world**: a leaf that swings and is solid while shut, with
  a guard who stands before it until the state lets you in. Not an invisible wall.

## Mistakes already made (don't repeat)

| Mistake | What happened | Do instead |
|---|---|---|
| A person's look built from code shapes | Rejected: the chin too weak and rounded, "eyes look pasted on, little contour" | Start from a sculpted CC0 base mesh (Blender's *Human Base Meshes*) |
| Showing faces without the concept art beside them | The owner kept the models but wants the women's faces "more feminine like in the concept image" | Compare with the concept side by side, and say what differs, before asking |
| Straps that end in the air | The men's chest sash did not go over the shoulder | Check every strap from the front, the back and the side |
| A person's pronoun guessed from the name | The design said Oru "he"; code and tests written later called Oru "her" | The cast's model tag says who is a man or a woman (`tools/blender/README.md`: `s` a woman, `t` a man of the Sunguard); write it in the cast and use it |
| Furnishing a small room for looks alone | The home's table with a stool on three sides, a shelf and a loom left the walkers' grid no way to the west half; and a seat taken out of the grid let people walk through whoever sat on it | Draw a room's walking lanes with its furniture: in a room of 6 x 4 m, keep a passage along the front and seats at a table's ends, never on the side toward the door |
| A concept page that pulls three.js from a CDN | The browser pane blocked it, and a fetch of OpenGameArt's file answered HTTP 403 | Serve the page from a local `python -m http.server` bound to 127.0.0.1 (stop it by its pid when done), load three.js from unpkg, and open the OpenGameArt page in the browser pane to read its license and links; ask the owner before each download, with the file's name, source and size (Kindl's deer, 2026-12-13) |
| A creature design shown as one look | The owner would have had to imagine the other | Show two concept stills first (A faceted, B smooth): the owner chose B in one look, and the page is kept in `docs/concepts/<name>/` |
| A scripted "name your own price" download | itch.io's free route needs a key its page script makes, and after a few scripted tries it answered HTTP 429 | Look for the author's own upload of the same free pack on OpenGameArt, which has direct links |
| A creature shown from one angle only | The first stalker looked thin and human-sized from the front and its middle was empty ("the top half is just floating") | Show the front, side and back, and fill a gaunt body's middle (a belly); the owner sees the front first |
| A creature shown in the wrong place | The first game renders put stalkers on open frozen ground; the owner wanted them in the forest | Render a creature where the design puts it (here, among the spruce), found by search, then ask |
| A fall clip judged front-on | The death sat the creature up with an arm to the sky | Film the clip from the side in the game before showing |
