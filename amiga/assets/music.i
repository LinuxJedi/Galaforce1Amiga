; Written by tools/mkmusic.py

MOD_PATTERNS	equ	25
MOD_SAMPLES	equ	26684		; offset of the sample data

; Where each tune starts in the module's order list
SONG_THEME	equ	0
SONG_GAME	equ	14
SONG_START	equ	24
SONG_LOST	equ	25
SONG_OVER	equ	26
SONG_ZONE16	equ	27

; Sound effects: offset in sfx.bin, words, period, volume
SFXTABLE	macro
	dc.l	0
	dc.w	1125,236,40	; fire
	dc.l	2250
	dc.w	2340,394,58	; blast
	dc.l	6930
	dc.w	6460,467,64	; ship blast
	dc.l	19850
	dc.w	638,236,34	; hit
	dc.l	21126
	dc.w	1430,322,14	; bomb
	dc.l	23986
	dc.w	4750,355,52	; extra life
	dc.l	33486
	dc.w	3200,443,26	; last life
	dc.l	39886
	dc.w	605,322,44	; beep
	dc.l	41096
	dc.w	6000,443,40	; warp
	endm
SFX_FIRE	equ	0
SFX_BLAST	equ	1
SFX_SHIP_BLAST	equ	2
SFX_HIT	equ	3
SFX_BOMB	equ	4
SFX_EXTRA_LIFE	equ	5
SFX_LAST_LIFE	equ	6
SFX_BEEP	equ	7
SFX_WARP	equ	8
