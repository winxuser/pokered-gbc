; Per-target damage for the Lv30 arena. Use the ROM's physical/special
; type boundary, base move power, attacker/defender stats, STAB and spread.
; Uses the base project type chart. Random damage variation and secondary
; effects are a separate milestone. Clamp to the current byte-damage interface.
DoubleBattleCalculateDamage:
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_ATTACK
	ld a, [wDoubleMoveType]
	cp SPECIAL
	jr c, .attack
	inc de
	inc de
.attack
	add hl, de
	ld a, [hl]
	ld [wDoubleAttackStat], a
	ld a, [wDoubleScan]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_DEFENSE
	ld a, [wDoubleMoveType]
	cp SPECIAL
	jr c, .defense
	inc de
.defense
	add hl, de
	ld a, [hl]
	and a
	jr nz, .validDefense
	inc a
.validDefense
	ld [wDoubleDefenseStat], a

	; numerator = power * attack * (2*level/5+2), exact 24-bit.
	ld a, [wDoubleAttackStat]
	ld e, a
	ld d, 0
	ld a, [wDoublePower]
	ld b, a
	ld hl, 0
	and a
	jp z, .zero
.powerLoop
	add hl, de
	dec b
	jr nz, .powerLoop
	ld d, h
	ld e, l
	ld hl, 0
	xor a
	ld b, 2 * DOUBLE_TEST_LEVEL / 5 + 2
.levelLoop
	add hl, de
	adc 0
	dec b
	jr nz, .levelLoop
	push af
	push hl
	; denominator = defense * 50.
	ld a, [wDoubleDefenseStat]
	ld e, a
	ld d, 0
	ld hl, 0
	ld b, 50
.defLoop
	add hl, de
	dec b
	jr nz, .defLoop
	ld d, h
	ld e, l
	pop hl
	pop af
	ld c, a
	ld b, 2
.divide
	ld a, l
	sub e
	ld l, a
	ld a, h
	sbc d
	ld h, a
	ld a, c
	sbc 0
	jr c, .base
	ld c, a
	inc b
	jr nz, .divide
	ld b, $ff
.base
	; Apply 1.5x STAB, saturating on overflow.
	push bc
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_TYPE1
	add hl, de
	ld a, [wDoubleMoveType]
	cp [hl]
	jr z, .stab
	inc hl
	cp [hl]
	jr z, .stab
	pop bc
	jr .spread
.stab
	pop bc
	ld a, b
	srl a
	add b
	jr nc, .setSTAB
	ld a, $ff
.setSTAB
	ld b, a
.spread
	ld a, [wDoubleHitCount]
	cp 2
	ld a, b
	jr c, .effectiveness
	; floor(3 * damage / 4) without overflowing a byte.
	add 3
	jr nc, .quarter
	ld a, 64
	jr .subtract
.quarter
	srl a
	srl a
.subtract
	ld c, a
	ld a, b
	sub c
	jr nz, .effectiveness
	inc a
.effectiveness
	ld [wDoubleDamage], a
	jp DoubleBattleApplyTypes
.store
	ld [wDoubleDamage], a
	ret
.zero
	xor a
	jr .store

; Apply each distinct defender type using the game's existing type chart.
DoubleBattleApplyTypes:
	ld a, [wDoubleScan]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_TYPE1
	add hl, de
	ld a, [hli]
	ld [wDoubleDefendingType], a
	ld a, [hl]
	ld [wDoubleSecondType], a
	call DoubleBattleApplyType
	ld a, [wDoubleDamage]
	and a
	ret z
	ld a, [wDoubleSecondType]
	ld hl, wDoubleDefendingType
	cp [hl]
	ret z
	ld [hl], a
DoubleBattleApplyType:
	ld hl, TypeEffects
.loop
	push hl
	ld de, wDoubleTypeEntry
	ld bc, 3
	ld a, BANK(TypeEffects)
	call FarCopyData
	pop hl
	inc hl
	inc hl
	inc hl
	ld a, [wDoubleTypeEntry]
	cp $ff
	ret z
	ld b, a
	ld a, [wDoubleMoveType]
	cp b
	jr nz, .loop
	ld a, [wDoubleTypeEntry + 1]
	ld b, a
	ld a, [wDoubleDefendingType]
	cp b
	jr nz, .loop
	ld a, [wDoubleTypeEntry + 2]
	and a
	jr z, .store
	cp NOT_VERY_EFFECTIVE
	jr z, .half
	cp SUPER_EFFECTIVE
	ret nz
	ld a, [wDoubleDamage]
	add a
	jr nc, .store
	ld a, $ff
	jr .store
.half
	ld a, [wDoubleDamage]
	srl a
	jr nz, .store
	inc a
.store
	ld [wDoubleDamage], a
	ret
