; Four individual HUDs on the 20x18 screen. The field occupies rows 0-9,
; row 10 divides it from commands. The diagonal field has foe panels
; at upper left, foe icons at upper right, player icons at lower left,
; and player panels at lower right.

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
	ld hl, DoubleBattlePlatformPalettes
	ld de, W2_BgPaletteData + 5 * 8
	ld b, 24
.copy
	ld a, [hli]
	ld [de], a
	inc de
	dec b
	jr nz, .copy
	ld a, 1
	ld [W2_ForceBGPUpdate], a
	xor a
	ldh [rWBK], a
	ret

DoubleBattleDrawField:
	ld a, 1
	ldh [hAutoBGTransferEnabled], a
	call ClearScreen
	call DoubleBattleClearHUDPaletteMap
	xor a
	ld [wDoubleRenderSlot], a
.loop
	ld a, [wDoubleRenderSlot]
	call DoubleBattleDrawPlatform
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
	call DoubleBattleDisplayAlive
	jr nz, .next
	; With no icon, use the sprite's row to indicate the fainted state.
	ld a, [wDoubleRenderSlot]
	call DoubleBattleMarkerCoord
	inc hl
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
	dw wTileMap + 4 * SCREEN_WIDTH + 10, wTileMap + 7 * SCREEN_WIDTH + 10
	dw wTileMap, wTileMap + 3 * SCREEN_WIDTH

; A = active slot. Marker sits immediately to the left of its sprite.
DoubleBattleMarkerCoord:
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
	dw wTileMap + 5 * SCREEN_WIDTH + 1, wTileMap + 7 * SCREEN_WIDTH + 5
	dw wTileMap + 12, wTileMap + 2 * SCREEN_WIDTH + 16

DoubleBattleClearMarkers:
	hlcoord 12, 0
	ld [hl], ' '
	hlcoord 16, 2
	ld [hl], ' '
	hlcoord 1, 5
	ld [hl], ' '
	hlcoord 5, 7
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
	call DoubleBattleNameCoord
	ld bc, 2 * SCREEN_WIDTH + 1
	add hl, bc
	pop af
	push af
	ld a, [wDoubleGaugeAnimating]
	and a
	jr z, .actual
	pop af
	push hl
	call DoubleBattleOldGaugeValue
	pop hl
	jr DoubleBattleDrawGaugePixelsAt
.actual
	pop af
; A = roster slot, HL = arbitrary tilemap destination (field or party).
DoubleBattleDrawGaugeAt:
	push hl
	call DoubleBattleHPGaugePixels
	pop hl
; A = visible pixel count, HL = gauge position.
DoubleBattleDrawGaugePixelsAt:
	push hl
	push af
	call DoubleBattleGaugePalette
	ld c, a
	pop af
	ld b, a
	pop hl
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

; Reset static palette regions when moving between the field and team view.
DoubleBattleClearHUDPaletteMap:
	ld a, 2
	ldh [rWBK], a
	ld hl, W2_TilesetPaletteMap
	ld bc, 20 * 18
	ld d, 0
.loop
	ld a, d
	ld [hli], a
	dec bc
	ld a, b
	or c
	jr nz, .loop
	ld a, 3
	ld [W2_StaticPaletteMapChanged], a
	xor a
	ldh [rWBK], a
	ret

; A custom 32x8 background platform, in four signed BG tiles (50-53).
; The graphic is drawn directly in 2bpp, not taken from another game.
DoubleBattleLoadArenaTiles:
	ldh a, [rLCDC]
	and LCDC_ON
	push af
	call nz, DisableLCD
	xor a
	ldh [rVBK], a
	ld hl, DoubleBattleArenaTiles
	ld de, $9500
	ld bc, DoubleBattleArenaTilesEnd - DoubleBattleArenaTiles
	call CopyData
	pop af
	call nz, EnableLCD
	ret

; A = active slot. A four-tile oval runs under the icon's feet.
DoubleBattleDrawPlatform:
	ld b, a
	call DoubleBattleMarkerCoord
	ld de, SCREEN_WIDTH
	add hl, de
	push hl
	ld a, $50
	ld c, 4
.tiles
	ld [hli], a
	inc a
	dec c
	jr nz, .tiles
	pop hl
	ld de, W2_TilesetPaletteMap - wTileMap
	add hl, de
	ld a, 6 ; player blue-gray
	bit 1, b
	jr z, .palette
	dec a ; foe muted green
.palette
	ld c, a
	ld a, 2
	ldh [rWBK], a
	ld a, c
	ld b, 4
.attributes
	ld [hli], a
	dec b
	jr nz, .attributes
	xor a
	ldh [rWBK], a
	ret

DoubleBattlePlatformPalettes:
	; RGB555: white, muted pale, darker edge and dark accent.
	dw $7fff, $6f7a, $570f, $2d49
	dw $7fff, $7b59, $5e93, $350b
	; Selected command/card: pale blue background and dark text.
	dw $7b9c, $66d7, $45ce, $0c63

DoubleBattleArenaTiles:
	; Four 8x8 tiles, left-to-right. Colour 1 for fill, 2 for outline.
	db $00,$00, $00,$00, $00,$00, $00,$00, $00,$03, $0f,$10, $0f,$00, $00,$03
	db $00,$00, $00,$00, $00,$00, $00,$00, $00,$ff, $ff,$00, $ff,$00, $00,$ff
	db $00,$00, $00,$00, $00,$00, $00,$00, $00,$ff, $ff,$00, $ff,$00, $00,$ff
	db $00,$00, $00,$00, $00,$00, $00,$00, $00,$c0, $f0,$08, $f0,$00, $00,$c0
DoubleBattleArenaTilesEnd:
ASSERT DoubleBattleArenaTilesEnd - DoubleBattleArenaTiles == 4 * 16


; A = palette, HL = tilemap position, B = horizontal span.
; Only bank 2 is touched; callers always enter/leave bank 1.
DoubleBattleColorSceneSpan:
	ld c, a
	ld de, W2_TilesetPaletteMap - wTileMap
	add hl, de
	ld a, 2
	ldh [rWBK], a
	ld a, c
.loop
	ld [hli], a
	dec b
	jr nz, .loop
	ld a, 3
	ld [W2_StaticPaletteMapChanged], a
	xor a
	ldh [rWBK], a
	ret

; Clear the complete command panel's palette regions independently of
; its tiles. Moving from a highlighted action to a list never leaks colour.
DoubleBattleClearPanelPalettes:
	hlcoord 0, 11
	ld b, 7 * SCREEN_WIDTH
	xor a
	jp DoubleBattleColorSceneSpan


INCLUDE "engine/battle/double_battle_hud_anim.asm"
