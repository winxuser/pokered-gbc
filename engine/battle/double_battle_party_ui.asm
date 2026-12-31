; Reserve selection lives in the panel beneath the four active battlers.
; The list always retains the four bench positions, with an explicit FNT
; or QUEUED label for unavailable entries. B cancels (forced: exits debug).
; Returns A = chosen absolute roster slot, NC; C = cancel.
DoubleBattleChooseReserve:
	xor a
	ld [wDoubleBenchChoice], a
.draw
	call DoubleBattleClearPanel
	call DoubleBattleMarkActor
	hlcoord 0, 11
	ld de, .voluntary
	ld a, [wDoubleForced]
	and a
	jr z, .header
	ld de, .forced
.header
	call PlaceString
	xor a
	ld [wDoubleBenchRow], a
.row
	ld a, [wDoubleBenchRow]
	call DoubleBattleReserveForChoice
	call DoubleBattleGetName
	push de
	hlcoord 2, 12
	ld a, [wDoubleBenchRow]
	ld bc, SCREEN_WIDTH
	call AddNTimes
	pop de
	call PlaceString
	ld a, [wDoubleBenchRow]
	call DoubleBattleReserveForChoice
	call DoubleBattleReserveAlive
	ld de, .fainted
	jr z, .status
	ld a, [wDoubleBenchRow]
	call DoubleBattleReserveForChoice
	call DoubleBattleReserveAvailable
	ld de, .queued
	jr z, .status
	ld a, [wDoubleBenchRow]
	call DoubleBattleReserveForChoice
	call DoubleBattleGetMon
	inc hl
	ld d, h
	ld e, l
	push de
	hlcoord 13, 12
	ld a, [wDoubleBenchRow]
	ld bc, SCREEN_WIDTH
	call AddNTimes
	pop de
	call DoubleBattlePrintHPValues
	jr .next
.status
	push de
	hlcoord 13, 12
	ld a, [wDoubleBenchRow]
	ld bc, SCREEN_WIDTH
	call AddNTimes
	pop de
	call PlaceString
.next
	ld hl, wDoubleBenchRow
	inc [hl]
	ld a, [hl]
	cp DOUBLE_RESERVES_PER_SIDE
	jr c, .row
	hlcoord 0, 12
	ld a, [wDoubleBenchChoice]
	ld bc, SCREEN_WIDTH
	call AddNTimes
	ld [hl], '▶'
	hlcoord 0, 17
	ld de, .controls
	ld a, [wDoubleForced]
	and a
	jr z, .printControls
	ld de, .forcedControls
.printControls
	call PlaceString
.input
	call DoubleBattleWaitInput
	bit B_PAD_B, a
	jr nz, .cancel
	bit B_PAD_A, a
	jr nz, .confirm
	bit B_PAD_UP, a
	jr nz, .up
	bit B_PAD_DOWN, a
	jr z, .input
	ld a, [wDoubleBenchChoice]
	inc a
	jr .cursor
.up
	ld a, [wDoubleBenchChoice]
	dec a
.cursor
	and DOUBLE_RESERVES_PER_SIDE - 1
	ld [wDoubleBenchChoice], a
	jp .draw
.confirm
	ld a, [wDoubleBenchChoice]
	call DoubleBattleReserveForChoice
	push af
	call DoubleBattleReserveAvailable
	pop bc
	jr z, .input
	ld a, b
	and a
	ret
.cancel
	scf
	ret
.voluntary
	db "SELECT A RESERVE@"
.forced
	db "SEND OUT A RESERVE@"
.fainted
	db "FNT@"
.queued
	db "QUEUED@"
.controls
	db "A:OK  B:BACK@"
.forcedControls
	db "A:OK  B:QUIT@"
