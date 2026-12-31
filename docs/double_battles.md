# Double battles: experimental phase 2

The four-active-battler debug arena is separate from the single-battle core
and does not change the save format. It reuses the uploaded party icons.

## Run it

    make blue_debug -j2

Open `pokeblue_debug.gbc` in a GBC emulator. Hold Select while entering the
main menu from the title screen (e.g. hold Select and press Start). Choose
**DOUBLE**. The normal FIGHT and DEBUG options are unchanged.

The isolated Lv30 roster is Pikachu and Bulbasaur vs Charmander and Squirtle.
Each has its own four moves and PP. Up/Down selects a move, A confirms, and
Left/Right chooses a living opposing target for single-target moves. A
zero-PP move cannot be selected; when all four are empty the menu offers
Struggle. B returns from targeting, or from the second player's move menu
to the first living player; B on the first player exits the arena.
A advances action summaries.

## Implemented

- Independent HP, Speed, Attack, Defense, Special, types, moves and PP.
  The roster uses the project's base stats at level 30 (15 DVs, no stat
  experience). It is not yet loaded from an actual save.
- Read move power, type, PP and accuracy from the existing ROM Moves table.
  Use a 24-bit numerator and the level/stat damage formula with STAB and
  the original project's type-effectiveness chart. Special attack and defense
  both use the original single Special stat. Damage is capped at 255 for now.
- Consume PP only when a battler acts. Accuracy is rolled per target (100%
  moves and Swift/Struggle bypass rolls). Misses are reported.
- Priority before Speed; exact ties favor the lower slot for reproducible
  tests. Fainted mons cannot act, and invalid opposing targets retarget.
- Rock Slide targets both foes and Earthquake targets all other battlers.
  Spread damage is 75% when more than one living target is eligible.
  Damage is calculated separately for each target, and HP saturates at zero.
- Fainted icons disappear; win/loss/draw is checked after complete actions.
- Deterministic opposing AI rotates through its move slots and falls back
  to an available move. Struggle is a temporary no-PP fallback; its
  special typeless damage and recoil are not implemented yet.

Still debug-only. No switching/replacements, real party ingestion or save
writeback, stat stages, full move effects, critical hits, random damage
variation, recoil, status, items, experience, weather, abilities, link
battles or trainer integration. No changes to `engine/battle/core.asm`.

## Source layout

- `constants/double_battle_constants.asm`: record and move descriptor offsets
- `ram/double_battle_state.asm`: 131-byte transient arena state in an existing
  180-byte WRAM union arm; no save-layout increase
- `engine/battle/double_battle.asm`: action selection and resolution
- `engine/battle/double_battle_data.asm`: isolated roster and move ID mapping
- `engine/battle/double_battle_damage.asm`: stat-based damage and type effects
- `engine/battle/double_battle_ui.asm`: UI, targeting and icon rendering

The debug engine is in ROM bank $2F alongside the custom icon loader.
Normal gameplay integration must move the arena state to dedicated banked
WRAM before legacy routines which share the union can be called.

## Tests

    python tools/test_double_battle.py

Use `--rgbds /path/to/rgbds/bin` if RGBDS is not on PATH. The isolated RGBDS
harness assembles and links the real engine with stubbed game services, runs
1,000 randomized linked-code cases and checks PP initialization, exhaustion,
per-target damage, immunity, miss behavior, sprite frames and attributes.
It also links the no-icons debug and ordinary release configurations.
Full game compilation and emulator testing remain necessary.

## Next milestones

1. Dedicated banked WRAM, real player/enemy party adapters, reserves and
   switching/replacement selection.
2. Compact original GBC four-battler HUD with HP bars, individual action
   menus, target indicators, feedback/animations and intelligent AI.
3. Complete move-target metadata and effects (including Protect, self/ally
   targets, stat stages, status, criticals, recoil and residual damage).
4. Explicit trainer and wild double-battle entry, safe return to the
   overworld, rewards and party writeback; regression-test single battles.
