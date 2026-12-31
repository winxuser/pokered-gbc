; Separate debug-only 2v2 arena. Do not call the single-battle core:
; its player/enemy globals represent only two active monsters.
IF DEF(_DEBUG)
SECTION "Double battle engine", ROMX, BANK[$2f]

DoubleBattleTest::
IF CUSTOM_PARTY_ICONS
	ld a, [wUpdateSpritesEnabled]
	push af
	ldh a, [hPartyMonIndex]
	push af
	ld a, $ff
	ld [wUpdateSpritesEnabled], a
	call ClearSprites
	call ClearScreen
	call LoadFontTilePatterns
	ld b, SET_PAL_GENERIC
	call RunPaletteCommand
	farcall ClearSpritePaletteMap
	call GBPalNormal
	ld hl, wDoubleBattleState
	ld bc, wDoubleBattleStateEnd - wDoubleBattleState
	xor a
	call FillMemory
	ld hl, DoubleBattleTestParty
	ld de, wDoubleBattlers
	ld bc, DOUBLE_MON_SIZE * DOUBLE_BATTLER_COUNT
	call CopyData
	call DoubleBattleLoadIcons
.round
	call DoubleBattleGetResult
	and a
	jp nz, .finished
	call DoubleBattleDrawField
	xor a
	ld [wDoubleActor], a
.choose
	ld a, [wDoubleActor]
	call DoubleBattleIsAlive
	jr z, .nextPlayer
	call DoubleBattleChooseMove
	jp c, .exit
.nextPlayer
	ld hl, wDoubleActor
	inc [hl]
	ld a, [hl]
	cp DOUBLE_SIDE_SIZE
	jr c, .choose
	call DoubleBattleChooseEnemyMoves
	call DoubleBattleResetActions
.resolve
	call DoubleBattleFindNextActor
	cp DOUBLE_NO_BATTLER
	jr z, .round
	ld [wDoubleActor], a
	call DoubleBattleResolveMove
	call DoubleBattleDrawField
	call DoubleBattleShowAction
	jp c, .exit
	call DoubleBattleGetResult
	and a
	jr z, .resolve
.finished
	ld [wDoubleResult], a
	call DoubleBattleDrawField
	call DoubleBattleShowResult
.exit
	call ClearSprites
	call ClearScreen
	pop af
	ldh [hPartyMonIndex], a
	pop af
	ld [wUpdateSpritesEnabled], a
	ret
ELSE
	; Debug menu remains safe if custom icon data is disabled.
	ret
ENDC

IF CUSTOM_PARTY_ICONS
; Fixed test fixture, not the saved player party. HP and Speed are 16-bit.
; Dex, HP, max HP, Speed, move, target, acted.
DoubleBattleTestParty:
	db 25, 0, 90, 0, 90, 0, 90, 0, 2, 0 ; Pikachu
	db 1, 0, 100, 0, 100, 0, 45, 0, 3, 0 ; Bulbasaur
	db 4, 0, 95, 0, 95, 0, 65, 0, 0, 0 ; Charmander
	db 7, 0, 110, 0, 110, 0, 43, 0, 1, 0 ; Squirtle
ASSERT @ - DoubleBattleTestParty == DOUBLE_MON_SIZE * DOUBLE_BATTLER_COUNT

; A = valid battler slot, HL = record. Clobbers A/BC.
DoubleBattleGetMon:
	ld hl, wDoubleBattlers
	ld bc, DOUBLE_MON_SIZE
	jp AddNTimes

; A = slot. NZ if HP > 0. HL points at lower HP byte.
DoubleBattleIsAlive:
	call DoubleBattleGetMon
	inc hl
	ld a, [hli]
	or [hl]
	ret

; A = result code. Check only after a complete action, not each spread hit.
DoubleBattleGetResult:
	ld hl, wDoubleBattlers + DOUBLE_MON_HP
	ld a, [hli]
	or [hl]
	ld hl, wDoubleBattlers + DOUBLE_MON_SIZE + DOUBLE_MON_HP
	or [hl]
	inc hl
	or [hl]
	ld b, a
	ld hl, wDoubleBattlers + 2 * DOUBLE_MON_SIZE + DOUBLE_MON_HP
	ld a, [hli]
	or [hl]
	ld hl, wDoubleBattlers + 3 * DOUBLE_MON_SIZE + DOUBLE_MON_HP
	or [hl]
	inc hl
	or [hl]
	jr nz, .foeAlive
	ld a, b
	and a
	ld a, DOUBLE_RESULT_WIN
	ret nz
	ld a, DOUBLE_RESULT_DRAW
	ret
.foeAlive
	ld a, b
	and a
	ld a, DOUBLE_RESULT_LOSS
	ret z
	xor a
	ret

DoubleBattleResetActions:
	ld hl, wDoubleBattlers + DOUBLE_MON_ACTED
	ld de, DOUBLE_MON_SIZE
	ld b, DOUBLE_BATTLER_COUNT
	xor a
.loop
	ld [hl], a
	add hl, de
	dec b
	jr nz, .loop
	ret

; Test AI: the faster foe uses Quick Attack; the other uses a spread move.
; Targets alternate by slot, and the resolver retargets if a foe faints.
DoubleBattleChooseEnemyMoves:
	ld hl, wDoubleBattlers + 2 * DOUBLE_MON_SIZE + DOUBLE_MON_MOVE
	ld a, DOUBLE_MOVE_QUICK_ATTACK
	ld [hli], a
	xor a
	ld [hl], a
	ld hl, wDoubleBattlers + 3 * DOUBLE_MON_SIZE + DOUBLE_MON_MOVE
	ld a, DOUBLE_MOVE_ROCK_SLIDE
	ld [hli], a
	ld a, 1
	ld [hl], a
	ret

