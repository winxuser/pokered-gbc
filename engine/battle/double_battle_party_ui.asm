; Full-screen two-column team view for the player's six records. The first
; two cards are active; the remaining four can be selected for switching.
; Each card owns one icon, one gauge, and an availability label.
DoubleBattleChooseReserve:
	xor a
	ld [wDoubleBenchChoice], a
	call DoubleBattleLoadPartyIcons
	call DoubleBattleDrawPartyView
.input
	call DoubleBattleWaitInput
	bit B_PAD_B, a
	jr nz, .cancel
	bit B_PAD_A, a
	jr nz, .confirm
	and PAD_UP | PAD_DOWN
	jr nz, .vertical
	; WaitInput returns one or more button bits; retain horizontal bits
	; by testing the saved joypad value when vertical isn't pressed.
	ldh a, [hJoyPressed]
	and PAD_LEFT | PAD_RIGHT
	jr z, .input
	ld a, [wDoubleBenchChoice]
	xor 1
	jr .cursor
.vertical
	ld a, [wDoubleBenchChoice]
	xor 2
.cursor
	ld [wDoubleBenchChoice], a
	call DoubleBattleDrawPartyCursor
	jr .input
.confirm
	ld a, [wDoubleBenchChoice]
	call DoubleBattleReserveForChoice
	push af
	call DoubleBattleReserveAvailable
	pop bc
	jr z, .input
	push bc
	call DoubleBattleReturnToField
	pop bc
	ld a, b
	and a
	ret
.cancel
	call DoubleBattleReturnToField
	scf
	ret

; Display slot 0/1 maps to active 0/1; slots 2-5 to reserves 4/6/8/10.
DoubleBattlePartyRosterIndex:
	cp DOUBLE_SIDE_SIZE
	ret c
	add a
	ret

DoubleBattleLoadPartyIcons:
	ld a, 1
	ld [wDoublePartyView], a
	call ClearSprites
	ldh a, [rLCDC]
	and LCDC_ON
	push af
	call nz, DisableLCD
	xor a
	ldh [hPartyMonIndex], a
.loop
	ldh a, [hPartyMonIndex]
	call DoubleBattlePartyRosterIndex
	call DoubleBattleGetMon
	ld a, [hl]
	call LoadCustomPartyIcon
	ldh a, [hPartyMonIndex]
	inc a
	ldh [hPartyMonIndex], a
	cp DOUBLE_TEAM_COUNT
	jr c, .loop
	ld a, 2
	ldh [rWBK], a
	xor a
	ld [W2_UseOBP1], a
	inc a
	ld [W2_ForceOBPUpdate], a
	xor a
	ldh [rWBK], a
	pop af
	call nz, EnableLCD
	jp DoubleBattleDrawPartyIcons

DoubleBattleDrawPartyIcons:
	xor a
	ld [wDoubleRenderSlot], a
.loop
	ld a, [wDoubleRenderSlot]
	ld e, a
	ld b, $20
	cp 2
	jr c, .row
	ld b, $48
	cp 4
	jr c, .row
	ld b, $70
.row
	ld c, $10
	bit 0, e
	jr z, .draw
	ld c, $60
.draw
	call DoubleBattleDrawIconAt
	ld hl, wDoubleRenderSlot
	inc [hl]
	ld a, [hl]
	cp DOUBLE_TEAM_COUNT
	jr c, .loop
	ret

DoubleBattleReturnToField:
	xor a
	ld [wDoublePartyView], a
	call ClearSprites
	; Explicitly hide the extra party sprites before reloading the four
	; active species and their palettes.
	ld a, 4
	call DoubleBattleHideIcon
	ld a, 5
	call DoubleBattleHideIcon
	call DoubleBattleLoadIcons
	call DoubleBattleDrawField
	jp DoubleBattleMarkActor

; A = display slot, HL = tilemap origin of its card.
DoubleBattlePartyCoord:
	add a
	ld e, a
	ld d, 0
	ld hl, .coords
	add hl, de
	ld a, [hli]
	ld h, [hl]
	ld l, a
	ret
