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
	call LoadTextBoxTilePatterns
	call LoadHpBarAndStatusTilePatterns
	call DoubleBattleLoadArenaTiles
	ld b, SET_PAL_GENERIC
	call RunPaletteCommand
	farcall ClearSpritePaletteMap
	call GBPalNormal
	call DoubleBattleInitHUDPalettes
	ld hl, wDoubleBattleState
	ld bc, wDoubleBattleStateEnd - wDoubleBattleState
	xor a
	call FillMemory
	call DoubleBattleInitRoster
	call DoubleBattleInitPP
	call DoubleBattleLoadIcons
.round
	call DoubleBattleGetResult
	and a
	jp nz, .finished
	; Replacements enter between rounds, never in the middle of an attack.
	call DoubleBattleReplaceFaintedInteractive
	jp c, .exit
	and a
	jr z, .ready
	call DoubleBattleShowReplacement
	jp c, .exit
.ready
	call DoubleBattleClearChoices
	call DoubleBattleDrawField
	xor a
	ld [wDoubleActor], a
.choose
	ld a, [wDoubleActor]
	call DoubleBattleIsAlive
	jr z, .nextPlayer
	call DoubleBattleChooseAction
	jr nc, .nextPlayer
	; B on the second battler returns to the first choice if still alive.
	ld a, [wDoubleActor]
	and a
	jp z, .exit
	xor a
	call DoubleBattleIsAlive
	jp z, .exit
	xor a
	ld [wDoubleActor], a
	jr .choose
.nextPlayer
	ld hl, wDoubleActor
	inc [hl]
	ld a, [hl]
	cp DOUBLE_SIDE_SIZE
	jr c, .choose
	call DoubleBattleChooseEnemyMoves
	ld hl, wDoubleRound
	inc [hl]
	call DoubleBattleResetActions
.resolve
	call DoubleBattleFindNextActor
	cp DOUBLE_NO_BATTLER
	jr z, .round
	ld [wDoubleActor], a
	call DoubleBattleSnapshotGauges
	call DoubleBattleResolveMove
	ld a, [wDoubleMove]
	cp DOUBLE_ACTION_SWITCH
	jr nz, .animate
	call DoubleBattleLoadIcons
	jr .drawAction
.animate
	call DoubleBattlePrepareGaugeAnimation
.drawAction
	call DoubleBattleDrawField
	call DoubleBattleAnimateGauges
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
INCLUDE "engine/battle/double_battle_data.asm"

; Copy PP from the existing ROM move table into each test mon's own slots.
DoubleBattleInitPP:
	xor a
	ld [wDoubleInitSlot], a
.mon
	xor a
	ld [wDoubleInitMove], a
.move
	ld a, [wDoubleInitSlot]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVES
	add hl, de
	ld a, [wDoubleInitMove]
	ld e, a
	ld d, 0
	add hl, de
	ld a, [hl]
	call DoubleBattleReadMove
	ld a, [wDoubleInitSlot]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_PP
	add hl, de
	ld a, [wDoubleInitMove]
	ld e, a
	ld d, 0
	add hl, de
	ld a, [wDoubleMoveData + 5]
	ld [hl], a
	ld a, [wDoubleInitSlot]
	cp DOUBLE_BATTLER_COUNT
	call nc, DoubleBattleWriteReserve
	ld hl, wDoubleInitMove
	inc [hl]
	ld a, [hl]
	cp DOUBLE_MOVE_COUNT
	jr c, .move
	ld hl, wDoubleInitSlot
	inc [hl]
	ld a, [hl]
	cp DOUBLE_ROSTER_COUNT
	jr c, .mon
	ret

; A = descriptor index. Read the canonical move record from the ROM.
DoubleBattleReadMove:
	ld hl, DoubleBattleMoveIds
	ld e, a
	ld d, 0
	add hl, de
	ld a, [hl]
	dec a
	ld hl, Moves
	ld bc, 6
	call AddNTimes
	ld de, wDoubleMoveData
	ld bc, 6
	ld a, BANK(Moves)
	jp FarCopyData

; A = move slot, wDoubleActor = battler. Returns HL at current PP.
DoubleBattleGetPP:
	push af
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_PP
	add hl, de
	pop af
	ld e, a
	ld d, 0
	add hl, de
	ret

; A = move slot, returns descriptor index.
DoubleBattleGetSelectedMove:
	push af
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVES
	add hl, de
	pop af
	ld e, a
	ld d, 0
	add hl, de
	ld a, [hl]
	ret

; A = slot. Record selected move and intended target. $ff = no PP, Struggle.
DoubleBattleStoreChoice:
	ld [wDoubleChoice], a
	cp DOUBLE_NO_BATTLER
	ld a, DOUBLE_MOVE_STRUGGLE
	jr z, .store
	ld a, [wDoubleChoice]
	call DoubleBattleGetSelectedMove
.store
	push af
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVE_SLOT
	add hl, de
	ld a, [wDoubleChoice]
	ld [hl], a
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVE
	add hl, de
	pop af
	ld [hli], a
	ld a, [wDoubleTarget]
	ld [hl], a
	ret

