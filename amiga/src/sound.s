; The BBC's sound system, as much of it as the game needs.
;
; The BBC Micro has an SN76489: three square waves and a noise generator,
; each with 16 volume levels. Its operating system shapes notes with
; envelopes that change pitch and volume up to 100 times a second, and most
; of the character of the game's sounds comes from those. This does the same
; job for Paula: two byte square waves, and a buffer of random bits played
; back one bit per sample.
;
; A sound is four words, as for the BBC's SOUND command:
;	channel		0 noise, 1-3 tone. All the game's sounds have $10
;			added, meaning cut off whatever is playing.
;	amplitude	0 to -15 for a fixed volume, 1-9 for an envelope
;	pitch		0-255 in quarter semitones, 52 is middle C
;	duration	in twentieths of a second

		rsreset
sc_active	rs.b	1
sc_dur		rs.b	1		; twentieths left
sc_sub		rs.b	1		; hundredths left of this one
sc_step		rs.b	1		; ticks until the next envelope step
sc_phase	rs.b	1		; attack, decay, sustain, release, done
sc_level	rs.b	1		; -64 silent to 63 loudest
sc_pphase	rs.b	1		; pitch envelope section
sc_psteps	rs.b	1		; steps left in it
sc_poff		rs.b	1		; pitch change so far
sc_pitch	rs.b	1		; pitch asked for
sc_out		rs.b	1		; pitch now
		rs.b	1
sc_env		rs.l	1		; envelope, or 0 for a fixed volume
sc_SIZEOF	rs.b	0

; Envelope layout, as in the BBC's ENVELOPE command less the number
en_step		equ	0		; hundredths per step, bit 7 no repeat
en_pi		equ	1		; pitch change per step, 3 sections
en_pn		equ	4		; steps in each section
en_change	equ	7		; volume change: attack, decay,
					; sustain and release
en_target	equ	11		; volume to aim for in each

init_sound:
	move.w	#$00ff,adkcon(a6)
	lea	squarewave,a0
	move.w	#$7f80,(a0)

	; Noise from a 15 bit shift register, like the chip's
	lea	noisewave,a0
	move.w	#NOISE_SIZE-1,d0
	move.w	#$4000,d1
.noise	moveq	#-$7f,d2
	btst	#0,d1
	beq.s	.low
	moveq	#$7f,d2
.low	move.b	d2,(a0)+
	move.w	d1,d2
	lsr.w	#1,d2
	eor.w	d1,d2			; feedback is bit 0 xor bit 1
	lsr.w	#1,d1
	btst	#0,d2
	beq.s	.nofeed
	or.w	#$4000,d1
.nofeed	dbf	d0,.noise

	bset	#1,CIAA+ciapra		; filter off, power light dim
	rts

; Set Paula up for the BBC's sounds.
init_paula:
	lea	aud0lc(a6),a0
	moveq	#3-1,d0
.tone	move.l	#squarewave,(a0)
	move.w	#1,aud_len(a0)
	move.w	#1000,aud_per(a0)
	move.w	#0,aud_vol(a0)
	lea	16(a0),a0
	dbf	d0,.tone
	move.l	#noisewave,(a0)
	move.w	#NOISE_SIZE/2,aud_len(a0)
	move.w	#1000,aud_per(a0)
	move.w	#0,aud_vol(a0)
	ifnd	TESTMODE
	bra	sound_flush
	else
	rts
	endif

; Silence everything.
sound_flush:
	lea	snd_chan(a5),a0
	moveq	#4-1,d0
.channel
	clr.b	sc_active(a0)
	move.b	#-64,sc_level(a0)
	lea	sc_SIZEOF(a0),a0
	dbf	d0,.channel
	rts

; Play sound a0. Trashes d0-d1/a0-a1.
sound:
	ifd	TESTMODE
	bsr	test_sound
	endif
	bsr	en_sound
	moveq	#3,d0
	and.w	(a0)+,d0
	lsl.w	#4,d0
	lea	snd_chan(a5),a1
	add.w	d0,a1
	move.w	(a0)+,d1
	move.w	#$4000,intena(a6)
	clr.l	sc_env(a1)
	clr.b	sc_step(a1)
	clr.b	sc_poff(a1)
	clr.b	sc_psteps(a1)
	move.b	#-1,sc_pphase(a1)
	tst.w	d1
	bgt.s	.envelope
	neg.w	d1
	lsl.w	#3,d1
	sub.w	#64,d1
	move.b	d1,sc_level(a1)
	bra.s	.volume
