; Snapshot the four visible gauges before damage resolution, then slide
; them simultaneously towards the new values. The real HP stays in the
; battle records. Numeric HP updates immediately; the visual gauge drains
; at two pixels per frame. A fainted icon disappears when its bar reaches 0.

DoubleBattleSnapshotGauges:
	xor a
	ld [wDoubleGaugeAnimating], a
	ld [wDoubleGaugeSlot], a
.loop
	ld a, [wDoubleGaugeSlot]
	call DoubleBattleHPGaugePixels
	ld b, a
	ld a, [wDoubleGaugeSlot]
	ld e, a
	ld d, 0
	ld hl, wDoubleGaugeOld
	add hl, de
	ld [hl], b
	ld hl, wDoubleGaugeSlot
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .loop
	ret

DoubleBattlePrepareGaugeAnimation:
	xor a
	ld [wDoubleGaugeSlot], a
	ld [wDoubleGaugeAnimating], a
.loop
	ld a, [wDoubleGaugeSlot]
	call DoubleBattleHPGaugePixels
	ld b, a
	ld a, [wDoubleGaugeSlot]
	ld e, a
	ld d, 0
	ld hl, wDoubleGaugeNew
	add hl, de
	ld [hl], b
	ld hl, wDoubleGaugeOld
	add hl, de
	ld a, [hl]
	cp b
	jr z, .next
	ld a, 1
	ld [wDoubleGaugeAnimating], a
.next
	ld hl, wDoubleGaugeSlot
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .loop
	ret

DoubleBattleOldGaugeValue:
	ld e, a
	ld d, 0
	ld hl, wDoubleGaugeOld
	add hl, de
	ld a, [hl]
	and a
	ret

; The field's visible alive state can lag real HP during a drain.
DoubleBattleDisplayAlive:
	push af
	ld a, [wDoubleGaugeAnimating]
	and a
	jr z, .real
	pop af
	jp DoubleBattleOldGaugeValue
.real
	pop af
	jp DoubleBattleIsAlive

DoubleBattleAnimateGauges:
	ld a, [wDoubleGaugeAnimating]
	and a
	ret z
	; Allow the initial visible gauge snapshot to reach the LCD.
	call DelayFrame
.frame
	xor a
	ld [wDoubleGaugeSlot], a
	ld [wDoubleGaugeChanged], a
.slot
	ld a, [wDoubleGaugeSlot]
	ld e, a
	ld d, 0
	ld hl, wDoubleGaugeNew
	add hl, de
	ld b, [hl]
	ld hl, wDoubleGaugeOld
	add hl, de
	ld a, [hl]
	cp b
	jr z, .next
	jr c, .increase
	dec a
	cp b
	jr z, .store
	dec a
	jr .store
.increase
	inc a
	cp b
	jr z, .store
	inc a
.store
	ld [hl], a
	ld a, 1
	ld [wDoubleGaugeChanged], a
	ld a, [wDoubleGaugeSlot]
	call DoubleBattleDrawGauge
.next
	ld hl, wDoubleGaugeSlot
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .slot
	ld a, [wDoubleGaugeChanged]
	and a
	jr z, .finish
	call DoubleBattleDrawIcons
	call DelayFrame
	call DoubleBattleTickIcons
	jr .frame
.finish
	xor a
	ld [wDoubleGaugeAnimating], a
	jp DoubleBattleDrawField
