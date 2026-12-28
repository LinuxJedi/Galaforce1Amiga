; Wave, formation and flight path data.
; Converted from WAVE.asm, PATT.asm, PATDAT.asm and VECTORS.asm.

; ---------------------------------------------------------------------------
; Waves: alien slots in use, then the formations to launch in order.
; $ff ends the wave.

wave0:	dc.b	10,0,2,43,1,11,10,$ff
wave1:	dc.b	8,6,7,6,7,4,$ff
wave2:	dc.b	10,5,8,9,13,14,$ff
wave3:	dc.b	8,10,11,23,24,2,3,45,$ff
wave4:	dc.b	10,16,17,18,15,5,27,$ff
wave5:	dc.b	10,6,7,6,7,12,19,20,$ff
wave6:	dc.b	8,10,11,10,11,2,3,$ff
wave7:	dc.b	8,13,14,21,22,23,24,45,$ff
wave8:	dc.b	10,4,4,0,1,5,17,18,$ff
wave9:	dc.b	7,8,9,12,44,2,$ff
wave10:	dc.b	8,25,26,15,16,29,$ff
wave11:	dc.b	10,27,28,12,37,38,28,45,$ff
wave12:	dc.b	10,29,30,8,9,31,32,$ff
wave13:	dc.b	8,33,34,15,16,25,26,$ff
wave14:	dc.b	8,23,24,35,36,21,22,$ff
wave15:	dc.b	8,39,40,3,10,11,41,42,45,$ff

; ---------------------------------------------------------------------------
; Formations: number of launchers, then for each launcher
;	start x, start y, delay, count, x step, y step, sprite, flight path
; A start x of 78 or 79 means a random column in the left or right part of
; the screen. MIRROR flips the flight path left to right.

MIRROR	equ	$80

patt0:	dc.b	1
	dc.b	0,50,5,20,0,5,12,0
patt1:	dc.b	1
	dc.b	73,50,5,20,0,5,12,MIRROR+0
patt2:	dc.b	1
	dc.b	12,24,4,30,0,0,18,1
patt3:	dc.b	1
	dc.b	62,24,4,30,0,0,18,MIRROR+1
patt4:	dc.b	2
	dc.b	0,255,20,2,8,-24,20,2
	dc.b	74,255,20,2,-8,-24,20,MIRROR+2
patt5:	dc.b	1
	dc.b	6,40,50,4,0,16,24,4
patt6:	dc.b	2
	dc.b	0,231,8,10,0,0,24,5
	dc.b	7,231,8,10,0,0,20,5
patt7:	dc.b	2
	dc.b	73,231,8,10,0,0,24,MIRROR+5
	dc.b	66,231,8,10,0,0,20,MIRROR+5
patt8:	dc.b	1
	dc.b	36,32,6,15,0,0,20,6
patt9:	dc.b	1
	dc.b	38,32,6,15,0,0,20,MIRROR+6
patt10:	dc.b	1
	dc.b	0,32,5,8,0,0,16,7
patt11:	dc.b	1
	dc.b	73,32,5,8,0,0,16,MIRROR+7
patt12:	dc.b	2
	dc.b	33,32,6,12,0,0,30,8
	dc.b	41,32,6,12,0,0,30,MIRROR+8
patt13:	dc.b	1
	dc.b	0,130,6,16,0,0,12,9
patt14:	dc.b	1
	dc.b	74,130,6,16,0,0,12,MIRROR+9
patt15:	dc.b	1
	dc.b	0,210,5,12,0,0,18,10
patt16:	dc.b	1
	dc.b	74,210,5,12,0,0,18,MIRROR+10
patt17:	dc.b	1
	dc.b	0,32,7,12,0,0,14,11
patt18:	dc.b	1
	dc.b	74,32,7,12,0,0,14,MIRROR+11
patt19:	dc.b	1
	dc.b	48,32,5,10,0,0,16,13
patt20:	dc.b	1
	dc.b	27,32,5,10,0,0,16,MIRROR+13
