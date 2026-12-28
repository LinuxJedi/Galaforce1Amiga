; The tune player. From MUSIC1.asm.

TUNE_START	equ	0
TUNE_BETWEEN	equ	1
TUNE_OVER	equ	2
TUNE_DEMO_A	equ	3
TUNE_LOST	equ	4
TUNE_ZONE16	equ	5
TUNE_DEMO_B	equ	6
TUNE_DEMO_C	equ	7
TUNE_DEMO_D	equ	8

; Start tune d0. Trashes d0/a0-a1.
start_tune:
	bsr	en_tune
	mulu	#6*4,d0
	lea	tunes,a0
	add.w	d0,a0
	move.w	#$4000,intena(a6)	; the player runs from an interrupt
	lea	tune_ptr(a5),a1
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,a1
	move.b	(a1)+,tune_spd(a5)
	move.b	(a1)+,tune_spd+1(a5)
	move.b	(a1)+,tune_spd+2(a5)
	move.b	(a1)+,tune_spd+3(a5)
	move.l	(a0)+,a1
	move.b	(a1)+,tune_env(a5)
	move.b	(a1)+,tune_env+1(a5)
	move.b	(a1)+,tune_env+2(a5)
	move.l	(a0)+,a1
	move.b	(a1)+,tune_dur(a5)
	move.b	(a1)+,tune_dur+1(a5)
	move.b	(a1)+,tune_dur+2(a5)
	moveq	#1,d0
	move.b	d0,tune_cnt(a5)
	move.b	d0,tune_cnt+1(a5)
	move.b	d0,tune_cnt+2(a5)
	move.w	#$c000,intena(a6)
	rts

stop_tune:
	lea	silence,a0
	move.l	a0,tune_ptr(a5)
	move.l	a0,tune_ptr+4(a5)
	move.l	a0,tune_ptr+8(a5)
	bra	sound_flush

; One 50Hz tick: start any notes that are due.
refresh_tune:
	moveq	#3-1,d7
.rl	lea	tune_cnt(a5),a2
	add.w	d7,a2
	subq.b	#1,(a2)
	bne.s	.noc
	move.w	d7,d1
	lsl.w	#2,d1
	lea	tune_ptr(a5),a3
	add.w	d1,a3
	move.l	(a3),a0
	moveq	#0,d2
	move.b	(a0)+,d2
	beq.s	.noc			; the end
	move.l	a0,(a3)

	moveq	#REST,d0
	and.w	d2,d0
	cmp.w	#REST,d0
	beq.s	.st
	tst.b	sound_flag(a5)
	bpl.s	.st
	subq.l	#8,sp			; make a sound block
	move.w	d7,(sp)
	add.w	#$11,(sp)
	moveq	#0,d1
	move.b	tune_env-tune_cnt(a2),d1
	move.w	d1,2(sp)
	lsl.w	#2,d0
	move.w	d0,4(sp)
	move.b	tune_dur-tune_cnt(a2),d1
	move.w	d1,6(sp)
	move.l	sp,a0
	bsr	sound
	addq.l	#8,sp

.st	lsr.w	#6,d2			; how long until the next one
	lea	tune_spd(a5),a0
	move.b	(a0,d2.w),(a2)
.noc	dbf	d7,.rl
	rts

; Returns d0 = 0 and Z set once every channel has run out of notes.
music_test:
	move.l	tune_ptr(a5),a0
	move.b	(a0),d0
	move.l	tune_ptr+4(a5),a0
	or.b	(a0),d0
	move.l	tune_ptr+8(a5),a0
	or.b	(a0),d0
	rts

	section	data,data

; Notes for the three channels, then speeds, envelopes and note lengths
tunes	dc.l	STRT1,STRT2,STRT3,.spd_start,.env_start,.dur_start
	dc.l	BETW1,BETW2,BETW3,.spd_between,.env_between,.dur_between
	dc.l	OVER1,OVER2,OVER3,.spd_start,.env_over,.dur_start
	dc.l	DEMa1,DEMa2,DEMa3,.spd_demo,.env_demo,.dur_demo
	dc.l	LOST1,LOST2,LOST3,.spd_lost,.env_lost,.dur_lost
	dc.l	ZONE1,ZONE2,ZONE3,.spd_lost,.env_start,.dur_start
	dc.l	DEMa1,DEMa2,silence,.spd_demo,.env_demo,.dur_demo
	dc.l	DEMa2,DEMa3,silence,.spd_demo,.env_demo,.dur_demo
	dc.l	DEMd1,DEMd2,DEMd3,.spd_demo,.env_demo,.dur_demod

.spd_lost	dc.b	5,10,15,20
.spd_between	dc.b	100,96,93,1
.spd_start	dc.b	4,8,12,16
.spd_demo	dc.b	3,6,9,12
.env_lost	dc.b	5,6,7
.env_start	dc.b	6,6,6
.env_between	dc.b	4,4,4
.env_over	dc.b	8,8,8
.env_demo	dc.b	6,6,5
.dur_lost	dc.b	10,1,1
.dur_start	dc.b	5,3,2
.dur_between	dc.b	50,50,50
.dur_demo	dc.b	1,3,10
.dur_demod	dc.b	2,3,14
silence		dc.b	0
	even

	section	code,code
