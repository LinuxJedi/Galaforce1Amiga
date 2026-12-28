; Text, flags, lives and the title. From CHARP.asm, FLAGS.asm and TITLE.asm.

; Characters: 0-9, then A-Z from 10
CHAR_J		equ	19
CHAR_K		equ	20
CHAR_Q		equ	26
CHAR_S		equ	28
CHAR_SPACE	equ	38

; Print string a0, or rub it out again. Trashes d0-d1/a0-a1.
prnstr:	movem.l	d2-d4/a2,-(sp)
	move.l	a0,a2
	move.w	(a2)+,d3		; BBC address
	moveq	#0,d4
	move.b	(a2)+,d4		; length
	move.b	(a2)+,d2		; colour
	bra.s	.next
.nxtchr	move.w	d3,d0
	move.b	(a2)+,d1
	bsr	plot_char
	add.w	#24,d3
.next	dbf	d4,.nxtchr
	movem.l	(sp)+,d2-d4/a2
	rts

; ---------------------------------------------------------------------------
; My spare ships, bottom right.

liveson:
	movem.l	d2-d4/a2,-(sp)
	moveq	#0,d0
	move.b	lives(a5),d0
	moveq	#0,d4			; a bit for each
	bset	d0,d4
	subq.l	#1,d4
	eor.l	d4,lives_on(a5)
	or.l	#$e0000000,rowstale(a5)
	bsr.s	draw_lives
	movem.l	(sp)+,d2-d4/a2
	rts

; Draw or erase the ships whose bits are set in d4. Trashes d0-d4/a0-a2.
draw_lives:
	tst.b	enhanced(a5)
	bmi.s	.noliveson
	move.w	#$7d63,d3
.liveon0
	lsr.l	#1,d4
	bcs.s	.this
	beq.s	.noliveson
	sub.w	#32,d3
	bra.s	.liveon0
.this
	lea	shipgra(pc),a2
	moveq	#29-1,d2
.liveon1
	move.w	d3,d0
	move.b	(a2)+,d1
	bsr	plot_byte
	addq.w	#1,d3
	dbf	d2,.liveon1
	sub.w	#29+32,d3
	bra.s	.liveon0
.noliveson
	rts

; ---------------------------------------------------------------------------
; Flags for the wave number, bottom left: big ones for ten, then five, then
; one each.

flagson:
	movem.l	d2-d6/a2,-(sp)
	move.b	curwave(a5),d5
	addq.b	#1,d5
	move.b	flags_on(a5),d0
	eor.b	d5,d0			; off if they were on
	move.b	d0,flags_on(a5)
	or.l	#$e0000000,rowstale(a5)
	bsr.s	draw_flags
	movem.l	(sp)+,d2-d6/a2
	rts

; Draw or erase the flags for d5 waves. Trashes d0-d6/a0-a2.
draw_flags:
	tst.b	enhanced(a5)
	bmi	.nomoflags
	move.w	#$7b00,d3		; top half of the first flag
.flag0	tst.b	d5
	beq.s	.nomoflags
	lea	flaggra(pc),a2
	moveq	#10,d0
	cmp.b	d0,d5
	bcc.s	.flago0
	lea	27(a2),a2
	moveq	#5,d0
	cmp.b	d0,d5
	bcc.s	.flago0
	lea	27(a2),a2
	moveq	#1,d0
.flago0	sub.b	d0,d5

	moveq	#31,d4			; flag, top half: three columns
.flago1	move.b	(a2)+,d1
	bsr.s	.top
	cmp.w	#8,d4
	bne.s	.flago1
	moveq	#51,d1
	bsr.s	.bottom
.poleon	moveq	#1,d1
	bsr.s	.topkeep
	moveq	#1,d1
	bsr.s	.bottom
	tst.w	d4
	bpl.s	.poleon
	moveq	#9,d4			; flag, bottom half
	bsr.s	.lower
	moveq	#16,d4
	bsr.s	.lower
	moveq	#17,d4
	bsr.s	.lower
	moveq	#24,d4
	bsr.s	.lower
	add.w	#32,d3
	bra.s	.flag0
.nomoflags
	rts

.top	bsr.s	.topkeep
	subq.w	#1,d4
	rts
.topkeep
	move.w	d3,d0
	add.w	d4,d0
	bra	plot_byte
.lower	move.b	(a2)+,d1
.bottom	move.w	d3,d0
	add.w	#$280,d0
	add.w	d4,d0
	subq.w	#1,d4
	bra	plot_byte

