# World styles Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** The chunky, warm, dim style becomes the space style; each world's look is set by its own
style sheet, with shared ground rules for everything.

**Architecture:** `docs/design/visual-style.md` splits into ground rules, the space style and a
short Worlds part. World sheets live in `docs/design/worlds/<world>.md`. The exterior shader test
allows a shader only if the sheet named for it in a table exists and names it.

**Tech Stack:** Markdown, Godot 4.5 GDScript, GUT.

**Spec:** `docs/superpowers/specs/2026-12-10-world-styles-design.md`

## Global Constraints

- Work in `D:/git/whoknows-world-styles` (branch `world-styles`), never in `D:/git/whoknows`.
- **Nothing in the game looks different.** No code change outside comments and the one test file.
- Moved guide text moves **verbatim**; only its `§` cross-references are rewritten.
- Old specs (`docs/superpowers/specs/*` other than this one) are history: not edited.
- Targeted tests only: `who-knows/run_tests.ps1 -gselect=test_visual_style_rules.gd`. No full suite.
  Read the summary: `Tests` must be above 0.

## Review Focus

1. Moved text dropped or mangled in the move: every non-blank line of the old §3.9 and the old
   Wadee bullets appears in the new files (Task 1 Step 5 checks it).
2. A `§3.9` or `§3.6` cross-reference left pointing at a section that no longer holds the text
   (Task 1 Step 6, Task 2 Step 4 grep for them).
3. The test reads docs outside `res://`: it must resolve the repo root from
   `ProjectSettings.globalize_path("res://")` and fail loudly (not pass) if a sheet is missing
   (Task 1 Step 2 includes that case).
4. A shader in a subfolder of `data/materials/exterior/` slipping past the scan (Task 1 Step 3:
   recursive scan; Step 4 proves it with a stray file in a subfolder).
5. The Kindl plan's Task 15 still telling its builder to write into §3.9 (Task 2 Step 2).

---

### Task 1: Split the guide, write the sheets, guard world shaders

**Files:**
- Modify: `docs/design/visual-style.md`
- Create: `docs/design/worlds/wadis.md`, `docs/design/worlds/kindl.md`
- Modify: `who-knows/test/unit/test_visual_style_rules.gd:186-192`

**Interfaces:**
- Produces: guide sections **§0 Ground rules** (new, before §1), **§1–§7** keep their numbers and
  content, scoped to space, **§8 Worlds** (new, at the end; replaces §3.9's place, §3.9 becomes a
  one-paragraph pointer to §8 so old `§3.9` links still land). Task 2 points at these.
- Produces: `WORLD_SHADERS: Dictionary` (shader file name → repo-relative sheet path) in the test.

- [ ] **Step 1: Write the test** replacing `test_the_grounds_easing_shader_is_the_only_exterior_shader`:

```gdscript
## Each shader outside the ship, mapped to the style sheet that allows it (the guide, §8).
const WORLD_SHADERS := {
	"ground_ease.gdshader": "docs/design/visual-style.md",
}

func test_every_exterior_shader_is_allowed_by_a_style_sheet():
	for file in _shaders_under(EXTERIOR_SHADER_DIR):
		assert_true(WORLD_SHADERS.has(file),
			"%s is not in WORLD_SHADERS: a world's shader is named in its style sheet, with the owner's approval -- docs/design/visual-style.md §8" % file)
	for shader in WORLD_SHADERS:
		var sheet := _repo_file(WORLD_SHADERS[shader])
		assert_true(FileAccess.file_exists(sheet), "style sheet %s is missing" % sheet)
		assert_string_contains(FileAccess.get_file_as_string(sheet), shader)
```

`_shaders_under(dir) -> Array[String]`: file names of every `.gdshader` under `dir`, recursing into
subfolders. `_repo_file(rel) -> String`: `ProjectSettings.globalize_path("res://")` + `"../"` + `rel`,
simplified. Update `test_the_interior_shader_budget_is_three`'s message to say the budget is the
space style's (§2.5), and the palette test's message to say "add it to its palette class".

- [ ] **Step 2: Run it** → PASS (the guide already names `ground_ease.gdshader`). Then set the map's
  sheet to `docs/design/worlds/nowhere.md`, run → FAIL "style sheet … is missing", put it back.
- [ ] **Step 3: Prove the scan:** create `who-knows/data/materials/exterior/tmp/stray.gdshader`
  (`shader_type spatial;`), run → FAIL naming `stray.gdshader`; delete the file and folder (and
  any `.uid`), run → PASS.
- [ ] **Step 4: Write `docs/design/worlds/wadis.md`**, moved verbatim from the guide: §3.9's
  *The desert*, *The sea*, *WADIS's land*, *Ground cover*, *Palms and the oasis*, *Brick*, and
  §3.6's two Wadee bullets (*The Wadees are people…*, *The Wadees' rooms…*). Above them, the sheet
  header every sheet has:
  - **The look in one breath:** chunky, warm and dim like the ship, a warm orange desert world
    with a walled oasis town; its people (the Wadees) smooth and lifelike in their own palette.
  - **Palettes:** `SpacePalette.WORLDS[desert]`, `OasisPalette`, `WadeePalette`.
  - **Light and environment:** the shared world machinery (guide §8), unchanged.
  - **Shaders:** `ground_ease.gdshader`, shared by every world (guide §8). None of its own.
  - **Approvals:** the dates already in the moved text; this sheet's own, 2026-12-10.
  In §3.6 leave one line: *The Wadees and their rooms are WADIS's: `docs/design/worlds/wadis.md`.*
