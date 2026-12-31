; Clear intents before selection. Outgoing records may retain old actions
; on the bench, but only the four active slots are ever scheduled.
DoubleBattleClearChoices:
	ld hl, wDoubleBattlers + DOUBLE_MON_MOVE
	ld de, DOUBLE_MON_SIZE
	ld b, DOUBLE_BATTLER_COUNT
	xor a
.loop
	ld [hl], a
	add hl, de
	dec b
	jr nz, .loop
	ret

; A = active slot; return its side's first reserve slot in A.
DoubleBattleReserveSlot:
	and DOUBLE_SIDE_SIZE
	srl a
	add DOUBLE_PLAYER_RESERVE
	ret

; A = reserve menu row (0-3), return absolute roster slot.
DoubleBattleReserveForChoice:
	add a
	ld b, a
	ld a, [wDoubleActor]
	call DoubleBattleReserveSlot
	add b
	ret

; A = proposed absolute reserve slot. NZ if it belongs to this actor
; and is alive. On success its record is staged in wDoubleReserveBuffer.
DoubleBattleReserveAlive:
	ld [wDoubleReserveSlot], a
	cp DOUBLE_BATTLER_COUNT
	jr c, .no
	cp DOUBLE_ROSTER_COUNT
	jr nc, .no
	and 1
	ld b, a
	ld a, [wDoubleActor]
	cp DOUBLE_BATTLER_COUNT
	jr nc, .no
	and DOUBLE_SIDE_SIZE
	srl a
	cp b
	jr nz, .no
	ld a, [wDoubleReserveSlot]
	jp DoubleBattleIsAlive
.no
	xor a
	ret

; A = proposed reserve. NZ if eligible AND not claimed by earlier partner.
; Forced replacements ignore previous round's queued choices.
DoubleBattleReserveAvailable:
	call DoubleBattleReserveAlive
	ret z
	ld a, [wDoubleForced]
	and a
	jr nz, .yes
	ld a, [wDoubleActor]
	bit 0, a
	jr z, .yes
	dec a
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVE
	add hl, de
	ld a, [hli]
	cp DOUBLE_ACTION_SWITCH
	jr nz, .yes
	ld a, [wDoubleReserveSlot]
	cp [hl]
	jr z, .no
.yes
	ld a, 1
	and a
	ret
.no
	xor a
	ret

; A = first usable reserve, or $ff (Z) if none. No active slot is changed.
DoubleBattleFindReserve:
	ld a, [wDoubleActor]
	call DoubleBattleReserveSlot
.loop
	push af
	call DoubleBattleReserveAvailable
	pop bc
	jr nz, .found
	ld a, b
	add 2
	cp DOUBLE_ROSTER_COUNT
	jr c, .loop
	ld a, DOUBLE_NO_BATTLER
	cp DOUBLE_NO_BATTLER
	ret
.found
	ld a, b
	cp DOUBLE_NO_BATTLER
	ret

; NZ when a living active mon can voluntarily switch.
DoubleBattleCanSwitch:
	ld a, [wDoubleActor]
	cp DOUBLE_BATTLER_COUNT
	jr nc, .no
	call DoubleBattleIsAlive
	ret z
	jp DoubleBattleFindReserve
.no
	xor a
	ret

; A = selected absolute reserve slot. C if invalid/unavailable, NC queued.
; Store the exact choice in the action's target byte; only the living
; active mon can voluntarily switch. The second player cannot claim
; the first player's selected reserve, but can claim any other live one.
DoubleBattleQueueSwitch:
	push af
	ld a, [wDoubleActor]
	cp DOUBLE_BATTLER_COUNT
	jr nc, .invalidActor
	call DoubleBattleIsAlive
	jr z, .invalidActor
	pop af
	call DoubleBattleReserveAvailable
	jr z, .unavailable
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVE
	add hl, de
	ld [hl], DOUBLE_ACTION_SWITCH
	inc hl
	ld a, [wDoubleReserveSlot]
	ld [hl], a
	and a
	ret
.invalidActor
	pop af
.unavailable
	scf
	ret

; A = selected absolute reserve. Exchange whole records (preserving HP,
; stats, types, moves, PP), mark incoming acted, flush outgoing record into
; its vacated bench position. Forced replacements may swap out fainted mons.
; C if invalid or unavailable, NC complete.
DoubleBattleSwapReserve:
	call DoubleBattleReserveAlive
	jr z, .unavailable
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, wDoubleReserveBuffer
	ld b, DOUBLE_MON_SIZE
.loop
	ld a, [de]
	ld c, a
	ld a, [hl]
	ld [de], a
	ld a, c
	ld [hli], a
	inc de
	dec b
	jr nz, .loop
	ld a, [wDoubleReserveSlot]
	call DoubleBattleWriteReserve
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_ACTED
	add hl, de
	ld [hl], 1
	and a
	ret
.unavailable
	scf
	ret

; Automatic entry also used by the linked tests. The interactive entry
; prompts for each empty player slot, then fills empty foe slots by AI.
DoubleBattleReplaceFainted:
	xor a
	jr DoubleBattleFillVacancies
DoubleBattleReplaceFaintedInteractive:
	ld a, 1
DoubleBattleFillVacancies:
	ld [wDoubleInteractive], a
	ld a, 1
	ld [wDoubleForced], a
	xor a
	ld [wDoubleReplaced], a
	ld [wDoubleActor], a
.loop
	ld a, [wDoubleActor]
	call DoubleBattleIsAlive
	jr nz, .next
	call DoubleBattleFindReserve
	jr z, .next
	ld b, a
	ld a, [wDoubleInteractive]
	and a
	jr z, .automatic
	ld a, [wDoubleActor]
	cp DOUBLE_SIDE_SIZE
	jr nc, .automatic
	; Player chooses which healthy reserve takes the vacant slot.
	call DoubleBattleChooseReserve
	jr c, .cancel
	jr .swap
.automatic
	ld a, b
.swap
	call DoubleBattleSwapReserve
	jr c, .next
	ld hl, wDoubleReplaced
	inc [hl]
	ld a, [wDoubleInteractive]
	and a
	jr z, .next
	call DoubleBattleLoadIcons
	call DoubleBattleDrawField
.next
	ld hl, wDoubleActor
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .loop
	xor a
	ld [wDoubleForced], a
	ld a, [wDoubleReplaced]
	and a
	ret
.cancel
	xor a
	ld [wDoubleForced], a
	scf
	ret

; Simple deterministic AI: every fourth round, consider switching the
; left opponent at low HP. Return Z to consider a switch.
DoubleBattleEnemyShouldSwitch:
	ld a, [wDoubleRound]
	and 3
	cp 3
	jr nz, .no
	ld a, [wDoubleActor]
	call DoubleBattleIsAlive
	jr z, .no
	dec hl
	ld a, [hli]
	and a
	jr nz, .no
	ld a, [hl]
	cp 21
	jr nc, .no
	xor a
	ret
.no
	ld a, 1
	and a
	ret
