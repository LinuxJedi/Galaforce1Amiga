; Launching, moving and blowing up aliens. From ALIENS1.asm to ALIENS4.asm.

; Bring a MODE 2 column back into 0-79 the way the original does. A column
; that went below zero is 255 here, so it comes back as 15, not 79.
WRAP80	macro
.wrap\@	cmp.b	#80,\1
	bcs.s	.in\@
	sub.b	#80,\1
	bra.s	.wrap\@
.in\@
	endm

; ---------------------------------------------------------------------------
; Once the screen is clear, set up the wave's next formation.

init_new_aliens:
	tst.b	myst(a5)
	bmi.s	.alien1
	move.b	initact(a5),d0
	or.b	almove(a5),d0
	or.b	albullact(a5),d0
	bne.s	.alien1

	move.l	wavbase(a5),a0
	moveq	#0,d1
	move.b	wavoff(a5),d1
	bne.s	.inital1
	move.b	(a0),d0			; first byte: how many aliens
	move.b	d0,aliens(a5)
	clr.b	procst(a5)
	subq.b	#1,d0
	move.b	d0,aliensm1(a5)
	addq.b	#1,wavoff(a5)
	moveq	#1,d1
.inital1
	addq.b	#1,wavoff(a5)
	moveq	#0,d0
	move.b	(a0,d1.w),d0
	bpl.s	.alien2

	; End of the wave: on to the next
	bsr	flagson
	addq.b	#1,curwave(a5)
	clr.b	sixteen_flag(a5)
	bsr	flagson
	tst.b	demo_flag(a5)
	bmi.s	.init_snd
	moveq	#TUNE_BETWEEN,d0
	move.b	curwave(a5),d1
	beq.s	.nt_zone16
	and.b	#15,d1
	bne.s	.nt_zone16
	moveq	#TUNE_ZONE16,d0
.nt_zone16
	bsr	start_tune
.init_snd
	bsr	message_loop
	clr.b	wavoff(a5)
	bra	set_wave
.alien1	rts

.alien2	cmp.b	#45,d0			; the big one needs more aliens
	bne.s	.special
	move.b	#33,aliens(a5)
	move.b	#32,aliensm1(a5)
.special
	add.w	d0,d0
	add.w	d0,d0
	lea	vecpat,a0
	move.l	(a0,d0.w),a0
	moveq	#0,d7
	move.b	(a0)+,d7		; launchers to set up
.alien4	lea	vars_init(a5),a3
	moveq	#maxpatt-1,d1
.alien5	tst.b	in_st(a3)
	bpl.s	.alien6
	lea	in_SIZEOF(a3),a3
	dbf	d1,.alien5
	bra.s	process_aliens		; none free
.alien6	move.b	#$80,in_st(a3)
	move.b	(a0)+,in_x(a3)
	move.b	(a0)+,in_y(a3)
	move.b	(a0),in_del(a3)
	move.b	(a0)+,in_count(a3)
	move.b	(a0)+,in_num(a3)
	move.b	(a0)+,in_relx(a3)
	move.b	(a0)+,in_rely(a3)
	move.b	(a0)+,in_gra(a3)
	move.b	(a0)+,in_pnum(a3)
	addq.b	#1,initact(a5)
	subq.b	#1,d7
	bne.s	.alien4
	rts

; Point wavbase at the data for curwave. There are 16 waves, then it wraps.
set_wave:
	moveq	#15,d0
	and.b	curwave(a5),d0
	add.w	d0,d0
	add.w	d0,d0
	lea	vecwav,a0
	move.l	(a0,d0.w),wavbase(a5)
	rts

; ---------------------------------------------------------------------------
; Launch aliens from the formations that are active. Trashes a3/d7.

process_aliens:
	tst.b	myst(a5)
	bmi.s	.rts
	lea	vars_init+(maxpatt-1)*in_SIZEOF(a5),a3
	moveq	#maxpatt-1,d7
.proc1	tst.b	in_st(a3)
	bpl.s	.proc2
	tst.b	in_count(a3)
	beq.s	.proc6
	subq.b	#1,in_count(a3)
.proc2	lea	-in_SIZEOF(a3),a3
	dbf	d7,.proc1
.rts	rts

.proc6	move.b	in_del(a3),in_count(a3)
	bsr	find_alien
	bne.s	.proc2			; no room: try again next time
	move.b	#$80,al_st(a4)
	clr.b	al_patoff(a4)
	clr.b	al_mult(a4)
	move.b	in_x(a3),al_x(a4)
	move.b	in_y(a3),al_y(a4)
	move.b	in_gra(a3),d0
	bsr	set_kind
	move.b	in_pnum(a3),d0
	move.b	d0,al_reflect(a4)
	bsr	set_path

	bsr	rand
	and.b	#31,d0
	move.b	in_x(a3),d1
	cmp.b	#78,d1			; 78 and 79 mean somewhere random
	beq.s	.alter_start_x
	cmp.b	#79,d1
	bne.s	.use_original_x
	add.b	#41,d0
