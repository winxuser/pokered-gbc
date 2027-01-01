IF !DEF(DOUBLE_TEST_NO_DEBUG)
DEF _DEBUG EQU 1
ENDC
IF DEF(DOUBLE_TEST_NO_ICONS)
DEF CUSTOM_PARTY_ICONS EQU 0
ELSE
DEF CUSTOM_PARTY_ICONS EQU 1
ENDC
INCLUDE "constants/double_battle_constants.asm"
DEF NORMAL EQU 0
DEF FLYING EQU 2
DEF GUST EQU 16
DEF FIRE EQU 20
DEF WATER EQU 21
DEF GRASS EQU 22
DEF ELECTRIC EQU 23
DEF POISON EQU 3
DEF GROUND EQU 4
DEF ROCK EQU 5
DEF SPECIAL EQU 20
DEF NOT_VERY_EFFECTIVE EQU 5
DEF SUPER_EFFECTIVE EQU 20
DEF TACKLE EQU 33
DEF QUICK_ATTACK EQU 98
DEF ROCK_SLIDE EQU 157
DEF EARTHQUAKE EQU 89
DEF THUNDERBOLT EQU 85
DEF VINE_WHIP EQU 22
DEF EMBER EQU 52
DEF WATER_GUN EQU 55
DEF SWIFT EQU 129
DEF BODY_SLAM EQU 34
DEF RAZOR_LEAF EQU 75
DEF BUBBLEBEAM EQU 61
DEF SCRATCH EQU 10
DEF STRUGGLE EQU 165
DEF hAutoBGTransferEnabled EQU $ff80
DEF hPartyMonIndex EQU $ff81
DEF hJoyPressed EQU $ff82
DEF rLCDC EQU $ff40
DEF LCDC_ON EQU $80
DEF rWBK EQU $ff70
DEF rVBK EQU $ff4f
DEF W2_BgPaletteData EQU $d000
DEF W2_UseOBP1 EQU $d703
DEF W2_ForceBGPUpdate EQU $d788
DEF W2_TilesetPaletteMap EQU $d200
DEF W2_StaticPaletteMapChanged EQU $d702
DEF PAL_GREENBAR EQU $1f
DEF PAL_YELLOWBAR EQU $20
DEF PAL_REDBAR EQU $21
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
IF DEF(DOUBLE_TEST_BANK1_STATE)
SECTION "Test memory", WRAM0[$d400]
ELSE
SECTION "Test memory", WRAM0[$c500]
ENDC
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
Random:
 ld a, [$c480]
 ret
ClearSprites: ret
ClearScreen:
 ld hl, wTileMap
 ld bc, 20 * 18
 ld a, ' '
 jp TestFillMemory
LoadFontTilePatterns: ret
LoadTextBoxTilePatterns: ret
LoadHpBarAndStatusTilePatterns: ret
LoadSGBPalette: ret
RunPaletteCommand: ret
ClearSpritePaletteMap: ret
Bankswitch: ret
GBPalNormal: ret
FillMemory:
TestFillMemory:
 ld d, a
.loop
 ld a, d
 ld [hli], a
 dec bc
 ld a, b
 or c
 jr nz, .loop
 ret
FarCopyData:
CopyData:
 ld a, [hli]
 ld [de], a
 inc de
 dec bc
 ld a, b
 or c
 jr nz, CopyData
 ret
DisableLCD: ret
EnableLCD: ret
DelayFrame:
 ld hl, $c4b0
 inc [hl]
 ret
; Scripted button presses for linked menu tests.
Joypad:
 ld a, [$c481]
 ld e, a
 ld d, 0
 ld hl, $c482
 add hl, de
 ld a, [hl]
 ldh [hJoyPressed], a
 ld hl, $c481
 inc [hl]
 ret
; Minimal stand-ins for the game's tile-print services. They preserve
; fixed-width layout so the actual HUD writes can be checked.
PlaceString:
 ld a, [de]
 cp $50
 ret z
 ld [hli], a
 inc de
 jr PlaceString
PrintNumber:
 ld a, '0'
.loop
 ld [hli], a
 dec c
 jr nz, .loop
 ret