flaggra	dc.b	49,49,49,49,49,34,0,0		; ten
	dc.b	48,49,49,49,48,51,34,0
	dc.b	49,49,49,49,49,51,51
	dc.b	51,51,34,34

	dc.b	0,34,34,34,0,0,0,0		; five
	dc.b	49,49,49,51,49,34,0,0
	dc.b	50,51,50,50,50,51,51
	dc.b	51,34,0,0

	dc.b	0,0,34,0,0,0,0,0		; one
	dc.b	34,51,51,51,34,0,0,0
	dc.b	50,50,50,50,50,51,34
	dc.b	34,0,0,0

shipgra	dc.b	2,63,63,46,8
	dc.b	17,21,30,56,60,60,15,10
	dc.b	0,0,10,40,61,61,14,10
	dc.b	0,0,0,2,42,42,42,8
	even

; ---------------------------------------------------------------------------
; The game's name in letters twice the size.

TITCOL	equ	3

title:	not.b	title_on(a5)
	or.l	#1<<HINT_ROW,rowstale(a5)
	tst.b	enhanced(a5)
	bpl.s	draw_title
	rts
draw_title:
	movem.l	d2-d7/a2-a3,-(sp)
	move.w	#$3a70,d3
	lea	.titnam(pc),a2
.gchr	moveq	#0,d0
	move.b	(a2)+,d0
	bmi.s	.tit6
	move.w	d0,d1
	add.w	d0,d0
	add.w	d0,d0
	add.w	d1,d0
	lea	bbcfont,a3
	add.w	d0,a3
	moveq	#5-1,d7
.tit1	move.b	(a3)+,d4		; a column, top line in bit 0
	moveq	#0,d5
.tit2	lsr.b	#1,d4
	bcc.s	.tit4
	move.w	d3,d6
	add.w	d5,d6
	cmp.w	#8,d5
	bcs.s	.half
	add.w	#$280-8,d6
.half	move.w	d6,d0
	moveq	#TITCOL,d1
	bsr	plot_byte
	move.w	d6,d0
	addq.w	#1,d0
	moveq	#TITCOL,d1
	bsr	plot_byte
.tit4	addq.w	#2,d5
	cmp.w	#16,d5
	bne.s	.tit2
	addq.w	#8,d3
	dbf	d7,.tit1
	addq.w	#8,d3
	bra.s	.gchr
.tit6	movem.l	(sp)+,d2-d7/a2-a3
	rts

.titnam	dc.b	16,10,21,10,15,24,27,12,14,-1	; GALAFORCE
	even

; ---------------------------------------------------------------------------
; Strings: BBC screen address, length, colour, characters

	section	data,data

STRING	macro
	dc.w	\1
	dc.b	\2,\3
	endm

paustxt	STRING	$7fe8,1,6
	dc.b	25
	even
SCRtext	STRING	$3030,3,5
	dc.b	28,12,27
	even
HItext	STRING	$3150,2,5
	dc.b	17,18
	even
entering_wave
	STRING	$5108,16,7
	dc.b	14,23,29,14,27,18,23,16,38	; ENTERING
	dc.b	35,24,23,14,38			; ZONE
wave_text
	dc.b	38,38
	even
gameover
	STRING	$4c58,9,6
	dc.b	16,10,22,14,38,24,31,14,27
	even
pressspace
	STRING	$6760,19,2
	dc.b	25,27,14,28,28,38		; PRESS
	dc.b	28,25,10,12,14,38		; SPACE
	dc.b	24,27,38,15,18,27,14		; OR FIRE
	even
pressspace2
	STRING	$6cf0,7,2
	dc.b	29,24,38,25,21,10,34		; TO PLAY
	even
myname	STRING	$4488,16,6
	dc.b	11,34,38,20,14,31,18,23,38	; BY KEVIN
	dc.b	14,13,32,10,27,13,28		; EDWARDS
	even
letter_S_Q
	STRING	$7fd0,1,1
sound_letter
	dc.b	CHAR_S
	even
letter_K_J
	STRING	$7fb8,1,6
key_joy_letter
	dc.b	CHAR_K
	even
finish1	STRING	$5900,6,9			; these flash
	dc.b	28,10,29,30,27,23		; SATURN
	even
finish2	STRING	$58f0,7,9
	dc.b	11,10,29,29,14,27,34		; BATTERY
	even
finish3	STRING	$5910,5,9
	dc.b	29,30,27,11,24			; TURBO
	even
copyr	STRING	$7678,17,5
	dc.b	28,30,25,14,27,18,24,27,38	; SUPERIOR
	dc.b	28,24,15,29,32,10,27,14		; SOFTWARE
	even
za	STRING	0,1,1				; a letter of a name
zs	dc.b	0
	even
zb	STRING	0,21,1				; a line of the high scores
zt	dcb.b	21,CHAR_SPACE
	even
zc	STRING	$3d00,15,6
	dc.b	14,23,29,14,27,38		; ENTER
	dc.b	34,24,30,27,38			; YOUR
	dc.b	23,10,22,14			; NAME
	even

	section	code,code
