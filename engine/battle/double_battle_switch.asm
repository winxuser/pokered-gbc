; Clear intents before either side selects actions. Old actions on a bench
; record can never be scheduled or prevent a fresh switch.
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

; A = active slot; return its side's single reserve slot in A.
DoubleBattleReserveSlot:
	and DOUBLE_SIDE_SIZE
	srl a
	add DOUBLE_PLAYER_RESERVE
	ret

; NZ: a living reserve is available and has not already been selected by
; the earlier partner. The caller selects living active battlers in order.
DoubleBattleCanSwitch:
	ld a, [wDoubleActor]
	cp DOUBLE_BATTLER_COUNT
	jr nc, .no
	call DoubleBattleIsAlive
	ret z
	ld a, [wDoubleActor]
	call DoubleBattleReserveSlot
	call DoubleBattleIsAlive
	ret z
	ld a, [wDoubleActor]
	bit 0, a
	jr z, .yes
	dec a
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVE
	add hl, de
	ld a, [hl]
	cp DOUBLE_ACTION_SWITCH
	jr z, .no
.yes
	ld a, 1
	and a
	ret
.no
	xor a
	ret

; C: unavailable, NC: queued. No PP is spent on a switch.
DoubleBattleQueueSwitch:
	call DoubleBattleCanSwitch
	jr z, .unavailable
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVE
	add hl, de
	ld [hl], DOUBLE_ACTION_SWITCH
	inc hl
	ld [hl], DOUBLE_NO_BATTLER
	and a
	ret
.unavailable
	scf
	ret

; Exchange the entire active record and its reserve, preserving HP, moves,
; stats, and PP. Mark the newly arrived battler as acted, so it cannot use
; an attack in the same turn. No party data or save data is modified.
; C: no living reserve, NC: exchange complete.
DoubleBattleSwapReserve:
	ld a, [wDoubleActor]
	cp DOUBLE_BATTLER_COUNT
	jr nc, .unavailable
	call DoubleBattleReserveSlot
	push af
	call DoubleBattleIsAlive
	pop bc
	jr z, .unavailable
	ld a, b
	call DoubleBattleGetMon
	push hl
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	pop de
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

; Replace at the start of a new round, after all previous attacks completed.
; If both slots are empty the reserve fills the leftmost empty slot. When
; no reserves survive the remaining active mon keeps fighting alone.
; Returns number of replacements. No UI or icon graphics calls here.
DoubleBattleReplaceFainted:
	xor a
	ld [wDoubleReplaced], a
	ld [wDoubleActor], a
.loop
	ld a, [wDoubleActor]
	call DoubleBattleIsAlive
	jr nz, .next
	call DoubleBattleSwapReserve
	jr c, .next
	ld hl, wDoubleReplaced
	inc [hl]
.next
	ld hl, wDoubleActor
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .loop
	ld a, [wDoubleReplaced]
	ret

; Simple deterministic AI: every fourth round, consider switching the
; left opponent at low HP. Return Z to consider a switch. The actual
; availability check is shared with the player's queue routine.
DoubleBattleEnemyShouldSwitch:
	ld a, [wDoubleRound]
	and 3
	cp 3
	jr nz, .no
	ld a, [wDoubleActor]
	call DoubleBattleIsAlive
	jr z, .no
	; The fixed Lv30 fixture has max HP below 100; 20 HP is low.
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
