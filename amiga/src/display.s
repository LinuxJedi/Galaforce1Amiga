; The display.
;
; The BBC game draws everything by exclusive-or, straight into a 160x256
; MODE 2 screen. XOR does not care about order, so here a pass of the game
; only notes down what it wants drawn, and wait_pass draws the lot into a
; hidden buffer: first the previous pass's list, which that buffer has not
; seen, then this one's. The picture is the same bit for bit, without the
; flicker.
;
; Each BBC pixel is two lores pixels wide, so a MODE 2 byte is a nibble in
; each bitplane. Planes 0-2 are interleaved. Plane 3 holds the BBC's
; flashing colours; only the message for finishing 16 zones uses them, so it
; is a strip one text row high that the Copper switches in.

SCR_MARGIN	equ	4		; hidden bytes left and right
SCR_WIDTH	equ	40+2*SCR_MARGIN	; bytes per plane per line
SCR_LINE	equ	3*SCR_WIDTH
SCR_LINES	equ	256+16		; hidden lines for sprites that wrap
SCR_SIZE	equ	SCR_LINES*SCR_LINE
SCR_BIAS	equ	128*SCR_LINE	; keeps offsets within a signed word

FLASH_ROW	equ	16		; text row the flashing plane covers
FLASH_LINE	equ	FLASH_ROW*8

PASSRATE_SMOOTH	equ	$100		; one pass per frame, 50 a second
PASSRATE_BBC	equ	$120		; 56.25 a second: the BBC's own speed

; A sprite waiting to be drawn, in the order the blitter wants it
		rsreset
bo_gfx		rs.l	1
bo_dest		rs.w	1		; biased screen offset
bo_con0		rs.w	1
bo_size		rs.w	1
bo_lwm		rs.w	1
bo_amod		rs.w	1
bo_dmod		rs.w	1
bo_SIZEOF	rs.b	0

; A MODE 2 byte waiting to be drawn
		rsreset
by_dest		rs.w	1
by_p0		rs.b	1
by_p1		rs.b	1
by_p2		rs.b	1
		rs.b	1
by_SIZEOF	rs.b	0

MAXBOBS		equ	256
MAXBYTES	equ	128

; The draws made during one pass
		rsreset
op_nbobs	rs.w	1
op_nbytes	rs.w	1
op_bobs		rs.b	MAXBOBS*bo_SIZEOF
op_bytes	rs.b	MAXBYTES*by_SIZEOF
op_SIZEOF	rs.b	0

; ---------------------------------------------------------------------------
; Build the lookup tables and turn the BBC graphics into bitplanes.

init_tables:
	; bytetab: a MODE 2 byte to one nibble per plane. The first 256
	; entries have it in the high half (even columns), the rest in the low.
	lea	bytetab,a0
	moveq	#0,d0			; the byte
.byte	moveq	#4-1,d1
	move.w	d0,d2
.plane	moveq	#0,d3
	btst	#1,d2			; left pixel
	beq.s	.nol
	or.b	#$c0,d3
.nol	btst	#0,d2			; right pixel
	beq.s	.nor
	or.b	#$30,d3
.nor	move.b	d3,(a0)+
	lsr.b	#4,d3
	move.b	d3,1024-1(a0)
	lsr.w	#2,d2
	dbf	d1,.plane
	addq.w	#1,d0
	cmp.w	#256,d0
	bne.s	.byte

	; celltab: character cell to biased screen offset
	lea	celltab,a0
	move.w	#SCR_MARGIN-SCR_BIAS,d0
	moveq	#32-1,d1
.row	move.w	d0,d2
	moveq	#40-1,d3
.cell	move.w	d2,(a0)+
	move.w	d2,(a0)+
	addq.w	#1,d2
	dbf	d3,.cell
	add.w	#8*SCR_LINE,d0
	dbf	d1,.row

	; Sprites: 16 rows of 6 bytes, bottom row first
	lea	bbcgraphics+GFX_TABLE,a0
	lea	sprites+16*12,a1
	moveq	#GFX_IMAGES-1,d7
