; The enhanced version's display.
;
; None of the game knows about this. The original's drawing routines go quiet
; while it is on, and once a pass en_pass looks at the game's variables and
; paints the whole scene from them: aliens, shots and explosions with the
; blitter in sixteen colours, my ship and three depths of stars with the
; hardware sprites, and the sky with the Copper.
;
; Things that seldom change (text, flags, planets) live in a third buffer,
; statbuf. It is what the blitter puts back when something moves away. Its
; character rows are made again from scratch whenever they go stale.

EN_WIDTH	equ	SCR_WIDTH	; the same hidden margins as the original
EN_LINE		equ	4*EN_WIDTH
EN_GUARD	equ	4		; blank lines at either end, for shaking
EN_SIZE		equ	(256+2*EN_GUARD)*EN_LINE
EN_TOP		equ	10		; things slide out from under the score

EN_ROWS		equ	2		; stale rows made again each pass
LOGO_TOP	equ	16
LOGO_LEFT	equ	1		; bytes
MAXPUT		equ	128

SHIP_LINES	equ	24		; with the exhaust
NSTARS		equ	28		; for each of four sprites

		rsreset			; a bob, from tools/mkart.py
bob_gfx		rs.l	1
bob_mask	rs.w	1		; bytes from the picture to its mask
bob_words	rs.w	1
bob_blank	rs.w	1		; clear pixels at the right
bob_h		rs.w	1
bob_x		rs.w	1
bob_y		rs.w	1
bob_SIZEOF	rs.b	0

		rsreset			; how an alien is being shown
ea_on		rs.b	1
ea_x		rs.b	1		; the game's position last time
ea_y		rs.b	1
ea_hits		rs.b	1
ea_flash	rs.b	1		; passes left to show it white
ea_gra		rs.b	1
ea_age		rs.w	1		; passes since its picture changed
ea_px		rs.w	1		; where it is on screen
ea_py		rs.w	1
ea_fromx	rs.w	1		; gliding from here to there
ea_fromy	rs.w	1
ea_tox		rs.w	1
ea_toy		rs.w	1
ea_part		rs.w	1		; how far along, out of 256
ea_ship		rs.b	1		; this is my ship blowing up
		rs.b	1
ea_SIZEOF	rs.b	0

; ---------------------------------------------------------------------------
; Things to do once, at the start.

init_enhanced:
	lea	bobtable,a0		; pictures are at fixed addresses
	move.l	#bobs,d0
	moveq	#(bobtable_end-bobtable)/bob_SIZEOF-1,d1
.bob	add.l	d0,(a0)
	lea	bob_SIZEOF(a0),a0
	dbf	d1,.bob
	bsr	make_copper
	; falls through

; Scatter the stars. They are kept in order down the screen, as a sprite
; can only be used again further down.
make_stars:
	lea	startab,a0
	move.l	#$2f6e2b1,d2
	moveq	#0,d6			; layer
.layer	moveq	#0,d5
.star	bsr.s	.random			; line: nine apart, give or take
	and.w	#7,d0
	move.w	d5,d1
	mulu	#9,d1
	add.w	d0,d1
	cmp.w	#254,d1
	bls.s	.line
	move.w	#254,d1
.line	lsl.w	#8,d1
	bsr.s	.random			; column
	and.w	#$1ff,d0
	cmp.w	#320,d0
	bcs.s	.column
	sub.w	#192,d0
.column	add.w	#128,d0
	move.w	d1,d3
	moveq	#0,d4
	lsr.w	#1,d0			; the odd bit stays in X
	move.b	d0,d3			; SPRxPOS without the vertical start
	move.w	d3,(a0)+
	move.w	d1,d3			; SPRxCTL without the vertical stop
	addx.w	d4,d3
	move.w	d3,(a0)+
	bsr.s	.random
	and.w	#3,d0
	bne.s	.lit
	moveq	#1,d0
.lit	move.w	#$8000,d3
	tst.w	d6			; the nearest are two pixels wide
	bne.s	.small
	move.w	#$c000,d3
	moveq	#3,d0
.small	moveq	#0,d4
	lsr.w	#1,d0
	bcc.s	.noa
	move.w	d3,d4
.noa	move.w	d4,(a0)+
	moveq	#0,d4
	lsr.w	#1,d0
	bcc.s	.nob
	move.w	d3,d4
.nob	move.w	d4,(a0)+
	addq.w	#1,d5
	cmp.w	#NSTARS,d5
	bne.s	.star
	addq.w	#1,d6
	cmp.w	#STARLAYERS,d6
	bne.s	.layer
	rts

.random	move.l	d2,d0			; the game's own must not be disturbed
	lsl.l	#5,d0
	eor.l	d0,d2
	move.l	d2,d0
	lsr.l	#7,d0
	eor.l	d0,d2
	move.l	d2,d0
	swap	d0
	rts

; Build the Copper list: the header, then a colour for every line.
make_copper:
	lea	encop,a0
	lea	en_header(pc),a1
	move.w	#(en_header_end-en_header)/2-1,d0
.header	move.w	(a1)+,(a0)+
	dbf	d0,.header
	lea	skyslots,a2
	moveq	#0,d1			; line of the picture
.line	move.w	d1,d0
	add.w	#$2c,d0
	cmp.w	#256,d0
	bne.s	.nowrap
	move.l	#$ffdffffe,(a0)+
.nowrap	lsl.w	#8,d0
	addq.w	#7,d0
	move.w	d0,(a0)+
	move.w	#$fffe,(a0)+
	move.w	#color00,(a0)+
	move.l	a0,(a2)+
	clr.w	(a0)+
	cmp.w	#156-$2c,d1
	bne.s	.notick
	move.l	#(intreq<<16)|$8010,(a0)+	; second 100Hz tick
.notick	cmp.w	#LOGO_TOP-2,d1
	bne.s	.nologo
	move.l	a0,encop_logo
	bsr.s	.palette
.nologo	cmp.w	#LOGO_TOP+LOGO_HEIGHT+1,d1
	bne.s	.noplain
	bsr.s	.palette
.noplain
	addq.w	#1,d1
	cmp.w	#256,d1
	bne.s	.line
	move.l	#$2c07fffe,(a0)+	; black below the picture
	move.l	#color00<<16,(a0)+
	move.l	#$fffffffe,(a0)+
	rts
.palette
	lea	playfield_colours+2(pc),a1
	move.w	#color00+2,d0
.colour	move.w	d0,(a0)+
	move.w	(a1)+,(a0)+
	addq.w	#2,d0
	cmp.w	#color00+32,d0
	bne.s	.colour
	rts

en_header
	dc.w	fmode,0
	dc.w	bplcon0,$4200,bplcon1,0,bplcon2,$0012	; stars behind, ship in
	dc.w	bplcon3,$0c00,bplcon4,$0011		; front
	dc.w	bpl1mod,EN_LINE-40,bpl2mod,EN_LINE-40,color00,0
	dc.w	diwstrt,$2c81,diwstop,$2cc1,ddfstrt,$0038,ddfstop,$00d0
	dc.w	$1401,$fffe		; the vertical blank interrupt has
en_h_sprites				; set these by now
	dc.w	spr0pth,0,spr0pth+2,0,spr0pth+4,0,spr0pth+6,0
	dc.w	spr0pth+8,0,spr0pth+10,0,spr0pth+12,0,spr0pth+14,0
	dc.w	spr0pth+16,0,spr0pth+18,0,spr0pth+20,0,spr0pth+22,0
	dc.w	spr0pth+24,0,spr0pth+26,0,spr0pth+28,0,spr0pth+30,0
