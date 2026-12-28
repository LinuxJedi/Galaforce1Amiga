; My ship, collisions, scoring and messages. From ROUT1.asm to ROUT4.asm.

; ---------------------------------------------------------------------------
; Called about once a pass: look at the option keys, and stop everything
; while the game is paused.

pause:	tst.b	music_key(a5)
	beq.s	.nomusic
	clr.b	music_key(a5)
	not.b	music_off(a5)
.nomusic
	bsr	sound_on_off
	btst	#IN_P-8,inputs(a5)
	beq.s	.nopause
	clr.b	pause_flag(a5)
	bsr	sound_flush
.pause1	bsr	wait_pass
	btst	#IN_P-8,inputs(a5)
	bne.s	.pause1
	lea	paustxt,a0
	bsr	prnstr
.pause2	bsr	wait_pass
	btst	#IN_P-8,inputs(a5)
	beq.s	.pause2
.pause3	bsr	wait_pass
	btst	#IN_P-8,inputs(a5)
	bne.s	.pause3
	move.b	#$80,pause_flag(a5)
	lea	paustxt,a0
	bra	prnstr
.nopause
	rts

; Get everything ready for a new life.
rstall:	clr.b	myst(a5)
	clr.b	almove(a5)
	clr.b	procst(a5)
	clr.b	mybullact(a5)
	clr.b	albullact(a5)
	clr.b	bombdel(a5)
	clr.b	initact(a5)
	lea	vars_alien(a5),a0
	moveq	#maxaliens-1,d0
.rst1	clr.b	al_st(a0)
	lea	al_SIZEOF(a0),a0
	dbf	d0,.rst1
	lea	vars_init(a5),a0
	moveq	#maxpatt-1,d0
.rst2	clr.b	in_st(a0)
	lea	in_SIZEOF(a0),a0
	dbf	d0,.rst2
	lea	vars_mybull(a5),a0	; and the bombs, which follow them
	moveq	#mymaxbull+almaxbull-1,d0
.rst3	clr.b	bu_st(a0)
	addq.l	#bu_SIZEOF,a0
	dbf	d0,.rst3
	move.b	#38,myx(a5)
	move.b	#227,myy(a5)
seed_rnd:
	ifd	TESTMODE
	move.l	#$005b3d00,d0
	else
	moveq	#0,d0
	move.b	vhposr(a6),d0
	lsl.w	#8,d0
	move.b	frames+1(a5),d0
	lsl.l	#8,d0
	endif
	move.b	entropy(a5),d0
	or.l	#$00010101,d0
	move.l	d0,rnd(a5)
	rts

; Every 16th time through, look at the S and K keys.
sound_on_off:
	addq.b	#1,counter_sound(a5)
	moveq	#15,d0
	and.b	counter_sound(a5),d0
	bne.s	sound_exit
	bsr.s	key_joy
	btst	#IN_S,inputs+1(a5)
	beq.s	sound_exit
	bsr.s	display_sound_status
	eor.b	#CHAR_S^CHAR_Q,sound_letter
	eor.b	#$80,sound_flag(a5)
	bsr	sound_flush
display_sound_status:
	lea	letter_S_Q,a0
	bra	prnstr

key_joy:
	btst	#IN_K-8,inputs(a5)
	beq.s	sound_exit
	bsr.s	display_key_joy_status
	eor.b	#CHAR_J^CHAR_K,key_joy_letter
	move.b	key_joy_flag(a5),d0
	eor.b	#$80,d0
key_joy2:
	move.b	d0,key_joy_flag(a5)
display_key_joy_status:
	lea	letter_K_J,a0
	bra	prnstr
sound_exit:
	rts

; ---------------------------------------------------------------------------
; Has anything hit anything?

collision:
	tst.b	myst(a5)
	bpl.s	.collis2
	rts
