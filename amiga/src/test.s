; Hooks for test/lockstep.py, only in the TESTMODE build.
;
; The test plays the same script to this port and to the original 6502 code
; and compares them after every pass, so anything that depends on time has to
; go: the tune player and the sound envelopes run from here instead of from
; interrupts, and the keys and the random number generator's outside influence
; are worked out from the pass number. When the passes run out the trace is
; saved as trace.bin.

TRACE_SIZE	equ	vars_traced+16
TEST_SCORE_PASS	equ	400		; when to change the score

; Called from wait_pass, before it draws: note the state the game has reached.
test_trace:
	movem.l	d0-d3/a0-a2,-(sp)
	move.w	test_pass(a5),d0
	cmp.w	test_limit,d0
	bcc	test_done
	move.l	test_ptr(a5),d1
	bne.s	.going
	move.l	#test_buffer,d1
.going	move.l	d1,a1
	move.l	a5,a0
	move.w	#vars_traced-1,d1
.copy	move.b	(a0)+,(a1)+
	dbf	d1,.copy
	move.l	test_sndhash(a5),(a1)+
	move.l	test_scrhash(a5),(a1)+
	move.l	test_volhash(a5),(a1)+
	move.l	test_trails(a5),(a1)+
	move.l	a1,test_ptr(a5)
	movem.l	(sp)+,d0-d3/a0-a2
	rts
test_done:
	bra	quit

; Called at the end of wait_pass, once the buffer has been drawn.
test_nextpass:
	moveq	#7,d0
	and.w	test_pass(a5),d0
	bne.s	.nohash
	tst.b	enhanced(a5)
	bmi.s	.nohash
	bsr	test_hashscreen
.nohash	addq.w	#1,test_pass(a5)
	move.w	test_pass(a5),d0
	lea	test_script,a0
	add.w	d0,d0
	move.w	(a0,d0.w),inputs(a5)
	btst	#IN_VERSION-8,inputs(a5)
	beq.s	.stay
	not.b	wantmode(a5)
.stay
	lsr.w	#1,d0
	mulu	#37,d0
	add.b	#11,d0
	move.b	d0,entropy(a5)
	tst.b	test_cheat
	beq.s	.mortal
	tst.b	lives(a5)
	beq.s	.mortal
	move.b	#3,lives(a5)
.mortal	cmp.w	#TEST_SCORE_PASS,test_pass(a5)
	bne.s	.noscore
	tst.b	test_score
	bmi.s	.noscore
	lea	test_score,a0
	lea	myscore(a5),a1
	moveq	#7-1,d1
.digit	move.b	(a0)+,(a1)+
	dbf	d1,.digit
.noscore	bsr	dem_sound
	bsr	.tick			; the 100Hz tick, twice a pass

; Step the sound along and add what each channel is up to to a hash: volume,
; and pitch if it can be heard.
.tick	bsr	sound_tick
	lea	snd_chan(a5),a0
	move.l	test_volhash(a5),d2
	moveq	#4-1,d1
.chan	moveq	#0,d0
	tst.b	sc_active(a0)
	beq.s	.silent
	move.b	sc_level(a0),d0
	add.b	#64,d0
	lsr.b	#3,d0
	beq.s	.silent
	lsl.w	#8,d0
	move.b	sc_out(a0),d0
.silent	rol.l	#5,d2
	add.w	d0,d2
	lea	sc_SIZEOF(a0),a0
	dbf	d1,.chan
	move.l	d2,test_volhash(a5)
	rts

; Checksum the visible part of the picture just drawn.
test_hashscreen:
	move.l	frontbuf(a5),a0		; wait_pass has already swapped them
	sub.l	#SCR_BIAS-SCR_MARGIN,a0
	moveq	#0,d0
	move.w	#256*3-1,d1
.line	moveq	#10-1,d2
.long	rol.l	#1,d0
	add.l	(a0)+,d0
	dbf	d2,.long
	addq.l	#SCR_WIDTH-40,a0
	dbf	d1,.line
	lea	flashplane+SCR_MARGIN,a0
	moveq	#8-1,d1
