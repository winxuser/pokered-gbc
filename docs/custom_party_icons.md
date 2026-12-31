# Custom party icons

All 151 original Pokémon have individual, two-frame party menu icons.
There is one independent Game Boy Color OBJ palette per occupied party slot.
Naming and trade screens retain their original graphics and code paths.

## Artwork and colours

- `gfx/icons/party_icon_sheet.png`: the original 32x2416 sheet supplied by the
  project owner as `532.png`. Each Pokédex-numbered 16-pixel row contains two
  16x16 frames from left to right. The artist of this particular supplied sheet
  has not been independently verified; the project discussion identified Emi
  Monserrate's icon set as a possible source.
- `data/pokemon/party_icon_palettes.json`: independent normal-colour palettes
  for Pokédex numbers 001-151. Each entry contains colours for the light grey,
  dark grey and black indices, in that order. White maps to transparency.
  The palette assignments are specific to the supplied icon art and are not
  shared with battle sprites.
- `data/pokemon/custom_party_icons.asm`: generated packed graphics and palettes,
  checked into the repository so the usual ROM build needs no Python dependency.

No shiny art, shiny palettes or shiny mechanics are included.

## Rebuild the icon data

Install Python 3 and Pillow (for example `python -m pip install Pillow`), then
from the repository root run:

    python tools/import_party_icons.py gfx/icons/party_icon_sheet.png --palettes data/pokemon/party_icon_palettes.json
    make -j2

The importer also accepts a directory containing `001.png` through `151.png`,
with two 16x16 frames stacked vertically in each 16x32 PNG and 1-3 opaque
colours plus transparency. In directory mode the palette JSON is optional.
The sheet mode requires an explicit colour entry for every species and retains
the fixed shade indices even when a frame uses fewer colours.

To disable custom graphics, replace the generated data file content with
`DEF CUSTOM_PARTY_ICONS EQU 0`. The original shared graphics will be
coloured using the species' existing battle palettes instead.

## Memory layout

- ROM banks $2D/$2E: 75/76 records, 136 bytes per record (128 bytes of
  2bpp graphics and 8 palette bytes); 20,536 bytes total.
- ROM bank $2F: party icon engine.
- VRAM: four tiles per frame, six party slots, 768 bytes of tile graphics.
  First frame tiles $28-$3F and second frame tiles $68-$7F.
- OBJ palettes 0-5: one per occupied party slot.

The existing animation timer and first-frame OAM backup are used.
Test opening and closing the menu, moving the cursor, swapping slots (including
duplicates), using items, TM/HM menus, and opening the naming and trade screens.

## Verification

The importer output was assembled and linked using RGBDS 1.0.4 in an isolated
harness. All 302 frames and all 151 palette records were decoded from the
linked ROM and checked against the source sheet and palette assignments.
A complete game build and emulator/hardware tests are still required.
