; Taking over the machine and handing it back, interrupts and input.

start:
	movem.l	d2-d7/a2-a6,-(sp)
	lea	vars,a5
	move.l	a5,a0
	move.w	#(vars_SIZEOF+3)/4-1,d0
.clear	clr.l	(a0)+
	dbf	d0,.clear
	move.l	sp,savedsp

	; Workbench sends a message that must be answered when we finish
	move.l	ExecBase.w,a6
	sub.l	a1,a1
	jsr	_LVOFindTask(a6)
	move.l	d0,a2
	tst.l	pr_CLI(a2)
	bne.s	.fromcli
	lea	pr_MsgPort(a2),a0
	jsr	_LVOWaitPort(a6)
	lea	pr_MsgPort(a2),a0
	jsr	_LVOGetMsg(a6)
	move.l	d0,wbmessage
.fromcli
	bsr	takeover
	bne.s	leave
	bsr	init_tables
	bsr	init_sound
	bsr	init_enhanced
	bsr	init_ensound
	bsr	init_display
	bra	exec			; the game; leaves through quit

; Leave the game from any depth.
quit:	move.l	savedsp,sp
	lea	vars,a5
	bsr	giveback
	ifd	TESTMODE
	bsr	test_save
	endif
leave:	move.l	wbmessage,d0
	beq.s	.nowb
	move.l	ExecBase.w,a6
	jsr	_LVOForbid(a6)		; keep our code loaded until we are gone
	move.l	wbmessage,a1
	jsr	_LVOReplyMsg(a6)
.nowb	movem.l	(sp)+,d2-d7/a2-a6
	moveq	#0,d0
	rts

; ---------------------------------------------------------------------------
; Returns Z set if we have the machine, with a6 = custom chips.

takeover:
	move.l	ExecBase.w,a6
	lea	gfxname(pc),a1
	moveq	#0,d0
	jsr	_LVOOpenLibrary(a6)
	move.l	d0,gfxbase
	beq	.fail
	moveq	#0,d0
	btst	#0,AttnFlags+1(a6)	; 68010 or better: vectors can move
	beq.s	.novbr
	lea	getvbr(pc),a5
	jsr	_LVOSupervisor(a6)
.novbr	lea	vars,a5
	move.l	d0,vbr

	move.l	gfxbase,a6
	move.l	gb_ActiView(a6),oldview
	sub.l	a1,a1
	jsr	_LVOLoadView(a6)
	jsr	_LVOWaitTOF(a6)
	jsr	_LVOWaitTOF(a6)
	jsr	_LVOOwnBlitter(a6)
	jsr	_LVOWaitBlit(a6)
	move.l	ExecBase.w,a6
	jsr	_LVOForbid(a6)

	lea	$dff000,a6
	move.w	intenar(a6),oldintena
	move.w	dmaconr(a6),olddmacon
	move.w	#$7fff,d0
	move.w	d0,intena(a6)
	move.w	d0,intreq(a6)
	move.w	d0,intreq(a6)
	move.w	d0,dmacon(a6)

	; The display needs PAL's 256 lines. ECS and AGA can be switched.
	move.l	gfxbase,a0
	btst	#2,206+1(a0)		; DisplayFlags, PAL
	bne.s	.pal
	st	waspal
	move.w	#$0020,beamcon0(a6)
.pal
	move.b	#$ff,CIAB_PRB		; floppy motors off: nobody else will
	move.b	#$87,CIAB_PRB
	move.b	#$ff,CIAB_PRB

	move.l	vbr,a0
	move.l	$68(a0),oldlev2
	move.l	$6c(a0),oldlev3
	move.l	#lev2,$68(a0)
	move.l	#lev3,$6c(a0)
	move.b	#$88,CIAA+ciaicr	; keyboard interrupt on
	moveq	#0,d0
	rts
.fail	moveq	#1,d0
	rts

getvbr:	dc.w	$4e7a,$0801		; movec vbr,d0
	rte