.image	moveq	#16-1,d6
.line	lea	-12(a1),a1
	moveq	#6-1,d5
	bsr	.convert
	dbf	d6,.line
	lea	2*16*12(a1),a1
	dbf	d7,.image

	; Where each sprite number's image went
	lea	bbcgraphics,a0
	lea	spritetab,a1
	moveq	#GFX_TABLE/2-1,d7
.entry	moveq	#0,d0
	move.b	1(a0),d0
	lsl.w	#8,d0
	move.b	(a0),d0
	addq.l	#2,a0
	sub.w	#GFX_BASE,d0
	add.w	d0,d0			; 96 bytes became 192
	ext.l	d0
	add.l	#sprites,d0
	move.l	d0,(a1)+
	dbf	d7,.entry

	; Bullets and bombs: 8 rows of 2 bytes, top row first
	lea	bulletgfx(pc),a0
	lea	bullets,a1
	moveq	#2*8-1,d7
.shot	moveq	#2-1,d5
	bsr	.convert
	addq.l	#6,a1
	dbf	d7,.shot

	; fontmask: a word of doubled pixels for each line of each character
	lea	bbcfont,a0
	lea	fontmask,a1
	moveq	#FONT_CHARS-1,d7
.char	moveq	#0,d6			; line
.fline	move.w	#$c000,d2
	moveq	#0,d1
	moveq	#5-1,d5
	move.l	a0,a2
.column	btst	d6,(a2)+
	beq.s	.clear
	or.w	d2,d1
.clear	lsr.w	#2,d2
	dbf	d5,.column
	move.w	d1,(a1)+
	addq.w	#1,d6
	cmp.w	#8,d6
	bne.s	.fline
	addq.l	#5,a0
	dbf	d7,.char
	rts

; Convert d5+1 MODE 2 bytes at a0 to three planes at a1. The planes are 4
; bytes apart for sprites and 2 for bullets.
.convert
	moveq	#4,d4
	cmp.w	#2-1,d5
	bne.s	.wide
	moveq	#2,d4
.wide	moveq	#0,d3			; column
.conv	moveq	#0,d0
	move.b	(a0)+,d0
	btst	#0,d3
	beq.s	.high
	add.w	#256,d0
.high	add.w	d0,d0
	add.w	d0,d0
	lea	bytetab,a2
	add.w	d0,a2
	move.w	d3,d0
	lsr.w	#1,d0
	lea	(a1,d0.w),a3
	move.b	(a2)+,d0
	or.b	d0,(a3)
	add.w	d4,a3
	move.b	(a2)+,d0
	or.b	d0,(a3)
	add.w	d4,a3
	move.b	(a2)+,d0
	or.b	d0,(a3)
	addq.w	#1,d3
	dbf	d5,.conv
	rts

; ---------------------------------------------------------------------------

init_display:
	lea	screen1+SCR_BIAS,a0
	move.l	a0,frontbuf(a5)
	lea	screen2+SCR_BIAS,a0
	move.l	a0,backbuf(a5)
	move.l	#ops1,newops(a5)
	move.l	#ops2,oldops(a5)
	move.w	#PASSRATE_SMOOTH,passrate(a5)

	moveq	#8-1,d0			; no stray sprites
	lea	spr0ctl(a6),a0
.spr	move.w	#0,(a0)
	addq.l	#8,a0
	dbf	d0,.spr

	lea	cop_flash,a0
	move.l	#flashplane+SCR_MARGIN,d0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	move.l	frontbuf(a5),d0
	bsr	show_buffer
	bsr	flash_colours

	move.l	#copperlist,cop1lc(a6)
	move.w	#0,copjmp1(a6)
	move.w	#$86c0,dmacon(a6)	; blitter first, Copper and blitter:
					; set_mode sees to the rest
	st	modedue(a5)
	ifnd	TESTMODE
	st	wantmode(a5)
	st	enhanced(a5)
	endif
	lea	digits(a5),a0
	moveq	#14-1,d0