.alter_start_x
	move.b	d0,al_x(a4)
.use_original_x
	addq.b	#1,almove(a5)
	subq.b	#1,in_num(a3)
	bne.s	.proc5
	clr.b	in_st(a3)
	subq.b	#1,initact(a5)
.proc5	move.b	in_x(a3),d0
	add.b	in_relx(a3),d0
	WRAP80	d0
	move.b	d0,in_x(a3)
	move.b	in_rely(a3),d0
	add.b	d0,in_y(a3)
	bsr.s	alien_on_off
	bra	.proc2

; Find a free alien slot, last first: Z set and a4 if there is one.
find_alien:
	moveq	#0,d0
	move.b	aliensm1(a5),d0
	move.w	d0,d1
	lsl.w	#4,d1
	lea	vars_alien(a5,d1.w),a4
.proc3	tst.b	al_st(a4)
	bpl.s	.free
	lea	-al_SIZEOF(a4),a4
	dbf	d0,.proc3
	moveq	#1,d0
	rts
.free	moveq	#0,d0
	rts

; Give alien a4 sprite d0, and the number of hits that goes with it.
set_kind:
	move.b	d0,al_gra(a4)
	sub.b	#GFX_ALIEN,d0
	and.w	#$ff,d0
	lsr.w	#1,d0
	move.b	alien_hits(pc,d0.w),al_count(a4)
	rts

alien_hits
	dc.b	1,1,1,1,1,10,2,5,5,2,2,2

; Send alien a4 down flight path d0.
set_path:
	and.w	#$7f,d0
	add.w	d0,d0
	add.w	d0,d0
	lea	vecpatd,a0
	move.l	(a0,d0.w),al_path(a4)
	rts

; Draw or erase alien a4.
alien_on_off:
	move.b	al_x(a4),d0
	move.b	al_y(a4),d1
	move.b	al_gra(a4),d2
	bra	draw_sprite

; ---------------------------------------------------------------------------
; Move the next few aliens.

move_the_aliens:
	moveq	#process-1,d6
.move_aliens
	moveq	#0,d0
	move.b	procst(a5),d0
	lsl.w	#4,d0
	lea	vars_alien(a5,d0.w),a4
	move.b	al_st(a4),d0
	bpl.s	.move5			; the original wastes time here so
	lsr.b	#1,d0			; that empty slots cost the same
	bcc.s	.move7
	bsr	explosion
.move5	addq.b	#1,procst(a5)
	move.b	procst(a5),d0
	cmp.b	aliens(a5),d0
	bne.s	.move3
	bsr	process_aliens
	bsr	pause
	clr.b	procst(a5)
	addq.b	#1,expldelay(a5)
.move3	dbf	d6,.move_aliens
	rts

.move7	tst.b	al_mult(a4)
	bne.s	.move4
	move.l	al_path(a4),a2
	moveq	#0,d1
	move.b	al_patoff(a4),d1
	addq.b	#1,al_patoff(a4)
	moveq	#0,d0
	move.b	(a2,d1.w),d0
	bpl	.move6			; a command
	and.b	#$7f,d0
	move.b	d0,al_mult(a4)
	addq.b	#1,al_patoff(a4)
	move.b	1(a2,d1.w),d0
	tst.b	al_reflect(a4)
	bpl.s	.not_reverse
	cmp.b	#48,d0
	bcc.s	.flip_acute_angle
	moveq	#7,d1
	and.w	d0,d1
	and.b	#$f8,d0
	or.b	.flip_table(pc,d1.w),d0
	bra.s	.not_reverse
.flip_acute_angle
	eor.b	#7,d0
.not_reverse
	move.b	d0,al_direct(a4)

.move4	subq.b	#1,al_mult(a4)
	moveq	#0,d3
	move.b	al_direct(a4),d3
	cmp.b	#$40,d3
	bcc	.move5			; hovering
	move.b	al_x(a4),d4		; where it is now
	move.b	al_y(a4),d5
	lea	addrelx(pc),a0
	move.b	d4,d0
	add.b	(a0,d3.w),d0
	WRAP80	d0
	move.b	d0,al_x(a4)
	add.w	#addrely-addrelx,d3
	move.b	(a0,d3.w),d0
	add.b	d0,al_y(a4)

