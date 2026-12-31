; Custom icon data is optional. The importer replaces this file when all
; 151 source images are available.
INCLUDE "data/pokemon/custom_party_icons.asm"

SECTION "Party icon engine", ROMX, BANK[$2f]

; Party menu only: keep the naming screen and trade icon loaders unchanged.
; Each slot gets its own OBJ palette. The custom tile range starts at $28,
; above the ordinary party icon categories, with frame two at +ICONOFFSET.
RefreshPartyMenuIcons::
	ldh a, [hPartyMonIndex]
	push af
	ld a, [wPokedexNum]
	push af
	ld a, [wBuffer]
	push af
IF CUSTOM_PARTY_ICONS
	ldh a, [rLCDC]
	and LCDC_ON
	push af
	call nz, DisableLCD
ENDC
	xor a
	ldh [hPartyMonIndex], a
.loop
	ldh a, [hPartyMonIndex]
	cp PARTY_LENGTH
	jr nc, .done
	ld e, a
	ld d, 0
	ld a, [wPartyCount]
	cp e
	jr z, .done
	jr c, .done
	ld hl, wPartySpecies
	add hl, de
	ld a, [hl]
	ld [wPokedexNum], a
	predef IndexToPokedex
	ld a, [wPokedexNum]
IF CUSTOM_PARTY_ICONS
	and a
	jr z, .fallback
	cp NUM_POKEMON + 1
	jr nc, .fallback
	call LoadCustomPartyIcon
	call WriteCustomPartyIconOAM
	jr .next
.fallback
ENDC
	; With no asset pack, retain the original icon shape, but colour it
	; using the species' existing battle palette rather than an NPC palette.
	call LoadFallbackPartyIconPalette
	call SetPartyIconOAMPalette
.next
	ldh a, [hPartyMonIndex]
	inc a
	ldh [hPartyMonIndex], a
	jr .loop
.done
	ld a, 2
	ldh [rWBK], a
	xor a
	ld [W2_UseOBP1], a
	inc a
	ld [W2_ForceOBPUpdate], a
	xor a
	ldh [rWBK], a
	ld [wAnimCounter], a
	ld hl, wShadowOAM
	ld de, wMonPartySpritesSavedOAM
	ld bc, OBJ_SIZE * 4 * PARTY_LENGTH
	call CopyData
IF CUSTOM_PARTY_ICONS
	pop af
	call nz, EnableLCD
ENDC
	pop af
	ld [wBuffer], a
	pop af
	ld [wPokedexNum], a
	pop af
	ldh [hPartyMonIndex], a
	ret

LoadFallbackPartyIconPalette:
	cp NUM_POKEMON + 1
	jr c, .valid
	xor a
.valid
	ld e, a
	ld d, 0
	ld hl, MonsterPalettes
	add hl, de
	ld de, wBuffer
	ld bc, 1
	ld a, BANK(MonsterPalettes)
	call FarCopyData2
	ld a, [wBuffer]
	ld d, a
	ldh a, [hPartyMonIndex]
	ld e, a
	ld a, 2
	ldh [rWBK], a
	farcall LoadSGBPalette_Sprite
	xor a
	ldh [rWBK], a
	ret

SetPartyIconOAMPalette:
	ldh a, [hPartyMonIndex]
	ld c, a
	swap a
	add 3
	ld l, a
	ld h, HIGH(wShadowOAM)
	ld de, OBJ_SIZE
	ld b, 4
.loop
	ld a, [hl]
	and $f8
	or c
	ld [hl], a
	add hl, de
	dec b
	jr nz, .loop
	ret

IF CUSTOM_PARTY_ICONS
; A = Pokédex number (1-151). Each record: 128 bytes of 2bpp in
; frame-major, row-major tile order, followed by four RGB555 colours.
LoadCustomPartyIcon:
	dec a
	ld de, PartyIconsBank1
	ld b, BANK(PartyIconsBank1)
	cp 75
	jr c, .bankSelected
	sub 75
	ld de, PartyIconsBank2
	ld b, BANK(PartyIconsBank2)
.bankSelected
	push bc
	push de
	ld l, a
	ld h, 0
	add hl, hl
	add hl, hl
	add hl, hl
	ld d, h
	ld e, l
REPT 4
	add hl, hl
ENDR
	add hl, de
	pop de
	add hl, de
	pop bc
	ld a, b
	push af
	push hl
	ldh a, [hPartyMonIndex]
	add a
	add a
	add $28
	ld l, a
	ld h, 0
REPT 4
	add hl, hl
ENDR
	ld de, vSprites
	add hl, de
	ld d, h
	ld e, l
	pop hl
	pop af
	push af
	ld bc, 4 tiles
	call FarCopyData2
	; The first copy advances both pointers. Skip the remaining distance
	; to the equivalent position in the second animation frame.
	push hl
	ld hl, (ICONOFFSET - 4) tiles
	add hl, de
	ld d, h
	ld e, l
	pop hl
	pop af
	push af
	ld bc, 4 tiles
	call FarCopyData2
	; HL now points at the eight palette bytes in the same ROM bank.
	ldh a, [hPartyMonIndex]
	add a
	add a
	add a
	add LOW(W2_SprPaletteData)
	ld e, a
	ld d, HIGH(W2_SprPaletteData)
	pop af
	ld b, a
	ld a, 2
	ldh [rWBK], a
	ld a, b
	ld bc, 8
	call FarCopyData2
	xor a
	ldh [rWBK], a
	ret

WriteCustomPartyIconOAM:
	ldh a, [hPartyMonIndex]
	ld e, a
	add a
	add a
	add $28
	ld d, a
	ld a, e
	swap a
	ld l, a
	ld h, HIGH(wShadowOAM)
	add $10
	ld b, a
	ld c, $10
	call .write
	ld c, $18
	call .write
	ld c, $10
	ld a, b
	add 8
	ld b, a
	call .write
	ld c, $18
.write
	ld a, b
	ld [hli], a
	ld a, c
	ld [hli], a
	ld a, d
	ld [hli], a
	inc d
	ld a, e
	ld [hli], a
	ret
ENDC