; A = first usable slot, or $ff when all four PP pools are depleted.
DoubleBattleFirstUsableMove:
	xor a
.loop
	push af
	call DoubleBattleGetPP
	ld a, [hl]
	and a
	pop bc
	ld a, b
	ret nz
	inc a
	cp DOUBLE_MOVE_COUNT
	jr c, .loop
	ld a, DOUBLE_NO_BATTLER
	ret

; A = roster slot, HL = active record or staged reserve record.
; A/BC/DE may be clobbered. Reserve writes must explicitly flush the buffer.
DoubleBattleGetMon:
	cp DOUBLE_BATTLER_COUNT
	jp nc, DoubleBattleReadReserve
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
	xor a
	call DoubleBattleSideHasLiving
	push af
	ld a, 2
	call DoubleBattleSideHasLiving
	pop bc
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

; A = first active slot (0 or 2). NZ if any of its six roster mons live.
DoubleBattleSideHasLiving:
	push af
	call DoubleBattleIsAlive
	pop bc
	ret nz
	ld a, b
	inc a
	push af
	call DoubleBattleIsAlive
	pop bc
	ret nz
	ld a, b
	call DoubleBattleReserveSlot
.loop
	push af
	call DoubleBattleIsAlive
	pop bc
	ret nz
	ld a, b
	add 2
	cp DOUBLE_ROSTER_COUNT
	jr c, .loop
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

; Deterministic rotating test AI: exercise all four individual move slots.
DoubleBattleChooseEnemyMoves:
	ld a, 2
	ld [wDoubleActor], a
	; Exercise voluntary enemy switching every fourth round, if the
	; left active foe is low on HP and a reserve is available.
	call DoubleBattleEnemyShouldSwitch
	jr nz, .leftAttack
	call DoubleBattleFindReserve
	jr z, .leftAttack
	call DoubleBattleQueueSwitch
	jr nc, .right
.leftAttack
	xor a
	ld [wDoubleTarget], a
	call DoubleBattleChooseRotatingMove
	call DoubleBattleStoreChoice
.right
	ld a, 3
	ld [wDoubleActor], a
	ld a, 1
	ld [wDoubleTarget], a
	call DoubleBattleChooseRotatingMove
	jp DoubleBattleStoreChoice

DoubleBattleChooseRotatingMove:
	ld a, [wDoubleRound]
	and DOUBLE_MOVE_COUNT - 1
	push af
	call DoubleBattleGetPP
	ld a, [hl]
	and a
	pop bc
	ld a, b
	ret nz
	jp DoubleBattleFirstUsableMove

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
	db 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
	db 2 ; voluntary switch precedes all existing attacks
ASSERT @ - DoubleBattleMovePriorities == DOUBLE_ACTION_COUNT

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
	cp DOUBLE_ACTION_SWITCH
	jr nz, .attack
	xor a
	ld [wDoubleMissCount], a
	ld a, [wDoubleTarget]
	call DoubleBattleSwapReserve
	ret nc
	ld a, 1
	ld [wDoubleMissCount], a
	ret
.attack
	; Spend PP only when the chosen battler actually gets its turn.
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVE_SLOT
	add hl, de
	ld a, [hl]
	cp DOUBLE_NO_BATTLER
	jr z, .readMove
	call DoubleBattleGetPP
	ld a, [hl]
	and a
	jr z, .noPP
	dec [hl]
	jr .readMove
.noPP
	ld a, DOUBLE_MOVE_STRUGGLE
	ld [wDoubleMove], a
.readMove
	ld a, [wDoubleMove]
	call DoubleBattleReadMove
	ld a, [wDoubleMoveData + 2]
	ld [wDoublePower], a
	ld a, [wDoubleMoveData + 3]
	ld [wDoubleMoveType], a
	xor a
	ld [wDoubleHitCount], a
	ld [wDoubleMissCount], a
	ld a, [wDoubleMove]
	cp DOUBLE_MOVE_ROCK_SLIDE
	jr z, .spread
	cp DOUBLE_MOVE_EARTHQUAKE
	jr z, .spread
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
	; Accuracy is rolled separately for every living target. Swift and
	; Struggle bypass the accuracy roll; 100% moves never miss here.
	ld a, [wDoubleMove]
	cp DOUBLE_MOVE_SWIFT
	jr z, .hit
	cp DOUBLE_MOVE_STRUGGLE
	jr z, .hit
	ld a, [wDoubleMoveData + 4]
	cp $ff
	jr z, .hit
	call Random
	ld hl, wDoubleMoveData + 4
	cp [hl]
	jr c, .hit
	ld hl, wDoubleMissCount
	inc [hl]
	ret
.hit
	call DoubleBattleCalculateDamage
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

INCLUDE "engine/battle/double_battle_roster.asm"
INCLUDE "engine/battle/double_battle_switch.asm"
INCLUDE "engine/battle/double_battle_damage.asm"
INCLUDE "engine/battle/double_battle_ui.asm"
ENDC
ENDC
