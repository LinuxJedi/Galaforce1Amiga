; The star field and the random number generator. From STARS.asm.
; Stars live at BBC screen addresses, as the way they wander sideways each
; time they cross into a new character row comes from the address sums.

starinit:
	lea	vars_star+(numstars-1)*st_SIZEOF(a5),a4
	moveq	#numstars-1,d6
	moveq	#0,d5			; a row further down each time
.starin0
	bsr	starpos
	bsr	rand
	and.w	#4,d0
	or.w	d5,d0
	add.w	d0,st_addr(a4)
	add.w	#640,d5
.gcol	bsr	rand
	and.b	#$15,d0
	beq.s	.gcol
	move.b	d0,st_colour(a4)
	bsr.s	plot_star
	subq.l	#st_SIZEOF,a4
	dbf	d6,.starin0
	rts

plot_star:
	move.w	st_addr(a4),d0
	move.b	st_colour(a4),d1
	bra	draw_byte

; Move half of the stars down a line.
movestars:
	lea	vars_star(a5),a4
	moveq	#16-1,d6
	tst.b	whichstar(a5)
	beq.s	.movestar
	lea	16*st_SIZEOF(a4),a4
	moveq	#numstars-16-1,d6
.movestar
	bsr.s	plot_star
	move.b	st_addr+1(a4),d0
	moveq	#7,d1
	and.b	d0,d1
	cmp.b	#7,d1
	beq.s	.notofb
	addq.b	#1,st_addr+1(a4)
	bra.s	.staron
.notofb	eor.b	#$40,d0			; down to the next character row, more
	moveq	#0,d1			; or less
	move.b	st_addr(a4),d1
	eor.b	#1,d1
	add.b	#$7a,d0
	bcc.s	.nocarry
	addq.b	#1,d1
.nocarry
	and.b	#$f8,d0
	move.b	d0,st_addr+1(a4)
	addq.b	#2,d1
	move.b	d1,st_addr(a4)
	bpl.s	.staron
	bsr.s	starpos			; off the bottom: back to the top
.staron	bsr.s	plot_star
	addq.l	#st_SIZEOF,a4
	dbf	d6,.movestar
	not.b	whichstar(a5)
	rts

; Put star a4 somewhere along the top.
starpos:
	bsr.s	rand
	and.b	#3,d0
	cmp.b	#3,d0
	beq.s	starpos
	add.b	#$32,d0
	move.b	d0,st_addr(a4)
	cmp.b	#$32,d0
	beq.s	.offb2
	bsr.s	rand
	and.b	#$f8,d0
	bra.s	.offb3
.offb2	bsr.s	rand
	and.b	#$78,d0
	or.b	#$80,d0
.offb3	move.b	d0,st_addr+1(a4)
	rts

; Shift another bit into the random number and return its top byte in d0.
; Preserves everything else.
rand:	move.w	d1,-(sp)
	move.b	rnd+1(a5),d0
	and.b	#$48,d0
	move.b	entropy(a5),d1
	eor.b	d1,d0
	add.b	#$38,d0
	add.b	d0,d0
	add.b	d0,d0			; bit 6 of the sum is now in X
	move.l	rnd(a5),d0
	addx.l	d0,d0
	and.l	#$00ffffff,d0
	move.l	d0,rnd(a5)
	swap	d0
	move.w	(sp)+,d1
	rts
