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
	ld a, [wDoublePartyView]
	and a
	jp nz, DoubleBattleDrawPartyIcons
	xor a
	ld [wDoubleRenderSlot], a
.loop
	ld a, [wDoubleRenderSlot]
	call DoubleBattleDisplayAlive
	jr z, .hide
	ld a, [wDoubleRenderSlot]
	ld e, a
	ld b, $38 ; player left: screen y=40
	ld c, $18 ; screen x=16
	bit 1, e
	jr z, .player
	ld b, $10 ; foe left: screen y=0
	ld c, $70 ; screen x=104
.player
	bit 0, e
	jr z, .draw
	ld a, b
	add $10
	ld b, a
	ld a, c
	add $20
	ld c, a
.draw
	call DoubleBattleDrawIconAt
	jr .next
.hide
	ld a, [wDoubleRenderSlot]
	call DoubleBattleHideIcon
.next
	ld hl, wDoubleRenderSlot
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .loop
	ret

; E = graphics/palette slot, B/C = hardware Y/X coordinate.
DoubleBattleDrawIconAt:
	ld a, e
	add a
	add a
	add $28
	ld d, a
	ld a, [wDoubleFrameCounter]
	bit 4, a
	jr z, .firstFrame
	ld a, d
	add ICONOFFSET
	ld d, a
.firstFrame
	ld a, e
	swap a
	ld l, a
	ld h, HIGH(wShadowOAM)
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

DoubleBattleHideIcon:
	swap a
	ld l, a
	ld h, HIGH(wShadowOAM)
	ld de, OBJ_SIZE
	ld b, 4
	xor a
.loop
	ld [hl], a
	add hl, de
	dec b
	jr nz, .loop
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

INCLUDE "engine/battle/double_battle_hud.asm"

DoubleBattleClearPanel:
	hlcoord 0, 11
	lb bc, 7, SCREEN_WIDTH
	call ClearScreenArea
	jp DoubleBattleClearPanelPalettes

; Original arena command panel, distinct from the single-battle menu.
; Fight opens the four-move list; Switch queues the displayed reserve.
DoubleBattleChooseAction:
	xor a
	ld [wDoubleChoice], a
.draw
	call DoubleBattleClearPanel
	call DoubleBattleMarkActor
	ld a, [wDoubleActor]
	call DoubleBattleGetName
	hlcoord 0, 11
	call PlaceString
	hlcoord 11, 11
	ld de, .turn
	call PlaceString
	ld a, [wDoubleRound]
	inc a
	jr nz, .turnNumber
	dec a
.turnNumber
	ld [wDoubleMenuSlot], a
	ld de, wDoubleMenuSlot
	hlcoord 16, 11
	lb bc, 1, 3
	call PrintNumber
	hlcoord 2, 12
	ld de, .fight
	call PlaceString
	hlcoord 12, 12
	ld de, .switch
	call PlaceString
	hlcoord 0, 12
	ld a, [wDoubleChoice]
	ld bc, 10
	call AddNTimes
	ld [hl], '▶'
	ld a, 7
	ld b, 10
	call DoubleBattleColorSceneSpan
	call DoubleBattleCanSwitch
	ld de, .unavailable
	jr z, .status
	ld de, .available
.status
	hlcoord 0, 15
	call PlaceString
.input
	call DoubleBattleWaitInput
	bit B_PAD_B, a
	jr nz, .cancel
	bit B_PAD_A, a
	jr nz, .confirm
	and PAD_UP | PAD_DOWN | PAD_LEFT | PAD_RIGHT
	jr z, .input
	ld a, [wDoubleChoice]
	xor 1
	ld [wDoubleChoice], a
	jp .draw
.confirm
	ld a, [wDoubleChoice]
	and a
	jr nz, .chooseSwitch
	call DoubleBattleChooseMove
	jp c, DoubleBattleChooseAction
	and a
	ret
.chooseSwitch
	call DoubleBattleCanSwitch
	jr z, .input
	call DoubleBattleChooseReserve
	jp c, DoubleBattleChooseAction
	call DoubleBattleQueueSwitch
	jr c, .input
	and a
	ret
.cancel
	scf
	ret
.turn
	db "TURN@"
.fight
	db "FIGHT@"
.switch
	db "POKéMON@"