.collis2
	moveq	#0,d7
	move.b	aliensm1(a5),d7
	move.w	d7,d0
	lsl.w	#4,d0
	lea	vars_alien(a5,d0.w),a4
.coll1	move.b	al_st(a4),d0
	bmi.s	.coll2
.coll3	lea	-al_SIZEOF(a4),a4
	dbf	d7,.coll1
	bra	aliensbombs

.coll2	btst	#0,d0			; already exploding
	bne.s	.coll3

	; Has it run into me?
	move.b	al_y(a4),d0
	sub.b	myy(a5),d0
	bcs.s	.coll4
	cmp.b	#alheight,d0
	bcc.s	.check_bomb
	bra.s	.coll_xcoord
.coll4	move.b	myy(a5),d0
	addq.b	#1,d0
	sub.b	al_y(a4),d0
	cmp.b	#myheight,d0
	bcc.s	.check_bomb
.coll_xcoord
	move.b	al_x(a4),d0
	sub.b	myx(a5),d0
	bcs.s	.coll5
	cmp.b	#mywidth,d0
	bcc.s	.check_bomb
	bra	crash
.coll5	not.b	d0			; myx - al_x - 1: a near miss on
	cmp.b	#alwidth,d0		; this side is a hit, as on the BBC
	bcs	crash

	; Has one of my bullets hit it?
.check_bomb
	lea	vars_mybull+(mymaxbull-1)*bu_SIZEOF(a5),a3
	moveq	#mymaxbull-1,d6
.chkalbull
	tst.b	bu_st(a3)
	bmi.s	.cab1
.cab2	subq.l	#bu_SIZEOF,a3
	dbf	d6,.chkalbull
	bra.s	.coll3

.cab1	move.b	al_y(a4),d0
	sub.b	bu_y(a3),d0
	bcs.s	.cab2
	cmp.b	#alheight,d0
	bcc.s	.cab2
	move.b	bu_x(a3),d0
	sub.b	al_x(a4),d0
	bcs.s	.cab2
	cmp.b	#alwidth,d0
	bcc.s	.cab2

	clr.b	bu_st(a3)		; crash2
	move.b	bu_x(a3),d0
	move.b	bu_y(a3),d1
	bsr	draw_bullet
	subq.b	#1,mybullact(a5)
	subq.b	#1,al_count(a4)
	bne.s	.cab2
	or.b	#1,al_st(a4)
	bsr	add_to_score
	bsr	expsnd
	bra.s	.cab2

; Have any of the aliens' bombs hit me?
aliensbombs:
	lea	vars_albull+(almaxbull-1)*bu_SIZEOF(a5),a3
	moveq	#almaxbull-1,d6
.albom1	tst.b	bu_st(a3)
	bmi.s	.albom3
.albom2	subq.l	#bu_SIZEOF,a3
	dbf	d6,.albom1
	rts

.albom3	move.b	myy(a5),d0
	sub.b	bu_y(a3),d0
	bcs.s	.albom2
	cmp.b	#myheight,d0
	bcc.s	.albom2
	move.b	bu_x(a3),d0
	sub.b	myx(a5),d0
	bcs.s	.albom2
	cmp.b	#mywidth,d0
	bcc.s	.albom2

	clr.b	bu_st(a3)		; crash3
	move.b	bu_x(a3),d0
	move.b	bu_y(a3),d1
	bsr	draw_bomb
	subq.b	#1,albullact(a5)

; I have had it. Everything on screen goes up at once, and one more alien
; slot is borrowed to blow up the ship.
crash:	or.b	#$80,myst(a5)
	clr.b	ship_on(a5)
	bsr	en_crash
	lea	vars_alien(a5),a0
	moveq	#maxaliens-1,d0