.envelope
	subq.w	#1,d1
	mulu	#en_SIZEOF,d1
	add.l	#envelopes,d1
	move.l	d1,sc_env(a1)
	clr.b	sc_phase(a1)
	; The attack starts from whatever volume the last sound had got to
.volume	move.b	1(a0),d1
	move.b	d1,sc_pitch(a1)
	move.b	d1,sc_out(a1)
	move.b	3(a0),sc_dur(a1)
	move.b	#5,sc_sub(a1)
	st	sc_active(a1)
	move.w	#$c000,intena(a6)
	rts

; ---------------------------------------------------------------------------
; 100 times a second: move every channel on a step and tell Paula.

sound_tick:
	lea	snd_chan(a5),a4
	moveq	#4-1,d7
.channel
	tst.b	sc_active(a4)
	beq.s	.next
	move.b	sc_dur(a4),d0
	beq.s	.release
	subq.b	#1,sc_sub(a4)
	bne.s	.play
	move.b	#5,sc_sub(a4)
	subq.b	#1,sc_dur(a4)
	bne.s	.play
.release
	tst.l	sc_env(a4)
	beq.s	.cut
	cmp.b	#4,sc_phase(a4)
	beq.s	.finished
	move.b	#3,sc_phase(a4)
	bra.s	.play
.cut	move.b	#-64,sc_level(a4)
.finished
	clr.b	sc_active(a4)
	bra.s	.next
.play	move.l	sc_env(a4),d0
	beq.s	.next
	move.l	d0,a3
	tst.b	sc_step(a4)
	beq.s	.step
	subq.b	#1,sc_step(a4)
	bne.s	.next
.step	moveq	#$7f,d0
	and.b	en_step(a3),d0
	move.b	d0,sc_step(a4)
	bsr.s	.amplitude
	bsr	.pitch
.next	lea	sc_SIZEOF(a4),a4
	dbf	d7,.channel

	; Tones on Paula's first three channels, noise on the last
	lea	snd_chan+sc_SIZEOF(a5),a4
	lea	aud0lc(a6),a1
	lea	periods(pc),a2
	lea	volumes(pc),a3
	moveq	#0,d1			; the OS adds 1 to the divider on
	moveq	#3-1,d7			; channel 2 and 2 on channel 3, so that
.tone	moveq	#0,d0			; they do not quite agree
	move.b	sc_out(a4),d0
	add.w	d0,d0
	move.w	(a2,d0.w),d0
	add.w	d1,d0
	move.w	d0,aud_per(a1)
	add.w	#DETUNE,d1
	bsr.s	.setvol
	lea	sc_SIZEOF(a4),a4
	lea	16(a1),a1
	dbf	d7,.tone

	; The game only uses noise 7: white, clocked by channel 1
	moveq	#0,d0
	move.b	snd_chan+sc_SIZEOF+sc_out(a5),d0
	add.w	d0,d0
	move.w	(a2,d0.w),d0
	add.w	d0,d0			; one bit for each whole cycle
	move.w	d0,aud_per(a1)
	lea	snd_chan(a5),a4
.setvol	moveq	#0,d0
	tst.b	sc_active(a4)
	beq.s	.quiet
	move.b	sc_level(a4),d0
	add.b	#64,d0
	lsr.b	#3,d0
	move.b	(a3,d0.w),d0
.quiet	move.w	d0,aud_vol(a1)
	rts

.amplitude
	moveq	#0,d1
	move.b	sc_phase(a4),d1
	cmp.b	#4,d1
	beq.s	.adone
	move.b	en_target(a3,d1.w),d2
	sub.b	#63,d2
	move.b	en_change(a3,d1.w),d3
	move.b	sc_level(a4),d0
	add.b	d3,d0
	bvc.s	.fits
	moveq	#63,d0			; too far: stop at the limit
	tst.b	d3
	bpl.s	.set
	moveq	#-64,d0
	bra.s	.set
.fits	cmp.b	#63,d0
	ble.s	.nothigh
	moveq	#63,d0
.nothigh
	cmp.b	#-64,d0
	bge.s	.set
	moveq	#-64,d0
.set	move.b	d0,sc_level(a4)
	; Reached the target? A change of nothing counts as downwards.
	sub.b	d2,d0
	subq.b	#1,d3
	eor.b	d3,d0
	bmi.s	.adone
	move.b	d2,sc_level(a4)
	addq.b	#1,sc_phase(a4)
.adone	rts

.pitch	cmp.b	#3,sc_pphase(a4)
	beq.s	.pdone
	tst.b	sc_psteps(a4)
	bne.s	.same
	addq.b	#1,sc_pphase(a4)
	cmp.b	#3,sc_pphase(a4)
	bne.s	.section
	tst.b	en_step(a3)
	bmi.s	.pdone
	clr.b	sc_pphase(a4)		; start again
	clr.b	sc_poff(a4)