en_h_planes
	dc.w	bpl1pth,0,bpl1pth+2,0,bpl1pth+4,0,bpl1pth+6,0
	dc.w	bpl1pth+8,0,bpl1pth+10,0,bpl1pth+12,0,bpl1pth+14,0
	dc.w	$1701,$fffe,intreq,$8010	; sound: see ensound.s
	dc.w	$2001,$fffe,intreq,$8010
	dc.w	$2701,$fffe,color00,$27c	; the score panel starts
	dc.w	$2801,$fffe,color00,$013	; just above the picture
en_header_end

playfield_colours
	PLAYFIELDCOLOURS
logo_colours
	LOGOCOLOURS
ship_colours
	SHIPCOLOURS

; ---------------------------------------------------------------------------
; Change between the versions. Called from wait_pass, between pictures.

set_mode:
	WAITBLIT
	move.w	#$012f,dmacon(a6)	; no planes, sprites or sound
	lea	spr0ctl(a6),a0
	moveq	#8-1,d0
.spr	move.w	#0,(a0)
	addq.l	#8,a0
	dbf	d0,.spr
	move.w	#$4000,intena(a6)
	move.b	wantmode(a5),enhanced(a5)
	bmi.s	.enhanced
	bsr	init_paula
	move.w	#$800f,dmacon(a6)
	bra.s	.sound
.enhanced
	bsr	en_sound_on
.sound	move.w	#$c000,intena(a6)

	lea	chipbuf,a0		; both versions draw in the same memory
	move.w	#(3*EN_SIZE)/64-1,d1
	moveq	#0,d0
.clear	rept	16
	move.l	d0,(a0)+
	endr
	dbf	d1,.clear

	tst.b	enhanced(a5)
	bmi.s	.new
	bsr	og_redraw
	move.l	frontbuf(a5),d0
	bsr	show_buffer
	move.l	#copperlist,cop1lc(a6)
	bsr.s	.wait
	move.w	#$8100,dmacon(a6)
	bra.s	.done

.new	bsr	en_redraw
	move.l	#encop,cop1lc(a6)
	bsr.s	.wait
	move.w	#$8120,dmacon(a6)
.done	clr.w	credit(a5)
	rts

.wait	move.w	frames(a5),d0
.same	cmp.w	frames(a5),d0
	beq.s	.same
	rts

; Draw the whole of the original's picture again, in both buffers.
og_redraw:
	lea	flashplane,a0
	move.w	#8*SCR_LINE/4-1,d0
.flash	clr.l	(a0)+
	dbf	d0,.flash
	move.l	newops(a5),a0
	clr.l	(a0)
	move.l	oldops(a5),a0
	clr.l	(a0)
	clr.b	flipreq(a5)

	lea	textgrid,a2		; text
	move.w	#$3000,d3
.cell	move.w	(a2)+,d2
	beq.s	.empty
	move.w	d2,d1
	lsr.w	#8,d1
	subq.b	#1,d1
	move.w	d3,d0
	bsr	plot_glyph
.empty	addq.w	#8,d3
	cmp.w	#$8000,d3
	bne.s	.cell

	moveq	#0,d1			; the scores
.digit	move.w	#SCORE_ADDR-6*24,d3
	cmp.w	#7,d1
	bcs.s	.mine
	move.w	#HISCORE_ADDR-7*24,d3
.mine	move.w	d1,d0
	mulu	#24,d0
	add.w	d0,d3
	lea	digits(a5),a0
	moveq	#0,d0
	move.b	(a0,d1.w),d0
	bmi.s	.blank
	bsr	draw_digit
.blank	addq.w	#1,d1
	cmp.w	#14,d1
	bne.s	.digit

	tst.b	title_on(a5)
	beq.s	.notitle
	bsr	draw_title
.notitle
	move.l	lives_on(a5),d4
	bsr	draw_lives
	move.b	flags_on(a5),d5
	bsr	draw_flags

	lea	vars_alien(a5),a4	; and everything that moves
	moveq	#maxaliens-1,d7
.alien	tst.b	al_st(a4)
	bpl.s	.noalien
	bsr	alien_on_off
.noalien
	lea	al_SIZEOF(a4),a4
	dbf	d7,.alien
	tst.b	ship_on(a5)
	beq.s	.noship
	move.b	myx(a5),d0
	move.b	myy(a5),d1
	moveq	#GFX_SHIP,d2
	bsr	draw_sprite
.noship	lea	vars_mybull(a5),a3
	moveq	#mymaxbull+almaxbull-1,d7
.shot	tst.b	bu_st(a3)
	bpl.s	.noshot
	lea	bullets,a1
	cmp.w	#almaxbull,d7
	bcc.s	.my
	lea	8*6(a1),a1
.my	move.b	bu_x(a3),d0
	move.b	bu_y(a3),d1
	bsr	draw_shot
.noshot	addq.l	#bu_SIZEOF,a3
	dbf	d7,.shot
	lea	vars_star(a5),a4
	moveq	#numstars-1,d7
.star	bsr	plot_star
	addq.l	#st_SIZEOF,a4
	dbf	d7,.star

	move.l	newops(a5),a4
	move.l	frontbuf(a5),a3
	bsr	replay
	move.l	backbuf(a5),a3
	bsr	replay
	WAITBLIT
	clr.l	(a4)
	rts

; Get the enhanced version going from nothing.
en_redraw:
	move.l	#enbuf1,en_back(a5)
	move.l	#enbuf2,en_front(a5)
	move.l	#putlist1,en_put(a5)
	move.l	#putlist2,en_put+4(a5)
	clr.w	putlist1
	clr.w	putlist2
	clr.w	en_set(a5)
	clr.b	flipreq(a5)
	move.b	title_on(a5),title_shown(a5)
	lea	enaliens,a0
	move.w	#maxaliens*ea_SIZEOF/4-1,d0
.alien	clr.l	(a0)+
	dbf	d0,.alien
	lea	encop+(en_h_sprites-en_header),a0	; nothing to show yet
	move.l	#nosprite,d0
	moveq	#8-1,d1
.spr	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	addq.l	#8,a0
	dbf	d1,.spr
	move.l	en_front(a5),d0
	bsr	en_show_planes
	clr.b	skyflash(a5)
	clr.b	shake(a5)
	bsr	pick_backdrop
	move.b	d0,backdrop(a5)
	bsr	en_sky
	bsr	logo_palette
	lea	color00+32(a6),a0	; these never change
	lea	ship_colours(pc),a1
	moveq	#16-1,d0
.colour	move.w	(a1)+,(a0)+
	dbf	d0,.colour
	moveq	#32-1,d7
.row	move.w	d7,d0
	bsr	en_row
	dbf	d7,.row
	clr.l	rowstale(a5)		; the digits follow in a moment
	moveq	#-1,d0
	move.l	d0,rowcopy(a5)
	move.l	d0,rowcopy+4(a5)
	rts

; ---------------------------------------------------------------------------
; From the vertical blank interrupt: show the picture that is ready. The
; screen jumps about for a moment when my ship goes up.

en_vblank:
	tst.b	flipreq(a5)
	beq.s	.noflip
	move.l	en_front(a5),d0
	bsr.s	en_show_planes
	bsr	show_sprites
	clr.b	flipreq(a5)
	move.b	title_shown(a5),d0
	cmp.b	title_colours(a5),d0
	bne	logo_palette
	rts
.noflip	tst.b	shake(a5)
	bne.s	.shake
	rts
.shake	move.l	en_front(a5),d0

en_show_planes:
	moveq	#0,d1
	move.b	shake(a5),d1
	beq.s	.still
	subq.b	#1,shake(a5)
	add.w	d1,d1
	move.w	.jolts(pc,d1.w),d1
	ext.l	d1
	add.l	d1,d0
