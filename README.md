# Support Pillars for Dwarf Fortress (DFHack)

A DFHack tool for graphics mode. It adds a **Pillar** to the build menu: a support that is drawn as a carved
pillar two tiles tall, in the colour of its stone or metal, and that dwarves walk around. To the game it is a
support: it holds the ceiling and a lever can pull it down. Plain supports stay as they are.

Unlike a drawing-only overlay, this writes to the fort: it names the support "Pillar" and marks its tile as an
obstacle. Both are saved with the game.

## Install

Needs Dwarf Fortress 53.17 (Steam) with DFHack 53.17-r1; other versions are untested. Graphics mode only.

**As a mod:** `python tools/build_mod.py` assembles `dist/support_pillars/` with `info.txt`, `preview.png` and
`scripts_modinstalled/` holding the script. Copy that folder into the game's user `mods/` folder (on Windows
`%APPDATA%\Bay 12 Games\Dwarf Fortress\mods\`). DFHack adds `scripts_modinstalled/` of every installed mod to
its script path, so it works in existing forts and does not have to be added to a world. To publish, run
`python tools/upload_workshop.py <libsteam_api library>` (it rebuilds the folder first; a new item is private
unless told otherwise, and a later upload leaves the item's visibility as it is; see the top of that file);
`steam/workshop_description.txt` is the Workshop text. The gallery pictures are not part of that upload: run it
again with `dist/support_pillars images` to send them.

**By hand:** copy `game/support-pillars.lua` into `<Dwarf Fortress>/dfhack-config/scripts/`. It is one file; the
pictures are inside it.

## Use

Build > Constructions > **Pillar** (between Support and Track; click it, it has no hotkey), then place it like a
support. The pillar is shown under the mouse, and from the moment it is planned. A planned pillar with no
material yet is white. Once built, it takes its material's colour and its tile blocks walking.

- `support-pillars check` lists every pillar with its material, whether it is built and whether its tile
  blocks. It changes nothing.
- `overlay disable support-pillars.button` removes the menu entry (see Limits). `overlay disable
  support-pillars.map` stops the drawing, the marking and the blocking; pillars already blocked stay blocked.
  `overlay disable support-pillars.sheet` gives a pillar's sheet the game's Support picture back.
- To turn a pillar back into a plain support, give it another name (or none) while the tool is running: its
  tile is given back within a second. Do this before removing the tool, or the tiles can stay blocked.
- A plain support that you name "Pillar" becomes a pillar.

On an error it prints one line starting `support-pillars:`, once for each different error, and goes on.

## How it works

- **The menu entry is a real one.** The game keeps a list of buttons for each build-menu page and draws,
  highlights and clicks them itself. Ours is a copy of the Support button with its own name and picture, put in
  after Support. The game deletes it whenever it makes the list anew; it is put back on the next frame.
- **A click on it starts the game's own support placement.** The tool only notes the next building id; every
  unnamed support made from then until the placement ends is named "Pillar". The name is the mark, so nothing
  else has to be stored.
- **Drawing.** Each frame, every pillar on the viewed level replaces the support's picture: the lower half on
  its own tile, the upper half on the tile to the north, in the layer the game uses for the top of a statue.
  The colours are the material's own palette row in the game's colour table.
- **The sheet.** When the sheet of a pillar is open, the Support picture at its top is replaced by the menu's
  Pillar picture, each frame, in the screen cells where the game drew it. The Support picture is found by its
  place (tile 69) in the game's `BUILDING_ICONS` page.
- **Blocking.** Once a second, the tile of each finished pillar is set to "obstacle" and the game is told to
  redo its path map. Only the pillar's own tile blocks.

## Limits

- While a pillar is being placed, a support that another tool makes at that moment is named "Pillar" too.
- The pillar under the mouse is always white: it does not show "cannot build here".
- The game's own texts still say "Support" (the placement hint, the building's type).
- If a game version moves the Support picture within its page, a pillar's sheet shows the game's picture, and
  while it is open each frame costs a read of the whole screen (2.4 ms here).
- A click on Pillar in the very frame the game remade its menu gives a plain support. Name it "Pillar".
- With `support-pillars.button` switched off, the entry stays until the game remakes the menu.
- Not tried: a cave-in, a dwarf standing on the tile when it becomes blocked, other window sizes, other
  versions.

## Files

- `game/support-pillars.lua` - the tool: the overlays `support-pillars.button`, `support-pillars.map` and
  `support-pillars.sheet`, the `check` command, and both pictures as grids of shade digits.
- `steam/` - `info.txt`, `preview.png`, the Workshop text and `gallery/` with four pictures for the Workshop
  page (each under 1 MB, the upload limit): the pillars up close, the pillars in seven materials, the build
  menu, and the whole throne room. For the second the tool's list of pillars was given other materials'
  colours in memory: paint only, no building was touched.
- `tools/` - `build_mod.py`, `upload_workshop.py` and two tests: `lua tools/test_overlay.lua` runs the tool
  against a stub of DFHack and the game, `python tools/test_upload.py` runs the upload script against a fake
  Steam (nothing is sent).

## How the pictures were made

The pillar began as a 32 x 64 pixel design by an image model (`google/gemini-nano-banana-3`), drawn to a brief
of an imposing stone pillar with an eight-sided top seen from above. It was then redrawn by hand as a grid of
eight shades: outlines made bolder so it reads when zoomed out, and the dark lines inside the shaded side
softened, the shading from its front face rightwards made one shade lighter, and the lines under the top slab
and its rings redrawn one pixel thick and a shade lighter on the front, with the shaft's right corner line
carried unbroken down to the base, two knots of dark cells (on the shaft's right side and left under the lowest
ring) cleared, the neck's line made to step up on the left as it does on the right, with the left corner line
drawn through the neck and one pixel thick down the shaft, every line on the lit left side brought to one
light shade, and the right corner line made a shade lighter and one pixel thick, with its stretch on the base
block one pixel further out, as on the left. The menu picture (20 x 30) is a fluted column seen from the
front, drawn by hand for its size in the greys of the game's own menu pictures; the pillar shrunk to fit was a
smudge.
