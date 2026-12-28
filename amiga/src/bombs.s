; My bullets and the aliens' bombs. From BOMBS1.asm and BOMBS2.asm.

process_my_bombs:
	tst.b	bombdel(a5)
	beq.s	.procmybmb
	subq.b	#1,bombdel(a5)
.procmybmb
	tst.b	mybullact(a5)
	beq.s	.bomb10
	lea	vars_mybull+(mymaxbull-1)*bu_SIZEOF(a5),a3
	moveq	#mymaxbull-1,d6
.bomb6	tst.b	bu_st(a3)
	bpl.s	.bomb9
	move.b	bu_x(a3),d0
	move.b	bu_y(a3),d1
	bsr	draw_bullet
	subq.b	#8,bu_y(a3)
	bne.s	.bomb8
	subq.b	#1,mybullact(a5)
	clr.b	bu_st(a3)
	bra.s	.bomb9
.bomb8	move.b	bu_x(a3),d0
	move.b	bu_y(a3),d1
	bsr	draw_bullet
.bomb9	subq.l	#bu_SIZEOF,a3
	dbf	d6,.bomb6

	; Fire another?
.bomb10	cmp.b	#mymaxbull,mybullact(a5)
	beq.s	.bomb1
	tst.b	myst(a5)
	bmi.s	.bomb1
	tst.b	demo_flag(a5)
	bmi.s	.bomb11
	tst.b	key_joy_flag(a5)
	bmi.s	.kbd_fire
	btst	#IN_JFIRE-8,inputs(a5)
	bra.s	.pressed
.kbd_fire
	btst	#IN_FIRE,inputs+1(a5)
.pressed
	bne.s	.bomb11
	clr.b	bombdel(a5)		; letting go lets me fire again at once
.bomb1	rts

.bomb11	tst.b	bombdel(a5)
	bne.s	.bomb1
	lea	vars_mybull+(mymaxbull-1)*bu_SIZEOF(a5),a3
	moveq	#mymaxbull-1,d6
.bomb2	tst.b	bu_st(a3)
	bpl.s	.bomb3
	subq.l	#bu_SIZEOF,a3
	dbf	d6,.bomb2
	rts

.bomb3	st	bu_st(a3)
	move.b	#7,bombdel(a5)
	addq.b	#1,mybullact(a5)
	move.b	myx(a5),d0
	addq.b	#2,d0
	move.b	d0,bu_x(a3)
	move.b	myy(a5),d1
	sub.b	#23,d1
	and.b	#$f8,d1
	move.b	d1,bu_y(a3)
	bsr	draw_bullet
	lea	.firesnd(pc),a0
	bra.s	mksound

.firesnd
	dc.w	$12,2,115,4

; Make sound a0, unless it is turned off or this is only the demo.
mksound:
	tst.b	sound_flag(a5)
	bpl.s	.mks2
	tst.b	demo_flag(a5)
	bmi.s	.mks2
	bra	sound
.mks2	rts

draw_bullet:
	lea	bullets,a1
	bra	draw_shot

; ---------------------------------------------------------------------------

process_aliens_bombs:
	cmp.b	#almaxbull,albullact(a5)
	beq.s	.nobomb

	cmp.b	#20,aliensm1(a5)
	bcs.s	.prb2
	cmp.b	#22,vars_alien+32*al_SIZEOF+al_gra(a5)
	bne.s	.prb2
	moveq	#15,d0			; the mother ship gets first refusal
	and.b	rnd+2(a5),d0
	bne.s	.prb2
	moveq	#32,d0
	bra.s	.prb

.prb2	bsr	rand
	and.b	#15,d0
	bne.s	.nobomb
	moveq	#63,d0
	and.b	rnd+2(a5),d0
	cmp.b	aliens(a5),d0
	bcc.s	.nobomb