.still	addq.l	#SCR_MARGIN,d0
	lea	encop+(en_h_planes-en_header),a0
	moveq	#4-1,d1
.plane	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	add.l	#EN_WIDTH,d0
	addq.l	#8,a0
	dbf	d1,.plane
	rts

.jolts	dc.w	0,0,EN_LINE,-EN_LINE,-EN_LINE,EN_LINE,EN_LINE
	dc.w	-2*EN_LINE,-EN_LINE,2*EN_LINE,2*EN_LINE,-2*EN_LINE
	dc.w	-3*EN_LINE,2*EN_LINE,3*EN_LINE,-3*EN_LINE,3*EN_LINE
SHAKES		equ	16

show_sprites:
	lea	encop+(en_h_sprites-en_header),a0
	move.l	#sprset1,d0
	tst.w	en_set(a5)		; the set drawn last
	beq.s	.first
	move.l	#sprset2,d0
.first	moveq	#8-1,d1
	lea	.sizes(pc),a1
.sprite	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	add.w	(a1)+,d0
	bcc.s	.nocarry
	add.l	#$10000,d0
.nocarry
	addq.l	#8,a0
	dbf	d1,.sprite
	rts

.sizes	dc.w	SS_SHIP,SS_SHIP,SS_SHIP,SS_SHIP
	dc.w	SS_STARS,SS_STARS,SS_STARS,SS_STARS
SS_SHIP		equ	4*(1+SHIP_LINES+1)
SS_STARS	equ	8*NSTARS+4
SS_SIZE		equ	4*SS_SHIP+STARLAYERS*SS_STARS

; ---------------------------------------------------------------------------
; Draw a picture of where the game has got to. Called from wait_pass.

en_pass:
	addq.w	#1,en_count(a5)

	; A new zone, or back to the title?
	bsr	pick_backdrop
	cmp.b	backdrop(a5),d0
	beq.s	.samesky
	move.b	d0,backdrop(a5)
	bsr	en_sky
	moveq	#-1,d0
	move.l	d0,rowstale(a5)
.samesky
	tst.b	skyflash(a5)
	beq.s	.noflash
	subq.b	#1,skyflash(a5)
	bsr	en_sky
.noflash
	bsr	flash_text

	; The logo has colours of its own, so it has to come and go in one
	move.b	title_on(a5),d0
	cmp.b	title_shown(a5),d0
	beq.s	.samelogo
	move.b	d0,title_shown(a5)
	moveq	#LOGO_TOP/8,d7
.logo	move.w	d7,d0
	bsr	remake_row
	addq.w	#1,d7
	cmp.w	#(LOGO_TOP+LOGO_HEIGHT+7)/8,d7
	bne.s	.logo
.samelogo

	; Make a few stale rows again, from the top
	moveq	#EN_ROWS-1,d7
.stale	move.l	rowstale(a5),d1
	beq.s	.fresh
	moveq	#-1,d0
.find	addq.w	#1,d0
	lsr.l	#1,d1
	bcc.s	.find
	bsr	remake_row
	dbf	d7,.stale
.fresh	bsr	stale_digits

	; Bring this buffer's background up to date
	move.l	en_back(a5),a3
	lea	statbuf,a4
	WAITBLIT
	move.l	#$09f00000,bltcon0(a6)
	move.l	#$ffffffff,bltafwm(a6)
	move.w	en_set(a5),d0
	eor.w	#4,d0
	lea	rowcopy(a5),a0
	move.l	(a0,d0.w),d1
	beq.s	.norows
	clr.l	(a0,d0.w)
	move.l	#(8<<16)|8,bltamod(a6)
	moveq	#SCR_MARGIN,d2
.row	lsr.l	#1,d1
	bcc.s	.norow
	WAITBLIT
	lea	(a4,d2.l),a0
	move.l	a0,bltapt(a6)
	lea	(a3,d2.l),a0
	move.l	a0,bltdpt(a6)
	move.w	#(8*4<<6)+20,bltsize(a6)
	tst.l	d1
.norow	beq.s	.rowsdone
	add.l	#8*EN_LINE,d2
	bra.s	.row
.rowsdone
	WAITBLIT
.norows

	; Take off what was drawn in it last time
	move.w	en_set(a5),d0
	eor.w	#4,d0
	lea	en_put(a5),a0
	move.l	(a0,d0.w),a2
	move.w	(a2)+,d7
	bra.s	.nextput
.put	moveq	#0,d0
	move.w	(a2)+,d0
	movem.w	(a2)+,d1-d2
	lea	(a4,d0.l),a0
	lea	(a3,d0.l),a1
	WAITBLIT
	move.w	d2,bltamod(a6)
	move.w	d2,bltdmod(a6)
	move.l	a0,bltapt(a6)
	move.l	a1,bltdpt(a6)
	move.w	d1,bltsize(a6)
.nextput
	dbf	d7,.put

	ifd	TESTMODE
	bsr	test_background
	endif

	move.w	en_set(a5),d0
	eor.w	#4,d0
	move.w	d0,en_set(a5)
	lea	en_put(a5),a0
	move.l	(a0,d0.w),a2
	addq.l	#2,a2			; the count goes here at the end
	move.b	ship_on(a5),ship_shown(a5)
	move.b	myx(a5),ship_x(a5)
	move.b	myy(a5),ship_y(a5)
	bsr	draw_aliens
	bsr	draw_shots
	move.w	en_set(a5),d0
	lea	en_put(a5),a0
	move.l	(a0,d0.w),a0
	move.l	a2,d0
	sub.l	a0,d0
	divu	#6,d0
	move.w	d0,(a0)

	lea	sprset1,a1
	tst.w	en_set(a5)
	beq.s	.set
	lea	sprset2,a1
.set	bsr	draw_ship
	bsr	draw_stars
	WAITBLIT
	move.l	en_back(a5),d0
	move.l	en_front(a5),en_back(a5)
	move.l	d0,en_front(a5)
	st	flipreq(a5)
	rts

; ---------------------------------------------------------------------------
; Put a bob on the screen.
;	d0.w	x, from 32 pixels off the left to the right hand edge
;	d1.w	y
;	d2.w	bltcon0 without the shift: BOB_PLAIN or BOB_WHITE
;	a0	bob
;	a2	where to note what to rub out next time
;	a3	buffer
; Trashes d0-d5/a0-a1.

BOB_PLAIN	equ	$0fca		; through its mask
BOB_WHITE	equ	$0bfa		; fill the mask in all four planes

put_wrapped:
	cmp.w	#320-32,d0		; over the right hand edge, and so in
	bcs.s	put_bob			; again at the left as well
	movem.l	d0-d2/a0,-(sp)
	bsr.s	put_bob
	movem.l	(sp)+,d0-d2/a0
	sub.w	#320,d0
put_bob:
	add.w	bob_x(a0),d0
	add.w	bob_y(a0),d1
	move.w	bob_h(a0),d3
	move.w	bob_words(a0),d5
	move.l	bob_gfx(a0),a1
	moveq	#EN_TOP,d4
	sub.w	d1,d4			; lines under the score
	ble.s	.top
	sub.w	d4,d3
	ble	.off
	mulu	d5,d4
	lsl.w	#3,d4
	add.w	d4,a1
	moveq	#EN_TOP,d1
.top	move.w	#256,d4
	sub.w	d1,d4
	ble	.off
	cmp.w	d4,d3			; off the bottom?
	ble.s	.bottom
	move.w	d4,d3