giveback:
	lea	$dff000,a6
	WAITBLIT
	move.w	#$7fff,d0
	move.w	d0,intena(a6)
	move.w	d0,intreq(a6)
	move.w	d0,intreq(a6)
	move.w	d0,dmacon(a6)
	move.l	vbr,a0
	move.l	oldlev2,$68(a0)
	move.l	oldlev3,$6c(a0)
	tst.b	waspal
	beq.s	.pal
	move.w	#0,beamcon0(a6)
.pal	move.l	gfxbase,a4
	move.l	gb_copinit(a4),cop1lc(a6)
	move.w	oldintena,d0
	or.w	#$c000,d0
	move.w	d0,intena(a6)
	move.w	olddmacon,d0
	or.w	#$8200,d0
	move.w	d0,dmacon(a6)
	move.w	d0,copjmp1(a6)

	; Our keyboard handler also swallowed any CIA-A timer interrupts that
	; the OS was waiting for. Raise them again.
	move.l	ExecBase.w,a6
	lea	cianame(pc),a1
	jsr	_LVOOpenResource(a6)
	tst.l	d0
	beq.s	.nocia
	move.l	d0,a6
	moveq	#0,d0
	move.b	ciapending(a5),d0
	beq.s	.nocia
	or.b	#$80,d0
	jsr	_LVOSetICR(a6)
.nocia
	move.l	ExecBase.w,a6
	jsr	_LVOPermit(a6)
	move.l	a4,a6
	jsr	_LVODisownBlitter(a6)
	move.l	oldview,a1
	jsr	_LVOLoadView(a6)
	jsr	_LVOWaitTOF(a6)
	jsr	_LVOWaitTOF(a6)
	move.l	a6,a1
	move.l	ExecBase.w,a6
	jmp	_LVOCloseLibrary(a6)

gfxname		dc.b	"graphics.library",0
cianame		dc.b	"ciaa.resource",0
	even

; ---------------------------------------------------------------------------
; Level 2: keyboard

lev2:	movem.l	d0-d2/a0-a1/a5-a6,-(sp)
	lea	vars,a5
	lea	$dff000,a6
	lea	CIAA,a1
	move.b	ciaicr(a1),d0
	moveq	#$17,d1
	and.b	d0,d1
	or.b	d1,ciapending(a5)
	btst	#3,d0
	beq.s	.ack
	move.b	ciasdr(a1),d0
	bset	#6,ciacra(a1)		; acknowledge: hold the line low
	not.b	d0
	ror.b	#1,d0			; bit 7 set: key released
	moveq	#$7f,d1
	and.w	d0,d1
	move.w	d1,d2
	lsr.w	#3,d2
	lea	keymatrix(a5),a0
	tst.b	d0
	bmi.s	.up
	bset	d1,(a0,d2.w)
	cmp.b	#$45,d1			; ESC
	bne.s	.noesc
	st	quitflag(a5)
.noesc	cmp.b	#$37,d1			; M
	bne.s	.queue
	st	music_key(a5)
.queue	moveq	#0,d2
	move.b	keyhead(a5),d2
	lea	keyqueue(a5),a0
	move.b	d1,(a0,d2.w)
	addq.b	#1,d2
	and.b	#KEYQ_SIZE-1,d2
	cmp.b	keytail(a5),d2
	beq.s	.shake			; full: drop it
	move.b	d2,keyhead(a5)
	bra.s	.shake
.up	bclr	d1,(a0,d2.w)
.shake	moveq	#3-1,d1			; at least 85us: two whole lines
.line	move.b	vhposr(a6),d0
.same	cmp.b	vhposr(a6),d0
	beq.s	.same
	dbf	d1,.line
	bclr	#6,ciacra(a1)
.ack	move.w	#$0008,intreq(a6)
	move.w	#$0008,intreq(a6)
	movem.l	(sp)+,d0-d2/a0-a1/a5-a6
	rte

; ---------------------------------------------------------------------------
; Level 3: vertical blank, and the Copper half way down the screen. Between
; them they give the 100Hz tick the BBC's sound envelopes run at.