.available
	db "CHOOSE A RESERVE@"
.unavailable
	db "NO RESERVES READY@"

INCLUDE "engine/battle/double_battle_party_ui.asm"

DoubleBattleChooseMove:
	call DoubleBattleMarkActor
	call DoubleBattleFirstUsableMove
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
	ld a, [wDoubleChoice]
	cp DOUBLE_NO_BATTLER
	jr nz, .moves
	hlcoord 0, 12
	ld de, .struggle
	call PlaceString
	hlcoord 0, 12
	ld a, 7
	ld b, SCREEN_WIDTH
	call DoubleBattleColorSceneSpan
	call DoubleBattleDrawMoveDetails
	jr .input
.moves
	xor a
	ld [wDoubleMenuSlot], a
.drawMove
	ld a, [wDoubleMenuSlot]
	call DoubleBattleGetSelectedMove
	ld hl, DoubleBattleCompactMovePointers
	call DoubleBattleGetTextPointer
	push de
	ld a, [wDoubleMenuSlot]
	call DoubleBattleMoveGridCoord
	inc hl
	pop de
	call PlaceString
	ld hl, wDoubleMenuSlot
	inc [hl]
	ld a, [hl]
	cp DOUBLE_MOVE_COUNT
	jr c, .drawMove
	ld a, [wDoubleChoice]
	call DoubleBattleMoveGridCoord
	ld [hl], '▶'
	ld a, 7
	ld b, 10
	call DoubleBattleColorSceneSpan
	call DoubleBattleDrawMoveDetails
.input
	call DoubleBattleWaitInput
	bit B_PAD_B, a
	jr nz, .cancel
	bit B_PAD_UP, a
	jr nz, .vertical
	bit B_PAD_DOWN, a
	jr nz, .vertical
	ld b, a
	and PAD_LEFT | PAD_RIGHT
	jr nz, .horizontal
	bit B_PAD_A, b
	jr z, .input
	ld a, [wDoubleChoice]
	cp DOUBLE_NO_BATTLER
	jr z, .target
	call DoubleBattleGetPP
	ld a, [hl]
	and a
	jr z, .input
	ld a, [wDoubleChoice]
	call DoubleBattleGetSelectedMove
	cp DOUBLE_MOVE_ROCK_SLIDE
	jr z, .spread
	cp DOUBLE_MOVE_EARTHQUAKE
	jr z, .spread
.target
	call DoubleBattleChooseTarget
	jp c, .draw
	jr .store
.spread
	call DoubleBattleConfirmSpread
	jp c, .draw
	ld a, DOUBLE_NO_BATTLER
	ld [wDoubleTarget], a
.store
	ld a, [wDoubleChoice]
	call DoubleBattleStoreChoice
	and a
	ret
.vertical
	ld a, 2
	jr .navigate
.horizontal
	ld a, 1
.navigate
	ld b, a
	ld a, [wDoubleChoice]
	cp DOUBLE_NO_BATTLER
	jr z, .input
	xor b
	ld [wDoubleChoice], a
	jp .draw
.cancel
	scf
	ret
.prompt
	db "MOVE FOR:@"
.struggle
	db "▶ STRUGGLE@"

; A = move slot, HL = cursor position in the two-column grid.
DoubleBattleMoveGridCoord:
	ld hl, .coords
	call DoubleBattleGetTextPointer
	ld h, d
	ld l, e
	ret
.coords
	dw wTileMap + 12 * SCREEN_WIDTH, wTileMap + 12 * SCREEN_WIDTH + 10
	dw wTileMap + 14 * SCREEN_WIDTH, wTileMap + 14 * SCREEN_WIDTH + 10

; Full name, current/max PP, type and power below the compact grid.
DoubleBattleDrawMoveDetails:
	ld a, [wDoubleChoice]
	cp DOUBLE_NO_BATTLER
	ld a, DOUBLE_MOVE_STRUGGLE
	jr z, .read
	ld a, [wDoubleChoice]
	call DoubleBattleGetSelectedMove