.iym_dead1
	or.b	#1,al_st(a0)
	lea	al_SIZEOF(a0),a0
	dbf	d0,.iym_dead1
	addq.b	#1,aliens(a5)
	addq.b	#1,aliensm1(a5)
	moveq	#0,d0
	move.b	aliensm1(a5),d0
	lsl.w	#4,d0
	lea	vars_alien(a5,d0.w),a0
	move.b	#$81,al_st(a0)
	move.b	myy(a5),al_y(a0)
	move.b	myx(a5),al_x(a0)
	move.b	#GFX_SHIP,al_gra(a0)

expsnd:	lea	.exps1(pc),a0
	bsr	mksound
	lea	.exps2(pc),a0
	bra	mksound

; Noise that takes its pitch from channel 1, and a silent slide on channel 1
; to drive it.
.exps1	dc.w	$10,-15,7,4
.exps2	dc.w	$11,1,150,4

; ---------------------------------------------------------------------------
; Move my ship.

move_my_base:
	tst.b	myst(a5)
	bpl.s	.ok_to_move
	rts
.ok_to_move
	bsr	process_demo
	moveq	#0,d3			; bit 1 left, bit 0 right
	moveq	#0,d4			; bit 1 up, bit 0 down
	tst.b	demo_flag(a5)
	bpl.s	.manual_control
	moveq	#1,d3
	tst.b	demo_direction(a5)
	bpl.s	.possible_move
	moveq	#2,d3
	bra.s	.possible_move

.manual_control
	move.w	inputs(a5),d0
	tst.b	key_joy_flag(a5)
	bmi.s	.use_keyboard
	lsr.w	#IN_JLEFT-8,d0
	lsr.w	#8,d0
.use_keyboard				; the bits are now left, right, up, down
	moveq	#3,d3
	and.w	d0,d3
	move.b	.swap(pc,d3.w),d3
	lsr.w	#2,d0
	moveq	#3,d4
	and.w	d0,d4
	move.b	.swap(pc,d4.w),d4

.possible_move
	move.b	myx(a5),d5
	move.b	myy(a5),d6
	move.b	d5,d0
	add.b	.key_press_relx(pc,d3.w),d0
	cmp.b	#75,d0
	bcc.s	.bad_x_position
	move.b	d0,myx(a5)
.bad_x_position
	move.b	d6,d0
	add.b	.key_press_rely(pc,d4.w),d0
	cmp.b	#165,d0
	bcs.s	.bad_y_pos
	cmp.b	#235,d0
	bcc.s	.bad_y_pos
	move.b	d0,myy(a5)
.bad_y_pos
	cmp.b	myx(a5),d5
	bne.s	.ship_has_moved
	cmp.b	myy(a5),d6
	bne.s	.ship_has_moved
	eor.b	#$80,demo_direction(a5)	; the demo turns at the edges
	rts
.ship_has_moved
	move.b	d5,d0
	move.b	d6,d1
	moveq	#GFX_SHIP,d2
	bsr	draw_sprite
	move.b	myx(a5),d0
	move.b	myy(a5),d1
	moveq	#GFX_SHIP,d2
	bra	draw_sprite

.swap		dc.b	0,2,1,3
.key_press_rely	dc.b	0,3,-3,0
.key_press_relx	dc.b	0,1,-1,0
	even

; ---------------------------------------------------------------------------
; Scoring. Scores are a digit to a byte.

SCORE_ADDR	equ	$3120		; last digit of my score
HISCORE_ADDR	equ	$3198		; first digit of the high score

; Print digit d1 (0-6 mine, 7-13 the high score) at BBC address d3.
; Preserves everything but d0/a0-a1.
print_scores:
	movem.l	d1-d4/a2,-(sp)
	moveq	#0,d0
	lea	score_base(a5),a0
	move.b	(a0,d1.w),d0
	lea	digits(a5),a0
	move.b	d0,(a0,d1.w)
	move.w	digitstale(a5),d2
	bset	d1,d2
	move.w	d2,digitstale(a5)
	bsr.s	draw_digit
	movem.l	(sp)+,d1-d4/a2
	rts

