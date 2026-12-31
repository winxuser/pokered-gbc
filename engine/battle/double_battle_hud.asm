; Four individual HUDs on the 20x18 screen. The field occupies rows 0-9,
; row 10 divides it from commands. The original party icons stay on the
; same sprite coordinates, while names/levels/HP are background tiles.

DoubleBattleInitHUDPalettes:
	; Generic palette command already initialized slots 0/1 and a static
	; palette map. Give the four HP gauges shared green/yellow/red slots.
	lb de, PAL_GREENBAR, DOUBLE_HP_PALETTE_GREEN
	farcall LoadSGBPalette
	lb de, PAL_YELLOWBAR, DOUBLE_HP_PALETTE_YELLOW
	farcall LoadSGBPalette
	lb de, PAL_REDBAR, DOUBLE_HP_PALETTE_RED
	farcall LoadSGBPalette
	ld a, 2
	ldh [rWBK], a
	ld a, 1
	ld [W2_ForceBGPUpdate], a
	xor a
	ldh [rWBK], a
	ret

DoubleBattleDrawField:
	ld a, 1
	ldh [hAutoBGTransferEnabled], a
	call ClearScreen
	xor a
	ld [wDoubleRenderSlot], a
.loop
	ld a, [wDoubleRenderSlot]
	call DoubleBattleGetName
	push de
	ld a, [wDoubleRenderSlot]
	call DoubleBattleNameCoord
	pop de
	call PlaceString
	ld a, [wDoubleRenderSlot]
	call DoubleBattleNameCoord
	ld bc, SCREEN_WIDTH
	add hl, bc
	ld a, 'L'
	ld [hli], a
	ld a, '0' + DOUBLE_TEST_LEVEL / 10
	ld [hli], a
	ld a, '0' + DOUBLE_TEST_LEVEL % 10
	ld [hli], a
	push hl
	ld a, [wDoubleRenderSlot]
	call DoubleBattleGetMon
	inc hl
	ld d, h
	ld e, l
	pop hl
	call DoubleBattlePrintHPValues
	ld a, [wDoubleRenderSlot]
	call DoubleBattleDrawGauge
	ld a, [wDoubleRenderSlot]
	call DoubleBattleIsAlive
	jr nz, .next
	; With no icon, use the sprite's row to indicate the fainted state.
	ld a, [wDoubleRenderSlot]
	call DoubleBattleNameCoord
	ld bc, 2 * SCREEN_WIDTH + 3
	add hl, bc
	ld de, .fainted
	call PlaceString
.next
	ld hl, wDoubleRenderSlot
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .loop
	hlcoord 0, 10
	ld b, SCREEN_WIDTH
	ld a, '─'
.divider
	ld [hli], a
	dec b
	jr nz, .divider
	jp DoubleBattleDrawIcons
.fainted
	db "FNT@"

; A = active slot, HL = left edge of its name row.
DoubleBattleNameCoord:
	add a
	ld e, a
	ld d, 0
	ld hl, .coords
	add hl, de
	ld a, [hli]
	ld h, [hl]
	ld l, a
	ret
.coords
	dw wTileMap + 5 * SCREEN_WIDTH, wTileMap + 5 * SCREEN_WIDTH + 10
	dw wTileMap, wTileMap + 10

; A = active slot. Marker is two rows down, to the left of the icon.
DoubleBattleMarkerCoord:
	call DoubleBattleNameCoord
	ld bc, 2 * SCREEN_WIDTH + 1
	add hl, bc
	ret

DoubleBattleClearMarkers:
	hlcoord 1, 2
	ld [hl], ' '
	hlcoord 11, 2
	ld [hl], ' '
	hlcoord 1, 7
	ld [hl], ' '
	hlcoord 11, 7
	ld [hl], ' '
	ret

; Active battler uses a filled pointer, selected target an open pointer.
DoubleBattleMarkActor:
	call DoubleBattleClearMarkers
	ld a, [wDoubleActor]
	call DoubleBattleMarkerCoord
	ld [hl], '▶'
	ret

DoubleBattleMarkTarget:
	call DoubleBattleMarkActor
	ld a, [wDoubleTarget]
	call DoubleBattleMarkerCoord
	ld [hl], '▷'
	ret