.digit	st	(a0)+
	dbf	d0,.digit
	move.w	#$c038,intena(a6)
	rts

; Point the Copper at the buffer in d0.
show_buffer:
	sub.l	#SCR_BIAS-SCR_MARGIN,d0
	lea	cop_planes,a0
	moveq	#3-1,d1
.plane	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	add.l	#SCR_WIDTH,d0
	addq.l	#8,a0
	dbf	d1,.plane
	rts

; Colours 8-15 on the BBC are pairs that swap every half second.
flash_colours:
	lea	colours(pc),a0
	moveq	#0,d1
	bchg	#7,flashcount(a5)
	beq.s	.first
	moveq	#7*2,d1
.first	lea	cop_flashcols+2,a1
	moveq	#0,d0
.colour	move.w	d0,d2
	eor.w	d1,d2
	move.w	(a0,d2.w),(a1)
	addq.l	#4,a1
	addq.w	#2,d0
	cmp.w	#8*2,d0
	bne.s	.colour
	rts

colours	dc.w	$000,$f00,$0f0,$ff0,$00f,$f0f,$0ff,$fff

; Called from the vertical blank interrupt.
vblank_display:
	addq.w	#1,frames(a5)
	tst.b	enhanced(a5)
	bpl.s	.original
	bsr	en_vblank
	bra.s	.noflip
.original
	tst.b	flipreq(a5)
	beq.s	.noflip
	move.l	frontbuf(a5),d0
	bsr	show_buffer
	clr.b	flipreq(a5)
.noflip	move.w	credit(a5),d0
	add.w	passrate(a5),d0
	cmp.w	#$300,d0		; never owe more than three
	bcs.s	.ok
	move.w	#$300,d0
.ok	move.w	d0,credit(a5)
	move.b	flashcount(a5),d0	; bit 7 is the phase
	addq.b	#1,d0
	move.b	d0,flashcount(a5)
	and.b	#$7f,d0
	cmp.b	#25,d0
	bne.s	.noflash
	and.b	#$80,flashcount(a5)
	bsr	flash_colours
.noflash
	rts

; ---------------------------------------------------------------------------
; The end of a pass. Draw everything it asked for, line the result up for
; the next vertical blank and wait until the next pass is due. Every loop in
; the game goes through here instead of the original's delay loops.
; Preserves all registers.

wait_pass:
	movem.l	d0-d7/a0-a4,-(sp)
	ifd	TESTMODE
	bsr	test_trace
	endif
.shown	tst.b	flipreq(a5)
	bne.s	.shown
	move.b	wantmode(a5),d0		; change to the other version?
	cmp.b	enhanced(a5),d0
	bne.s	.change
	tst.b	modedue(a5)
	beq.s	.due
.change	clr.b	modedue(a5)
	bsr	set_mode
.due	cmp.w	#$100,credit(a5)
	bcs.s	.due
	sub.w	#$100,credit(a5)

	ifnd	TESTMODE
	; If a whole pass is still owed we are running late: catch up by not
	; drawing this one, but never two in a row.
	cmp.w	#$100,credit(a5)
	bcs.s	.draw
	not.b	skipped(a5)
	bne.s	.done
	endif
.draw	clr.b	skipped(a5)
	tst.b	enhanced(a5)
	bpl.s	.original
	bsr	en_pass
	bra.s	.done
.original
	move.l	backbuf(a5),a3
	move.l	oldops(a5),a4
	bsr	replay
	clr.l	(a4)
	move.l	newops(a5),a4
	bsr	replay
	WAITBLIT
	move.l	oldops(a5),newops(a5)
	move.l	a4,oldops(a5)
	move.l	frontbuf(a5),backbuf(a5)
	move.l	a3,frontbuf(a5)
	st	flipreq(a5)
