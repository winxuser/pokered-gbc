# Double battles: experimental phase 6

The four-active-battler debug arena is separate from the single-battle core
and does not change the save format. It reuses the uploaded party icons.

## Run it

    make blue_debug -j2

Open `pokeblue_debug.gbc` in a GBC emulator. Hold Select while entering the
main menu from the title screen (e.g. hold Select and press Start). Choose
**DOUBLE**. The normal FIGHT and DEBUG options are unchanged.

The isolated Lv30 test teams now have six members each:

| Side | Active | Reserves |
| --- | --- | --- |
| Player | Pikachu, Bulbasaur | Geodude, Jigglypuff, Oddish, Tentacool |
| Foe | Charmander, Squirtle | Pidgey, Sandshrew, Vulpix, Rattata |

Use the D-pad and A to select **FIGHT** or **POKéMON** for each living
battler. Pokémon opens a full-screen two-column team view with all six icons,
levels, current/max HP, gauges and availability. The D-pad selects one of
the four reserve cards (wrapping); A confirms, B returns. Fainted and
already claimed reserves are marked FNT and QUEUED. Two active mons may select different reserves
in the same turn, but cannot claim the same one.

Fight opens a two-by-two move grid with a highlighted selection and full
move name, current/max PP, type, power and targeting below. Persistent A/B
legends have been removed to free up space. Long grid labels are
shortened to fit. Use the D-pad to select a move, then Left/Right selects a living opposing
target for single-target moves. A filled field pointer identifies the
acting battler; open pointers identify selected targets. Spread moves
preview their living targets and require A to confirm (B to cancel).
A zero-PP move cannot be selected; all-empty movesets offer Struggle.

B goes back through targeting, moves, reserve selection and the second
battler's commands. B on the first command panel exits the debug arena.
A advances action summaries. After a round, each empty player slot
with an eligible reserve opens the replacement list (B quits the arena
rather than skipping required replacement); the opponent automatically
fills vacancies using its first living reserve. With no healthy reserves,
the remaining active mon continues alone.

## Implemented

- Diagonal field arrangement: two opposing HUDs at upper left with icons
  at upper right; two player HUDs at lower right with icons at lower left.
  Original coloured ground tiles and a dividing line separate the arena
  from the command area.
- Compact four-battler HUD with a species name, fixed fixture level, numeric
  HP, a 40-pixel gauge, and a FNT marker if fainted. Each gauge uses the
  game's existing green/yellow/red palettes through independent static map
  regions in bank 2. Green is above half, yellow above a fifth, and red at
  or below a fifth of the displayed gauge. Ratio calculation supports
  16-bit HP and displays at least a pixel for a living mon.
- Distinct highlighted command and two-column move panels, field actor
  pointer, and single-target or spread target previews. The command panel
  shows the current turn number. A full-screen team
  card grid displays all six members and returns to the diagonal field.
  HP gauges animate independently in two-pixel steps after damage; a
  fainted icon disappears when its displayed gauge reaches zero. Icons retain their 16x16 frame animations. No shared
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
- Switches are scheduled before attacks. Up to two independent switches per side
  are supported, each selecting a distinct living reserve. The entire incoming/outgoing record
  is exchanged, retaining each mon's HP, stats, types, moves and PP. The
  incoming mon cannot attack during its switch turn; attacks aimed at the
  active slot hit its new occupant. Bench mons are not spread targets.
- Fainted icons disappear. New active species names and icon palettes refresh
  on both voluntary switching and between-round replacement.
- Win/loss/draw checks all six roster members per side. Between-round
  replacements support both empty slots independently; the player selects
  which healthy reserve enters each slot.
- Deterministic opposing AI rotates through its move slots and falls back
  to an available move. It also considers a low-HP left-slot switch every
  fourth round. Struggle is a temporary no-PP fallback; its
  special typeless damage and recoil are not implemented yet.

Still debug-only with isolated six-member rosters. No real party ingestion
or save writeback, stat stages, full move effects, critical hits, random damage
variation, recoil, status, items, experience, weather, abilities, link
battles or trainer integration. No changes to `engine/battle/core.asm`.

## Source layout

- `constants/double_battle_constants.asm`: record and move descriptor offsets
- `ram/double_battle_state.asm`: 174-byte transient arena state inside the existing
  180-byte WRAM union (four active records, one staging buffer and scratch)
- `engine/battle/double_battle_roster.asm`: bank-3 reserve storage and safe
  record staging, 192 bytes at $D000-$D0BF; no save-layout increase
- `engine/battle/double_battle.asm`: action selection and resolution
- `engine/battle/double_battle_data.asm`: isolated roster and move ID mapping
- `engine/battle/double_battle_switch.asm`: switch queue, roster exchange and forced replacements
- `engine/battle/double_battle_party_ui.asm`: full-screen six-card party view
- `engine/battle/double_battle_damage.asm`: stat-based damage and type effects
- `engine/battle/double_battle_ui.asm`: commands, targeting and icon rendering
- `engine/battle/double_battle_hud.asm`: independent gauges, palette regions, levels, platforms and field pointers
- `engine/battle/double_battle_hud_anim.asm`: simultaneous gauge animation

The debug engine is in ROM bank $2F alongside the custom icon loader.
The existing -d linker treats bank-1 addresses as WRAM0, so the 192-byte
reserve allocation is explicit in the double-battle constants, like the
base colour engine bank-2 allocations. Each reserve read/write restores
bank 1; no calls or stack operations occur while bank 3 is selected.
Normal gameplay integration must still relocate active state/scratch out of
the shared union before calling legacy routines which may overwrite it.

## Tests

    python tools/test_double_battle.py

Use `--rgbds /path/to/rgbds/bin` if RGBDS is not on PATH. The isolated RGBDS
harness assembles and links the real engine with stubbed game services, runs
1,000 randomized damage/action cases, 400 randomized twelve-record switch
cases, all 4,096 alive/fainted roster patterns, 1,500 randomized full-word HP ratio cases,
and scripted command-button navigation. It
checks PP initialization/exhaustion, per-target damage, immunity, miss
behavior, dynamic species labels, icon reloads, animation, target preview
confirmation/cancellation, simultaneous switch claims, forced replacement
choices, bank-1/3 isolation, gauge tile positions, palette map regions,
party card geometry and visibility, gauge interpolation and move grid navigation.
The harness additionally links with the arena union placed in the banked
WRAM address range using rgblink -d and exercises reserve transfers there.
Game palette/VRAM transfer services are stubbed; actual hardware colours
and artwork still require full ROM testing.
It also links the no-icons debug and ordinary release configurations.
Full game compilation and emulator testing remain necessary.

## Next milestones

1. Real player/enemy party adapters, persistent per-mon state and relocation
   of the remaining active/scratch state out of the legacy union.
2. Full Bag/Run command handling, real status conditions, further action
   feedback/animations and intelligent AI.
3. Complete move-target metadata and effects (including Protect, self/ally
   targets, stat stages, status, criticals, recoil and residual damage).
4. Explicit trainer and wild double-battle entry, safe return to the
   overworld, rewards and party writeback; regression-test single battles.