.fline	moveq	#10-1,d2
.flong	rol.l	#1,d0
	add.l	(a0)+,d0
	dbf	d2,.flong
	lea	SCR_LINE-40(a0),a0
	dbf	d1,.fline
	move.l	d0,test_scrhash(a5)
	rts

; The enhanced version has just taken everything off buffer a3: it should be
; the same as the background again. Counts the times that it is not.
test_background:
	movem.l	d0/a0-a1,-(sp)
	WAITBLIT
	move.l	a3,a0
	lea	statbuf,a1
	move.w	#256*EN_LINE/16-1,d0
.line	cmpm.l	(a0)+,(a1)+
	bne.s	.differs
	cmpm.l	(a0)+,(a1)+
	bne.s	.differs
	cmpm.l	(a0)+,(a1)+
	bne.s	.differs
	cmpm.l	(a0)+,(a1)+
	dbne	d0,.line
	beq.s	.same
.differs
	addq.l	#1,test_trails(a5)
.same	movem.l	(sp)+,d0/a0-a1
	rts

; Start the first game at the wave the test asked for.
test_restart:
	tst.w	test_wave(a5)
	bne.s	.done
	addq.w	#1,test_wave(a5)
	move.b	test_first,d0
.done	rts

; Mix the four words of sound a0 into a running hash.
test_sound:
	move.l	test_sndhash(a5),d1
	rol.l	#5,d1
	add.w	(a0),d1
	rol.l	#5,d1
	add.w	2(a0),d1
	rol.l	#5,d1
	add.w	4(a0),d1
	rol.l	#5,d1
	add.w	6(a0),d1
	move.l	d1,test_sndhash(a5)
	rts

; Names are typed a key every pass, from a list that has everything in it.
test_getkey:
	moveq	#31,d0
	and.w	test_pass(a5),d0
	move.b	.keys(pc,d0.w),d0
	rts

.keys	dc.b	10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25
	dc.b	KEY_DELETE,KEY_DELETE,7,CHAR_SPACE,KEY_DELETE,0,9,KEY_OTHER
	dc.b	35,KEY_DELETE,KEY_DELETE,KEY_DELETE,KEY_DELETE,26,1,KEY_RETURN

; Save the trace, back under AmigaDOS: the tables that turn pointers into
; numbers, then a record for each pass.
test_save:
	movem.l	d2-d5/a2/a6,-(sp)
	move.l	ExecBase.w,a6
	lea	test_dosname(pc),a1
	moveq	#0,d0
	jsr	_LVOOpenLibrary(a6)
	move.l	d0,a6
	move.l	#test_file,d1
	move.l	#1006,d2		; MODE_NEWFILE
	jsr	-30(a6)			; Open
	move.l	d0,d4
	beq.s	.fail
	move.l	d4,d1
	move.l	#vecwav,d2
	moveq	#16*4,d3
	jsr	-48(a6)			; Write
	move.l	d4,d1
	move.l	#vecpatd,d2
	moveq	#30*4,d3
	jsr	-48(a6)
	move.l	d4,d1
	move.l	#test_buffer,d2
	move.l	test_ptr(a5),d3
	sub.l	d2,d3
	jsr	-48(a6)
	move.l	d4,d1
	jsr	-36(a6)			; Close
.fail	move.l	a6,a1
	move.l	ExecBase.w,a6
	jsr	_LVOCloseLibrary(a6)
	movem.l	(sp)+,d2-d5/a2/a6
	rts

test_dosname	dc.b	"dos.library",0
test_file	dc.b	"trace.bin",0
	even

	section	data,data

test_limit	dc.w	TESTPASSES
test_first	dc.b	TESTWAVE
test_cheat	dc.b	TESTCHEAT
test_score	incbin	"test.inp",0,8		; seven digits, or -1 to leave it
test_script	incbin	"test.inp",8		; a word of IN_ bits a pass

	section	testbss,bss

test_buffer	ds.b	TESTPASSES*TRACE_SIZE

	section	code,code