.read
	push af
	push af
	call DoubleBattleGetMoveName
	hlcoord 0, 15
	call PlaceString
	pop af
	call DoubleBattleReadMove
	hlcoord 13, 15
	ld de, .pp
	call PlaceString
	ld a, [wDoubleChoice]
	cp DOUBLE_NO_BATTLER
	jr z, .noPP
	call DoubleBattleGetPP
	ld d, h
	ld e, l
	hlcoord 15, 15
	lb bc, 1, 2
	call PrintNumber
	ld a, '/'
	ld [hli], a
	ld de, wDoubleMoveData + 5
	lb bc, 1, 2
	call PrintNumber
	jr .type
.noPP
	hlcoord 15, 15
	ld de, .unlimited
	call PlaceString
.type
	ld a, [wDoubleMoveData + 3]
	call DoubleBattleGetTypeLabel
	hlcoord 0, 16
	call PlaceString
	hlcoord 10, 16
	ld de, .power
	call PlaceString
	hlcoord 14, 16
	ld de, wDoubleMoveData + 2
	lb bc, 1, 3
	call PrintNumber
	pop af
	ld de, .singleTarget
	cp DOUBLE_MOVE_ROCK_SLIDE
	jr nz, .checkAll
	ld de, .bothFoes
	jr .targetLabel
.checkAll
	cp DOUBLE_MOVE_EARTHQUAKE
	jr nz, .targetLabel
	ld de, .allOthers
.targetLabel
	hlcoord 0, 17
	jp PlaceString
.singleTarget
	db "TARGET: ONE FOE@"
.bothFoes
	db "TARGET: BOTH FOES@"
.allOthers
	db "TARGET: ALL OTHERS@"
.pp
	db "PP@"
.unlimited
	db "--/--@"
.power
	db "PWR@"

DoubleBattleCompactMovePointers:
	dw .tackle, .quick, .rock, .quake, .thunder, .vine, .ember, .water
	dw .swift, .body, .razor, .bubble, .scratch, .struggle, .gust
.tackle: db "TACKLE@"
.quick: db "QUICK ATK@"
.rock: db "ROCKSLIDE@"
.quake: db "QUAKE@"
.thunder: db "THNDRBOLT@"
.vine: db "VINE WHIP@"
.ember: db "EMBER@"
.water: db "WATER GUN@"
.swift: db "SWIFT@"
.body: db "BODY SLAM@"
.razor: db "RAZR LEAF@"
.bubble: db "BUBBLE BM@"
.scratch: db "SCRATCH@"
.struggle: db "STRUGGLE@"
.gust: db "GUST@"

DoubleBattleGetTypeLabel:
	ld b, a
	ld hl, .types
.loop
	ld a, [hli]
	cp $ff
	jr z, .unknown
	cp b
	jr z, .found
	inc hl
	inc hl
	jr .loop
.found
	ld e, [hl]
	inc hl
	ld d, [hl]
	ret
.unknown
	ld de, .other
	ret
.types
	db NORMAL
	dw .normal
	db GROUND
	dw .ground
	db ROCK
	dw .rock
	db FIRE
	dw .fire
	db WATER
	dw .water
	db GRASS
	dw .grass
	db ELECTRIC
	dw .electric
	db $ff
.normal: db "NORMAL@"
.ground: db "GROUND@"
.rock: db "ROCK@"
.fire: db "FIRE@"
.water: db "WATER@"
.grass: db "GRASS@"
.electric: db "ELECTRIC@"
.other: db "OTHER@"

; A = spread move descriptor. Show all affected slots before committing.
DoubleBattleConfirmSpread:
	push af
	call DoubleBattleClearPanel
	pop af
	call DoubleBattleMarkSpread
	hlcoord 0, 12
	ld de, .foes
	ld a, [wDoubleMove]
	cp DOUBLE_MOVE_EARTHQUAKE
	jr nz, .prompt
	ld de, .others
.prompt
	call PlaceString
.input
	call DoubleBattleWaitInput
	bit B_PAD_B, a
	jr nz, .cancel
	bit B_PAD_A, a
	jr z, .input
	call DoubleBattleMarkActor
	and a
	ret
.cancel
	call DoubleBattleMarkActor
	scf
	ret
.foes
	db "TARGETS BOTH FOES@"
.others
	db "TARGETS ALL OTHERS@"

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
	call DoubleBattleMarkTarget
	hlcoord 0, 12
	ld de, .prompt
	call PlaceString
	ld a, [wDoubleTarget]
	call DoubleBattleGetName
	hlcoord 2, 14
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
	call DoubleBattleMarkActor
	and a
	ret
