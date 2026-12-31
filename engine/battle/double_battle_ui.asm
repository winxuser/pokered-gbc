; Four 16x16 icons, positioned separately from the single-battle HUD.
; Reuse the uploaded party icon graphics and per-species OBJ palettes.
DoubleBattleLoadIcons:
	ldh a, [rLCDC]
	and LCDC_ON
	push af
	call nz, DisableLCD
	xor a
	ldh [hPartyMonIndex], a
.loop
	ldh a, [hPartyMonIndex]
	call DoubleBattleGetMon
	ld a, [hl] ; dex number, not Gen I's internal species index
	call LoadCustomPartyIcon
	ldh a, [hPartyMonIndex]
	inc a
	ldh [hPartyMonIndex], a
	cp DOUBLE_BATTLER_COUNT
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
	jp DoubleBattleDrawIcons

DoubleBattleDrawIcons:
	xor a
	ld [wDoubleRenderSlot], a
.loop
	ld a, [wDoubleRenderSlot]
	call DoubleBattleIsAlive
	jr z, .hide
	ld a, [wDoubleRenderSlot]
	ld e, a ; palette index
	add a
	add a
	add $28 ; party icon tile range, four tiles per slot
	ld d, a
	ld a, [wDoubleFrameCounter]
	bit 4, a
	jr z, .firstFrame
	ld a, d
	add ICONOFFSET
	ld d, a
.firstFrame
	ld a, e
	swap a ; four OAM entries = 16 bytes per battler
	ld l, a
	ld h, HIGH(wShadowOAM)
	ld b, $48 ; player, screen y=56
	bit 1, e
	jr z, .player
	ld b, $20 ; opponent, screen y=16
.player
	ld c, $28 ; left, screen x=32
	bit 0, e
	jr z, .left
	ld c, $78 ; right, screen x=112
.left
	call .write
	ld a, c
	add 8
	ld c, a
	call .write
	ld a, c
	sub 8
	ld c, a
	ld a, b
	add 8
	ld b, a
	call .write
	ld a, c
	add 8
	ld c, a
	call .write
	jr .next
.hide
	ld a, [wDoubleRenderSlot]
	swap a
	ld l, a
	ld h, HIGH(wShadowOAM)
	ld de, OBJ_SIZE
	ld b, 4
	xor a
.hideLoop
	ld [hl], a
	add hl, de
	dec b
	jr nz, .hideLoop
.next
	ld hl, wDoubleRenderSlot
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .loop
	ret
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

DoubleBattleTickIcons:
	ld hl, wDoubleFrameCounter
	inc [hl]
	ld a, [hl]
	and $0f
	ret nz
	jp DoubleBattleDrawIcons

; Wait for a new button press, animating both frames while waiting.
DoubleBattleWaitInput:
.loop
	call DelayFrame
	call DoubleBattleTickIcons
	call Joypad
	ldh a, [hJoyPressed]
	and PAD_A | PAD_B | PAD_UP | PAD_DOWN | PAD_LEFT | PAD_RIGHT
	jr z, .loop
	ret

DoubleBattleDrawField:
	ld a, 1
	ldh [hAutoBGTransferEnabled], a
	call ClearScreen
	hlcoord 3, 0
	ld de, .title
	call PlaceString
	hlcoord 0, 1
	ld de, DoubleBattleCharmander
	call PlaceString
	hlcoord 11, 1
	ld de, DoubleBattleSquirtle
	call PlaceString
	hlcoord 0, 4
	ld de, wDoubleBattlers + DOUBLE_MON_SIZE * 2 + DOUBLE_MON_HP
	call DoubleBattlePrintHP
	hlcoord 10, 4
	ld de, wDoubleBattlers + DOUBLE_MON_SIZE * 3 + DOUBLE_MON_HP
	call DoubleBattlePrintHP
	hlcoord 0, 6
	ld de, DoubleBattlePikachu
	call PlaceString
	hlcoord 10, 6
	ld de, DoubleBattleBulbasaur
	call PlaceString
	hlcoord 0, 9
	ld de, wDoubleBattlers + DOUBLE_MON_HP
	call DoubleBattlePrintHP
	hlcoord 10, 9
	ld de, wDoubleBattlers + DOUBLE_MON_SIZE + DOUBLE_MON_HP
	call DoubleBattlePrintHP
	jp DoubleBattleDrawIcons
.title
	db "DOUBLE BATTLE@"

DoubleBattlePrintHP:
	ld a, 'H'
	ld [hli], a
	ld a, 'P'
	ld [hli], a
	push de
	lb bc, 2, 3
	call PrintNumber
	ld a, '/'
	ld [hli], a
	pop de
	inc de
	inc de
	lb bc, 2, 3
	jp PrintNumber

DoubleBattleClearPanel:
	hlcoord 0, 11
	lb bc, 7, SCREEN_WIDTH
	jp ClearScreenArea

DoubleBattleChooseMove:
	xor a
	ld [wDoubleChoice], a
.draw
	call DoubleBattleClearPanel
	hlcoord 0, 11
	ld de, .prompt
	call PlaceString
	ld a, [wDoubleActor]
	call DoubleBattleGetName
	hlcoord 10, 11
	call PlaceString
	hlcoord 2, 12
	ld de, DoubleBattleTackle
	call PlaceString
	hlcoord 2, 13
	ld de, DoubleBattleQuickAttack
	call PlaceString
	hlcoord 2, 14
	ld de, DoubleBattleRockSlide
	call PlaceString
	hlcoord 2, 15
	ld de, DoubleBattleEarthquake
	call PlaceString
	hlcoord 0, 17
	ld de, .controls
	call PlaceString
	hlcoord 0, 12
	ld a, [wDoubleChoice]
	ld bc, SCREEN_WIDTH
	call AddNTimes
	ld [hl], '▶'