; Select next living, unacted battler by move priority, then 16-bit Speed.
; A lower slot wins an exact tie for reproducible debug tests.
DoubleBattleFindNextActor:
	ld a, DOUBLE_NO_BATTLER
	ld [wDoubleBest], a
	xor a
	ld [wDoubleScan], a
.scan
	ld a, [wDoubleScan]
	call DoubleBattleIsAlive
	jr z, .next
	ld a, [wDoubleScan]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_ACTED
	add hl, de
	ld a, [hl]
	and a
	jr nz, .next
	dec hl
	dec hl ; selected move
	ld e, [hl]
	ld d, 0
	ld hl, DoubleBattleMovePriorities
	add hl, de
	ld a, [hl]
	ld [wDoubleCandidatePriority], a
	ld a, [wDoubleBest]
	cp DOUBLE_NO_BATTLER
	jr z, .choose
	ld a, [wDoubleBestPriority]
	ld hl, wDoubleCandidatePriority
	cp [hl]
	jr c, .choose
	jr nz, .next
	ld a, [wDoubleScan]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_SPEED
	add hl, de
	ld a, [wDoubleBestSpeed]
	cp [hl]
	jr c, .choose
	jr nz, .next
	inc hl
	ld a, [wDoubleBestSpeed + 1]
	cp [hl]
	jr nc, .next
.choose
	ld a, [wDoubleScan]
	ld [wDoubleBest], a
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_SPEED
	add hl, de
	ld a, [hli]
	ld [wDoubleBestSpeed], a
	ld a, [hl]
	ld [wDoubleBestSpeed + 1], a
	ld a, [wDoubleCandidatePriority]
	ld [wDoubleBestPriority], a
.next
	ld hl, wDoubleScan
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .scan
	ld a, [wDoubleBest]
	ret

DoubleBattleMovePriorities:
	db 0, 1, 0, 0
; Temporary fixed test damage. The final engine must replace these with
; the actual move data, damage calculation, type chart, accuracy and PP.
DoubleBattleMoveDamage:
	db 24, 16, 28, 36

DoubleBattleResolveMove:
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVE
	add hl, de
	ld a, [hli]
	ld [wDoubleMove], a
	ld a, [hli]
	ld [wDoubleTarget], a
	ld [hl], 1 ; acted, even if target has already fainted
	ld a, [wDoubleMove]
	ld e, a
	ld d, 0
	ld hl, DoubleBattleMoveDamage
	add hl, de
	ld a, [hl]
	ld [wDoubleDamage], a
	ld a, [wDoubleMove]
	cp DOUBLE_MOVE_ROCK_SLIDE
	jr nc, .spread
	; Single target must be an opponent. If fainted, try its partner.
	ld a, [wDoubleActor]
	xor DOUBLE_SIDE_SIZE
	and DOUBLE_SIDE_SIZE
	ld b, a ; opposing side base
	ld a, [wDoubleTarget]
	and 1
	or b
	ld [wDoubleScan], a
	call DoubleBattleIsAlive
	jr nz, .hitSingle
	ld a, [wDoubleScan]
	xor 1
	ld [wDoubleScan], a
	call DoubleBattleIsAlive
	ret z
.hitSingle
	jp DoubleBattleApplyDamage
.spread
	xor a
	ld [wDoubleHitCount], a
	ld [wDoubleScan], a
.count
	call DoubleBattleTargetEligible
	jr z, .nextCount
	ld hl, wDoubleHitCount
	inc [hl]
.nextCount
	ld hl, wDoubleScan
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .count
	ld a, [wDoubleHitCount]
	and a
	ret z
	cp 2
	jr c, .fullDamage
	; Gen IV-like 75% spread damage when multiple targets are present.
	ld a, [wDoubleDamage]
	ld b, a
	srl a
	srl a
	ld c, a
	ld a, b
	sub c
	ld [wDoubleDamage], a
.fullDamage
	xor a
	ld [wDoubleScan], a
.hitLoop
	call DoubleBattleTargetEligible
	call nz, DoubleBattleApplyDamage
	ld hl, wDoubleScan
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .hitLoop
	ret

; Rock Slide targets both foes; Earthquake targets all other battlers.
; NZ iff the candidate is eligible and still alive.
DoubleBattleTargetEligible:
	ld a, [wDoubleActor]
	ld b, a
	ld a, [wDoubleScan]
	cp b
	jr z, .no
	ld a, [wDoubleMove]
	cp DOUBLE_MOVE_EARTHQUAKE
	jr z, .alive
	ld a, [wDoubleScan]
	xor b
	and DOUBLE_SIDE_SIZE
	jr z, .no
.alive
	ld a, [wDoubleScan]
	jp DoubleBattleIsAlive
.no
	xor a
	ret

; HP subtraction is saturating and uses big-endian words as in party data.
DoubleBattleApplyDamage:
	ld a, [wDoubleScan]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_HP + 1
	add hl, de
	ld a, [wDoubleDamage]
	ld b, a
	ld a, [hl]
	sub b
	ld [hld], a
	ld a, [hl]
	sbc 0
	ld [hl], a
	ret nc
	xor a
	ld [hli], a
	ld [hl], a
	ret

INCLUDE "engine/battle/double_battle_ui.asm"
ENDC
ENDC
