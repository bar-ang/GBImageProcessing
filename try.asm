INCLUDE "hardware.inc"

SECTION "Header", ROM0[$100]

	jp EntryPoint

	ds $150 - @, 0 ; Make room for the header

EntryPoint:
	; Shut down audio circuitry
	ld a, 0
	ld [rNR52], a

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

	ld a, 0x40
	ld [wInt], a
Process:
	ld a, [wInt]
	ldh [rLYC], a
	ldh a, [rSTAT]
	set 6, a
	ldh [rSTAT], a


	ld a, [rLCDC]
	ld b, a
	.wait_int:
	ldh a, [rSTAT]
	bit 2, a
	jp z, .wait_int

	ld a, b
	xor a, $10
	ld [rLCDC], a

	ld a, e
	add a, 0x8
	cp a, 144
	jp c, .cont
	sub a, 144

	.cont:
	ld e, a


	jp Process

SECTION "Counter", WRAM0
	wInt: db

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

