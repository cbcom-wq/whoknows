# World styles: chunky in space, each world its own look

**Date:** 2026-12-10. **Status:** design, for the owner's approval. **Size:** a small change
(docs, one test file, comments and pointers). Nothing in the game looks different afterwards.

## Intent

The owner, 2026-12-10: the style rules are a little too strict. The chunky, warm, dim style
should apply in space, and each world we build can define its own style, for the flexibility to
be creative and an eclectic game where "who knows".

## Where the line is (owner's choice)

- **Space style** (today's look, unchanged): ships inside and out, wherever they are, parked on a
  world included; asteroids and their creatures; stations, derelicts and anything else that
  belongs to space. Your ship always feels like home.
- **A world's style:** everything that belongs to a world: its ground, sea, sky and air, plants,
  towns, building interiors and people. A world's style is set by its own style sheet, which the
  owner approves from concept renders (the standing *concept renders first* step).

## Approach (owner picked A)

- **A. House guide plus a style sheet per world.** Picked: every world starts from a blank sheet
  the owner approves; the shared ground rules keep the game fast and whole; tests can tell an
  approved world shader from a stray one.
- B. One guide with a Worlds chapter: less moved, but a 1,000-line guide and worlds still read as
  add-ons to the chunky style.
- C. No world rules, looks live in each world's spec: most freedom, but scattered, and the tests
  can no longer catch drift.

## The design

**`docs/design/visual-style.md` becomes two layers.**

1. **Ground rules, for everything** (space and every world):
   - the frame-rate floor, 80 fps at 1280 × 720 on the GTX 960 (§2.6 today);
   - the floating origin (CLAUDE.md);
   - colours live in palette classes as data, never literals in painting code; a world may bring
     its own palette classes, as `OasisPalette` already is;
   - verify looks by rendering the real scene and showing the owner (§6);
   - any style, or a change to one, needs the owner's approval, with guide or sheet, code and
     tests changed together.
2. **The space style:** today's §1–§3.8, §4, §5, §7, scoped to space as above. Content unchanged.

Plus a short **Worlds** part saying how a world's style works: a sheet per world; what a sheet
must say; the machinery every world with air shares today (`AirMood`'s sky and haze, the rim,
the dust fading, `ground_ease.gdshader`), which a sheet may keep or replace; and that a rolled
world with no sheet of its own uses the **default world** look, today's (engine materials,
`SpacePalette.WORLDS`).

**World sheets: `docs/design/worlds/<world>.md`.** Each says: the look in one breath; its
palette classes; its light and environment; the shaders it is allowed (if any); what was tried and
rejected; the owner's approvals with dates.
- `worlds/wadis.md`: §3.9's desert, sea, WADIS's land, ground cover, palms and the oasis, and
  brick, moved as they are, plus Wadoo's town, rooms and the Wadees (their look is WADIS's
  choice, still chunky, nothing changes).
- `worlds/kindl.md`: Kindl's look as the snow-moon spec and the owner settled it (the "middle"
  look: sky light, ACES, HDR bloom, on Kindl only), marked as being built on the `snow-moon`
  branch. Its town window shader becomes an entry in this sheet when the towns design asks for it,
  not an exception to the house guide.

**Tests (`test_visual_style_rules.gd`).**
- Palette rule and the grid rule: unchanged. A world's palette class joins the allowed list as
  `OasisPalette` did.
- The interior's three-shader budget: unchanged; it is the space style's.
- The exterior shader test becomes: every `.gdshader` under `data/materials/exterior/` (and any
  world folder) is named in a sheet, a `WORLD_SHADERS` table in the test mapping each shader to the
  sheet that allows it, and the test checks that sheet exists and names the shader. Today:
  `ground_ease.gdshader` → the Worlds part of the house guide (it serves every world).
- Failure messages point at the new sections.

**Pointers that change with it:** CLAUDE.md's visual style section; the `§3.9` references in
`building-a-ship/SKILL.md`, `blowing_sand.gd` and the guide itself; the
`interior-visual-style` memory. Old specs stay as history and are not rewritten.

## Non-goals

- No look changes anywhere; WADIS stays chunky because that is WADIS's sheet.
- No new world style designed here; Kindl's sheet records only what is already settled.

## Left to the builder

Section numbering in the new guide, the sheet template's wording, and where in the guide the
default world look sits.