- [ ] **Step 5: Write `docs/design/worlds/kindl.md`**: same header. Look: snow moon of WADIS,
  faceted flat colour, the **middle** look on Kindl's land only (sky light, ACES, HDR bloom; owner
  2026-12-01, "full" photoreal liked but under 80 fps: 78 vs middle's 135 on the street test);
  palette `SpacePalette.WORLDS[snow]` (index 9); shaders: none of its own yet, the towns' window
  shader to be added here when the towns design asks. Mark it **being built on `snow-moon`**; the
  snow, light and far-world details the Kindl plan's Task 15 lists are written here when built.
  Source: `docs/superpowers/specs/2026-11-29-snow-moon-design.md` §7 and §7.6.
- [ ] **Step 6: Rewrite the guide's frame:**
  - Status line: add "2026-12-10: split into ground rules, the space style and world sheets
    (owner's call; `docs/superpowers/specs/2026-12-10-world-styles-design.md`)". Authority: the
    guide rules space; each world's sheet rules that world; §0 rules both.
  - **§0 Ground rules** (spec's list of five), pointing at §2.6 for the frame floor and §6 for
    verifying.
  - **§1** opens: "This is the space style: ships inside and out wherever they are, asteroids and
    their creatures, stations, derelicts, and anything else that belongs to space. A world's ground,
    sky, plants, towns, building interiors and people follow that world's sheet (§8)." The
    "if a new piece of work doesn't fit" line applies to space.
  - **§3.9** becomes a pointer to §8; its general part (*No exterior shader…*, sky and haze, the
    sky turned to up, no air no change, the rim, the dust, the steady hold, the floating origin)
    moves verbatim to **§8.2 What every world shares**. *The entry glow* bullet stays in §3.9's
    place as a space rule (it is on the hull).
  - **§8 Worlds:** §8.1 how a world gets a style (a sheet in `docs/design/worlds/`, approved by the
    owner from concept renders, the header fields from Step 4, §0 still binds, a new shader goes in
    the sheet and in `WORLD_SHADERS`); §8.2 as above; §8.3 the **default world**: a rolled world with
    no sheet keeps today's look (engine materials, `SpacePalette.WORLDS`, §8.2); §8.4 the sheets:
    `worlds/wadis.md`, `worlds/kindl.md`.
  - **§5** says the exterior shader rule as the new test does; §2.5's second paragraph points at §8.
  - Rewrite every remaining `§3.9` in the guide and the sheets to the section that now holds it.
- [ ] **Step 7: Check the move:** a throwaway script (scratchpad) takes every non-blank line of
  `git show main:docs/design/visual-style.md` lines 485–510 and 606–888 and reports any not found
  in the new guide + sheets after stripping `§` references. Expected: none, or only lines whose
  `§` reference Step 6 rewrote.
- [ ] **Step 8: Run** the test file → PASS. Commit:
  `docs(style): the chunky look is space's; each world has its own style sheet`.

### Task 2: Point everything at the new layout

**Files:**
- Modify: `CLAUDE.md` (the *Visual style* section)
- Modify: `.claude/skills/building-a-ship/SKILL.md:184`, `.claude/skills/building-an-npc/SKILL.md:53`,
  `.claude/skills/designing-an-npc/SKILL.md:60-64`
- Modify: `docs/superpowers/plans/2026-11-30-kindl.md:21,421`
- Modify: `who-knows/src/world/blowing_sand.gd:36` (comment only)
- Modify: memory `interior-visual-style.md` and its `MEMORY.md` line

**Interfaces:** Consumes Task 1's §0, §8, `docs/design/worlds/`.

- [ ] **Step 1: CLAUDE.md:** retitle to *Visual style: `docs/design/visual-style.md` and the world
  sheets are binding*. Say: the chunky, warm, dim look is the **space** style (ships inside and out
  wherever they are, asteroids, space); each world's look is its sheet in `docs/design/worlds/`;
  §0's ground rules bind both. Keep the palette, grid and three-shader lines (for space) and add:
  a world brings its own palette classes and may use shaders its sheet names. Keep "verify by
  rendering" and "changing a rule needs the owner's approval".
- [ ] **Step 2: Kindl plan:** line 21's style line says Kindl's look is its sheet,
  `docs/design/worlds/kindl.md`; Task 15 Step 4 writes *The snow*, *Kindl's light* and *Far
  worlds through air* there (far worlds through air in guide §8.2 if it serves every world), and
  §7's look-test record in the sheet's *tried and rejected*.
- [ ] **Step 3: Skills:** building-a-ship line 184 → `visual-style §8.2`; building-an-npc points at
  §3.6 for space NPCs and the world's sheet for a world's people and fauna; designing-an-npc's
  *Style* bullet: a world's people follow that world's sheet; a new people's look is set in it with
  the owner, offering a spike of each.
- [ ] **Step 4: Comments:** `blowing_sand.gd:36` → `(guide §8.2)`; then
  `grep -rn "§3\.9" --include=*.gd --include=*.md . | grep -v docs/superpowers/specs/` → nothing
  stale left (a `§3.9` that means the pointer section is fine).
- [ ] **Step 5: Memory:** `interior-visual-style.md` says the guide's look binds space; each world
  has its own sheet (owner 2026-12-10); update its `MEMORY.md` line.
- [ ] **Step 6: Run** the test file → PASS. Commit:
  `docs: point CLAUDE.md, skills and the Kindl plan at the world sheets`.
