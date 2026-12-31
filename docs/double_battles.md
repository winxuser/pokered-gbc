# Double battles: experimental phase 4

The four-active-battler debug arena is separate from the single-battle core
and does not change the save format. It reuses the uploaded party icons.

## Run it

    make blue_debug -j2

Open `pokeblue_debug.gbc` in a GBC emulator. Hold Select while entering the
main menu from the title screen (e.g. hold Select and press Start). Choose
**DOUBLE**. The normal FIGHT and DEBUG options are unchanged.

The isolated Lv30 test teams each contain two active battlers and one
reserve:

| Side | Active | Reserve |
| --- | --- | --- |
| Player | Pikachu, Bulbasaur | Geodude |
| Foe | Charmander, Squirtle | Pidgey |

Use the D-pad and A to select **FIGHT** or **POKéMON** for each living player
battler. The latter queues a switch. The command panel shows the current reserve's name, HP and
availability. Fight opens four moves and PP; Left/Right selects the living
opposing target for single-target moves. A filled field pointer identifies
the acting battler; an open pointer identifies each selected target. Spread
moves preview their living targets and require A to confirm (B to cancel).
A zero-PP move cannot be selected;
all-empty movesets offer Struggle. Switch queues the available reserve;
both active mons may not claim the same reserve in one turn.

B goes back through targeting, moves and the second battler's commands; B
on the first battler's command panel exits the arena. A advances action
summaries. Fainted slots are automatically filled at the start of the next
round if a reserve remains. When both slots are empty, the reserve fills
the leftmost slot; the remaining mon can fight alone.

## Implemented

- Compact four-battler HUD with a species name, fixed fixture level, numeric
  HP, a 40-pixel gauge, and a FNT marker if fainted. Each gauge uses the
  game's existing green/yellow/red palettes through independent static map
  regions in bank 2. Green is above half, yellow above a fifth, and red at
  or below a fifth of the displayed gauge. Ratio calculation supports
  16-bit HP and displays at least a pixel for a living mon.
- Distinct command panel, field actor pointer, and single-target or spread
  target previews. Icons retain their 16x16 frame animations. No shared
  single-battle HP globals are written by the HUD.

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
- Switches are scheduled before attacks. The entire incoming/outgoing record
  is exchanged, retaining each mon's HP, stats, types, moves and PP. The
  incoming mon cannot attack during its switch turn; attacks aimed at the
  active slot hit its new occupant. Bench mons are not spread targets.
- Fainted icons disappear. New active species names and icon palettes refresh
  on both voluntary switching and between-round replacement.
- Win/loss/draw checks both active slots **and** the reserve; a team can still
  fight with one active mon or bring in its living reserve.
- Deterministic opposing AI rotates through its move slots and falls back
  to an available move. It also considers a low-HP left-slot switch every
  fourth round. Struggle is a temporary no-PP fallback; its
  special typeless damage and recoil are not implemented yet.

Still debug-only, with one reserve per side and automatic forced replacement.
No full six-member party selection, real party ingestion or save
writeback, stat stages, full move effects, critical hits, random damage
variation, recoil, status, items, experience, weather, abilities, link
battles or trainer integration. No changes to `engine/battle/core.asm`.

## Source layout

- `constants/double_battle_constants.asm`: record and move descriptor offsets
- `ram/double_battle_state.asm`: 180-byte transient arena state filling its existing
  180-byte WRAM union arm; no save-layout increase
- `engine/battle/double_battle.asm`: action selection and resolution
- `engine/battle/double_battle_data.asm`: isolated roster and move ID mapping
- `engine/battle/double_battle_switch.asm`: switch queue, roster exchange and forced replacements
- `engine/battle/double_battle_damage.asm`: stat-based damage and type effects
- `engine/battle/double_battle_ui.asm`: commands, targeting and icon rendering
- `engine/battle/double_battle_hud.asm`: independent gauges, palette regions, levels and field pointers

The debug engine is in ROM bank $2F alongside the custom icon loader.
Normal gameplay integration must move the arena state to dedicated banked
WRAM before legacy routines which share the union can be called.

## Tests

    python tools/test_double_battle.py

Use `--rgbds /path/to/rgbds/bin` if RGBDS is not on PATH. The isolated RGBDS
harness assembles and links the real engine with stubbed game services, runs
1,000 randomized damage/action cases, 250 randomized switch cases, all 64
alive/fainted roster patterns, 1,500 randomized full-word HP ratio cases,
and scripted command-button navigation. It
checks PP initialization/exhaustion, per-target damage, immunity, miss
behavior, dynamic species labels, icon reloads, animation, target preview
confirmation/cancellation, gauge tile positions and palette map regions.
Game palette/VRAM transfer services are stubbed; actual hardware colours
and artwork still require full ROM testing.
It also links the no-icons debug and ordinary release configurations.
Full game compilation and emulator testing remain necessary.

## Next milestones

1. Dedicated banked WRAM, real player/enemy party adapters, full six-member teams
   and selectable forced replacements.
2. Full Bag/Run command handling, real status conditions, smoother gauge
   updates, action feedback/animations and intelligent AI.
3. Complete move-target metadata and effects (including Protect, self/ally
   targets, stat stages, status, criticals, recoil and residual damage).
4. Explicit trainer and wild double-battle entry, safe return to the
   overworld, rewards and party writeback; regression-test single battles.