.bottom	mulu	#EN_LINE,d1
	move.w	d0,d4
	asr.w	#4,d0
	add.w	d0,d0
	addq.w	#SCR_MARGIN,d0
	bmi.s	.off
	ext.l	d0
	add.l	d0,d1
	and.w	#15,d4
	moveq	#-1,d0			; masks, then the source's modulo
	cmp.w	bob_blank(a0),d4
	bls.s	.fits
	addq.w	#1,d5			; one more word for what shifts out
	clr.w	d0
.fits	ror.w	#4,d4
	or.w	d4,d2
	lsl.w	#8,d3			; four planes a line, and 64
	add.w	d5,d3
	move.w	d1,(a2)+
	move.w	d3,(a2)+
	add.w	d5,d5
	sub.w	#EN_WIDTH,d5
	neg.w	d5
	move.w	d5,(a2)+
	add.l	a3,d1
	WAITBLIT
	move.l	d0,bltafwm(a6)
	not.w	d0
	and.w	#-2,d0
	move.w	d0,bltamod(a6)
	move.w	d0,bltbmod(a6)
	move.w	d5,bltcmod(a6)
	move.w	d5,bltdmod(a6)
	move.w	d2,bltcon0(a6)
	move.w	d4,bltcon1(a6)
	move.l	a1,bltbpt(a6)
	add.w	bob_mask(a0),a1
	move.l	a1,bltapt(a6)
	move.l	d1,bltcpt(a6)
	move.l	d1,bltdpt(a6)
	move.w	d3,bltsize(a6)
.off	rts

; ---------------------------------------------------------------------------
; The aliens. The game moves six a pass, in steps of up to 24 pixels; this
; glides each from where it was so that it gets there as its next move is due.

draw_aliens:
	moveq	#0,d0
	move.b	aliens(a5),d0
	bne.s	.some
	moveq	#process,d0
.some	move.l	#process*256,d1
	divu	d0,d1
	cmp.w	#256,d1
	bls.s	.step
	move.w	#256,d1
.step	move.w	d1,glide_step(a5)		; part of the way to go each pass
	addq.w	#process-1,d0
	divu	#process,d0
	move.w	d0,en_turn(a5)		; passes between an alien's moves

	lea	vars_alien(a5),a4	; is it all going up at once?
	moveq	#maxaliens-1,d7
	moveq	#0,d6
.count	move.b	al_st(a4),d0
	bpl.s	.quiet
	lsr.b	#1,d0
	bcc.s	.quiet
	addq.w	#1,d6
.quiet	lea	al_SIZEOF(a4),a4
	dbf	d7,.count
	move.w	#BOB_BLAST,en_blast(a5)
	cmp.w	#5,d6
	bcs.s	.few
	move.w	#BOB_SMALL,en_blast(a5)
.few
	lea	vars_alien(a5),a4
	lea	enaliens,a1
	moveq	#maxaliens-1,d7
.alien	tst.b	al_st(a4)
	bmi.s	.live
	clr.b	ea_on(a1)
.next	lea	al_SIZEOF(a4),a4
	lea	ea_SIZEOF(a1),a1
	dbf	d7,.alien
	rts

.live	tst.b	ea_on(a1)
	bne.s	.known
.snap	st	ea_on(a1)		; new here: no gliding
	moveq	#0,d0
	move.b	al_x(a4),d0
	move.b	d0,ea_x(a1)
	add.w	d0,d0
	add.w	d0,d0
	move.w	d0,ea_px(a1)
	move.w	d0,ea_tox(a1)
	moveq	#0,d1
	move.b	al_y(a4),d1
	move.b	d1,ea_y(a1)
	move.w	d1,ea_py(a1)
	move.w	d1,ea_toy(a1)
	move.w	#256,ea_part(a1)
	move.b	al_count(a4),ea_hits(a1)
	move.b	al_gra(a4),ea_gra(a1)
	clr.b	ea_flash(a1)
	clr.b	ea_ship(a1)
	clr.w	ea_age(a1)
	cmp.b	#GFX_SHIP,al_gra(a4)
	bne	.placed
	st	ea_ship(a1)
	bra	.placed

.known	move.b	al_gra(a4),d0		; another alien in the same slot?
	cmp.b	ea_gra(a1),d0
	beq.s	.samepic
	cmp.b	#GFX_ALIEN,d0
	bcc.s	.snap
	move.b	d0,ea_gra(a1)
	clr.w	ea_age(a1)
.samepic
	addq.w	#1,ea_age(a1)

	; Has it moved?
	move.b	al_x(a4),d0
	move.b	al_y(a4),d1
	move.b	d0,d2
	move.b	d1,d3
	sub.b	ea_x(a1),d0
	sub.b	ea_y(a1),d1
	move.b	d0,d4
	or.b	d1,d4
	beq.s	.glide
	move.b	d2,ea_x(a1)
	move.b	d3,ea_y(a1)
	ext.w	d0
	ext.w	d1
	cmp.w	#40,d0			; round the edge of the screen
	blt.s	.nor
	sub.w	#80,d0
.nor	cmp.w	#-40,d0
	bgt.s	.nol
	add.w	#80,d0
.nol	cmp.w	#12,d0			; too far to be a move
	bgt	.snap
	cmp.w	#-12,d0
	blt	.snap
	cmp.w	#48,d1
	bgt	.snap
	cmp.w	#-48,d1
	blt	.snap
	add.w	d0,d0
	add.w	d0,d0
	move.w	ea_px(a1),ea_fromx(a1)
	move.w	ea_py(a1),ea_fromy(a1)
	add.w	d0,ea_tox(a1)
	add.w	d1,ea_toy(a1)
	clr.w	ea_part(a1)

.glide	move.w	ea_part(a1),d2
	cmp.w	#256,d2
	beq.s	.placed
	add.w	glide_step(a5),d2
	cmp.w	#256-8,d2		; near enough
	bcc.s	.there
	move.w	d2,ea_part(a1)
	move.w	ea_tox(a1),d0
	sub.w	ea_fromx(a1),d0
	muls	d2,d0
	asr.l	#8,d0
	add.w	ea_fromx(a1),d0
	move.w	d0,ea_px(a1)
	move.w	ea_toy(a1),d1
	sub.w	ea_fromy(a1),d1
	muls	d2,d1
	asr.l	#8,d1
	add.w	ea_fromy(a1),d1
	move.w	d1,ea_py(a1)
	bra.s	.placed
.there	move.w	#256,ea_part(a1)
	move.w	ea_tox(a1),d0
	bpl.s	.notleft		; bring it back into range
	add.w	#320,d0
.notleft
	cmp.w	#320,d0
	bcs.s	.notright
	sub.w	#320,d0
.notright
	move.w	d0,ea_tox(a1)
	move.w	d0,ea_px(a1)
	move.w	ea_toy(a1),d1
	bpl.s	.nottop
	add.w	#256,d1
.nottop	cmp.w	#256+alheight-1,d1	; right off the bottom
	bcs.s	.notbottom
	sub.w	#256,d1
.notbottom
	move.w	d1,ea_toy(a1)
	move.w	d1,ea_py(a1)

.placed	move.w	ea_px(a1),d0
	bpl.s	.xpos
	add.w	#320,d0
.xpos	cmp.w	#320,d0
	bcs.s	.xin
	sub.w	#320,d0
.xin	move.w	ea_py(a1),d1
	sub.w	#alheight-1,d1
	move.w	#BOB_PLAIN,d2

	moveq	#0,d3
	move.b	al_gra(a4),d3
	cmp.b	#GFX_ALIEN,d3
	bcs.s	.blast
	cmp.b	#GFX_SHIP,d3
	beq.s	.ship

	move.b	al_count(a4),d4
	cmp.b	ea_hits(a1),d4
	beq.s	.nohit
	move.b	d4,ea_hits(a1)
	btst	#0,al_st(a4)
	bne.s	.nohit
	move.b	#4,ea_flash(a1)
	moveq	#SFX_HIT,d4
	bsr	en_effect