.done
	ifd	TESTMODE
	bsr	test_nextpass
	else
	bsr	read_inputs
	move.w	vhposr(a6),d0
	add.b	entropy(a5),d0
	rol.b	#1,d0
	move.b	d0,entropy(a5)
	endif
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; Draw list a4 into the buffer at a3.
replay:
	WAITBLIT
	move.w	op_nbytes(a4),d7
	beq.s	.nobytes
	subq.w	#1,d7
	lea	op_bytes(a4),a0
.byte	move.w	(a0)+,d0
	lea	(a3,d0.w),a1
	movem.w	(a0)+,d0-d1
	eor.b	d0,SCR_WIDTH(a1)
	lsr.w	#8,d0
	eor.b	d0,(a1)
	lsr.w	#8,d1
	eor.b	d1,2*SCR_WIDTH(a1)
	dbf	d7,.byte
.nobytes
	move.w	op_nbobs(a4),d7
	beq.s	.nobobs
	subq.w	#1,d7
	lea	op_bobs(a4),a0
	move.w	#$ffff,bltafwm(a6)
	move.w	#0,bltcon1(a6)
.bob	move.l	(a0)+,d0
	move.w	(a0)+,d1
	lea	(a3,d1.w),a1
	movem.w	(a0)+,d1-d5
	WAITBLIT
	move.l	d0,bltapt(a6)
	move.l	a1,bltcpt(a6)
	move.l	a1,bltdpt(a6)
	move.w	d1,bltcon0(a6)
	move.w	d3,bltalwm(a6)
	move.w	d4,bltamod(a6)
	move.w	d5,bltcmod(a6)
	move.w	d5,bltdmod(a6)
	move.w	d2,bltsize(a6)
	dbf	d7,.bob
.nobobs	rts

; ---------------------------------------------------------------------------
; Note a sprite to be drawn. This is xycalc and sprite in the original.
;	d0.b	x in MODE 2 bytes
;	d1.b	y of the bottom line
;	d2.b	sprite number
; Trashes d0-d2/a0-a1.

draw_sprite:
	tst.b	enhanced(a5)
	bmi	.off
	cmp.b	#23,d1			; off the top: not drawn at all
	bcs	.off
	ext.w	d2
	add.w	d2,d2
	lea	spritetab,a0
	move.l	(a0,d2.w),a1
.wrap	cmp.b	#80,d0
	bcs.s	.wrapped
	sub.b	#80,d0
	bra.s	.wrap
.wrapped
	and.w	#$ff,d0
	and.w	#$ff,d1
	sub.w	#alheight-1,d1
	cmp.w	#80-6,d0		; a sprite over the right hand edge
	bls.s	.whole			; carries on at the left, a character
	movem.w	d0-d1,-(sp)		; row further down
	bsr.s	.whole
	movem.w	(sp)+,d0-d1
	sub.w	#80,d0
	addq.w	#8,d1

.whole	mulu	#SCR_LINE,d1
	moveq	#3,d2
	and.w	d0,d2			; nibbles to shift
	asr.w	#2,d0
	add.w	d0,d0
	add.w	d0,d1
	sub.w	#SCR_BIAS-SCR_MARGIN,d1

	move.l	newops(a5),a0
	move.w	(a0),d0			; op_nbobs
	cmp.w	#MAXBOBS,d0
	bcc.s	.off
	addq.w	#1,(a0)
	lsl.w	#4,d0
	lea	op_bobs(a0,d0.w),a0
	move.l	a1,(a0)+
	move.w	d1,(a0)+
	move.l	a1,-(sp)
	lsl.w	#3,d2
	lea	.shifts(pc,d2.w),a1
	move.l	(a1)+,(a0)+		; bltcon0, bltsize
	move.l	(a1)+,(a0)+		; last word mask, source modulo
	move.w	#SCR_WIDTH-4,(a0)
	cmp.w	#3*8,d2
	bne.s	.two
	subq.w	#2,(a0)
.two	move.l	(sp)+,a1
.off	rts

