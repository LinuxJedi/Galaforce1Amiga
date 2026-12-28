; The enhanced version's sound: a player for ../assets/galaforce.mod and the
; sampled effects.
;
; The BBC's tunes still run underneath, silently, as the game waits for some
; of them to finish. When it starts one, en_tune puts on something to suit.
;
; Paula has to be left alone for a moment between stopping a sample and
; starting another. Rather than wait, the vertical blank interrupt stops the
; channels, and the Copper interrupts again a few lines later to start them
; and once more to say what comes after the sample.

		rsreset			; a channel
mc_start	rs.l	1		; sample to start
mc_len		rs.w	1
mc_per		rs.w	1
mc_loop		rs.l	1		; what to play after it
mc_looplen	rs.w	1
mc_vol		rs.w	1		; the music's volume
mc_inst		rs.w	1
mc_fxleft	rs.w	1		; frames until an effect is over
mc_fxvol	rs.w	1
mc_fxpri	rs.b	1
mc_go		rs.b	1		; start this at the next chance
mc_quiet	rs.b	1		; nothing from the music just now
		rs.b	1
mc_SIZEOF	rs.b	0

MOD_HEADERS	equ	20		; offsets in a module
MOD_ORDER	equ	952
MOD_PATTERN	equ	1084
MOD_INSTS	equ	31
in_len		equ	22		; and in a sample's header there
in_vol		equ	25
in_loop		equ	26
in_looplen	equ	28

; ---------------------------------------------------------------------------

; Once, at the start: find the samples.
init_ensound:
	lea	module+MOD_HEADERS,a0
	lea	instruments,a1
	move.l	#modsamples,d1
	moveq	#MOD_INSTS-1,d2
.inst	move.l	d1,(a1)+
	moveq	#0,d0
	move.w	in_len(a0),d0
	add.l	d0,d0
	add.l	d0,d1
	lea	30(a0),a0
	dbf	d2,.inst
	rts

; Take Paula over from the original's sounds, with interrupts off.
en_sound_on:
	lea	mus_chan,a0
	moveq	#4*mc_SIZEOF/4-1,d0
.clear	clr.l	(a0)+
	dbf	d0,.clear
	clr.l	mus_on(a5)		; and mus_loop
	clr.b	mus_due(a5)
	clr.b	mus_jingle(a5)
	st	mus_song(a5)
	lea	aud0lc(a6),a0
	moveq	#4-1,d0
.quiet	move.w	#0,aud_vol(a0)
	lea	16(a0),a0
	dbf	d0,.quiet
	rts

; ---------------------------------------------------------------------------
; The game has started one of its own tunes, d0. Preserves everything.

en_tune:
	tst.b	enhanced(a5)
	bpl.s	.out
	movem.l	d0/d4,-(sp)
	and.w	#15,d0
	cmp.w	#TUNE_BETWEEN,d0
	bne.s	.music
	moveq	#SFX_WARP,d4
	bsr	en_effect
.music	move.b	.jingles(pc,d0.w),d0
	beq.s	.none
	move.b	d0,mus_due(a5)
.none	movem.l	(sp)+,d0/d4
.out	rts

.jingles				; plus one, or 0 to carry on
	dc.b	SONG_START+1,0,SONG_OVER+1,0
	dc.b	SONG_LOST+1,SONG_ZONE16+1,0,0,0
	even

; It has made sound a0. Preserves everything.
en_sound:
	tst.b	enhanced(a5)
	bpl.s	.out
	movem.l	d0/d4/a1,-(sp)
	lea	.sounds(pc),a1
.next	move.w	(a1)+,d4
	bmi.s	.none			; only a note
	move.l	(a1)+,d0
	cmp.l	(a0),d0
	bne.s	.next
	bsr.s	en_effect
.none	movem.l	(sp)+,d0/d4/a1
.out	rts

.sounds	dc.w	SFX_FIRE,$12,2
	dc.w	SFX_BLAST,$10,-15
	dc.w	SFX_BEEP,$13,-15
	dc.w	SFX_EXTRA_LIFE,$13,3
	dc.w	SFX_LAST_LIFE,$13,9
	dc.w	-1

; Play effect d4, unless something more important has its channel. Not from
; an interrupt. Preserves everything.
en_effect:
	tst.b	enhanced(a5)
	bpl.s	.out
	tst.b	sound_flag(a5)
	bpl.s	.out
	tst.b	demo_flag(a5)
	bmi.s	.out
	movem.l	d0-d2/a0-a2,-(sp)
	move.w	d4,d0
	mulu	#10,d0
	lea	effects,a0
	add.w	d0,a0
	move.w	d4,d0
	add.w	d0,d0
	add.w	d0,d0
	lea	.where(pc,d0.w),a1
	move.b	(a1)+,d2		; importance
	bsr.s	.play
	bsr.s	.play
	movem.l	(sp)+,d0-d2/a0-a2