.nohit	btst	#0,al_st(a4)		; about to blow up
	bne.s	.white
	tst.b	ea_flash(a1)
	beq.s	.normal
	subq.b	#1,ea_flash(a1)
.white	move.w	#BOB_WHITE,d2
.normal	move.w	en_count(a5),d4		; flap, but not all together
	lsr.w	#3,d4
	add.w	d7,d4
	and.w	#1,d4
	add.w	d4,d3
	sub.w	#GFX_ALIEN-BOB_ALIEN,d3
.put	lsl.w	#4,d3
	lea	bobtable,a0
	add.w	d3,a0
	move.l	a1,-(sp)
	bsr	put_wrapped
	move.l	(sp)+,a1
	bra	.next

.ship	st	ea_ship(a1)		; mine, for the moment before it goes
	st	ship_shown(a5)
	move.b	al_x(a4),ship_x(a5)
	move.b	al_y(a4),ship_y(a5)
	bra	.next

	; Two pictures for each of the original's. Mine is three blasts.
.blast	move.w	en_turn(a5),d4
	cmp.w	ea_age(a1),d4
	bcc.s	.early
	addq.w	#1,d3
.early	tst.b	ea_ship(a1)
	bne.s	.mine
	add.w	en_blast(a5),d3
	bra.s	.put

.mine	movem.l	d6-d7/a1,-(sp)
	move.w	d3,d6
	moveq	#3-1,d7
.three	movem.w	d0-d1,-(sp)
	move.w	d7,d4
	add.w	d4,d4
	add.w	d4,d4
	add.w	.where(pc,d4.w),d0
	bpl.s	.in
	moveq	#0,d0
.in	add.w	.where+2(pc,d4.w),d1
	move.w	d6,d3
	sub.w	d7,d3			; one after another
	bmi.s	.notyet
	lsl.w	#4,d3
	lea	bobtable+BOB_BLAST*bob_SIZEOF,a0
	add.w	d3,a0
	move.w	#BOB_PLAIN,d2
	bsr	put_wrapped
.notyet	movem.w	(sp)+,d0-d1
	dbf	d7,.three
	movem.l	(sp)+,d6-d7/a1
	bra	.next
.where	dc.w	0,0,-13,-7,12,5

; ---------------------------------------------------------------------------
; My shots and their bombs.

draw_shots:
	lea	vars_mybull(a5),a4
	moveq	#mymaxbull-1,d7
.mine	tst.b	bu_st(a4)
	bpl.s	.nomine
	moveq	#0,d0
	move.b	bu_x(a4),d0
	add.w	d0,d0
	add.w	d0,d0
	moveq	#0,d1
	move.b	bu_y(a4),d1
	moveq	#1,d3
	and.w	en_count(a5),d3
	add.w	#BOB_BULLET,d3
	bsr.s	.put
.nomine	addq.l	#bu_SIZEOF,a4
	dbf	d7,.mine

	moveq	#almaxbull-1,d7		; they come next
.bomb	tst.b	bu_st(a4)
	bpl.s	.nobomb
	moveq	#0,d0
	move.b	bu_x(a4),d0
	add.w	d0,d0
	add.w	d0,d0
	moveq	#0,d1
	move.b	bu_y(a4),d1
	tst.b	bu_speed(a4)		; slow ones move every other pass:
	bmi.s	.fast			; show half a step in between
	btst	#0,counter(a5)
	bne.s	.fast
	subq.w	#4,d1
.fast	move.w	en_count(a5),d3
	lsr.w	#2,d3
	add.w	d7,d3
	and.w	#3,d3
	add.w	#BOB_BOMB,d3
	bsr.s	.put
.nobomb	addq.l	#bu_SIZEOF,a4
	dbf	d7,.bomb
	rts

.put	cmp.w	#320,d0
	bcs.s	.onscreen
	sub.w	#320,d0
.onscreen
	lsl.w	#4,d3
	lea	bobtable,a0
	add.w	d3,a0
	move.w	#BOB_PLAIN,d2
	bra	put_wrapped

; ---------------------------------------------------------------------------
; My ship: four sprites, attached in pairs for fifteen colours. It leans the
; way it is going. a1 is the set of sprites; moves on to the stars in it.

draw_ship:
	tst.b	ship_shown(a5)
	bne.s	.shown
	moveq	#4-1,d0
.none	clr.l	(a1)
	lea	SS_SHIP(a1),a1
	dbf	d0,.none
	rts

.shown	moveq	#0,d0			; bank after a couple of passes
	move.b	ship_x(a5),d0
	move.b	d0,d1
	sub.b	ship_lastx(a5),d1
	move.b	d0,ship_lastx(a5)
	move.b	ship_lean(a5),d2
	tst.b	d1
	beq.s	.level
	bpl.s	.right
	cmp.b	#-4,d2
	ble.s	.leant
	subq.b	#1,d2
	bra.s	.leant
.right	cmp.b	#4,d2
	bge.s	.leant
	addq.b	#1,d2
	bra.s	.leant
.level	tst.b	d2
	beq.s	.leant
	bmi.s	.more
	subq.b	#2,d2
.more	addq.b	#1,d2
.leant	move.b	d2,ship_lean(a5)
	lea	shipgfx,a0
	cmp.b	#2,d2
	bgt.s	.rightpic
	cmp.b	#-2,d2
	bge.s	.pic
	lea	256(a0),a0
	bra.s	.pic
.rightpic
	lea	2*256(a0),a0
.pic
	add.w	d0,d0			; positions
	add.w	d0,d0
	add.w	#128,d0
	moveq	#0,d1
	move.b	ship_y(a5),d1
	add.w	#$2c-(alheight-1),d1
	bsr.s	.position
	lea	SS_SHIP(a1),a2
	move.l	d2,(a1)+
	or.w	#$80,d2			; attached
	move.l	d2,(a2)+
	add.w	#16,d0
	bsr.s	.position
	lea	2*SS_SHIP-4(a1),a3
	lea	SS_SHIP(a3),a4
	move.l	d2,(a3)+
	or.w	#$80,d2
	move.l	d2,(a4)+

	moveq	#16-1,d0
.body	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a2)+
	move.l	(a0)+,(a3)+
	move.l	(a0)+,(a4)+
	dbf	d0,.body
	move.w	en_count(a5),d0		; the exhaust flickers
	lsr.w	#1,d0
	and.w	#3,d0
	lsl.w	#7,d0
	lea	shipgfx+3*256,a0
	add.w	d0,a0
	moveq	#SHIP_LINES-16-1,d0
.flame	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a2)+
	move.l	(a0)+,(a3)+
	move.l	(a0)+,(a4)+
	dbf	d0,.flame
	clr.l	(a1)
	clr.l	(a2)
	clr.l	(a3)
	clr.l	(a4)+
	move.l	a4,a1
	rts

; SPRxPOS and SPRxCTL for column d0, line d1.
.position
	move.w	d1,d2
	lsl.w	#8,d2
	move.w	d0,d3
	lsr.w	#1,d3
	move.b	d3,d2
	swap	d2
	move.w	d1,d3
	add.w	#SHIP_LINES,d3
	move.w	d3,d2
	lsl.w	#8,d2			; bit 8 of the stop line is in carry
	bcc.s	.nostop
	or.b	#2,d2
.nostop	btst	#8,d1
	beq.s	.nostart
	or.b	#4,d2