lev3:	movem.l	d0-d7/a0-a6,-(sp)
	lea	vars,a5
	lea	$dff000,a6
	move.w	intreqr(a6),d0
	and.w	#$0030,d0
	move.w	d0,intreq(a6)
	move.w	d0,intreq(a6)
	btst	#5,d0
	beq.s	.copper
	bsr	vblank_display
	ifnd	TESTMODE
	tst.b	enhanced(a5)
	bpl.s	.nomusic
	bsr	en_music
.nomusic
	bsr	dem_sound
	move.w	vhposr(a6),d0
	add.b	d0,entropy(a5)
	tst.b	enhanced(a5)
	bmi.s	.done
.copper	tst.b	enhanced(a5)
	bmi.s	.restart
	bsr	sound_tick
	bra.s	.done
.restart
	bsr	en_restart
	else
.copper
	endif
.done	movem.l	(sp)+,d0-d7/a0-a6
	rte

; ---------------------------------------------------------------------------
; Sample the keyboard and joystick into inputs. Once a pass is as often as
; the game looks.

read_inputs:
	moveq	#0,d3
	lea	keymatrix(a5),a0
	lea	keymap(pc),a1
.key	move.b	(a1)+,d0		; raw key
	bmi.s	.joy
	move.b	(a1)+,d1		; input bit
	moveq	#0,d2
	move.b	d0,d2
	lsr.w	#3,d2
	btst	d0,(a0,d2.w)
	beq.s	.key
	bset	d1,d3
	bra.s	.key

.joy	move.w	joy1dat(a6),d0
	move.w	d0,d1
	add.w	d1,d1
	eor.w	d0,d1			; bit 1 xor 0 is down, bit 9 xor 8 is up
	btst	#1,d0
	beq.s	.nr
	bset	#IN_JRIGHT,d3
.nr	btst	#9,d0
	beq.s	.nl
	bset	#IN_JLEFT,d3
.nl	btst	#1,d1
	beq.s	.nd
	bset	#IN_JDOWN,d3
.nd	btst	#9,d1
	beq.s	.nu
	bset	#IN_JUP,d3
.nu	btst	#7,CIAA+ciapra
	bne.s	.nf
	bset	#IN_JFIRE,d3
.nf	move.w	d3,inputs(a5)

	; F1 and F2 pick the speed, F3 and F4 the version
	move.b	keymatrix+$50/8(a5),d0
	btst	#0,d0
	beq.s	.nof1
	move.w	#PASSRATE_SMOOTH,passrate(a5)
.nof1	btst	#1,d0
	beq.s	.nof2
	move.w	#PASSRATE_BBC,passrate(a5)
.nof2	btst	#2,d0
	beq.s	.nof3
	clr.b	wantmode(a5)
.nof3	btst	#3,d0
	beq.s	.nof4
	st	wantmode(a5)
.nof4	rts

; The BBC's keys are where they were; the cursor keys and Ctrl also work.
keymap	dc.b	$31,IN_LEFT,$32,IN_RIGHT	; Z X
	dc.b	$2a,IN_UP,$29,IN_UP		; the two keys right of L
	dc.b	$3a,IN_DOWN			; /
	dc.b	$44,IN_FIRE			; RETURN
	dc.b	$4f,IN_LEFT,$4e,IN_RIGHT	; cursor keys
	dc.b	$4c,IN_UP,$4d,IN_DOWN
	dc.b	$63,IN_FIRE			; Ctrl
	dc.b	$40,IN_SPACE,$45,IN_ESC
	dc.b	$21,IN_S,$27,IN_K,$19,IN_P
	dc.b	-1
	even

; ---------------------------------------------------------------------------

	section	bss,bss
	cnop	0,4
savedsp		ds.l	1
wbmessage	ds.l	1
gfxbase		ds.l	1
vbr		ds.l	1
oldview		ds.l	1
oldlev2		ds.l	1
oldlev3		ds.l	1
oldintena	ds.w	1
olddmacon	ds.w	1
waspal		ds.w	1		; set when it was not

	section	code,code
