# Custom party icons

The party menu now assigns each of its six slots a separate GBC object palette.
The default build keeps the original shared icon graphics and colours them using
the existing species palette table. Naming and trade screens retain their original
graphics and code paths.

To enable individual custom icon graphics, supply artwork that you are authorised
to use. No third-party sprite pack is included in this repository.

## Import

1. Install Python 3 and Pillow (for example `python -m pip install Pillow`).
2. Place exactly 151 PNGs in a folder, named `001.png` through `151.png`
   in Pokédex order.
3. Each PNG is 16x32 pixels: two 16x16 animation frames stacked vertically.
   Each image needs a transparent background and 1-3 opaque colours, shared
   across both frames. Partial alpha is rejected.
4. From the repository root, run:

       python tools/import_party_icons.py /path/to/your/icons

   Optional: pass `--palettes palette.json` for a JSON mapping from three-digit
   Pokédex numbers to three RGB hex colours (light, middle, dark). For example,
   `{"001": ["#b8e8a8", "#48a070", "#183830"]}`.
5. Run `make clean` and `make -j2`.

The importer validates the complete set before replacing
`data/pokemon/custom_party_icons.asm`. Restore that file from its original Git
version to return to the shared graphics. No shiny icons or mechanics are used.

## Memory layout

- ROM banks $2D/$2E: 75/76 records, 136 bytes per record (128 bytes of
  2bpp graphics and 8 palette bytes); 20,536 bytes total.
- ROM bank $2F: party icon engine.
- VRAM: four tiles per frame, six party slots, 768 bytes of tile graphics.
  First frame tiles $28-$3F and second frame tiles $68-$7F.
- OBJ palettes 0-5: one per occupied party slot.

The existing animation timer and first-frame OAM backup are used. Test opening
and closing the menu, moving the cursor, swapping slots (including duplicates),
using items, TM/HM menus, and opening the naming and trade screens.