.nostart
	btst	#0,d0
	beq.s	.noh
	or.b	#1,d2
.noh	rts

; ---------------------------------------------------------------------------
; Three layers of falling stars and one that hardly moves, a sprite each. A
; sprite is one line high and used again for every star down the screen.
; a1: where they go.

draw_stars:
	move.w	en_count(a5),d0
	addq.b	#2,starfall(a5)		; near
	addq.b	#1,starfall+1(a5)
	btst	#0,d0
	bne.s	.far
	addq.b	#1,starfall+2(a5)
	and.w	#7,d0
	bne.s	.far
	addq.b	#1,starfall+3(a5)	; furthest
.far
	lea	startab,a2
	lea	starfall(a5),a4
	moveq	#STARLAYERS-1,d7
.layer	moveq	#0,d6
	move.b	(a4)+,d6
	; Which of them is highest up now? The first to have gone off the
	; bottom and come round again.
	move.w	#256,d0
	sub.w	d6,d0			; those from this line on have
	move.l	a2,a0
	moveq	#NSTARS-1,d5
.first	moveq	#0,d1
	move.b	(a0),d1
	cmp.w	d0,d1
	bcc.s	.found
	addq.l	#8,a0
	dbf	d5,.first
	move.l	a2,a0			; none
	moveq	#NSTARS-1,d5
.found	lsl.w	#8,d6
	moveq	#NSTARS-1-1,d4
	sub.w	d5,d4			; how many come after the wrap, less one
	bsr.s	.run
	move.l	a2,a0
	move.w	d4,d5
	bmi.s	.whole
	bsr.s	.run
.whole	clr.l	(a1)+
	lea	NSTARS*8(a2),a2
	dbf	d7,.layer
	rts

.run	move.w	#$2c00,d2
	move.w	#$2d00,d3
.star	move.w	(a0)+,d0
	add.w	d6,d0			; bytes wrap round at the bottom
	moveq	#0,d1
	add.w	d2,d0
	addx.w	d1,d1			; bit 8 of the start line
	move.w	d0,(a1)+
	move.w	(a0)+,d0
	add.w	d6,d0
	add.w	d3,d0
	addx.w	d1,d1			; and of the stop line
	add.w	d1,d1
	or.w	d1,d0
	move.w	d0,(a1)+
	move.l	(a0)+,(a1)+
	dbf	d5,.star
	rts

; ---------------------------------------------------------------------------
; The sky.

; Which one: 0 for the title, then one a zone. Returns d0.b.
pick_backdrop:
	moveq	#0,d0
	tst.b	game_on(a5)
	beq.s	.title
	moveq	#SKIES-1,d0
	and.b	curwave(a5),d0
	addq.b	#1,d0
.title	rts

; Colour every line. While skyflash is counting down it is lit up as well.
en_sky:	moveq	#0,d0
	move.b	backdrop(a5),d0
	lsl.w	#8,d0
	add.w	d0,d0
	lea	skies,a0
	add.w	d0,a0
	moveq	#0,d1
	move.b	skyflash(a5),d1
	add.w	d1,d1
	move.w	.flash(pc,d1.w),d1
	lea	skyslots,a1
	moveq	#0,d2
.line	move.l	(a1)+,a2
	move.w	(a0)+,d0
	cmp.w	#EN_TOP,d2		; a strip of its own for the score
	bcc.s	.sky
	move.w	d2,d0
	add.w	d0,d0
	move.w	.panel(pc,d0.w),d0
.sky	or.w	d1,d0
	move.w	d0,(a2)
	addq.w	#1,d2
	cmp.w	#256,d2
	bne.s	.line
	rts
.flash	dc.w	$000,$000,$100,$100,$210,$210,$320,$421,$531,$742,$953
SKYFLASHES	equ	10
.panel	dc.w	$013,$013,$012,$012,$012,$011,$011,$001,$001,$27c

; The logo's palette while it is up, or else the usual one.
logo_palette:
	move.b	title_shown(a5),title_colours(a5)
	lea	playfield_colours+2(pc),a0
	tst.b	title_shown(a5)
	beq.s	.plain
	lea	logo_colours+2(pc),a0
.plain	move.l	encop_logo,a1
	moveq	#15-1,d0
.colour	addq.l	#2,a1
	move.w	(a0)+,(a1)+
	dbf	d0,.colour
	rts

; ---------------------------------------------------------------------------
; Text and the rest of the background.

; Note that character row d0 needs making again.
stale_row:
	move.l	d1,-(sp)
	move.l	rowstale(a5),d1
	bset	d0,d1
	move.l	d1,rowstale(a5)
	move.l	(sp)+,d1
	rts

; Called for every character printed or rubbed out, whichever version is
; showing, to keep a note of what is where. Printing one twice removes it.
;	d0.w	BBC address, d1.b character, d2.b colour
; Preserves everything.

grid_char:
	cmp.b	#CHAR_SPACE,d1
	beq.s	.blank
	movem.l	d0-d2/a0,-(sp)
	sub.w	#$3000,d0
	lsr.w	#2,d0
	and.w	#-2,d0
	lea	textgrid,a0
	add.w	d0,a0
	addq.b	#1,d1
	lsl.w	#8,d1
	move.b	d2,d1
	cmp.w	(a0),d1
	bne.s	.new
	moveq	#0,d1
.new	move.w	d1,(a0)
	ext.l	d0
	divu	#2*80,d0
	bsr.s	stale_row
	cmp.l	#textgrid+2*PAUSE_CELL,a0
	bne.s	.nopause
	moveq	#PAUSE_ROW,d0		; the P gets a whole word
	bsr.s	stale_row
.nopause
	cmp.l	#textgrid+2*TABLE_CELL,a0
	bne.s	.notable
	moveq	#-1,d0			; the planet makes way for the table
	move.l	d0,rowstale(a5)
.notable
	movem.l	(sp)+,d0-d2/a0
.blank	rts

PAUSE_CELL	equ	($7fe8-$3000)/8
PAUSE_ROW	equ	15
TABLE_CELL	equ	($46c0-$3000)/8	; the 1 at the top of the high scores
TABLE_ROW	equ	3		; where its heading goes
TABLE_TOP	equ	9
HINT_ROW	equ	26

; The colours that flash on the BBC take turns here too.
flash_text:
	move.b	flashcount(a5),d0
	and.b	#$80,d0
	cmp.b	flash_shown(a5),d0
	beq.s	.same
	move.b	d0,flash_shown(a5)
	lea	textgrid+FLASH_ROW*2*80,a0
	moveq	#80-1,d1
.cell	btst	#3,1(a0)
	bne.s	.found
	addq.l	#2,a0
	dbf	d1,.cell
.same	rts
.found	moveq	#FLASH_ROW,d0
	bra	stale_row

; Make row d0 again and have it copied to both buffers. Preserves d7.
remake_row:
	move.l	rowstale(a5),d1
	bclr	d0,d1
	move.l	d1,rowstale(a5)
	move.l	rowcopy(a5),d1
	bset	d0,d1
	move.l	d1,rowcopy(a5)
	move.l	rowcopy+4(a5),d1
	bset	d0,d1
	move.l	d1,rowcopy+4(a5)