.dalg	move.b	d4,d0
	move.b	d5,d1
	move.b	al_gra(a4),d2
	bsr	draw_sprite
	bsr	alien_on_off
	bra	.move5

.move6	move.w	.actiontab(pc,d0.w),d0
	jmp	.actiontab(pc,d0.w)

; Mirrored directions for a flight path that is flipped left to right
.flip_table
	dc.b	0,3,2,1,7,6,5,4

; Flight path commands. a2 is the path, d1 the offset of the command.
.actiontab
	dc.w	dat_loop-.actiontab
	dc.w	dat_newpat-.actiontab
	dc.w	dat_newalien-.actiontab
	dc.w	dat_die-.actiontab
	dc.w	dat_dropbomb-.actiontab
	dc.w	dat_for_loop-.actiontab
	dc.w	dat_next-.actiontab
	dc.w	mve-.actiontab

aliens_move5	equ	.move5
aliens_move7	equ	.move7
aliens_dalg	equ	.dalg

dat_loop:
	move.b	1(a2,d1.w),al_patoff(a4)
	bra	aliens_move7

dat_newpat:
	move.b	1(a2,d1.w),d0
	bsr	set_path
	clr.b	al_patoff(a4)
	bra	aliens_move7

dat_newalien:
	addq.b	#1,al_patoff(a4)
	move.b	1(a2,d1.w),d3		; its flight path
	move.l	a4,a3
	bsr	find_alien
	bne	aliens_move5
	move.b	#$80,al_st(a4)
	clr.b	al_mult(a4)
	clr.b	al_patoff(a4)
	bsr	rand
	and.b	#2,d0
	add.b	#GFX_ALIEN,d0
	bsr	set_kind
	move.b	d3,d0
	bsr	set_path
	move.b	al_reflect(a3),al_reflect(a4)
	move.b	al_x(a3),al_x(a4)
	move.b	al_y(a3),d0
	addq.b	#8,d0
	move.b	d0,al_y(a4)
	addq.b	#1,almove(a5)
	bsr	alien_on_off
	bra	aliens_move5

dat_die:
	or.b	#1,al_st(a4)
	bra	aliens_move5

dat_dropbomb:
	bsr	rand
	and.b	#3,d0
	bne	aliens_move7
	bsr	init_bomb
	bra	aliens_move7

dat_for_loop:
	addq.b	#1,al_patoff(a4)
	move.b	1(a2,d1.w),al_loop_count(a4)
	addq.b	#2,d1
	move.b	d1,al_loop_start(a4)
	bra	aliens_move7

dat_next:
	subq.b	#1,al_loop_count(a4)
	bmi	aliens_move7
	move.b	al_loop_start(a4),al_patoff(a4)
	bra	aliens_move7

mve:	move.b	al_x(a4),d4
	move.b	al_y(a4),d5
	move.b	#72,al_y(a4)
	clr.b	al_x(a4)
	bra	aliens_dalg

; ---------------------------------------------------------------------------
; Step alien a4 through its explosion, every other time round.

explosion:
	btst	#0,expldelay(a5)
	bne.s	.expl4
	bsr	alien_on_off		; off with the old picture
	move.b	al_gra(a4),d0
	cmp.b	#GFX_ALIEN,d0
	bcs.s	.expl2
	clr.b	al_gra(a4)		; first frame
	bra.s	.expl3
.expl2	addq.b	#2,d0
	move.b	d0,al_gra(a4)
	cmp.b	#GFX_ALIEN,d0
	bcs.s	.expl3
	clr.b	al_st(a4)		; that was the last
	subq.b	#1,almove(a5)
.expl4	rts
.expl3	bra	alien_on_off

; Movement for each direction. Up, right, down, left, then the diagonals up
; right, down right, down left and up left; at speeds 1 to 6, followed by
; eight in-between angles.
addrelx	dc.b	0,1,0,-1,1,1,-1,-1
	dc.b	0,2,0,-2,2,2,-2,-2
	dc.b	0,3,0,-3,3,3,-3,-3
	dc.b	0,4,0,-4,4,4,-4,-4
	dc.b	0,5,0,-5,5,5,-5,-5
	dc.b	0,6,0,-6,6,6,-6,-6
	dc.b	2,2,-2,-2,2,2,-2,-2
addrely	dc.b	-4,0,4,0,-4,4,4,-4
	dc.b	-8,0,8,0,-8,8,8,-8
	dc.b	-12,0,12,0,-12,12,12,-12
	dc.b	-16,0,16,0,-16,16,16,-16
	dc.b	-20,0,20,0,-20,20,20,-20
	dc.b	-24,0,24,0,-24,24,24,-24
	dc.b	-16,4,16,-4,-4,16,4,-16
	even
