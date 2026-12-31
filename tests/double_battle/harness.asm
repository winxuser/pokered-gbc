IF !DEF(DOUBLE_TEST_NO_DEBUG)
DEF _DEBUG EQU 1
ENDC
IF DEF(DOUBLE_TEST_NO_ICONS)
DEF CUSTOM_PARTY_ICONS EQU 0
ELSE
DEF CUSTOM_PARTY_ICONS EQU 1
ENDC
INCLUDE "constants/double_battle_constants.asm"
DEF hAutoBGTransferEnabled EQU $ff80
DEF hPartyMonIndex EQU $ff81
DEF hJoyPressed EQU $ff82
DEF rLCDC EQU $ff40
DEF LCDC_ON EQU $80
DEF rWBK EQU $ff70
DEF W2_UseOBP1 EQU $d703
DEF W2_ForceOBPUpdate EQU $d789
DEF wUpdateSpritesEnabled EQU $c000
DEF wShadowOAM EQU $c100
DEF wTileMap EQU $c200
DEF SCREEN_WIDTH EQU 20
DEF SET_PAL_GENERIC EQU 8
DEF OBJ_SIZE EQU 4
DEF ICONOFFSET EQU $40
DEF PAD_A EQU 1
DEF PAD_B EQU 2
DEF PAD_UP EQU 64
DEF PAD_DOWN EQU 128
DEF PAD_RIGHT EQU 16
DEF PAD_LEFT EQU 32
DEF B_PAD_A EQU 0
DEF B_PAD_B EQU 1
DEF B_PAD_UP EQU 6
DEF B_PAD_DOWN EQU 7
INCLUDE "constants/charmap.asm"
MACRO hlcoord
 ld hl, wTileMap + \1 + SCREEN_WIDTH * \2
ENDM
MACRO lb
 ld \1, (\2 << 8) | \3
ENDM
MACRO farcall
 ld b, BANK(\1)
 ld hl, \1
 call Bankswitch
ENDM
SECTION "Test memory", WRAM0[$c500]
INCLUDE "ram/double_battle_state.asm"
SECTION "Test routines", ROM0
AddNTimes:
 and a
 ret z
.loop
 add hl, bc
 dec a
 jr nz,.loop
 ret
ClearSprites: ret
ClearScreen: ret
LoadFontTilePatterns: ret
RunPaletteCommand: ret
ClearSpritePaletteMap: ret
Bankswitch: ret
GBPalNormal: ret
FillMemory: ret
CopyData: ret
DisableLCD: ret
EnableLCD: ret
DelayFrame: ret
Joypad: ret
PlaceString: ret
PrintNumber: ret
ClearScreenArea: ret
SECTION "Test icon loader", ROMX, BANK[$2f]
LoadCustomPartyIcon: ret
INCLUDE "engine/battle/double_battle.asm"