en_row:	movem.l	d7/a4,-(sp)
	move.w	d0,d7
	mulu	#8*EN_LINE,d0
	lea	statbuf+SCR_MARGIN,a4
	add.l	d0,a4

	WAITBLIT
	move.l	#$01000000,bltcon0(a6)
	move.w	#EN_WIDTH-40,bltdmod(a6)
	move.l	a4,bltdpt(a6)
	move.w	#(8*4<<6)+20,bltsize(a6)
	WAITBLIT

	; A planet?
	sf	row_busy(a5)
	tst.w	textgrid+2*TABLE_CELL	; not behind the high scores
	bne	.noplanet
	moveq	#0,d0
	move.b	backdrop(a5),d0
	lsl.w	#3,d0
	lea	scenery(pc),a0
	add.w	d0,a0
	movem.w	(a0),d0-d2		; planet, column, line
	mulu	#6,d0
	lea	planets_at(pc),a1
	add.w	d0,a1
	movem.w	(a1),d3-d5		; offset, bytes wide, lines
	move.w	d7,d6
	lsl.w	#3,d6
	sub.w	d2,d6			; line of it at the top of this row
	cmp.w	#-7,d6
	blt.s	.noplanet
	cmp.w	d5,d6
	bge.s	.noplanet
	st	row_busy(a5)
	lea	planetgfx,a0
	and.l	#$ffff,d3
	add.l	d3,a0
	lea	(a4,d1.w),a1
	moveq	#8-1,d2			; lines to do
	tst.w	d6
	bpl.s	.above
	move.w	d6,d0			; starts part way down
	neg.w	d0
	sub.w	d0,d2
	mulu	#EN_LINE,d0
	add.w	d0,a1
	moveq	#0,d6
.above	move.w	d5,d0
	sub.w	d6,d0			; or ends
	subq.w	#1,d0
	cmp.w	d0,d2
	ble.s	.below
	move.w	d0,d2
.below	move.w	d4,d0
	lsl.w	#2,d0
	mulu	d6,d0
	add.l	d0,a0
	lsr.w	#1,d4
	subq.w	#1,d4
.pline	moveq	#4-1,d1
.pplane	move.l	a1,a2
	move.w	d4,d0
.pword	move.w	(a0)+,(a2)+
	dbf	d0,.pword
	lea	EN_WIDTH(a1),a1
	dbf	d1,.pplane
	dbf	d2,.pline
.noplanet

	; The name of the game?
	tst.b	title_on(a5)
	beq.s	.nologo
	move.w	d7,d0
	lsl.w	#3,d0
	sub.w	#LOGO_TOP,d0
	bcs.s	.nologo
	cmp.w	#LOGO_HEIGHT,d0
	bcc.s	.nologo
	moveq	#8,d2
	move.w	#LOGO_HEIGHT,d1
	sub.w	d0,d1
	cmp.w	d1,d2
	bls.s	.logofits
	move.w	d1,d2
.logofits
	lsl.w	#2,d2
	subq.w	#1,d2
	mulu	#4*LOGO_WIDTH,d0
	lea	logogfx,a0
	add.w	d0,a0
	lea	LOGO_LEFT(a4),a1
.lline	moveq	#LOGO_WIDTH-1,d0
.lbyte	move.b	(a0)+,(a1)+
	dbf	d0,.lbyte
	lea	EN_WIDTH-LOGO_WIDTH(a1),a1
	dbf	d2,.lline
.nologo

	; What the game has printed
	move.w	d7,d0
	mulu	#2*80,d0
	lea	textgrid,a3
	add.w	d0,a3
	moveq	#0,d6			; column, four pixels each
.cell	move.w	(a3)+,d1
	beq.s	.empty
	move.w	d6,d0
	moveq	#15,d2
	and.w	d1,d2
	lsr.w	#8,d1
	subq.w	#1,d1
	bsr	put_char
.empty	addq.w	#4,d6
	cmp.w	#320,d6
	bne.s	.cell

	; and some things that it has not
	cmp.w	#HINT_ROW,d7
	bne.s	.nohint
	tst.b	title_on(a5)
	beq.s	.extras
	lea	hint(pc),a3
	bra.s	.print
.nohint	cmp.w	#TABLE_ROW,d7
	bne.s	.notable
	tst.w	textgrid+2*TABLE_CELL
	beq.s	.extras
	lea	heading(pc),a3
	bra.s	.print
.notable
	cmp.w	#PAUSE_ROW,d7
	bne.s	.extras
	tst.w	textgrid+2*PAUSE_CELL
	beq.s	.extras
	lea	paused(pc),a3
.print	moveq	#0,d6
	move.b	(a3)+,d6		; column in fours
	lsl.w	#2,d6
	moveq	#0,d5
	move.b	(a3)+,d5		; colour
.string	moveq	#0,d1
	move.b	(a3)+,d1
	bmi.s	.extras
	move.w	d6,d0
	move.w	d5,d2
	move.w	d5,-(sp)
	bsr	put_char
	move.w	(sp)+,d5
	add.w	#12,d6
	bra.s	.string

	; Spare ships, flags and the scores
.extras	tst.w	d7
	beq.s	.scores
	cmp.w	#LIVES_LINE/8,d7
	bcs.s	.done
	move.l	lives_on(a5),d3
	move.w	#304,d6
.life	lsr.l	#1,d3
	bcc.s	.nolife
	lea	icongfx+3*ICON_SIZE,a0
	move.w	#LIVES_LINE,d1
	bsr	put_icon
.nolife	sub.w	#16,d6
	tst.l	d3
	bne.s	.life
	moveq	#0,d6
	move.b	flags_on(a5),d3
.flag	tst.b	d3
	beq.s	.done
	cmp.w	#17*16,d6		; no room for any more
	bcc.s	.done
	lea	icongfx,a0
	moveq	#10,d0
	cmp.b	d0,d3
	bcc.s	.which
	lea	ICON_SIZE(a0),a0
	moveq	#5,d0
	cmp.b	d0,d3
	bcc.s	.which
	lea	ICON_SIZE(a0),a0
	moveq	#1,d0
.which	sub.b	d0,d3
	move.w	#FLAGS_LINE,d1
	bsr	put_icon
	add.w	#16,d6
	bra.s	.flag

.scores	move.w	#$3fff,digitstale(a5)
.done	movem.l	(sp)+,d7/a4
	rts

; What is in the sky: planet, column in bytes (even), line
scenery	dc.w	2,12,64,0
	dc.w	0,26,36,0
	dc.w	3,2,124,0
	dc.w	1,24,100,0
	dc.w	2,2,16,0
	dc.w	0,2,132,0
	dc.w	3,26,30,0
	dc.w	1,2,34,0
	dc.w	2,22,104,0
planets_at
	PLANETTABLE

; Column in fours, colour, characters
hint	dc.b	4,7,15,3,38,24,27,18,16,18,23,10,21,38	; F3 ORIGINAL
	dc.b	38,15,4,38,14,23,17,10,23,12,14,13,-1	; F4 ENHANCED
heading	dc.b	24,3,17,18,16,17,38			; HIGH
	dc.b	28,12,24,27,14,28,-1			; SCORES
paused	dc.b	31,3,25,10,30,28,14,13,-1		; PAUSED
	even

; Draw the score digits that have changed.
stale_digits:
	move.w	digitstale(a5),d6
	beq	.none
	clr.w	digitstale(a5)
	move.l	rowcopy(a5),d0
	or.l	#1,d0
	move.l	d0,rowcopy(a5)
	move.l	rowcopy+4(a5),d0
	or.l	#1,d0
	move.l	d0,rowcopy+4(a5)
	WAITBLIT
	lea	statbuf+SCR_MARGIN,a4
	sf	row_busy(a5)
	moveq	#0,d5
.digit	lsr.w	#1,d6
	bcc.s	.next
	move.w	d5,d0			; twelve pixels apart
	mulu	#12,d0
	add.w	#(SCORE_ADDR-6*24-$3000)/2,d0
	cmp.w	#7,d5
	bcs.s	.mine
	add.w	#(HISCORE_ADDR-$3000)/2-7*12-(SCORE_ADDR-6*24-$3000)/2,d0