.section
	moveq	#0,d1
	move.b	sc_pphase(a4),d1
	move.b	en_pn(a3,d1.w),sc_psteps(a4)
	beq.s	.pdone
.same	subq.b	#1,sc_psteps(a4)
	moveq	#0,d1
	move.b	sc_pphase(a4),d1
	move.b	en_pi(a3,d1.w),d0
	add.b	d0,sc_poff(a4)
	move.b	sc_poff(a4),d0
	add.b	sc_pitch(a4),d0
	move.b	d0,sc_out(a4)
.pdone	rts

; The game's envelopes, from its BASIC loader
envelopes
	dc.b	1,-2,0,0,255,0,0,0,0,0,-100,0,0,0,0,0
	dc.b	1,-100,124,0,12,12,0,126,-2,-1,-10,100,20,0,0,0
	dc.b	6,8,8,-16,2,1,1,126,-5,-2,-6,106,90,0,0,0
	dc.b	2,1,-1,1,2,4,2,10,-1,0,-1,106,70,0,0,0
	dc.b	2,1,-1,1,2,4,2,126,-1,0,-3,106,80,0,0,0
	dc.b	0,0,0,0,0,0,0,126,-3,0,-10,106,60,0,0,0
	dc.b	5,0,-1,0,7,255,0,126,-4,0,-6,106,40,0,0,0
	dc.b	3,20,0,-1,1,7,255,126,-5,-1,-2,106,30,0,0,0
	dc.b	3,12,16,-28,1,1,1,126,-3,-3,-10,106,90,0,0,0
en_SIZEOF	equ	16

; Paula volumes for the chip's 2dB steps
volumes	dc.b	0,3,3,4,5,6,8,10,13,16,20,25,32,40,51,64

; Paula periods for each pitch. The BBC's OS turns a pitch into a divider for
; the sound chip, with some rounding; these are those dividers scaled to
; Paula's clock, so the tuning is as it was.
periods
	dc.w	14301,14102,13904,13705,13492,13308,13124,12939
	dc.w	12740,12570,12400,12230,12017,11847,11676,11506
	dc.w	11350,11194,11038,10882,10712,10570,10428,10286
	dc.w	10102,9960,9818,9676,9534,9406,9279,9151
	dc.w	9009,8881,8754,8626,8498,8385,8271,8158
	dc.w	8016,7902,7789,7675,7576,7477,7378,7278
	dc.w	7151,7051,6952,6853,6739,6654,6555,6470
	dc.w	6370,6285,6200,6115,6001,5916,5831,5746
	dc.w	5675,5590,5519,5434,5349,5278,5207,5136
	dc.w	5051,4980,4909,4838,4767,4696,4639,4568
	dc.w	4497,4441,4370,4313,4242,4185,4129,4072
	dc.w	4001,3944,3887,3831,3788,3731,3689,3632
	dc.w	3575,3519,3476,3419,3362,3320,3277,3235
	dc.w	3178,3135,3093,3050,2994,2951,2908,2866
	dc.w	2838,2795,2752,2710,2667,2639,2596,2568
	dc.w	2525,2483,2454,2412,2384,2341,2313,2284
	dc.w	2242,2213,2185,2157,2114,2086,2057,2029
	dc.w	2000,1972,1944,1915,1887,1859,1844,1816
	dc.w	1788,1759,1731,1703,1674,1660,1632,1617
	dc.w	1589,1561,1546,1518,1490,1476,1447,1433
	dc.w	1419,1390,1376,1348,1334,1319,1291,1277
	dc.w	1263,1234,1220,1206,1192,1163,1149,1135
	dc.w	1121,1107,1092,1078,1050,1036,1022,1007
	dc.w	993,979,965,951,936,922,922,908
	dc.w	894,880,865,851,837,823,809,809
	dc.w	795,780,766,752,738,738,724,709
	dc.w	709,695,681,667,667,653,638,638
	dc.w	624,610,610,596,596,582,568,568
	dc.w	553,553,539,539,525,511,511,497
	dc.w	497,482,482,468,468,454,454,454
	dc.w	440,440,426,426,411,411,397,397
	dc.w	397,383,383,369,369,369,355,355

NOISE_SIZE	equ	4096
DETUNE		equ	14		; one step of the BBC's divider

	section	chipbss,bss_c

squarewave	ds.w	1
noisewave	ds.b	NOISE_SIZE

	section	code,code