patt21:	dc.b	1
	dc.b	0,32,5,8,0,0,20,14
patt22:	dc.b	1
	dc.b	74,32,5,8,0,0,20,MIRROR+14
patt23:	dc.b	1
	dc.b	2,255,3,20,0,0,20,15
patt24:	dc.b	1
	dc.b	72,255,3,20,0,0,20,MIRROR+15
patt25:	dc.b	1
	dc.b	6,255,3,16,0,0,16,16
patt26:	dc.b	1
	dc.b	69,255,3,16,0,0,16,MIRROR+16
patt27:	dc.b	1
	dc.b	0,32,4,14,0,0,18,17
patt28:	dc.b	1
	dc.b	74,32,4,14,0,0,18,MIRROR+17
patt29:	dc.b	1
	dc.b	0,32,2,21,3,0,20,18
patt30:	dc.b	1
	dc.b	74,32,2,21,-3,0,20,MIRROR+18
patt31:	dc.b	1
	dc.b	73,32,4,12,0,0,32,19
patt32:	dc.b	1
	dc.b	1,32,4,12,0,0,32,MIRROR+19
patt33:	dc.b	1
	dc.b	78,32,8,20,0,0,18,20
patt34:	dc.b	1
	dc.b	79,32,8,20,0,0,18,MIRROR+20
patt35:	dc.b	1
	dc.b	74,32,4,14,0,0,34,21
patt36:	dc.b	1
	dc.b	0,32,4,14,0,0,34,MIRROR+21
patt37:	dc.b	1
	dc.b	2,32,4,18,0,0,16,22
patt38:	dc.b	1
	dc.b	72,32,4,18,0,0,16,MIRROR+22
patt39:	dc.b	1
	dc.b	78,32,5,12,0,0,20,23
patt40:	dc.b	1
	dc.b	79,32,5,12,0,0,20,MIRROR+23
patt41:	dc.b	1
	dc.b	0,32,4,19,2,0,12,24
patt42:	dc.b	1
	dc.b	74,32,4,19,-2,0,12,MIRROR+24
patt43:	dc.b	2
	dc.b	78,32,16,20,0,0,16,25
	dc.b	79,32,14,20,0,0,16,MIRROR+25
patt44:	dc.b	2
	dc.b	78,32,8,20,0,0,18,26
	dc.b	79,32,8,20,0,0,18,MIRROR+26
patt45:	dc.b	3
	dc.b	0,40,1,1,0,0,22,29
	dc.b	0,72,4,16,0,0,26,27
	dc.b	0,96,4,15,0,0,28,28

; ---------------------------------------------------------------------------
; Flight paths. FLY steps,direction moves the alien; the rest are commands.
; Directions index addrelx/addrely; $40 and up hovers.

P_LOOP	equ	0		; offset		restart the path from offset
P_PATH	equ	2		; path		switch to another path
P_SPAWN	equ	4		; path		launch a new alien from here
P_DIE	equ	6		;		explode
P_BOMB	equ	8		;		drop a bomb, one time in four
P_FOR	equ	10		; count		start a counted loop
P_NEXT	equ	12		;		end of the counted loop
P_JUMP	equ	14		;		reappear at the left hand edge

FLY	macro
	dc.b	$80+\1,\2
	endm

patdat0:
	FLY	6,9
	FLY	3,12
	dc.b	P_FOR,1
	FLY	6,13
	FLY	6,12
	dc.b	P_NEXT
	FLY	3,13
	dc.b	P_DIE
patdat1:
	FLY	23,13
	FLY	20,11
	FLY	24,12
	dc.b	P_DIE
patdat2:
	FLY	8,12
	FLY	8,15
	FLY	8,12
	dc.b	P_FOR,100
	FLY	4,1
	dc.b	P_SPAWN,3
	FLY	4,3
	dc.b	P_NEXT
	dc.b	P_DIE
patdat3:
	FLY	8,9
	FLY	3,10
	FLY	8,11
	FLY	3,10
	dc.b	P_LOOP,0
