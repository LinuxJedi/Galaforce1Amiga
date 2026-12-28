; The parts of the Amiga hardware and OS the game uses.

; Custom chips, relative to $dff000
dmaconr		equ	$002
vposr		equ	$004
vhposr		equ	$006
joy1dat		equ	$00c
potgor		equ	$016
intenar		equ	$01c
intreqr		equ	$01e
bltcon0		equ	$040
bltcon1		equ	$042
bltafwm		equ	$044
bltalwm		equ	$046
bltcpt		equ	$048
bltbpt		equ	$04c
bltapt		equ	$050
bltdpt		equ	$054
bltsize		equ	$058
bltcmod		equ	$060
bltbmod		equ	$062
bltamod		equ	$064
bltdmod		equ	$066
cop1lc		equ	$080
copjmp1		equ	$088
diwstrt		equ	$08e
diwstop		equ	$090
ddfstrt		equ	$092
ddfstop		equ	$094
dmacon		equ	$096
intena		equ	$09a
intreq		equ	$09c
adkcon		equ	$09e
aud0lc		equ	$0a0
aud_len		equ	$004		; offsets within an audio channel
aud_per		equ	$006
aud_vol		equ	$008
bpl1pth		equ	$0e0
bpl4pth		equ	$0ec
bplcon0		equ	$100
bplcon1		equ	$102
bplcon2		equ	$104
bplcon3		equ	$106
bpl1mod		equ	$108
bpl2mod		equ	$10a
bplcon4		equ	$10c
spr0pth		equ	$120
spr0ctl		equ	$142
color00		equ	$180
beamcon0	equ	$1dc
fmode		equ	$1fc

CIAA		equ	$bfe001
CIAB_PRB	equ	$bfd100
ciapra		equ	$000		; offsets from CIAA
ciasdr		equ	$c00
ciaicr		equ	$d00
ciacra		equ	$e00

; exec.library
ExecBase	equ	4
AttnFlags	equ	296
ThisTask	equ	276
_LVOSupervisor	equ	-30
_LVOForbid	equ	-132
_LVOPermit	equ	-138
_LVOFindTask	equ	-294
_LVOGetMsg	equ	-372
_LVOReplyMsg	equ	-378
_LVOWaitPort	equ	-384
_LVOCloseLibrary equ	-414
_LVOOpenResource equ	-498
_LVOOpenLibrary	equ	-552
pr_MsgPort	equ	92
pr_CLI		equ	172

; graphics.library
_LVOLoadView	equ	-222
_LVOWaitBlit	equ	-228
_LVOWaitTOF	equ	-270
_LVOOwnBlitter	equ	-456
_LVODisownBlitter equ	-462
gb_ActiView	equ	34
gb_copinit	equ	38

; cia.resource
_LVOSetICR	equ	-24

; Wait for the blitter. The first read works around the early Agnus chips
; that report "done" a moment too soon.
WAITBLIT	macro
	tst.b	dmaconr(a6)
.wb\@	btst	#6,dmaconr(a6)
	bne.s	.wb\@
	endm