.cancel
	call DoubleBattleMarkActor
	scf
	ret
.prompt
	db "CHOOSE A FOE@"

DoubleBattleShowAction:
	call DoubleBattleMarkActor
	ld a, [wDoubleActor]
	call DoubleBattleGetName
	hlcoord 0, 12
	call PlaceString
	ld a, [wDoubleMove]
	cp DOUBLE_ACTION_SWITCH
	jr nz, .attack
	hlcoord 0, 13
	ld de, .entered
	ld a, [wDoubleMissCount]
	and a
	jr z, .switchMessage
	ld de, .switchFailed
.switchMessage
	call PlaceString
	jr .continue
.attack
	hlcoord 0, 13
	ld de, .used
	call PlaceString
	ld a, [wDoubleMove]
	call DoubleBattleGetMoveName
	hlcoord 5, 13
	call PlaceString
	ld a, [wDoubleMissCount]
	and a
	jr z, .continue
	hlcoord 0, 15
	ld de, .miss
	call PlaceString
.continue
	jp DoubleBattleWaitContinue
.entered
	db "ENTERED BATTLE!@"
.switchFailed
	db "SWITCH FAILED!@"
.miss
	db "A TARGET WAS MISSED!@"
.used
	db "USED@"

DoubleBattleShowReplacement:
	hlcoord 0, 12
	ld de, .message
	call PlaceString
	jp DoubleBattleWaitContinue
.message
	db "RESERVES SENT OUT!@"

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
	jp DoubleBattleWaitContinue
.win
	db "PLAYER WINS!@"
.loss
	db "FOE WINS!@"
.draw
	db "DRAW!@"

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

; Resolve names by species, not active slot: records move when switching.
DoubleBattleGetName:
	call DoubleBattleGetMon
	ld b, [hl]
	ld hl, DoubleBattleNamePointers
.loop
	ld a, [hli]
	and a
	jr z, .unknown
	cp b
	jr z, .match
	inc hl
	inc hl
	jr .loop
.match
	ld e, [hl]
	inc hl
	ld d, [hl]
	ret
.unknown
	ld de, .unknownName
	ret
.unknownName
	db "UNKNOWN@"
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
	db 25
	dw .pikachu
	db 1
	dw .bulbasaur
	db 4
	dw .charmander
	db 7
	dw .squirtle
	db 74
	dw .geodude
	db 16
	dw .pidgey
	db 39
	dw .jigglypuff
	db 27
	dw .sandshrew
	db 43
	dw .oddish
	db 37
	dw .vulpix
	db 72
	dw .tentacool
	db 19
	dw .rattata
	db 0
.pikachu: db "PIKACHU@"
.bulbasaur: db "BULBASAUR@"
.charmander: db "CHARMANDER@"
.squirtle: db "SQUIRTLE@"
.geodude: db "GEODUDE@"
.pidgey: db "PIDGEY@"
.jigglypuff: db "JIGGLYPUFF@"
.sandshrew: db "SANDSHREW@"
.oddish: db "ODDISH@"
.vulpix: db "VULPIX@"
.tentacool: db "TENTACOOL@"
.rattata: db "RATTATA@"

DoubleBattleMovePointers:
	dw DoubleBattleTackle, DoubleBattleQuickAttack
	dw DoubleBattleRockSlide, DoubleBattleEarthquake
	dw .thunderbolt, .vineWhip, .ember, .waterGun
	dw .swift, .bodySlam, .razorLeaf, .bubblebeam, .scratch, .struggle, .gust
.thunderbolt: db "THUNDERBOLT@"
.vineWhip: db "VINE WHIP@"
.ember: db "EMBER@"
.waterGun: db "WATER GUN@"
.swift: db "SWIFT@"
.bodySlam: db "BODY SLAM@"
.razorLeaf: db "RAZOR LEAF@"
.bubblebeam: db "BUBBLEBEAM@"
.scratch: db "SCRATCH@"
.struggle: db "STRUGGLE@"
.gust: db "GUST@"
DoubleBattleTackle: db "TACKLE@"
DoubleBattleQuickAttack: db "QUICK ATTACK@"
DoubleBattleRockSlide: db "ROCK SLIDE@"
DoubleBattleEarthquake: db "EARTHQUAKE@"