.out	rts

.play	moveq	#0,d1
	move.b	(a1)+,d1		; channel
	bmi.s	.skip
	mulu	#mc_SIZEOF,d1
	lea	mus_chan,a2
	add.w	d1,a2
	cmp.b	mc_fxpri(a2),d2
	bcs.s	.skip
	move.w	#$4000,intena(a6)
	move.b	d2,mc_fxpri(a2)
	move.l	(a0),d0
	add.l	#sfxdata,d0
	move.l	d0,mc_start(a2)
	move.w	4(a0),mc_len(a2)
	move.w	6(a0),mc_per(a2)
	move.w	8(a0),mc_fxvol(a2)
	move.l	#nosprite,mc_loop(a2)
	move.w	#1,mc_looplen(a2)
	move.w	4(a0),d0
	mulu	6(a0),d0
	divu	#35469,d0		; words times period in a 50th
	addq.w	#2,d0
	move.w	d0,mc_fxleft(a2)
	st	mc_go(a2)
	move.w	#$c000,intena(a6)
.skip	rts

.where	dc.b	2,2,-1,0		; fire
	dc.b	4,3,-1,0		; blast
	dc.b	6,3,2,0			; ship blast, on both sides
	dc.b	3,2,-1,0		; hit
	dc.b	1,2,-1,0		; bomb
	dc.b	7,1,-1,0		; extra life
	dc.b	7,1,-1,0		; last life
	dc.b	5,1,-1,0		; beep
	dc.b	4,1,-1,0		; warp
	even

; ---------------------------------------------------------------------------
; Every vertical blank.

en_music:
	move.b	pause_flag(a5),d0
	and.b	sound_flag(a5),d0
	bmi.s	.on
	lea	aud0lc(a6),a1
	moveq	#4-1,d7
.mute	move.w	#0,aud_vol(a1)
	lea	16(a1),a1
	dbf	d7,.mute
	rts

.on	bsr	choose_song
	tst.b	mus_song(a5)
	bmi.s	.nomusic
	subq.b	#1,mus_tick(a5)
	bne.s	.nomusic
	bsr	next_row
	move.b	mus_speed(a5),mus_tick(a5)
.nomusic
	lea	mus_chan,a4
	lea	aud0lc(a6),a1
	moveq	#1,d5			; DMA bit
	moveq	#4-1,d7
.channel
	tst.w	mc_fxleft(a4)
	beq.s	.nofx
	move.w	mc_fxvol(a4),d0
	subq.w	#1,mc_fxleft(a4)
	bne.s	.volume
	clr.b	mc_fxpri(a4)		; over: wait for the next note
	st	mc_quiet(a4)
.nofx	moveq	#0,d0
	tst.b	mc_quiet(a4)
	bne.s	.volume
	move.w	mc_vol(a4),d0
.volume	move.w	d0,aud_vol(a1)
	tst.b	mc_go(a4)
	beq.s	.next
	clr.b	mc_go(a4)
	move.w	d5,dmacon(a6)		; stop it now, start it later
	or.w	d5,mus_on(a5)
	move.l	mc_start(a4),(a1)
	move.w	mc_len(a4),aud_len(a1)
	move.w	mc_per(a4),aud_per(a1)
.next	add.w	d5,d5
	lea	mc_SIZEOF(a4),a4
	lea	16(a1),a1
	dbf	d7,.channel
	rts

; At the Copper's interrupts.
en_restart:
	move.w	mus_on(a5),d0
	beq.s	.started
	clr.w	mus_on(a5)
	move.w	d0,mus_loop(a5)
	or.w	#$8000,d0
	move.w	d0,dmacon(a6)
	rts
.started
	move.w	mus_loop(a5),d0
	beq.s	.none
	clr.w	mus_loop(a5)
	lea	mus_chan,a4
	lea	aud0lc(a6),a1
	moveq	#4-1,d7
.channel
	lsr.w	#1,d0
	bcc.s	.next
	move.l	mc_loop(a4),(a1)
	move.w	mc_looplen(a4),aud_len(a1)
.next	lea	mc_SIZEOF(a4),a4
	lea	16(a1),a1
	dbf	d7,.channel
.none	rts

; ---------------------------------------------------------------------------
; Decide what ought to be playing.

choose_song:
	moveq	#0,d0
	move.b	mus_due(a5),d0
	beq.s	.nojingle
	clr.b	mus_due(a5)
	st	mus_jingle(a5)
	subq.b	#1,d0
	bra.s	.start
