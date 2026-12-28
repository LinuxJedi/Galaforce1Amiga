; Start up, the title screen and the main loop. From INIT.asm.

exec:	bsr	stop_tune
	move.b	#3,hiscore+2(a5)
	lea	highval(pc),a0
	lea	hsnum(a5),a1
	move.w	#8*7+8*10-1,d0
.scores	move.b	(a0)+,(a1)+
	dbf	d0,.scores
	bsr	seed_rnd
	bsr	starinit
	lea	SCRtext,a0
	bsr	prnstr
	lea	HItext,a0
	bsr	prnstr
	move.b	#$80,d0
	move.b	d0,sound_flag(a5)
	move.b	d0,pause_flag(a5)
	move.b	d0,key_joy_flag(a5)
	bsr	display_sound_status
	bsr	display_key_joy_status
	bsr	init_score
	bsr	wait_for_space

; Start a game, or the demo, at wave d0.

restart:
	ifd	TESTMODE
	bsr	test_restart
	endif
	move.b	d0,curwave(a5)
	st	game_on(a5)
	moveq	#3,d0
	move.b	d0,lives(a5)
	move.b	d0,sixteen_flag(a5)	; positive: may be shown
	move.b	d0,extra_life_flag(a5)
	bsr	set_wave
	bsr	flagson
	st	tune_on(a5)
	tst.b	demo_flag(a5)
	bmi.s	.no_st_tune
	moveq	#TUNE_START,d0
	bsr	start_tune
.no_st_tune
	clr.b	wavoff(a5)
	move.b	#process,aliens(a5)
	move.b	#process-1,aliensm1(a5)
	bsr	init_score
	bra.s	first_life

next_life:
	bsr	liveson			; take the old number off
	move.l	wavbase(a5),a0
	move.b	(a0),d0
	move.b	d0,aliens(a5)
	subq.b	#1,d0
	move.b	d0,aliensm1(a5)
	subq.b	#1,wavoff(a5)		; same formation again
	subq.b	#1,lives(a5)
	bne.s	first_life
	lea	lstman(pc),a0
	bsr	mksound
first_life:
	bsr	liveson
	bsr	rstall
	move.b	myx(a5),d0
	move.b	myy(a5),d1
	moveq	#GFX_SHIP,d2
	bsr	draw_sprite
	st	ship_on(a5)
	bsr	message_loop

main_loop:
	bsr	wait_pass
	addq.b	#1,counter(a5)
	bsr	escape
	bsr	rand
	bsr	move_my_base
	bsr	movestars
	bsr	init_new_aliens
	bsr	move_the_aliens
	bsr	process_my_bombs
	bsr	process_aliens_bombs
	bsr	collision

	tst.b	myst(a5)		; carry on until I am dead and
	bpl.s	main_loop		; everything has finished exploding
	tst.b	almove(a5)
	bpl.s	main_loop
	move.b	albullact(a5),d0
	or.b	mybullact(a5),d0
	bne.s	main_loop
	bsr	die_loop
	tst.b	lives(a5)
	bne	next_life

	bsr	check_new_high
	bsr	poke_hi_scr
	bsr	game_over_loop
	clr.b	game_on(a5)
	bsr	ahigh
	bsr	wait_for_space
	move.b	d0,-(sp)
	bsr	flagson			; take the old flags off
	move.b	(sp)+,d0
	bra	restart

; ---------------------------------------------------------------------------
; Show the title and the high scores in turn until someone wants to play.
; Returns the wave to start at in d0: 0, or a random one for the demo.

wait_for_space:
	clr.b	quitflag(a5)
	bsr	end_message
	clr.b	counter(a5)
.space_loop
	bsr	srlp
	addq.b	#1,counter(a5)
	beq.s	.hsclp
	bsr	chk_spc_fire
	beq.s	.space_loop
	move.w	d0,-(sp)
	bsr	end_message

.jkch	bsr	display_key_joy_status
	moveq	#CHAR_K,d1		; SPACE plays from the keyboard,
	moveq	#-1,d0			; fire from the joystick
	cmp.w	#1,(sp)+
	beq.s	.set_kbd_negative
	moveq	#CHAR_J,d1
	moveq	#0,d0
.set_kbd_negative
	move.b	d1,key_joy_letter
	bsr	key_joy2
	clr.b	demo_flag(a5)
	moveq	#0,d0
	rts

.hsclp	bsr	end_message
	bsr	pht
.hscl2	bsr	srlp
	addq.b	#1,counter(a5)
	beq.s	.into_demo
	bsr	chk_spc_fire
	beq.s	.hscl2
	move.w	d0,-(sp)
	bsr	pht
	bra.s	.jkch

.into_demo
	bsr	pht
	st	demo_flag(a5)
	st	demo_count(a5)
	clr.b	dem_section(a5)
	bsr	rand
	and.b	#7,d0
	rts

; Every so often the demo's ship changes its mind.
process_demo:
	tst.b	demo_flag(a5)
	bpl.s	.not_in_demo
	subq.b	#1,demo_count(a5)
	bpl.s	.not_in_demo
	move.b	rnd+2(a5),d0
	move.b	d0,demo_direction(a5)
	and.b	#15,d0
	add.b	#10,d0
	move.b	d0,demo_count(a5)
.not_in_demo
	rts

; ---------------------------------------------------------------------------
; Keeps the tunes going, 50 times a second. While nothing else is playing
; the demo works its way through its own.

dem_sound:
	tst.b	tune_on(a5)
	beq.s	.ex_dem
	tst.b	pause_flag(a5)
	bpl.s	.ex_dem
	bsr	refresh_tune
	bsr	music_test
	bne.s	.ex_dem
	subq.b	#1,dem_section(a5)
	bpl.s	.not_new_tune
	move.b	#7,dem_section(a5)
.not_new_tune
	tst.b	demo_flag(a5)
	bpl.s	.ex_dem
	moveq	#0,d1
	move.b	dem_section(a5),d1
	moveq	#0,d0
	move.b	.dem_table(pc,d1.w),d0
	bsr	start_tune
	bra	refresh_tune
.ex_dem	rts

.dem_table				; last first
	dc.b	TUNE_DEMO_D,TUNE_DEMO_D,TUNE_DEMO_C,TUNE_DEMO_C
	dc.b	TUNE_DEMO_B,TUNE_DEMO_B,TUNE_DEMO_A,TUNE_DEMO_A

; Let the stars drift while the tune for losing a life plays out.
die_loop:
	tst.b	demo_flag(a5)
	bmi.s	.dl1
	moveq	#TUNE_LOST,d0
	bsr	start_tune
.dl2	bsr	wait_pass
	bsr	movestars
	bsr	pause
	bsr	music_test
	bne.s	.dl2
.dl1	rts

lstman	dc.w	$13,9,160,50

; One pass of the title screen.
srlp:	bsr	wait_pass
	ifnd	TESTMODE
	tst.b	quitflag(a5)
	bne	quit
	endif
	bsr	movestars
	bra	pause

; The high scores to start with (DOWN.asm): values, then names
highval	dc.b	0,0,3,0,0,0,0
	dc.b	0,0,2,5,0,0,0
	dc.b	0,0,2,0,0,0,0
	dc.b	0,0,1,5,0,0,0
	dc.b	0,0,1,0,0,0,0
	dc.b	0,0,0,5,0,0,0
	dc.b	0,0,0,3,0,0,0
	dc.b	0,0,0,1,0,0,0
	rept	8			; SUPERIOR
	dc.b	28,30,25,14,27,18,24,27,38,38
	endr
	even