patdat4:
	dc.b	P_FOR,2
	FLY	7,9
	dc.b	P_SPAWN,12
	dc.b	P_NEXT
	FLY	7,9
	FLY	7,11
	dc.b	P_FOR,2
	dc.b	P_SPAWN,12
	FLY	7,11
	dc.b	P_NEXT
	dc.b	P_LOOP,0
patdat5:
	FLY	13,12
	FLY	8,0
	FLY	4,3
	FLY	8,6
	FLY	8,5
	FLY	13,20
	dc.b	P_DIE
patdat6:
	FLY	4,18
	FLY	5,9
	FLY	6,18
	FLY	8,9
	FLY	5,18
	FLY	6,9
	dc.b	P_DIE
patdat7:
	FLY	19,13
	FLY	8,9
	FLY	2,4
	FLY	7,7
	FLY	6,15
	FLY	7,23
	dc.b	P_DIE
patdat8:
	FLY	8,10
	FLY	4,21
	FLY	6,10
	FLY	4,5
	FLY	2,1
	FLY	4,4
	FLY	8,12
	FLY	4,8
	FLY	11,15
	dc.b	P_DIE
patdat9:
	FLY	5,9
	FLY	5,12
	FLY	5,8
	FLY	5,7
	FLY	5,3
	FLY	7,6
	FLY	6,2
	FLY	14,13
	FLY	9,17
	FLY	10,13
	dc.b	P_DIE
patdat10:
	FLY	3,20
	FLY	3,24
	FLY	4,16
	FLY	4,8
	FLY	4,4
	FLY	4,1
	FLY	2,9
	FLY	8,5
	FLY	10,13
	FLY	7,21
	FLY	5,10
	dc.b	P_DIE
patdat11:
	FLY	6,13
	FLY	4,5
	FLY	5,9
	FLY	6,52
	FLY	9,9
	FLY	9,49
	FLY	4,10
	FLY	4,14
	FLY	5,54
	FLY	7,11
	FLY	19,51
	dc.b	P_DIE
patdat12:
	FLY	8,6
	FLY	5,1
	FLY	15,5
	FLY	15,6
	FLY	8,5
	FLY	5,3
	dc.b	P_LOOP,0
patdat13:
	FLY	8,14
	FLY	5,54
	FLY	5,11
	FLY	4,51
	FLY	5,8
	FLY	5,52
	FLY	3,9
	FLY	7,13
	FLY	5,21
	FLY	7,29
	dc.b	P_DIE
patdat14:
	dc.b	P_FOR,1
	FLY	12,13
	FLY	3,49
	FLY	2,9
	FLY	2,52
	FLY	1,11
	FLY	2,48
	FLY	1,8
	FLY	2,55
	FLY	2,15
	FLY	3,11
	FLY	2,54
	FLY	1,14
	FLY	2,50
	FLY	2,53
	dc.b	P_NEXT
	FLY	7,13
	dc.b	P_DIE
patdat15:
	FLY	7,16
	FLY	5,48
	FLY	3,12
	FLY	5,52
	FLY	6,17
	FLY	5,49
	FLY	3,13
	FLY	5,53
	FLY	8,18
	dc.b	P_DIE
patdat16:
	FLY	13,48
	FLY	2,52
	FLY	2,9
	FLY	2,49
	FLY	2,13
	FLY	2,53
	FLY	2,10
	FLY	2,50
	FLY	2,14
	FLY	2,54
	FLY	2,11
	FLY	2,51
	FLY	2,15
	FLY	2,55
	FLY	2,8
	FLY	2,48
	FLY	2,12
	FLY	2,52
	FLY	2,9
	FLY	2,49
	FLY	14,53
	dc.b	P_DIE
patdat17:
	FLY	13,21
	FLY	3,49
	FLY	4,9
	FLY	5,12
	FLY	4,8
	FLY	3,15
	FLY	3,23
	FLY	4,15
	FLY	3,11
	FLY	4,14
	FLY	3,22
	FLY	3,14
	FLY	4,10
	FLY	5,13
	FLY	4,9
	FLY	3,52
	FLY	13,20
	FLY	2,8
	dc.b	P_DIE