.nojingle
	tst.b	mus_jingle(a5)
	bne.s	.same
	moveq	#-1,d0
	tst.b	music_off(a5)
	bne.s	.chosen
	moveq	#SONG_THEME,d0
	tst.b	game_on(a5)
	beq.s	.chosen
	tst.b	demo_flag(a5)
	bmi.s	.chosen
	moveq	#SONG_GAME,d0
.chosen	cmp.b	mus_song(a5),d0
	bne.s	.start
.same	rts

.start	move.b	d0,mus_song(a5)
	move.b	d0,mus_pos(a5)
	clr.b	mus_row(a5)
	move.b	#1,mus_tick(a5)
	move.b	#6,mus_speed(a5)
all_quiet:
	lea	mus_chan,a4
	moveq	#4-1,d7
.quiet	st	mc_quiet(a4)
	lea	mc_SIZEOF(a4),a4
	dbf	d7,.quiet
	rts

; Play the next row of the module. It does as much of the ProTracker format
; as mkmusic.py uses: set volume, jump, and set speed.

next_row:
	lea	module,a3
	moveq	#0,d0
	move.b	mus_pos(a5),d0
	lea	MOD_ORDER(a3),a0
	move.b	(a0,d0.w),d0
	moveq	#10,d1
	lsl.l	d1,d0
	lea	MOD_PATTERN(a3),a2
	add.l	d0,a2
	moveq	#0,d0
	move.b	mus_row(a5),d0
	lsl.w	#4,d0
	add.w	d0,a2
	addq.b	#1,mus_row(a5)
	cmp.b	#64,mus_row(a5)
	bne.s	.notend
	clr.b	mus_row(a5)
	addq.b	#1,mus_pos(a5)
.notend
	lea	mus_chan,a4
	moveq	#4-1,d7
.channel
	movem.w	(a2)+,d0-d1
	move.w	d0,d2			; sample number, in two halves
	lsr.w	#8,d2
	and.w	#$f0,d2
	move.w	d1,d3
	rol.w	#4,d3
	and.w	#$0f,d3
	or.w	d3,d2
	beq.s	.noinst
	move.w	d2,mc_inst(a4)
	bsr	.header
	moveq	#0,d3
	move.b	in_vol(a0),d3
	move.w	d3,mc_vol(a4)
.noinst
	and.w	#$fff,d0		; period
	beq.s	.nonote
	tst.w	mc_fxleft(a4)
	bne.s	.nonote
	move.w	d0,mc_per(a4)
	move.w	mc_inst(a4),d2
	bsr	.header
	add.w	d2,d2
	add.w	d2,d2
	lea	instruments-4,a1
	move.l	(a1,d2.w),d3
	move.l	d3,mc_start(a4)
	move.w	in_len(a0),mc_len(a4)
	move.w	in_looplen(a0),d2
	move.w	d2,mc_looplen(a4)
	cmp.w	#1,d2
	bls.s	.noloop
	moveq	#0,d2
	move.w	in_loop(a0),d2
	add.l	d2,d2
	add.l	d2,d3
	bra.s	.loop
.noloop	move.l	#nosprite,d3
	move.w	#1,mc_looplen(a4)
.loop	move.l	d3,mc_loop(a4)
	st	mc_go(a4)
	clr.b	mc_quiet(a4)
.nonote
	moveq	#0,d2
	move.b	d1,d2			; parameter
	and.w	#$f00,d1
	cmp.w	#$c00,d1
	bne.s	.novol
	move.w	d2,mc_vol(a4)
.novol	cmp.w	#$b00,d1
	bne.s	.nojump
	move.b	d2,mus_pos(a5)
	clr.b	mus_row(a5)
.nojump	cmp.w	#$f00,d1
	bne.s	.nospeed
	move.b	d2,mus_speed(a5)
	bne.s	.nospeed
	st	mus_song(a5)		; the end
	clr.b	mus_jingle(a5)
.nospeed
	lea	mc_SIZEOF(a4),a4
	dbf	d7,.channel
	tst.b	mus_song(a5)
	bmi	all_quiet
	rts

.header	move.w	d2,d3
	mulu	#30,d3
	lea	MOD_HEADERS-30(a3),a0
	add.w	d3,a0
	rts

; ---------------------------------------------------------------------------

	section	data,data

module		incbin	"../assets/galaforce.mod",0,MOD_SAMPLES
effects		SFXTABLE

	section	bss,bss

mus_chan	ds.b	4*mc_SIZEOF
instruments	ds.l	MOD_INSTS

	section	chipdata,data_c

modsamples	incbin	"../assets/galaforce.mod",MOD_SAMPLES
sfxdata		incbin	"../assets/sfx.bin"

	section	code,code