ClearScreenArea:
 ; All arena calls clear full-width rows from HL.
 ld bc, 7 * 20
 ld a, ' '
 jp TestFillMemory
SECTION "Test icon loader", ROMX, BANK[$2f]
; Record the actual species loaded into each active icon slot.
LoadCustomPartyIcon:
 push af
 ldh a, [hPartyMonIndex]
 ld e, a
 ld d, 0
 ld hl, $c4a0
 add hl, de
 pop af
 ld [hl], a
 ret
Moves:
	ds 9 * 6, 0
	db 10, 0, 40, 0, 255, 35
	ds 5 * 6, 0
	db 16, 0, 40, 0, 255, 35
	ds 5 * 6, 0
	db 22, 0, 35, 22, 255, 10
	ds 10 * 6, 0
	db 33, 0, 35, 0, 242, 35
	db 34, 0, 85, 0, 255, 15
	ds 17 * 6, 0
	db 52, 0, 40, 20, 255, 25
	ds 2 * 6, 0
	db 55, 0, 40, 21, 255, 25
	ds 5 * 6, 0
	db 61, 0, 65, 21, 255, 20
	ds 13 * 6, 0
	db 75, 0, 55, 22, 242, 25
	ds 9 * 6, 0
	db 85, 0, 95, 23, 255, 15
	ds 3 * 6, 0
	db 89, 0, 100, 4, 255, 10
	ds 8 * 6, 0
	db 98, 0, 40, 0, 255, 30
	ds 30 * 6, 0
	db 129, 0, 60, 0, 255, 20
	ds 27 * 6, 0
	db 157, 0, 75, 5, 229, 10
	ds 7 * 6, 0
	db 165, 0, 50, 0, 255, 10
TypeEffects:
	db 21, 20, 20
	db 20, 22, 20
	db 20, 25, 20
	db 22, 21, 20
	db 23, 21, 20
	db 21, 5, 20
	db 4, 2, 0
	db 21, 21, 5
	db 20, 20, 5
	db 23, 23, 5
	db 25, 25, 5
	db 22, 22, 5
	db 24, 24, 5
	db 20, 21, 5
	db 22, 20, 5
	db 21, 22, 5
	db 23, 22, 5
	db 0, 5, 5
	db 0, 8, 0
	db 8, 8, 20
	db 20, 7, 20
	db 20, 5, 5
	db 21, 4, 20
	db 23, 4, 0
	db 23, 2, 20
	db 22, 4, 20
	db 22, 7, 5
	db 22, 3, 5
	db 22, 5, 20
	db 22, 2, 5
	db 25, 21, 5
	db 25, 22, 20
	db 25, 4, 20
	db 25, 2, 20
	db 1, 0, 20
	db 1, 3, 5
	db 1, 2, 5
	db 1, 24, 5
	db 1, 7, 5
	db 1, 5, 20
	db 1, 25, 20
	db 1, 8, 0
	db 3, 22, 20
	db 3, 3, 5
	db 3, 4, 5
	db 3, 7, 20
	db 3, 5, 5
	db 3, 8, 5
	db 4, 20, 20
	db 4, 23, 20
	db 4, 22, 5
	db 4, 7, 5
	db 4, 5, 20
	db 4, 3, 20
	db 2, 23, 5
	db 2, 1, 20
	db 2, 7, 20
	db 2, 22, 20
	db 2, 5, 5
	db 24, 1, 20
	db 24, 3, 20
	db 7, 20, 5
	db 7, 22, 20
	db 7, 1, 5
	db 7, 2, 5
	db 7, 24, 20
	db 7, 8, 5
	db 7, 3, 20
	db 5, 20, 20
	db 5, 1, 5
	db 5, 4, 5
	db 5, 2, 20
	db 5, 7, 20
	db 5, 25, 20
	db 8, 0, 0
	db 8, 24, 0
	db 20, 26, 5
	db 21, 26, 5
	db 23, 26, 5
	db 22, 26, 5
	db 25, 26, 20
	db 26, 26, 20
	db $ff
INCLUDE "engine/battle/double_battle.asm"