; Two words hold the 24 pixels until the shift reaches 12
.shifts	dc.w	$0b5a,(16*3<<6)+2,$ffff,0
	dc.w	$4b5a,(16*3<<6)+2,$ffff,0
	dc.w	$8b5a,(16*3<<6)+2,$ffff,0
	dc.w	$cb5a,(16*3<<6)+3,$0000,-2

; Note a bullet or bomb to be drawn.
;	d0.b	x in MODE 2 bytes, may run past the right hand edge
;	d1.b	y of the top line, a multiple of 8
;	a1	image
; Trashes d0-d2/a0-a1.

draw_shot:
	tst.b	enhanced(a5)
	bmi	.off
	and.w	#$ff,d0
	and.w	#$ff,d1
	cmp.w	#80,d0
	bcs.s	.onscreen
	sub.w	#80,d0
	addq.w	#8,d1
.onscreen
	cmp.w	#80-2,d0
	bls.s	.whole
	movem.w	d0-d1,-(sp)
	bsr.s	.whole
	movem.w	(sp)+,d0-d1
	sub.w	#80,d0
	addq.w	#8,d1

.whole	mulu	#SCR_LINE,d1
	moveq	#3,d2
	and.w	d0,d2
	asr.w	#2,d0
	add.w	d0,d0
	add.w	d0,d1
	sub.w	#SCR_BIAS-SCR_MARGIN,d1

	move.l	newops(a5),a0
	move.w	(a0),d0
	cmp.w	#MAXBOBS,d0
	bcc.s	.off
	addq.w	#1,(a0)
	lsl.w	#4,d0
	lea	op_bobs(a0,d0.w),a0
	move.l	a1,(a0)+
	move.w	d1,(a0)+
	move.l	a1,-(sp)
	lsl.w	#3,d2
	lea	.shifts(pc,d2.w),a1
	move.l	(a1)+,(a0)+
	move.l	(a1)+,(a0)+
	move.w	#SCR_WIDTH-2,(a0)
	cmp.w	#3*8,d2
	bne.s	.one
	subq.w	#2,(a0)
.one	move.l	(sp)+,a1
.off	rts

.shifts	dc.w	$0b5a,(8*3<<6)+1,$ffff,0
	dc.w	$4b5a,(8*3<<6)+1,$ffff,0
	dc.w	$8b5a,(8*3<<6)+1,$ffff,0
	dc.w	$cb5a,(8*3<<6)+2,$0000,-2

; ---------------------------------------------------------------------------
; Look up a BBC screen address, branching to \1 if it is off the screen.
;	d0.w	address
;	d1.b	MODE 2 byte
; Gives
;	d0.w	biased screen offset
;	a0	the byte's planes
; Trashes d1/a1.

LOOKUP	macro
	sub.w	#$3000,d0
	cmp.w	#$5000,d0
	bcc.s	\1
	and.w	#$ff,d1
	btst	#3,d0			; odd columns are the low nibble
	beq.s	.even\@
	add.w	#256,d1
.even\@	add.w	d1,d1
	add.w	d1,d1
	lea	bytetab,a0
	add.w	d1,a0
	moveq	#7,d1
	and.w	d0,d1
	lsr.w	#3,d0
	add.w	d0,d0
	lea	celltab,a1
	move.w	(a1,d0.w),d0
	add.w	d1,d1
	add.w	.lines(pc,d1.w),d0
	endm

; Note a MODE 2 byte to be XORed at a BBC address: d0.w address, d1.b value.
; Preserves everything but d0-d1/a0-a1.

draw_byte:
	tst.b	enhanced(a5)
	bmi.s	.off
	LOOKUP	.off
	move.l	newops(a5),a1
	move.w	op_nbytes(a1),d1
	cmp.w	#MAXBYTES,d1
	bcc.s	.off
	addq.w	#1,op_nbytes(a1)
	add.w	d1,d1
	add.w	d1,a1
	add.w	d1,d1
	add.w	d1,a1
	add.w	#op_bytes,a1
	move.w	d0,(a1)+
	move.l	(a0),(a1)
