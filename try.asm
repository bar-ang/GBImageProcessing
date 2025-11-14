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

	ld hl, $8000
	ld de, Tile1
	ld bc, Tile1End - Tile1
	.load_tile1:
		ld a, [de]
		ld [hli], a
		inc de
		dec bc
		ld a, b
		or a, c
		jp nz, .load_tile1

	
	ld hl, $9000
	ld de, Tile2
	ld bc, Tile2End - Tile2
	.load_tile2:
		ld a, [de]
		ld [hli], a
		inc de
		dec bc
		ld a, b
		or a, c
		jp nz, .load_tile2



	; makeing tilemap
	ld hl, $9800
	ld bc, $400
	.make_tilemap:
		ld a, 0
		ld [hli], a
		dec bc
		ld a, b
		or c
		jp nz, .make_tilemap
	

	; Turn the LCD on
	ld a, LCDCF_ON | LCDCF_BGON
	ld [rLCDC], a

	; During the first (blank) frame, initialize display registers
	ld a, %00011011
	ld [rBGP], a

Process:
	; ld a, [frame]
	; inc a
	; ld [frame], a

	ld a, [rLY]
	ld [wLY], a

	and a, 0xF
	cp a, 0
	jp nz, .wait_next_LY

	
	ld a, [rLCDC]
	xor a, $10
	ld [rLCDC], a

	.wait_next_LY:
		ld a, [wLY]
		ld b, a
		ld a, [rLY]
		cp a, b
		jp z, .wait_next_LY
	
	jp Process

SECTION "Counter", WRAM0
	frame: db
	wLY: db

SECTION "Tiles", ROM0

Tile1:
	dw `00003000
	dw `00003000
	dw `00003000
	dw `00003000
	dw `33333333
	dw `00003000
	dw `00003000
	dw `00003000
Tile1End:

Tile2:
	dw `03333330
	dw `30333303
	dw `33033033
	dw `33300333
	dw `33300333
	dw `33033033
	dw `30333303
	dw `03333330
Tile2End:

;SECTION "Tilemap", ROM0

