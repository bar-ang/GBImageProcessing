INCLUDE "hardware.inc"
INCLUDE "io.asm"

SECTION "Header", ROM0[$100]

	jp EntryPoint

	ds $150 - @, 0 ; Make room for the header

EntryPoint:
	; Shut down audio circuitry
	ld a, 0
	ld [rNR52], a

	ld a, 0
	ld [frame], a

	call InitKeys

	; Do not turn the LCD off outside of VBlank
WaitVBlank:
	ld a, [rLY]
	cp 144
	jp c, WaitVBlank

	; Turn the LCD off
	ld a, 0
	ld [rLCDC], a

	; Copy the tile data
	ld de, Tiles
	ld hl, $8800
	ld bc, TilesEnd - Tiles
CopyTiles:
	ld a, [de]
	ld [hli], a
	inc de
	dec bc
	ld a, b
	or a, c
	jp nz, CopyTiles

	; Copy the tilemap
	ld de, Tilemap
	ld hl, $9800
	ld bc, TilemapEnd - Tilemap
CopyTilemap:
	ld a, [de]
	ld [hli], a
	inc de
	dec bc
	ld a, b
	or a, c
	jp nz, CopyTilemap

	; Turn the LCD on
	ld a, LCDCF_ON | LCDCF_BGON
	ld [rLCDC], a

	; During the first (blank) frame, initialize display registers
	ld a, %00011011
	ld [rBGP], a

Process:
	ld a, [rLY]
	cp 144
	jp c, Process ; rLY < 0, VBlank still not finish

	ld a, [frame]
	inc a
	ld [frame], a
	

	ld a, [frame]
	and a, 0xF
	cp a, 0
	jp nz, Process

	call UpdateKeys

	ld a, [wCurKeys]
	and a, PADF_LEFT
	jp z, .after_left

	ld a, [rSCX]
	dec a
	ld [rSCX], a
	.after_left:
	
	ld a, [wCurKeys]
	and a, PADF_RIGHT
	jp z, .after_right

	ld a, [rSCX]
	inc a
	ld [rSCX], a

	.after_right:
	
	ld a, [wCurKeys]
	and a, PADF_UP
	jp z, .after_up

	ld a, [rSCY]
	dec a
	ld [rSCY], a

	.after_up:
	
	ld a, [wCurKeys]
	and a, PADF_DOWN
	jp z, .after_down

	ld a, [rSCY]
	inc a
	ld [rSCY], a
	
	.after_down:

	jp Process

SECTION "Counter", WRAM0
	frame: db

SECTION "Tiles", ROM0

Tiles:
        INCBIN "tiles.2bpp"
TilesEnd:

SECTION "Tilemap", ROM0

Tilemap:
	INCBIN "tilemap.2bpp"
TilemapEnd:
