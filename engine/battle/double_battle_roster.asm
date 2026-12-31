; The game's -d linker uses bank-1 addresses as WRAM0, so reserve backing
; storage has an explicit bank/address just like its bank-2 colour engine.
; Only the active battlers and one staging buffer occupy the old union.
; Never call, push or pop while bank 3 is selected: the stack is in bank 1.

DoubleBattleInitRoster:
	ld hl, DoubleBattleTestParty
	ld de, wDoubleBattlers
	ld bc, DOUBLE_MON_SIZE * DOUBLE_BATTLER_COUNT
	call CopyData
	ld hl, DoubleBattleTestParty + DOUBLE_MON_SIZE * DOUBLE_BATTLER_COUNT
	ld de, W3_DoubleBattleReserves
	ld b, DOUBLE_RESERVE_COUNT * DOUBLE_MON_SIZE
	ld a, DOUBLE_RESERVE_BANK
	ldh [rWBK], a
.loop
	ld a, [hli]
	ld [de], a
	inc de
	dec b
	jr nz, .loop
	xor a
	ldh [rWBK], a
	ret

; A = absolute reserve slot (4-11), HL = address in bank 3.
DoubleBattleReserveAddress:
	sub DOUBLE_BATTLER_COUNT
	ld hl, W3_DoubleBattleReserves
	ld bc, DOUBLE_MON_SIZE
	jp AddNTimes

; Read a reserve through the staging buffer. Explicit bank switches per
; byte allow the union to reside in either fixed or bank-1 WRAM; no
; assumption about its linked address or visibility through rWBK.
DoubleBattleReadReserve:
	call DoubleBattleReserveAddress
	ld de, wDoubleReserveBuffer
	ld b, DOUBLE_MON_SIZE
.loop
	ld a, DOUBLE_RESERVE_BANK
	ldh [rWBK], a
	ld a, [hli]
	ld c, a
	xor a
	ldh [rWBK], a
	ld a, c
	ld [de], a
	inc de
	dec b
	jr nz, .loop
	ld hl, wDoubleReserveBuffer
	ret

; A = absolute reserve slot (4-11). Flush the complete staging record.
DoubleBattleWriteReserve:
	call DoubleBattleReserveAddress
	ld de, wDoubleReserveBuffer
	ld b, DOUBLE_MON_SIZE
.loop
	ld a, [de]
	ld c, a
	ld a, DOUBLE_RESERVE_BANK
	ldh [rWBK], a
	ld a, c
	ld [hli], a
	xor a
	ldh [rWBK], a
	inc de
	dec b
	jr nz, .loop
	ret