.prb	lsl.w	#4,d0
	lea	vars_alien(a5,d0.w),a4
	move.b	al_st(a4),d0
	bpl.s	.nobomb
	btst	#0,d0
	bne.s	.nobomb
	bsr	init_bomb

	; Move the bombs that are falling
.nobomb	tst.b	albullact(a5)
	beq.s	.none_move
	lea	vars_albull+(almaxbull-1)*bu_SIZEOF(a5),a3
	moveq	#almaxbull-1,d6
.malbomb
	tst.b	bu_st(a3)
	bpl.s	.malbomb3
	tst.b	bu_speed(a3)
	bmi.s	.always_move
	btst	#0,counter(a5)		; slow ones move every other pass
	bne.s	.malbomb3
.always_move
	move.b	bu_x(a3),d0
	move.b	bu_y(a3),d1
	bsr.s	draw_bomb
	addq.b	#8,bu_y(a3)
	bcc.s	.malbomb4
	clr.b	bu_st(a3)
	subq.b	#1,albullact(a5)
.malbomb3
	subq.l	#bu_SIZEOF,a3
	dbf	d6,.malbomb
.none_move
	rts

.malbomb4
	cmp.b	#20,aliensm1(a5)
	bcc.s	.malbomb5
	move.b	curwave(a5),d0		; later on some of them home in
	cmp.b	#13,d0
	bcs.s	.malbomb5
	cmp.b	#29,d0
	bcc.s	.homi1
	tst.b	bu_speed(a3)
	bmi.s	.malbomb5
.homi1	tst.b	rnd+2(a5)
	bmi.s	.malbomb5
	move.b	myx(a5),d0
	addq.b	#2,d0
	cmp.b	bu_x(a3),d0
	beq.s	.malbomb5
	bcc.s	.malbomb6
	subq.b	#1,bu_x(a3)
	bra.s	.malbomb5
.malbomb6
	addq.b	#1,bu_x(a3)
.malbomb5
	move.b	bu_x(a3),d0
	move.b	bu_y(a3),d1
	bsr.s	draw_bomb
	bra.s	.malbomb3

draw_bomb:
	lea	bullets+8*6,a1
	bra	draw_shot

; Have alien a4 drop a bomb, if that is allowed. Trashes d0-d2/a0-a1/a3.
init_bomb:
	cmp.b	#3,curwave(a5)
	bcs.s	.no_bomb_allowed
	lea	vars_albull+(almaxbull-1)*bu_SIZEOF(a5),a3
	moveq	#almaxbull-1,d0
.dropb1	tst.b	bu_st(a3)
	bpl.s	.dropb2
	subq.l	#bu_SIZEOF,a3
	dbf	d0,.dropb1
.no_bomb_allowed
	rts

.dropb2	move.b	al_y(a4),d1
	cmp.b	#24,d1
	bcs.s	.no_bomb_allowed
	cmp.b	#240,d1
	bcc.s	.no_bomb_allowed
	addq.b	#8,d1
	and.b	#$f8,d1
	move.b	d1,bu_y(a3)
	moveq	#$7f,d0
	and.b	d1,d0
	cmp.b	#80,d1
	bcc.s	.slow_only		; low down they are never fast
	bsr	rand
.slow_only
	move.b	d0,bu_speed(a3)
	st	bu_st(a3)
	move.l	d4,-(sp)
	moveq	#SFX_BOMB,d4
	bsr	en_effect
	move.l	(sp)+,d4
	addq.b	#1,albullact(a5)
	move.b	al_x(a4),d0
	addq.b	#2,d0
	move.b	d0,bu_x(a3)
	bra.s	draw_bomb

; MODE 2 pictures, two columns by eight lines, across then down. The strays
; in the second column are how the originals look.
bulletgfx
	dc.b	21,0,21,0,21,0,21,0,21,0,21,0,51,34,1,0
	dc.b	8,8,12,8,20,0,20,0,20,0,20,0,20,0,20,0