; Draw digit d0 at BBC address d3. Trashes d0/a0-a1.
draw_digit:
	tst.b	enhanced(a5)
	bmi.s	.enhanced
	movem.l	d1-d4/a2,-(sp)
	mulu	#24,d0
	lea	bbcdigits,a2
	add.w	d0,a2
	moveq	#24-1,d4
.pscore1
	move.w	d3,d0
	move.b	(a2)+,d1
	bsr	store_byte
	addq.w	#1,d3
	dbf	d4,.pscore1
	movem.l	(sp)+,d1-d4/a2
.enhanced
	rts

init_score:
	bsr	reset_score_to_0
; Print the high score without its leading zeros.
poke_hi_scr:
	move.w	#HISCORE_ADDR,d3
	moveq	#7,d1
	moveq	#0,d2			; set once there has been a digit
	lea	hiscore(a5),a2
.inscr1	tst.b	(a2)+
	bne.s	.inscr2
	tst.b	d2
	beq.s	.inscr3
.inscr2	moveq	#1,d2
	bsr.s	print_scores
.inscr3	add.w	#24,d3
	addq.w	#1,d1
	cmp.w	#14,d1
	bne.s	.inscr1
	rts

; Score for shooting alien a4. Trashes d0-d3/a0-a2.
add_to_score:
	moveq	#0,d0
	move.b	al_gra(a4),d0
	sub.b	#GFX_ALIEN,d0
	lsr.b	#1,d0
	move.b	.alien_score(pc,d0.w),d2
	move.w	#SCORE_ADDR,d3
	moveq	#5,d1
	lea	myscore+6(a5),a2
.addscr2
	sub.w	#24,d3
	add.b	-(a2),d2
	cmp.b	#10,d2
	bcs.s	.addscr3
	sub.b	#10,d2
	move.b	d2,(a2)
	bsr	print_scores
	moveq	#1,d2			; carry one
	subq.w	#1,d1
	bpl.s	.addscr2
	bra.s	reset_score_to_0
.addscr3
	move.b	d2,(a2)
	cmp.w	#2,d1
	bne.s	.not_ten_thousands
	tst.b	extra_life_flag(a5)
	bmi.s	.not_ten_thousands
	cmp.b	#2,d2			; extra life at 20000
	bne.s	.not_ten_thousands
	or.b	#$80,extra_life_flag(a5)
	movem.w	d1/d3,-(sp)
	bsr	liveson
	addq.b	#1,lives(a5)
	bsr	liveson
	lea	.xlife(pc),a0
	bsr	mksound
	movem.w	(sp)+,d1/d3
.not_ten_thousands
	bra	print_scores

.xlife	dc.w	$13,3,129,30

.alien_score				; in tens
	dc.b	2,2,2,2,4,8,4,4,6,8,8,8

check_new_high:
	tst.b	demo_flag(a5)
	bmi.s	.not_new_high
	lea	myscore(a5),a0
	lea	hiscore(a5),a1
	moveq	#7-1,d1
.new_high1
	move.b	(a0)+,d0
	cmp.b	(a1)+,d0
	dbne	d1,.new_high1
	bls.s	.not_new_high
	subq.l	#1,a0
	subq.l	#1,a1
.copy_to_high
	move.b	(a0)+,(a1)+
	dbf	d1,.copy_to_high
.not_new_high
	rts

reset_score_to_0:
	lea	myscore(a5),a0
	moveq	#7-1,d0
.zero_my_score
	clr.b	(a0)+
	dbf	d0,.zero_my_score
	moveq	#-1,d0
	move.l	d0,digits(a5)
	move.w	d0,digits+4(a5)
	or.w	#$3f,digitstale(a5)
	tst.b	enhanced(a5)
	bmi.s	.enhanced
	move.w	#SCORE_ADDR-6*24,d3
	move.w	#6*24-1,d2
.clr_score_screen
	move.w	d3,d0
	moveq	#0,d1
	bsr	store_byte
	addq.w	#1,d3
	dbf	d2,.clr_score_screen