.off	rts
.lines	dc.w	0,SCR_LINE,2*SCR_LINE,3*SCR_LINE
	dc.w	4*SCR_LINE,5*SCR_LINE,6*SCR_LINE,7*SCR_LINE

; XOR a MODE 2 byte into both buffers now. For things that hardly ever
; change: flags, lives and the title.

plot_byte:
	LOOKUP	.off
	move.b	(a0)+,d1
	beq.s	.p1
	move.l	screenbase(pc),a1
	eor.b	d1,(a1,d0.w)
	move.l	screenbase+4(pc),a1
	eor.b	d1,(a1,d0.w)
.p1	add.w	#SCR_WIDTH,d0
	move.b	(a0)+,d1
	beq.s	.p2
	move.l	screenbase(pc),a1
	eor.b	d1,(a1,d0.w)
	move.l	screenbase+4(pc),a1
	eor.b	d1,(a1,d0.w)
.p2	add.w	#SCR_WIDTH,d0
	move.b	(a0)+,d1
	beq.s	.off
	move.l	screenbase(pc),a1
	eor.b	d1,(a1,d0.w)
	move.l	screenbase+4(pc),a1
	eor.b	d1,(a1,d0.w)
.off	rts
.lines	dc.w	0,SCR_LINE,2*SCR_LINE,3*SCR_LINE
	dc.w	4*SCR_LINE,5*SCR_LINE,6*SCR_LINE,7*SCR_LINE

; The same, but replace what is there. Only the score digits do this.

store_byte:
	movem.l	d2-d3,-(sp)
	moveq	#8,d3
	and.w	d0,d3
	LOOKUP	.off
	moveq	#$0f,d2			; the nibble to keep
	tst.w	d3
	beq.s	.high
	moveq	#-$10,d2
.high	moveq	#3-1,d3
.plane	move.b	(a0)+,d1
	move.l	screenbase(pc),a1
	add.w	d0,a1
	and.b	d2,(a1)
	or.b	d1,(a1)
	move.l	screenbase+4(pc),a1
	add.w	d0,a1
	and.b	d2,(a1)
	or.b	d1,(a1)
	add.w	#SCR_WIDTH,d0
	dbf	d3,.plane
.off	movem.l	(sp)+,d2-d3
	rts
.lines	dc.w	0,SCR_LINE,2*SCR_LINE,3*SCR_LINE
	dc.w	4*SCR_LINE,5*SCR_LINE,6*SCR_LINE,7*SCR_LINE

screenbase
	dc.l	screen1+SCR_BIAS,screen2+SCR_BIAS

; Print a character, or rub it out: XOR it into both buffers now.
;	d0.w	BBC address of its top left
;	d1.b	character
;	d2.b	colour, 0-15
; Trashes d0-d1/a0-a1.

plot_char:
	bsr	grid_char
	tst.b	enhanced(a5)
	bpl.s	plot_glyph
	rts
plot_glyph:
	movem.l	d2-d7/a2-a3,-(sp)
	sub.w	#$3000,d0
	cmp.w	#$5000,d0
	bcc	.off
	and.w	#$ff,d1
	lsl.w	#4,d1
	lea	fontmask,a0
	add.w	d1,a0
	moveq	#8,d5			; odd columns start half a byte in
	and.w	d0,d5
	lsr.w	#1,d5
	moveq	#7,d1
	and.w	d0,d1
	lsr.w	#3,d0
	add.w	d0,d0
	lea	celltab,a1
	move.w	(a1,d0.w),d0
	mulu	#SCR_LINE,d1
	add.w	d1,d0

	movem.l	screenbase(pc),a1-a2
	add.w	d0,a1
	add.w	d0,a2
	moveq	#3-1,d6
.plane	lsr.b	#1,d2
	bcc.s	.next
	moveq	#0,d1			; line
	move.l	a0,a3
