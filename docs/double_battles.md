# Double battles: experimental phase 1

This isolated debug arena establishes a four-active-battler system without
changing the original single-battle core, `engine/battle/core.asm`, or the save
format. It uses the uploaded 151-species party icon graphics, not battle
front/back pictures.

## Run it

    make blue_debug -j2

Open `pokeblue_debug.gbc` in a GBC emulator. Hold Select while entering the main
menu from the title screen (e.g. hold Select and press Start). Choose **DOUBLE**
from the debug menu. The normal FIGHT and DEBUG options are unchanged.

The fixture is Pikachu and Bulbasaur versus Charmander and Squirtle. There are
four animated 16x16 icons and four independent HP values. Use Up/Down and A
to choose an action for each living player battler. Single-target moves then
allow Left/Right to choose the target. B goes back in target selection and
quits from the move menu or action summary. A advances action summaries.

## Mechanics implemented

- Independent 16-bit HP and Speed records for four slots (two per side).
- Two separate player choices, one for each surviving player battler.
- Priority before Speed; exact ties use the lower slot for deterministic tests.
- Fainted monsters cannot execute queued actions; a single-target move
  retargets the opposing partner if the original target faints.
- Tackle and Quick Attack target one foe. Rock Slide targets both foes.
  Earthquake targets all other living battlers, including the user's ally.
- Spread attacks use 75% of their test damage when more than one eligible
  target is alive. HP subtraction saturates at zero.
- Fainted sprites disappear; win, loss and draw are detected after each
  complete action. The arena is repeatable and does not change saved party
  data, EXP, money or story progress.

This is deliberately a prototype, not the final doubles implementation.
The four moves use **fixed test damage**, and the debug opponents use
deterministic choices. No PP, accuracy, effectiveness, actual movesets,
status/effects, switching/replacements, items, experience, battle animations,
weather, abilities, link battles or real trainer integration are implemented.
The release versions do not enable the arena.

## Source layout

- `constants/double_battle_constants.asm`: records, slots and move constants
- `ram/double_battle_state.asm`: 55-byte transient arena state, an existing
  180-byte WRAM union arm, with no increase to the save layout
- `engine/battle/double_battle.asm`: turn selection and action resolution
- `engine/battle/double_battle_ui.asm`: interface, targeting and icon rendering

The debug engine is placed in ROM bank $2F alongside the existing custom
icon loader. Only four slots of the existing two-frame tile range and OBJ
palettes 0-3 are used. Future integration with ordinary battles must move
the arena scratch data to dedicated banked WRAM so legacy move effects and
animations cannot overwrite it.

## Test

    python tools/test_double_battle.py

Use `--rgbds /path/to/rgbds/bin` if RGBDS isn't on PATH. The test assembles
and links the actual battle routines with stubbed game services, then executes
1,000 reproducible randomized cases using a limited SM83 instruction harness.
It covers priority/speed ordering, skipping fainted/acted battlers, results,
retargeting, spread damage, and saturating 16-bit HP. It also checks both
animation frames, sprite positions and OBJ attributes in shadow OAM. The
no-custom-icons debug and ordinary release harness configurations are linked.

The complete game still needs a build and emulator/hardware testing.

## Next milestones

1. Real player/enemy party records, switch-in/replacement selection and
   persistent party changes only after battles.
2. Dedicated banked WRAM and complete four-battler state (stats, stages,
   status, PP, volatile move effects).
3. Actual damage, type matchups, accuracy, PP consumption, and move targeting
   metadata, followed by additional move effects and residual damage.
4. Full battle menu (Fight/Pokémon/Bag/Run as appropriate), HP bars, move
   animations and smarter AI.
5. Explicit double trainer battle entry and safe return to the overworld.
