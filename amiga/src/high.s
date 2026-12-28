; The high score table. From HIGH.asm.

ahigh:	tst.b	demo_flag(a5)
	bmi.s	.ahdem
	lea	hsnum(a5),a0
	moveq	#0,d7			; place
.ah1	lea	myscore(a5),a1
	move.l	a0,a2
	moveq	#7-1,d1
.ah2	move.b	(a1)+,d0
	cmp.b	(a2)+,d0
	dbne	d1,.ah2
	bcc.s	.ah4			; as good as or better than this one
	addq.l	#7,a0
	addq.w	#1,d7
	cmp.w	#8,d7
	bne.s	.ah1
.ahdem	rts

	; Move the rest down a place
.ah4	lea	hsnum+7*7(a5),a1
	lea	hsnum+8*7(a5),a2
.ah6	cmp.l	a0,a1
	beq.s	.ah7
	move.b	-(a1),-(a2)
	bra.s	.ah6
.ah7	move.w	d7,d0
	mulu	#10,d0
	lea	hstxt(a5),a3
	add.w	d0,a3
	lea	hstxt+7*10(a5),a1
	lea	hstxt+8*10(a5),a2
.ah7b	cmp.l	a3,a1
	beq.s	.ah5
	move.b	-(a1),-(a2)
	bra.s	.ah7b

.ah5	lea	myscore(a5),a1
	moveq	#7-1,d1
.ah8	move.b	(a1)+,(a0)+
	dbf	d1,.ah8
	move.l	a3,a1
	moveq	#10-1,d1
.ah9	move.b	#CHAR_SPACE,(a1)+
	dbf	d1,.ah9

	bsr	pht
	lea	zc,a0
	bsr	prnstr
	move.w	d7,d0			; 41 columns in, two rows a place from
	mulu	#2*640,d0		; the ninth
	add.w	#$3000+9*640+41*8,d0
	move.w	d0,za
	bsr.s	gnam
	lea	zc,a0
	bsr	prnstr
	bra	pht

; Type a name into the ten characters at a3.
gnam:	moveq	#10,d5			; room left
.gn1	move.b	keyhead(a5),keytail(a5)	; forget what was typed before
.gn6	bsr	wait_pass
	bsr	movestars
	bsr.s	getkey
	bmi.s	.gn6
	cmp.b	#KEY_RETURN,d0
	beq.s	.gn2
	cmp.b	#KEY_DELETE,d0
	beq.s	.hdel
	cmp.b	#KEY_OTHER,d0
	beq.s	.gn3
	tst.w	d5
	beq.s	.gn3
	move.b	d0,(a3)+
	move.b	d0,zs
	bsr.s	.pit
	add.w	#24,za
	subq.w	#1,d5
	bra.s	.gn1

.hdel	cmp.w	#10,d5
	beq.s	.gn3
	sub.w	#24,za
	addq.w	#1,d5
	move.b	-(a3),zs
	bsr.s	.pit
	move.b	#CHAR_SPACE,(a3)
	bra.s	.gn1

.gn3	lea	.beep(pc),a0
	bsr	sound
	bra.s	.gn1
.gn2	clr.b	music_key(a5)		; that M was for a name
	rts

.pit	lea	za,a0
	bra	prnstr

.beep	dc.w	$13,-15,101,7

; Next key typed: a character, a KEY_ code, or -1 with N set if there is none.
KEY_DELETE	equ	$40
KEY_RETURN	equ	$41
KEY_OTHER	equ	$42

getkey:
	ifd	TESTMODE
	bra	test_getkey
	endif
	moveq	#0,d1
	move.b	keytail(a5),d1
	cmp.b	keyhead(a5),d1
	beq.s	.none
	lea	keyqueue(a5),a0
	move.b	(a0,d1.w),d1
	move.w	d1,d0
	move.b	keytail(a5),d1
	addq.b	#1,d1
	and.b	#KEYQ_SIZE-1,d1
	move.b	d1,keytail(a5)
	cmp.b	#$50,d0
	bcc.s	.none			; function keys, shift and friends
	move.b	.chars(pc,d0.w),d0
	rts
.none	moveq	#-1,d0
	rts

.chars
	dc.b	$42,1,2,3,4,5,6,7,8,9,0,$42,$42,$42,$42,0
	dc.b	26,32,14,27,29,34,30,18,24,25,$42,$42,$42,1,2,3
	dc.b	10,28,13,15,16,17,19,20,21,$42,$42,$42,$42,4,5,6
	dc.b	$42,35,33,12,31,11,23,22,$42,$42,$42,$42,$42,7,8,9
	dc.b	38,$40,$42,$41,$41,$42,$40,$42,$42,$42,$42,$42,$42,$42,$42,$42

; ---------------------------------------------------------------------------
; Print the table, or rub it out.

pht:	movem.l	d2-d7/a2-a4,-(sp)
	lea	hsnum(a5),a2
	lea	hstxt(a5),a3
	move.w	#$46c0,zb
	moveq	#1,d7
.ai1	lea	zt,a4
	move.b	d7,(a4)
	addq.l	#2,a4
	moveq	#7-1,d6
	moveq	#0,d5			; set once there has been a digit
.ai2	move.b	(a2)+,d0
	bne.s	.ph2
	tst.b	d5
	bne.s	.ph3
	moveq	#CHAR_SPACE,d0
	bra.s	.ph3
.ph2	moveq	#1,d5
.ph3	move.b	d0,(a4)+
	dbf	d6,.ai2
	addq.l	#2,a4
	moveq	#10-1,d6
.ai3	move.b	(a3)+,(a4)+
	dbf	d6,.ai3
	lea	zb,a0
	bsr	prnstr
	add.w	#2*640,zb
	addq.w	#1,d7
	cmp.w	#9,d7
	bne.s	.ai1
	movem.l	(sp)+,d2-d7/a2-a4
	rts