.enhanced
	move.w	#SCORE_ADDR,d3
	moveq	#6,d1
	bra	print_scores

; ---------------------------------------------------------------------------
; Announce the wave, and give me some time to move before it starts.

message_loop:
	moveq	#0,d0
	move.b	curwave(a5),d0
	addq.b	#1,d0
	moveq	#-1,d1
.sub10	addq.b	#1,d1
	sub.b	#10,d0
	bcc.s	.sub10
	add.b	#10,d0
	move.b	d1,wave_text
	move.b	d0,wave_text+1
	lea	entering_wave,a0
	bsr	prnstr
	moveq	#0,d0
	bsr	completion_message
	clr.b	msgcount(a5)
.wait_loop
	bsr	wait_pass
	bsr.s	escape
	tst.b	myst(a5)
	bmi.s	.esc_exit
	bsr	move_my_base
	bsr	movestars
	bsr	rand
	bsr	process_my_bombs
	bsr	pause
	subq.b	#1,msgcount(a5)
	bne.s	.wait_loop
.esc_exit
	moveq	#-1,d0
	bsr	completion_message
	lea	entering_wave,a0
	bra	prnstr

; Put the title screen up, or take it off again.
end_message:
	bsr	title
	lea	myname,a0
	bsr	prnstr
	lea	pressspace,a0
	bsr	prnstr
	lea	copyr,a0
	bsr	prnstr
	lea	pressspace2,a0
	bra	prnstr

; ESC gives up the game. In the demo, SPACE or fire stops it and ESC leaves
; altogether, as it does on the title screen.
escape:	tst.b	demo_flag(a5)
	bpl.s	.not_demomode
	ifnd	TESTMODE
	tst.b	quitflag(a5)
	bne	quit
	endif
	bsr.s	chk_spc_fire
	bne.s	.test_if_already_dead
	rts
.not_demomode
	btst	#IN_ESC,inputs+1(a5)
	beq.s	.no_escape
.test_if_already_dead
	tst.b	myst(a5)
	bmi.s	.no_escape
	bsr	liveson
	clr.b	lives(a5)
	bra	crash
.no_escape
	rts

game_over_loop:
	tst.b	demo_flag(a5)
	bmi.s	.no_game_over
	moveq	#TUNE_OVER,d0
	bsr	start_tune
	lea	gameover,a0
	bsr	prnstr
.game_over2
	bsr	wait_pass
	bsr	movestars
	bsr	pause
	bsr	music_test
	bne.s	.game_over2
	lea	gameover,a0
	bra	prnstr
.no_game_over
	rts

; Returns d0 = 1 for SPACE, 2 for the joystick button, or 0 and Z set.
chk_spc_fire:
	moveq	#1,d0
	btst	#IN_SPACE,inputs+1(a5)
	bne.s	.pressed
	moveq	#2,d0
	btst	#IN_JFIRE-8,inputs(a5)
	bne.s	.pressed
	moveq	#0,d0
.pressed
	tst.b	d0
	rts

; Every 16 waves there is a message, shown once: d0 is 0 to put it up and -1
; to take it down.
completion_message:
	move.b	curwave(a5),d1
	moveq	#15,d2
	and.b	d1,d2
	bne.s	.exit_compl
	lsr.b	#4,d1
	beq.s	.exit_compl
	tst.b	sixteen_flag(a5)
	bmi.s	.exit_compl
	cmp.b	#4,d1
	bcc.s	.exit_compl
	tst.b	d0
	beq.s	.not_second_call
	st	sixteen_flag(a5)
.not_second_call
	and.w	#3,d1
	subq.w	#1,d1
	add.w	d1,d1
	add.w	d1,d1
	lea	.messages(pc),a0
	move.l	(a0,d1.w),a0
	bra	prnstr
.exit_compl
	rts
.messages
	dc.l	finish1,finish2,finish3