patdat18:
	FLY	6,13
	FLY	6,14
	dc.b	P_LOOP,0
patdat19:
	dc.b	P_FOR,3
	FLY	3,18
	FLY	1,50
	dc.b	P_NEXT
	FLY	5,54
	FLY	4,11
	FLY	22,$40
	dc.b	P_FOR,1
	FLY	5,15
	FLY	4,8
	FLY	4,12
	FLY	3,52
	FLY	3,9
	FLY	3,13
	FLY	3,10
	FLY	3,14
	FLY	4,54
	FLY	8,11
	dc.b	P_NEXT
	FLY	3,15
	FLY	4,55
	FLY	12,8
	dc.b	P_DIE
patdat20:
	FLY	12,10
	dc.b	P_FOR,3
	FLY	1,$40
	dc.b	P_BOMB
	FLY	1,$40
	dc.b	P_NEXT
	FLY	9,20
	dc.b	P_DIE
patdat21:
	FLY	20,14
	FLY	4,54
	FLY	5,11
	FLY	3,15
	FLY	3,55
	FLY	4,8
	FLY	2,48
	FLY	4,12
	FLY	2,52
	FLY	12,9
	FLY	4,49
	FLY	3,13
	FLY	3,53
	FLY	3,10
	FLY	3,50
	FLY	4,14
	FLY	3,54
	FLY	6,19
	FLY	4,51
	FLY	6,19
	dc.b	P_DIE
patdat22:
	FLY	7,18
	FLY	5,53
	FLY	3,13
	FLY	5,49
	FLY	6,17
	FLY	5,52
	FLY	3,12
	FLY	5,48
	FLY	8,16
	dc.b	P_DIE
patdat23:
	FLY	29,5
	FLY	6,9
	FLY	29,6
	FLY	6,11
	dc.b	P_LOOP,0
patdat24:
	FLY	2,10
	FLY	3,13
	FLY	13,49
	FLY	3,13
	FLY	2,10
	FLY	3,14
	FLY	13,54
	FLY	3,14
	dc.b	P_LOOP,0
patdat25:
	FLY	16,2
	FLY	3,9
	FLY	32,2
	FLY	13,48
	dc.b	P_DIE
patdat26:
	FLY	37,5
	FLY	16,6
	FLY	4,1
	FLY	16,4
	FLY	40,7
	dc.b	P_DIE
patdat27:
	FLY	36,9
	FLY	3,10
	FLY	36,11
patdat28:
	FLY	3,10
	FLY	36,9
	FLY	3,10
	FLY	36,11
	dc.b	P_JUMP
	dc.b	P_PATH,27
patdat29:
	FLY	69,1
	FLY	69,3
	dc.b	P_LOOP,0
	even

vecwav:
	dc.l	wave0,wave1,wave2,wave3,wave4,wave5,wave6,wave7
	dc.l	wave8,wave9,wave10,wave11,wave12,wave13,wave14,wave15
vecpat:
	dc.l	patt0,patt1,patt2,patt3,patt4,patt5,patt6,patt7
	dc.l	patt8,patt9,patt10,patt11,patt12,patt13,patt14,patt15
	dc.l	patt16,patt17,patt18,patt19,patt20,patt21,patt22,patt23
	dc.l	patt24,patt25,patt26,patt27,patt28,patt29,patt30,patt31
	dc.l	patt32,patt33,patt34,patt35,patt36,patt37,patt38,patt39
	dc.l	patt40,patt41,patt42,patt43,patt44,patt45
vecpatd:
	dc.l	patdat0,patdat1,patdat2,patdat3,patdat4,patdat5,patdat6,patdat7
	dc.l	patdat8,patdat9,patdat10,patdat11,patdat12,patdat13,patdat14,patdat15
	dc.l	patdat16,patdat17,patdat18,patdat19,patdat20,patdat21,patdat22,patdat23
	dc.l	patdat24,patdat25,patdat26,patdat27,patdat28,patdat29