.mine	move.w	d0,d1			; rub out the old one
	lsr.w	#4,d1
	add.w	d1,d1
	lea	(a4,d1.w),a0
	moveq	#15,d1
	and.w	d0,d1
	move.l	#$fff00000,d2
	lsr.l	d1,d2
	not.l	d2
	moveq	#8*4-1,d1
.clear	and.l	d2,(a0)
	lea	EN_WIDTH(a0),a0
	dbf	d1,.clear
	lea	digits(a5),a0
	moveq	#0,d1
	move.b	(a0,d5.w),d1
	bmi.s	.next
	moveq	#3,d2			; yellow
	movem.w	d5-d6,-(sp)
	moveq	#1,d7			; not a row with special colours
	bsr.s	put_char
	movem.w	(sp)+,d5-d6
.next	addq.w	#1,d5
	tst.w	d6
	bne.s	.digit
.none	rts

; Draw a character in statbuf, with a shadow.
;	d0.w	x
;	d1.w	character
;	d2.w	the BBC's colour, which picks a set of shades
;	d7.w	row
;	a4	start of the row
; Trashes d0-d5/a0-a2.

put_char:
	lsl.w	#5,d1
	lea	enfont,a1
	add.w	d1,a1
	cmp.w	#1,d2			; the high scores are a rainbow
	bne.s	.plain
	cmp.w	#TABLE_TOP,d7
	bcs.s	.plain
	cmp.w	#TABLE_TOP+16,d7
	bcc.s	.plain
	moveq	#7,d2
	move.w	d7,d1
	lsr.w	#1,d1
	and.w	d1,d2
	add.w	#16,d2
.plain	cmp.w	#9,d2			; red and cyan by turns
	bne.s	.noflash
	moveq	#1,d2
	tst.b	flash_shown(a5)
	beq.s	.noflash
	moveq	#6,d2
.noflash
	lsl.w	#3,d2
	lea	shades(pc),a2
	add.w	d2,a2
	moveq	#15,d5
	and.w	d0,d5
	lsr.w	#4,d0
	add.w	d0,d0
	lea	(a4,d0.w),a0
	moveq	#8-1,d4
.line	moveq	#0,d2
	move.w	(a1)+,d2
	swap	d2
	lsr.l	d5,d2
	moveq	#0,d3
	move.w	16-2(a1),d3
	swap	d3
	lsr.l	d5,d3
	tst.b	row_busy(a5)		; something behind it?
	beq.s	.clear
	move.l	d2,d1
	or.l	d3,d1
	not.l	d1
	and.l	d1,(a0)
	and.l	d1,EN_WIDTH(a0)
	and.l	d1,2*EN_WIDTH(a0)
	and.l	d1,3*EN_WIDTH(a0)
.clear	or.l	d3,(a0)			; the shadow is colour 1
	move.b	(a2)+,d0
	lsr.b	#1,d0
	bcc.s	.p1
	or.l	d2,(a0)
.p1	lsr.b	#1,d0
	bcc.s	.p2
	or.l	d2,EN_WIDTH(a0)
.p2	lsr.b	#1,d0
	bcc.s	.p3
	or.l	d2,2*EN_WIDTH(a0)
.p3	lsr.b	#1,d0
	bcc.s	.p4
	or.l	d2,3*EN_WIDTH(a0)
.p4	lea	EN_LINE(a0),a0
	dbf	d4,.line
	rts

; Shades for each of the BBC's colours, top line first. 1 navy, 2 blue,
; 3 sky, 4 cyan, 5 dark green, 6 green, 7 lime, 8 maroon, 9 red, 10 orange,
; 11 yellow, 12 purple, 13 pink, 14 grey, 15 white
shades	dc.b	14,14,14,14,14,14,14,0
	dc.b	11,10,10,9,9,9,8,0		; red
	dc.b	15,7,7,6,6,6,5,0		; green
	dc.b	15,11,11,11,10,10,10,0		; yellow
	dc.b	4,3,3,2,2,2,2,0			; blue
	dc.b	15,15,13,13,13,13,12,0		; magenta
	dc.b	15,4,4,3,3,2,2,0		; cyan
	dc.b	15,15,15,4,14,14,14,0		; white
	ds.b	8*8
	dc.b	15,4,4,3,3,2,2,0		; the high scores
	dc.b	4,3,3,3,2,2,2,0
	dc.b	15,7,7,6,6,6,5,0
	dc.b	7,6,6,6,5,5,5,0
	dc.b	15,15,11,11,10,10,10,0
	dc.b	11,11,10,10,9,9,8,0
	dc.b	11,10,10,9,9,8,8,0
	dc.b	10,9,9,9,8,8,8,0

; Draw what row d7 has of the 16 pixel wide icon a0 at column d6, line d1.
; Trashes d0-d2/a0-a1.
ICON_LINES	equ	14
ICON_SIZE	equ	ICON_LINES*4*2
LIVES_LINE	equ	233
FLAGS_LINE	equ	241

put_icon:
	move.w	d6,d0
	lsr.w	#3,d0
	lea	(a4,d0.w),a1
	move.w	d7,d0
	lsl.w	#3,d0
	sub.w	d1,d0			; its line at the top of the row
	moveq	#8-1,d2
	tst.w	d0
	bpl.s	.above
	add.w	d0,d2
	bmi.s	.none
	neg.w	d0
	mulu	#EN_LINE,d0
	add.w	d0,a1
	moveq	#0,d0
.above	moveq	#ICON_LINES-1,d1
	sub.w	d0,d1
	bmi.s	.none
	cmp.w	d1,d2
	ble.s	.below
	move.w	d1,d2
.below	lsl.w	#3,d0
	add.w	d0,a0
.line	moveq	#4-1,d1
.plane	move.w	(a0)+,d0
	or.w	d0,(a1)
	lea	EN_WIDTH(a1),a1
	dbf	d1,.plane
	dbf	d2,.line
.none	rts

; ---------------------------------------------------------------------------

; My ship has been hit: let everyone know. Preserves everything.
en_crash:
	move.b	#SKYFLASHES,skyflash(a5)
	move.b	#SHAKES,shake(a5)
	move.l	d4,-(sp)
	moveq	#SFX_SHIP_BLAST,d4
	bsr	en_effect
	move.l	(sp)+,d4
	rts

	section	data,data

statbuf		equ	chipbuf+EN_GUARD*EN_LINE
enbuf1		equ	statbuf+EN_SIZE
enbuf2		equ	enbuf1+EN_SIZE

bobtable
	BOBTABLE
bobtable_end
enfont		incbin	"../assets/font.bin"
logogfx		incbin	"../assets/logo.bin"
planetgfx	incbin	"../assets/planets.bin"
icongfx		incbin	"../assets/icons.bin"
shipgfx		incbin	"../assets/ship.bin"
skies		incbin	"../assets/skies.bin"

	section	bss,bss

textgrid	ds.w	80*32		; character + 1, colour
skyslots	ds.l	256		; where each line's colour is
encop_logo	ds.l	1
enaliens	ds.b	maxaliens*ea_SIZEOF
startab		ds.b	STARLAYERS*NSTARS*8
putlist1	ds.w	1+3*MAXPUT
putlist2	ds.w	1+3*MAXPUT

	section	chipdata,data_c

bobs		incbin	"../assets/bobs.bin"
nosprite	dc.l	0

	section	chipbss,bss_c

encop		ds.b	2800
sprset1		ds.b	SS_SIZE
sprset2		ds.b	SS_SIZE

	section	code,code