.line	move.w	(a3)+,d3
	lsr.w	d5,d3
	eor.b	d3,1(a1,d1.w)
	eor.b	d3,1(a2,d1.w)
	lsr.w	#8,d3
	eor.b	d3,(a1,d1.w)
	eor.b	d3,(a2,d1.w)
	add.w	#SCR_LINE,d1
	cmp.w	#8*SCR_LINE,d1
	bne.s	.line
.next	lea	SCR_WIDTH(a1),a1
	lea	SCR_WIDTH(a2),a2
	dbf	d6,.plane

	lsr.b	#1,d2			; flashing colours, both buffers share
	bcc.s	.off
	sub.w	#FLASH_LINE*SCR_LINE-SCR_BIAS,d0
	lea	flashplane,a1
	add.w	d0,a1
	moveq	#8-1,d6
.flash	move.w	(a0)+,d3
	lsr.w	d5,d3
	eor.b	d3,1(a1)
	lsr.w	#8,d3
	eor.b	d3,(a1)
	lea	SCR_LINE(a1),a1
	dbf	d6,.flash
.off	movem.l	(sp)+,d2-d7/a2-a3
	rts

; ---------------------------------------------------------------------------
; The BBC's own graphics, as built by its author

	section	data,data

GFX_BASE	equ	$29a0		; address of the first image
GFX_TABLE	equ	38		; bytes of address table before it
GFX_IMAGES	equ	17
FONT_CHARS	equ	41

bbcgraphics	incbin	"../../bbc/object/O.GRAPHIC"
bbcfont		incbin	"../../bbc/object/O.SPFONT"
bbcdigits	incbin	"../../bbc/object/O.DIGITS"
	even

	section	bss,bss

bytetab		ds.b	2*256*4
celltab		ds.w	32*80
spritetab	ds.l	GFX_TABLE/2
fontmask	ds.w	FONT_CHARS*8
ops1		ds.b	op_SIZEOF
ops2		ds.b	op_SIZEOF

	section	chipbss,bss_c

chipbuf		ds.b	3*EN_SIZE	; the enhanced version has three
screen1		equ	chipbuf
screen2		equ	screen1+SCR_SIZE
flashplane	equ	screen2+SCR_SIZE
sprites		ds.b	GFX_IMAGES*16*12
bullets		ds.b	2*8*6

	section	chipdata,data_c

copperlist
	dc.w	fmode,0
	dc.w	bplcon0,$3200,bplcon1,0,bplcon2,0,bplcon3,$0c00
	dc.w	bpl1mod,SCR_LINE-40,bpl2mod,SCR_LINE-40
	dc.w	diwstrt,$2c81,diwstop,$2cc1,ddfstrt,$0038,ddfstop,$00d0
	dc.w	$1401,$fffe		; the vertical blank interrupt has
cop_planes				; set these by now
	dc.w	bpl1pth,0,bpl1pth+2,0
	dc.w	bpl1pth+4,0,bpl1pth+6,0
	dc.w	bpl1pth+8,0,bpl1pth+10,0
	dc.w	color00,$000,color00+2,$f00,color00+4,$0f0,color00+6,$ff0
	dc.w	color00+8,$00f,color00+10,$f0f,color00+12,$0ff,color00+14,$fff
cop_flashcols
	dc.w	color00+16,0,color00+18,0,color00+20,0,color00+22,0
	dc.w	color00+24,0,color00+26,0,color00+28,0,color00+30,0
	dc.w	(156<<8)+1,$fffe,intreq,$8010		; second 100Hz tick
	dc.w	(($2c+FLASH_LINE-1)<<8)+$df,$fffe		; flashing plane on
cop_flash
	dc.w	bpl4pth,0,bpl4pth+2,0
	dc.w	bplcon0,$4200
	dc.w	(($2c+FLASH_LINE+7)<<8)+$df,$fffe		; and off
	dc.w	bplcon0,$3200
	dc.w	$ffff,$fffe

	section	code,code
