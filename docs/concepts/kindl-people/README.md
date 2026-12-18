# Kerzental's people: the concept page and Character maker

A three.js page (index.html) that is the design tool for Kerzental's villagers and, later, an in-game
character builder (see the design, `docs/superpowers/specs/2026-12-13-kerzental-people-design.md`).
Published as a Claude artifact (https://claude.ai/artifact/JijdnyQZbaDXvwDVLcTZJ1); the page declares a
database collection `characters` for saved characters.

Modes: wardrobe, swap, bodies, faces, spa, square and the **Character maker** (74 sliders, saved characters,
JSON import/export, "town" characters stand in the square).

Run it: `python -m http.server 8765 --directory docs/concepts` then
`http://localhost:8765/kindl-people/#maker` (three.js 0.160 comes from unpkg; `?v=N` busts the cache).

Data (all derived, committed so the page runs): `f.json`/`m.json`/`k.json` and `f1`..`f10`, `m1`..`m3`, `k1`,
`k2` bodies and faces; `bt-*.json` body-type offsets; `sl-f.json`/`sl-m.json` slider offsets;
`hair_*.json`; `landmarks.json`.

Regenerate from MakeHuman (MPFB 2.0.18, CC0 assets) in Blender 5.2 with `mpfb_people.py` (modes: bodies,
bodytypes, slexport, sliders ...; see its header) and `mpfb_install_packs.py`. The intermediate output
(`mpfb_out/`, ~160 MB) is not committed.

`window.__export(id, url, {mask:true})` writes a cast member as a GLB to a PUT server;
`tools/blender/kerzental_rig.py` rigs those for the game.