.coords
	dw wTileMap + 1 * SCREEN_WIDTH, wTileMap + 1 * SCREEN_WIDTH + 10
	dw wTileMap + 6 * SCREEN_WIDTH, wTileMap + 6 * SCREEN_WIDTH + 10
	dw wTileMap + 11 * SCREEN_WIDTH, wTileMap + 11 * SCREEN_WIDTH + 10

DoubleBattleDrawPartyView:
	call ClearScreen
	call DoubleBattleClearHUDPaletteMap
	hlcoord 0, 0
	ld de, .voluntary
	ld a, [wDoubleForced]
	and a
	jr z, .header
	ld de, .forced
.header
	call PlaceString
	xor a
	ld [wDoubleBenchRow], a
.card
	ld a, [wDoubleBenchRow]
	call DoubleBattlePartyRosterIndex
	ld [wDoublePartyRosterSlot], a
	call DoubleBattleGetName
	push de
	ld a, [wDoubleBenchRow]
	call DoubleBattlePartyCoord
	pop de
	call PlaceString

	ld a, [wDoubleBenchRow]
	call DoubleBattlePartyCoord
	ld bc, SCREEN_WIDTH + 4
	add hl, bc
	ld a, 'L'
	ld [hli], a
	ld a, '0' + DOUBLE_TEST_LEVEL / 10
	ld [hli], a
	ld a, '0' + DOUBLE_TEST_LEVEL % 10
	ld [hl], a

	ld a, [wDoublePartyRosterSlot]
	call DoubleBattleIsAlive
	ld de, .fainted
	jr z, .status
	ld a, [wDoubleBenchRow]
	cp DOUBLE_SIDE_SIZE
	ld de, .active
	jr c, .status
	ld a, [wDoublePartyRosterSlot]
	call DoubleBattleReserveAvailable
	ld de, .queued
	jr z, .status
	ld de, .ready
.status
	push de
	ld a, [wDoubleBenchRow]
	call DoubleBattlePartyCoord
	ld bc, 2 * SCREEN_WIDTH + 4
	add hl, bc
	pop de
	call PlaceString

	ld a, [wDoublePartyRosterSlot]
	call DoubleBattleGetMon
	inc hl
	ld d, h
	ld e, l
	push de
	ld a, [wDoubleBenchRow]
	call DoubleBattlePartyCoord
	ld bc, 3 * SCREEN_WIDTH + 1
	add hl, bc
	pop de
	call DoubleBattlePrintHPValues

	ld a, [wDoubleBenchRow]
	call DoubleBattlePartyCoord
	ld bc, 4 * SCREEN_WIDTH + 1
	add hl, bc
	ld a, [wDoublePartyRosterSlot]
	call DoubleBattleDrawGaugeAt
	ld hl, wDoubleBenchRow
	inc [hl]
	ld a, [hl]
	cp DOUBLE_TEAM_COUNT
	jp c, .card

	jp DoubleBattleDrawPartyCursor
.voluntary
	db "CHOOSE A TEAM MEMBER@"
.forced
	db "SEND OUT A POKéMON@"
.fainted
	db "FNT@"
.active
	db "ACTIVE@"
.queued
	db "QUEUED@"
.ready
	db "READY@"

DoubleBattleDrawPartyCursor:
	hlcoord 0, 6
	xor a
	ld b, SCREEN_WIDTH
	call DoubleBattleColorSceneSpan
	hlcoord 0, 11
	xor a
	ld b, SCREEN_WIDTH
	call DoubleBattleColorSceneSpan
	hlcoord 0, 7
	ld [hl], ' '
	hlcoord 10, 7
	ld [hl], ' '
	hlcoord 0, 12
	ld [hl], ' '
	hlcoord 10, 12
	ld [hl], ' '
	ld a, [wDoubleBenchChoice]
	add DOUBLE_SIDE_SIZE
	call DoubleBattlePartyCoord
	push hl
	ld bc, SCREEN_WIDTH
	add hl, bc
	ld [hl], '▶'
	pop hl
	ld a, 7
	ld b, 10
	jp DoubleBattleColorSceneSpan