; A = spread move descriptor. Preview exactly the same living targets
; that the resolver will use (opponents only, or every other battler).
DoubleBattleMarkSpread:
	ld [wDoubleMove], a
	call DoubleBattleMarkActor
	xor a
	ld [wDoubleScan], a
.loop
	call DoubleBattleTargetEligible
	jr z, .next
	ld a, [wDoubleScan]
	call DoubleBattleMarkerCoord
	ld [hl], '▷'
.next
	ld hl, wDoubleScan
	inc [hl]
	ld a, [hl]
	cp DOUBLE_BATTLER_COUNT
	jr c, .loop
	ret

DoubleBattlePrintHP:
	ld a, 'H'
	ld [hli], a
	ld a, 'P'
	ld [hli], a
DoubleBattlePrintHPValues:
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

; A = active slot. Return A = floor(40 * HP / maxHP), clamped to 40.
; A living mon always displays at least one pixel. 24-bit numerator and
; 16-bit divisor avoid overflow even for the largest possible HP word.
DoubleBattleHPGaugePixels:
	call DoubleBattleGetMon
	inc hl
	ld a, [hli]
	ld b, a
	ld a, [hli]
	ld c, a
	ld a, [hli]
	ld d, a
	ld e, [hl]
	ld a, b
	or c
	ret z
	ld a, d
	or e
	ret z
	ld a, b
	cp d
	jr c, .calculate
	jr nz, .full
	ld a, c
	cp e
	jr nc, .full
.calculate
	push de
	ld hl, 0
	ld d, DOUBLE_HP_BAR_PIXELS
	xor a
.multiply
	add hl, bc
	adc 0
	dec d
	jr nz, .multiply
	pop de
	ld c, a
	ld b, 0
.divide
	ld a, l
	sub e
	ld l, a
	ld a, h
	sbc d
	ld h, a
	ld a, c
	sbc 0
	jr c, .done
	ld c, a
	inc b
	jr .divide
.done
	ld a, b
	and a
	ret nz
	inc a
	ret
.full
	ld a, DOUBLE_HP_BAR_PIXELS
	ret

; A = filled pixels. Choose independent GBC palette using visible gauge
; thresholds: > half green, > one fifth yellow, otherwise red.
DoubleBattleGaugePalette:
	cp DOUBLE_HP_BAR_PIXELS / 2 + 1
	jr nc, .green
	cp DOUBLE_HP_BAR_PIXELS / 5 + 1
	jr nc, .yellow
	ld a, DOUBLE_HP_PALETTE_RED
	ret
.green
	ld a, DOUBLE_HP_PALETTE_GREEN
	ret
.yellow
	ld a, DOUBLE_HP_PALETTE_YELLOW
	ret

; A = slot, draw a five-tile (40-pixel) gauge. Use the game's already
; loaded HP tile patterns, but don't touch its global wHPBarType.
DoubleBattleDrawGauge:
	push af
	call DoubleBattleHPGaugePixels
	push af
	call DoubleBattleGaugePalette
	ld c, a
	pop af
	ld b, a
	pop af
	push bc
	call DoubleBattleNameCoord
	ld bc, 4 * SCREEN_WIDTH + 1
	add hl, bc
	pop bc
	push hl
	push bc
	ld a, $71 ; HP
	ld [hli], a
	ld a, $62 ; left cap
	ld [hli], a
	ld c, DOUBLE_HP_BAR_TILES
.tiles
	ld a, b
	cp 8
	jr c, .partial
	sub 8
	ld b, a
	ld a, $6b ; full segment
	jr .write
.partial
	add $63 ; empty / fractional segment 0..7
	ld b, 0
.write
	ld [hli], a
	dec c
	jr nz, .tiles
	ld [hl], $6d ; right cap
	pop bc
	pop hl

	; HL is the gauge's start within wTileMap. Translate to its position
	; in the existing 20x18 static colour map in WRAM bank 2.
	ld de, W2_TilesetPaletteMap - wTileMap
	add hl, de
	ld a, 2
	ldh [rWBK], a
	ld a, c
	ld b, DOUBLE_HP_BAR_TILES + 3
.paletteLoop
	ld [hli], a
	dec b
	jr nz, .paletteLoop
	ld a, 3
	ld [W2_StaticPaletteMapChanged], a
	xor a
	ldh [rWBK], a
	ret