.input
	call DoubleBattleWaitInput
	bit B_PAD_B, a
	jr nz, .cancel
	bit B_PAD_UP, a
	jr nz, .up
	bit B_PAD_DOWN, a
	jr nz, .down
	bit B_PAD_A, a
	jr z, .input
	ld a, [wDoubleChoice]
	cp DOUBLE_MOVE_ROCK_SLIDE
	jr nc, .spread
	call DoubleBattleChooseTarget
	jr c, .draw ; B returns to move selection
	jr .store
.spread
	ld a, DOUBLE_NO_BATTLER
	ld [wDoubleTarget], a
.store
	ld a, [wDoubleActor]
	call DoubleBattleGetMon
	ld de, DOUBLE_MON_MOVE
	add hl, de
	ld a, [wDoubleChoice]
	ld [hli], a
	ld a, [wDoubleTarget]
	ld [hl], a
	and a
	ret
.up
	ld a, [wDoubleChoice]
	dec a
	and DOUBLE_MOVE_COUNT - 1
	ld [wDoubleChoice], a
	jp .draw
.down
	ld a, [wDoubleChoice]
	inc a
	and DOUBLE_MOVE_COUNT - 1
	ld [wDoubleChoice], a
	jp .draw
.cancel
	scf
	ret
.prompt
	db "MOVE FOR:@"
.controls
	db "A:SELECT  B:QUIT@"

DoubleBattleChooseTarget:
	ld a, 2
	call DoubleBattleIsAlive
	ld a, 2
	jr nz, .initial
	inc a
.initial
	ld [wDoubleTarget], a
.draw
	call DoubleBattleClearPanel
	hlcoord 0, 12
	ld de, .prompt
	call PlaceString
	ld a, [wDoubleTarget]
	call DoubleBattleGetName
	hlcoord 2, 14
	call PlaceString
	hlcoord 0, 17
	ld de, .controls
	call PlaceString
.input
	call DoubleBattleWaitInput
	bit B_PAD_B, a
	jr nz, .cancel
	bit B_PAD_A, a
	jr nz, .confirm
	and PAD_LEFT | PAD_RIGHT
	jr z, .input
	ld a, [wDoubleTarget]
	xor 1
	call DoubleBattleIsAlive
	jr z, .input
	ld a, [wDoubleTarget]
	xor 1
	ld [wDoubleTarget], a
	jp .draw
.confirm
	and a
	ret
.cancel
	scf
	ret
.prompt
	db "CHOOSE A FOE@"
.controls
	db "A:OK  B:BACK@"

DoubleBattleShowAction:
	ld a, [wDoubleActor]
	call DoubleBattleGetName
	hlcoord 0, 12
	call PlaceString
	hlcoord 0, 13
	ld de, .used
	call PlaceString
	ld a, [wDoubleMove]
	call DoubleBattleGetMoveName
	hlcoord 5, 13
	call PlaceString
	hlcoord 0, 17
	ld de, .controls
	call PlaceString
	jp DoubleBattleWaitContinue
.used
	db "USED@"
.controls
	db "A:NEXT  B:QUIT@"

DoubleBattleShowResult:
	ld a, [wDoubleResult]
	ld de, .win
	cp DOUBLE_RESULT_WIN
	jr z, .print
	ld de, .loss
	cp DOUBLE_RESULT_LOSS
	jr z, .print
	ld de, .draw
.print
	hlcoord 2, 12
	call PlaceString
	hlcoord 0, 17
	ld de, .exit
	call PlaceString
	jp DoubleBattleWaitContinue
.win
	db "PLAYER WINS!@"
.loss
	db "FOE WINS!@"
.draw
	db "DRAW!@"
.exit
	db "A/B:EXIT@"

DoubleBattleWaitContinue:
	call DoubleBattleWaitInput
	bit B_PAD_B, a
	jr nz, .cancel
	bit B_PAD_A, a
	jr z, DoubleBattleWaitContinue
	and a
	ret
.cancel
	scf
	ret

DoubleBattleGetName:
	ld hl, DoubleBattleNamePointers
	jr DoubleBattleGetTextPointer
DoubleBattleGetMoveName:
	ld hl, DoubleBattleMovePointers
DoubleBattleGetTextPointer:
	add a
	ld e, a
	ld d, 0
	add hl, de
	ld e, [hl]
	inc hl
	ld d, [hl]
	ret

DoubleBattleNamePointers:
	dw DoubleBattlePikachu, DoubleBattleBulbasaur
	dw DoubleBattleCharmander, DoubleBattleSquirtle
DoubleBattlePikachu: db "PIKACHU@"
DoubleBattleBulbasaur: db "BULBASAUR@"
DoubleBattleCharmander: db "CHARMANDER@"
DoubleBattleSquirtle: db "SQUIRTLE@"

DoubleBattleMovePointers:
	dw DoubleBattleTackle, DoubleBattleQuickAttack
	dw DoubleBattleRockSlide, DoubleBattleEarthquake
DoubleBattleTackle: db "TACKLE@"
DoubleBattleQuickAttack: db "QUICK ATTACK@"
DoubleBattleRockSlide: db "ROCK SLIDE@"
DoubleBattleEarthquake: db "EARTHQUAKE@"
